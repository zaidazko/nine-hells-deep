extends SceneTree

# Godot --headless --path . --script res://tests/orc_rider_boss_check.gd


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var rider_frames = load("res://enemies/orc_rider_frames.tres")
	for anim in ["idle", "walk", "attack1", "attack2", "attack3", "block", "hurt", "death"]:
		assert(rider_frames.has_animation(anim), "missing anim %s" % anim)

	var boss_scene = load("res://enemies/orc_rider_boss.tscn")
	var boss = boss_scene.instantiate()
	root.add_child(boss)
	await process_frame
	assert(boss.boss_mode)
	assert(boss.exclude_from_recycle)
	assert(boss.is_in_group("bosses"))
	assert(boss.is_in_group("enemies"))
	assert(is_equal_approx(boss.max_health, 2880.0))
	assert(boss.get_node("AnimatedSprite2D").scale.x >= 2.4)
	var hurt_shape: RectangleShape2D = boss.get_node("Hurtbox/CollisionShape2D").shape
	assert(hurt_shape.size.x >= 56.0 and hurt_shape.size.y >= 44.0)
	assert(is_equal_approx(boss.block_cooldown_min, 6.0))
	assert(is_equal_approx(boss.block_cooldown_max, 10.0))
	assert(is_equal_approx(boss.block_hold_duration, 1.5))
	assert(boss.pinwheel_arms == 4)
	assert(is_equal_approx(boss.pinwheel_volley_interval, 0.09))
	assert(is_equal_approx(boss.pinwheel_rotate_degrees_per_sec, 180.0))
	assert(is_equal_approx(boss.pinwheel_projectile_speed, 190.0))
	assert(is_equal_approx(boss.pinwheel_duration, 3.0))
	assert(is_equal_approx(boss.orb_damage, 2.0))
	assert(is_equal_approx(boss.charge_damage, 3.0))
	var sfx_node: Node = root.get_node("sfx")
	assert(sfx_node.sounds.has("parry"))
	assert(not sfx_node.takesByName.get("parry", []).is_empty(), "parry.mp3 missing from sfx takes")

	# Block is ready: next projectile hit is negated and starts a 6–10s cooldown.
	boss._block_cd = 0.0
	var health_before: float = boss.current_health
	boss.take_damage(10.0, Vector2.LEFT, 40.0, true)
	assert(is_equal_approx(boss.current_health, health_before), "ready block should negate damage")
	assert(boss._state == boss.State.BLOCKING or boss._state == boss.State.CHARGING)
	assert(boss._block_cd >= 6.0 and boss._block_cd <= 10.0)

	# During cooldown, hits deal damage.
	boss._state = boss.State.MOVE
	boss._block_cd = 7.0
	var saw_health := {"hit": false}
	boss.health_changed.connect(func(current: float, maximum: float) -> void:
		saw_health.hit = true
		assert(maximum == boss.max_health)
		assert(current <= maximum)
	)
	boss.take_damage(25.0, Vector2.LEFT, 40.0, true)
	assert(boss.current_health < health_before)
	assert(saw_health.hit)
	assert(boss._state == boss.State.MOVE)

	# Pinwheel windup then fires a straight two-arm volley at t=0.
	boss._state = boss.State.MOVE
	boss._cooldown = 0.0
	boss.pinwheel_chance = 1.0
	boss._start_orb_attack()
	assert(boss._state == boss.State.PINWHEEL_WINDUP)
	assert(boss._volley == boss.Volley.PINWHEEL)
	boss._begin_pinwheel_fire()
	assert(boss._state == boss.State.ATTACKING)
	assert(boss._volley == boss.Volley.PINWHEEL)
	assert(is_equal_approx(boss._pinwheel_next_volley_t, boss.pinwheel_volley_interval))
	assert(boss.sprite.animation == &"attack3")

	# Pack summon creates Elite Orcs; pruning must survive freed summons.
	boss._summons.clear()
	boss._spawn_elite_pack()
	await process_frame
	assert(boss._summons.size() == boss.summon_pack_size)
	var first: Node = boss._summons[0]
	first.free()
	boss._prune_summons()
	assert(boss._summons.size() == boss.summon_pack_size - 1)
	for unit in boss._summons:
		assert(is_instance_valid(unit))
		assert(String(unit.get_script().resource_path).ends_with("elite_orc.gd"))

	assert(ResourceLoader.exists("res://enemies/orc_rider_boss.tscn"))
	assert(ResourceLoader.exists("res://levels/gluttony/gluttony.tscn"))

	print("ORC RIDER BOSS CHECK PASSED")
	quit()
