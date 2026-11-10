extends CharacterBody2D

signal health_changed(current: float, maximum: float)
signal died
signal rare_unlocked
signal coins_changed(total: int)
signal ability_announced(text: String, color: Color)

const BULLET_SCENE := preload("res://projectiles/bullet.tscn")
const HEAVEN_BEAM_SCENE := preload("res://projectiles/heaven_beam.tscn")
const SLASH_SCENE := preload("res://abilities/slash.tscn")
const SHIELD_AURA_SCRIPT := preload("res://player/shield_aura.gd")
const HALO_SHARDS_SCRIPT := preload("res://player/halo_shards.gd")
const LEVELING := preload("res://levels/leveling.gd")
const DEFAULT_SPREAD_DEGREES := 10.0
## Tiny stagger so pellets read as a messy blast, not one sprite.
const SHOTGUN_BURST_DELAY := 0.012
const SHOTGUN_CONE_DEGREES := 18.0
const SHOTGUN_RECOIL := 110.0
## Barely nudge enemies so pellets don't shove packs around.
const SHOTGUN_PELLET_KNOCKBACK := 18.0
const SHOTGUN_SHAKE := 3.4
const ROLL_SPRITE_ALPHA := 0.55
const SHIELD_MODULATE := Color(0.55, 0.95, 1.35)
const RARE_ANNOUNCE_COLOR := Color(0.373, 0.816, 0.91)
const LEGENDARY_ANNOUNCE_COLOR := Color(1.0, 0.82, 0.28)
const LONG_RARE_COOLDOWN := 15.0
const WORLD_LAYER := 1
const ENEMY_BODY_LAYER := 6
## The Styx; only the player collides with it, flying demons cross freely.
const WATER_LAYER := 7
## Rocks and low props: bodies collide, bullets fly over.
const COVER_LAYER := 8
## Player body layer. Cleared while rolling so enemies can't catch on us.
const PLAYER_BODY_LAYER := 9
## Where the feet touch the ground, matching the drop shadow.
const FOOT_OFFSET := Vector2(-1, 11)

@export var max_health: float = 5.0
@export var movement_speed: float = 120.0
@export_range(0.1, 30.0, 0.1, "or_greater") var fire_rate: float = 4.0 
@export var roll_speed: float = 200.0
@export var roll_duration: float = 0.2
@export var roll_cooldown: float = 0.45
@export var invulnerability_duration: float = 0.2
@export var hit_invulnerability_duration: float = 0.5
@export var hit_flash_duration: float = 0.15
## Values above 1 brighten that channel, so this tints the sprite a vivid red.
@export var hit_flash_color := Color(2.5, 0.35, 0.35)
@export var hit_knockback_strength: float = 100.0
@export var knockback_decay: float = 450.0
@export var slash_cooldown: float = 1.0
@export var slash_distance: float = 36.0
## Distance walked between footprints.
@export var footstep_spacing: float = 10.0
@export var footprint_color := Color(0.05, 0.04, 0.07, 0.6)
@export var footprint_fade_time: float = 1.5

@onready var animated_sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var companion: Node2D = $Companion
@onready var hurtbox: Area2D = $Hurtbox
@onready var body_shape: CollisionShape2D = $CollisionShape2D

