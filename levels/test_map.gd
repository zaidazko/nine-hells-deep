extends Node2D

signal level_cleared

const BOSS_SCENE := preload("res://enemies/black_knight.tscn")
const BOSS_BAR_SCENE := preload("res://ui/boss_bar.tscn")
const PAUSE_MENU_SCENE := preload("res://ui/pause_menu.tscn")
const EXIT_PORTAL := preload("res://levels/exit_portal.gd")
## Pause between wave clear and the Wrath gate opening.
const GATE_OPEN_DELAY := 1.5
const XP_DESPAWN_SECONDS := 30.0
const PORTAL_SPAWN_DISTANCE := 44.0
## Flat 3x base speed while scooping leftover XP (does not stack with speed upgrades).
const XP_GRAB_SPEED_MULT := 3.0

## Size of the map in pixels; the camera stops at these edges.
@export var map_pixel_width: int = 3200
@export var map_pixel_height: int = 3200
## Pixel rect of the boss arena north of the gate. Empty on maps without one.
@export var arena_rect := Rect2()
## Authored combat area; retained for map generators.
@export var wave_rect := Rect2()
## During the boss fight the camera leans this fraction of the way from the player toward the boss.
@export var boss_camera_lean: float = 0.5
## Furthest the camera leans, so the player always stays well inside the screen.
@export var boss_camera_max_lean := Vector2(110, 50)
## Higher catches up to the target lean faster.
@export var boss_camera_follow_speed: float = 4.0

@onready var _hud := $Player/PlayerHUD
@onready var _camera := get_node_or_null("Player/Camera2D") as Camera2D

var _leveling: Node
var _transitioning := false
var _boss_started := false
var _boss: Node2D
var _camera_lean := Vector2.ZERO
var _portal: Node2D
var _portal_entered := false


func _ready() -> void:
	music.play_for_stage(RunState.stage_index, 1.0)
	add_child(PAUSE_MENU_SCENE.instantiate())
	# Lets colors brighter than white (lava highlights, bullets, embers) feed the glow.
	get_viewport().use_hdr_2d = true
	_leveling = preload("res://levels/leveling.gd").new()
	add_child(_leveling)
	var levelUi := preload("res://ui/level_up_ui.gd").new()
	add_child(levelUi)
	levelUi.bind(_leveling)
	var stats_panel := preload("res://ui/stats_panel.gd").new()
	add_child(stats_panel)
	stats_panel.bind(_leveling, $Player)
	_leveling.xpChanged.connect(_hud.update_xp)
	_leveling.setup($Player)
	if RunState.has_pending_restore:
		RunState.restore(_leveling, $Player)
	else:
		RunState.apply_starting_health($Player)
	# Checkpoint for death "Retry Level" (build/stats as of stage entry).
	RunState.remember_stage_entry(_leveling, $Player)

	var progression := $WaveController
	progression.progress_changed.connect(_hud.update_progress)
	progression.level_completed.connect(_on_level_completed)
	# Defer until camera limits and the physics map are ready.
	progression.start.call_deferred($Player)

	var trigger := get_node_or_null("BossTrigger") as Area2D
	if trigger != null:
		trigger.area_entered.connect(_on_boss_trigger_entered)

	_add_map_bounds()
	_hud.get_node("Minimap").setup(self, $Player, Rect2(0, 0, map_pixel_width, map_pixel_height))

	if _camera == null:
		return

	_camera.enabled = true
	_camera.position_smoothing_enabled = false
	_camera.limit_enabled = true
	_camera.limit_left = 0
	_camera.limit_top = 0
	_camera.limit_right = map_pixel_width
	_camera.limit_bottom = map_pixel_height
	_camera.make_current()


## Invisible walls on the World physics layer so bodies can't walk off the tilemap.
func _add_map_bounds() -> void:
	if map_pixel_width <= 0 or map_pixel_height <= 0:
		return
	if get_node_or_null("MapBounds") != null:
		return

	var bounds := StaticBody2D.new()
	bounds.name = "MapBounds"
	bounds.collision_layer = 1
	bounds.collision_mask = 0
	add_child(bounds)

	const THICKNESS := 64.0
	var w := float(map_pixel_width)
	var h := float(map_pixel_height)
	_add_bound_rect(bounds, Rect2(-THICKNESS, -THICKNESS, w + THICKNESS * 2.0, THICKNESS))
	_add_bound_rect(bounds, Rect2(-THICKNESS, h, w + THICKNESS * 2.0, THICKNESS))
	_add_bound_rect(bounds, Rect2(-THICKNESS, 0.0, THICKNESS, h))
	_add_bound_rect(bounds, Rect2(w, 0.0, THICKNESS, h))


func _add_bound_rect(parent: StaticBody2D, rect: Rect2) -> void:
	var shape := CollisionShape2D.new()
	var box := RectangleShape2D.new()
	box.size = rect.size
	shape.shape = box
	shape.position = rect.get_center()
	parent.add_child(shape)


# Leaning instead of zooming out keeps every sprite pixel-perfect; at fractional zoom
# the 448x252 viewport drops rows of pixels and sprites wobble as they move.
func _physics_process(delta: float) -> void:
	if _camera == null or (_boss == null and _camera_lean.is_zero_approx()):
		return
	var target := Vector2.ZERO
	if is_instance_valid(_boss) and _boss.is_in_group("enemies"):
		target = (_boss.global_position - $Player.global_position) * boss_camera_lean
		target = target.clamp(-boss_camera_max_lean, boss_camera_max_lean)
	_camera_lean = _camera_lean.lerp(target, 1.0 - exp(-boss_camera_follow_speed * delta))
	if _camera_lean.length() < 0.5 and target.is_zero_approx():
		_camera_lean = Vector2.ZERO
		_boss = null
	# Whole pixels only, so the player doesn't shimmer against the camera.
	_camera.position = _camera_lean.round()


