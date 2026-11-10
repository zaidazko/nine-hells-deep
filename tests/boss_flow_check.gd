extends SceneTree

# godot --headless --path . --script res://tests/boss_flow_check.gd

func _initialize() -> void:
	check.call_deferred()


func check() -> void:
	var rs: Node = root.get_node("RunState")
	rs.begin_run(0)
	rs.testing_mode = true
	rs.karma = -6
	assert(rs.karma_tier() == 2)

	var knight: Node = load("res://enemies/black_knight.tscn").instantiate()
	root.add_child(knight)
	await process_frame
	knight.apply_karma(rs.boss_health_multiplier(), rs.boss_recover_scale(), rs.boss_starts_enraged())
	assert(is_equal_approx(knight.max_health, 4800.0 * 1.45))
	assert(knight.is_enraged())
	knight.queue_free()

	rs.begin_run(1)
	var lust: Node = load("res://levels/lust/lust.tscn").instantiate()
	root.add_child(lust)
	current_scene = lust
	await process_frame
	await process_frame
	lust.get_node("Player").position += Vector2(400, 0)
	lust._start_circle_boss()
	await process_frame
	var minotaur: Node = lust._boss
	assert(minotaur.display_name == "MINOTAUR")
	assert(is_equal_approx(minotaur.max_health, 780.0))
	assert(minotaur.attack_ids[0] == "charge")
	minotaur._do_attack("charge")
	minotaur._do_attack("stomp")
	minotaur._active_move(0.1)
	lust.queue_free()
	await process_frame

	rs.begin_run(0)
	var limbo: Node = load("res://levels/limbo/limbo.tscn").instantiate()
	root.add_child(limbo)
	current_scene = limbo
	await process_frame
	await process_frame
	limbo.get_node("Player").position += Vector2(480, 0)
	limbo._start_circle_boss()
	await process_frame
	var boss: Node = limbo._boss
	assert(boss.display_name == "GREATSWORD SKELETON")
	assert(is_equal_approx(boss.max_health, 420.0))
	assert(boss.attack_ids.size() == 3)
	boss._do_attack("sweep")
	boss._do_attack("ring")
	boss._do_attack("summon")
	assert(limbo.get_tree().get_nodes_in_group("boss_adds").size() == 2)
	await create_timer(1.4).timeout
	assert(is_instance_valid(boss))
	assert(boss.current_health > 0.0)
	boss.take_damage(9999.0)
	await process_frame
	var choice: Node = limbo.get_node("BossChoice")
	choice.pick_spare()
	assert(rs.karma == 2 and rs.bosses_spared == 1)
	assert(choice._offers.size() >= 1)
	for offer in choice._offers:
		assert(offer.id in ["vitality", "speedBoost", "lightweight", "leaper", "bloodRegen", "emergencyHeal", "guardianShield", "secondChance"])
	var picked: String = str(choice._offers[0].id)
	choice.pick_card(0)
	var leveling: Node = null
	for child in limbo.get_children():
		if child.get_script() != null and String(child.get_script().resource_path).ends_with("leveling.gd"):
			leveling = child
			break
	assert(leveling.upgradeLevels.get(picked, 0) == 1)

	print("BOSS FLOW CHECKS PASSED")
	quit()
