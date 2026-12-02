extends Node2D

## Permanent spike cage around the player. Same art as Black Knight B's earth wave.

signal landed

const SPIKES := preload("res://assets/sprites/fx/knight_b_earth_spikes.png")
const SHADOW := preload("res://assets/sprites/fx/shadow.png")
const REVEAL_SHADER := preload("res://shaders/spike_reveal.gdshader")
## Height from prior square pass; width +20%.
const ARENA_SIZE := Vector2(430, 358)
const WALL_THICKNESS := 14.0
const SPIKE_SPACING := 9.0
const SPIKE_SCALE := 0.62
const DROP_HEIGHT := 120.0
const DROP_TIME := 0.36
const RISE_DURATION := 0.22
const SPIKE_HEIGHT_PATTERN := [0.8, 0.9, 1.0, 0.65, 0.85]
const SPIKE_BASE_CENTER_X := 63.0
const WORLD_LAYER := 1

var _art: Node2D
var _grounded := false
var _ages: Array[float] = []
var _sprites: Array[Sprite2D] = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	y_sort_enabled = true
	z_index = 1
	_art = Node2D.new()
	_art.y_sort_enabled = true
	_art.position = Vector2.UP * DROP_HEIGHT
	add_child(_art)
	_build_walls()
	var fall := create_tween()
	fall.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	fall.tween_property(_art, "position", Vector2.ZERO, DROP_TIME).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	fall.tween_callback(_land)


func _physics_process(delta: float) -> void:
	if _sprites.is_empty():
		return
	for i in _sprites.size():
		_ages[i] += delta
		var sprite := _sprites[i]
		var material := sprite.material as ShaderMaterial
		if material == null:
			continue
		var reveal := ease(clampf(_ages[i] / RISE_DURATION, 0.0, 1.0), 0.45)
		material.set_shader_parameter("reveal", reveal if _grounded or _art.position.y >= -4.0 else 0.0)


func interior_rect() -> Rect2:
	return Rect2(global_position - ARENA_SIZE * 0.5, ARENA_SIZE)


func _build_walls() -> void:
	var half := ARENA_SIZE * 0.5
	# Outer edge of each wall sits outside the playable interior.
	_add_wall(Vector2(0, -half.y - WALL_THICKNESS * 0.5), Vector2(ARENA_SIZE.x + WALL_THICKNESS * 2.0, WALL_THICKNESS), Vector2.RIGHT)
	_add_wall(Vector2(0, half.y + WALL_THICKNESS * 0.5), Vector2(ARENA_SIZE.x + WALL_THICKNESS * 2.0, WALL_THICKNESS), Vector2.RIGHT)
	_add_wall(Vector2(-half.x - WALL_THICKNESS * 0.5, 0), Vector2(WALL_THICKNESS, ARENA_SIZE.y), Vector2.DOWN)
	_add_wall(Vector2(half.x + WALL_THICKNESS * 0.5, 0), Vector2(WALL_THICKNESS, ARENA_SIZE.y), Vector2.DOWN)


func _add_wall(center: Vector2, size: Vector2, along: Vector2) -> void:
	var body := StaticBody2D.new()
	body.collision_layer = 0
	body.set_collision_layer_value(WORLD_LAYER, true)
	body.collision_mask = 0
	body.position = center
	_art.add_child(body)
	var shape := RectangleShape2D.new()
	shape.size = size
	var box := CollisionShape2D.new()
	box.shape = shape
	body.add_child(box)

	var length := maxf(size.x, size.y)
	var count := maxi(1, int(round(length / SPIKE_SPACING)))
	var start := -along * (length * 0.5)
	for i in count:
		var t := (float(i) + 0.5) / float(count)
		var point := center + start + along * (length * t)
		_add_spike(point, along, i)


func _add_spike(point: Vector2, along: Vector2, index: int) -> void:
	var size_variant: float = SPIKE_HEIGHT_PATTERN[index % SPIKE_HEIGHT_PATTERN.size()]
	var height_scale := SPIKE_SCALE * lerpf(0.85, 1.15, size_variant)
	var sprite := Sprite2D.new()
	sprite.texture = SPIKES
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.scale = Vector2(SPIKE_SCALE * lerpf(0.7, 1.0, size_variant), height_scale)
	sprite.position = point
	sprite.flip_h = along.x < 0.0 or (absf(along.x) < 0.25 and index % 2 == 1)
	var facing := -1.0 if sprite.flip_h else 1.0
	sprite.offset = Vector2(
		(SPIKES.get_width() * 0.5 - SPIKE_BASE_CENTER_X) * facing,
		-SPIKES.get_height() * 0.5
	)
	sprite.z_index = 1
	var material := ShaderMaterial.new()
	material.shader = REVEAL_SHADER
	material.set_shader_parameter("reveal", 0.0)
	sprite.material = material
	_art.add_child(sprite)
	_sprites.append(sprite)
	_ages.append(-float(index % 5) * 0.02)

	var shadow := Sprite2D.new()
	shadow.texture = SHADOW
	shadow.modulate = Color(1, 1, 1, 0.7)
	shadow.centered = true
	shadow.position = point + Vector2(1, 2)
	shadow.scale = Vector2(0.55, 0.28) * size_variant
	shadow.z_index = 0
	_art.add_child(shadow)


func _land() -> void:
	_grounded = true
	for side in [-1.0, 1.0]:
		var dust := _impact_particles(16, 0.35)
		dust.position = Vector2(side * 28.0, ARENA_SIZE.y * 0.5)
		dust.direction = Vector2(side, -0.35).normalized()
		dust.spread = 18.0
		dust.initial_velocity_min = 50.0
		dust.initial_velocity_max = 100.0
		dust.gravity = Vector2(0, 90)
		dust.color = Color("#826b57")
		dust.emitting = true
	landed.emit()


func _impact_particles(count: int, lifetime: float) -> CPUParticles2D:
	var burst := CPUParticles2D.new()
	burst.emitting = false
	burst.one_shot = true
	burst.amount = count
	burst.lifetime = lifetime
	burst.explosiveness = 1.0
	burst.local_coords = false
	burst.z_index = 3
	add_child(burst)
	return burst
