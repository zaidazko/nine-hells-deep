extends "res://enemies/enemy.gd"

# Demoness_B: keeps her distance and fires slow rings of fire orbs.
# Before each ring she slows to a stop and raises her arms, so players can read it coming.

enum State { MOVE, WINDUP, RECOVER }

## Attack02 frame where her arms fling outward; the ring leaves on this frame.
const RELEASE_FRAME := 4
## Frames 0-3 of Attack02 are the arm raise.
const WINDUP_FRAMES := 4
const WINDUP_TINT := Color(1.0, 0.5, 0.78)

## She walks in until this far from the player.
@export var preferred_distance: float = 130.0
## She backs away if the player gets closer than this.
@export var retreat_distance: float = 90.0
## Sideways drift between the two distances, as a fraction of movement_speed.
@export var strafe_speed_scale: float = 0.4
@export var ring_count: int = 12
@export var orb_speed: float = 85.0
@export var windup_time: float = 0.5
@export var attack_cooldown: float = 3.0
## Random extra cooldown so several demonesses don't fire in sync.
@export var cooldown_jitter: float = 0.8
@export var separation_radius: float = 18.0
@export var separation_strength: float = 70.0
@export var flip_deadzone: float = 10.0

var _state := State.MOVE
var _cooldown: float = 0.0
var _windup_elapsed: float = 0.0
var _windup_start_velocity := Vector2.ZERO
var _ring_offset: float = 0.0
var _strafe_sign: float = 1.0
var _is_dying: bool = false
## Normal of the rock wall she bumped last frame; zero when nothing is in the way.
var _wall_normal := Vector2.ZERO


func _ready() -> void:
	super()
	_cooldown = randf_range(1.0, attack_cooldown)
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
			_apply_windup_tint(progress)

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
	# Stretch the arm raise so the release frame lands right as she stops.
	sprite.speed_scale = (WINDUP_FRAMES / sprite.sprite_frames.get_animation_speed("attack")) / windup_time
	sprite.play("attack")


func _apply_windup_tint(progress: float) -> void:
	if _flash_time_remaining > 0.0:
		return
	var pulse := 0.6 + 0.4 * sin(_windup_elapsed * 30.0)
	sprite.modulate = NORMAL_MODULATE.lerp(WINDUP_TINT, progress * pulse)


func _on_frame_changed() -> void:
	if _state != State.WINDUP or sprite.animation != &"attack" or sprite.frame != RELEASE_FRAME:
		return
	_fire_ring()
	_state = State.RECOVER
	sprite.speed_scale = 1.0
	if _flash_time_remaining <= 0.0:
		sprite.modulate = NORMAL_MODULATE


func _on_animation_finished() -> void:
	if _state != State.RECOVER or _is_dying:
		return
	_state = State.MOVE
	_cooldown = attack_cooldown + randf_range(0.0, cooldown_jitter)
	_strafe_sign = -_strafe_sign


func _fire_ring() -> void:
	var projectile_parent := get_tree().current_scene
	if projectile_scene == null or projectile_parent == null or ring_count <= 0:
		return
	var spacing := TAU / ring_count
	for i in ring_count:
		var orb := projectile_scene.instantiate() as Area2D
		orb.set("speed", orb_speed)
		projectile_parent.add_child(orb)
		orb.global_position = projectile_spawn.global_position
		orb.call("setup", Vector2.RIGHT.rotated(_ring_offset + spacing * i))
	# Shift the next ring by half a gap so the safe lanes move each time.
	_ring_offset = fposmod(_ring_offset + spacing * 0.5, TAU)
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
	# She walks rather than flies, so follow the wall around rocks instead of pushing into them.
	if not _wall_normal.is_zero_approx() and not move.is_zero_approx() \
			and move.normalized().dot(_wall_normal) < -0.5:
		move = _wall_normal.orthogonal() * _strafe_sign * movement_speed
	return move + _get_separation()


func _get_separation() -> Vector2:
	var push := Vector2.ZERO
	for other: Node2D in get_tree().get_nodes_in_group("enemies"):
		if other == self:
			continue
		var away := global_position - other.global_position
		var distance := away.length()
		if distance < separation_radius and distance > 0.01:
			push += away / distance * (1.0 - distance / separation_radius)
	return push * separation_strength


func _update_animation(move_velocity: Vector2) -> void:
	if _state != State.MOVE:
		if _player != null and is_instance_valid(_player):
			sprite.flip_h = _player.global_position.x < global_position.x
		return
	sprite.play("idle" if move_velocity.length() < 5.0 else "run")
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
