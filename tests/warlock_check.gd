extends SceneTree

func _initialize() -> void:
	check.call_deferred()


func check() -> void:
	var arena = load("res://levels/developer/developer_arena.tscn").instantiate()
	root.add_child(arena)
	current_scene = arena
	arena.spawn_enemy(arena.ENEMIES.keys().find("Warlock"), 1, Vector2.ZERO)
	var warlock = get_nodes_in_group("enemies")[0]
	arena.player.position = Vector2(28, 0)
	warlock._start_attack(0)
	paused = false
	await create_timer(0.7).timeout
	paused = true
	assert(arena.player.current_health == 4, "Melee deals one damage")
	warlock.set_physics_process(false)
	warlock.sprite.stop()
	arena.player.position = Vector2(350, 0)
	warlock._state = warlock.State.MOVE
	warlock._timer = 0
	warlock._physics_process(0.016)
	assert(warlock._state == warlock.State.WINDUP and warlock._attack == warlock.Attack.FIRE, "Warlock casts from long range")
	# Exercise the real ranged release, then step the hazard deterministically.
	for scenario in 4:
		arena.player.position = Vector2(100, 0)
		arena.player.current_health = 5
		arena.player._hit_invuln_time_remaining = 0
		arena.player._roll_invuln_time_remaining = 0
		warlock._start_attack(1)
		warlock.sprite.frame = 4
		var fire = warlock._spell
		assert(is_instance_valid(fire))
		arena.player.position = Vector2(120, 0)
		fire._physics_process(0.26)
		assert(fire.global_position == Vector2(120, 4), "Warning tracks player initially")
		var locked: Vector2 = fire.global_position
		if scenario == 1:
			arena.player.position = Vector2(180, 0)
		elif scenario == 2:
			arena.player._roll_invuln_time_remaining = 1
		elif scenario == 3:
			warlock.take_damage(100)
			assert(fire.is_queued_for_deletion(), "Death cancels pending spell")
			break
		fire._physics_process(0.2)
		assert(fire.global_position == locked, "Warning must stop tracking before impact")
		assert(arena.player.current_health == 5, "No damage before detonation")
		fire._physics_process(0.15)
		assert(fire.exploded)
		assert(arena.player.current_health == (3 if scenario == 0 else 5), "Moving away or rolling dodges fire")
		fire._physics_process(0.1)
		assert(arena.player.current_health == (3 if scenario == 0 else 5), "Explosion damages once")
		fire.queue_free()
		await process_frame
	paused = false
	await create_timer(1.5).timeout
	assert(get_nodes_in_group("combat_effects").is_empty())
	print("WARLOCK CHECKS PASSED")
	quit()
