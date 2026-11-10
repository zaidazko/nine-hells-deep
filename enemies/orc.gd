extends "res://enemies/enemy.gd"

# Pack 01 Orc: medium-speed melee chaser. Attack01 swing only.

enum State { CHASE, WINDUP, ATTACK, RECOVER, DEAD }

const RELEASE_FRAME := 3
const WINDUP_TIME := 0.4

@export var swing_damage := 1.0
@export var swing_reach := 20.0
@export var swing_radius := 18.0

var _state := State.CHASE
var _aim := Vector2.RIGHT
var _timer := 0.7
var _landed := false
var _wall_normal := Vector2.ZERO


func _ready() -> void:
	super()
	_timer = randf_range(0.5, 1.1)
	sprite.frame_changed.connect(_on_frame_changed)
	sprite.animation_finished.connect(_on_animation_finished)


func _physics_process(delta: float) -> void:
	if _state == State.DEAD:
		return
	_update_flash(delta)
	if not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node2D
		if _player == null:
			return
	var movement := Vector2.ZERO
	match _state:
		State.CHASE:
			_timer = maxf(0.0, _timer - delta)
			var distance := global_position.distance_to(_player.global_position)
			if distance <= detection_range:
				if _timer <= 0.0 and distance <= attack_range:
					_start_attack()
				elif distance > 22.0:
					movement = global_position.direction_to(_player.global_position) * movement_speed
					if not _wall_normal.is_zero_approx() and movement.normalized().dot(_wall_normal) < -0.5:
						var tangent := _wall_normal.orthogonal()
						movement = tangent * movement_speed * (1.0 if tangent.dot(movement) >= 0.0 else -1.0)
			if _state == State.CHASE:
				sprite.play("walk" if movement.length() > 1.0 else "idle")
				if absf(movement.x) > 1.0:
					sprite.flip_h = movement.x < 0.0
		State.RECOVER:
			_timer -= delta
			if _timer <= 0.0:
				_state = State.CHASE
				_timer = 0.35
	_knockback_velocity = _knockback_velocity.move_toward(Vector2.ZERO, knockback_decay * delta)
	velocity = movement + _knockback_velocity
	move_and_slide()
	_wall_normal = Vector2.ZERO
	for i in get_slide_collision_count():
		var collision := get_slide_collision(i)
		if collision.get_collider() is TileMapLayer or collision.get_collider() is StaticBody2D:
			_wall_normal = collision.get_normal()


func _start_attack() -> void:
	_state = State.WINDUP
	_landed = false
	_aim = global_position.direction_to(_player.global_position)
	if _aim.is_zero_approx():
		_aim = Vector2.RIGHT
	sprite.flip_h = _aim.x < 0.0
	sprite.speed_scale = (RELEASE_FRAME / sprite.sprite_frames.get_animation_speed("attack1")) / WINDUP_TIME
	sprite.play("attack1")
	sprite.frame = 0


func _on_frame_changed() -> void:
	if _state != State.WINDUP or sprite.frame != RELEASE_FRAME:
		return
	_state = State.ATTACK
	sprite.speed_scale = 1.0
	_hit(global_position + _aim * swing_reach, swing_radius, swing_damage)


func _hit(center: Vector2, radius: float, damage: float) -> void:
	if _landed or not is_instance_valid(_player) or _player.is_invulnerable():
		return
	if center.distance_to(_player.global_position + Vector2(0, 4)) <= radius + 6.0:
		_landed = true
		_player.take_damage(damage, _aim)


func _on_animation_finished() -> void:
	if _state == State.ATTACK or _state == State.WINDUP:
		_recover()


func _recover() -> void:
	_state = State.RECOVER
	_timer = 0.55
	sprite.speed_scale = 1.0
	sprite.play("idle")


func _despawn() -> void:
	_state = State.DEAD
	remove_from_group("enemies")
	$CollisionShape2D.set_deferred("disabled", true)
	$Hurtbox.set_deferred("monitorable", false)
	$Shadow.hide()
	sprite.modulate = NORMAL_MODULATE
	sprite.speed_scale = 1.0
	sprite.play("death")
	await sprite.animation_finished
	queue_free()
