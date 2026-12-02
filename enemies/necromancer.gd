extends "res://enemies/enemy.gd"

# Final void boss. Arc / volley / summon / dash, plus a shield phase every 8k damage
# taken where the arena fills with delayed ground blasts until the shield breaks.

signal shield_started(maximum: float)
signal shield_health_changed(current: float, maximum: float)
signal shield_broken

enum State { INTRO, APPROACH, WINDUP, ACTIVE, RECOVER, DASH, SHIELD, DEAD }
enum Attack { ARC, VOLLEY, SUMMON }

const ARC_WAVE := preload("res://projectiles/necromancer_arc.gd")
const GROUND_BLAST := preload("res://enemies/necromancer_ground_blast.gd")
const SKELETON_SCENE := preload("res://enemies/skeleton.tscn")
const ANIMATIONS := {
	Attack.ARC: &"attack1",
	Attack.VOLLEY: &"attack2",
	Attack.SUMMON: &"summon",
}
const RELEASE_FRAMES := { Attack.ARC: 4, Attack.VOLLEY: 5, Attack.SUMMON: 5 }
const WINDUP_TIMES := { Attack.ARC: 0.22, Attack.VOLLEY: 0.28, Attack.SUMMON: 0.3 }
const WINDUP_TINT := Color(0.75, 0.45, 1.15)
const SHIELD_TINT := Color(0.45, 0.7, 1.35)
const BODY_CENTER := Vector2(0, -12)
const KNOCKBACK_SCALE := 0.05
const HALO_ECHO_COLOR := Color(0.72, 0.42, 1.35, 0.55)
const HALO_ECHO_SPACING := 10.0
const HALO_ECHO_FADE := 0.22

@export var intro_time: float = 0.5
@export var approach_time_min: float = 0.28
@export var approach_time_max: float = 0.55
@export var stop_distance: float = 70.0
@export var preferred_distance: float = 96.0
@export var recover_time_min: float = 0.28
@export var recover_time_max: float = 0.45
@export var flip_deadzone: float = 8.0
@export_range(0.0, 1.0, 0.05) var dash_chance: float = 0.55
@export var dash_speed: float = 260.0
@export var dash_overshoot: float = 34.0
@export var dash_max_distance: float = 132.0
@export var dash_recover: float = 0.18

@export var arc_count: int = 5
@export var arc_stagger: float = 0.06
@export var arc_spread_degrees: float = 28.0
@export var arc_speed: float = 105.0
@export var arc_max_radius: float = 210.0
@export var arc_damage: float = 6.0

@export var volley_count: int = 16
@export var volley_stagger: float = 0.02
@export var volley_speed: float = 130.0
@export var volley_damage: float = 5.0
@export var volley_inset: float = 8.0

@export var summon_count: int = 3
@export var summon_radius: float = 42.0
@export var summon_speed: float = 130.0
@export var summon_health: float = 1500.0
@export var max_summons_alive: int = 6

@export var shield_max_health: float = 5000.0
@export var shield_phase_damage_step: float = 8000.0
@export var ground_blast_radius: float = 40.0
@export var ground_blast_damage: float = 8.0
@export var ground_blast_warn: float = 1.0
## How long detonated circles stay glowing red.
@export var ground_blast_glow: float = 1.0
## Extra idle time after the glow before the next wave.
@export var ground_blast_gap: float = 1.0
@export var ground_safe_spots: int = 3
## Keep this fraction of possible blast cells (~40% fewer when 0.6).
@export_range(0.1, 1.0, 0.05) var ground_blast_fill: float = 0.6
@export var ignore_wave_health_scale := true

var _state := State.INTRO
var _attack := Attack.ARC
var _history: Array[int] = []
var _timer: float = 0.0
var _windup_elapsed: float = 0.0
var _windup_time: float = 0.5
var _aim := Vector2.RIGHT
var _wall_normal := Vector2.ZERO
var _summons: Array = []
var _attack_token := 0
var _dash_remaining: float = 0.0
var _dash_dir := Vector2.RIGHT
var _dash_echo_distance := 0.0
var _prev_dash_pos := Vector2.ZERO
var _damage_taken := 0.0
var _next_shield_at := 8000.0
var _shield_hp := 0.0
var _ground_wave_token := 0
var _pending_shield := false


