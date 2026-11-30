extends SceneTree

# Godot --headless --path . --script res://tests/electric_shock_check.gd
# With a rendering driver, append -- --capture to inspect the arc and upgrade card.
var stage: Node2D
var player: Node2D
var leveling: Node


func _initialize() -> void:
	check.call_deferred()


func _enemy(kind: String, at: Vector2) -> Node2D:
	var enemy: Node2D = load("res://enemies/%s.tscn" % kind).instantiate()
	enemy.max_health = 1000.0
	enemy.coin_drop_chance = 0.0
	enemy.position = at
	stage.add_child(enemy)
	enemy.set_physics_process(false)
	return enemy


func _hit(enemy: Node2D) -> void:
	player._spawn_bullet(stage, player.position, Vector2.RIGHT, false)
	var bullet = stage.get_child(stage.get_child_count() - 1)
	bullet.damage = 1.0
	bullet.knockback_strength = 0.0
	bullet._on_area_entered(enemy.get_node("Hurtbox"))
	# Duplicate contacts with the same enemy must not count twice.
	bullet._on_area_entered(enemy.get_node("Hurtbox"))


func check() -> void:
	stage = Node2D.new()
	root.add_child(stage)
	current_scene = stage
	player = load("res://player/player.tscn").instantiate()
	player.position = Vector2(224, 180)
	stage.add_child(player)
	player.set_physics_process(false)
	player.get_node("Camera2D").enabled = false
	leveling = load("res://levels/leveling.gd").new()
	stage.add_child(leveling)
	leveling.setup(player)
	leveling.set_process(false)
	assert(leveling.upgrades.electricShock.rarity == "epic")
	assert(leveling.icon_for_upgrade(leveling.upgrades.electricShock).texture.ends_with("Blue6.png"))
	var enemies: Array[Node2D] = []
	for i in 7:
		enemies.append(_enemy("orc", Vector2(70 + i * 44, 105 + (i % 2) * 25)))
	_hit(enemies[0])
	assert(player._electric_shock_hits == 0)
	leveling.grant("electricShock")
	assert(player.active_rare_id.is_empty())
	for i in 4:
		_hit(enemies[0])
	assert(player._electric_shock_hits == 4)
	var secondary := _enemy("armored_skeleton", Vector2(700, 700))
	secondary.take_damage(1.0)
	assert(secondary.current_health == 999.0)
	assert(player._electric_shock_hits == 4, "Secondary damage must not charge or trigger Electric Shock")
	secondary.queue_free()
	assert(get_nodes_in_group("electric_shocks").is_empty())
	_hit(enemies[0])
	assert(player._electric_shock_hits == 0)
	assert(get_nodes_in_group("electric_shocks").size() == 1)
	await create_timer(0.16).timeout
	if OS.get_cmdline_user_args().has("--capture"):
		await RenderingServer.frame_post_draw
		assert(root.get_texture().get_image().save_png("res://.godot/electric_shock.png") == OK)
	for i in 7:
		assert(enemies[i].is_stunned() == (i < 3))
		var expected := 1000.0 - (6.0 if i == 0 else 0.0) - (2.0 if i < 3 else 0.0)
		assert(is_equal_approx(enemies[i].current_health, expected))
	assert(player._electric_shock_hits == 0, "Lightning must not count as another hit")
	assert(get_nodes_in_group("electric_shocks").size() == 1)
	# A paused upgrade menu must also pause the stun timer.
	var remaining: float = enemies[0]._stun_timer.time_left
	paused = true
	await create_timer(0.6, true).timeout
	assert(is_equal_approx(enemies[0]._stun_timer.time_left, remaining))
	paused = false
	await create_timer(0.6).timeout
	for enemy in enemies:
		assert(not enemy.is_stunned())
		assert(enemy.process_mode == Node.PROCESS_MODE_INHERIT)
	assert(get_nodes_in_group("electric_shocks").is_empty())
	for enemy in enemies:
		enemy.queue_free()
	await process_frame
	for rank in range(1, 6):
		leveling.apply("electricShock", rank)
		var interval: int = player.electric_shock_interval
		var cap: int = player.electric_shock_targets
		assert(interval == 6 - rank and cap == [3, 4, 5, 7, 9][rank - 1])
		var crowd: Array[Node2D] = []
		for i in cap + 1:
			crowd.append(_enemy("orc", Vector2(50 + i * 24, 100)))
		for i in interval - 1:
			_hit(crowd[0])
		assert(get_nodes_in_group("electric_shocks").is_empty())
		_hit(crowd[0])
		await create_timer(0.42).timeout
		for i in crowd.size():
			var expected := 1000.0 - (float(interval) if i == 0 else 0.0) - (2.0 if i < cap else 0.0)
			assert(is_equal_approx(crowd[i].current_health, expected), "Each rank must hit exactly its unique target cap")
			crowd[i].queue_free()
		assert(player._electric_shock_hits == 0)
		await create_timer(0.6).timeout

	# Upgrade caps, scaled damage, range limits, and a lethal triggering hit.
	for rank in range(2, 6):
		leveling.grant("electricShock")
		assert(player.electric_shock_interval == 6 - rank)
	assert(player.electric_shock_targets == 9)
	assert(not leveling.isAvailable("electricShock"))
	player.damageMultiplier = 1.5
	var doomed := _enemy("slime", Vector2(50, 100))
	doomed.current_health = 1.0
	var nearby := _enemy("orc", Vector2(100, 100))
	var far_away := _enemy("orc", Vector2(400, 100))
	_hit(doomed)
	await create_timer(0.1).timeout
	assert(is_equal_approx(nearby.current_health, 997.0))
	assert(is_equal_approx(far_away.current_health, 1000.0))
	assert(nearby.is_stunned())
	nearby.take_damage(2000.0, Vector2.ZERO, 0.0, false)
	assert(not nearby.is_stunned())
	assert(nearby.process_mode != Node.PROCESS_MODE_DISABLED, "Death animation must not remain frozen")
	far_away.queue_free()
	await create_timer(0.7).timeout

	# Every enemy subclass freezes movement AND animation and then resumes.
	var kinds := ["slime", "swarmer", "orc", "skeleton_archer", "hellhound", "demoness", "hellbat", "warlock", "werebear", "orc_rider", "flame_golem", "black_knight"]
	var snapshots: Array[Dictionary] = []
	for i in kinds.size():
		var enemy := _enemy(kinds[i], Vector2(800 + 100 * i, 1000))
		enemy.set_physics_process(true)
		enemy.sprite.play("idle")
		enemy.apply_stun(0.5)
		snapshots.append({"enemy": enemy, "at": enemy.position, "frame": enemy.sprite.frame, "progress": enemy.sprite.frame_progress})
	await create_timer(0.2).timeout
	for snapshot in snapshots:
		var enemy: Node2D = snapshot.enemy
		assert(enemy.is_stunned())
		assert(enemy.position.is_equal_approx(snapshot.at))
		assert(enemy.sprite.frame == snapshot.frame)
		assert(is_equal_approx(enemy.sprite.frame_progress, snapshot.progress))
	await create_timer(0.35).timeout
	for snapshot in snapshots:
		assert(not snapshot.enemy.is_stunned())
		snapshot.enemy.queue_free()
	await process_frame
	# Charging spells must freeze with their caster, and resume after the stun.
	var bat := _enemy("hellbat", Vector2(900, 900))
	bat._start_attack(bat.Attack.LASER)
	var laser: Node = bat._spell
	bat.apply_stun(0.5)
	assert(laser.process_mode == Node.PROCESS_MODE_DISABLED)
	await create_timer(0.55).timeout
	assert(laser.process_mode == Node.PROCESS_MODE_INHERIT)
	laser.queue_free()
	bat.queue_free()
	# SceneTree timers already awaiting boss follow-up shots must not bypass a stun.
	var boss := _enemy("black_knight", Vector2(900, 1000))
	_hit(boss)
	assert(get_nodes_in_group("electric_shocks").is_empty())
	assert(is_equal_approx(boss.current_health, 999.0) and not boss.is_stunned())
	var nearby_boss_target := _enemy("orc", boss.position + Vector2(15, 0))
	_hit(nearby_boss_target)
	await create_timer(0.1).timeout
	assert(nearby_boss_target.is_stunned())
	assert(is_equal_approx(boss.current_health, 999.0) and not boss.is_stunned())
	nearby_boss_target.queue_free()
	boss._release_slam()
	var before_stun := stage.get_children().filter(func(node: Node) -> bool: return node.get_script() == preload("res://projectiles/enemy_bullet.gd")).size()
	boss.apply_stun(0.5)
	await create_timer(0.2).timeout
	var after_stun := stage.get_children().filter(func(node: Node) -> bool: return node.get_script() == preload("res://projectiles/enemy_bullet.gd")).size()
	assert(after_stun == before_stun, "A stunned boss cannot release its pending volley")
	boss.queue_free()

	# Rank persists through the existing run snapshot/rebuild path.
	var run_state := root.get_node("RunState")
	run_state.capture(leveling, player)
	player.electric_shock_interval = 0
	player.electric_shock_targets = 0
	run_state.restore(leveling, player)
	assert(player.electric_shock_interval == 1 and player.electric_shock_targets == 9)
	leveling.remove_upgrade("electricShock")
	assert(player.electric_shock_interval == 0 and player._electric_shock_hits == 0)
	if OS.get_cmdline_user_args().has("--capture"):
		var ui = load("res://ui/level_up_ui.gd").new()
		stage.add_child(ui)
		ui.bind(leveling)
		var data: Dictionary = leveling.upgrades.electricShock
		ui.showChoices([{"id": "electricShock", "name": data.name, "rarity": data.rarity,
			"icon": leveling.icon_for_upgrade(data), "level": 1, "maxLevel": 5, "text": data.text[0]}])
		await process_frame
		await RenderingServer.frame_post_draw
		assert(root.get_texture().get_image().save_png("res://.godot/electric_shock_card.png") == OK)
		ui.closeMenu()
	stage.queue_free()
	await process_frame
	print("ELECTRIC SHOCK CHECKS PASSED")
	quit()
