extends "res://enemies/enemy.gd"

# Pack 01 Skeleton: slow wall-swarmer. Spawns in vertical rows; marches mostly sideways.

@export var contact_damage := 1.0
@export var hold_distance := 10.0
@export var flip_deadzone := 8.0
## How strongly skeletons keep their lane (Y) while closing horizontally.
@export_range(0.0, 1.0, 0.05) var lane_keep := 0.82

@onready var hitbox: Area2D = $Hitbox

var _is_dying := false
var _touching_player := false
var _lane_y := 0.0
var _lane_locked := false


func _ready() -> void:
	# Stay denser than normal flocking so wall rows don't dissolve.
	speed_variance = 0.08
	flank_distance = 8.0
	separation_radius = 10.0
	separation_strength = 35.0
	flank_fade_distance = 80.0
	super()
	_lane_y = global_position.y
	_lane_locked = true
	if sprite.sprite_frames.has_animation("walk"):
		sprite.play("walk")


## Boss summons: drop the Greed wall-lane so they path straight to the player.
func chase_freely() -> void:
	_lane_locked = false
	lane_keep = 1.0


func _physics_process(delta: float) -> void:
	if _is_dying:
		return
	super(delta)
	_touching_player = false
	for i in get_slide_collision_count():
		if get_slide_collision(i).get_collider() == _player:
			_touching_player = true
			break
	_process_contact_damage()


func _process_shooting(_delta: float) -> void:
	pass


func _get_chase_velocity() -> Vector2:
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node2D
		if _player == null:
			return Vector2.ZERO

	var to_player := _player.global_position - global_position
	var distance := to_player.length()
	if distance > detection_range:
		return Vector2.ZERO
	if distance <= hold_distance or _touching_player:
		return _flock_separation()

	# Prefer horizontal close so vertical walls advance as a trap.
	var lane_y := _lane_y if _lane_locked else _player.global_position.y
	var target := Vector2(_player.global_position.x, lerpf(global_position.y, lane_y, lane_keep))
	var dir := global_position.direction_to(target)
	if dir.is_zero_approx():
		return _flock_separation()
	return dir * _flock_scaled_speed() + _flock_separation()


func _update_animation(chase_velocity: Vector2) -> void:
	if sprite.animation == &"attack1" and sprite.is_playing():
		return
	sprite.play("walk" if chase_velocity.length() > 1.0 else "idle")
	if chase_velocity.x < -flip_deadzone:
		sprite.flip_h = true
	elif chase_velocity.x > flip_deadzone:
		sprite.flip_h = false


func _process_contact_damage() -> void:
	for area in hitbox.get_overlapping_areas():
		var target := area.get_parent()
		if target == null or not target.has_method("take_damage"):
			continue
		if target.has_method("is_invulnerable") and target.call("is_invulnerable"):
			continue
		var direction: Vector2 = global_position.direction_to(target.global_position)
		target.call("take_damage", contact_damage, direction)
		sprite.flip_h = direction.x < 0.0
		if sprite.sprite_frames.has_animation("attack1"):
			sprite.play("attack1")


func _despawn() -> void:
	_is_dying = true
	remove_from_group("enemies")
	velocity = Vector2.ZERO
	$CollisionShape2D.set_deferred("disabled", true)
	$Hurtbox.set_deferred("monitorable", false)
	hitbox.set_deferred("monitoring", false)
	var shadow := get_node_or_null("Shadow")
	if shadow:
		shadow.hide()
	sprite.modulate = NORMAL_MODULATE
	sprite.play("death")
	await sprite.animation_finished
	queue_free()
