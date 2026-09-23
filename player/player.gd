extends CharacterBody2D

const BULLET_SCENE := preload("res://projectiles/bullet.tscn")
const ROLL_SPRITE_ALPHA := 0.55

@export var movement_speed: float = 80.0
@export_range(0.1, 30.0, 0.1, "or_greater") var fire_rate: float = 5.0
@export var roll_speed: float = 200.0
@export var roll_duration: float = 0.2
@export var roll_cooldown: float = 0.45
@export var invulnerability_duration: float = 0.18

@onready var animated_sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var projectile_spawn: Marker2D = $ProjectileSpawn
@onready var hurtbox: Area2D = $Hurtbox

var facing_direction := Vector2.DOWN
var fire_cooldown := 0.0
var last_move_direction := Vector2.DOWN
var _roll_direction := Vector2.DOWN
var _roll_time_remaining: float = 0.0
var _roll_cooldown_remaining: float = 0.0
var _invulnerable_time_remaining: float = 0.0
var _sprite_modulate_rest: Color = Color.WHITE


func _ready() -> void:
	add_to_group("player")
	_sprite_modulate_rest = animated_sprite.modulate


func _physics_process(delta: float) -> void:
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

	if _is_rolling():
		velocity = _roll_direction * roll_speed
	else:
		velocity = input_direction * movement_speed

	var aim_direction := get_global_mouse_position() - global_position
	if not aim_direction.is_zero_approx():
		facing_direction = aim_direction.normalized()

	projectile_spawn.position = (Vector2(0.0, -4.0) + facing_direction * 8.0).round()
	_process_shooting(delta)

	var animation_state := "run" if input_direction != Vector2.ZERO or _is_rolling() else "idle"
	_play_directional_animation(animation_state)

	move_and_slide()
	_update_roll_timers(delta)


func is_invulnerable() -> bool:
	return _invulnerable_time_remaining > 0.0


func _is_rolling() -> bool:
	return _roll_time_remaining > 0.0


func _try_start_roll(input_direction: Vector2) -> void:
	if _is_rolling() or _roll_cooldown_remaining > 0.0:
		return

	if not input_direction.is_zero_approx():
		_roll_direction = input_direction.normalized()
	else:
		_roll_direction = last_move_direction.normalized()

	if _roll_direction.is_zero_approx():
		_roll_direction = Vector2.DOWN

	_roll_time_remaining = roll_duration
	_roll_cooldown_remaining = roll_cooldown
	_start_invulnerability(invulnerability_duration)
	_apply_roll_visual(true)


func _update_roll_timers(delta: float) -> void:
	var was_rolling := _is_rolling()
	var was_invulnerable := is_invulnerable()

	_roll_time_remaining = maxf(_roll_time_remaining - delta, 0.0)
	_roll_cooldown_remaining = maxf(_roll_cooldown_remaining - delta, 0.0)
	_invulnerable_time_remaining = maxf(_invulnerable_time_remaining - delta, 0.0)

	if was_rolling and not _is_rolling():
		_apply_roll_visual(false)

	if was_invulnerable and not is_invulnerable():
		_set_hurtbox_monitorable(true)


func _start_invulnerability(duration: float) -> void:
	if duration <= 0.0:
		return

	_invulnerable_time_remaining = duration
	_set_hurtbox_monitorable(false)


func _set_hurtbox_monitorable(enabled: bool) -> void:
	hurtbox.monitorable = enabled


func _apply_roll_visual(active: bool) -> void:
	if active:
		var roll_modulate := _sprite_modulate_rest
		roll_modulate.a = ROLL_SPRITE_ALPHA
		animated_sprite.modulate = roll_modulate
	else:
		animated_sprite.modulate = _sprite_modulate_rest


func _process_shooting(delta: float) -> void:
	fire_cooldown = maxf(fire_cooldown - delta, 0.0)

	if Input.is_action_pressed("shoot") and fire_cooldown <= 0.0:
		_shoot()
		fire_cooldown = 1.0 / maxf(fire_rate, 0.01)


func _play_directional_animation(prefix: String) -> void:
	var direction_name := "down"
	var should_flip := false
	var octant := wrapi(roundi(facing_direction.angle() / (PI / 4.0)), 0, 8)

	match octant:
		0:
			direction_name = "right"
		1:
			direction_name = "down_right"
		2:
			direction_name = "down"
		3:
			direction_name = "down_right"
			should_flip = true
		4:
			direction_name = "right"
			should_flip = true
		5:
			direction_name = "up_right"
			should_flip = true
		6:
			direction_name = "up"
		7:
			direction_name = "up_right"

	animated_sprite.flip_h = should_flip
	animated_sprite.play("%s_%s" % [prefix, direction_name])


func _shoot() -> void:
	var shot_direction := get_global_mouse_position() - global_position
	if shot_direction.is_zero_approx():
		return

	var bullet := BULLET_SCENE.instantiate() as Area2D
	var projectile_parent := get_tree().current_scene
	if bullet == null or projectile_parent == null:
		return

	projectile_parent.add_child(bullet)
	bullet.global_position = projectile_spawn.global_position
	bullet.call("setup", shot_direction)
