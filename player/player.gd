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
const CINDER_AURA_SCRIPT := preload("res://abilities/cinder_aura.gd")
const BONE_DART_SCRIPT := preload("res://projectiles/bone_dart.gd")
const SEEKING_SHARD_SCRIPT := preload("res://projectiles/seeking_shard.gd")
const FIREBALL_SCRIPT := preload("res://projectiles/fireball.gd")
const FIREBALL_SPREAD_DEGREES := 12.0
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
const ROLL_ECHO_SPACING := 8.0
const ROLL_ECHO_FADE := 0.18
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
## Temporary Black Knight B spike walls; rolls may phase through them.
const EARTH_SPIKE_LAYER := 10
## Where the feet touch the ground, matching the drop shadow.
const FOOT_OFFSET := Vector2(-1, 11)

@export var max_health: float = 5.0
@export var movement_speed: float = 60.0 # 0.5x prior baseline (120)
@export_range(0.1, 30.0, 0.1, "or_greater") var fire_rate: float = 4.0 
@export var roll_speed: float = 200.0
@export var roll_duration: float = 0.2
@export var roll_cooldown: float = 1.5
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
var _roll_echo_distance := 0.0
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
var electric_shock_interval := 0
var electric_shock_targets := 0
var _electric_shock_hits := 0
var has_second_chance := false
## Shotgun slows fire rate while active; Split Gaze clears this back to 1.
var shotgun_fire_rate_mult := 1.0
var shotgun_active := false
var _shotgun_bursting := false
## Multiplier on XP orb magnet radius (Soul Reach).
var xp_magnet_multiplier := 1.0
var _shots_fired := 0
var _step_distance: float = 0.0
var _step_side: float = 1.0
var _shield_aura: Node2D
var _halo_shards: Node2D
var _cinder_aura: Node2D
var cinder_aura_enabled := true
var bone_dart_interval := 0.0
var bone_dart_damage := 0.0
var bone_dart_count := 0
var seeking_shard_interval := 0.0
var seeking_shard_damage := 0.0
var _bone_dart_clock := 0.0
var _seeking_shard_clock := 0.0
var fireball_interval := 0.0
var fireball_count := 0
var _fireball_clock := 0.0
var _camera_shake_tween: Tween


func _ready() -> void:
	add_to_group("player")
	# Dedicated body layer so rolling can leave it without also leaving World tiles.
	collision_layer = 0
	set_collision_layer_value(PLAYER_BODY_LAYER, true)
	collision_mask = 0
	set_collision_mask_value(WORLD_LAYER, true)
	set_collision_mask_value(ENEMY_BODY_LAYER, true)
	set_collision_mask_value(WATER_LAYER, true)
	set_collision_mask_value(COVER_LAYER, true)
	set_collision_mask_value(EARTH_SPIKE_LAYER, true)
	current_health = max_health
	_sprite_modulate_rest = animated_sprite.modulate
	_shield_aura = SHIELD_AURA_SCRIPT.new()
	_shield_aura.position = Vector2(0, 4)
	add_child(_shield_aura)
	health_changed.emit(current_health, max_health)


## Counts successful direct hits from the mouse-aimed main attack.
func register_enemy_hit(target: Node2D) -> void:
	if _is_dead or electric_shock_interval <= 0 or target.is_in_group("bosses"):
		return
	_electric_shock_hits += 1
	if _electric_shock_hits < electric_shock_interval:
		return
	_electric_shock_hits = 0
	var parent := get_tree().current_scene
	if parent == null:
		return
	var shock := preload("res://abilities/electric_shock.gd").new()
	parent.add_child(shock)
	shock.start(target, electric_shock_targets, 2.0 * damageMultiplier)