var current_health: float
var coins := 0
var facing_direction := Vector2.DOWN
var fire_cooldown := 0.0
var last_move_direction := Vector2.DOWN
var _roll_direction := Vector2.DOWN
var _roll_time_remaining: float = 0.0
var _roll_cooldown_remaining: float = 0.0
var _roll_invuln_time_remaining: float = 0.0
var _hit_invuln_time_remaining: float = 0.0
var _flash_time_remaining: float = 0.0
var _knockback_velocity := Vector2.ZERO
var _sprite_modulate_rest: Color = Color.WHITE
var _is_dead: bool = false
var has_slash: bool = false
var active_rare_id := ""
var rare_cooldown: float = 0.0
var _rare_cooldown_remaining: float = 0.0
var emergency_heal_amount: float = 0.0
var guardian_shield_duration: float = 0.0
var _shield_time_remaining: float = 0.0
var damageMultiplier:=1.0
var slash_damage_multiplier := 1.0
var projectile_count := 1
## Angle between neighboring bullets in a multishot fan.
var spread_degrees := DEFAULT_SPREAD_DEGREES
var bullet_pierce := 0
## 0 = off; otherwise fire Bullet Heaven beams every Nth volley (4 / 3 / 2).
var bullet_heaven_interval := 0
var explosion_damage_ratio := 0.0
var has_second_chance := false
## Shotgun slows fire rate while active; Split Gaze clears this back to 1.
var shotgun_fire_rate_mult := 1.0
var shotgun_active := false
var _shotgun_bursting := false
## Multiplier on XP orb magnet radius (Soul Reach).
var xp_magnet_multiplier := 1.0
var boon_fire_rate_mult := 1.0
var boon_speed_mult := 1.0
var boon_outgoing_mult := 1.0
var boon_damage_taken_mult := 1.0
var boon_roll_distance_mult := 1.0
var boon_roll_cd_mult := 1.0
var boon_coin_mult := 1.0
var boon_xp_mult := 1.0
var boon_extra_projectiles := 0
var _base_roll_speed := 200.0
var temp_speed_mult := 1.0
var temp_fire_mult := 1.0
var temp_buff_remaining := 0.0
var _own_fire_lock := 0.0
var _shots_fired := 0
var _step_distance: float = 0.0
var _step_side: float = 1.0
var _shield_aura: Node2D
var _halo_shards: Node2D
var _knives: Node2D
var _camera_shake_tween: Tween


func _ready() -> void:
	add_to_group("player")
	_base_roll_speed = roll_speed
	# Dedicated body layer so rolling can leave it without also leaving World tiles.
	collision_layer = 0
	set_collision_layer_value(PLAYER_BODY_LAYER, true)
	collision_mask = 0
	set_collision_mask_value(WORLD_LAYER, true)
	set_collision_mask_value(ENEMY_BODY_LAYER, true)
	set_collision_mask_value(WATER_LAYER, true)
	set_collision_mask_value(COVER_LAYER, true)
	current_health = max_health
	_sprite_modulate_rest = animated_sprite.modulate
	_shield_aura = SHIELD_AURA_SCRIPT.new()
	_shield_aura.position = Vector2(0, 4)
	add_child(_shield_aura)
	health_changed.emit(current_health, max_health)
	var boons := preload("res://player/boon_state.gd").new()
	boons.name = "BoonState"
	add_child(boons)


func get_rare_cooldown_remaining() -> float:
	return _rare_cooldown_remaining


func get_shield_time_remaining() -> float:
	return _shield_time_remaining


func _physics_process(delta: float) -> void:
	if _is_dead:
		velocity = Vector2.ZERO
		move_and_slide()
		return

	_update_flash(delta)

	var input_direction := Input.get_vector(
		"move_left",
		"move_right",
		"move_up",
		"move_down"
	)

	if not input_direction.is_zero_approx():
		last_move_direction = input_direction.normalized()

	if Input.is_action_just_pressed("roll"):
		_try_start_roll(input_direction)

	_knockback_velocity = _knockback_velocity.move_toward(Vector2.ZERO, knockback_decay * delta)

	if _is_rolling():
		velocity = _roll_direction * roll_speed * boon_roll_distance_mult + _knockback_velocity
	else:
		velocity = input_direction * movement_speed * boon_speed_mult * temp_speed_mult + _knockback_velocity

	var aim_direction := get_global_mouse_position() - global_position
	if not aim_direction.is_zero_approx():
		facing_direction = aim_direction.normalized()

	_process_shooting(delta)
	_rare_cooldown_remaining = maxf(_rare_cooldown_remaining - delta, 0.0)
	if Input.is_action_just_pressed("slash"):
		_try_active_rare()

	var animation_state := "run" if input_direction != Vector2.ZERO or _is_rolling() else "idle"
	_play_directional_animation(animation_state)

	_update_enemy_collision()
	var previous_position := global_position
	move_and_slide()
	_leave_footprints(global_position - previous_position, not input_direction.is_zero_approx())
	_update_timers(delta)


