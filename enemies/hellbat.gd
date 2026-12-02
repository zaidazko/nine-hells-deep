extends "res://enemies/enemy.gd"

enum State { MOVE, WINDUP, ACTIVE, RECOVER, DEAD }
enum Attack { MELEE, LASER }
const LASER := preload("res://enemies/hellbat_laser.gd")
const MELEE_ANIMATION := &"attack2"
const MELEE_RELEASE_FRAME := 4
const LASER_WINDUP := 0.65
const LASER_DURATION := 0.25
@export var melee_damage := 2.0
@export var laser_damage := 2.0
@export var melee_range := 34.0
@export var preferred_distance := 180.0
var _state := State.MOVE
var _attack := Attack.MELEE
var _timer := 0.8
var _aim := Vector2.RIGHT
var _spell: Node2D
var _wall_normal := Vector2.ZERO
var _sprite_rest := Vector2.ZERO
var _shake_time := 0.0


func _ready() -> void:
	super()
	_sprite_rest = sprite.position
	_timer = randf_range(0.6, 1.2)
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
	if _attack == Attack.LASER and _state in [State.WINDUP, State.ACTIVE]:
		_update_laser(delta)
	if _state == State.MOVE:
		_timer = maxf(0, _timer - delta)
		var distance := global_position.distance_to(_player.global_position)
		if distance <= detection_range:
			if _timer <= 0 and distance <= attack_range:
				_start_attack(Attack.MELEE if distance <= melee_range else Attack.LASER)
			elif distance > preferred_distance:
				movement = global_position.direction_to(_player.global_position) * movement_speed
			elif distance < 70 and distance > melee_range:
				movement = -global_position.direction_to(_player.global_position) * movement_speed
		if not _wall_normal.is_zero_approx() and not movement.is_zero_approx() and movement.normalized().dot(_wall_normal) < -0.5:
			var tangent := _wall_normal.orthogonal()
			movement = tangent * movement_speed * (1.0 if tangent.dot(movement) >= 0 else -1.0)
		if _state == State.MOVE:
			sprite.play("walk" if movement.length() > 1 else "idle")
			if absf(movement.x) > 1:
				sprite.flip_h = movement.x < 0
	elif _state == State.RECOVER:
		_timer -= delta
		if _timer <= 0:
			_state = State.MOVE
			_timer = 0.3
	_knockback_velocity = _knockback_velocity.move_toward(Vector2.ZERO, knockback_decay * delta)
	velocity = movement + _knockback_velocity
	move_and_slide()
	_wall_normal = Vector2.ZERO
	for i in get_slide_collision_count():
		var hit := get_slide_collision(i)
		if hit.get_collider() is TileMapLayer or hit.get_collider() is StaticBody2D:
			_wall_normal = hit.get_normal()


func _start_attack(attack: int) -> void:
	_attack = attack as Attack
	_state = State.WINDUP
	_aim = global_position.direction_to(_player.global_position)
	if _aim.is_zero_approx():
		_aim = Vector2.RIGHT
	sprite.flip_h = _aim.x < 0
	sprite.position = _sprite_rest
	if attack == Attack.LASER:
		_timer = LASER_WINDUP
		_shake_time = 0.0
		sprite.speed_scale = 1.0
		sprite.play("idle")
		_spell = LASER.new()
		_spell.caster = self
		_spell.target = _player
		_spell.damage = laser_damage
		get_tree().current_scene.add_child(_spell)
		_spell.global_position = global_position + Vector2(0, -6)
		_spell.direction = _spell.global_position.direction_to(_player.global_position + Vector2(0, 4))
		_spell._update_length()
	else:
		sprite.speed_scale = (MELEE_RELEASE_FRAME / sprite.sprite_frames.get_animation_speed(MELEE_ANIMATION)) / 0.35
		sprite.play(MELEE_ANIMATION)
		sprite.frame = 0


func _update_laser(delta: float) -> void:
	_shake_time += delta
	# Shake only the art: the telegraphed beam and collision body stay steady.
	sprite.position = _sprite_rest + Vector2(roundf(sin(_shake_time * 48.0) * 1.5), 0)
	_timer -= delta
	if _timer > 0:
		return
	if _state == State.WINDUP:
		_state = State.ACTIVE
		_timer = LASER_DURATION
		if is_instance_valid(_spell):
			_spell.fire()
	elif _state == State.ACTIVE:
		_enter_recovery()


func _on_frame_changed() -> void:
	if _attack != Attack.MELEE or _state != State.WINDUP or sprite.animation != MELEE_ANIMATION or sprite.frame != MELEE_RELEASE_FRAME:
		return
	_state = State.ACTIVE
	sprite.speed_scale = 1.0
	if _attack == Attack.MELEE:
		var center := global_position + _aim * 20
		if is_instance_valid(_player) and center.distance_to(_player.global_position + Vector2(0, 4)) <= 24:
			_player.take_damage(melee_damage, _aim)


func _on_animation_finished() -> void:
	if _attack == Attack.MELEE and _state == State.ACTIVE:
		_enter_recovery()


func _enter_recovery() -> void:
	_state = State.RECOVER
	_timer = 1.2 if _attack == Attack.LASER else 0.7
	sprite.position = _sprite_rest
	sprite.speed_scale = 1.0
	sprite.play("idle")


func _despawn() -> void:
	_state = State.DEAD
	sprite.position = _sprite_rest
	remove_from_group("enemies")
	if is_instance_valid(_spell):
		_spell.queue_free()
	$CollisionShape2D.set_deferred("disabled", true)
	$Hurtbox.set_deferred("monitorable", false)
	$Shadow.hide()
	sprite.modulate = NORMAL_MODULATE
	sprite.speed_scale = 1.0
	sprite.play("death")
	await sprite.animation_finished
	queue_free()

