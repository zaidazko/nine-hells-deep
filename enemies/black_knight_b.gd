extends "res://enemies/enemy.gd"

const EARTH_WAVE := preload("res://enemies/knight_b_earth_wave.gd")
const LASER := preload("res://enemies/knight_b_laser.gd")
const FIREBALL := preload("res://projectiles/demon_orb.tscn")
const ATTACKS := [&"earth", &"fire", &"laser"]
const LASER_DURATION := 2.0
const LASER_COUNT := 6
const LASER_CENTER_ARRIVE := 20.0
const FIREBALL_WAVES := 3
const FIREBALLS_PER_WAVE := 5
const FIREBALL_WAVE_DELAY := 0.14
const FIREBALL_WALL_BOUNCES := 3
const MIN_DISTANCE := 140.0
const MAX_DISTANCE := 200.0

var _attack: StringName = &""
var _next_attack := 0
var _recovery := 1.0
var _released := false
var _laser_time := 0.0
var _laser_approach := false
var _spell: Node2D
var _spells: Array[Node2D] = []
var _wall_normal := Vector2.ZERO
var _fire_volley_id := 0


func _ready() -> void:
	super()
	sprite.frame_changed.connect(_on_attack_frame)
	sprite.animation_finished.connect(_on_animation_finished)


func _physics_process(delta: float) -> void:
	if current_health <= 0.0:
		return
	_update_flash(delta)
	if not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node2D
		if _player == null:
			return
	velocity = Vector2.ZERO
	if _attack == &"laser" and _released and _laser_time > 0.0:
		_laser_time = maxf(0.0, _laser_time - delta)
		if _laser_time <= 0.0:
			_clear_spell()
			sprite.play()
	elif _laser_approach:
		_update_laser_approach()
	elif _attack == &"":
		_recovery = maxf(0.0, _recovery - delta)
		var toward := global_position.direction_to(_player.global_position)
		var distance := global_position.distance_to(_player.global_position)
		if absf(toward.x) > 0.05:
			sprite.flip_h = toward.x < 0.0
		if distance <= detection_range:
			if distance < MIN_DISTANCE:
				velocity = -toward * movement_speed
			elif distance > MAX_DISTANCE:
				velocity = toward * movement_speed
			velocity = _slide_along_wall(velocity, _wall_normal)
			if _recovery <= 0.0 and distance <= attack_range:
				var next: StringName = ATTACKS[_next_attack]
				_next_attack = (_next_attack + 1) % ATTACKS.size()
				if next == &"laser":
					_begin_laser_approach()
				else:
					_begin_attack(next)
				velocity = Vector2.ZERO
		if _attack == &"" and not _laser_approach:
			sprite.play(&"walk" if velocity != Vector2.ZERO else &"idle")
	move_and_slide()
	_wall_normal = Vector2.ZERO
	for i in get_slide_collision_count():
		var collision := get_slide_collision(i)
		if collision.get_collider() is TileMapLayer or collision.get_collider() is StaticBody2D:
			_wall_normal = collision.get_normal()


func _begin_laser_approach() -> void:
	_laser_approach = true
	_attack = &""
	_released = false
	_laser_time = 0.0
	_clear_spell()


func _update_laser_approach() -> void:
	var center := _arena_center()
	var to_center := center - global_position
	var distance := to_center.length()
	if distance <= LASER_CENTER_ARRIVE:
		_laser_approach = false
		_begin_attack(&"laser")
		return
	var dir := to_center / distance
	if absf(dir.x) > 0.05:
		sprite.flip_h = dir.x < 0.0
	velocity = _slide_along_wall(dir * movement_speed, _wall_normal)
	sprite.play(&"walk")


func _arena_center() -> Vector2:
	var parent := get_parent()
	if parent != null:
		var enclosure := parent.get_node_or_null("SpikeEnclosure")
		if enclosure != null and enclosure.has_method("interior_rect"):
			return enclosure.interior_rect().get_center()
		if "arena_rect" in parent:
			var rect: Rect2 = parent.get("arena_rect")
			if rect.size != Vector2.ZERO:
				return rect.get_center()
	var cam := get_viewport().get_camera_2d()
	if cam != null:
		return cam.get_screen_center_position()
	return global_position


