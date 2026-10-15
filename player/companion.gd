extends Node2D

# The eyeball companion. It orbits the player on the side the mouse is on
# and is where the player's shots come from.

## Furthest the companion floats from the player.
@export var orbit_radius: float = 20.0
## Closest it tucks in when the mouse is right next to the player.
@export var min_radius: float = 10.0
## How quickly it swings around the player toward the mouse side.
@export var turn_speed: float = 10.0
## How tightly it keeps up with the player while they move.
@export var follow_speed: float = 15.0
@export var bob_height: float = 1.5
@export var bob_speed: float = 2.5
## Point on the player the orbit is centered on, roughly chest height.
@export var orbit_center_offset := Vector2(0.0, -2.0)
@export var shot_recoil: float = 2.0
@export var shot_squash := Vector2(1.3, 0.75)
@export var squash_recovery: float = 18.0

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D

var _player: Node2D
var _angle: float = 0.0
var _radius: float = 0.0
var _bob_time: float = 0.0


func _ready() -> void:
	# Ignore the player's transform so the companion trails behind instead of being glued on.
	top_level = true
	_player = get_parent() as Node2D
	_radius = orbit_radius
	_angle = (get_global_mouse_position() - _orbit_center()).angle()
	global_position = _orbit_center() + Vector2.RIGHT.rotated(_angle) * _radius


func _physics_process(delta: float) -> void:
	if _player == null:
		return

	var center := _orbit_center()
	var to_mouse := get_global_mouse_position() - center
	var turn_weight := 1.0 - exp(-turn_speed * delta)
	# Rotating the angle (instead of moving straight to the target) makes it
	# arc around the player rather than cutting through them.
	if not to_mouse.is_zero_approx():
		_angle = lerp_angle(_angle, to_mouse.angle(), turn_weight)
	_radius = lerpf(_radius, clampf(to_mouse.length(), min_radius, orbit_radius), turn_weight)

	var target := center + Vector2.RIGHT.rotated(_angle) * _radius
	global_position = global_position.lerp(target, 1.0 - exp(-follow_speed * delta))

	_bob_time += delta
	sprite.position.y = sin(_bob_time * TAU * bob_speed) * bob_height
	sprite.scale = sprite.scale.lerp(Vector2.ONE, 1.0 - exp(-squash_recovery * delta))
	sprite.flip_h = get_global_mouse_position().x < global_position.x
	_update_draw_order()


func get_muzzle_position() -> Vector2:
	return sprite.global_position


func on_shot(direction: Vector2) -> void:
	global_position -= direction.normalized() * shot_recoil
	sprite.scale = shot_squash


func _orbit_center() -> Vector2:
	return _player.global_position + orbit_center_offset


# Draw behind the player while floating above them, in front while below.
func _update_draw_order() -> void:
	var player_sprite := _player.get_node_or_null("AnimatedSprite2D")
	if player_sprite == null:
		return
	var should_be_behind := global_position.y < _player.global_position.y
	var is_behind := get_index() < player_sprite.get_index()
	if should_be_behind != is_behind:
		# Taking the sprite's slot puts us just before it if we were after, or just after it if we were before.
		_player.move_child(self, player_sprite.get_index())