func _on_level_completed() -> void:
	var gate := get_node_or_null("BossGate")
	if gate != null:
		_hud.show_message("LEVEL CLEARED - THE GATE AWAITS")
		await get_tree().create_timer(GATE_OPEN_DELAY).timeout
		if not is_inside_tree() or gate == null:
			return
		gate.open()
		_hud.show_message("THE GATE IS OPEN", 3.0)
		return

	_hud.show_message("LEVEL CLEARED")
	level_cleared.emit()
	_begin_next_stage_transition.call_deferred()


func _on_boss_trigger_entered(area: Area2D) -> void:
	var gate := get_node_or_null("BossGate")
	if _boss_started or area.get_parent() != $Player or gate == null or not gate.is_open:
		return
	_boss_started = true
	# Physics state can't change while the trigger's overlap signal is being flushed.
	_start_boss_fight.call_deferred(gate)


func _start_boss_fight(gate: Node) -> void:
	music.playTrack("boss", 1.5)
	gate.close()
	_hud.hide_wave_counters()
	_hud.hide_wave_message()

	var boss := BOSS_SCENE.instantiate()
	var spawn := get_node_or_null("BossSpawn") as Node2D
	boss.position = spawn.position if spawn != null else arena_rect.get_center()
	add_child(boss)
	_boss = boss
	var bar := BOSS_BAR_SCENE.instantiate()
	add_child(bar)
	bar.show_for(boss)
	boss.died.connect(_on_boss_died)


func _on_boss_died() -> void:
	music.stop(2.0)
	_hud.show_message("WRATH CONQUERED")
	level_cleared.emit()
	_begin_next_stage_transition.call_deferred()


func _begin_next_stage_transition() -> void:
	if _transitioning:
		return
	_transitioning = true
	_spawn_exit_portal()
	await _run_xp_grab_window()
	if not is_inside_tree():
		return
	# Never tear down the scene while the level-up UI still owns tree.paused.
	while is_inside_tree() and _leveling != null and (_leveling.choosing or _leveling.pendingLevelUps > 0):
		await get_tree().process_frame
	if not is_inside_tree():
		return
	if get_tree().paused:
		get_tree().paused = false
	if $Player.current_health <= 0.0:
		return
	RunState.enter_shop(_leveling, $Player)
	await SceneFader.change_scene(RunState.SHOP_PATH)


func _spawn_exit_portal() -> void:
	var player := $Player as CharacterBody2D
	var feet := _player_feet()
	var position_on_ground := feet + Vector2.UP * 18.0
	for direction in [Vector2.UP, Vector2.RIGHT, Vector2.LEFT, Vector2.DOWN]:
		var offset: Vector2 = direction * PORTAL_SPAWN_DISTANCE
		if not player.test_move(player.global_transform, offset):
			position_on_ground = feet + offset
			break
	_portal = EXIT_PORTAL.new()
	_portal.player_foot_offset_y = $Player.FOOT_OFFSET.y
	_portal.name = "ExitPortal"
	_portal.position = to_local(position_on_ground.round())
	_portal.landed.connect(func() -> void: $Player._shake_camera(5.0, 7, 0.03, 0.08))
	add_child(_portal)


func _player_feet() -> Vector2:
	return $Player.to_global($Player.FOOT_OFFSET)


func _unhandled_input(event: InputEvent) -> void:
	if _portal_entered or not is_instance_valid(_portal) or get_tree().paused or $Player.current_health <= 0.0:
		return
	if _leveling.choosing or _leveling.pendingLevelUps > 0 or SceneFader.is_fading():
		return
	if event.is_action_pressed("interact") and _portal.can_interact(_player_feet()):
		_portal_entered = true
		get_viewport().set_input_as_handled()


## Floor XP stays for a short window. The portal remains available after orbs despawn.
func _run_xp_grab_window() -> void:
	var player: CharacterBody2D = $Player
	var base_speed := float(_leveling.base.speed) if _leveling != null else float(player.movement_speed)
	player.set_move_speed_floor(base_speed * XP_GRAB_SPEED_MULT)
	var remaining := XP_DESPAWN_SECONDS
	var last_shown := -1
	var last_prompt := ""
	var orbs_cleared := false
	while is_inside_tree():
		if _leveling != null and (_leveling.choosing or _leveling.pendingLevelUps > 0):
			if last_prompt != "paused":
				last_prompt = "paused"
				_hud.show_advance_prompt(maxi(ceili(remaining), 0), "", true)
			await get_tree().process_frame
			continue
		if get_tree().paused:
			await get_tree().process_frame
			continue
		var secs := maxi(ceili(remaining), 0)
		var can_use: bool = _portal.can_interact(_player_feet())
		var prompt := "Press E to enter the portal" if can_use else ""
		if secs != last_shown or prompt != last_prompt:
			last_shown = secs
			last_prompt = prompt
			_hud.show_advance_prompt(secs, prompt)
		if _portal_entered:
			if not orbs_cleared:
				_despawn_floor_xp()
				orbs_cleared = true
			break
		if remaining <= 0.0:
			if not orbs_cleared:
				_despawn_floor_xp()
				orbs_cleared = true
			# Keep waiting for the portal after the XP window ends.
			await get_tree().process_frame
			continue
		var delta := get_process_delta_time()
		remaining = maxf(remaining - delta, 0.0)
		await get_tree().process_frame
	if is_instance_valid(player):
		player.clear_move_speed_floor()


func _despawn_floor_xp() -> void:
	if not is_inside_tree():
		return
	get_tree().call_group("pickups", "despawn_uncollected")
