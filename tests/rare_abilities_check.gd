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

	assert(leveling.upgrades.has("emergencyHeal"))
	assert(leveling.upgrades.has("guardianShield"))
	assert(leveling.upgrades.emergencyHeal.rarity == "rare")
	assert(leveling.upgrades.guardianShield.rarity == "rare")

	leveling.grant("emergencyHeal")
	assert(leveling.get_owned_rare() == "emergencyHeal")
	assert(player.active_rare_id == "emergencyHeal")
	assert(is_equal_approx(player.emergency_heal_amount, 5.0))
	assert(is_equal_approx(player.rare_cooldown, 90.0))
	assert(leveling.would_replace_rare("guardianShield"))
	assert(not leveling.would_replace_rare("emergencyHeal"))

	player.current_health = 1.0
	player._try_emergency_heal()
	assert(is_equal_approx(player.current_health, 5.0))
	assert(player._rare_cooldown_remaining > 0.0)

	leveling.grant("emergencyHeal")
	assert(is_equal_approx(player.emergency_heal_amount, 10.0))
	assert(is_equal_approx(player.rare_cooldown, 80.0))
	assert(leveling.upgradeLevels.emergencyHeal == 2)

	leveling.grant("guardianShield")
	assert(leveling.get_owned_rare() == "guardianShield")
	assert(not leveling.upgradeLevels.has("emergencyHeal"))
	assert(player.active_rare_id == "guardianShield")
	assert(is_equal_approx(player.emergency_heal_amount, 0.0))
	assert(is_equal_approx(player.guardian_shield_duration, 2.0))
	assert(is_equal_approx(player.rare_cooldown, 30.0))

	player._rare_cooldown_remaining = 0.0
	player._try_guardian_shield()
	assert(player._shield_time_remaining > 0.0)
	assert(player.is_invulnerable())
	assert(player._shield_aura != null and player._shield_aura.visible)
	var health_before: float = player.current_health
	player.take_damage(3.0)
	assert(is_equal_approx(player.current_health, health_before))

	leveling.grant("slash")
	assert(leveling.get_owned_rare() == "slash")
	assert(player.has_slash)
	assert(player.active_rare_id == "slash")
	assert(is_equal_approx(player.guardian_shield_duration, 0.0))
	assert(player._shield_time_remaining <= 0.0)

	# Blood Regen is epic/passive and must not occupy the rare slot.
	assert(leveling.upgrades.bloodRegen.rarity == "epic")
	leveling.grant("bloodRegen")
	assert(leveling.get_owned_rare() == "slash")
	assert(player.active_rare_id == "slash")
	assert(leveling.upgradeLevels.bloodRegen == 1)

	for id in ["cinderAura", "boneDarts", "seekingShard"]:
		assert(leveling.upgrades.has(id))
		assert(leveling.upgrades[id].rarity == "rare")
		assert(leveling.upgrades[id].get("passive", false))
		assert(leveling.is_passive_rare(id))

	# Passives stack with each other and with the active rare.
	leveling.grant("cinderAura")
	assert(leveling.get_owned_rare() == "slash")
	assert(player.active_rare_id == "slash")
	assert(player.has_slash)
	assert(player._cinder_aura != null)
	assert(is_equal_approx(player._cinder_aura.radius, 44.0))
	assert(is_equal_approx(player._cinder_aura.damage, 0.9))
	assert(not leveling.would_replace_rare("cinderAura"))
	assert(leveling.get_replaced_upgrade("boneDarts") == "")

	leveling.grant("cinderAura")
	assert(leveling.upgradeLevels.cinderAura == 2)
	assert(is_equal_approx(player._cinder_aura.radius, 55.0))
	assert(is_equal_approx(player._cinder_aura.damage, 1.2))

	leveling.grant("boneDarts")
	assert(leveling.upgradeLevels.has("cinderAura"))
	assert(player._cinder_aura != null)
	assert(leveling.get_owned_rare() == "slash")
	assert(is_equal_approx(player.bone_dart_interval, 1.35))
	assert(is_equal_approx(player.bone_dart_damage, 1.0))
	assert(player.bone_dart_count == 1)
	player._fire_bone_darts()
	var darts := 0
	for child in root.get_children():
		if child.get_script() == load("res://projectiles/bone_dart.gd"):
			darts += 1
	assert(darts == 2)

	leveling.grant("seekingShard")
	assert(leveling.upgradeLevels.has("cinderAura"))
	assert(leveling.upgradeLevels.has("boneDarts"))
	assert(player.bone_dart_interval > 0.0)
	assert(is_equal_approx(player.seeking_shard_damage, 1.5))
	assert(is_equal_approx(player.seeking_shard_interval, 0.4167))
	assert(leveling.get_owned_rare() == "slash")

	leveling.grant("seekingShard")
	assert(is_equal_approx(player.seeking_shard_interval, 0.3333))
	assert(is_equal_approx(player.seeking_shard_damage, 1.8))

	print("RARE ABILITIES CHECKS PASSED")
	quit()
