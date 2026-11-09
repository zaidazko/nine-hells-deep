extends SceneTree

# Godot --headless --path . --script res://tests/flame_golem_check.gd
func _initialize() -> void:
	check.call_deferred()


func check() -> void:
	var arena = load("res://levels/developer/developer_arena.tscn").instantiate()
	root.add_child(arena)
	current_scene = arena
	arena.spawn_enemy(4, 1, Vector2.ZERO)
	var golem = get_nodes_in_group("enemies")[0]
	assert(golem.max_health == 120.0)
	golem.take_damage(5.0, Vector2.RIGHT, 300.0)
	assert(golem.current_health == 115.0)
	assert(golem._knockback_velocity == Vector2.ZERO)
	arena.player.god_mode = false
	arena.player.max_health = 100
	arena.player.current_health = 100
	# Run each full animation and verify the impact happens after its windup.
	for attack in 3:
		arena.player.position = Vector2(90, 0) if attack == 2 else Vector2(28, 0)
		arena.player._hit_invuln_time_remaining = 0
		arena.player.hurtbox.monitorable = true
		arena.player._knockback_velocity = Vector2.ZERO
		var before: float = arena.player.current_health
		golem._start_attack(attack)
		assert(arena.player.current_health == before)
		paused = false
		await create_timer(1.0).timeout
		if attack == 1:
			assert(get_nodes_in_group("combat_effects").size() == 1, "Stomp impact appears on landing")
		await create_timer(0.5).timeout
		paused = true
		assert(arena.player.current_health < before, "Attack %d should damage player" % attack)
		assert(golem._state != golem.State.WINDUP)
		if attack == 2:
			assert(golem.position.x > 50.0, "Lunge must move toward the player")
			assert(arena.player.current_health == before - golem.lunge_damage, "Lunge hits only once")
			assert(golem._state == golem.State.RECOVER)
			for child in arena.get_children():
				assert(not child is Area2D, "Lunge must not spawn projectiles")
		for child in arena.get_children():
			if child is Area2D:
				child.queue_free()
		await process_frame
	# Roll invulnerability is honored by direct melee damage.
	assert(get_nodes_in_group("combat_effects").is_empty(), "Stomp effect cleans itself up")
	arena.player._roll_invuln_time_remaining = 1.0
	var before: float = arena.player.current_health
	golem._hit_circle(arena.player.position, 48, 2)
	assert(arena.player.current_health == before)
	# Killing during a windup cancels the attack and removes the hurtbox.
	golem._start_attack(2)
	golem.take_damage(1000)
	assert(golem._state == golem.State.DEAD)
	assert(not golem.is_in_group("enemies"))
	paused = false
	await create_timer(2.0).timeout
	assert(not is_instance_valid(golem))
	# Wave accounting includes one heavy per wave, fewer than the ranged count.
	var waves = load("res://levels/wave_controller.gd").new()
	arena.add_child(waves)
	waves.start(arena.player)
	assert(waves.enemies_remaining == 18)
	while waves._pending_spawns > 0:
		waves._spawn_pack()
	assert(waves._pending_heavy == 0)
	var heavies := 0
	for enemy in get_nodes_in_group("enemies"):
		if enemy.get_script() == load("res://enemies/flame_golem.gd"):
			heavies += 1
	assert(heavies == 1)
	print("FLAME GOLEM CHECKS PASSED")
	quit()
