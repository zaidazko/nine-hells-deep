extends CharacterBody2D

signal died
signal health_changed(current: float, maximum: float)

const COIN_SCENE := preload("res://pickups/coin.tscn")

@export var max_health: float = 10.0
@export var xpValue:int = 1
@export_range(0.0, 1.0, 0.01) var coin_drop_chance := 0.025
@export var movement_speed: float = 40.0
@export var detection_range: float = 500.0
@export var attack_range: float = 140.0
@export_range(0.1, 30.0, 0.1, "or_greater") var fire_rate: float = 1.0
@export var projectile_scene: PackedScene = preload("res://projectiles/enemy_bullet.tscn")
@export var flash_duration: float = 0.06
@export var knockback_decay: float = 450.0
@export var hit_pause_duration: float = 0.0
## Empty for trash mobs; bosses can still assign a named SFX.
@export var death_sound: String = ""
## Bosses / unique enemies stay put when the wave controller recycles distant trash.
@export var exclude_from_recycle := false
## Shock / freeze cannot lock this enemy (Flame Golem, Black Knight, etc.).
@export var stun_immune := false
## VS-style cloud movement: speed noise, soft aim offsets, neighbor separation.
@export var flocking_enabled := true
@export_range(0.0, 0.5, 0.01) var speed_variance := 0.18
@export var flank_distance := 44.0
@export var separation_radius := 18.0
@export var separation_strength := 75.0
## Flank offset fades out as enemies close in so they still reach the player.
@export var flank_fade_distance := 120.0

const DAMAGE_NUMBER_SCENE := preload("res://ui/damage_number.tscn")

# Shared enemy base; concrete enemy scenes supply their own animation frames.
@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var projectile_spawn: Marker2D = $ProjectileSpawn

# modulate MULTIPLIES the sprite's colors. Multiplying by 10 pushes every color
# past full brightness, so the whole sprite shows as solid white = hit flash.
const FLASH_MODULATE := Color(10.0, 10.0, 10.0)
# Color.WHITE as modulate = multiply by 1 = the sprite's normal colors.
const NORMAL_MODULATE := Color.WHITE

var current_health: float
var _flash_time_remaining: float = 0.0
var _knockback_velocity := Vector2.ZERO
var _player: Node2D
var _fire_cooldown: float = 0.0
var _drop_xp_on_death := true
var _stun_timer: Timer
var _pre_stun_process_mode: ProcessMode
var _stunned_spell: Node
var _spell_process_mode: ProcessMode
var _speed_scale := 1.0
var _flank_offset := Vector2.ZERO


func _ready() -> void:
	add_to_group("enemies")
	current_health = max_health
	_player = get_tree().get_first_node_in_group("player") as Node2D
	# A second slide lets common mobs turn along an obstacle. More retries
	# are expensive when the next body in a packed crowd blocks that slide too.
	if flocking_enabled and not exclude_from_recycle:
		max_slides = mini(max_slides, 2)
	_init_flocking()


func _init_flocking() -> void:
	if not flocking_enabled:
		_speed_scale = 1.0
		_flank_offset = Vector2.ZERO
		return
	_speed_scale = 1.0 + randf_range(-speed_variance, speed_variance)
	_flank_offset = Vector2.RIGHT.rotated(randf() * TAU) * randf_range(0.0, flank_distance)


func _flock_separation() -> Vector2:
	if not flocking_enabled:
		return Vector2.ZERO
	return EnemySpatialGrid.separation_force(self, separation_radius, separation_strength)


func _flock_chase_target() -> Vector2:
	if not is_instance_valid(_player):
		return global_position
	if not flocking_enabled:
		return _player.global_position
	var distance := global_position.distance_to(_player.global_position)
	var fade := clampf(distance / maxf(flank_fade_distance, 1.0), 0.0, 1.0)
	return _player.global_position + _flank_offset * fade


func _flock_chase_movement(speed_mult: float = 1.0) -> Vector2:
	var target := _flock_chase_target()
	var dir := global_position.direction_to(target)
	if dir.is_zero_approx():
		return _flock_separation()
	return dir * movement_speed * _speed_scale * speed_mult + _flock_separation()


func _flock_scaled_speed() -> float:
	return movement_speed * _speed_scale


