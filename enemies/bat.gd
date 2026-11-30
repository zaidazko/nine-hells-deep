extends "res://enemies/enemy.gd"

# Pack 01 Bat: quick flying swarmer. Spawns in dense packs and dives the player.

@export var contact_damage := 1.0
@export var hold_distance := 8.0
@export var flip_deadzone := 6.0

@onready var hitbox: Area2D = $Hitbox

var _is_dying := false
var _touching_player := false
var _bob_clock := 0.0


func _ready() -> void:
	speed_variance = 0.2
	flank_distance = 36.0
	separation_radius = 14.0
	separation_strength = 60.0
	flank_fade_distance = 100.0
	super()
	_bob_clock = randf() * TAU
	if sprite.sprite_frames.has_animation("fly"):
		sprite.play("fly")
	elif sprite.sprite_frames.has_animation("walk"):
		sprite.play("walk")


func _physics_process(delta: float) -> void:
	if _is_dying:
		return
	_bob_clock += delta * 9.0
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

	var distance := global_position.distance_to(_player.global_position)
	if distance > detection_range:
		return Vector2.ZERO
	if distance <= hold_distance or _touching_player:
		return _flock_separation()

	var chase := _flock_chase_movement()
	# Light vertical bob so packs read as flying rather than sliding.
	chase.y += sin(_bob_clock) * 18.0
	return chase


func _update_animation(chase_velocity: Vector2) -> void:
	if sprite.animation.begins_with("attack") and sprite.is_playing():
		return
	if sprite.sprite_frames.has_animation("fly"):
		sprite.play("fly")
	else:
		sprite.play("walk")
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