func _ready() -> void:
	super()
	exclude_from_recycle = true
	stun_immune = true
	flocking_enabled = false
	_next_shield_at = shield_phase_damage_step
	sprite.frame_changed.connect(_on_frame_changed)
	sprite.animation_finished.connect(_on_animation_finished)
	if _player != null:
		add_collision_exception_with(_player)
		_player.add_collision_exception_with(self)
	_timer = intro_time
	sprite.play("idle")


func setup_as_boss() -> void:
	exclude_from_recycle = true
	stun_immune = true


func take_damage(
	amount: float,
	hit_direction: Vector2 = Vector2.ZERO,
	knockback_strength: float = 0.0,
	counts_for_shock: bool = false,
	is_crit: bool = false
) -> void:
	if amount <= 0.0 or current_health <= 0.0:
		return
	if _state == State.SHIELD:
		_damage_shield(amount, is_crit)
		return
	var before := current_health
	super.take_damage(amount, hit_direction, knockback_strength, counts_for_shock, is_crit)
	if current_health <= 0.0:
		return
	_damage_taken += before - current_health
	_check_shield_threshold()


func _damage_shield(amount: float, is_crit: bool) -> void:
	var dealt := minf(amount, _shield_hp)
	_shield_hp = maxf(_shield_hp - amount, 0.0)
	_spawn_damage_number(dealt, is_crit)
	_play_hit_flash()
	sfx.play("enemyHit", global_position)
	shield_health_changed.emit(_shield_hp, shield_max_health)
	if _shield_hp <= 0.0:
		_end_shield_phase()


func _check_shield_threshold() -> void:
	if _state == State.SHIELD or _pending_shield or current_health <= 0.0:
		return
	if _damage_taken < _next_shield_at:
		return
	_next_shield_at += shield_phase_damage_step
	_pending_shield = true
	# Finish the current action, then enter shield.
	if _state in [State.INTRO, State.APPROACH, State.RECOVER]:
		_begin_shield_phase()


func _physics_process(delta: float) -> void:
	if _state == State.DEAD:
		return
	_update_flash(delta)
	_prune_summons()
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node2D
		if _player == null:
			return

	var move := Vector2.ZERO
	match _state:
		State.INTRO, State.RECOVER:
			_timer -= delta
			if _timer <= 0.0:
				if _pending_shield:
					_begin_shield_phase()
				else:
					_enter_approach()
		State.APPROACH:
			_timer -= delta
			move = _approach_velocity()
			if _timer <= 0.0 or _distance_to_player() <= stop_distance:
				if _pending_shield:
					_begin_shield_phase()
					move = Vector2.ZERO
				elif randf() < dash_chance:
					_start_dash()
					move = Vector2.ZERO
				else:
					_start_windup()
					move = Vector2.ZERO
		State.WINDUP:
			_windup_elapsed += delta
			_face_player()
			_apply_windup_tint(clampf(_windup_elapsed / _windup_time, 0.0, 1.0))
		State.ACTIVE:
			pass
		State.DASH:
			move = _dash_velocity(delta)
		State.SHIELD:
			move = _shield_move_velocity()
			_timer -= delta
			if _timer <= 0.0:
				_fire_ground_wave()
				# Warn + red glow hold + pause before the next wave.
				_timer = ground_blast_warn + ground_blast_glow + ground_blast_gap

	_update_animation(move)
	_knockback_velocity = _knockback_velocity.move_toward(Vector2.ZERO, knockback_decay * delta)
	if _state == State.SHIELD:
		_knockback_velocity = Vector2.ZERO
	velocity = move + _knockback_velocity
	move_and_slide()
	if _state == State.DASH:
		_emit_halo_echoes()
	_wall_normal = Vector2.ZERO
	for i in get_slide_collision_count():
		var hit := get_slide_collision(i)
		if hit.get_collider() is TileMapLayer or hit.get_collider() is StaticBody2D:
			_wall_normal = hit.get_normal()
			if _state == State.DASH:
				_finish_dash()
				break