# Knockback alone doesn't count as walking, and rolls tumble rather than step.
func _leave_footprints(moved: Vector2, walking: bool) -> void:
	if not walking or _is_rolling() or moved.is_zero_approx():
		return
	_step_distance += moved.length()
	if _step_distance < footstep_spacing:
		return
	_step_distance = 0.0
	_step_side = -_step_side
	var footprint_parent := get_tree().current_scene
	if footprint_parent == null:
		return

	var footprint := ColorRect.new()
	footprint.size = Vector2(2, 2)
	footprint.color = footprint_color
	footprint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	footprint.z_as_relative = false
	footprint.z_index = -1
	var side_offset := moved.normalized().orthogonal() * 2.0 * _step_side
	footprint.position = footprint_parent.to_local(global_position + FOOT_OFFSET + side_offset)
	footprint_parent.add_child(footprint)
	var fade := footprint.create_tween()
	fade.tween_property(footprint, "modulate:a", 0.0, footprint_fade_time).set_delay(footprint_fade_time * 0.5)
	fade.tween_callback(footprint.queue_free)


func unlock_rare(id: String) -> void:
	var previous := active_rare_id
	active_rare_id = id
	has_slash = id == "slash"
	if previous != id:
		rare_unlocked.emit()


func clear_rare() -> void:
	active_rare_id = ""
	has_slash = false
	slash_damage_multiplier = 1.0
	slash_cooldown = 1.0
	rare_cooldown = 0.0
	_rare_cooldown_remaining = 0.0
	emergency_heal_amount = 0.0
	guardian_shield_duration = 0.0
	if _shield_time_remaining > 0.0:
		_shield_time_remaining = 0.0
		_apply_shield_visual(false)
		_restore_hurtbox_if_clear()


func add_coins(amount: int) -> void:
	if amount <= 0 or _is_dead:
		return
	coins += amount
	coins_changed.emit(coins)


func add_max_health(amount: float) -> void:
	max_health += amount
	current_health = max_health
	health_changed.emit(current_health, max_health)


func _try_active_rare() -> void:
	match active_rare_id:
		"slash":
			_try_slash()
		"emergencyHeal":
			_try_emergency_heal()
		"guardianShield":
			_try_guardian_shield()


func _try_slash() -> void:
	if active_rare_id != "slash" or _is_dead or _rare_cooldown_remaining > 0.0:
		return
	var attack_parent := get_tree().current_scene
	if attack_parent == null:
		return
	var aim_direction := get_global_mouse_position() - global_position
	if aim_direction.is_zero_approx():
		aim_direction = facing_direction
	aim_direction = aim_direction.normalized()
	var slash := SLASH_SCENE.instantiate() as Area2D
	slash.setup(aim_direction)
	slash.damage *= damageMultiplier * slash_damage_multiplier * boon_outgoing_mult
	# Place before adding so physics never sees the attack at the origin.
	slash.position = attack_parent.to_local(global_position + aim_direction * slash_distance)
	attack_parent.add_child(slash)
	_rare_cooldown_remaining = rare_cooldown


func _try_emergency_heal() -> void:
	if active_rare_id != "emergencyHeal" or _is_dead or _rare_cooldown_remaining > 0.0:
		return
	if current_health >= max_health or emergency_heal_amount <= 0.0:
		return
	current_health = minf(current_health + emergency_heal_amount, max_health)
	health_changed.emit(current_health, max_health)
	_rare_cooldown_remaining = rare_cooldown
	_announce_long_rare_activation()


func _try_guardian_shield() -> void:
	if active_rare_id != "guardianShield" or _is_dead or _rare_cooldown_remaining > 0.0:
		return
	if _shield_time_remaining > 0.0 or guardian_shield_duration <= 0.0:
		return
	_shield_time_remaining = guardian_shield_duration
	_rare_cooldown_remaining = rare_cooldown
	_set_hurtbox_monitorable(false)
	_apply_shield_visual(true)
	_announce_long_rare_activation()


func announce_ability(text: String, color: Color) -> void:
	ability_announced.emit(text, color)


func _announce_long_rare_activation() -> void:
	if rare_cooldown <= LONG_RARE_COOLDOWN:
		return
	var data: Dictionary = LEVELING.upgrades.get(active_rare_id, {})
	var ability_name: String = str(data.get("name", active_rare_id))
	announce_ability("%s activated" % ability_name, RARE_ANNOUNCE_COLOR)


