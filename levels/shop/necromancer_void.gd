extends Node2D

## Final duel in a black void. Walls hug the camera viewport edges.

const LEVELING := preload("res://levels/leveling.gd")
const BOSS_WARNING := preload("res://ui/boss_warning.gd")
const BOSS_BAR_SCENE := preload("res://ui/boss_bar.tscn")
const NECROMANCER_SCENE := preload("res://enemies/necromancer.tscn")
const PAUSE_MENU_SCENE := preload("res://ui/pause_menu.tscn")
const SPAWN_OFFSET := Vector2(0, 23)
const WALL_THICKNESS := 64.0

@onready var player: CharacterBody2D = $Player
@onready var camera: Camera2D = $Camera2D

var leveling: Node
var _ending := false


func _ready() -> void:
	add_to_group("dim_damage_numbers")
	# Lock combat before the first physics tick so nothing fires during the alert.
	_set_player_frozen(player, true)
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	music.playTrack("main", 1.0)
	_setup_screen_arena()
	camera.make_current()
	# Room camera frames the void; the player's follow-cam stays off.
	if player.has_node("Camera2D"):
		player.get_node("Camera2D").enabled = false
	var hud := player.get_node_or_null("PlayerHUD")
	if hud != null:
		if hud.has_node("WaveCounters"):
			hud.get_node("WaveCounters").hide()
		if hud.has_node("Minimap"):
			hud.get_node("Minimap").hide()

	var pause_menu := PAUSE_MENU_SCENE.instantiate()
	add_child(pause_menu)

	leveling = LEVELING.new()
	leveling.name = "Leveling"
	add_child(leveling)
	leveling.xpChanged.connect(player.get_node("PlayerHUD").update_xp)
	leveling.setup(player)
	if RunState.has_pending_restore:
		RunState.restore(leveling, player)
	if RunState.enter_boss_showcase(scene_file_path, player):
		RunState.remember_stage_entry(leveling, player)
	player.refill_at_shop()
	# Keep aura / shield / shard FX off until the alert + title finish.
	_strip_combat_visuals()

	player.global_position = $PlayerSpawn.global_position + SPAWN_OFFSET
	# Re-freeze after restore/refill in case anything re-enabled physics.
	_set_player_frozen(player, true)

	await _start_fight()


## Fit camera + collision walls to the visible 448×252 screen.
func _setup_screen_arena() -> void:
	var view := get_viewport().get_visible_rect().size
	if view.x < 1.0 or view.y < 1.0:
		view = Vector2(448, 252)
	var center := view * 0.5
	camera.position = center
	camera.limit_left = 0
	camera.limit_top = 0
	camera.limit_right = int(view.x)
	camera.limit_bottom = int(view.y)
	$PlayerSpawn.position = Vector2(center.x, view.y * 0.72)
	$BossSpawn.position = Vector2(center.x, view.y * 0.32)
	_add_screen_bounds(view)


func _start_fight() -> void:
	await eyeRefuses()
	await _play_boss_warning(player)
	if not is_inside_tree() or not is_instance_valid(player) or player.current_health <= 0.0:
		_set_player_frozen(player, false)
		return

	music.playTrack("main", 1.0)

	var boss = NECROMANCER_SCENE.instantiate()
	boss.name = "Necromancer"
	add_child(boss)
	boss.global_position = $BossSpawn.global_position
	if boss.has_method("setup_as_boss"):
		boss.call("setup_as_boss")

	var bar = BOSS_BAR_SCENE.instantiate()
	add_child(bar)
	bar.show_for(boss, "NECROMANCER")
	boss.died.connect(_on_necromancer_died)

	_reapply_combat_visuals()
	_set_player_frozen(player, false)


func _add_screen_bounds(view: Vector2) -> void:
	var old := get_node_or_null("ScreenBounds")
	if old != null:
		old.queue_free()
	var bounds := StaticBody2D.new()
	bounds.name = "ScreenBounds"
	bounds.collision_layer = 1
	bounds.collision_mask = 0
	add_child(bounds)
	var t := WALL_THICKNESS
	_add_bound_rect(bounds, Rect2(-t, -t, view.x + t * 2.0, t))
	_add_bound_rect(bounds, Rect2(-t, view.y, view.x + t * 2.0, t))
	_add_bound_rect(bounds, Rect2(-t, 0.0, t, view.y))
	_add_bound_rect(bounds, Rect2(view.x, 0.0, t, view.y))


func _add_bound_rect(parent: StaticBody2D, rect: Rect2) -> void:
	var shape := CollisionShape2D.new()
	var box := RectangleShape2D.new()
	box.size = rect.size
	shape.shape = box
	shape.position = rect.get_center()
	parent.add_child(shape)


func _strip_combat_visuals() -> void:
	if not is_instance_valid(player):
		return
	if player.has_method("clear_cinder_aura"):
		player.clear_cinder_aura()
	if player.has_method("clear_carrion_cloud"):
		player.clear_carrion_cloud()
	if player.has_method("clear_halo_shards"):
		player.clear_halo_shards()
	# Keep aegis ready/stats; only hide the ring through the intro.
	if player.has_method("_apply_aegis_visual"):
		player.call("_apply_aegis_visual", false)


func _reapply_combat_visuals() -> void:
	if leveling == null or not is_instance_valid(player):
		return
	var visual_ids := ["haloShards", "cinderAura", "carrionCloud", "aegis"]
	var had_suppress := bool(player.get("suppress_ability_ui"))
	player.suppress_ability_ui = true
	for id in visual_ids:
		if not leveling.upgradeLevels.has(id):
			continue
		var owned: int = int(leveling.upgradeLevels[id])
		if owned > 0:
			leveling.apply(id, owned)
	player.suppress_ability_ui = had_suppress


# he calls his eye back, it drifts toward him, then chooses the player
func eyeRefuses()->void:
	var eye := player.get_node_or_null("Companion") as Node2D
	var hud := player.get_node_or_null("PlayerHUD")
	if eye == null or hud == null:
		return
	await get_tree().create_timer(0.8).timeout
	eye.set_physics_process(false)
	var home:=eye.global_position
	hud.show_message("COME BACK TO ME.")
	var drift := create_tween()
	drift.tween_property(eye, "global_position", home.lerp($BossSpawn.global_position, 0.35), 1.4).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	await drift.finished
	await get_tree().create_timer(0.7).timeout
	var back:=create_tween()
	back.tween_property(eye,"global_position", home, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	await back.finished
	hud.show_message("...SO BE IT.", 1.4)
	await get_tree().create_timer(1.4).timeout
	if is_instance_valid(eye):
		eye.set_physics_process(true)


func _play_boss_warning(target: CharacterBody2D) -> void:
	var warning: Node = BOSS_WARNING.new()
	warning.name = "BossWarning"
	add_child(warning)
	await warning.play(target)
	if is_instance_valid(warning):
		warning.queue_free()


func _set_player_frozen(target: CharacterBody2D, frozen: bool) -> void:
	if not is_instance_valid(target):
		return
	if target.has_method("set_cinematic_frozen"):
		target.call("set_cinematic_frozen", frozen)
		return
	target.set_physics_process(not frozen)
	target.set_process(not frozen)
	target.set_process_unhandled_input(not frozen)
	if frozen:
		target.velocity = Vector2.ZERO


func _on_necromancer_died() -> void:
	if _ending or SceneFader.is_fading():
		return
	_ending = true
	if is_instance_valid(player):
		_set_player_frozen(player, true)
	RunState.clear()
	await get_tree().create_timer(1.4).timeout
	await SceneFader.change_scene("res://ui/ending_cutscene.tscn")
