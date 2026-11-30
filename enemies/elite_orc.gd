extends "res://enemies/enemy.gd"

# Pack 01 Elite Orc: pack commander. War cry buffs nearby allies; heavy overhead + shove.

enum State { CHASE, WINDUP, ATTACK, RECOVER, DEAD }
enum Attack { OVERHEAD, SHOVE, WAR_CRY }

const ANIMATIONS := [&"attack1", &"attack2", &"attack3"]
const RELEASE := [3, 5, 4]
const WINDUPS := [0.65, 0.5, 0.7]
const BUFF_META := &"elite_orc_buff"
const BUFF_SPEED_MULT := 1.35
const BUFF_DURATION := 4.0

@export var overhead_damage := 2.0
@export var shove_damage := 1.0
@export var overhead_reach := 24.0
@export var overhead_radius := 22.0
@export var shove_reach := 26.0
@export var shove_radius := 24.0
@export var buff_radius := 140.0

var _state := State.CHASE
var _attack := Attack.OVERHEAD
var _aim := Vector2.RIGHT
var _timer := 1.0
var _cry_cd := 3.0
var _landed := false
var _wall_normal := Vector2.ZERO


func _ready() -> void:
	super()
	_timer = randf_range(0.7, 1.3)
	_cry_cd = randf_range(2.0, 4.0)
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
			_cry_cd = maxf(0.0, _cry_cd - delta)
			var distance := global_position.distance_to(_player.global_position)
			if distance <= detection_range:
				if _timer <= 0.0:
					if _cry_cd <= 0.0 and _allies_in_range() > 0:
						_start_attack(Attack.WAR_CRY)
					elif distance <= attack_range:
						_start_attack(Attack.SHOVE if distance <= 40.0 and randf() < 0.45 else Attack.OVERHEAD)
				elif distance > 30.0:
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
				_timer = 0.4
	_knockback_velocity = _knockback_velocity.move_toward(Vector2.ZERO, knockback_decay * delta)
	velocity = movement + _knockback_velocity
	move_and_slide()
	_wall_normal = Vector2.ZERO
	for i in get_slide_collision_count():
		var collision := get_slide_collision(i)
		if collision.get_collider() is TileMapLayer or collision.get_collider() is StaticBody2D:
			_wall_normal = collision.get_normal()


func _allies_in_range() -> int:
	var count := 0
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if enemy == self or not is_instance_valid(enemy):
			continue
		if global_position.distance_to(enemy.global_position) <= buff_radius:
			count += 1
	return count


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
	match _attack:
		Attack.OVERHEAD:
			_hit(global_position + _aim * overhead_reach, overhead_radius, overhead_damage)
		Attack.SHOVE:
			_hit(global_position + _aim * shove_reach, shove_radius, shove_damage, true)
		Attack.WAR_CRY:
			_war_cry()


func _war_cry() -> void:
	_cry_cd = randf_range(7.0, 9.5)
	announce_buff_fx()
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if enemy == self or not is_instance_valid(enemy):
			continue
		if global_position.distance_to(enemy.global_position) > buff_radius:
			continue
		_buff_ally(enemy)


func announce_buff_fx() -> void:
	modulate = Color(1.35, 1.05, 0.7)
	var tween := create_tween()
	tween.tween_property(self, "modulate", Color.WHITE, 0.45)


func _buff_ally(enemy: Node) -> void:
	if enemy.get_meta(BUFF_META, false):
		return
	if not ("movement_speed" in enemy):
		return
	enemy.set_meta(BUFF_META, true)
	var base_speed: float = float(enemy.movement_speed)
	enemy.movement_speed = base_speed * BUFF_SPEED_MULT
	if enemy is CanvasItem:
		(enemy as CanvasItem).modulate = Color(1.25, 0.95, 0.55)
	var timer := get_tree().create_timer(BUFF_DURATION)
	timer.timeout.connect(func() -> void:
		if not is_instance_valid(enemy):
			return
		enemy.movement_speed = base_speed
		enemy.remove_meta(BUFF_META)
		if enemy is CanvasItem:
			(enemy as CanvasItem).modulate = Color.WHITE
	)


func _hit(center: Vector2, radius: float, damage: float, shove: bool = false) -> void:
	if _landed or not is_instance_valid(_player) or _player.is_invulnerable():
		return
	if center.distance_to(_player.global_position + Vector2(0, 4)) <= radius + 6.0:
		_landed = true
		_player.take_damage(damage, _aim)
		if shove and "_knockback_velocity" in _player:
			_player._knockback_velocity += _aim * 180.0


func _on_animation_finished() -> void:
	if _state == State.ATTACK or _state == State.WINDUP:
		_recover()


func _recover() -> void:
	_state = State.RECOVER
	_timer = 0.6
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