func take_damage(amount: float, hit_direction: Vector2 = Vector2.ZERO) -> void:
	if _is_dead or amount <= 0.0 or is_invulnerable():
		return
	amount *= boon_damage_taken_mult

	current_health = maxf(current_health - amount, 0.0)
	health_changed.emit(current_health, max_health)
	_play_hit_flash()
	_shake_camera_on_hit()
	_apply_hit_knockback(hit_direction)
	_start_hit_invulnerability(hit_invulnerability_duration)

	if current_health <= 0.0:
		if _try_second_chance():
			return
		sfx.play("playerDeath")
		_die()
	else:
		sfx.play( "playerHurt")


## Brief screen kick on damage; much lighter than boss slam shake.
func _shake_camera_on_hit() -> void:
	_shake_camera(2.0, 4, 0.03, 0.05)


func _shake_camera(max_strength: float, steps: int = 4, step_time: float = 0.03, settle_time: float = 0.05) -> void:
	var camera := get_node_or_null("Camera2D") as Camera2D
	if camera == null:
		camera = get_viewport().get_camera_2d()
	if camera == null:
		return
	if _camera_shake_tween != null and is_instance_valid(_camera_shake_tween):
		_camera_shake_tween.kill()
	_camera_shake_tween = camera.create_tween()
	for i in steps:
		var strength := max_strength * (1.0 - float(i) / float(maxi(steps, 1)))
		_camera_shake_tween.tween_property(
			camera,
			"offset",
			Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * strength,
			step_time
		)
	_camera_shake_tween.tween_property(camera, "offset", Vector2.ZERO, settle_time)


func hurt_from_own_fire(amount: float) -> void:
	if _is_dead or amount <= 0.0 or is_invulnerable() or _own_fire_lock > 0.0:
		return
	_own_fire_lock = 0.5
	current_health = maxf(current_health - amount, 0.0)
	health_changed.emit(current_health, max_health)
	if current_health <= 0.0:
		if _try_second_chance():
			return
		sfx.play("playerDeath")
		_die()
	else:
		sfx.play("playerHurt")


func is_invulnerable() -> bool:
	return (
		_roll_invuln_time_remaining > 0.0
		or _hit_invuln_time_remaining > 0.0
		or _shield_time_remaining > 0.0
	)


func _is_rolling() -> bool:
	return _roll_time_remaining > 0.0


# leaper and roll-distance boons. cooldown buffs do not count.
func roll_distance_ratio() -> float:
	return roll_speed * boon_roll_distance_mult / maxf(_base_roll_speed, 1.0)


func _try_start_roll(input_direction: Vector2) -> void:
	if _is_dead or _is_rolling() or _roll_cooldown_remaining > 0.0:
		return

	if not input_direction.is_zero_approx():
		_roll_direction = input_direction.normalized()
	else:
		_roll_direction = last_move_direction.normalized()

	if _roll_direction.is_zero_approx():
		_roll_direction = Vector2.DOWN

	_roll_time_remaining = roll_duration
	_roll_cooldown_remaining = roll_cooldown * boon_roll_cd_mult
	_start_roll_invulnerability(invulnerability_duration)
	_apply_roll_visual(true)
	sfx.play("playerRoll")


func _update_timers(delta: float) -> void:
	var was_rolling := _is_rolling()
	var was_invulnerable := is_invulnerable()
	var was_shielded := _shield_time_remaining > 0.0

	_own_fire_lock = maxf(_own_fire_lock - delta, 0.0)
	_roll_time_remaining = maxf(_roll_time_remaining - delta, 0.0)
	_roll_cooldown_remaining = maxf(_roll_cooldown_remaining - delta, 0.0)
	_roll_invuln_time_remaining = maxf(_roll_invuln_time_remaining - delta, 0.0)
	_hit_invuln_time_remaining = maxf(_hit_invuln_time_remaining - delta, 0.0)
	_shield_time_remaining = maxf(_shield_time_remaining - delta, 0.0)

	if was_rolling and not _is_rolling():
		_apply_roll_visual(false)

	if was_shielded and _shield_time_remaining <= 0.0:
		_apply_shield_visual(false)

	if was_invulnerable and not is_invulnerable():
		_restore_hurtbox_if_clear()