func get_roll_cooldown_remaining() -> float:
	return _roll_cooldown_remaining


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
		velocity = _roll_direction * roll_speed + _knockback_velocity
	else:
		velocity = input_direction * movement_speed + _knockback_velocity

	var aim_direction := get_global_mouse_position() - global_position
	if not aim_direction.is_zero_approx():
		facing_direction = aim_direction.normalized()

	_process_shooting(delta)
	_tick_passive_rares(delta)
	_rare_cooldown_remaining = maxf(_rare_cooldown_remaining - delta, 0.0)
	if Input.is_action_just_pressed("slash"):
		_try_active_rare()

	var animation_state := "run" if input_direction != Vector2.ZERO or _is_rolling() else "idle"
	_play_directional_animation(animation_state)

	_update_enemy_collision()
	var previous_position := global_position
	move_and_slide()
	if _is_rolling():
		_update_roll_trail(previous_position)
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
	# Active rare slot only — stacked passives stay until removed individually.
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


func set_cinder_aura(aura_radius: float, aura_damage: float) -> void:
	if not cinder_aura_enabled:
		return
	if _cinder_aura == null:
		_cinder_aura = CINDER_AURA_SCRIPT.new()
		_cinder_aura.name = "CinderAura"
		_cinder_aura.position = Vector2(0, 4)
		add_child(_cinder_aura)
	_cinder_aura.call("configure", aura_radius, aura_damage, self)


func set_bone_darts(interval: float, dart_damage: float, count_per_side: int) -> void:
	bone_dart_interval = maxf(interval, 0.15)
	bone_dart_damage = maxf(dart_damage, 0.1)
	bone_dart_count = maxi(count_per_side, 1)
	_bone_dart_clock = minf(_bone_dart_clock, bone_dart_interval)


func set_seeking_shard(shard_damage: float, interval: float) -> void:
	seeking_shard_damage = maxf(shard_damage, 0.1)
	seeking_shard_interval = maxf(interval, 0.1)
	_seeking_shard_clock = minf(_seeking_shard_clock, seeking_shard_interval)


func set_fireball(interval: float, count: int) -> void:
	fireball_interval = interval
	fireball_count = count
	_fireball_clock = minf(_fireball_clock, fireball_interval)


func clear_cinder_aura() -> void:
	if _cinder_aura != null and is_instance_valid(_cinder_aura):
		_cinder_aura.call("clear")
		_cinder_aura.queue_free()
	_cinder_aura = null


func clear_bone_darts() -> void:
	bone_dart_interval = 0.0
	bone_dart_damage = 0.0
	bone_dart_count = 0
	_bone_dart_clock = 0.0


func clear_seeking_shard() -> void:
	seeking_shard_interval = 0.0
	seeking_shard_damage = 0.0
	_seeking_shard_clock = 0.0


func clear_fireball() -> void:
	fireball_interval = 0.0
	fireball_count = 0
	_fireball_clock = 0.0


func _tick_passive_rares(delta: float) -> void:
	if _is_dead:
		return
	if bone_dart_interval > 0.0:
		_bone_dart_clock += delta
		if _bone_dart_clock >= bone_dart_interval:
			_bone_dart_clock = 0.0
			_fire_bone_darts()
	if seeking_shard_interval > 0.0:
		_seeking_shard_clock += delta
		if _seeking_shard_clock >= seeking_shard_interval and _fire_seeking_shard():
			_seeking_shard_clock = 0.0
	if fireball_interval > 0.0:
		_fireball_clock += delta
		if _fireball_clock >= fireball_interval and _fire_fireballs():
			_fireball_clock = fmod(_fireball_clock, fireball_interval)


func _combat_parent() -> Node:
	var tree := get_tree()
	if tree == null:
		return null
	if tree.current_scene != null:
		return tree.current_scene
	return tree.root


