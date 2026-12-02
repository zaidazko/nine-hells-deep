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

	assert(leveling.upgrades.has("harvester"))
	assert(leveling.upgrades.has("lightweight"))
	assert(not leveling.upgrades.has("leaper"))
	assert(not leveling.upgrades.has("soulHunger"))
	assert(not leveling.upgrades.has("soulReach"))
	assert(not leveling.upgrades.has("speedBoost"))
	assert(not leveling.upgrades.has("bloodRegen"))
	assert(leveling.upgrades.harvester.rarity == "common")
	assert(leveling.upgrades.lightweight.rarity == "common")
	assert(leveling.upgrades.boneDarts.rarity == "common")
	assert(leveling.upgrades.seekingShard.rarity == "common")
	assert(leveling.upgrades.carrionCloud.rarity == "common")
	assert(leveling.upgrades.harvester.values.size() == 8)
	assert(leveling.upgrades.lightweight.values.size() == 8)
	assert(leveling.has_secret("quickHands"))
	assert(leveling.has_secret("strength"))
	assert(leveling.has_secret("vitality"))
	assert(leveling.has_secret("harvester"))
	assert(leveling.has_secret("lightweight"))
	assert(leveling.max_rank("quickHands") == 9)
	assert(leveling.max_rank("lightweight") == 9)
	assert(leveling.base.has("rollCooldown"))
	assert(leveling.base.has("rollSpeed"))

	leveling.apply("harvester", 5)
	assert(is_equal_approx(leveling.xp_multiplier, 1.5))
	assert(is_equal_approx(player.xp_magnet_multiplier, 2.0))
	leveling.apply("harvester", 8)
	assert(is_equal_approx(leveling.xp_multiplier, 1.74))
	assert(is_equal_approx(player.xp_magnet_multiplier, 2.8))
	assert(player.instant_kill_xp == false)
	var sum := 0
	for i in 10:
		sum += leveling._scaled_xp(1)
	# 1 * 1.74 * 0.5796 ≈ 1.009 per tick → 10 XP across 10 ticks.
	assert(sum == 10)

	leveling.apply("lightweight", 5)
	assert(is_equal_approx(player.roll_cooldown, leveling.base.rollCooldown * 0.625))
	assert(is_equal_approx(player.roll_speed, leveling.base.rollSpeed * 1.75))
	assert(is_equal_approx(player.movement_speed, leveling.base.speed * 1.5))
	assert(is_equal_approx(player.roll_speed * player.roll_duration, 70.0))
	assert(player.phantom_barrage_unlocked == false)

	# Bone Darts: even ring around aim (2 → 6).
	leveling.grant("boneDarts")
	assert(is_equal_approx(player.bone_dart_interval, 1.20))
	assert(is_equal_approx(player.bone_dart_damage, 1.0))
	assert(player.bone_dart_count == 2)
	player._fire_bone_darts()
	var darts := 0
	for child in root.get_children():
		if child.get_script() == load("res://projectiles/bone_dart.gd"):
			darts += 1
	assert(darts == 2)
	leveling.grant("boneDarts")
	assert(player.bone_dart_count == 3)
	leveling.grant("boneDarts")
	assert(player.bone_dart_count == 4)

	# Seeking Shard: faster cadence, multi-shot at later ranks, scales with fire rate.
	# Damage is fixed at 30% of main bullet (via roll_outgoing_damage).
	leveling.grant("seekingShard")
	assert(is_equal_approx(player.seeking_shard_interval, 0.22))
	assert(player.seeking_shard_count == 1)
	assert(is_equal_approx(player.MAIN_BULLET_BASE_DAMAGE * player.SEEKING_SHARD_DAMAGE_RATIO, 0.6))
	leveling.grant("seekingShard")
	leveling.grant("seekingShard")
	assert(player.seeking_shard_count == 2)
	assert(is_equal_approx(player.seeking_shard_interval, 0.14))
	for _i in 2:
		leveling.grant("seekingShard")
	assert(player.seeking_shard_count == 3)
	assert(is_equal_approx(player.seeking_shard_interval, 0.07))

	# Carrion Cloud: range-only upgrades, fixed slow.
	leveling.grant("carrionCloud")
	assert(player._carrion_cloud != null)
	assert(is_equal_approx(player._carrion_cloud.slow_amount, 0.55))
	assert(is_equal_approx(player._carrion_cloud.aura_radius, 40.0))
	leveling.grant("carrionCloud")
	assert(is_equal_approx(player._carrion_cloud.slow_amount, 0.55))
	assert(is_equal_approx(player._carrion_cloud.aura_radius, 55.0))

	# Secret MAX ranks.
	for _i in 8:
		leveling.grant("quickHands")
	assert(leveling.upgradeLevels.quickHands == 8)
	assert(leveling.isAvailable("quickHands"))
	leveling.grant("quickHands")
	assert(leveling.upgradeLevels.quickHands == 9)
	assert(is_equal_approx(player.fire_rate, leveling.base.fireRate * 4.0))
	assert(is_equal_approx(player.machine_gun_damage_mult, 0.5))
	assert(leveling.display_name_for("quickHands", 9) == "Machine Gun")

	for _i in 8:
		leveling.grant("strength")
	leveling.grant("strength")
	assert(is_equal_approx(player.crit_chance, 0.10))
	assert(is_equal_approx(player.crit_damage_multiplier, 3.0))
	assert(leveling.display_name_for("strength", 9) == "Deadeye")

	for _i in 8:
		leveling.grant("vitality")
	leveling.grant("vitality")
	assert(is_equal_approx(player.blood_regen_amount, 1.0))
	player.current_health = 1.0
	leveling.regenTimer = leveling.BLOOD_REGEN_INTERVAL
	leveling._process(0.0)
	assert(is_equal_approx(player.current_health, 2.0))
	assert(leveling.display_name_for("vitality", 9) == "Blood Regen")

	for _i in 9:
		leveling.grant("harvester")
	assert(leveling.upgradeLevels.harvester == 9)
	assert(player.instant_kill_xp == true)
	assert(leveling.display_name_for("harvester", 9) == "Soul Reach")

	for _i in 9:
		leveling.grant("lightweight")
	assert(leveling.upgradeLevels.lightweight == 9)
	assert(player.phantom_barrage_unlocked == true)
	assert(leveling.display_name_for("lightweight", 9) == "Phantom Barrage")
	assert(leveling.display_text_for("lightweight", 9) == "For 4 seconds\n4x Speed\n2x Fire rate\nInvincibility\n25s CD")
	var pre_phantom_fire: float = player.effective_fire_rate()
	# First dodge is still a normal Lightweight roll.
	player._try_start_roll(Vector2.RIGHT)
	assert(player._is_rolling())
	assert(not player._is_phantom_barraging())
	# Second dodge mid-roll activates Phantom Barrage.
	player._try_start_roll(Vector2.RIGHT)
	assert(player._is_phantom_barraging())
	assert(not player._is_rolling())
	assert(player.is_invulnerable())
	assert(is_equal_approx(player.effective_fire_rate(), pre_phantom_fire * 2.0))
	assert(is_equal_approx(player._phantom_barrage_time_remaining, 4.0))
	assert(is_zero_approx(player._phantom_barrage_cooldown_remaining))
	player.end_phantom_barrage()
	assert(not player._is_phantom_barraging())
	assert(is_equal_approx(player._phantom_barrage_cooldown_remaining, 25.0))
	# While phantom is on cooldown, dodge stays a normal roll.
	player._roll_cooldown_remaining = 0.0
	player._try_start_roll(Vector2.RIGHT)
	assert(player._is_rolling())
	player._try_start_roll(Vector2.RIGHT)
	assert(player._is_rolling())
	assert(not player._is_phantom_barraging())

	# Force the Machine Gun offer by maxing every other card.
	for id in leveling.upgrades.keys():
		if id == "quickHands":
			continue
		leveling.upgradeLevels[id] = leveling.max_rank(id)
	leveling.upgradeLevels.quickHands = 8
	leveling.pendingLevelUps = 1
	var offered: Array = []
	leveling.choicesReady.connect(func(choices: Array) -> void:
		offered.clear()
		offered.append_array(choices)
	, CONNECT_ONE_SHOT)
	leveling.offerChoices()
	assert(offered.size() == 1)
	var secret_choice: Dictionary = offered[0]
	assert(secret_choice.get("id") == "quickHands")
	assert(bool(secret_choice.get("is_secret", false)))
	assert(secret_choice.get("name") == "Machine Gun")
	assert(secret_choice.get("card_rarity") == "common_max")
	assert(secret_choice.get("tag") == "COMMON MAX")
	assert(int(secret_choice.get("level", 0)) == 9)
	assert(int(secret_choice.get("maxLevel", 0)) == 9)

	var seen := {}
	for i in 300:
		var id: String = leveling.pickUpgrade([])
		if id != "":
			seen[id] = true
	assert(seen.has("harvester") or not leveling.isAvailable("harvester"))
	assert(seen.has("lightweight") or not leveling.isAvailable("lightweight"))

	print("COMMON ABILITIES CHECKS PASSED")
	quit()
