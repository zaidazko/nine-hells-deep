extends SceneTree

# Run with Godot --headless --path . --script res://tests/developer_arena_check.gd

func _initialize() -> void:
	check.call_deferred()

func check() -> void:
	var arena = load("res://levels/developer/developer_arena.tscn").instantiate()
	root.add_child(arena)
	current_scene = arena
	assert(paused and arena.menu.visible)
	assert(not arena.player.god_mode)
	assert(arena.health_label.text == "HP 5 / 5")
	assert(arena.get_node("WhiteTileMap").get_used_cells().size() == 10000)
	for i in arena.ENEMIES.size():
		arena.spawn_enemy(i, 1, Vector2(90, 0))
	assert(get_nodes_in_group("enemies").size() == arena.ENEMIES.size())
	for id in arena.LEVELING.upgrades:
		while arena.leveling.isAvailable(id):
			arena._upgrade(id)
	# Rares are single-slot; re-equip slash after the full catalog pass.
	while arena.leveling.isAvailable("slash"):
		arena._upgrade("slash")
	assert(arena.player.has_slash)
	assert(arena.player.active_rare_id == "slash")
	assert(arena.player.projectile_count == 5)
	assert(arena.player.bullet_pierce == 4)
	var health = arena.player.current_health
	arena.player.god_mode = true
	arena.player.take_damage(1.0)
	assert(arena.player.current_health == health)
	arena.player.god_mode = false
	arena.player.take_damage(1.0)
	assert(arena.player.current_health == health - 1.0)
	assert(arena.health_bar.value == health - 1.0)
	arena.player.god_mode = true
	arena.knives.setStats(3, 3.0, 3.5)
	assert(arena.knives.get_child_count() == 3)
	arena.toggle_menu()
	assert(not paused)
	await create_timer(4.0).timeout
	arena.clear_arena()
	await process_frame
	assert(get_nodes_in_group("enemies").is_empty())
	var key := InputEventKey.new()
	key.pressed = true
	key.keycode = KEY_TAB
	root.get_node("DeveloperMode")._input(key)
	assert(paused)
	key.keycode = KEY_0
	key.physical_keycode = KEY_0
	root.get_node("DeveloperMode")._input(key)
	await create_timer(1.2).timeout
	assert(current_scene.scene_file_path == "res://ui/main_menu.tscn")
	assert(not paused)
	root.get_node("DeveloperMode")._input(key)
	await create_timer(1.2).timeout
	assert(current_scene.scene_file_path == "res://levels/developer/developer_arena.tscn")
	assert(paused)
	print("DEV ARENA CHECKS PASSED")
	paused = false
	quit()