func _fire_bone_darts() -> void:
	var parent := _combat_parent()
	if parent == null:
		return
	# Aim with the mouse (facing_direction); fall back to move if somehow unset.
	var aim := facing_direction
	if aim.is_zero_approx():
		aim = last_move_direction
	if aim.is_zero_approx():
		aim = Vector2.RIGHT
	aim = aim.normalized()
	var dealt := bone_dart_damage * damageMultiplier
	# Same projectile count as the old left/right volley, fanned around aim.
	var total := maxi(bone_dart_count * 2, 1)
	for i in total:
		var t := 0.5 if total == 1 else float(i) / float(total - 1)
		var yaw := lerpf(-0.28, 0.28, t) + randf_range(-0.05, 0.05)
		var dir: Vector2 = aim.rotated(yaw).normalized()
		var dart: Area2D = BONE_DART_SCRIPT.new()
		parent.add_child(dart)
		dart.global_position = global_position + dir * 10.0
		dart.call("setup", dir, dealt)


func _fire_seeking_shard() -> bool:
	var parent := _combat_parent()
	if parent == null:
		return false
	var target := _nearest_enemy(260.0)
	if target == null:
		return false
	var start_dir := facing_direction
	if start_dir.is_zero_approx():
		start_dir = (target.global_position - global_position).normalized()
	var shard: Area2D = SEEKING_SHARD_SCRIPT.new()
	parent.add_child(shard)
	shard.global_position = global_position + start_dir * 8.0
	shard.call("setup", start_dir, seeking_shard_damage * damageMultiplier, target)
	return true


func _fire_fireballs() -> bool:
	var parent := _combat_parent()
	if parent == null:
		return false
	var aim := facing_direction.normalized()
	if aim.is_zero_approx():
		aim = Vector2.RIGHT
	var spread := deg_to_rad(FIREBALL_SPREAD_DEGREES)
	var first_angle := -spread * (fireball_count - 1) * 0.5
	for i in fireball_count:
		var direction := aim.rotated(first_angle + spread * i)
		var fireball := FIREBALL_SCRIPT.new()
		fireball.damage *= damageMultiplier
		parent.add_child(fireball)
		fireball.global_position = global_position + direction * 14.0
		fireball.setup(direction)
	return true


func _nearest_enemy(max_range: float) -> Node2D:
	var best: Node2D = null
	var best_dist := max_range
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(enemy):
			continue
		if "current_health" in enemy and float(enemy.current_health) <= 0.0:
			continue
		var dist := global_position.distance_to(enemy.global_position)
		if dist < best_dist:
			best_dist = dist
			best = enemy
	return best


func add_coins(amount: int) -> void:
	if amount <= 0 or _is_dead:
		return
	coins += amount
	coins_changed.emit(coins)


func add_max_health(amount: float, heal_fraction: float = 1.0) -> void:
	max_health += amount
	current_health = minf(current_health + max_health * heal_fraction, max_health)
	health_changed.emit(current_health, max_health)


func refill_at_shop() -> void:
	current_health = max_health
	fire_cooldown = 0.0
	_roll_cooldown_remaining = 0.0
	_rare_cooldown_remaining = 0.0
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
	slash.damage *= damageMultiplier * slash_damage_multiplier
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


func is_invulnerable() -> bool:
	return (
		_roll_invuln_time_remaining > 0.0
		or _hit_invuln_time_remaining > 0.0
		or _shield_time_remaining > 0.0
	)


func _is_rolling() -> bool:
	return _roll_time_remaining > 0.0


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
	_roll_echo_distance = 0.0
	_roll_cooldown_remaining = roll_cooldown
	_start_roll_invulnerability(invulnerability_duration)
	_apply_roll_visual(true)
	sfx.play("playerRoll")


func _update_roll_trail(previous_position: Vector2) -> void:
	var traveled := global_position.distance_to(previous_position)
	if is_zero_approx(traveled):
		return
	while _roll_echo_distance < traveled:
		var sample := previous_position.lerp(global_position, _roll_echo_distance / traveled)
		_spawn_roll_echo(sample)
		_roll_echo_distance += ROLL_ECHO_SPACING
	_roll_echo_distance -= traveled


