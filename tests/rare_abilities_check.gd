extends SceneTree

# Godot --headless --path . --script res://tests/rare_abilities_check.gd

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

	assert(not leveling.upgrades.has("slash"))
	assert(not leveling.upgrades.has("guardianShield"))
	assert(leveling.upgrades.has("emergencyHeal"))
	assert(leveling.upgrades.has("ashNova"))
	assert(leveling.upgrades.has("freeze"))
	assert(leveling.upgrades.has("bloodPrice"))
	assert(leveling.upgrades.has("bloodlust"))
	assert(leveling.upgrades.has("aegis"))
	assert(leveling.upgrades.has("soulSiphon"))
	assert(leveling.upgrades.ashNova.get("passive", false))
	assert(leveling.upgrades.emergencyHeal.rarity == "rare")
	assert(leveling.upgrades.freeze.rarity == "rare")
	assert(leveling.upgrades.boneDarts.rarity == "common")
	assert(leveling.upgrades.seekingShard.rarity == "common")
	assert(leveling.upgrades.carrionCloud.rarity == "common")

	leveling.grant("emergencyHeal")
	assert(leveling.get_owned_rare() == "emergencyHeal")
	assert(player.active_rare_id == "emergencyHeal")
	assert(is_equal_approx(player.emergency_heal_amount, player.EMERGENCY_HEAL_RATIO))
	assert(is_equal_approx(player.rare_cooldown, 60.0))
	assert(leveling.would_replace_rare("freeze"))
	assert(not leveling.would_replace_rare("emergencyHeal"))

	player.max_health = 10.0
	player.current_health = 1.0
	player._try_emergency_heal()
	# 15% of 10 = 1.5 → rounds up to 2
	assert(is_equal_approx(player.current_health, 3.0))
	assert(player._rare_cooldown_remaining > 0.0)

	leveling.grant("emergencyHeal")
	assert(is_equal_approx(player.emergency_heal_amount, player.EMERGENCY_HEAL_RATIO))
	assert(is_equal_approx(player.rare_cooldown, 52.5))
	assert(leveling.upgradeLevels.emergencyHeal == 2)

	leveling.grant("freeze")
	assert(leveling.get_owned_rare() == "freeze")
	assert(not leveling.upgradeLevels.has("emergencyHeal"))
	assert(player.active_rare_id == "freeze")
	assert(is_equal_approx(player.emergency_heal_amount, 0.0))
	assert(is_equal_approx(player.freeze_duration, 3.0))
	assert(is_equal_approx(player.rare_cooldown, 20.0))

	# Epics must not occupy the rare slot.
	assert(leveling.upgrades.explosiveShot.rarity == "epic")
	leveling.grant("explosiveShot")
	assert(leveling.get_owned_rare() == "freeze")
	assert(player.active_rare_id == "freeze")
	assert(leveling.upgradeLevels.explosiveShot == 1)

	for id in ["ashNova", "cinderAura", "bloodlust", "aegis", "soulSiphon"]:
		assert(leveling.upgrades.has(id))
		assert(leveling.upgrades[id].rarity == "rare")
		assert(leveling.upgrades[id].get("passive", false))
		assert(leveling.is_passive_rare(id))

	# Passives stack with each other and with the active rare.
	leveling.grant("cinderAura")
	assert(leveling.get_owned_rare() == "freeze")
	assert(player.active_rare_id == "freeze")
	assert(player._cinder_aura != null)
	assert(is_equal_approx(player._cinder_aura.radius, 44.0))
	assert(is_equal_approx(player._cinder_aura.damage, 0.9))
	assert(not leveling.would_replace_rare("cinderAura"))

	leveling.grant("cinderAura")
	assert(leveling.upgradeLevels.cinderAura == 2)
	assert(is_equal_approx(player._cinder_aura.radius, 55.0))
	assert(is_equal_approx(player._cinder_aura.damage, 1.2))

	leveling.grant("bloodlust")
	assert(is_equal_approx(player.bloodlust_per_hp, 0.04))
	player.current_health = player.max_health - 2.0
	assert(is_equal_approx(player.combat_damage_multiplier(), player.damageMultiplier * 1.08))

	leveling.grant("aegis")
	assert(player.aegis_ready)
	assert(is_equal_approx(player.aegis_regen_time, 40.0))
	player._shield_time_remaining = 0.0
	var hp_before_aegis: float = player.current_health
	player.take_damage(2.0)
	assert(is_equal_approx(player.current_health, hp_before_aegis))
	assert(not player.aegis_ready)
	assert(is_equal_approx(player._aegis_regen_remaining, 40.0))

	leveling.grant("soulSiphon")
	assert(is_equal_approx(player.soul_siphon_chance, 0.15))

	leveling.grant("ashNova")
	assert(leveling.get_owned_rare() == "freeze")
	assert(is_equal_approx(player.ash_nova_damage, 3.0))
	assert(is_equal_approx(player.ash_nova_knockback, 156.0))
	assert(is_zero_approx(player._ash_nova_cd_remaining))
	# Ready nova fires on hit, then starts the 30s recharge.
	player._hit_invuln_time_remaining = 0.0
	player._shield_time_remaining = 0.0
	player.clear_aegis()
	var hp_before_nova: float = player.current_health
	player.take_damage(1.0)
	assert(is_equal_approx(player.current_health, hp_before_nova - 1.0))
	assert(is_equal_approx(player._ash_nova_cd_remaining, player.ASH_NOVA_RECHARGE))
	player.take_damage(1.0)
	assert(is_equal_approx(player._ash_nova_cd_remaining, player.ASH_NOVA_RECHARGE))

	leveling.grant("bloodPrice")
	assert(player.active_rare_id == "bloodPrice")
	assert(is_equal_approx(player.blood_price_radius, 70.0))
	player.current_health = player.max_health
	player._rare_cooldown_remaining = 0.0
	var fodder: Node = load("res://enemies/swarmer.tscn").instantiate()
	fodder.position = player.position + Vector2(20, 0)
	root.add_child(fodder)
	var boss: Node = load("res://enemies/black_knight.tscn").instantiate()
	boss.position = player.position + Vector2(24, 0)
	root.add_child(boss)
	var hp_before_price: float = player.current_health
	var boss_hp: float = boss.current_health
	player._try_blood_price()
	assert(is_equal_approx(player.current_health, hp_before_price - player.max_health * 0.20))
	assert(fodder.current_health <= 0.0)
	assert(is_equal_approx(boss.current_health, boss_hp))
	assert(player._rare_cooldown_remaining > 0.0)

	print("RARE ABILITIES CHECKS PASSED")
	quit()
