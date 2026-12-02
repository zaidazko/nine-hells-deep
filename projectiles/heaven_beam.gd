extends Area2D

# Thin ricochet beam for Bullet Heaven. Bounces on walls and the camera screen edge.

@export var speed: float = 480.0
@export var lifetime: float = 4.0
## 2x the basic player bullet (2.0).
@export var damage: float = 4.0
@export var knockback_strength: float = 90.0
@export var max_bounces: int = 3
@export var beam_length: float = 22.0
@export var beam_width: float = 5.0

const WORLD_LAYER_MASK := 1
const BEAM_BLUE := Color(0.25, 0.55, 1.85, 1.0)
const BEAM_CORE := Color(0.65, 0.85, 1.0, 1.0)

var direction := Vector2.RIGHT
var pierce := 0
var explosive := false
var explosion_damage_ratio := 0.0
var explosion_radius := 40.0
var _bounces_left: int = 3
var _hit_targets: Dictionary = {}
var _wall_grace: float = 0.0


func _ready() -> void:
	_bounces_left = max_bounces
	_build_visual()
	area_entered.connect(_on_area_entered)
	add_to_group(RunState.PLAYER_PROJECTILE_GROUP)
	RunState.apply_player_projectile_opacity(self)


func setup(travel_direction: Vector2) -> void:
	direction = travel_direction.normalized()
	rotation = direction.angle()


func _build_visual() -> void:
	var half_l := beam_length * 0.5
	var half_w := beam_width * 0.5
	var shape := RectangleShape2D.new()
	shape.size = Vector2(beam_length, beam_width)
	var collision := CollisionShape2D.new()
	collision.shape = shape
	add_child(collision)

	var body := Polygon2D.new()
	body.color = BEAM_BLUE
	body.polygon = PackedVector2Array([
		Vector2(-half_l, -half_w),
		Vector2(half_l, -half_w),
		Vector2(half_l, half_w),
		Vector2(-half_l, half_w),
	])
	add_child(body)

	var core := Polygon2D.new()
	core.color = BEAM_CORE
	core.polygon = PackedVector2Array([
		Vector2(-half_l * 0.75, -half_w * 0.35),
		Vector2(half_l * 0.75, -half_w * 0.35),
		Vector2(half_l * 0.75, half_w * 0.35),
		Vector2(-half_l * 0.75, half_w * 0.35),
	])
	add_child(core)


func _physics_process(delta: float) -> void:
	_wall_grace = maxf(_wall_grace - delta, 0.0)
	var motion := direction * speed * delta
	if _wall_grace <= 0.0 and _try_bounce_on_wall(motion):
		pass
	else:
		global_position += motion
	_bounce_on_screen()

	lifetime -= delta
	if lifetime <= 0.0:
		queue_free()


func _camera_world_rect() -> Rect2:
	var canvas := get_viewport().get_canvas_transform()
	var view_size := get_viewport().get_visible_rect().size
	var top_left := canvas.affine_inverse() * Vector2.ZERO
	var bottom_right := canvas.affine_inverse() * view_size
	return Rect2(top_left, bottom_right - top_left).grow(-2.0)


func _try_bounce_on_wall(motion: Vector2) -> bool:
	if motion.is_zero_approx():
		return false
	var space := get_world_2d().direct_space_state
	var reach := motion.length() + beam_length * 0.5
	var query := PhysicsRayQueryParameters2D.create(
		global_position,
		global_position + direction * reach
	)
	query.collision_mask = WORLD_LAYER_MASK
	query.collide_with_areas = false
	query.collide_with_bodies = true
	var hit := space.intersect_ray(query)
	if hit.is_empty():
		return false

	if not _consume_bounce():
		return true

	var normal: Vector2 = hit.normal
	if normal.is_zero_approx():
		normal = -direction
	direction = direction.bounce(normal).normalized()
	if direction.is_zero_approx():
		direction = normal
	rotation = direction.angle()
	global_position = hit.position + direction * 3.0
	_wall_grace = 0.05
	return true


func _bounce_on_screen() -> void:
	var bounds := _camera_world_rect()
	var pos := global_position
	var bounced := false

	if pos.x < bounds.position.x:
		pos.x = bounds.position.x
		direction.x = absf(direction.x)
		bounced = true
	elif pos.x > bounds.end.x:
		pos.x = bounds.end.x
		direction.x = -absf(direction.x)
		bounced = true

	if pos.y < bounds.position.y:
		pos.y = bounds.position.y
		direction.y = absf(direction.y)
		bounced = true
	elif pos.y > bounds.end.y:
		pos.y = bounds.end.y
		direction.y = -absf(direction.y)
		bounced = true

	if not bounced:
		return

	if not _consume_bounce():
		return

	global_position = pos
	if direction.is_zero_approx():
		direction = Vector2.RIGHT
	else:
		direction = direction.normalized()
	rotation = direction.angle()


func _consume_bounce() -> bool:
	if _bounces_left <= 0:
		queue_free()
		return false
	_bounces_left -= 1
	return true


func _on_area_entered(area: Area2D) -> void:
	var target := area.get_parent()
	if target == null or not target.has_method("take_damage"):
		return
	var target_id := target.get_instance_id()
	if _hit_targets.has(target_id):
		return
	_hit_targets[target_id] = true
	target.call("take_damage", damage, direction, knockback_strength)
	if explosive and explosion_damage_ratio > 0.0:
		_explode_around(target)
	# Beams only despawn from bounce limit / lifetime, never from enemy hits.


func _explode_around(primary: Node) -> void:
	var splash := damage * explosion_damage_ratio
	if splash <= 0.0:
		return
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if enemy == primary or not is_instance_valid(enemy):
			continue
		if not enemy.has_method("take_damage"):
			continue
		if global_position.distance_to(enemy.global_position) > explosion_radius:
			continue
		enemy.call("take_damage", splash, direction, knockback_strength * 0.45)
