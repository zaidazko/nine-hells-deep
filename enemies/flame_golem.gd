extends "res://enemies/enemy.gd"

# Heavy elite: commits to its aim before striking and cannot be knocked back.
enum State { MOVE, WINDUP, ACTIVE, RECOVER, DEAD }
enum Attack { STRIKE, SLAM, LUNGE }
const ANIMATIONS := [&"attack1", &"attack2", &"attack3"]
const RELEASE_FRAMES := [6, 6, 5]
const WINDUPS := [0.65, 0.9, 0.8]
const STOMP_IMPACT := preload("res://enemies/golem_stomp_impact.gd")

@export var strike_damage := 2.0
@export var slam_damage := 2.0
@export var lunge_damage := 2.0
@export var strike_radius := 23.0
@export var slam_radius := 48.0
@export var lunge_speed := 260.0
@export var lunge_max_distance := 160.0
@export var lunge_hit_radius := 18.0
@export var recovery_time := 1.1

var _state := State.MOVE
var _attack := Attack.STRIKE
var _last_attack := -1
var _timer := 1.0
var _aim := Vector2.RIGHT
var _wall_normal := Vector2.ZERO
var _lunge_remaining := 0.0
var _lunge_hit := false


func _ready() -> void:
	super()
	sprite.frame_changed.connect(_on_frame_changed)
	sprite.animation_finished.connect(_on_animation_finished)
	_timer = randf_range(0.8, 1.5)


func _physics_process(delta: float) -> void:
	if _state == State.DEAD:
		return
	_update_flash(delta)
	if not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node2D
		if _player == null:
			return
	velocity = Vector2.ZERO
	match _state:
		State.MOVE:
			_timer = maxf(0.0, _timer - delta)
			var distance := global_position.distance_to(_player.global_position)
			if distance <= detection_range:
				if distance > 38.0:
					velocity = global_position.direction_to(_player.global_position) * movement_speed
					if not _wall_normal.is_zero_approx() and velocity.normalized().dot(_wall_normal) < -0.5:
						var tangent := _wall_normal.orthogonal()
						if tangent.dot(velocity) < 0:
							tangent = -tangent
						velocity = tangent * movement_speed
				if _timer <= 0.0 and distance <= attack_range:
					_start_attack(_pick_attack(distance))
					velocity = Vector2.ZERO
			if _state == State.MOVE:
				sprite.play("walk" if velocity.length() > 1 else "idle")
				if absf(velocity.x) > 1:
					sprite.flip_h = velocity.x < 0
		State.WINDUP:
			_timer += delta
			if _flash_time_remaining <= 0:
				sprite.modulate = Color.WHITE.lerp(Color(2.0, 0.65, 0.3), 0.4 + 0.2 * sin(_timer * 25))
		State.RECOVER:
			_timer -= delta
			if _timer <= 0:
				_state = State.MOVE
				_timer = 0.4
		State.ACTIVE:
			if _attack == Attack.LUNGE:
				velocity = _aim * minf(lunge_speed, _lunge_remaining / maxf(delta, 0.001))
	var previous_position := global_position
	move_and_slide()
	_wall_normal = Vector2.ZERO
	for i in get_slide_collision_count():
		var hit := get_slide_collision(i)
		if hit.get_collider() is TileMapLayer or hit.get_collider() is StaticBody2D:
			_wall_normal = hit.get_normal()
	if _state == State.ACTIVE and _attack == Attack.LUNGE:
		_lunge_remaining -= global_position.distance_to(previous_position)
		_check_lunge_hit(previous_position)
		if _lunge_remaining <= 0.1 or get_slide_collision_count() > 0:
			_enter_recovery()
	queue_redraw()


func _pick_attack(distance: float) -> int:
	var options: Array[int] = [Attack.LUNGE]
	if distance <= 60:
		options = [Attack.STRIKE, Attack.SLAM, Attack.LUNGE]
	if options.size() > 1:
		options.erase(_last_attack)
	return options.pick_random()


