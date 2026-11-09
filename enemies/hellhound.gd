extends "res://enemies/enemy.gd"

enum State { CHASE, WINDUP, ATTACK, RECOVER, DEAD }
enum Attack { BITE, RUSH }
const ANIMATIONS := [&"attack1", &"attack2"]
const RELEASE := [5, 4]
const WINDUPS := [0.4, 0.55]
@export var bite_damage := 1.0
@export var rush_damage := 1.0
@export var rush_speed := 220.0
@export var rush_duration := 0.3
var _state := State.CHASE
var _attack := Attack.BITE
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
			_timer = maxf(0, _timer - delta)
			var distance := global_position.distance_to(_player.global_position)
			if distance <= detection_range:
				if _timer <= 0 and distance <= attack_range:
					_start_attack(Attack.BITE if distance <= 32 else Attack.RUSH)
				elif distance > 23:
					movement = global_position.direction_to(_player.global_position) * movement_speed
					if not _wall_normal.is_zero_approx() and movement.normalized().dot(_wall_normal) < -0.5:
						var tangent := _wall_normal.orthogonal()
						movement = tangent * movement_speed * (1.0 if tangent.dot(movement) >= 0 else -1.0)
			if _state == State.CHASE:
				sprite.play("walk" if movement.length() > 1 else "idle")
				if absf(movement.x) > 1:
					sprite.flip_h = movement.x < 0
		State.ATTACK:
			if _attack == Attack.RUSH:
				_timer -= delta
				movement = _aim * rush_speed
		State.RECOVER:
			_timer -= delta
			if _timer <= 0:
				_state = State.CHASE
				_timer = 0.35
	_knockback_velocity = _knockback_velocity.move_toward(Vector2.ZERO, knockback_decay * delta)
	velocity = movement + _knockback_velocity
	var previous := global_position
	move_and_slide()
	_wall_normal = Vector2.ZERO
	for i in get_slide_collision_count():
		var collision := get_slide_collision(i)
		if collision.get_collider() is TileMapLayer or collision.get_collider() is StaticBody2D:
			_wall_normal = collision.get_normal()
	if _state == State.ATTACK and _attack == Attack.RUSH:
		var closest := Geometry2D.get_closest_point_to_segment(_player.global_position + Vector2(0, 4), previous, global_position)
		_hit(closest, 18.0, rush_damage)
		if _timer <= 0 or get_slide_collision_count() > 0:
			_recover()
	queue_redraw()


func _start_attack(attack: int) -> void:
	_attack = attack as Attack
	_state = State.WINDUP
	_landed = false
	_aim = global_position.direction_to(_player.global_position)
	if _aim.is_zero_approx():
		_aim = Vector2.RIGHT
	sprite.flip_h = _aim.x < 0
	sprite.speed_scale = (RELEASE[attack] / sprite.sprite_frames.get_animation_speed(ANIMATIONS[attack])) / WINDUPS[attack]
	sprite.play(ANIMATIONS[attack])
	sprite.frame = 0


func _on_frame_changed() -> void:
	if _state != State.WINDUP or sprite.frame != RELEASE[_attack]:
		return
	_state = State.ATTACK
	sprite.speed_scale = 1.0
	if _attack == Attack.BITE:
		_hit(global_position + _aim * 18, 18, bite_damage)
	else:
		_timer = rush_duration


func _hit(center: Vector2, radius: float, damage: float) -> void:
	if _landed or not is_instance_valid(_player) or _player.is_invulnerable():
		return
	if center.distance_to(_player.global_position + Vector2(0, 4)) <= radius + 6:
		_landed = true
		_player.take_damage(damage, _aim)


func _on_animation_finished() -> void:
	if _state == State.ATTACK and _attack == Attack.BITE:
		_recover()


func _recover() -> void:
	_state = State.RECOVER
	_timer = 0.7
	sprite.speed_scale = 1.0
	sprite.play("idle")


func _draw() -> void:
	if _state == State.WINDUP and _attack == Attack.RUSH:
		draw_line(Vector2.ZERO, _aim * rush_speed * rush_duration, Color(1, 0.3, 0.05, 0.65), 1.0)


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
