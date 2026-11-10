extends "res://enemies/enemy.gd"

# Pack 01 Skeleton Archer: keeps distance and looses a single arrow after windup.

enum State { MOVE, WINDUP, RECOVER }

const RELEASE_FRAME := 5
const WINDUP_FRAMES := 5

@export var preferred_distance: float = 180.0
@export var retreat_distance: float = 120.0
@export var strafe_speed_scale: float = 0.45
@export var windup_time: float = 0.45
@export var attack_cooldown: float = 2.2
@export var cooldown_jitter: float = 0.6
@export var arrow_speed: float = 190.0
@export var arrow_count: int = 3
@export var arrow_spread_degrees: float = 18.0
@export var separation_radius: float = 18.0
@export var separation_strength: float = 70.0
@export var flip_deadzone: float = 10.0

var _state := State.MOVE
var _cooldown: float = 0.0
var _windup_elapsed: float = 0.0
var _windup_start_velocity := Vector2.ZERO
var _strafe_sign: float = 1.0
var _is_dying: bool = false
var _wall_normal := Vector2.ZERO


func _ready() -> void:
	super()
	_cooldown = randf_range(0.8, attack_cooldown)
	_strafe_sign = 1.0 if randf() < 0.5 else -1.0
	sprite.frame_changed.connect(_on_frame_changed)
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
				_start_windup(move_velocity)
		State.WINDUP:
			_windup_elapsed += delta
			var progress := clampf(_windup_elapsed / windup_time, 0.0, 1.0)
			move_velocity = _windup_start_velocity * (1.0 - progress)

	_update_animation(move_velocity)
	_knockback_velocity = _knockback_velocity.move_toward(Vector2.ZERO, knockback_decay * delta)
	velocity = move_velocity + _knockback_velocity
	move_and_slide()
	_wall_normal = Vector2.ZERO
	for i in get_slide_collision_count():
		var collision := get_slide_collision(i)
		if collision.get_collider() is TileMapLayer:
			_wall_normal = collision.get_normal()
			break


func _player_in_range() -> bool:
	return _player != null and is_instance_valid(_player) \
		and global_position.distance_to(_player.global_position) <= attack_range


func _start_windup(current_velocity: Vector2) -> void:
	_state = State.WINDUP
	_windup_elapsed = 0.0
	_windup_start_velocity = current_velocity
	sprite.speed_scale = (WINDUP_FRAMES / sprite.sprite_frames.get_animation_speed("attack")) / windup_time
	sprite.play("attack")
	sprite.frame = 0


func _on_frame_changed() -> void:
	if _state != State.WINDUP or sprite.animation != &"attack" or sprite.frame != RELEASE_FRAME:
		return
	_fire_arrow()
	_state = State.RECOVER
	sprite.speed_scale = 1.0


func _on_animation_finished() -> void:
	if _state != State.RECOVER or _is_dying:
		return
	_state = State.MOVE
	_cooldown = attack_cooldown + randf_range(0.0, cooldown_jitter)
	_strafe_sign = -_strafe_sign


func _fire_arrow() -> void:
	var projectile_parent := get_tree().current_scene
	if projectile_scene == null or projectile_parent == null or not is_instance_valid(_player):
		return
	var aim := projectile_spawn.global_position.direction_to(_player.global_position + Vector2(0, 4))
	if aim.is_zero_approx():
		aim = Vector2.RIGHT
	var count := maxi(arrow_count, 1)
	var spread := deg_to_rad(arrow_spread_degrees)
	for i in count:
		var t := 0.0 if count == 1 else (float(i) / float(count - 1) - 0.5)
		var arrow := projectile_scene.instantiate() as Area2D
		arrow.set("speed", arrow_speed)
		projectile_parent.add_child(arrow)
		arrow.global_position = projectile_spawn.global_position
		arrow.call("setup", aim.rotated(t * spread))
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
	if _state != State.MOVE:
		if _player != null and is_instance_valid(_player):
			sprite.flip_h = _player.global_position.x < global_position.x
		return
	sprite.play("idle" if move_velocity.length() < 5.0 else "walk")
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
