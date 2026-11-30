extends Node2D

const SPIKES := preload("res://assets/sprites/fx/knight_b_earth_spikes.png")
const REVEAL_SHADER := preload("res://shaders/spike_reveal.gdshader")
const SPEED := 190.0
const MAX_DISTANCE := 460.0
const TRAIL_LIFETIME := 3.5
const RISE_DURATION := 0.22
const SINK_DURATION := 0.4
const SPIKE_SPACING := 32.0
const SPIKE_SCALE := 0.52
const SPIKE_HEIGHT := 68.0 * SPIKE_SCALE
const WALL_WIDTH := 38.0
const EARTH_SPIKE_LAYER := 10

var caster: Node2D
var target: Node2D
var direction := Vector2.RIGHT
var distance := 0.0
var elapsed := 0.0
var stopped := false
var _hit := false
var _trail: Array[Vector2] = [Vector2.ZERO]
var _barrier: StaticBody2D
var _barrier_shape: CollisionShape2D
var _next_spike_distance := 12.0
var _spikes: Array[Sprite2D] = []
var _spike_ages: Array[float] = []


func _ready() -> void:
	add_to_group("combat_effects")
	z_index = 0
	_barrier = StaticBody2D.new()
	_barrier.collision_layer = 1 << (EARTH_SPIKE_LAYER - 1)
	_barrier.collision_mask = 0
	add_child(_barrier)
	_barrier_shape = CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = Vector2(1.0, WALL_WIDTH)
	_barrier_shape.shape = shape
	_barrier.add_child(_barrier_shape)
	_update_barrier()


func _physics_process(delta: float) -> void:
	if not is_instance_valid(caster) or not caster.is_in_group("enemies"):
		stopped = true
	if stopped:
		elapsed += delta
		if elapsed >= TRAIL_LIFETIME:
			queue_free()
			return
		if elapsed >= TRAIL_LIFETIME - SINK_DURATION:
			_barrier.collision_layer = 0
	else:
		_advance_wave(delta)
	_update_spikes(delta)


func _advance_wave(delta: float) -> void:
	var previous := global_position + direction * distance
	var next_distance := minf(MAX_DISTANCE, distance + SPEED * delta)
	var next := global_position + direction * next_distance
	var query := PhysicsRayQueryParameters2D.create(previous, next, 1)
	var excluded: Array[RID] = [caster.get_rid()]
	if is_instance_valid(target):
		excluded.append(target.get_rid())
	query.exclude = excluded
	var wall := get_world_2d().direct_space_state.intersect_ray(query)
	if not wall.is_empty():
		next = wall.position
		stopped = true
	distance = global_position.distance_to(next)
	while _next_spike_distance <= distance:
		var point := direction * _next_spike_distance
		_trail.append(point)
		_add_spikes(point)
		_next_spike_distance += SPIKE_SPACING
	_update_barrier()
	if not _hit and is_instance_valid(target) and not target.is_invulnerable():
		var player_point := target.global_position + Vector2(0, 4)
		var closest := Geometry2D.get_closest_point_to_segment(player_point, previous, next)
		if player_point.distance_to(closest) <= 19.0:
			_hit = true
			target.take_damage(2.0, direction)
	if distance >= MAX_DISTANCE:
		stopped = true


func _add_spikes(point: Vector2) -> void:
	var sprite := Sprite2D.new()
	sprite.texture = SPIKES
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	# The base follows the attack path while every spike remains vertical on screen.
	sprite.position = point + Vector2(0, -SPIKE_HEIGHT * 0.5)
	sprite.scale = Vector2.ONE * SPIKE_SCALE
	sprite.z_index = 1
	var material := ShaderMaterial.new()
	material.shader = REVEAL_SHADER
	material.set_shader_parameter("reveal", 0.0)
	sprite.material = material
	add_child(sprite)
	_spikes.append(sprite)
	_spike_ages.append(0.0)


func _update_spikes(delta: float) -> void:
	var sink := 1.0
	if stopped and elapsed >= TRAIL_LIFETIME - SINK_DURATION:
		sink = clampf((TRAIL_LIFETIME - elapsed) / SINK_DURATION, 0.0, 1.0)
	for i in _spikes.size():
		_spike_ages[i] += delta
		var rise := clampf(_spike_ages[i] / RISE_DURATION, 0.0, 1.0)
		var material := _spikes[i].material as ShaderMaterial
		material.set_shader_parameter("reveal", minf(rise, sink))


func _update_barrier() -> void:
	if _barrier_shape == null:
		return
	var shape := _barrier_shape.shape as RectangleShape2D
	shape.size = Vector2(maxf(distance, 1.0), WALL_WIDTH)
	_barrier_shape.position = direction * distance * 0.5
	_barrier_shape.rotation = direction.angle()