func _spawn_roll_echo(sample: Vector2) -> void:
	var scene := get_tree().current_scene
	if scene == null:
		return
	var echo := Sprite2D.new()
	echo.texture = animated_sprite.sprite_frames.get_frame_texture(animated_sprite.animation, animated_sprite.frame)
	echo.centered = animated_sprite.centered
	echo.offset = animated_sprite.offset
	echo.flip_h = animated_sprite.flip_h
	echo.flip_v = animated_sprite.flip_v
	echo.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	echo.modulate = Color(0.78, 0.86, 1.0, 0.48)
	echo.z_as_relative = false
	echo.z_index = -1
	scene.add_child(echo)
	echo.global_transform = animated_sprite.global_transform
	echo.global_position = (echo.global_position + sample - global_position).round()
	var fade := echo.create_tween()
	fade.tween_property(echo, "modulate:a", 0.0, ROLL_ECHO_FADE)
	fade.tween_callback(echo.queue_free)


func _update_timers(delta: float) -> void:
	var was_rolling := _is_rolling()
	var was_invulnerable := is_invulnerable()
	var was_shielded := _shield_time_remaining > 0.0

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
		set_collision_mask_value(EARTH_SPIKE_LAYER, false)
	elif not solid_to_enemies and not _is_overlapping_roll_through_body():
		set_collision_layer_value(PLAYER_BODY_LAYER, true)
		set_collision_mask_value(ENEMY_BODY_LAYER, true)
		set_collision_mask_value(EARTH_SPIKE_LAYER, true)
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


func _is_overlapping_roll_through_body() -> bool:
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = body_shape.shape
	query.transform = body_shape.global_transform
	query.collision_mask = (1 << (ENEMY_BODY_LAYER - 1)) | (1 << (EARTH_SPIKE_LAYER - 1))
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

	# Always fire on cooldown — mouse only aims.
	if fire_cooldown <= 0.0 and not _shotgun_bursting:
		_shoot()
		fire_cooldown = 1.0 / maxf(effective_fire_rate(), 0.01)


func effective_fire_rate() -> float:
	return fire_rate * shotgun_fire_rate_mult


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
		var first_angle := -deg_to_rad(spread_degrees) * (projectile_count - 1) * 0.5
		for i in projectile_count:
			var aim := shot_direction.rotated(first_angle + deg_to_rad(spread_degrees) * i)
			_spawn_bullet(projectile_parent, muzzle_position, aim, false)

		_shots_fired += 1
		if bullet_heaven_interval > 0 and _shots_fired % bullet_heaven_interval == 0:
			_shoot_heaven_beams(projectile_parent, muzzle_position, shot_direction, first_angle)

	companion.on_shot(shot_direction)


func _shoot_shotgun(projectile_parent: Node, muzzle_position: Vector2, shot_direction: Vector2) -> void:
	# Queue the full burst, then spit a messy cluster: beside + ahead + slight aim jitter.
	_shotgun_bursting = true
	var pellet_count := projectile_count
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
	bullet.counts_for_shock = true
	bullet.damage *= damageMultiplier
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
	for i in projectile_count:
		var aim := shot_direction.rotated(first_angle + deg_to_rad(spread_degrees) * i)
		_spawn_heaven_beam(projectile_parent, muzzle_position, aim)


func _spawn_heaven_beam(projectile_parent: Node, muzzle_position: Vector2, aim: Vector2) -> void:
	var beam := HEAVEN_BEAM_SCENE.instantiate() as Area2D
	beam.damage *= damageMultiplier
	beam.pierce = bullet_pierce
	if explosion_damage_ratio > 0.0:
		beam.explosive = true
		beam.explosion_damage_ratio = explosion_damage_ratio
	projectile_parent.add_child(beam)
	beam.global_position = muzzle_position
	beam.call("setup", aim)
