extends "res://enemies/enemy.gd"

# Pack 01 Werewolf: stalks at mid-range, then pounces. Missed leap = long recover.

enum State { STALK, WINDUP, POUNCE, SHRED, RECOVER, DEAD }

const POUNCE_RELEASE := 4
const SHRED_RELEASE := 5
const POUNCE_WINDUP := 0.55
const SHRED_WINDUP := 0.28

@export var pounce_damage := 2.0
@export var shred_damage := 1.0
@export var pounce_speed := 364.0
@export var pounce_duration := 0.28
@export var stalk_distance := 90.0
@export var shred_reach := 20.0
@export var shred_radius := 18.0

var _state := State.STALK
var _aim := Vector2.RIGHT
var _timer := 0.8
var _landed := false
var _wall_normal := Vector2.ZERO
var _orbit_sign := 1.0


func _ready() -> void:
	super()
	_timer = randf_range(0.6, 1.2)
	_orbit_sign = -1.0 if randf() < 0.5 else 1.0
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
		State.STALK:
			_timer = maxf(0.0, _timer - delta)
			var to_player := _player.global_position - global_position
			var distance := to_player.length()
			if distance <= detection_range:
				if _timer <= 0.0 and distance <= attack_range and distance >= 40.0:
					_start_pounce()
				elif distance < stalk_distance - 18.0:
					# Back off to pounce range.
					movement = -to_player.normalized() * movement_speed * 0.85
				elif distance > stalk_distance + 18.0:
					movement = to_player.normalized() * movement_speed
				else:
					# Circle the player while winding the pounce timer.
					var tangent := to_player.normalized().orthogonal() * _orbit_sign
					movement = tangent * movement_speed
				if not _wall_normal.is_zero_approx() and movement.length() > 1.0 and movement.normalized().dot(_wall_normal) < -0.5:
					var slide := _wall_normal.orthogonal()
					movement = slide * movement_speed * (1.0 if slide.dot(movement) >= 0.0 else -1.0)
			if _state == State.STALK:
				sprite.play("walk" if movement.length() > 1.0 else "idle")
				if absf(to_player.x) > 1.0:
					sprite.flip_h = to_player.x < 0.0
		State.POUNCE:
			_timer -= delta
			movement = _aim * pounce_speed
		State.RECOVER:
			_timer -= delta
			if _timer <= 0.0:
				_state = State.STALK
				_timer = randf_range(0.7, 1.2)
	_knockback_velocity = _knockback_velocity.move_toward(Vector2.ZERO, knockback_decay * delta)
	velocity = movement + _knockback_velocity
	var previous := global_position
	move_and_slide()
	_wall_normal = Vector2.ZERO
	for i in get_slide_collision_count():
		var collision := get_slide_collision(i)
		if collision.get_collider() is TileMapLayer or collision.get_collider() is StaticBody2D:
			_wall_normal = collision.get_normal()
	if _state == State.POUNCE:
		var closest := Geometry2D.get_closest_point_to_segment(
			_player.global_position + Vector2(0, 4), previous, global_position
		)
		if not _landed and closest.distance_to(_player.global_position + Vector2(0, 4)) <= 20.0:
			_landed = true
			_player.take_damage(pounce_damage, _aim)
			_start_shred()
		elif _timer <= 0.0 or get_slide_collision_count() > 0:
			_recover(0.95) # Missed leap — long punish window.
	queue_redraw()


func _start_pounce() -> void:
	_state = State.WINDUP
	_landed = false
	_aim = global_position.direction_to(_player.global_position)
	if _aim.is_zero_approx():
		_aim = Vector2.RIGHT
	sprite.flip_h = _aim.x < 0.0
	sprite.speed_scale = (POUNCE_RELEASE / sprite.sprite_frames.get_animation_speed("attack1")) / POUNCE_WINDUP
	sprite.play("attack1")
	sprite.frame = 0


func _start_shred() -> void:
	_state = State.WINDUP
	_landed = false
	_aim = global_position.direction_to(_player.global_position)
	if _aim.is_zero_approx():
		_aim = Vector2.RIGHT
	sprite.flip_h = _aim.x < 0.0
	sprite.speed_scale = (SHRED_RELEASE / sprite.sprite_frames.get_animation_speed("attack2")) / SHRED_WINDUP
	sprite.play("attack2")
	sprite.frame = 0


func _on_frame_changed() -> void:
	if _state != State.WINDUP:
		return
	if sprite.animation == &"attack1" and sprite.frame == POUNCE_RELEASE:
		_state = State.POUNCE
		sprite.speed_scale = 1.0
		_timer = pounce_duration
	elif sprite.animation == &"attack2" and sprite.frame == SHRED_RELEASE:
		_state = State.SHRED
		sprite.speed_scale = 1.0
		_hit(global_position + _aim * shred_reach, shred_radius, shred_damage)


func _hit(center: Vector2, radius: float, damage: float) -> void:
	if _landed or not is_instance_valid(_player) or _player.is_invulnerable():
		return
	if center.distance_to(_player.global_position + Vector2(0, 4)) <= radius + 6.0:
		_landed = true
		_player.take_damage(damage, _aim)


func _on_animation_finished() -> void:
	if _state == State.SHRED or (_state == State.WINDUP and sprite.animation == &"attack2"):
		_recover(0.55)
	elif _state == State.WINDUP and sprite.animation == &"attack1":
		# Animation ended before release somehow — abort safely.
		_recover(0.7)


func _recover(duration: float) -> void:
	_state = State.RECOVER
	_timer = duration
	sprite.speed_scale = 1.0
	sprite.play("idle")


func _draw() -> void:
	if _state == State.WINDUP and sprite.animation == &"attack1":
		draw_line(Vector2.ZERO, _aim * pounce_speed * pounce_duration, Color(1.0, 0.45, 0.2, 0.7), 1.2)


func _despawn() -> void:
	_state = State.DEAD
	remove_from_group("enemies")
	$CollisionShape2D.set_deferred("disabled", true)
	$Hurtbox.set_deferred("monitorable", false)
	$Shadow.hide()
	sprite.modulate = NORMAL_MODULATE
	sprite.speed_scale = 1.0
	sprite.play("death")
	queue_redraw()
	await sprite.animation_finished
	queue_free()
