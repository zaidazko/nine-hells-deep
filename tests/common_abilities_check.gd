extends SceneTree

# Godot --headless --path . --script res://tests/common_abilities_check.gd

func _initialize() -> void:
	check.call_deferred()


func check() -> void:
	var leveling_script = load("res://levels/leveling.gd")
	var player_scene = load("res://player/player.tscn")
	var leveling = leveling_script.new()
	var player = player_scene.instantiate()
	root.add_child(leveling)
	root.add_child(player)
	player.current_health = player.max_health
	leveling.setup(player)

	assert(leveling.upgrades.has("soulHunger"))
	assert(leveling.upgrades.has("lightweight"))
	assert(leveling.upgrades.has("leaper"))
	assert(leveling.upgrades.soulHunger.rarity == "common")
	assert(leveling.upgrades.lightweight.rarity == "common")
	assert(leveling.upgrades.leaper.rarity == "common")
	assert(leveling.upgrades.soulHunger.values.size() == 8)
	assert(leveling.base.has("rollCooldown"))
	assert(leveling.base.has("rollSpeed"))

	leveling.apply("soulHunger", 5)
	assert(is_equal_approx(leveling.xp_multiplier, 1.5))
	leveling.apply("soulHunger", 8)
	assert(is_equal_approx(leveling.xp_multiplier, 1.74))
	var sum := 0
	for i in 10:
		sum += leveling._scaled_xp(1)
	# 1 * 1.74 * 0.92736 ≈ 1.614 per tick → 16 XP across 10 ticks.
	assert(sum == 16)

	leveling.apply("lightweight", 5)
	assert(is_equal_approx(player.roll_cooldown, leveling.base.rollCooldown * 0.4))

	leveling.apply("leaper", 5)
	assert(is_equal_approx(player.roll_speed, leveling.base.rollSpeed * 1.75))
	assert(is_equal_approx(player.roll_speed * player.roll_duration, 70.0))

	var seen := {}
	for i in 300:
		var id: String = leveling.pickUpgrade([])
		if id != "":
			seen[id] = true
	assert(seen.has("soulHunger"))
	assert(seen.has("lightweight"))
	assert(seen.has("leaper"))

	print("COMMON ABILITIES CHECKS PASSED")
	quit()