func _start_attack(attack: int) -> void:
	_attack = attack as Attack
	_last_attack = attack
	_state = State.WINDUP
	_timer = 0.0
	_aim = global_position.direction_to(_player.global_position)
	if _aim.is_zero_approx():
		_aim = Vector2.RIGHT
	_lunge_remaining = minf(global_position.distance_to(_player.global_position) + 28.0, lunge_max_distance)
	_lunge_hit = false
	sprite.flip_h = _aim.x < 0
	sprite.speed_scale = (RELEASE_FRAMES[attack] / sprite.sprite_frames.get_animation_speed(ANIMATIONS[attack])) / WINDUPS[attack]
	sprite.play(ANIMATIONS[attack])
	sprite.frame = 0
	queue_redraw()


func _on_frame_changed() -> void:
	if _state != State.WINDUP or sprite.frame != RELEASE_FRAMES[_attack]:
		return
	_state = State.ACTIVE
	sprite.speed_scale = 1.0
	sprite.modulate = NORMAL_MODULATE
	match _attack:
		Attack.STRIKE:
			_hit_circle(global_position + _aim * 28.0, strike_radius, strike_damage)
		Attack.SLAM:
			var impact := STOMP_IMPACT.new()
			impact.radius = slam_radius
			get_tree().current_scene.add_child(impact)
			impact.global_position = global_position
			_hit_circle(global_position, slam_radius, slam_damage)
		Attack.LUNGE:
			# Stretch the fiery follow-through to cover the committed dash.
			var remaining_frames := sprite.sprite_frames.get_frame_count("attack3") - RELEASE_FRAMES[2]
			sprite.speed_scale = (remaining_frames / sprite.sprite_frames.get_animation_speed("attack3")) / maxf(_lunge_remaining / lunge_speed, 0.01)
	queue_redraw()


func _hit_circle(center: Vector2, radius: float, damage: float) -> void:
	if not is_instance_valid(_player):
		return
	if center.distance_to(_player.global_position + Vector2(0, 4)) <= radius + 6.0:
		_player.take_damage(damage, global_position.direction_to(_player.global_position))


func _on_animation_finished() -> void:
	if _state == State.ACTIVE and _attack != Attack.LUNGE:
		_enter_recovery()


func _enter_recovery() -> void:
	_state = State.RECOVER
	_timer = recovery_time
	velocity = Vector2.ZERO
	sprite.speed_scale = 1.0
	sprite.play("idle")
	queue_redraw()


func _check_lunge_hit(from: Vector2) -> void:
	if _lunge_hit or not is_instance_valid(_player) or _player.is_invulnerable():
		return
	# Swept contact keeps a fast lunge from skipping the player between frames.
	var target := _player.global_position + Vector2(0, 4)
	var closest := Geometry2D.get_closest_point_to_segment(target, from, global_position)
	if closest.distance_to(target) <= lunge_hit_radius + 6.0:
		_lunge_hit = true
		_player.take_damage(lunge_damage, _aim)


func _draw() -> void:
	if _state not in [State.WINDUP, State.ACTIVE]:
		return
	var color := Color(1, 0.3, 0.05, 0.3 if _state == State.WINDUP else 0.65)
	match _attack:
		Attack.STRIKE:
			draw_circle(_aim * 28, strike_radius, color, false, 1.5)
		Attack.SLAM:
			if _state == State.WINDUP:
				draw_circle(Vector2.ZERO, slam_radius, color, false, 1.5)
		Attack.LUNGE:
			var side := _aim.orthogonal() * lunge_hit_radius
			for offset in [side, -side]:
				draw_line(offset, _aim * _lunge_remaining + offset, color, 1.5)


func _apply_knockback(_hit_direction: Vector2, _strength: float) -> void:
	pass


func _despawn() -> void:
	_state = State.DEAD
	remove_from_group("enemies")
	velocity = Vector2.ZERO
	$CollisionShape2D.set_deferred("disabled", true)
	$Hurtbox.set_deferred("monitorable", false)
	$Shadow.hide()
	sprite.modulate = NORMAL_MODULATE
	sprite.speed_scale = 1.0
	sprite.play("death")
	queue_redraw()
	await sprite.animation_finished
	queue_free()
