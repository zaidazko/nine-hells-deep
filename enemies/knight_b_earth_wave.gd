extends Node2D

const SPIKES := preload("res://assets/sprites/fx/knight_b_earth_spikes.png")
const SHADOW := preload("res://assets/sprites/fx/shadow.png")
const REVEAL_SHADER := preload("res://shaders/spike_reveal.gdshader")
const SPEED := 190.0
const MAX_DISTANCE := 460.0
const TRAIL_LIFETIME := 1.6
const RISE_DURATION := 0.18
const SETTLE_SHAKE_DURATION := 0.12
const SINK_DURATION := 0.4
const SPIKE_SPACING := 9.0
const SPIKE_SCALE := 0.62
const SPIKE_GROWTH_DISTANCE := 192.0
const GROUND_WIDTH := 5.0
const TARGET_OFFSET := Vector2(0, 4)
const CHIP_DURATION := 0.34
const EARTH_SPIKE_LAYER := 10
const SPIKE_BASE_CENTER_X := 63.0
const SPIKE_HEIGHT_PATTERN := [0.8, 0.9, 1.0, 0.65, 0.85]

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
var _next_spike_distance := SPIKE_SPACING
var _spikes: Array[Sprite2D] = []
var _spike_ages: Array[float] = []
var _sink_progress := 0.0
var _visuals: Node2D
var _debris: Node2D


func _ready() -> void:
	add_to_group("combat_effects")
	z_index = 0
	_visuals = Node2D.new()
	_visuals.y_sort_enabled = true
	add_child(_visuals)
	_debris = Node2D.new()
	_debris.z_index = 2
	_debris.draw.connect(_draw_debris)
	_visuals.add_child(_debris)
	_barrier = StaticBody2D.new()
	_barrier.collision_layer = 0
	_barrier.collision_mask = 0
	add_child(_barrier)
	_barrier_shape = CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = Vector2(1.0, GROUND_WIDTH)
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
		_add_spike(point, (distance - _next_spike_distance) / SPEED - delta)
		_next_spike_distance += SPIKE_SPACING
	_update_barrier()
	if not _hit and is_instance_valid(target) and not target.is_invulnerable():
		var offset := target.global_position + TARGET_OFFSET - previous
		var forward := offset.dot(direction)
		if forward >= 0.0 and forward <= previous.distance_to(next) and absf(offset.cross(direction)) <= GROUND_WIDTH * 0.5:
			_hit = true
			target.take_damage(2.0, direction)
	if distance >= MAX_DISTANCE:
		stopped = true


func _add_spike(point: Vector2, age: float) -> void:
	var growth := clampf(point.length() / SPIKE_GROWTH_DISTANCE, 0.0, 1.0)
	var size_variant: float = SPIKE_HEIGHT_PATTERN[_spikes.size() % SPIKE_HEIGHT_PATTERN.size()]
	var height_scale := SPIKE_SCALE * lerpf(0.75, 1.2, growth) * size_variant
	var sprite := Sprite2D.new()
	sprite.texture = SPIKES
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.scale = Vector2(SPIKE_SCALE * lerpf(0.6, 1.0, size_variant), height_scale)
	sprite.position = point
	sprite.flip_h = direction.x < 0.0
	if absf(direction.x) < 0.25:
		sprite.flip_h = _spikes.size() % 2 == 1
	sprite.offset.y = -SPIKES.get_height() * 0.5
	sprite.z_index = 1
	var material := ShaderMaterial.new()
	material.shader = REVEAL_SHADER
	material.set_shader_parameter("reveal", 0.0)
	sprite.material = material
	_visuals.add_child(sprite)
	_spikes.append(sprite)
	# _update_spikes adds the current physics step to every age.
	_spike_ages.append(age)


