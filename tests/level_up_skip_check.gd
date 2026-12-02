extends SceneTree

# Godot --headless --path . --script res://tests/level_up_skip_check.gd

func _initialize() -> void:
	check.call_deferred()


func check() -> void:
	var leveling = load("res://levels/leveling.gd").new()
	var player = load("res://player/player.tscn").instantiate()
	root.add_child(leveling)
	root.add_child(player)
	leveling.setup(player)

	leveling.grant("freeze")
	leveling.pendingLevelUps = 2
	leveling.choosing = true
	leveling.skip()
	assert(leveling.pendingLevelUps == 1)
	assert(leveling.upgradeLevels.get("freeze", 0) == 1)

	# Second skip with no remaining pool still clears the bank cleanly when offer is empty.
	# Max every upgrade so offerChoices bails.
	for id in leveling.upgrades.keys():
		leveling.upgradeLevels[id] = leveling.upgrades[id].values.size()
	leveling.pendingLevelUps = 1
	leveling.choosing = true
	leveling.skip()
	assert(leveling.pendingLevelUps == 0)
	assert(not leveling.choosing)

	print("LEVEL UP SKIP CHECKS PASSED")
	quit()
