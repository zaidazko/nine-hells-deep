extends Node2D

signal level_cleared

const BOSS_SCENE := preload("res://enemies/black_knight.tscn")
const BOSS_BAR_SCENE := preload("res://ui/boss_bar.tscn")
const PAUSE_MENU_SCENE := preload("res://ui/pause_menu.tscn")
const JUDGEMENT := preload("res://ui/boss_choice.gd")
const ENDING_PATH := "res://ui/ending.tscn"
const CIRCLE_BOSSES: Array[PackedScene] = [
	preload("res://enemies/greatsword_skeleton.tscn"),
	preload("res://enemies/minotaur.tscn"),
]
const NEXT_LEVEL_DELAY := 10.0
## Pause between wave clear and the Wrath gate opening.
const GATE_OPEN_DELAY := 1.5
const CIRCLE_BOSS_DELAY := 1.2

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


func _ready() -> void:
	music.playTrack("waves", 1.0)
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

	_spawn_chests.call_deferred()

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


func _spawn_chests() -> void:
	var chest_area := wave_rect if wave_rect.size.x > 16.0 else Rect2(0, 0, map_pixel_width, map_pixel_height)
	preload("res://levels/boon_chest.gd").scatter(self, $Player, chest_area)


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

	_hud.show_message("THE CIRCLE ANSWERS")
	level_cleared.emit()
	await get_tree().create_timer(CIRCLE_BOSS_DELAY).timeout
	if not is_inside_tree():
		return
	_start_circle_boss()


func _on_boss_trigger_entered(area: Area2D) -> void:
	var gate := get_node_or_null("BossGate")
	if _boss_started or area.get_parent() != $Player or gate == null or not gate.is_open:
		return
	_boss_started = true
	# Physics state can't change while the trigger's overlap signal is being flushed.
	_start_boss_fight.call_deferred(gate)


func _start_circle_boss() -> void:
	if _boss_started:
		return
	_boss_started = true
	_clear_other_enemies()
	music.playTrack("boss", 1.5)
	_hud.hide_wave_counters()
	_hud.hide_wave_message()
	var index := clampi(RunState.stage_index, 0, CIRCLE_BOSSES.size() - 1)
	var boss := CIRCLE_BOSSES[index].instantiate()
	boss.position = $Player.position + Vector2.RIGHT.rotated(randf() * TAU) * 120.0
	add_child(boss)
	_boss = boss
	_tune_boss(boss)
	var bar := BOSS_BAR_SCENE.instantiate()
	add_child(bar)
	bar.show_for(boss, str(boss.display_name))
	boss.died.connect(_on_circle_boss_died)


func _start_boss_fight(gate: Node) -> void:
	music.playTrack("boss", 1.5)
	gate.close()
	_hud.hide_wave_counters()
	_hud.hide_wave_message()
	_clear_other_enemies()

	var boss := BOSS_SCENE.instantiate()
	var spawn := get_node_or_null("BossSpawn") as Node2D
	boss.position = spawn.position if spawn != null else arena_rect.get_center()
	add_child(boss)
	_boss = boss
	_tune_boss(boss)
	var bar := BOSS_BAR_SCENE.instantiate()
	add_child(bar)
	bar.show_for(boss)
	boss.died.connect(_on_boss_died)


func _tune_boss(boss: Node) -> void:
	if boss.has_method("apply_karma"):
		boss.apply_karma(
			RunState.boss_health_multiplier(),
			RunState.boss_recover_scale(),
			RunState.boss_starts_enraged()
		)


func _clear_other_enemies() -> void:
	for node in get_tree().get_nodes_in_group("enemies"):
		if node == _boss:
			continue
		node.queue_free()


func _on_circle_boss_died() -> void:
	music.stop(2.0)
	_hud.show_message("THE CIRCLE FALLS")
	_open_judgement(false)


func _on_boss_died() -> void:
	music.stop(2.0)
	_hud.show_message("WRATH CONQUERED")
	level_cleared.emit()
	_open_judgement(true)


func _open_judgement(final_circle: bool) -> void:
	if _transitioning:
		return
	var choice := JUDGEMENT.new()
	choice.name = "BossChoice"
	add_child(choice)
	choice.resolved.connect(func() -> void:
		if final_circle:
			_go_to_ending()
		else:
			_begin_next_stage_transition()
	)
	choice.open_verdict(_leveling)


func _go_to_ending() -> void:
	if _transitioning:
		return
	_transitioning = true
	await get_tree().create_timer(0.4).timeout
	if not is_inside_tree():
		return
	if get_tree().paused:
		get_tree().paused = false
	await SceneFader.change_scene(ENDING_PATH)


func _begin_next_stage_transition() -> void:
	if _transitioning:
		return
	_transitioning = true
	# Grace window to vacuum XP / level up; timer keeps ticking even if a level-up pauses the tree.
	await get_tree().create_timer(NEXT_LEVEL_DELAY, true).timeout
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