func _process_shooting(_delta: float) -> void:
	pass


func _enter_approach() -> void:
	_state = State.APPROACH
	_timer = randf_range(approach_time_min, approach_time_max)
	sprite.modulate = NORMAL_MODULATE


func _begin_shield_phase() -> void:
	_pending_shield = false
	_state = State.SHIELD
	_attack_token += 1
	_ground_wave_token += 1
	_shield_hp = shield_max_health
	_timer = 0.35
	sprite.speed_scale = 1.0
	sprite.modulate = SHIELD_TINT
	sprite.play("summon")
	shield_started.emit(shield_max_health)
	shield_health_changed.emit(_shield_hp, shield_max_health)


func _end_shield_phase() -> void:
	_ground_wave_token += 1
	_shield_hp = 0.0
	shield_broken.emit()
	_state = State.RECOVER
	_timer = 0.45
	sprite.modulate = NORMAL_MODULATE
	sprite.play("idle")


func _shield_move_velocity() -> Vector2:
	var center := _arena_center()
	var to_center := center - global_position
	if to_center.length() <= 6.0:
		return Vector2.ZERO
	return to_center.normalized() * movement_speed * 1.6


func _arena_center() -> Vector2:
	var cam := get_viewport().get_camera_2d()
	if cam != null:
		return cam.get_screen_center_position()
	var view := get_viewport().get_visible_rect().size
	return view * 0.5


func _fire_ground_wave() -> void:
	var parent := get_parent()
	if parent == null or _state != State.SHIELD:
		return
	var token := _ground_wave_token
	var rect := _camera_world_rect().grow(-18.0)
	var radius := ground_blast_radius
	var step := radius * 1.55
	var cols := maxi(1, int(ceil(rect.size.x / step)))
	var rows := maxi(1, int(ceil(rect.size.y / step)))
	var cells: Array = []
	for y in rows:
		for x in cols:
			cells.append(Vector2i(x, y))
	# Leave a few open cells so the player has somewhere to stand.
	var safe := mini(ground_safe_spots, maxi(1, cells.size() / 5))
	cells.shuffle()
	var blocked: Dictionary = {}
	for i in safe:
		blocked[cells[i]] = true
	for cell_variant in cells:
		if token != _ground_wave_token or _state != State.SHIELD:
			return
		var cell: Vector2i = cell_variant
		if blocked.has(cell):
			continue
		# Drop ~40% of remaining cells so the floor isn't fully packed.
		if randf() > ground_blast_fill:
			continue
		var at := Vector2(
			rect.position.x + (float(cell.x) + 0.5) * step,
			rect.position.y + (float(cell.y) + 0.5) * step
		)
		# Jitter slightly so patterns don't look grid-perfect every wave.
		at += Vector2(randf_range(-6.0, 6.0), randf_range(-6.0, 6.0))
		var blast: Node2D = GROUND_BLAST.new()
		parent.add_child(blast)
		blast.global_position = at
		blast.call("setup", radius, ground_blast_damage, ground_blast_warn, ground_blast_glow)


func _start_dash() -> void:
	_state = State.DASH
	_dash_dir = _direction_to_player()
	if _dash_dir.is_zero_approx():
		_dash_dir = Vector2.RIGHT if not sprite.flip_h else Vector2.LEFT
	var distance := mini(_distance_to_player() + dash_overshoot, dash_max_distance)
	_dash_remaining = maxf(distance, 48.0)
	_dash_echo_distance = 0.0
	_prev_dash_pos = global_position
	sprite.modulate = WINDUP_TINT
	sprite.speed_scale = 1.6
	sprite.play("walk")
	if absf(_dash_dir.x) > 0.05:
		sprite.flip_h = _dash_dir.x < 0.0


