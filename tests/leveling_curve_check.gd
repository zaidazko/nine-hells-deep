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
	leveling.level = 6
	var no_early_epic: Dictionary = leveling.rarity_weights()
	assert(int(no_early_epic.common) == 70 and int(no_early_epic.rare) == 8 and int(no_early_epic.epic) == 22)
	assert(not no_early_epic.has("legendary"))
	leveling.level = 10
	var early: Dictionary = leveling.rarity_weights()
	assert(int(early.common) == 70 and int(early.rare) == 8 and int(early.epic) == 22)
	assert(not early.has("legendary"))
	leveling.level = 20
	var mid: Dictionary = leveling.rarity_weights()
	assert(int(mid.common) == 55 and int(mid.rare) == 8 and int(mid.epic) == 30 and int(mid.legendary) == 7)
	leveling.level = 25
	var guaranteed_epic: Dictionary = leveling.rarity_weights()
	assert(int(guaranteed_epic.get("epic", 0)) == 100)
	assert(guaranteed_epic.size() == 1)
	leveling.level = 40
	var late: Dictionary = leveling.rarity_weights()
	assert(int(late.common) == 55 and int(late.rare) == 6 and int(late.epic) == 30 and int(late.legendary) == 9)

	for id in ["quickHands", "strength", "vitality", "speedBoost", "soulHunger", "lightweight", "leaper", "soulReach"]:
		assert(leveling.upgrades[id].values.size() == 8)
		assert(leveling.upgrades[id].text.size() == 8)

	print("LEVELING CURVE CHECKS PASSED")
	quit()
