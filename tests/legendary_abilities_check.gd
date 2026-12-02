extends SceneTree

# Godot --headless --path . --script res://tests/legendary_abilities_check.gd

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

	assert(leveling.upgrades.has("divineAscension"))
	assert(leveling.upgrades.has("secondChance"))
	assert(leveling.upgrades.divineAscension.rarity == "legendary")
	assert(leveling.upgrades.secondChance.rarity == "legendary")
	assert(leveling.rarityWeights.has("legendary"))
	leveling.level = 25
	assert(leveling.rarity_weights().has("legendary"))
	leveling.level = 1
	assert(not leveling.rarity_weights().has("legendary"))
	assert(leveling.rarity_weights().common == 100)

	leveling.grant("strength")
	leveling.grant("strength")
	assert(leveling.upgradeLevels.strength == 2)
	assert(is_equal_approx(player.damageMultiplier, 1.32))

	leveling.grant("freeze")
	assert(leveling.upgradeLevels.freeze == 1)
	assert(player.active_rare_id == "freeze")
	leveling.grant("ashNova")
	assert(leveling.upgradeLevels.ashNova == 1)
	assert(is_equal_approx(player.ash_nova_knockback, 156.0))

	leveling.grant("splitGaze")
	assert(leveling.upgradeLevels.splitGaze == 1)
	assert(player.projectile_count == 2)

	leveling.grant("divineAscension")
	assert(leveling.upgradeLevels.strength == 3)
	assert(is_equal_approx(player.damageMultiplier, 1.45))
	assert(leveling.upgradeLevels.freeze == 2)
	assert(is_equal_approx(player.freeze_duration, 3.5))
	assert(leveling.upgradeLevels.ashNova == 2)
	assert(is_equal_approx(player.ash_nova_damage, 4.0))
	assert(is_equal_approx(player.ash_nova_knockback, 192.0))
	# Epics are not bumped.
	assert(leveling.upgradeLevels.splitGaze == 1)
	assert(player.projectile_count == 2)
	# Unowned commons stay unowned.
	assert(not leveling.upgradeLevels.has("harvester"))

	# Cap at the ability's own max rank.
	leveling.remove_upgrade("freeze")
	leveling.grant("emergencyHeal")
	leveling.upgradeLevels.emergencyHeal = 5
	leveling.apply("emergencyHeal", 5)
	leveling._apply_divine_ascension()
	assert(leveling.upgradeLevels.emergencyHeal == 5)
	assert(not leveling.isAvailable("divineAscension"))

	# Second Chance revive + return to pool.
	leveling.grant("secondChance")
	assert(player.has_second_chance)
	assert(leveling.upgradeLevels.has("secondChance"))
	player.current_health = 1.0
	player._hit_invuln_time_remaining = 0.0
	player._roll_invuln_time_remaining = 0.0
	player._shield_time_remaining = 0.0
	player.take_damage(100.0)
	assert(not player._is_dead)
	assert(is_equal_approx(player.current_health, player.max_health * 0.7))
	assert(not player.has_second_chance)
	assert(not leveling.upgradeLevels.has("secondChance"))
	assert(leveling.isAvailable("secondChance"))

	# Without the legendary, death sticks.
	player._hit_invuln_time_remaining = 0.0
	player.take_damage(100.0)
	assert(player._is_dead)

	print("LEGENDARY ABILITIES CHECKS PASSED")
	quit()
