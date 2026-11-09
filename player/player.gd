extends CharacterBody2D

signal health_changed(current: float, maximum: float)
signal died
signal slash_unlocked
signal coins_changed(total: int)

const BULLET_SCENE := preload("res://projectiles/bullet.tscn")
const SLASH_SCENE := preload("res://abilities/slash.tscn")
const ROLL_SPRITE_ALPHA := 0.55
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
var _slash_cooldown_remaining: float = 0.0
var damageMultiplier:=1.0
var slash_damage_multiplier := 1.0
var projectile_count := 1
## Angle between neighboring bullets in a multishot fan.
var spread_degrees := 10.0
var bullet_pierce := 0
var _step_distance: float = 0.0
var _step_side: float = 1.0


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
	current_health = max_health
	_sprite_modulate_rest = animated_sprite.modulate
	health_changed.emit(current_health, max_health)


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
	_slash_cooldown_remaining = maxf(_slash_cooldown_remaining - delta, 0.0)
	if Input.is_action_just_pressed("slash"):
		_try_slash()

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


func unlock_slash() -> void:
	if has_slash:
		return
	has_slash = true
	slash_unlocked.emit()


func add_coins(amount: int) -> void:
	if amount <= 0 or _is_dead:
		return
	coins += amount
	coins_changed.emit(coins)


func add_max_health(amount: float) -> void:
	max_health += amount
	current_health = max_health
	health_changed.emit(current_health, max_health)


func _try_slash() -> void:
	if not has_slash or _is_dead or _slash_cooldown_remaining > 0.0:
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
	_slash_cooldown_remaining = slash_cooldown


func take_damage(amount: float, hit_direction: Vector2 = Vector2.ZERO) -> void:
	if _is_dead or amount <= 0.0 or is_invulnerable():
		return

	current_health = maxf(current_health - amount, 0.0)
	health_changed.emit(current_health, max_health)
	_play_hit_flash()
	_apply_hit_knockback(hit_direction)
	_start_hit_invulnerability(hit_invulnerability_duration)

	if current_health <= 0.0:
		sfx.play("playerDeath")
		_die()
	else:
		sfx.play( "playerHurt")


func is_invulnerable() -> bool:
	return _roll_invuln_time_remaining > 0.0 or _hit_invuln_time_remaining > 0.0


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
	_roll_cooldown_remaining = roll_cooldown
	_start_roll_invulnerability(invulnerability_duration)
	_apply_roll_visual(true)
	sfx.play("playerRoll")


func _update_timers(delta: float) -> void:
	var was_rolling := _is_rolling()
	var was_invulnerable := is_invulnerable()

	_roll_time_remaining = maxf(_roll_time_remaining - delta, 0.0)
	_roll_cooldown_remaining = maxf(_roll_cooldown_remaining - delta, 0.0)
	_roll_invuln_time_remaining = maxf(_roll_invuln_time_remaining - delta, 0.0)
	_hit_invuln_time_remaining = maxf(_hit_invuln_time_remaining - delta, 0.0)

	if was_rolling and not _is_rolling():
		_apply_roll_visual(false)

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
		animated_sprite.modulate = _sprite_modulate_rest


func _play_hit_flash() -> void:
	animated_sprite.modulate = hit_flash_color
	_flash_time_remaining = hit_flash_duration


func _restore_sprite_modulate() -> void:
	if _is_rolling():
		var roll_modulate := _sprite_modulate_rest
		roll_modulate.a = ROLL_SPRITE_ALPHA
		animated_sprite.modulate = roll_modulate
	else:
		animated_sprite.modulate = _sprite_modulate_rest


func _apply_hit_knockback(hit_direction: Vector2) -> void:
	if hit_knockback_strength <= 0.0 or hit_direction.is_zero_approx():
		return

	_knockback_velocity += hit_direction.normalized() * hit_knockback_strength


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

	if Input.is_action_pressed("shoot") and fire_cooldown <= 0.0:
		_shoot()
		fire_cooldown = 1.0 / maxf(fire_rate, 0.01)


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

	var projectile_parent := get_tree().current_scene
	if projectile_parent == null:
		return

	var first_angle := -deg_to_rad(spread_degrees) * (projectile_count - 1) * 0.5
	for i in projectile_count:
		var bullet := BULLET_SCENE.instantiate() as Area2D
		bullet.damage *= damageMultiplier
		bullet.pierce = bullet_pierce
		projectile_parent.add_child(bullet)
		bullet.global_position = muzzle_position
		bullet.call("setup", shot_direction.rotated(first_angle + deg_to_rad(spread_degrees) * i))
	companion.on_shot(shot_direction)
	sfx.play("playerShoot" )
