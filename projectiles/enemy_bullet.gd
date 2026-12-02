extends Area2D

const WORLD_LAYER_MASK := 1

@export var speed: float = 160.0
@export var damage: float = 1.0
@export var lifetime: float = 3.0
## Degrees/sec of path bend. Positive = CCW curve (spiral volleys use this).
@export var turn_degrees_per_sec: float = 0.0
## Extra wall hits allowed. 0 = die on first wall; 1 = bounce once, die on second.
@export var wall_bounces: int = 0
## On each bounce, re-aim at the player instead of reflecting off the wall normal.
@export var seek_player_on_bounce := false

var direction := Vector2.RIGHT
var _bounces_left: int = 0
var _ricochet := false
var _wall_grace: float = 0.0


func _ready() -> void:
	_bounces_left = maxi(wall_bounces, 0)
	_ricochet = wall_bounces > 0
	area_entered.connect(_on_area_entered)
	body_entered.connect(_on_body_entered)


func setup(travel_direction: Vector2) -> void:
	direction = travel_direction.normalized()
	rotation = direction.angle()
	_bounces_left = maxi(wall_bounces, 0)
	_ricochet = wall_bounces > 0


func _physics_process(delta: float) -> void:
	if not is_zero_approx(turn_degrees_per_sec):
		direction = direction.rotated(deg_to_rad(turn_degrees_per_sec) * delta)
		if not direction.is_zero_approx():
			direction = direction.normalized()
		rotation = direction.angle()
	_wall_grace = maxf(_wall_grace - delta, 0.0)
	var motion := direction * speed * delta
	if _ricochet and _wall_grace <= 0.0 and _try_bounce_or_die(motion):
		pass
	else:
		global_position += motion

	lifetime -= delta
	if lifetime <= 0.0:
		queue_free()


func _try_bounce_or_die(motion: Vector2) -> bool:
	if motion.is_zero_approx() or not is_inside_tree():
		return false
	var space := get_world_2d().direct_space_state
	if space == null:
		return false
	var query := PhysicsRayQueryParameters2D.create(
		global_position,
		global_position + direction * (motion.length() + 4.0)
	)
	query.collision_mask = WORLD_LAYER_MASK
	query.collide_with_areas = false
	query.collide_with_bodies = true
	var hit := space.intersect_ray(query)
	if hit.is_empty():
		return false
	if _bounces_left <= 0:
		queue_free()
		return true
	_bounces_left -= 1
	var normal: Vector2 = hit.normal
	if normal.is_zero_approx():
		normal = -direction
	if seek_player_on_bounce:
		var player := get_tree().get_first_node_in_group("player") as Node2D
		if is_instance_valid(player):
			direction = global_position.direction_to(player.global_position + Vector2(0, 4))
		else:
			direction = direction.bounce(normal).normalized()
	else:
		direction = direction.bounce(normal).normalized()
	if direction.is_zero_approx():
		direction = normal
	rotation = direction.angle()
	global_position = hit.position + direction * 3.0
	_wall_grace = 0.05
	return true


# Rock walls stop shots. The player's body shares that physics layer, so only tiles count.
# Ricochet orbs resolve walls in _physics_process so they can bounce with a normal.
func _on_body_entered(body: Node2D) -> void:
	if body is TileMapLayer and not _ricochet:
		queue_free()


func _on_area_entered(area: Area2D) -> void:
	var target := area.get_parent()
	if target == null:
		return

	if target.has_method("is_invulnerable") and target.call("is_invulnerable"):
		return

	if target.has_method("take_damage"):
		target.call("take_damage", damage, direction)
		queue_free()
