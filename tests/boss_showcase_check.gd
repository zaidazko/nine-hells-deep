extends SceneTree


func _initialize() -> void:
	check.call_deferred()


func press_key(key: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = key
	event.pressed = true
	root.push_input(event)
	event = event.duplicate()
	event.pressed = false
	root.push_input(event)


func check() -> void:
	var rs := root.get_node("RunState")
	var fader := root.get_node("SceneFader")
	change_scene_to_file(rs.STAGE_PATHS[1])
	await scene_changed
	var keys := [KEY_N, KEY_M, KEY_COMMA, KEY_PERIOD]
	for key in keys:
		press_key(key)
		assert(not fader.is_fading())

	rs.testing_mode = true
	current_scene.get_node("Player").coins = 23
	current_scene._leveling.grant("strength")
	var paths := [rs.STAGE_PATHS[2], rs.STAGE_PATHS[4], rs.STAGE_PATHS[6], rs.FINAL_VOID_PATH]
	for i in keys.size():
		press_key(keys[i])
		assert(fader.is_fading())
		await scene_changed
		while fader.is_fading():
			await process_frame
		assert(current_scene.scene_file_path == paths[i])
		var player := current_scene.get_node("Player")
		assert(player.current_health == 1000 and player.max_health == 1000)
		assert(player.coins == 23 and get_first_node_in_group("leveling").upgradeLevels.strength == 1)
		if i < 3:
			assert(not current_scene.get_node("WaveController")._started)
		if i == 1:
			assert(current_scene.arena_rect.has_point(player.position))
		var warning := current_scene.get_node("BossWarning")
		while not is_instance_valid(warning._label):
			await process_frame
		assert(warning._label.text == "BOSS INCOMING")
		assert(get_nodes_in_group("enemies").is_empty())
		await create_timer(5.0).timeout
		var enemies := get_nodes_in_group("enemies")
		assert(enemies.size() == (2 if i == 2 else 1))
	print("BOSS SHOWCASE CHECK PASSED")
	quit()
