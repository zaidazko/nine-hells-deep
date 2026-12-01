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
	assert(leveling.upgrades.has("shotgun"))
	assert(leveling.upgrades.has("haloShards"))
	assert(leveling.upgrades.has("harvester"))
	assert(leveling.upgrades.bloodRegen.rarity == "epic")
	assert(leveling.upgrades.bloodRegen.values == [1.0, 2.0, 3.0, 4.0])
	assert(leveling.upgrades.bulletHeaven.values == [4, 3, 2])
	assert(leveling.upgrades.shotgun.values == [6, 8, 10, 12])
	assert(leveling.upgrades.splitGaze.values == [2, 3, 4, 5])
	assert(leveling.upgrades.haloShards.values == [[2, 52.0], [4, 52.0], [6, 52.0], [8, 52.0]])
	assert(leveling.upgrades.explosiveShot.values.size() == 5)
	assert(leveling.upgrades.piercingStare.values == [1, 2, 3, 4])
	assert(is_equal_approx(load("res://projectiles/heaven_beam.gd").new().damage, 4.0))

	leveling.grant("bloodRegen")
	assert(leveling.upgradeLevels.bloodRegen == 1)
	assert(player.active_rare_id == "")
	assert(not leveling.would_replace_rare("slash"))
	player.current_health = 1.0
	leveling.regenTimer = leveling.BLOOD_REGEN_INTERVAL
	leveling._process(0.0)
	assert(is_equal_approx(player.current_health, 2.0))
	leveling.grant("bloodRegen")
	assert(leveling.upgradeLevels.bloodRegen == 2)
	player.current_health = 1.0
	leveling.regenTimer = leveling.BLOOD_REGEN_INTERVAL
	leveling._process(0.0)
	assert(is_equal_approx(player.current_health, 3.0))
	leveling.grant("bloodRegen")
	assert(leveling.upgradeLevels.bloodRegen == 3)
	player.current_health = 1.0
	player.max_health = 10.0
	leveling.regenTimer = leveling.BLOOD_REGEN_INTERVAL
	leveling._process(0.0)
	assert(is_equal_approx(player.current_health, 4.0))
	leveling.grant("bloodRegen")
	assert(leveling.upgradeLevels.bloodRegen == 4)
	player.current_health = 1.0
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
	assert(is_equal_approx(player.explosion_damage_ratio, 0.35))
	leveling.grant("explosiveShot")
	assert(is_equal_approx(player.explosion_damage_ratio, 0.5))
	leveling.grant("explosiveShot")
	assert(is_equal_approx(player.explosion_damage_ratio, 0.6))
	leveling.grant("explosiveShot")
	assert(is_equal_approx(player.explosion_damage_ratio, 0.7))
	leveling.grant("explosiveShot")
	assert(is_equal_approx(player.explosion_damage_ratio, 0.8))

	# Shotgun replaces Split Gaze and halves fire rate; stacks with explosive/heaven.
	leveling.grant("splitGaze")
	assert(player.projectile_count == 2)
	assert(leveling.would_replace_upgrade("shotgun"))
	leveling.grant("shotgun")
	assert(not leveling.upgradeLevels.has("splitGaze"))
	assert(leveling.upgradeLevels.shotgun == 1)
	assert(player.projectile_count == 6)
	assert(player.shotgun_active)
	assert(is_equal_approx(player.shotgun_fire_rate_mult, 0.35))
	assert(is_equal_approx(player.effective_fire_rate(), player.fire_rate * 0.35))
	assert(player.SHOTGUN_BURST_DELAY > 0.0)
	assert(is_equal_approx(player.explosion_damage_ratio, 0.8))
	assert(player.bullet_heaven_interval == 2)
	leveling.grant("shotgun")
	assert(player.projectile_count == 8)
	leveling.grant("splitGaze")
	assert(not leveling.upgradeLevels.has("shotgun"))
	assert(leveling.upgradeLevels.splitGaze == 1)
	assert(player.projectile_count == 2)
	assert(is_equal_approx(player.shotgun_fire_rate_mult, 1.0))

	leveling.grant("haloShards")
	assert(leveling.upgradeLevels.haloShards == 1)
	assert(player.get_node_or_null("HaloShards") != null)
	assert(player._halo_shards.shard_count == 2)
	assert(is_equal_approx(player._halo_shards.orbit_radius, 52.0))
	leveling.grant("haloShards")
	assert(player._halo_shards.shard_count == 4)
	assert(is_equal_approx(player._halo_shards.orbit_radius, 52.0))
	leveling.grant("haloShards")
	assert(player._halo_shards.shard_count == 6)
	assert(is_equal_approx(player._halo_shards.orbit_radius, 52.0))
	leveling.grant("haloShards")
	assert(player._halo_shards.shard_count == 8)
	assert(is_equal_approx(player._halo_shards.orbit_radius, 52.0))
	# Shotgun fires a sequential stream along the aim axis.
	assert(player.SHOTGUN_BURST_DELAY > 0.0)
	assert(player.shotgun_active == false)

	leveling.grant("harvester")
	assert(is_equal_approx(player.xp_magnet_multiplier, 1.2))
	assert(is_equal_approx(leveling.xp_multiplier, 1.1))
	leveling.grant("harvester")
	assert(is_equal_approx(player.xp_magnet_multiplier, 1.4))
	assert(is_equal_approx(leveling.xp_multiplier, 1.2))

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
