extends SceneTree

# godot --headless --path . --script res://tests/karma_check.gd

func _initialize() -> void:
	check.call_deferred()


func check() -> void:
	var rs: Node = root.get_node("RunState")
	rs.testing_mode = false
	rs.begin_run(0)
	assert(rs.karma == 0 and rs.bosses_spared == 0 and rs.bosses_killed == 0)

	rs.choose_spare()
	assert(rs.karma == 2 and rs.karma_tier() == 0 and rs.ending_is_heaven())
	rs.choose_kill()
	assert(rs.karma == -1 and rs.karma_tier() == 0 and not rs.ending_is_heaven())
	rs.choose_kill()
	assert(rs.karma == -4 and rs.karma_tier() == 1)
	assert(is_equal_approx(rs.boss_health_multiplier(), 1.25))
	assert(is_equal_approx(rs.boss_recover_scale(), 0.82))
	assert(not rs.boss_starts_enraged())
	rs.choose_kill()
	assert(rs.karma == -7 and rs.karma_tier() == 2 and rs.boss_starts_enraged())
	assert(is_equal_approx(rs.boss_health_multiplier(), 1.45))

	rs.begin_run(2)
	assert(rs.karma == 0 and rs.stage_index == 2)
	assert(rs.death_restart_path() == "res://levels/limbo/limbo.tscn")
	assert(rs.stage_index == 0)
	rs.testing_mode = true
	rs.begin_run(1)
	assert(rs.death_restart_path() == "")
	assert(rs.stage_index == 1 and rs.testing_mode)

	var leveling_script: Script = load("res://levels/leveling.gd")
	var leveling: Node = leveling_script.new()
	var player: Node = load("res://player/player.tscn").instantiate()
	root.add_child(leveling)
	root.add_child(player)
	leveling.setup(player)

	for offer in leveling.reward_offers(false):
		assert(leveling.DEFENSIVE_IDS.has(offer.id))
	for offer in leveling.reward_offers(true):
		assert(offer.rarity == "epic" or offer.rarity == "legendary")
		assert(offer.id != "bloodRegen" and offer.id != "secondChance")
	assert(leveling.reward_offers(true).size() == 3)
	assert(leveling.reward_offers(false).size() == 3)

	leveling.grant("orbitingKnives")
	var knives: Node = player.get_node("OrbitingKnives")
	assert(knives.count == 1)
	leveling.grant("orbitingKnives")
	assert(knives.count == 2 and is_equal_approx(knives.damage, 3.0))
	leveling.grant("orbitingKnives")
	assert(knives.count == 2 and is_equal_approx(knives.damage, 3.6))
	leveling.grant("orbitingKnives")
	assert(knives.count == 3 and is_equal_approx(knives.damage, 3.9))
	leveling.grant("orbitingKnives")
	assert(knives.count == 4 and is_equal_approx(knives.spinSpeed, 5.0))

	rs.begin_run(0)
	rs.testing_mode = false
	rs.capture(leveling, player)
	var player2: Node = load("res://player/player.tscn").instantiate()
	var leveling2: Node = leveling_script.new()
	root.add_child(player2)
	root.add_child(leveling2)
	leveling2.setup(player2)
	rs.restore(leveling2, player2)
	assert(player2.get_node("OrbitingKnives").count == 4)

	rs.karma = 0
	rs.in_shop = false
	var shop: Node = load("res://levels/shop/shop_area.tscn").instantiate()
	root.add_child(shop)
	await process_frame
	await process_frame
	var bench: Node = shop.get_node("RestBench")
	shop.player.current_health = 2.0
	assert(bench.rest())
	assert(is_equal_approx(shop.player.current_health, 3.5))
	assert(not bench.rest())
	assert(shop.get_node_or_null("ShopGift") == null)
	shop.queue_free()
	await process_frame
	rs.in_shop = true
	rs.karma = 4
	rs.gift_taken = false
	var shop2: Node = load("res://levels/shop/shop_area.tscn").instantiate()
	root.add_child(shop2)
	await process_frame
	await process_frame
	var gift: Node = shop2.get_node("ShopGift")
	assert(gift._offers.size() >= 1)
	gift.pick_card(0)
	assert(rs.gift_taken)
	assert(shop2.leveling.upgradeLevels.size() >= 1)

	rs.bosses_spared = 2
	rs.bosses_killed = 0
	var ending: Node = load("res://ui/ending.tscn").instantiate()
	root.add_child(ending)
	assert(ending.find_child("Title", true, false).text == "ASCENT")
	ending.queue_free()
	rs.bosses_spared = 1
	rs.bosses_killed = 1
	var ending2: Node = load("res://ui/ending.tscn").instantiate()
	root.add_child(ending2)
	assert(ending2.find_child("Title", true, false).text == "KING OF HELL")

	print("KARMA CHECKS PASSED")
	quit()