func _update_spikes(delta: float) -> void:
	if stopped:
		_sink_progress = clampf(1.0 - (TRAIL_LIFETIME - elapsed) / SINK_DURATION, 0.0, 1.0)
	for i in _spikes.size():
		_spike_ages[i] += delta
		var sprite := _spikes[i]
		var facing := -1.0 if sprite.flip_h else 1.0
		var rest_offset := (SPIKES.get_width() * 0.5 - SPIKE_BASE_CENTER_X) * facing
		var shake_duration := RISE_DURATION + SETTLE_SHAKE_DURATION
		var shake_age := clampf(_spike_ages[i], 0.0, shake_duration)
		var shake := 1.25 * sin(shake_age / RISE_DURATION * TAU * 2.0) * (1.0 - shake_age / shake_duration)
		# Shake the artwork around its base without moving the sprite's ground anchor.
		sprite.offset.x = rest_offset + shake / sprite.scale.x
		var material := sprite.material as ShaderMaterial
		material.set_shader_parameter("reveal", _spike_reveal(i))
	queue_redraw()
	_debris.queue_redraw()


func _spike_reveal(index: int) -> float:
	var rise := ease(clampf(_spike_ages[index] / RISE_DURATION, 0.0, 1.0), 0.45)
	var trail_progress := float(index) / maxf(_spikes.size() - 1, 1.0)
	var sink := 1.0 - clampf(_sink_progress * 2.0 - trail_progress, 0.0, 1.0)
	return minf(rise, sink)


func _draw() -> void:
	if distance <= 0.0 or _sink_progress >= 1.0:
		return
	for i in _spikes.size():
		var reveal := _spike_reveal(i)
		var size := Vector2(19.0, 8.0) * Vector2(_spikes[i].scale.x / SPIKE_SCALE, 1.0)
		var shadow_rect := Rect2(_spikes[i].position - size * 0.5 + Vector2(1, 2), size)
		draw_texture_rect(SHADOW, shadow_rect, false, Color(1.0, 1.0, 1.0, reveal * 0.75))

	var start := direction * distance * _sink_progress
	var end := direction * distance
	draw_line(start, end, Color("#4a2d2b"), GROUND_WIDTH)
	for i in _spikes.size():
		if _spike_ages[i] > 0.0:
			_draw_cracks(_spikes[i].position, i, _spike_ages[i])


func _draw_cracks(point: Vector2, index: int, age: float) -> void:
	var spread := ease(clampf(age / 0.15, 0.0, 1.0), 0.45)
	var side := direction.orthogonal()
	var long_side := -1.0 if index % 2 == 0 else 1.0
	for sign_value in [-1.0, 1.0]:
		var outward := side * float(sign_value) * spread
		var along := direction * float(sign_value) * spread
		var reach := 14.0 + index % 3 if sign_value == long_side else 9.0
		var joint := point + outward * (reach * 0.55) - along * 2.0
		var crack := PackedVector2Array([
			point,
			point + outward * 4.0 + along * 2.0,
			joint,
			point + outward * reach + along * 2.0,
		])
		draw_polyline(crack, Color("#281b18"), 1.0)
		if sign_value == long_side:
			var fork := PackedVector2Array([
				joint, joint + along * 4.0 + outward * 1.0, joint + along * 6.0 + outward * 3.0,
			])
			draw_polyline(fork, Color("#281b18"), 1.0)


func _draw_debris() -> void:
	for i in _spikes.size():
		var age := _spike_ages[i]
		if age <= 0.0 or age >= CHIP_DURATION:
			continue
		var progress := age / CHIP_DURATION
		var fade := 1.0 - progress
		var spread := 1.0 - fade * fade
		for j in 3:
			var angle := direction.angle() + i * 0.63 + j * TAU / 3.0
			var chip := _spikes[i].position + Vector2.from_angle(angle) * spread * (7.0 + j * 3.0)
			chip.y -= sin(progress * PI) * (5.0 + j * 2.0)
			chip = chip.round()
			_debris.draw_colored_polygon(PackedVector2Array([
				chip, chip + Vector2(2, -1), chip + Vector2(3, 1), chip + Vector2(1, 2),
			]), Color(0.58, 0.35, 0.24, fade))


func _update_barrier() -> void:
	if _barrier_shape == null or distance <= 0.0:
		return
	var shape := _barrier_shape.shape as RectangleShape2D
	_barrier.set_collision_layer_value(EARTH_SPIKE_LAYER, true)
	shape.size = Vector2(distance, GROUND_WIDTH)
	_barrier_shape.position = direction * distance * 0.5
	_barrier_shape.rotation = direction.angle()
