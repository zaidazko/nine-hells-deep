extends StaticBody2D

signal landed

const LOOP_SHEET := preload("res://assets/sprites/portal/portalRings2.png")
const FRAME_SIZE := Vector2i(32, 32)
const INTERACTION_RADIUS := 24.0
const REST_POSITION := Vector2(-17, -33)
const DROP_HEIGHT := 112.0
const DROP_TIME := 0.24

static var _frames: SpriteFrames

var _sprite: AnimatedSprite2D
var _grounded := false
var player_foot_offset_y := 0.0
var _art := Node2D.new()


func _ready() -> void:
	# The map sorts the player's body origin, which sits above their feet.
	y_sort_enabled = true
	_art.position.y = -player_foot_offset_y
	add_child(_art)
	collision_layer = 1
	collision_mask = 0
	var footprint := RectangleShape2D.new()
	footprint.size = Vector2(28, 10)
	var box := CollisionShape2D.new()
	box.shape = footprint
	box.position.y = -footprint.size.y * 0.5
	add_child(box)
	if _frames == null:
		_frames = SpriteFrames.new()
		_add_portal_loop()
	_sprite = AnimatedSprite2D.new()
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_sprite.centered = false
	_sprite.offset = -_art.position
	_sprite.position = REST_POSITION + Vector2.UP * DROP_HEIGHT
	_sprite.sprite_frames = _frames
	_art.add_child(_sprite)
	_sprite.play(&"loop")
	var fall := create_tween()
	fall.tween_property(_sprite, "position", REST_POSITION, DROP_TIME).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	fall.tween_callback(_land)


func _land() -> void:
	_grounded = true
	for side in [-1.0, 1.0]:
		var dust := _impact_particles(20, 0.35)
		dust.position.x = side * 10.0
		dust.direction = Vector2(side, -0.3).normalized()
		dust.spread = 14.0
		dust.initial_velocity_min = 55.0
		dust.initial_velocity_max = 110.0
		dust.gravity = Vector2(0, 80)
		dust.color = Color("#b29a80")
		dust.emitting = true
	var chips := _impact_particles(18, 0.5)
	chips.direction = Vector2.UP
	chips.spread = 55.0
	chips.initial_velocity_min = 72.0
	chips.initial_velocity_max = 112.0
	chips.gravity = Vector2(0, 330)
	chips.angular_velocity_min = -220.0
	chips.angular_velocity_max = 220.0
	chips.color = Color("#826b57")
	chips.emitting = true
	landed.emit()


func _impact_particles(count: int, lifetime: float) -> CPUParticles2D:
	var burst := CPUParticles2D.new()
	burst.emitting = false
	burst.one_shot = true
	burst.amount = count
	burst.lifetime = lifetime
	burst.explosiveness = 1.0
	burst.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	burst.emission_rect_extents = Vector2(5, 1)
	burst.scale_amount_min = 1.0
	burst.scale_amount_max = 3.0
	var fade := Gradient.new()
	fade.colors = PackedColorArray([Color.WHITE, Color.WHITE, Color(1, 1, 1, 0)])
	fade.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
	burst.color_ramp = fade
	burst.finished.connect(burst.queue_free)
	burst.position -= _art.position
	_art.add_child(burst)
	return burst


func is_open() -> bool:
	return _grounded


func can_interact(feet: Vector2) -> bool:
	return is_open() and global_position.distance_squared_to(feet) <= INTERACTION_RADIUS * INTERACTION_RADIUS


func _add_portal_loop() -> void:
	_frames.add_animation(&"loop")
	_frames.set_animation_speed(&"loop", 10.0)
	_frames.set_animation_loop(&"loop", true)
	var source := LOOP_SHEET.get_image()
	for x in range(0, source.get_width(), FRAME_SIZE.x):
		var origin := Vector2i(x, 0)
		var frame := source.get_region(Rect2i(origin, FRAME_SIZE))
		frame.convert(Image.FORMAT_RGBA8)
		_frames.add_frame(&"loop", ImageTexture.create_from_image(_outline_frame(frame)))


func _outline_frame(frame: Image) -> Image:
	var size := frame.get_size()
	var padding := Vector2i.ONE
	var outlined := Image.create_empty(size.x + 2, size.y + 1, false, Image.FORMAT_RGBA8)
	for y in range(outlined.get_height()):
		for x in range(outlined.get_width()):
			var point := Vector2i(x, y) - padding
			if _is_opaque(frame, point):
				continue
			if (_is_opaque(frame, point + Vector2i.LEFT)
					or _is_opaque(frame, point + Vector2i.RIGHT)
					or _is_opaque(frame, point + Vector2i.DOWN)):
				outlined.set_pixel(x, y, Color.BLACK)
	outlined.blend_rect(frame, Rect2i(Vector2i.ZERO, size), padding)
	# Key out the sheet's black backing after outlining the original silhouette.
	for y in size.y:
		for x in size.x:
			if frame.get_pixel(x, y) == Color.BLACK:
				outlined.set_pixelv(Vector2i(x, y) + padding, Color.TRANSPARENT)
	return outlined


func _is_opaque(frame: Image, point: Vector2i) -> bool:
	return Rect2i(Vector2i.ZERO, frame.get_size()).has_point(point) and frame.get_pixelv(point).a >= 0.5