func _slide_along_wall(movement: Vector2, wall_normal: Vector2) -> Vector2:
	if movement.length() <= 1.0 or wall_normal.is_zero_approx():
		return movement
	if movement.normalized().dot(wall_normal) >= -0.5:
		return movement
	var tangent := wall_normal.orthogonal()
	var speed := movement.length()
	return tangent * speed * (1.0 if tangent.dot(movement) >= 0.0 else -1.0)


func _physics_process(delta: float) -> void:
	_update_flash(delta)
	_process_shooting(delta)

	var chase_velocity := _get_chase_velocity()
	_update_animation(chase_velocity)
	_knockback_velocity = _knockback_velocity.move_toward(Vector2.ZERO, knockback_decay * delta)
	velocity = chase_velocity + _knockback_velocity
	move_and_slide()


# Picks animation and facing direction based on movement.
# Uses chase_velocity (not velocity) so getting knocked back doesn't flip it around.
func _update_animation(chase_velocity: Vector2) -> void:
	# Walking toward the player -> "run". Standing still -> "idle".
	# Calling play() with the animation that's already playing just keeps it going.
	if chase_velocity.is_zero_approx():
		sprite.play("idle")
	else:
		sprite.play("run")

	# The default art faces right. flip_h mirrors it so it faces left.
	# Only change direction when moving sideways, so walking straight
	# up or down keeps whichever way it was already facing.
	if chase_velocity.x < 0.0:
		sprite.flip_h = true
	elif chase_velocity.x > 0.0:
		sprite.flip_h = false


func take_damage(amount: float, hit_direction: Vector2 = Vector2.ZERO, knockback_strength: float = 0.0, counts_for_shock: bool = false, is_crit: bool = false) -> void:
	if amount <= 0.0 or current_health <= 0.0:
		return

	var dealt := minf(amount, current_health)
	_apply_damage(amount)
	_spawn_damage_number(dealt, is_crit)
	_play_hit_flash()
	_apply_knockback(hit_direction, knockback_strength)
	_request_hit_pause()
	sfx.play("enemyHit", global_position)

	if current_health <= 0.0:
		_clear_stun()
		_die()
	if counts_for_shock:
		if not is_instance_valid(_player):
			_player = get_tree().get_first_node_in_group("player") as Node2D
		if is_instance_valid(_player) and _player.has_method("register_enemy_hit"):
			_player.register_enemy_hit(self)


func is_stunned() -> bool:
	return _stun_timer != null and not _stun_timer.is_stopped()


func apply_stun(duration: float) -> void:
	if stun_immune or current_health <= 0.0 or duration <= 0.0 or is_queued_for_deletion():
		return
	if _stun_timer == null:
		_stun_timer = Timer.new()
		_stun_timer.name = "ShockStunTimer"
		_stun_timer.one_shot = true
		_stun_timer.process_callback = Timer.TIMER_PROCESS_PHYSICS
		# Explicit mode keeps this timer running under a disabled enemy, but respects game pause.
		_stun_timer.process_mode = Node.PROCESS_MODE_PAUSABLE
		_stun_timer.timeout.connect(_clear_stun)
		add_child(_stun_timer)
	if not is_stunned():
		_pre_stun_process_mode = process_mode
		# Freeze AI and animation-driven attacks together, across all enemy subclasses.
		process_mode = Node.PROCESS_MODE_DISABLED
		velocity = Vector2.ZERO
		if "_spell" in self and is_instance_valid(get("_spell")):
			_stunned_spell = get("_spell")
			_spell_process_mode = _stunned_spell.process_mode
			_stunned_spell.process_mode = Node.PROCESS_MODE_DISABLED
	_stun_timer.start(maxf(duration, _stun_timer.time_left))


func apply_freeze(duration: float) -> void:
	## Same lock as stun, but iced; take_damage still works from outside.
	apply_stun(duration)
	if is_instance_valid(sprite) and _flash_time_remaining <= 0.0:
		sprite.modulate = Color(0.55, 0.88, 1.4)


func _clear_stun() -> void:
	if _stun_timer == null:
		return
	_stun_timer.stop()
	process_mode = _pre_stun_process_mode
	if is_instance_valid(_stunned_spell):
		_stunned_spell.process_mode = _spell_process_mode
	_stunned_spell = null
	if is_instance_valid(sprite) and _flash_time_remaining <= 0.0:
		sprite.modulate = NORMAL_MODULATE


func die_on_level_clear(drop_xp: bool = true) -> void:
	if current_health <= 0.0:
		return
	_drop_xp_on_death = drop_xp
	current_health = 0.0
	_clear_stun()
	_die()


