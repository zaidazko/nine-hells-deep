extends "res://enemies/enemy.gd"

# Pack 01 Werebear: tanky melee bruiser that throws expanding arc crescents.

enum State { CHASE, WINDUP, ATTACK, RECOVER, DEAD }
enum Attack { CLAW, ARC }

const ARC_WAVE := preload("res://projectiles/werebear_arc.gd")
const ANIMATIONS := [&"attack1", &"attack3"]
const RELEASE := [4, 5]
const WINDUPS := [0.55, 0.7]

@export var claw_damage := 2.0
@export var arc_damage := 1.0
@export var claw_reach := 24.0
@export var claw_radius := 22.0
@export var arc_speed := 110.0
@export var arc_max_radius := 160.0
@export var arc_span_degrees := 110.0

var _state := State.CHASE
var _attack := Attack.CLAW
var _aim := Vector2.RIGHT
var _timer := 1.0
var _landed := false
var _wall_normal := Vector2.ZERO


func _ready() -> void:
	super()
	_timer = randf_range(0.7, 1.4)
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
					_start_attack(Attack.CLAW if distance <= 40.0 else Attack.ARC)
				elif distance > 28.0:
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
				_timer = 0.45
	_knockback_velocity = _knockback_velocity.move_toward(Vector2.ZERO, knockback_decay * delta)
	velocity = movement + _knockback_velocity
	move_and_slide()
	_wall_normal = Vector2.ZERO
	for i in get_slide_collision_count():
		var collision := get_slide_collision(i)
		if collision.get_collider() is TileMapLayer or collision.get_collider() is StaticBody2D:
			_wall_normal = collision.get_normal()


func _apply_knockback(hit_direction: Vector2, strength: float) -> void:
	# Tanky: only take a fraction of knockback.
	super(hit_direction, strength * 0.35)


func _start_attack(attack: int) -> void:
	_attack = attack as Attack
	_state = State.WINDUP
	_landed = false
	_aim = global_position.direction_to(_player.global_position)
	if _aim.is_zero_approx():
		_aim = Vector2.RIGHT
	sprite.flip_h = _aim.x < 0.0
	var anim: StringName = ANIMATIONS[_attack]
	sprite.speed_scale = (RELEASE[_attack] / sprite.sprite_frames.get_animation_speed(anim)) / WINDUPS[_attack]
	sprite.play(anim)
	sprite.frame = 0


func _on_frame_changed() -> void:
	if _state != State.WINDUP or sprite.frame != RELEASE[_attack]:
		return
	_state = State.ATTACK
	sprite.speed_scale = 1.0
	if _attack == Attack.CLAW:
		_hit(global_position + _aim * claw_reach, claw_radius, claw_damage)
	else:
		_fire_arc()


func _hit(center: Vector2, radius: float, damage: float) -> void:
	if _landed or not is_instance_valid(_player) or _player.is_invulnerable():
		return
	if center.distance_to(_player.global_position + Vector2(0, 4)) <= radius + 6.0:
		_landed = true
		_player.take_damage(damage, _aim)


func _fire_arc() -> void:
	var parent := get_tree().current_scene
	if parent == null:
		return
	var arc: Node2D = ARC_WAVE.new()
	arc.speed = arc_speed
	arc.start_radius = 18.0
	arc.max_radius = arc_max_radius
	arc.span_degrees = arc_span_degrees
	arc.thickness = 6.5
	arc.damage = arc_damage
	parent.add_child(arc)
	arc.global_position = projectile_spawn.global_position
	arc.call("setup", _aim)
	sfx.play("enemyShoot", global_position)


func _on_animation_finished() -> void:
	if _state == State.ATTACK or _state == State.WINDUP:
		_recover()


func _recover() -> void:
	_state = State.RECOVER
	_timer = 0.9 if _attack == Attack.ARC else 0.65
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
