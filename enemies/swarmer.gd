extends "res://enemies/enemy.gd"

# Blood Monster_B: never shoots, rushes the player in packs and hurts on contact.

@export var contact_damage: float = 1.0
## Each swarmer gets a random speed within +/- this fraction so packs spread out.
@export var speed_variance: float = 0.2
## How far to the side of the player each swarmer aims while far away, so packs surround instead of trailing in a line.
@export var flank_distance: float = 48.0
@export var separation_radius: float = 14.0
@export var separation_strength: float = 70.0
## Stops chasing inside this distance so swarmers hover on the player instead of grinding against their body.
@export var hold_distance: float = 8.0
## Ignore tiny sideways movement when deciding which way to face, so the sprite doesn't flicker.
@export var flip_deadzone: float = 10.0

@onready var hitbox: Area2D = $Hitbox

var _speed_scale: float = 1.0
var _flank_offset := Vector2.ZERO
var _is_dying: bool = false
var _touching_player: bool = false


func _ready() -> void:
	super()
	_speed_scale = 1.0 + randf_range(-speed_variance, speed_variance)
	_flank_offset = Vector2.RIGHT.rotated(randf() * TAU) * randf_range(0.0, flank_distance)
	sprite.play("run")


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

	var chase := Vector2.ZERO
	if distance > hold_distance and not _touching_player:
		# The flank offset fades out up close so every swarmer still reaches the player.
		var target := _player.global_position + _flank_offset * clampf(distance / 120.0, 0.0, 1.0)
		chase = global_position.direction_to(target) * movement_speed * _speed_scale
	return chase + _get_separation()


func _get_separation() -> Vector2:
	var push := Vector2.ZERO
	for other: Node2D in get_tree().get_nodes_in_group("enemies"):
		if other == self:
			continue
		var away := global_position - other.global_position
		var distance := away.length()
		if distance < separation_radius and distance > 0.01:
			push += away / distance * (1.0 - distance / separation_radius)
	return push * separation_strength


func _update_animation(chase_velocity: Vector2) -> void:
	if sprite.animation == &"attack" and sprite.is_playing():
		return
	sprite.play("run")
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
		sprite.play("attack")


func _despawn() -> void:
	_is_dying = true
	remove_from_group("enemies")
	velocity = Vector2.ZERO
	$CollisionShape2D.set_deferred("disabled", true)
	$Hurtbox.set_deferred("monitorable", false)
	hitbox.set_deferred("monitoring", false)
	$Shadow.hide()
	sprite.modulate = NORMAL_MODULATE
	sprite.play("death")
	await sprite.animation_finished
	queue_free()
