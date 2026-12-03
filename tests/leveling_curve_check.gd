extends SceneTree

# Godot --headless --path . --script res://tests/leveling_curve_check.gd

func _initialize() -> void:
	check.call_deferred()


func check() -> void:
	var leveling = load("res://levels/leveling.gd").new()
	root.add_child(leveling)

	leveling.level = 1
	assert(leveling.xpNeeded() == 5)
	leveling.level = 15
	var at_15: int = leveling.xpNeeded()
	assert(at_15 >= 50 and at_15 <= 80)
	leveling.level = 16
	assert(leveling.xpNeeded() > at_15)
	leveling.level = 30
	var at_30: int = leveling.xpNeeded()
	assert(at_30 >= 400)
	leveling.level = 50
	assert(leveling.xpNeeded() > at_30 * 3)

	leveling.level = 3
	var starter: Dictionary = leveling.rarity_weights()
	assert(int(starter.get("common", 0)) == 100)
	assert(starter.size() == 1)
	leveling.level = 4
	var early: Dictionary = leveling.rarity_weights()
	assert(int(early.common) == 65 and int(early.rare) == 35)
	assert(not early.has("epic") and not early.has("legendary"))
	leveling.level = 8
	var guaranteed_rare: Dictionary = leveling.rarity_weights()
	assert(int(guaranteed_rare.get("rare", 0)) == 100)
	assert(guaranteed_rare.size() == 1)
	leveling.level = 11
	var pre_epic: Dictionary = leveling.rarity_weights()
	assert(int(pre_epic.common) == 65 and int(pre_epic.rare) == 35)
	assert(not pre_epic.has("epic"))
	leveling.level = 12
	var guaranteed_epic: Dictionary = leveling.rarity_weights()
	assert(int(guaranteed_epic.get("epic", 0)) == 100)
	assert(guaranteed_epic.size() == 1)
	leveling.level = 13
	var mid: Dictionary = leveling.rarity_weights()
	assert(int(mid.common) == 56 and int(mid.rare) == 36 and int(mid.epic) == 8)
	assert(not mid.has("legendary"))
	leveling.level = 25
	var late_open: Dictionary = leveling.rarity_weights()
	assert(int(late_open.common) == 49 and int(late_open.rare) == 38)
	assert(int(late_open.epic) == 8 and int(late_open.legendary) == 5)
	leveling.level = 40
	var late: Dictionary = leveling.rarity_weights()
	assert(int(late.common) == 49 and int(late.rare) == 38 and int(late.epic) == 8 and int(late.legendary) == 5)
	leveling.level = 41
	var drift: Dictionary = leveling.rarity_weights()
	assert(int(drift.common) == 48 and int(drift.rare) == 37 and int(drift.epic) == 9 and int(drift.legendary) == 6)

	for id in ["quickHands", "strength", "vitality", "lightweight", "harvester"]:
		assert(leveling.upgrades[id].values.size() == 8)
		assert(leveling.upgrades[id].text.size() == 8)

	# Each level-up grants +1 max HP (level N → +(N-1) from start).
	var player = load("res://player/player.tscn").instantiate()
	root.add_child(player)
	player.current_health = player.max_health
	leveling.setup(player)
	var start_max: float = player.max_health
	var rs := root.get_node("RunState")
	rs.testing_mode = true
	# Level 2 has no card. A burst after that still queues the level 3 epic first.
	var xp_to_13 := 0
	for starting_level in range(1, 13):
		leveling.level = starting_level
		xp_to_13 += leveling.xpNeeded()
	leveling.level = 1
	var xp_rate: float = leveling.GLOBAL_XP_RATE * rs.xp_gain_multiplier()
	var first_level_cost: int = leveling.xpNeeded()
	leveling.addXp((first_level_cost + 0.25) / xp_rate)
	assert(leveling.level == 2 and leveling.pendingLevelUps == 0 and not leveling.choosing)
	leveling.addXp((xp_to_13 - first_level_cost + 0.25) / xp_rate)
	assert(leveling.level == 13 and leveling.pendingLevelUps == 6)
	assert(is_equal_approx(player.max_health, start_max + 12))
	for card_level in [3, 4, 6, 8, 10, 12]:
		var weights: Dictionary = leveling.rarity_weights()
		if card_level in [3, 12]:
			assert(weights == {"epic": 100})
		elif card_level == 8:
			assert(weights == {"rare": 100})
		else:
			assert(weights.epic == 25)
		leveling.skip()
	assert(not leveling.choosing and leveling.pendingLevelUps == 0)
	rs.testing_mode = false
	start_max = player.max_health
	leveling.level = 1
	leveling.xp = 0
	leveling.xp_multiplier = 10000.0
	leveling.addXp(1000.0)
	assert(leveling.level >= 8, "expected multi-level ups, got %d" % leveling.level)
	assert(leveling.pendingLevelUps == leveling.level - 1)
	assert(is_equal_approx(player.max_health, start_max + float(leveling.level - 1)),
		"level-up HP: max=%s level=%d" % [player.max_health, leveling.level])

	print("LEVELING CURVE CHECKS PASSED")
	quit()
