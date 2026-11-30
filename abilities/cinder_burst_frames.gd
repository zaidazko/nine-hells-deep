extends RefCounted

## Cached, native-pixel fire animation. Each texel is drawn as a 2x2 game pixel
## block, so upgraded radii never stretch the artwork by a fractional scale.
const PIXEL_SIZE := 2
const FRAME_COUNT := 12
const EXPANSION := [0.12, 0.24, 0.42, 0.62, 0.78, 0.90, 0.96, 1.0, 1.0, 1.0, 1.0, 0.0]
const THICKNESS := [1.0, 1.0, 0.82, 0.56, 0.36, 0.23, 0.14, 0.10, 0.07, 0.05, 0.03, 0.0]
const OPACITY := [1.0, 1.0, 0.95, 0.9, 0.82, 0.75, 0.65, 0.5, 0.36, 0.22, 0.1, 0.0]
const COLORS := [Color("70212b"), Color("bd3433"), Color("ef6028"), Color("ffad38"), Color("fff2b1"), Color("ffffec")]

static var _cache: Dictionary = {}


static func for_radius(radius: float) -> SpriteFrames:
	var pixel_radius := maxi(4, roundi(radius / PIXEL_SIZE))
	if _cache.has(pixel_radius):
		return _cache[pixel_radius]
	var frames := SpriteFrames.new()
	frames.remove_animation("default")
	frames.add_animation("explode")
	# Cinder Aura advances these frames using its damage clock.
	frames.set_animation_loop("explode", false)
	for frame in FRAME_COUNT:
		var texture := ImageTexture.create_from_image(_paint_frame(pixel_radius, frame))
		frames.add_frame("explode", texture)
	_cache[pixel_radius] = frames
	return frames


static func _paint_frame(radius: int, frame: int) -> Image:
	var side := (radius + 2) * 2
	var image := Image.create(side, side, false, Image.FORMAT_RGBA8)
	image.fill(Color.TRANSPARENT)
	if frame == FRAME_COUNT - 1:
		return image
	var center := Vector2.ONE * (side - 1) * 0.5
	var front: float = radius * EXPANSION[frame]
	var band := maxf(0.8, front * THICKNESS[frame])
	for y in side:
		for x in side:
			var point := Vector2(x, y) - center
			var distance := point.length()
			var angle := point.angle()
			# Uneven flame tongues rather than a smooth circular outline.
			var tongue := sin(angle * 7.0 + frame * 0.21) * 0.045 \
				+ sin(angle * 13.0 - frame * 0.15) * 0.025
			var edge := minf(radius, front * (1.0 + tongue))
			var grain := _noise(x, y, frame / 2)
			var depth := edge - distance
			if depth < 0.0 or depth > band + (grain - 0.5) * 1.3:
				continue
			if frame >= 7:
				# Break the cooled front into clusters, then isolated fading embers.
				var coverage: float = [0.74, 0.48, 0.25, 0.10][frame - 7]
				if _noise(x / 2, y / 2, 7) > coverage:
					continue
			var heat: int
			if frame <= 1:
				heat = 5 if depth > 0.8 else 3
			elif frame <= 5:
				heat = 3 if depth < band * 0.42 else 2
				if grain > 0.72:
					heat += 1
				if depth > band * 0.8:
					heat = 1
			else:
				heat = 2 if frame == 6 and grain > 0.6 else (1 if frame < 9 else 0)
			var color: Color = COLORS[heat]
			color.a = OPACITY[frame]
			image.set_pixel(x, y, color)
	return image


static func _noise(x: int, y: int, seed_value: int) -> float:
	# Deterministic local noise; visual generation never consumes gameplay RNG.
	var value := (x * 374761393 + y * 668265263 + seed_value * 144269) & 0x7fffffff
	value = ((value ^ (value >> 13)) * 1274126177) & 0x7fffffff
	return float(value % 1024) / 1023.0