func _begin_attack(attack: StringName) -> void:
	_fire_volley_id += 1
	_laser_approach = false
	_attack = attack
	_released = false
	_laser_time = 0.0
	if is_instance_valid(_player):
		sprite.flip_h = _player.global_position.x < global_position.x
	sprite.speed_scale = 1.45 if attack == &"earth" else 1.0
	sprite.play(attack)
	sprite.set_frame_and_progress(0, 0.0)
	if attack == &"laser" and is_instance_valid(_player):
		_spawn_laser_ring()


func _spawn_laser_ring() -> void:
	_clear_spell()
	var origin := get_firing_origin()
	# Equal 60° spokes; one spoke starts aimed at the player.
	var base := origin.direction_to(_player.global_position + Vector2(0, 4)).angle()
	for i in LASER_COUNT:
		var beam := LASER.new()
		beam.caster = self
		beam.target = _player
		beam.track_target = false
		beam.direction = Vector2.RIGHT.rotated(base + TAU * float(i) / float(LASER_COUNT))
		get_parent().add_child(beam)
		beam.global_position = origin
		_spells.append(beam)
	_spell = _spells[0] if not _spells.is_empty() else null


func _on_attack_frame() -> void:
	if current_health <= 0.0 or _released or sprite.frame != 6 or not is_instance_valid(_player):
		return
	if _attack == &"fire":
		_released = true
		_fireball_volley(_fire_volley_id)
	elif _attack == &"laser":
		_released = true
		_laser_time = LASER_DURATION
		sprite.pause()
		for spell in _spells:
			if is_instance_valid(spell):
				spell.fire()


func _fireball_volley(volley_id: int) -> void:
	for wave in FIREBALL_WAVES:
		if current_health <= 0.0 or volley_id != _fire_volley_id or not is_instance_valid(_player):
			return
		var origin := get_firing_origin()
		var aim := origin.direction_to(_player.global_position + Vector2(0, 4))
		for shot in FIREBALLS_PER_WAVE:
			var spread := (float(shot) - (FIREBALLS_PER_WAVE - 1) * 0.5) * 0.14
			var orb := FIREBALL.instantiate()
			orb.speed = 145.0
			orb.lifetime = 5.5
			orb.damage = 3.0
			orb.wall_bounces = FIREBALL_WALL_BOUNCES
			orb.seek_player_on_bounce = true
			get_parent().add_child(orb)
			orb.global_position = origin
			orb.setup(aim.rotated(spread))
		if wave < FIREBALL_WAVES - 1:
			await get_tree().create_timer(FIREBALL_WAVE_DELAY, false).timeout


func get_firing_origin() -> Vector2:
	return projectile_spawn.global_position + Vector2(-20.0 if sprite.flip_h else 20.0, 0.0)


func _on_animation_finished() -> void:
	if sprite.animation == &"death":
		queue_free()
		return
	if current_health <= 0.0 or _attack == &"":
		return
	if _attack == &"earth" and is_instance_valid(_player):
		var wave := EARTH_WAVE.new()
		wave.caster = self
		wave.target = _player
		wave.direction = global_position.direction_to(_player.global_position + EARTH_WAVE.TARGET_OFFSET)
		get_parent().add_child(wave)
		wave.global_position = global_position
		_player._shake_camera(3.0, 6, 0.04, 0.04)
	_attack = &""
	_recovery = 1.2
	sprite.speed_scale = 1.0
	sprite.play(&"idle")


func _clear_spell() -> void:
	for spell in _spells:
		if is_instance_valid(spell):
			spell.queue_free()
	_spells.clear()
	_spell = null


func _apply_knockback(_direction: Vector2, _strength: float) -> void:
	pass


func _despawn() -> void:
	_fire_volley_id += 1
	_attack = &""
	_laser_approach = false
	_clear_spell()
	remove_from_group("enemies")
	set_physics_process(false)
	set_deferred("collision_layer", 0)
	set_deferred("collision_mask", 0)
	$Hurtbox.set_deferred("monitorable", false)
	sprite.modulate = Color.WHITE
	sprite.speed_scale = 1.0
	sprite.play(&"death")