func _dash_velocity(delta: float) -> Vector2:
	if _dash_remaining <= 0.0:
		_finish_dash()
		return Vector2.ZERO
	var step := dash_speed * delta
	_dash_remaining = maxf(_dash_remaining - step, 0.0)
	if _dash_remaining <= 0.0:
		_finish_dash()
	return _dash_dir * dash_speed


func _finish_dash() -> void:
	if _state != State.DASH:
		return
	if _pending_shield:
		_begin_shield_phase()
		return
	_state = State.RECOVER
	_timer = dash_recover
	_dash_remaining = 0.0
	sprite.speed_scale = 1.0
	sprite.modulate = NORMAL_MODULATE
	sprite.play("idle")


func _emit_halo_echoes() -> void:
	var traveled := global_position.distance_to(_prev_dash_pos)
	if traveled < 0.5:
		_prev_dash_pos = global_position
		return
	while _dash_echo_distance < traveled:
		var t := _dash_echo_distance / traveled
		var sample := _prev_dash_pos.lerp(global_position, t)
		_spawn_halo_echo(sample)
		_dash_echo_distance += HALO_ECHO_SPACING
	_dash_echo_distance -= traveled
	_prev_dash_pos = global_position


func _spawn_halo_echo(sample: Vector2) -> void:
	var parent := get_parent()
	if parent == null or sprite.sprite_frames == null:
		return
	var echo := Sprite2D.new()
	echo.texture = sprite.sprite_frames.get_frame_texture(sprite.animation, sprite.frame)
	echo.centered = sprite.centered
	echo.offset = sprite.offset
	echo.flip_h = sprite.flip_h
	echo.flip_v = sprite.flip_v
	echo.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	echo.modulate = HALO_ECHO_COLOR
	echo.z_as_relative = false
	echo.z_index = maxi(z_index - 1, -1)
	parent.add_child(echo)
	echo.global_transform = sprite.global_transform
	echo.global_position = (echo.global_position + sample - global_position).round()
	var fade := echo.create_tween()
	fade.tween_property(echo, "modulate:a", 0.0, HALO_ECHO_FADE)
	fade.tween_callback(echo.queue_free)


func _start_windup() -> void:
	_attack = _pick_attack()
	_state = State.WINDUP
	_windup_elapsed = 0.0
	_windup_time = WINDUP_TIMES[_attack]
	_aim = _direction_to_player()
	sprite.speed_scale = 1.4
	sprite.play(ANIMATIONS[_attack])
	sprite.frame = 0
	_face_player()


func _pick_attack() -> Attack:
	var options: Array[int] = [Attack.ARC, Attack.VOLLEY, Attack.SUMMON]
	if _summons.size() >= max_summons_alive:
		options.erase(Attack.SUMMON)
	if _history.size() >= 2 and _history[-1] == _history[-2]:
		options.erase(_history[-1])
	if options.is_empty():
		options = [Attack.ARC, Attack.VOLLEY]
	var pick: int = options[randi() % options.size()]
	_history.append(pick)
	if _history.size() > 4:
		_history.pop_front()
	return pick as Attack


func _on_frame_changed() -> void:
	if _state != State.WINDUP:
		return
	if sprite.frame != RELEASE_FRAMES.get(_attack, 4):
		return
	_state = State.ACTIVE
	sprite.speed_scale = 1.0
	sprite.modulate = NORMAL_MODULATE
	_attack_token += 1
	match _attack:
		Attack.ARC:
			_fire_arc_barrage(_attack_token)
		Attack.VOLLEY:
			_fire_screen_volley(_attack_token)
		Attack.SUMMON:
			_spawn_skeletons()


func _on_animation_finished() -> void:
	if _state == State.SHIELD:
		sprite.play("idle")
		return
	if _state == State.ACTIVE or _state == State.WINDUP:
		if _pending_shield:
			_begin_shield_phase()
		else:
			_enter_recover()


