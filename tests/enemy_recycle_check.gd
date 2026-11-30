extends SceneTree

# Godot --headless --path . --script res://tests/enemy_recycle_check.gd

func _initialize() -> void:
	check.call_deferred()


func check() -> void:
	var leveling_script = load("res://levels/leveling.gd")
	var wave_script = load("res://levels/wave_controller.gd")
	var player_scene = load("res://player/player.tscn")
	var slime_scene = load("res://enemies/slime.tscn")

	var stage := Node2D.new()
	root.add_child(stage)
	current_scene = stage

	var player = player_scene.instantiate()
	stage.add_child(player)
	player.global_position = Vector2(400, 400)
	player.current_health = player.max_health

	var leveling = leveling_script.new()
	stage.add_child(leveling)
	leveling.setup(player)

	var waves = wave_script.new()
	waves.win_mode = waves.WinMode.SURVIVE_TIME
	waves.global_max_enemies = 300
	waves.max_alive_start = 300
	waves.max_alive_end = 300
	waves.spawn_batch_start = 40
	waves.spawn_batch_end = 40
	waves.spawn_interval_start = 0.1
	waves.spawn_interval_end = 0.1
	waves.spawn_rect = Rect2(32, 32, 3136, 3136)
	waves.min_despawn_distance = 200.0
	waves.min_spawn_distance = 80.0
	waves.max_spawn_distance = 140.0
	waves.camera_safety_margin = 8.0
	waves.max_recycled_per_check = 20
	waves.recycle_interval = 0.5
	waves.enemy_speed_multiplier = 1.0
	stage.add_child(waves)

	# Camera at origin-sized view so far enemies are clearly off-screen.
	var camera := player.get_node("Camera2D") as Camera2D
	assert(camera != null)
	camera.enabled = true
	camera.make_current()

	waves.start(player)
	await process_frame

	# Fill to the hard cap through normal spawning.
	for i in 20:
		waves._spawn_batch()
	assert(waves._living.size() <= waves.global_max_enemies)
	assert(waves.active_enemy_count() <= waves.global_max_enemies)

	# Pending reservation must keep us at/under the cap.
	waves._pending_spawns = 50
	assert(waves._spawn_room() == 0 or waves._living.size() + 50 >= waves.global_max_enemies)
	waves._pending_spawns = 0

	# Relocate a tracked far enemy without awarding kills/XP.
	var far := slime_scene.instantiate() as CharacterBody2D
	stage.add_child(far)
	far.global_position = player.global_position + Vector2(1200, 0)
	far.detection_range = INF
	far.current_health = far.max_health * 0.4
	var instance := far.get_instance_id()
	waves._living[instance] = far
	far.died.connect(waves._on_enemy_died.bind(instance), CONNECT_ONE_SHOT)
	far.tree_exiting.connect(waves._on_enemy_removed.bind(instance), CONNECT_ONE_SHOT)

	var kills_before := waves.kills
	var xp_before := leveling.xp
	var health_before := far.current_health
	var old_pos := far.global_position

	waves._recycle_distant_enemies()
	await process_frame

	assert(waves.kills == kills_before, "Recycling must not award kills")
	assert(leveling.xp == xp_before, "Recycling must not award XP")
	assert(is_instance_valid(far), "Recycled enemy must remain the same instance")
	assert(is_equal_approx(far.current_health, health_before), "Recycling must preserve health")
	assert(far.global_position.distance_squared_to(old_pos) > 1.0, "Far enemy should relocate")
	assert(not waves._camera_view().visible_rect.has_point(far.global_position), "Must stay off-screen")
	assert(waves.active_enemy_count() <= waves.global_max_enemies)

	# Bosses / flagged enemies are never recycled.
	far.exclude_from_recycle = true
	far.global_position = player.global_position + Vector2(1300, 0)
	var locked := far.global_position
	waves._recycle_distant_enemies()
	assert(far.global_position.is_equal_approx(locked), "exclude_from_recycle must stick")

	print("ENEMY RECYCLE CHECKS PASSED")
	quit()