# Rolling ghosts the player body layer so enemies (who mask that layer) can't
# catch on us. Collision returns only once the player is clear of every enemy.
func _update_enemy_collision() -> void:
	var solid_to_enemies := get_collision_layer_value(PLAYER_BODY_LAYER)
	if _is_rolling():
		if solid_to_enemies:
			set_collision_layer_value(PLAYER_BODY_LAYER, false)
			set_collision_mask_value(ENEMY_BODY_LAYER, false)
	elif not solid_to_enemies and not _is_overlapping_enemy():
		set_collision_layer_value(PLAYER_BODY_LAYER, true)
		set_collision_mask_value(ENEMY_BODY_LAYER, true)
		_restore_hurtbox_if_clear()


func _restore_hurtbox_if_clear() -> void:
	if _is_dead or is_invulnerable() or _is_rolling() or _is_overlapping_enemy():
		return
	_set_hurtbox_monitorable(true)


func _is_overlapping_enemy() -> bool:
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = body_shape.shape
	query.transform = body_shape.global_transform
	query.collision_mask = 1 << (ENEMY_BODY_LAYER - 1)
	return not get_world_2d().direct_space_state.intersect_shape(query, 1).is_empty()


func _update_flash(delta: float) -> void:
	if _flash_time_remaining <= 0.0:
		return

	_flash_time_remaining = maxf(_flash_time_remaining - delta, 0.0)
	if _flash_time_remaining <= 0.0:
		_restore_sprite_modulate()


func _start_roll_invulnerability(duration: float) -> void:
	if duration <= 0.0:
		return

	_roll_invuln_time_remaining = duration
	_set_hurtbox_monitorable(false)


func _start_hit_invulnerability(duration: float) -> void:
	if duration <= 0.0:
		return

	_hit_invuln_time_remaining = duration
	_set_hurtbox_monitorable(false)


func _set_hurtbox_monitorable(enabled: bool) -> void:
	hurtbox.set_deferred("monitorable", enabled)


func _apply_roll_visual(active: bool) -> void:
	if _flash_time_remaining > 0.0:
		return

	if active:
		var roll_modulate := _sprite_modulate_rest
		roll_modulate.a = ROLL_SPRITE_ALPHA
		animated_sprite.modulate = roll_modulate
	else:
		_restore_sprite_modulate()


func _apply_shield_visual(active: bool) -> void:
	if _shield_aura and _shield_aura.has_method("set_active"):
		_shield_aura.call("set_active", active)
	if _flash_time_remaining > 0.0:
		return
	if active:
		animated_sprite.modulate = SHIELD_MODULATE
	else:
		_restore_sprite_modulate()


func _play_hit_flash() -> void:
	animated_sprite.modulate = hit_flash_color
	_flash_time_remaining = hit_flash_duration


func _restore_sprite_modulate() -> void:
	if _is_rolling():
		var roll_modulate := _sprite_modulate_rest
		roll_modulate.a = ROLL_SPRITE_ALPHA
		animated_sprite.modulate = roll_modulate
	elif _shield_time_remaining > 0.0:
		animated_sprite.modulate = SHIELD_MODULATE
	else:
		animated_sprite.modulate = _sprite_modulate_rest


func _apply_hit_knockback(hit_direction: Vector2) -> void:
	if hit_knockback_strength <= 0.0 or hit_direction.is_zero_approx():
		return

	_knockback_velocity += hit_direction.normalized() * hit_knockback_strength


func _try_second_chance() -> bool:
	if not has_second_chance:
		return false
	has_second_chance = false
	get_tree().call_group("leveling", "consume_second_chance")
	current_health = maxf(1.0, max_health * 0.7)
	health_changed.emit(current_health, max_health)
	_knockback_velocity = Vector2.ZERO
	_start_hit_invulnerability(1.0)
	sfx.play("playerHurt")
	announce_ability("Second Chance", LEGENDARY_ANNOUNCE_COLOR)
	return true


func _die() -> void:
	if _is_dead:
		return

	_is_dead = true
	velocity = Vector2.ZERO
	_knockback_velocity = Vector2.ZERO
	_roll_time_remaining = 0.0
	_set_hurtbox_monitorable(false)
	_apply_roll_visual(false)
	died.emit()


func _process_shooting(delta: float) -> void:
	if _is_dead:
		return

	fire_cooldown = maxf(fire_cooldown - delta, 0.0)

	if Input.is_action_pressed("shoot") and fire_cooldown <= 0.0 and not _shotgun_bursting:
		_shoot()
		fire_cooldown = 1.0 / maxf(effective_fire_rate(), 0.01)


