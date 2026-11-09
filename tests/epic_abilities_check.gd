extends SceneTree

# Godot --headless --path . --script res://tests/epic_abilities_check.gd

func _initialize() -> void:
	check.call_deferred()


func check() -> void:
	var leveling_script = load("res://levels/leveling.gd")
	var player_scene = load("res://player/player.tscn")
	var enemy_scene = load("res://enemies/swarmer.tscn")
	var leveling = leveling_script.new()
	var player = player_scene.instantiate()
	root.add_child(leveling)
	root.add_child(player)
	player.current_health = player.max_health
	leveling.setup(player)

	assert(leveling.upgrades.has("bulletHeaven"))
	assert(leveling.upgrades.has("explosiveShot"))
	assert(leveling.upgrades.has("bloodRegen"))
	assert(leveling.upgrades.bloodRegen.rarity == "epic")
	assert(leveling.upgrades.bloodRegen.values == [2.0, 3.0, 4.0])
	assert(leveling.upgrades.bulletHeaven.values == [4, 3, 2])
	assert(leveling.upgrades.explosiveShot.values.size() == 4)

	leveling.grant("bloodRegen")
	assert(leveling.upgradeLevels.bloodRegen == 1)
	assert(player.active_rare_id == "")
	assert(not leveling.would_replace_rare("slash"))
	player.current_health = 1.0
	leveling.regenTimer = leveling.BLOOD_REGEN_INTERVAL
	leveling._process(0.0)
	assert(is_equal_approx(player.current_health, 3.0))
	leveling.grant("bloodRegen")
	assert(leveling.upgradeLevels.bloodRegen == 2)
	player.current_health = 1.0
	leveling.regenTimer = leveling.BLOOD_REGEN_INTERVAL
	leveling._process(0.0)
	assert(is_equal_approx(player.current_health, 4.0))
	leveling.grant("bloodRegen")
	assert(leveling.upgradeLevels.bloodRegen == 3)
	player.current_health = 1.0
	player.max_health = 10.0
	leveling.regenTimer = leveling.BLOOD_REGEN_INTERVAL
	leveling._process(0.0)
	assert(is_equal_approx(player.current_health, 5.0))

	leveling.grant("bulletHeaven")
	assert(player.bullet_heaven_interval == 4)
	leveling.grant("bulletHeaven")
	assert(player.bullet_heaven_interval == 3)
	leveling.grant("bulletHeaven")
	assert(player.bullet_heaven_interval == 2)

	leveling.grant("explosiveShot")
	assert(is_equal_approx(player.explosion_damage_ratio, 0.5))
	leveling.grant("explosiveShot")
	assert(is_equal_approx(player.explosion_damage_ratio, 0.6))
	leveling.grant("explosiveShot")
	assert(is_equal_approx(player.explosion_damage_ratio, 0.7))
	leveling.grant("explosiveShot")
	assert(is_equal_approx(player.explosion_damage_ratio, 0.8))

	# Explosive splash damages neighbors, not the primary target twice.
	var primary = enemy_scene.instantiate()
	var neighbor = enemy_scene.instantiate()
	root.add_child(primary)
	root.add_child(neighbor)
	primary.global_position = Vector2(200, 200)
	neighbor.global_position = Vector2(220, 200)
	var primary_hp: float = primary.current_health
	var neighbor_hp: float = neighbor.current_health

	var bullet_script = load("res://projectiles/bullet.gd")
	var bullet = bullet_script.new()
	root.add_child(bullet)
	bullet.damage = 2.0
	bullet.explosive = true
	bullet.explosion_damage_ratio = 0.5
	bullet.explosion_radius = 40.0
	bullet.global_position = primary.global_position
	bullet._explode_around(primary)
	assert(is_equal_approx(primary.current_health, primary_hp))
	assert(neighbor.current_health < neighbor_hp)
	assert(is_equal_approx(neighbor.current_health, neighbor_hp - 1.0))

	# Heaven beams inherit pierce / explosive / multishot from the player.
	player.bullet_pierce = 2
	player.explosion_damage_ratio = 0.5
	player.projectile_count = 3
	var fake_parent := Node2D.new()
	root.add_child(fake_parent)
	player._shoot_heaven_beams(fake_parent, Vector2.ZERO, Vector2.RIGHT, -deg_to_rad(10.0))
	assert(fake_parent.get_child_count() == 3)
	var beam = fake_parent.get_child(0)
	assert(beam.pierce == 2)
	assert(beam.explosive)
	assert(is_equal_approx(beam.explosion_damage_ratio, 0.5))
	assert(beam.max_bounces == 3)

	print("EPIC ABILITIES CHECKS PASSED")
	quit()
