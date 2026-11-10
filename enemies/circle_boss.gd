extends "res://enemies/enemy.gd"

# shared timer boss. limbo and lust fill in the attacks.

signal health_changed(current: float, maximum: float)

enum State { INTRO, APPROACH, WINDUP, ACTIVE, RECOVER, DEAD }

@export var display_name := "BOSS"
@export var intro_time := 1.1
@export var approach_time := 1.15
@export var windup_time := 0.7
@export var active_time := 0.4
@export var recover_time := 0.95
@export var stop_distance := 78.0
@export var attack_ids: PackedStringArray = PackedStringArray(["sweep", "ring", "summon"])

var _state: State = State.INTRO
var _attack := ""
var _timer := 0.0
var _facing := Vector2.DOWN
var _enraged := false
var _attack_index := 0
var _dash_dir := Vector2.DOWN
var _dash_left := 0.0


func apply_karma(health_mult: float, recover_scale: float, start_enraged: bool) -> void:
	max_health *= health_mult
	current_health = max_health
	recover_time *= recover_scale
	windup_time *= recover_scale
	if start_enraged:
		_enraged = true
	health_changed.emit(current_health, max_health)


func anger_extra() -> int:
	return 4 if _enraged else 0


func _ready() -> void:
	super()
	attack_range = 0.0
	if _player != null:
		add_collision_exception_with(_player)
	_timer = intro_time
	sprite.play("idle")
	health_changed.emit(current_health, max_health)


func _physics_process(delta: float) -> void:
	if _state == State.DEAD:
		return
	_update_flash(delta)
	_timer -= delta
	var move := Vector2.ZERO
	match _state:
		State.INTRO:
			_face_player()
			if _timer <= 0.0:
				_begin_approach()
		State.APPROACH:
			move = _toward_player() * movement_speed
			if _timer <= 0.0 or _player_distance() < stop_distance:
				_begin_windup()
		State.WINDUP:
			_face_player()
			queue_redraw()
			if _timer <= 0.0:
				_release()
		State.ACTIVE:
			move = _active_move(delta)
			if _timer <= 0.0 and _dash_left <= 0.0:
				_begin_recover()
		State.RECOVER:
			_face_player()
			if _timer <= 0.0:
				_begin_approach()
	_knockback_velocity = _knockback_velocity.move_toward(Vector2.ZERO, knockback_decay * delta)
	velocity = move + _knockback_velocity
	move_and_slide()
	_play_move_anim(move)


func _draw() -> void:
	if _state != State.WINDUP:
		return
	var warn := Color(1.0, 0.32, 0.22, 0.45)
	if _attack == "sweep":
		var pts := PackedVector2Array()
		pts.append(Vector2.ZERO)
		var aim := _facing.angle()
		for i in 8:
			pts.append(Vector2.RIGHT.rotated(aim - 0.75 + 1.5 * float(i) / 7.0) * 74.0)
		draw_colored_polygon(pts, warn)
	elif _attack == "charge":
		draw_line(Vector2.ZERO, _facing * 150.0, warn, 4.0)
	else:
		draw_arc(Vector2.ZERO, 68.0, 0.0, TAU, 28, warn, 2.0)


func _begin_approach() -> void:
	_state = State.APPROACH
	_timer = approach_time * (0.72 if _enraged else 1.0)
	queue_redraw()


func _begin_windup() -> void:
	_state = State.WINDUP
	_attack = attack_ids[_attack_index % attack_ids.size()]
	_attack_index += 1
	_face_player()
	_timer = windup_time * (0.7 if _enraged else 1.0)
	velocity = Vector2.ZERO


func _release() -> void:
	_state = State.ACTIVE
	_timer = active_time
	_do_attack(_attack)
	sprite.play(_attack_anim(_attack))
	queue_redraw()


func _begin_recover() -> void:
	_state = State.RECOVER
	_dash_left = 0.0
	_timer = recover_time * (0.7 if _enraged else 1.0)
	queue_redraw()


func _do_attack(_id: String) -> void:
	pass


func _active_move(delta: float) -> Vector2:
	if _dash_left <= 0.0:
		return Vector2.ZERO
	_dash_left -= delta
	_hurt_player(34.0, 2.0, false)
	return _dash_dir * movement_speed * 6.5


func _attack_anim(id: String) -> String:
	match id:
		"sweep", "charge":
			return "attack1"
		"ring", "spiral":
			return "attack2"
		"stomp":
			return "attack3"
		"summon":
			return "summon"
	return "idle"


func _play_move_anim(move: Vector2) -> void:
	if _state == State.ACTIVE or _state == State.WINDUP:
		return
	sprite.play("walk" if move.length() > 8.0 else "idle")


func _face_player() -> void:
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node2D
		if _player == null:
			return
	var delta := global_position.direction_to(_player.global_position)
	if delta.length() > 0.01:
		_facing = delta
	if _facing.x < -0.05:
		sprite.flip_h = true
	elif _facing.x > 0.05:
		sprite.flip_h = false


func _toward_player() -> Vector2:
	if _player == null or not is_instance_valid(_player):
		return Vector2.ZERO
	return global_position.direction_to(_player.global_position)


func _player_distance() -> float:
	if _player == null or not is_instance_valid(_player):
		return 9999.0
	return global_position.distance_to(_player.global_position)


func _hurt_player(reach: float, amount: float, cone: bool) -> void:
	if _player == null or not is_instance_valid(_player) or not _player.has_method("take_damage"):
		return
	var delta := _player.global_position - global_position
	if delta.length() > reach:
		return
	if cone and delta.length() > 1.0 and _facing.dot(delta.normalized()) < 0.2:
		return
	_player.take_damage(amount, delta.normalized())


func launch_orbs(count: int, spin: float = 0.0) -> void:
	var parent := get_tree().current_scene as Node2D
	if parent == null or projectile_scene == null or count <= 0:
		return
	for i in count:
		var orb := projectile_scene.instantiate() as Node2D
		parent.add_child(orb)
		orb.global_position = global_position
		if orb.has_method("setup"):
			orb.setup(Vector2.RIGHT.rotated(spin + TAU * float(i) / float(count)))


func _apply_damage(amount: float) -> void:
	super(amount)
	health_changed.emit(current_health, max_health)
	if current_health > 0.0 and not _enraged and current_health <= max_health * 0.5:
		_enraged = true


func _die() -> void:
	if _state == State.DEAD:
		return
	_state = State.DEAD
	velocity = Vector2.ZERO
	died.emit()
	sfx.play(death_sound, global_position)
	get_tree().call_group("leveling", "dropXp", global_position, xpValue)
	_drop_coin()
	if sprite.sprite_frames != null and sprite.sprite_frames.has_animation("death"):
		sprite.play("death")
	var tween := create_tween()
	tween.tween_interval(0.75)
	tween.tween_callback(queue_free)
