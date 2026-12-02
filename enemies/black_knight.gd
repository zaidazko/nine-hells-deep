extends "res://enemies/enemy.gd"

# Black Knight_C, the Wrath boss. Walks toward the player for a moment, plants its feet,
# commits to one of three telegraphed attacks, then stands still long enough to be punished.
#   Lunge: dashes through the player's position and skids to a stop past it.
#   Arc:   a wide crescent of fire that has to be rolled through.
#   Slam:  fire pillar that sprays fans of orbs at the player.

enum State { INTRO, APPROACH, WINDUP, ACTIVE, RECOVER, DEAD }
enum Attack { LUNGE, ARC, SLAM }

const ARC_WAVE := preload("res://projectiles/arc_wave.gd")
const ANIMATIONS := { Attack.LUNGE: &"attack1", Attack.ARC: &"attack2", Attack.SLAM: &"attack3" }
## First frame of each attack's swing; every frame before it is the windup.
const RELEASE_FRAMES := { Attack.LUNGE: 4, Attack.ARC: 5, Attack.SLAM: 6 }
## ~35% faster cadence than the original 0.5 / 0.6 / 0.7 telegraph windows.
const WINDUP_TIMES := { Attack.LUNGE: 0.37, Attack.ARC: 0.44, Attack.SLAM: 0.52 }
const WINDUP_TINT := Color(1.0, 0.4, 0.35)
## Where the slam's fire pillar lands, for a knight facing right.
const SLAM_OFFSET := Vector2(46, -2)
## Roughly the middle of the knight's body, where the arc leaves from.
const BODY_CENTER := Vector2(0, -14)

@export var intro_time: float = 1.2
@export var approach_time_min: float = 0.75
@export var approach_time_max: float = 1.5
## Stops walking once this close; it's a boss, not a swarmer.
@export var stop_distance: float = 90.0
@export var lunge_range: float = 110.0
@export var lunge_speed: float = 280.0
## How far past the player's position the lunge carries on.
@export var lunge_overshoot: float = 70.0
@export var lunge_max_distance: float = 320.0
@export var lunge_damage: float = 4.0
@export var skid_time: float = 0.25
@export var arc_echo_delay: float = 0.4
@export var slam_volleys: int = 3
@export var slam_volley_delay: float = 0.15
@export var slam_orbs: int = 7
@export var slam_spread_degrees: float = 50.0
@export var slam_orb_speed: float = 110.0
@export var slam_orb_damage: float = 3.0
## Boss fight only: orbs bounce once, then despawn on the second wall hit. Fraud elite keeps 0.
@export var orb_wall_bounces: int = 0
@export var ring_count: int = 12
@export var recover_time_min: float = 0.5
@export var recover_time_max: float = 0.75
## Below half health it recovers and winds up faster and adds extra projectiles.
@export var enraged_recover_scale: float = 0.7
@export var enraged_windup_scale: float = 0.85
@export var flip_deadzone: float = 10.0
## Wave elites keep authored HP (boss fight HP is not stage-scaled either).
@export var ignore_wave_health_scale := false

@onready var melee_hitbox: Area2D = $MeleeHitbox

var _state := State.INTRO
var _attack := Attack.ARC
var _history: Array[int] = []
var _timer: float = 0.0
var _windup_elapsed: float = 0.0
var _windup_time: float = 0.5
var _dash_direction := Vector2.RIGHT
var _dash_remaining: float = 0.0
var _skid_elapsed: float = 0.0
var _melee_landed := false
var _enraged := false
var _wall_normal := Vector2.ZERO


func _ready() -> void:
	super()
	sprite.frame_changed.connect(_on_frame_changed)
	sprite.animation_finished.connect(_on_animation_finished)
	# The lunge has to carry through the player, and a boss shouldn't pin them to walls.
	if _player != null:
		add_collision_exception_with(_player)
		_player.add_collision_exception_with(self)
	_timer = intro_time
	sprite.play("idle")


func is_enraged() -> bool:
	return _enraged


func _physics_process(delta: float) -> void:
	if _state == State.DEAD:
		return
	_update_flash(delta)
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node2D
		if _player == null:
			return

	var move := Vector2.ZERO
	match _state:
		State.INTRO, State.RECOVER:
			_timer -= delta
			if _timer <= 0.0:
				_enter_approach()
		State.APPROACH:
			_timer -= delta
			move = _approach_velocity()
			if _timer <= 0.0 or _distance_to_player() <= stop_distance:
				_start_windup()
				move = Vector2.ZERO
		State.WINDUP:
			_windup_elapsed += delta
			_face_player()
			_apply_windup_tint(clampf(_windup_elapsed / _windup_time, 0.0, 1.0))
		State.ACTIVE:
			if _attack == Attack.LUNGE:
				move = _lunge_velocity(delta)

	_update_animation(move)
	velocity = move
	move_and_slide()
	_wall_normal = Vector2.ZERO
	for i in get_slide_collision_count():
		var collision := get_slide_collision(i)
		if collision.get_collider() is TileMapLayer or collision.get_collider() is StaticBody2D:
			_wall_normal = collision.get_normal()
			break

	if _state == State.ACTIVE and _attack == Attack.LUNGE:
		_check_melee()
		# Running into a rock ends the dash early.
		if _dash_remaining > 0.0 and not _wall_normal.is_zero_approx():
			_dash_remaining = 0.0