func _enter_recover() -> void:
	_state = State.RECOVER
	_timer = randf_range(recover_time_min, recover_time_max)
	sprite.speed_scale = 1.0
	sprite.modulate = NORMAL_MODULATE
	sprite.play("idle")


func _fire_arc_barrage(token: int) -> void:
	var parent := get_parent()
	if parent == null:
		return
	var base_aim := _direction_to_player()
	var half := float(arc_count - 1) * 0.5
	for i in arc_count:
		if token != _attack_token or current_health <= 0.0 or _state == State.SHIELD:
			return
		var offset_deg := (float(i) - half) * (arc_spread_degrees / maxf(float(arc_count - 1), 1.0))
		var aim := base_aim.rotated(deg_to_rad(offset_deg))
		var arc: Node2D = ARC_WAVE.new()
		arc.speed = arc_speed
		arc.max_radius = arc_max_radius
		arc.damage = arc_damage
		parent.add_child(arc)
		arc.global_position = global_position + BODY_CENTER
		arc.call("setup", aim)
		if i < arc_count - 1:
			await get_tree().create_timer(arc_stagger, false).timeout


func _fire_screen_volley(token: int) -> void:
	var parent := get_parent()
	if parent == null or projectile_scene == null:
		return
	var rect := _camera_world_rect().grow(-volley_inset)
	if rect.size.x <= 8.0 or rect.size.y <= 8.0:
		rect = Rect2(global_position - Vector2(120, 80), Vector2(240, 160))
	for i in volley_count:
		if token != _attack_token or current_health <= 0.0 or not is_instance_valid(_player) or _state == State.SHIELD:
			return
		var origin := _edge_point_on_rect(rect, float(i) / float(volley_count))
		var target := _player.global_position + Vector2(0, 4)
		var aim := origin.direction_to(target)
		if aim.is_zero_approx():
			aim = Vector2.RIGHT
		var bullet := projectile_scene.instantiate()
		parent.add_child(bullet)
		bullet.global_position = origin
		if bullet is CanvasItem:
			(bullet as CanvasItem).modulate = Color(0.75, 0.45, 1.35)
		if "speed" in bullet:
			bullet.speed = volley_speed
		if "damage" in bullet:
			bullet.damage = volley_damage
		if "lifetime" in bullet:
			bullet.lifetime = 4.0
		if bullet.has_method("setup"):
			bullet.call("setup", aim)
		if i < volley_count - 1:
			await get_tree().create_timer(volley_stagger, false).timeout


func _spawn_skeletons() -> void:
	var parent := get_parent()
	if parent == null:
		return
	_prune_summons()
	var room := maxi(0, max_summons_alive - _summons.size())
	var count := mini(summon_count, room)
	if count <= 0:
		return
	var arena := _camera_world_rect().grow(-24.0)
	for i in count:
		var angle := TAU * float(i) / float(count) + randf_range(-0.2, 0.2)
		var at := global_position + Vector2.RIGHT.rotated(angle) * summon_radius
		at.x = clampf(at.x, arena.position.x, arena.end.x)
		at.y = clampf(at.y, arena.position.y, arena.end.y)
		var skeleton := SKELETON_SCENE.instantiate()
		skeleton.max_health = summon_health
		skeleton.movement_speed = summon_speed
		skeleton.exclude_from_recycle = true
		skeleton.flocking_enabled = false
		skeleton.contact_damage = 3.0
		skeleton.set_meta("ignore_knockback", true)
		parent.add_child(skeleton)
		skeleton.global_position = at
		# Lane-keep pins Greed skeletons to spawn Y; unlock so void summons can leave the top.
		if skeleton.has_method("chase_freely"):
			skeleton.chase_freely()
		_summons.append(skeleton)


func _prune_summons() -> void:
	var kept: Array = []
	for node in _summons:
		if is_instance_valid(node) and node.current_health > 0.0:
			kept.append(node)
	_summons = kept


