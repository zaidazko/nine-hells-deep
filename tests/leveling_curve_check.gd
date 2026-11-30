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
	var mid: Dictionary = leveling.rarity_weights()
	assert(int(mid.common) == 50 and int(mid.rare) == 35 and int(mid.epic) == 15)
	assert(not mid.has("legendary"))
	leveling.level = 18
	var guaranteed_epic: Dictionary = leveling.rarity_weights()
	assert(int(guaranteed_epic.get("epic", 0)) == 100)
	assert(guaranteed_epic.size() == 1)
	leveling.level = 25
	var late_open: Dictionary = leveling.rarity_weights()
	assert(int(late_open.common) == 40 and int(late_open.rare) == 35)
	assert(int(late_open.epic) == 20 and int(late_open.legendary) == 5)
	leveling.level = 40
	var late: Dictionary = leveling.rarity_weights()
	assert(int(late.common) == 40 and int(late.rare) == 35 and int(late.epic) == 20 and int(late.legendary) == 5)
	leveling.level = 41
	var drift: Dictionary = leveling.rarity_weights()
	assert(int(drift.common) == 39 and int(drift.rare) == 34 and int(drift.epic) == 21 and int(drift.legendary) == 6)

	for id in ["quickHands", "strength", "vitality", "speedBoost", "soulHunger", "lightweight", "leaper", "soulReach"]:
		assert(leveling.upgrades[id].values.size() == 8)
		assert(leveling.upgrades[id].text.size() == 8)

	print("LEVELING CURVE CHECKS PASSED")
	quit()
