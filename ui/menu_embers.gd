extends CPUParticles2D

## Additive pixel halos keep embers glowing without requiring viewport bloom.
func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	amount = 64
	lifetime = 18.0
	preprocess = lifetime
	local_coords = false
	emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	direction = Vector2.UP
	spread = 14.0
	gravity = Vector2(0, -0.6)
	initial_velocity_min = 12.0
	initial_velocity_max = 22.0
	scale_amount_min = 0.5
	scale_amount_max = 0.85
	randomness = 0.7
	var glow := CanvasItemMaterial.new()
	glow.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	material = glow
	texture = _pixel_glow()
	var warmth := Gradient.new()
	warmth.offsets = PackedFloat32Array([0.0, 0.08, 0.45, 0.8, 1.0])
	warmth.colors = PackedColorArray([
		Color(1.0, 0.65, 0.15, 0.0),
		Color(1.0, 0.8, 0.35, 1.0),
		Color(1.0, 0.4, 0.06, 0.85),
		Color(0.95, 0.16, 0.02, 0.5),
		Color(0.7, 0.06, 0.01, 0.0),
	])
	color_ramp = warmth
	get_parent().resized.connect(_fit_screen)
	_fit_screen()


func _fit_screen() -> void:
	var screen: Vector2 = get_parent().size
	position = Vector2(screen.x * 0.5, screen.y + 4.0)
	emission_rect_extents = Vector2(screen.x * 0.55, 6.0)


func _pixel_glow() -> ImageTexture:
	var pixels := Image.create(9, 9, false, Image.FORMAT_RGBA8)
	for y in 9:
		for x in 9:
			var distance := maxi(absi(x - 4), absi(y - 4))
			var alpha: float = [1.0, 0.35, 0.12, 0.045, 0.015][distance]
			pixels.set_pixel(x, y, Color(1.0, 1.0, 1.0, alpha))
	return ImageTexture.create_from_image(pixels)