func _distance_to_player() -> float:
	return global_position.distance_to(_player.global_position)


func _enter_approach() -> void:
	_state = State.APPROACH
	_timer = randf_range(approach_time_min, approach_time_max)


func _enter_recover() -> void:
	_state = State.RECOVER
	_timer = randf_range(recover_time_min, recover_time_max) * (enraged_recover_scale if _enraged else 1.0)
	sprite.speed_scale = 1.0
	sprite.play("idle")


func _approach_velocity() -> Vector2:
	var move := global_position.direction_to(_player.global_position) * movement_speed
	# Follow walls around rocks instead of pushing into them.
	if not _wall_normal.is_zero_approx() and move.normalized().dot(_wall_normal) < -0.5:
		var tangent := _wall_normal.orthogonal()
		if tangent.dot(move) < 0.0:
			tangent = -tangent
		move = tangent * movement_speed
	return move


func _pick_attack() -> Attack:
	var distance := _distance_to_player()
	var options: Array[int] = []
	if distance < lunge_range:
		options = [Attack.LUNGE, Attack.LUNGE, Attack.ARC, Attack.SLAM]
	elif distance < 220.0:
		options = [Attack.ARC, Attack.SLAM, Attack.LUNGE]
	else:
		options = [Attack.ARC, Attack.SLAM]
	# Never the same attack three times running.
	if _history.size() >= 2 and _history[-1] == _history[-2]:
		var repeated := _history[-1]
		options.assign(options.filter(func(attack: int) -> bool: return attack != repeated))
	var pick: int = options.pick_random()
	_history.append(pick)
	if _history.size() > 2:
		_history.pop_front()
	return pick as Attack


## Pass an Attack to skip the random pick (scripted openers, tests).
func _start_windup(attack: int = -1) -> void:
	_attack = _pick_attack() if attack < 0 else attack as Attack
	_state = State.WINDUP
	_windup_elapsed = 0.0
	_windup_time = WINDUP_TIMES[_attack] * (enraged_windup_scale if _enraged else 1.0)
	var animation: StringName = ANIMATIONS[_attack]
	# Stretch the windup frames so the swing lands right as the windup ends.
	sprite.speed_scale = (RELEASE_FRAMES[_attack] / sprite.sprite_frames.get_animation_speed(animation)) / _windup_time
	sprite.play(animation)
	sprite.frame = 0
	_face_player()
	match _attack:
		Attack.LUNGE:
			sfx.play("blackKnightLunge", global_position)
		Attack.ARC:
			sfx.play("blackKnightArc", global_position)
		Attack.SLAM:
			sfx.play("blackKnightSlam", global_position)


func _apply_windup_tint(progress: float) -> void:
	if _flash_time_remaining > 0.0:
		return
	var pulse := 0.6 + 0.4 * sin(_windup_elapsed * 30.0)
	sprite.modulate = NORMAL_MODULATE.lerp(WINDUP_TINT, progress * pulse)


func _on_frame_changed() -> void:
	if _state != State.WINDUP or sprite.animation != ANIMATIONS[_attack] or sprite.frame != RELEASE_FRAMES[_attack]:
		return
	sprite.speed_scale = 1.0
	if _flash_time_remaining <= 0.0:
		sprite.modulate = NORMAL_MODULATE
	_state = State.ACTIVE
	match _attack:
		Attack.LUNGE:
			_start_lunge()
		Attack.ARC:
			_release_arc()
		Attack.SLAM:
			_release_slam()


func _on_animation_finished() -> void:
	if _state == State.ACTIVE and _attack != Attack.LUNGE:
		_enter_recover()


func _start_lunge() -> void:
	var to_player := _player.global_position - global_position
	_dash_direction = to_player.normalized() if not to_player.is_zero_approx() else Vector2.RIGHT
	_dash_remaining = minf(to_player.length() + lunge_overshoot, lunge_max_distance)
	_skid_elapsed = 0.0
	_melee_landed = false
	sprite.flip_h = _dash_direction.x < 0.0


