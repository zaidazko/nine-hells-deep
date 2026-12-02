extends "res://enemies/enemy.gd"

# Pack 01 Armored Skeleton: slow shield wall. Front takes reduced bullet damage; plants bone wards.

enum State { CHASE, WINDUP, ATTACK, PLANT, RECOVER, DEAD }
enum Attack { BASH, PLANT }

const BONE_WARD_SCRIPT := preload("res://enemies/bone_ward.gd")
const ANIMATIONS := [&"attack1", &"summon"]
const RELEASE := [4, 3]
const WINDUPS := [0.5, 0.6]
const FRONTAL_DAMAGE_MULT := 0.35

@export var bash_damage := 1.0
@export var bash_reach := 22.0
@export var bash_radius := 20.0
@export var bash_knockback := 160.0
@export var guard_drop_time := 0.85

var _state := State.CHASE
var _attack := Attack.BASH
var _aim := Vector2.RIGHT
var _timer := 1.0
var _plant_cd := 3.0
var _guard_down := 0.0
var _landed := false
var _wall_normal := Vector2.ZERO


func _ready() -> void:
	super()
	_timer = randf_range(0.8, 1.4)
	_plant_cd = randf_range(2.0, 4.0)
	sprite.frame_changed.connect(_on_frame_changed)
	sprite.animation_finished.connect(_on_animation_finished)


func _physics_process(delta: float) -> void:
	if _state == State.DEAD:
		return
	_update_flash(delta)
	_guard_down = maxf(0.0, _guard_down - delta)
	if not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node2D
		if _player == null:
			return
	var movement := Vector2.ZERO
	match _state:
		State.CHASE:
			_timer = maxf(0.0, _timer - delta)
			_plant_cd = maxf(0.0, _plant_cd - delta)
			var distance := global_position.distance_to(_player.global_position)
			if distance <= detection_range:
				if _timer <= 0.0:
					if _plant_cd <= 0.0 and distance > 55.0 and distance < 160.0:
						_start_attack(Attack.PLANT)
					elif distance <= attack_range:
						_start_attack(Attack.BASH)
				elif distance > 36.0:
					movement = global_position.direction_to(_player.global_position) * movement_speed
					if not _wall_normal.is_zero_approx() and movement.normalized().dot(_wall_normal) < -0.5:
						var tangent := _wall_normal.orthogonal()
						movement = tangent * movement_speed * (1.0 if tangent.dot(movement) >= 0.0 else -1.0)
			if _state == State.CHASE:
				sprite.play("walk" if movement.length() > 1.0 else "idle")
				var face_x := _player.global_position.x - global_position.x
				if absf(face_x) > 1.0:
					sprite.flip_h = face_x < 0.0
		State.RECOVER:
			_timer -= delta
			if _timer <= 0.0:
				_state = State.CHASE
				_timer = 0.5
	_knockback_velocity = _knockback_velocity.move_toward(Vector2.ZERO, knockback_decay * delta)
	velocity = movement + _knockback_velocity
	move_and_slide()
	_wall_normal = Vector2.ZERO
	for i in get_slide_collision_count():
		var collision := get_slide_collision(i)
		if collision.get_collider() is TileMapLayer or collision.get_collider() is StaticBody2D:
			_wall_normal = collision.get_normal()
	queue_redraw()


func take_damage(amount: float, hit_direction: Vector2 = Vector2.ZERO, knockback_strength: float = 0.0, counts_for_shock: bool = false, is_crit: bool = false) -> void:
	var dealt := amount
	if _guard_down <= 0.0 and not hit_direction.is_zero_approx():
		var face := _face_dir()
		# Bullets travel toward us; frontal shots oppose our facing.
		if hit_direction.dot(face) < -0.35:
			dealt *= FRONTAL_DAMAGE_MULT
	super(dealt, hit_direction, knockback_strength * 0.4, counts_for_shock, is_crit)


func _face_dir() -> Vector2:
	if is_instance_valid(_player):
		var face := global_position.direction_to(_player.global_position)
		if not face.is_zero_approx():
			return face
	return Vector2.LEFT if sprite.flip_h else Vector2.RIGHT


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
	_state = State.ATTACK if _attack == Attack.BASH else State.PLANT
	sprite.speed_scale = 1.0
	if _attack == Attack.BASH:
		_bash()
	else:
		_plant_ward()


func _bash() -> void:
	_guard_down = guard_drop_time
	if _landed or not is_instance_valid(_player) or _player.is_invulnerable():
		return
	var center := global_position + _aim * bash_reach
	if center.distance_to(_player.global_position + Vector2(0, 4)) <= bash_radius + 6.0:
		_landed = true
		_player.take_damage(bash_damage, _aim)
		if "_knockback_velocity" in _player:
			_player._knockback_velocity += _aim * bash_knockback


func _plant_ward() -> void:
	_plant_cd = randf_range(6.0, 8.5)
	var parent := get_parent()
	if parent == null:
		return
	var ward: Area2D = BONE_WARD_SCRIPT.new()
	ward.name = "BoneWard"
	# Wide shield in front — depth along aim, breadth across — so shots must go around.
	ward.setup(Vector2(18, 192), _aim)
	parent.add_child(ward)
	ward.global_position = global_position + _aim * 42.0


func _on_animation_finished() -> void:
	if _state == State.ATTACK or _state == State.PLANT or _state == State.WINDUP:
		_recover()


func _recover() -> void:
	_state = State.RECOVER
	_timer = 0.7
	sprite.speed_scale = 1.0
	sprite.play("idle")


func _draw() -> void:
	if _guard_down > 0.0:
		return
	var face := _face_dir()
	var tip := face * 16.0
	draw_line(tip * 0.2, tip, Color(0.75, 0.8, 0.95, 0.45), 2.0)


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