func effective_fire_rate() -> float:
	return fire_rate * shotgun_fire_rate_mult * boon_fire_rate_mult * temp_fire_mult


func set_halo_shards(count: int, radius: float = 18.0) -> void:
	if count <= 0:
		clear_halo_shards()
		return
	if _halo_shards == null:
		_halo_shards = HALO_SHARDS_SCRIPT.new()
		_halo_shards.name = "HaloShards"
		add_child(_halo_shards)
	_halo_shards.call("configure", count, radius, self)


func clear_halo_shards() -> void:
	if _halo_shards != null and is_instance_valid(_halo_shards):
		_halo_shards.call("clear")


func set_orbiting_knives(count: int, damage: float = 3.0, spin: float = 3.5) -> void:
	if _knives == null or not is_instance_valid(_knives):
		_knives = get_node_or_null("OrbitingKnives")
	if count <= 0:
		if _knives != null and is_instance_valid(_knives):
			_knives.queue_free()
		_knives = null
		return
	if _knives == null:
		_knives = preload("res://abilities/orbiting_knives.gd").new()
		_knives.name = "OrbitingKnives"
		add_child(_knives)
	_knives.setStats(count, damage, spin)


# The sprite only has down, right and up rows, so facing snaps to the nearest of four
# directions (left is right mirrored). Movement itself stays 8-directional.
func _play_directional_animation(prefix: String) -> void:
	var direction_name := "down"
	var should_flip := false
	var quadrant := wrapi(roundi(facing_direction.angle() / (PI / 2.0)), 0, 4)

	match quadrant:
		0:
			direction_name = "right"
		1:
			direction_name = "down"
		2:
			direction_name = "right"
			should_flip = true
		3:
			direction_name = "up"

	animated_sprite.flip_h = should_flip
	animated_sprite.play("%s_%s" % [prefix, direction_name])


# Shots come from the companion and aim from it, so they line up with the crosshair.
func _shoot() -> void:
	var muzzle_position: Vector2 = companion.get_muzzle_position()
	var shot_direction := get_global_mouse_position() - muzzle_position
	if shot_direction.is_zero_approx():
		return
	shot_direction = shot_direction.normalized()

	var projectile_parent := get_tree().current_scene
	if projectile_parent == null:
		return

	if shotgun_active:
		_shoot_shotgun(projectile_parent, muzzle_position, shot_direction)
	else:
		var shots := projectile_count + boon_extra_projectiles
		var first_angle := -deg_to_rad(spread_degrees) * (shots - 1) * 0.5
		for i in shots:
			var aim := shot_direction.rotated(first_angle + deg_to_rad(spread_degrees) * i)
			_spawn_bullet(projectile_parent, muzzle_position, aim, false)

		_shots_fired += 1
		if bullet_heaven_interval > 0 and _shots_fired % bullet_heaven_interval == 0:
			_shoot_heaven_beams(projectile_parent, muzzle_position, shot_direction, first_angle)

	companion.on_shot(shot_direction)
	sfx.play("playerShoot")


func _shoot_shotgun(projectile_parent: Node, muzzle_position: Vector2, shot_direction: Vector2) -> void:
	# Queue the full burst, then spit a messy cluster: beside + ahead + slight aim jitter.
	_shotgun_bursting = true
	var pellet_count := projectile_count + boon_extra_projectiles
	_knockback_velocity += -shot_direction * SHOTGUN_RECOIL
	_shake_camera(SHOTGUN_SHAKE, 4, 0.025, 0.07)
	_spawn_shotgun_muzzle_fx(projectile_parent, muzzle_position, shot_direction)

	_shots_fired += 1
	if bullet_heaven_interval > 0 and _shots_fired % bullet_heaven_interval == 0:
		_spawn_heaven_beam(projectile_parent, muzzle_position, shot_direction)

	var half_cone := deg_to_rad(SHOTGUN_CONE_DEGREES) * 0.5
	var side := shot_direction.orthogonal()
	for i in pellet_count:
		if not is_inside_tree() or _is_dead:
			break
		var muzzle: Vector2 = muzzle_position
		if companion != null:
			muzzle = companion.get_muzzle_position()
		# Real shotgun scatter: lateral spread, depth stagger, and small aim variance.
		var spawn := muzzle \
			+ side * randf_range(-4.5, 4.5) \
			+ shot_direction * randf_range(0.0, 6.0)
		var aim := shot_direction.rotated(randf_range(-half_cone, half_cone))
		_spawn_bullet(projectile_parent, spawn, aim, true)
		if i < pellet_count - 1:
			await get_tree().create_timer(SHOTGUN_BURST_DELAY).timeout

	_shotgun_bursting = false


