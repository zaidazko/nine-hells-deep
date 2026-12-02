extends SceneTree

func _initialize() -> void:
	check.call_deferred()


func check() -> void:
	var arena = load("res://levels/developer/developer_arena.tscn").instantiate()
	root.add_child(arena)
	current_scene = arena
	arena.spawn_enemy(arena.ENEMIES.keys().find("Hellbat"), 1, Vector2.ZERO)
	var bat = get_nodes_in_group("enemies")[0]
	arena.player.position = Vector2(28, 0)
	bat._start_attack(0)
	assert(bat.sprite.animation == &"attack2", "Melee uses the former laser animation")
	paused = false
	await create_timer(0.6).timeout
	paused = true
	assert(arena.player.current_health == 3, "Melee deals two damage")
	bat.set_physics_process(false)
	bat.sprite.stop()
	for scenario in 5:
		arena.player.position = Vector2(300, -10)
		arena.player.current_health = 5
		arena.player._hit_invuln_time_remaining = 0
		arena.player._roll_invuln_time_remaining = 0
		bat._start_attack(1)
		var laser = bat._spell
		assert(is_instance_valid(laser) and not laser.fired)
		assert(bat.sprite.animation == &"idle", "Laser uses flying animation")
		bat._update_laser(0.3)
		assert(not laser.fired and bat.sprite.position != bat._sprite_rest)
		laser._physics_process(0.1)
		assert(arena.player.current_health == 5, "Warning cannot damage")
		var aim: Vector2 = laser.direction
		var wall: StaticBody2D
		if scenario == 1:
			arena.player.position.y += 50
		elif scenario == 2:
			arena.player._roll_invuln_time_remaining = 1
		elif scenario == 3:
			wall = StaticBody2D.new()
			wall.position = Vector2(150, -6)
			var collision := CollisionShape2D.new()
			var shape := RectangleShape2D.new()
			shape.size = Vector2(16, 100)
			collision.shape = shape
			wall.add_child(collision)
			arena.add_child(wall)
			await physics_frame
		elif scenario == 4:
			bat.take_damage(100)
			assert(laser.is_queued_for_deletion())
			break
		bat._update_laser(0.36)
		assert(laser.fired and laser.direction == aim, "Shot stays on warning line")
		laser._physics_process(0.01)
		assert(arena.player.current_health == (3 if scenario == 0 else 5))
		if scenario == 3:
			assert(laser.length < 150, "Scenery blocks beam")
			wall.queue_free()
		laser._physics_process(0.1)
		assert(arena.player.current_health == (3 if scenario == 0 else 5), "Beam hits once")
		laser._physics_process(0.2)
		assert(laser.is_queued_for_deletion())
		bat._update_laser(0.26)
		assert(bat._state == bat.State.RECOVER and bat.sprite.position == bat._sprite_rest)
		await process_frame
	paused = false
	await create_timer(1.5).timeout
	assert(get_nodes_in_group("combat_effects").is_empty())
	print("HELLBAT CHECKS PASSED")
	quit()