func _camera_world_rect() -> Rect2:
	var cam := get_viewport().get_camera_2d()
	var view := get_viewport().get_visible_rect().size
	if cam == null:
		return Rect2(global_position - view * 0.5, view)
	var half := (view * 0.5) / cam.zoom
	return Rect2(cam.get_screen_center_position() - half, half * 2.0)


func _edge_point_on_rect(rect: Rect2, t: float) -> Vector2:
	var perimeter := (rect.size.x + rect.size.y) * 2.0
	var dist := fposmod(t, 1.0) * perimeter
	if dist <= rect.size.x:
		return Vector2(rect.position.x + dist, rect.position.y)
	dist -= rect.size.x
	if dist <= rect.size.y:
		return Vector2(rect.end.x, rect.position.y + dist)
	dist -= rect.size.y
	if dist <= rect.size.x:
		return Vector2(rect.end.x - dist, rect.end.y)
	dist -= rect.size.x
	return Vector2(rect.position.x, rect.end.y - dist)


func _approach_velocity() -> Vector2:
	var distance := _distance_to_player()
	var dir := _direction_to_player()
	if distance > preferred_distance:
		pass
	elif distance < stop_distance * 0.7:
		dir = -dir
	else:
		return Vector2.ZERO
	if dir.is_zero_approx():
		return Vector2.ZERO
	var move := dir * movement_speed
	if not _wall_normal.is_zero_approx() and move.normalized().dot(_wall_normal) < -0.5:
		move = _slide_along_wall(move, _wall_normal)
	return move


func _update_animation(chase_velocity: Vector2) -> void:
	if _state == State.WINDUP or _state == State.ACTIVE or _state == State.DASH:
		return
	if _state == State.SHIELD:
		if chase_velocity.length() > 1.0:
			sprite.play("walk")
			if chase_velocity.x < -flip_deadzone:
				sprite.flip_h = true
			elif chase_velocity.x > flip_deadzone:
				sprite.flip_h = false
		elif sprite.animation != &"summon" or not sprite.is_playing():
			sprite.play("idle")
		return
	if chase_velocity.length() > 1.0:
		sprite.play("walk")
		if chase_velocity.x < -flip_deadzone:
			sprite.flip_h = true
		elif chase_velocity.x > flip_deadzone:
			sprite.flip_h = false
	else:
		sprite.play("idle")


func _face_player() -> void:
	var dir := _direction_to_player()
	if absf(dir.x) > 0.05:
		sprite.flip_h = dir.x < 0.0
	_aim = dir


func _apply_windup_tint(amount: float) -> void:
	sprite.modulate = NORMAL_MODULATE.lerp(WINDUP_TINT, amount)


func _direction_to_player() -> Vector2:
	if not is_instance_valid(_player):
		return _aim if not _aim.is_zero_approx() else Vector2.RIGHT
	var dir := global_position.direction_to(_player.global_position)
	return dir if not dir.is_zero_approx() else Vector2.RIGHT


func _distance_to_player() -> float:
	if not is_instance_valid(_player):
		return INF
	return global_position.distance_to(_player.global_position)


func _apply_knockback(hit_direction: Vector2, knockback_strength: float) -> void:
	if _state == State.SHIELD:
		return
	super(hit_direction, knockback_strength * KNOCKBACK_SCALE)


func _despawn() -> void:
	_state = State.DEAD
	_attack_token += 1
	_ground_wave_token += 1
	_shield_hp = 0.0
	shield_broken.emit()
	remove_from_group("enemies")
	remove_from_group("bosses")
	velocity = Vector2.ZERO
	$CollisionShape2D.set_deferred("disabled", true)
	$Hurtbox.set_deferred("monitorable", false)
	var shadow := get_node_or_null("Shadow")
	if shadow:
		shadow.hide()
	sprite.modulate = NORMAL_MODULATE
	sprite.speed_scale = 1.0
	sprite.play("death")
	await sprite.animation_finished
	queue_free()
