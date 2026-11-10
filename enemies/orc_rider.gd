extends "res://enemies/enemy.gd"

# Pack 01 Orc Rider: very fast kite fighter. Attack03 sprays crescent orbs for a few seconds.

enum State { MOVE, ATTACKING }

@export var preferred_distance: float = 240.0
@export var retreat_distance: float = 160.0
@export var strafe_speed_scale: float = 0.7
@export var attack_duration: float = 2.4
@export var attack_cooldown: float = 2.2
@export var cooldown_jitter: float = 0.5
@export var orb_speed: float = 150.0
@export var orb_fire_interval: float = 0.18
@export var orb_aim_jitter_degrees: float = 10.0
@export var separation_radius: float = 22.0
@export var separation_strength: float = 80.0
@export var flip_deadzone: float = 12.0

var _state := State.MOVE
var _cooldown: float = 0.0
var _attack_timer: float = 0.0
var _fire_timer: float = 0.0
var _strafe_sign: float = 1.0
var _is_dying: bool = false
var _wall_normal := Vector2.ZERO


func _ready() -> void:
	super()
	_cooldown = randf_range(0.6, attack_cooldown)
	_strafe_sign = 1.0 if randf() < 0.5 else -1.0
	sprite.animation_finished.connect(_on_animation_finished)
	sprite.play("idle")


func _physics_process(delta: float) -> void:
	if _is_dying:
		return
	_update_flash(delta)

	var move_velocity := Vector2.ZERO
	match _state:
		State.MOVE:
			move_velocity = _get_chase_velocity()
			_cooldown -= delta
			if _cooldown <= 0.0 and _player_in_range():
				_start_attack()
		State.ATTACKING:
			_attack_timer -= delta
			_fire_timer -= delta
			# Drift slowly while spraying so the volley tracks the player.
			move_velocity = _get_chase_velocity() * 0.35
			if _player != null and is_instance_valid(_player):
				sprite.flip_h = _player.global_position.x < global_position.x
			if _fire_timer <= 0.0:
				_fire_orb()
				_fire_timer = orb_fire_interval
			if _attack_timer <= 0.0:
				_finish_attack()

	_update_animation(move_velocity)
	_knockback_velocity = _knockback_velocity.move_toward(Vector2.ZERO, knockback_decay * delta)
	velocity = move_velocity + _knockback_velocity
	move_and_slide()
	_wall_normal = Vector2.ZERO
	for i in get_slide_collision_count():
		var collision := get_slide_collision(i)
		if collision.get_collider() is TileMapLayer or collision.get_collider() is StaticBody2D:
			_wall_normal = collision.get_normal()
			break


func _player_in_range() -> bool:
	return _player != null and is_instance_valid(_player) \
		and global_position.distance_to(_player.global_position) <= attack_range


func _start_attack() -> void:
	_state = State.ATTACKING
	_attack_timer = attack_duration
	_fire_timer = 0.0
	sprite.speed_scale = 1.0
	sprite.play("attack3")


func _finish_attack() -> void:
	_state = State.MOVE
	sprite.play("idle")
	_cooldown = attack_cooldown + randf_range(0.0, cooldown_jitter)
	_strafe_sign = -_strafe_sign


func _on_animation_finished() -> void:
	if _state != State.ATTACKING or _is_dying:
		return
	# Loop Attack03 for the full spray window.
	sprite.play("attack3")


func _fire_orb() -> void:
	var projectile_parent := get_tree().current_scene
	if projectile_scene == null or projectile_parent == null or not is_instance_valid(_player):
		return
	var orb := projectile_scene.instantiate() as Area2D
	orb.set("speed", orb_speed)
	projectile_parent.add_child(orb)
	orb.global_position = projectile_spawn.global_position
	var aim := projectile_spawn.global_position.direction_to(_player.global_position + Vector2(0, 4))
	if aim.is_zero_approx():
		aim = Vector2.RIGHT
	aim = aim.rotated(deg_to_rad(randf_range(-orb_aim_jitter_degrees, orb_aim_jitter_degrees)))
	orb.call("setup", aim)
	sfx.play("enemyShoot", global_position)


func _get_chase_velocity() -> Vector2:
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node2D
		if _player == null:
			return Vector2.ZERO

	var to_player := _player.global_position - global_position
	var distance := to_player.length()
	if distance > detection_range or distance < 0.01:
		return Vector2.ZERO

	var direction := to_player / distance
	var move := Vector2.ZERO
	if distance > preferred_distance:
		move = direction * movement_speed
	elif distance < retreat_distance:
		move = -direction * movement_speed
	else:
		move = direction.orthogonal() * _strafe_sign * movement_speed * strafe_speed_scale
	if not _wall_normal.is_zero_approx() and not move.is_zero_approx() \
			and move.normalized().dot(_wall_normal) < -0.5:
		move = _wall_normal.orthogonal() * _strafe_sign * movement_speed
	return move + EnemySpatialGrid.separation_force(self, separation_radius, separation_strength)


func _update_animation(move_velocity: Vector2) -> void:
	if _state == State.ATTACKING:
		return
	sprite.play("idle" if move_velocity.length() < 8.0 else "walk")
	if move_velocity.x < -flip_deadzone:
		sprite.flip_h = true
	elif move_velocity.x > flip_deadzone:
		sprite.flip_h = false


func _despawn() -> void:
	_is_dying = true
	remove_from_group("enemies")
	velocity = Vector2.ZERO
	$CollisionShape2D.set_deferred("disabled", true)
	$Hurtbox.set_deferred("monitorable", false)
	$Shadow.hide()
	sprite.speed_scale = 1.0
	sprite.modulate = NORMAL_MODULATE
	sprite.play("death")
	await sprite.animation_finished
	queue_free()