## Base xpValue plus stage bonus: circle number (Limbo=1) * 0.85. Zero-XP foes stay 0.
func _xp_on_kill() -> float:
	if xpValue <= 0:
		return 0.0
	var stage_number := RunState.stage_index + 1
	return float(xpValue) + float(stage_number) * 0.85


func _die() -> void:
	died.emit()
	if not death_sound.is_empty():
		sfx.play(death_sound, global_position)
	if _drop_xp_on_death:
		var amount := _xp_on_kill()
		if not is_instance_valid(_player):
			_player = get_tree().get_first_node_in_group("player") as Node2D
		if is_instance_valid(_player):
			var siphon := float(_player.get("soul_siphon_chance"))
			if siphon > 0.0 and randf() < siphon:
				amount *= 2.0
		get_tree().call_group("leveling", "dropXp", global_position, amount)
	_drop_coin()
	_despawn()


func _drop_coin() -> void:
	if randf() >= coin_drop_chance:
		return
	var parent := get_tree().current_scene as Node2D
	if parent == null:
		return
	var coin := COIN_SCENE.instantiate() as Node2D
	# Offset slightly so simultaneous XP and coin drops remain distinguishable.
	coin.position = parent.to_local(global_position + Vector2(5, 0))
	parent.add_child.call_deferred(coin)


# Override to play a death animation before freeing.
func _despawn() -> void:
	queue_free()


func _update_flash(delta: float) -> void:
	if _flash_time_remaining <= 0.0:
		return

	_flash_time_remaining = maxf(_flash_time_remaining - delta, 0.0)
	if _flash_time_remaining <= 0.0:
		sprite.modulate = NORMAL_MODULATE   # flash is over: back to normal colors


func _process_shooting(delta: float) -> void:
	_fire_cooldown = maxf(_fire_cooldown - delta, 0.0)

	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node2D
		if _player == null:
			return

	if _fire_cooldown > 0.0:
		return

	var to_player := _player.global_position - global_position
	if to_player.length() > attack_range:
		return

	_shoot(to_player)
	_fire_cooldown = 1.0 / maxf(fire_rate, 0.01)


func _shoot(shot_direction: Vector2) -> void:
	if projectile_scene == null or shot_direction.is_zero_approx():
		return

	var bullet := projectile_scene.instantiate() as Area2D
	var projectile_parent := get_tree().current_scene
	if bullet == null or projectile_parent == null:
		return

	projectile_parent.add_child(bullet)
	bullet.global_position = projectile_spawn.global_position
	bullet.call("setup", shot_direction)
	sfx.play("enemyShoot",  global_position)


func _get_chase_velocity() -> Vector2:
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node2D
		if _player == null:
			return Vector2.ZERO

	var to_player := _player.global_position - global_position
	if to_player.length() > detection_range:
		return Vector2.ZERO

	return _flock_chase_movement()


func _apply_damage(amount: float) -> void:
	current_health = maxf(current_health - amount, 0.0)
	health_changed.emit(current_health, max_health)


func _spawn_damage_number(amount: float, is_crit: bool = false) -> void:
	var parent := get_tree().current_scene
	if parent == null or amount <= 0.0:
		return
	var marker := DAMAGE_NUMBER_SCENE.instantiate() as Node2D
	parent.add_child(marker)
	marker.global_position = global_position + Vector2(0.0, -8.0)
	var opacity := 0.15 if get_tree().get_first_node_in_group("dim_damage_numbers") != null else 1.0
	marker.call("setup", amount, is_crit, opacity)


func _play_hit_flash() -> void:
	# Bosses keep their authored look; white flash reads as cheap on large sprites.
	if is_in_group("bosses"):
		return
	sprite.modulate = FLASH_MODULATE    # turn the sprite solid white
	_flash_time_remaining = flash_duration   # _update_flash() turns it back after this many seconds


func _apply_knockback(hit_direction: Vector2, knockback_strength: float) -> void:
	if knockback_strength <= 0.0 or hit_direction.is_zero_approx():
		return
	if bool(get_meta("ignore_knockback", false)):
		return

	_knockback_velocity += hit_direction.normalized() * knockback_strength


func _request_hit_pause() -> void:
	var hit_stop := get_node_or_null("/root/HitStop")
	if hit_stop != null and hit_stop.has_method("request"):
		hit_stop.call("request", hit_pause_duration)
