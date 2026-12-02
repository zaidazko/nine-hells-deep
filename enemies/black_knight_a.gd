extends "res://enemies/enemy.gd"

const FIRE_RING := preload("res://enemies/knight_a_fire_ring.gd")
const SLAM_RADIUS := 46.0
## Dash is sparse in the rotation so melee / fire / leap actually show up.
const ATTACKS := [&"melee", &"fire", &"leap", &"melee", &"fire", &"dash", &"leap"]
const DASH_SPEED := 218.0
const DASH_COOLDOWN := 2.8
const DASH_STANCE_TIME := 1.0
## Carry through the player so a standing still target gets hit unless they dodge.
const DASH_OVERSHOOT := 96.0
const LEAP_TAKEOFF_TIME := 0.16
const LEAP_AIR_TIME := 1.6
const LEAP_DODGE_TIME := 0.65
const LEAP_DROP_TIME := 0.18

var _attack: StringName = &""
var _next_attack := 0
var _recovery := 0.25
var _dash_cooldown := 0.0
var _dash_stance := 0.0
var _dash_destination := Vector2.ZERO
var _dash_committed := false
var _aim := Vector2.RIGHT
var _landing := Vector2.ZERO
var _leap_clock := 0.0
var _hit := false
var _alternate_slash := false
var _fire_ring: Node2D


func _ready() -> void:
	super()
	sprite.frame_changed.connect(_on_attack_frame)
	sprite.animation_finished.connect(_on_animation_finished)


func _physics_process(delta: float) -> void:
	if current_health <= 0.0 or not is_instance_valid(_player):
		return
	_update_flash(delta)
	_dash_cooldown = maxf(0.0, _dash_cooldown - delta)
	velocity = Vector2.ZERO
	if _attack == &"":
		_recovery -= delta
		var distance := global_position.distance_to(_player.global_position)
		var next: StringName = ATTACKS[_next_attack]
		var toward := global_position.direction_to(_player.global_position)
		if absf(toward.x) > 0.05:
			sprite.flip_h = toward.x < 0.0
		if _recovery <= 0.0:
			if next == &"dash":
				if _dash_cooldown <= 0.0 and distance >= 48.0 and distance <= 240.0:
					_next_attack = (_next_attack + 1) % ATTACKS.size()
					_begin_attack(&"dash")
				elif distance < 48.0:
					# Too close to lance — skip dash and use the next tool.
					_next_attack = (_next_attack + 1) % ATTACKS.size()
				else:
					velocity = toward * movement_speed
					sprite.play(&"walk")
			else:
				var attack_range := 24.0 if next == &"melee" else 145.0
				if distance <= attack_range:
					_next_attack = (_next_attack + 1) % ATTACKS.size()
					_begin_attack(next)
				else:
					velocity = toward * movement_speed
					sprite.play(&"walk" if velocity != Vector2.ZERO else &"idle")
		else:
			if distance > 20.0:
				velocity = toward * movement_speed
			sprite.play(&"walk" if velocity != Vector2.ZERO else &"idle")
	elif _attack == &"dash":
		_update_dash(delta)
	elif _attack == &"leap":
		_update_leap(delta)
		return
	move_and_slide()
	if _attack == &"dash" and _dash_committed and velocity != Vector2.ZERO and not _hit:
		_hit_player(22.0, 4.0)


func _begin_attack(attack: StringName) -> void:
	_attack = attack
	_hit = false
	_aim = global_position.direction_to(_player.global_position)
	_landing = _player.global_position
	if attack == &"dash":
		_dash_cooldown = DASH_COOLDOWN
		_dash_stance = DASH_STANCE_TIME
		_dash_committed = false
		_dash_destination = Vector2.ZERO
		sprite.play(&"dash")
		sprite.pause()
		sprite.set_frame_and_progress(0, 0.0)
		return
	if attack == &"leap":
		_leap_clock = 0.0
		sprite.play(&"leap")
		sprite.pause()
		sprite.frame = 4
		queue_redraw()
		return
	var animation := attack
	if attack == &"melee":
		animation = &"melee_2" if _alternate_slash else &"melee_1"
		_alternate_slash = not _alternate_slash
	sprite.play(animation)
	sprite.set_frame_and_progress(0, 0.0)


func _update_dash(delta: float) -> void:
	if not _dash_committed:
		_dash_stance = maxf(0.0, _dash_stance - delta)
		if is_instance_valid(_player):
			_aim = global_position.direction_to(_player.global_position)
			_landing = _player.global_position
			if absf(_aim.x) > 0.05:
				sprite.flip_h = _aim.x < 0.0
		sprite.frame = 0
		if _dash_stance > 0.0:
			return
		# Commit: fling through the player's current line so they must dodge.
		_dash_committed = true
		_dash_destination = _landing + _aim * DASH_OVERSHOOT
		sprite.play()
		sprite.set_frame_and_progress(1, 0.0)
		return
	if sprite.frame >= 1 and sprite.frame <= 4:
		var remaining := (_dash_destination - global_position).dot(_aim)
		velocity = _aim * minf(DASH_SPEED, maxf(remaining, 0.0) / maxf(delta, 0.0001))