func _lunge_velocity(delta: float) -> Vector2:
	if _dash_remaining > 0.0:
		_dash_remaining -= lunge_speed * delta
		return _dash_direction * lunge_speed
	_skid_elapsed += delta
	var progress := _skid_elapsed / skid_time
	if progress >= 1.0:
		_enter_recover()
		return Vector2.ZERO
	return _dash_direction * lunge_speed * (1.0 - progress)


func _check_melee() -> void:
	if _melee_landed:
		return
	for area in melee_hitbox.get_overlapping_areas():
		var target := area.get_parent()
		if target != _player or not target.has_method("take_damage"):
			continue
		# Rolling through the swing dodges it.
		if target.has_method("is_invulnerable") and target.is_invulnerable():
			continue
		_melee_landed = true
		target.call("take_damage", lunge_damage, _dash_direction)


func _release_arc() -> void:
	_spawn_arc()
	if not _enraged:
		return
	await get_tree().create_timer(arc_echo_delay, false).timeout
	if _state != State.DEAD and is_inside_tree() and not is_stunned():
		_spawn_arc()


func _spawn_arc() -> void:
	var parent := get_tree().current_scene
	if parent == null or _player == null or not is_instance_valid(_player):
		return
	var arc := ARC_WAVE.new()
	arc.damage = slam_orb_damage
	parent.add_child(arc)
	arc.global_position = global_position + BODY_CENTER
	arc.setup(arc.global_position.direction_to(_player.global_position))


func _release_slam() -> void:
	_shake_camera()
	var origin := global_position + Vector2(SLAM_OFFSET.x * (-1.0 if sprite.flip_h else 1.0), SLAM_OFFSET.y)
	if _enraged:
		for i in ring_count:
			_spawn_orb(origin, Vector2.RIGHT.rotated(TAU * i / ring_count))
	for volley in slam_volleys:
		if volley > 0:
			await get_tree().create_timer(slam_volley_delay, false).timeout
			if _state == State.DEAD or not is_inside_tree() or is_stunned():
				return
		var aim := origin.direction_to(_player.global_position) if is_instance_valid(_player) else Vector2.RIGHT
		var spread := deg_to_rad(slam_spread_degrees)
		for i in slam_orbs:
			var t := float(i) / maxf(slam_orbs - 1, 1) - 0.5
			_spawn_orb(origin, aim.rotated(t * spread))


func _spawn_orb(origin: Vector2, direction: Vector2) -> void:
	var parent := get_tree().current_scene
	if projectile_scene == null or parent == null:
		return
	var orb := projectile_scene.instantiate() as Area2D
	orb.set("speed", slam_orb_speed)
	orb.set("damage", slam_orb_damage)
	if "wall_bounces" in orb:
		orb.set("wall_bounces", orb_wall_bounces)
	parent.add_child(orb)
	orb.global_position = origin
	orb.call("setup", direction)


func _shake_camera() -> void:
	var camera := get_viewport().get_camera_2d()
	if camera == null:
		return
	var tween := camera.create_tween()
	for i in 6:
		var strength := 3.0 * (1.0 - i / 6.0)
		tween.tween_property(camera, "offset", Vector2(randf_range(-1, 1), randf_range(-1, 1)) * strength, 0.04)
	tween.tween_property(camera, "offset", Vector2.ZERO, 0.04)


func _face_player() -> void:
	sprite.flip_h = _player.global_position.x < global_position.x


func _update_animation(move: Vector2) -> void:
	match _state:
		State.INTRO, State.RECOVER:
			_face_player()
		State.APPROACH:
			sprite.play("walk" if move.length() > 5.0 else "idle")
			if move.x < -flip_deadzone:
				sprite.flip_h = true
			elif move.x > flip_deadzone:
				sprite.flip_h = false


func _apply_damage(amount: float) -> void:
	super(amount)
	if not _enraged and current_health <= max_health * 0.5:
		_enraged = true


# Bosses don't get shoved around by bullets.
func _apply_knockback(_hit_direction: Vector2, _knockback_strength: float) -> void:
	pass


func _die() -> void:
	died.emit()
	if not death_sound.is_empty():
		sfx.play(death_sound, global_position)
	_drop_coin()
	_despawn()


func _despawn() -> void:
	_state = State.DEAD
	remove_from_group("enemies")
	velocity = Vector2.ZERO
	$CollisionShape2D.set_deferred("disabled", true)
	$Hurtbox.set_deferred("monitorable", false)
	melee_hitbox.set_deferred("monitoring", false)
	sprite.speed_scale = 1.0
	sprite.modulate = NORMAL_MODULATE
	sprite.play("death")
	await sprite.animation_finished
	var tween := create_tween()
	tween.tween_property($Shadow, "modulate:a", 0.0, 0.4)
	await tween.finished
	queue_free()