func _spawn_bullet(projectile_parent: Node, muzzle_position: Vector2, aim: Vector2, as_shotgun: bool) -> void:
	var bullet := BULLET_SCENE.instantiate() as Area2D
	bullet.damage *= damageMultiplier * boon_outgoing_mult
	bullet.pierce = 0 if as_shotgun else bullet_pierce
	if explosion_damage_ratio > 0.0:
		bullet.explosive = true
		bullet.explosion_damage_ratio = explosion_damage_ratio
	if as_shotgun:
		bullet.shotgun_pellet = true
		bullet.knockback_strength = SHOTGUN_PELLET_KNOCKBACK
		bullet.speed = randf_range(640.0, 720.0)
		bullet.lifetime = randf_range(0.42, 0.54)
		bullet.shotgun_falloff_distance = randf_range(200.0, 250.0)
	projectile_parent.add_child(bullet)
	bullet.global_position = muzzle_position
	bullet.call("setup", aim)


func _spawn_shotgun_muzzle_fx(projectile_parent: Node, muzzle_position: Vector2, shot_direction: Vector2) -> void:
	var smoke := CPUParticles2D.new()
	smoke.z_index = 8
	smoke.one_shot = true
	smoke.explosiveness = 0.92
	smoke.amount = 14
	smoke.lifetime = 0.28
	smoke.emitting = true
	smoke.direction = Vector2(shot_direction.x, shot_direction.y)
	smoke.spread = 28.0
	smoke.initial_velocity_min = 40.0
	smoke.initial_velocity_max = 110.0
	smoke.gravity = Vector2.ZERO
	smoke.scale_amount_min = 1.0
	smoke.scale_amount_max = 2.2
	smoke.color = Color(0.55, 0.55, 0.58, 0.7)
	projectile_parent.add_child(smoke)
	smoke.global_position = muzzle_position

	var sparks := CPUParticles2D.new()
	sparks.z_index = 9
	sparks.one_shot = true
	sparks.explosiveness = 1.0
	sparks.amount = 10
	sparks.lifetime = 0.18
	sparks.emitting = true
	sparks.direction = Vector2(shot_direction.x, shot_direction.y)
	sparks.spread = 22.0
	sparks.initial_velocity_min = 90.0
	sparks.initial_velocity_max = 180.0
	sparks.gravity = Vector2.ZERO
	sparks.scale_amount_min = 0.6
	sparks.scale_amount_max = 1.2
	sparks.color = Color(1.3, 0.85, 0.35, 1.0)
	projectile_parent.add_child(sparks)
	sparks.global_position = muzzle_position

	get_tree().create_timer(0.45).timeout.connect(func() -> void:
		if is_instance_valid(smoke):
			smoke.queue_free()
		if is_instance_valid(sparks):
			sparks.queue_free()
	)


func _shoot_heaven_beams(projectile_parent: Node, muzzle_position: Vector2, shot_direction: Vector2, first_angle: float) -> void:
	for i in projectile_count + boon_extra_projectiles:
		var aim := shot_direction.rotated(first_angle + deg_to_rad(spread_degrees) * i)
		_spawn_heaven_beam(projectile_parent, muzzle_position, aim)


func _spawn_heaven_beam(projectile_parent: Node, muzzle_position: Vector2, aim: Vector2) -> void:
	var beam := HEAVEN_BEAM_SCENE.instantiate() as Area2D
	beam.damage *= damageMultiplier * boon_outgoing_mult
	beam.pierce = bullet_pierce
	if explosion_damage_ratio > 0.0:
		beam.explosive = true
		beam.explosion_damage_ratio = explosion_damage_ratio
	projectile_parent.add_child(beam)
	beam.global_position = muzzle_position
	beam.call("setup", aim)
