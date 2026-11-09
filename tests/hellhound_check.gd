extends SceneTree

func _initialize() -> void:
	check.call_deferred()


func check() -> void:
	var arena = load("res://levels/developer/developer_arena.tscn").instantiate()
	root.add_child(arena)
	current_scene = arena
	assert(not arena.player.god_mode)
	for attack in 2:
		arena.spawn_enemy(arena.ENEMIES.keys().find("Hellhound"), 1, Vector2.ZERO)
		var hound = get_nodes_in_group("enemies")[0]
		arena.player.position = Vector2(28, 0) if attack == 0 else Vector2(65, 0)
		arena.player._hit_invuln_time_remaining = 0
		arena.player.hurtbox.monitorable = true
		arena.player._knockback_velocity = Vector2.ZERO
		var before: float = arena.player.current_health
		hound._start_attack(attack)
		assert(arena.player.current_health == before)
		paused = false
		await create_timer(1.0).timeout
		paused = true
		assert(arena.player.current_health == before - 1, "Each attack must hit once for 1 HP")
		assert(arena.health_bar.value == before - 1)
		if attack == 1:
			assert(hound.position.x > 30, "Rush must move")
		hound.take_damage(2, Vector2.RIGHT, 100)
		assert(hound.current_health == 8)
		assert(hound._knockback_velocity.x > 0, "Common hound can be knocked back")
		hound._landed = false
		arena.player._roll_invuln_time_remaining = 1
		var health: float = arena.player.current_health
		hound._hit(arena.player.position, 30, 1)
		assert(arena.player.current_health == health)
		arena.player._roll_invuln_time_remaining = 0
		hound._start_attack(1)
		hound.take_damage(100)
		assert(hound._state == hound.State.DEAD)
		paused = false
		await create_timer(1.5).timeout
		paused = true
		assert(not is_instance_valid(hound))
	# Default damage can defeat the player and opens the reset menu.
	arena.player._hit_invuln_time_remaining = 0
	arena.player.take_damage(100)
	assert(arena.health_bar.value == 0)
	assert(paused and arena.menu.visible)
	assert(arena.status.text.contains("defeated"))
	print("HELLHOUND CHECKS PASSED")
	paused = false
	quit()