func _on_attack_frame() -> void:
	match _attack:
		&"melee":
			var impact_frame := 2 if sprite.animation == &"melee_2" else 6
			if sprite.frame == impact_frame:
				_hit_player(27.0, 3.0, true)
		&"fire":
			if sprite.frame == sprite.sprite_frames.get_frame_count(&"fire") - 1:
				if is_instance_valid(_fire_ring):
					_fire_ring.queue_free()
				_fire_ring = FIRE_RING.new()
				_fire_ring.target = _player
				add_child(_fire_ring)


func _update_leap(delta: float) -> void:
	if _leap_clock >= LEAP_TAKEOFF_TIME + LEAP_AIR_TIME:
		return
	_leap_clock += delta
	var airborne := _leap_clock - LEAP_TAKEOFF_TIME
	var offscreen_height := get_viewport_rect().size.y + 64.0
	if airborne < 0.0:
		_landing = _player.global_position
		var progress := _leap_clock / LEAP_TAKEOFF_TIME
		sprite.frame = 4 + int(progress * 4.0)
		sprite.position = Vector2(0, -offscreen_height * progress)
	elif airborne < LEAP_AIR_TIME - LEAP_DROP_TIME:
		if airborne < LEAP_AIR_TIME - LEAP_DODGE_TIME:
			_landing = _player.global_position
		if sprite.visible:
			sprite.hide()
			set_collision_layer_value(6, false)
			$Hurtbox.set_deferred("monitorable", false)
	elif airborne < LEAP_AIR_TIME:
		var remaining := (LEAP_AIR_TIME - airborne) / LEAP_DROP_TIME
		global_position = _landing
		sprite.show()
		sprite.frame = 9
		sprite.position = Vector2(0, -offscreen_height * remaining)
	else:
		global_position = _landing
		_restore_leap_body()
		sprite.set_frame_and_progress(10, 0.0)
		sprite.play()
		_hit_player(SLAM_RADIUS, 4.0)
		_player._shake_camera(3.0, 6, 0.04, 0.04)
	queue_redraw()


func _restore_leap_body() -> void:
	sprite.position = Vector2.ZERO
	sprite.show()
	set_collision_layer_value(6, true)
	$Hurtbox.set_deferred("monitorable", true)


func _hit_player(radius: float, amount: float, frontal_only := false) -> void:
	if _hit or not is_instance_valid(_player):
		return
	var offset := _player.global_position - global_position
	if offset.length_squared() > radius * radius:
		return
	if frontal_only and offset.normalized().dot(_aim) < 0.0:
		return
	_hit = true
	_player.take_damage(amount, offset.normalized())


func _on_animation_finished() -> void:
	if sprite.animation == &"death":
		queue_free()
	elif _attack == &"dash" and not _dash_committed:
		# Stance holds the first frame; don't end the attack early.
		return
	elif _attack != &"":
		_attack = &""
		_dash_committed = false
		_recovery = 0.35
		sprite.play(&"idle")
		queue_redraw()


func _draw() -> void:
	if _attack == &"leap" and _leap_clock < LEAP_TAKEOFF_TIME + LEAP_AIR_TIME:
		var center := to_local(_landing)
		var warning_elapsed := _leap_clock - (LEAP_TAKEOFF_TIME + LEAP_AIR_TIME - LEAP_DODGE_TIME)
		var flashing := warning_elapsed >= 0.0 and int(warning_elapsed / 0.1) % 2 == 0
		var fill := Color(1.0, 0.18, 0.18, 0.54) if flashing else Color(1.0, 0.08, 0.08, 0.24)
		var outline := Color(1.0, 0.74, 0.74) if flashing else Color(1.0, 0.15, 0.15, 0.95)
		draw_circle(center, SLAM_RADIUS, fill)
		draw_arc(center, SLAM_RADIUS, 0.0, TAU, 40, outline, 2.0)


func _apply_knockback(_direction: Vector2, _strength: float) -> void:
	pass


func _despawn() -> void:
	if _attack == &"leap":
		_restore_leap_body()
	_attack = &""
	queue_redraw()
	if is_instance_valid(_fire_ring):
		_fire_ring.queue_free()
	set_physics_process(false)
	set_deferred("collision_layer", 0)
	set_deferred("collision_mask", 0)
	$Hurtbox.set_deferred("monitorable", false)
	sprite.modulate = Color.WHITE
	sprite.play(&"death")
