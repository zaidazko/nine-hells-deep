extends RefCounted

## Shared menu skin. The source contains separated pieces, not a contiguous grid.
const TEXTURE := preload("res://assets/sprites/cards assets/menu tile.png")
const BORDER_SHADER := preload("res://shaders/menu_border.gdshader")
const CENTER := Rect2(27, 33, 61, 54)
const CORNERS := [
	Rect2(3, 2, 16, 16), Rect2(101, 4, 16, 16),
	Rect2(5, 98, 16, 16), Rect2(102, 98, 16, 16),
]
const TOP := Rect2(42, 6, 32, 5)
const BOTTOM := Rect2(34, 108, 32, 5)
const LEFT := Rect2(5, 30, 5, 32)
const RIGHT := Rect2(110, 30, 5, 32)


## Draw behind a control's children without changing their layout or input.
## Padding extends the frame outside the control, useful for existing menu columns.
static func apply(panel: Control, padding := Vector2.ZERO) -> void:
	panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var shadows := preload("res://ui/ui_shadows.gd")
	shadows.apply_text_theme(panel)
	# Code-built menus add their buttons after framing, so wait a frame.
	shadows.apply_button_text_under.call_deferred(panel)
	var material := ShaderMaterial.new()
	material.shader = BORDER_SHADER
	panel.material = material
	panel.draw.connect(_draw_frame.bind(panel, padding))
	panel.resized.connect(panel.queue_redraw)
	panel.queue_redraw()


static func _draw_frame(panel: Control, padding: Vector2) -> void:
	var rect := Rect2(-padding, panel.size + padding * 2.0)
	if rect.size.x < 32.0 or rect.size.y < 32.0:
		return
	_draw_tiles(panel, Rect2(rect.position + Vector2(3, 4), rect.size), Color(0, 0, 0, 0.7))
	_draw_tiles(panel, rect, Color.WHITE)


static func _draw_tiles(panel: Control, rect: Rect2, tint: Color) -> void:
	# The center tile is a solid color. Keep transparent space outside the frame.
	panel.draw_texture_rect_region(TEXTURE, rect.grow(-7.0), CENTER, tint)
	var positions := [
		rect.position, Vector2(rect.end.x - 16, rect.position.y),
		Vector2(rect.position.x, rect.end.y - 16), rect.end - Vector2(16, 16),
	]
	for i in CORNERS.size():
		panel.draw_texture_rect_region(TEXTURE, Rect2(positions[i], Vector2(16, 16)), CORNERS[i], tint)
	# Overlap the corner end caps by one pixel to join the border seamlessly.
	_tile_edge(panel, Rect2(rect.position + Vector2(15, 2), Vector2(rect.size.x - 30, 5)), TOP, true, tint)
	_tile_edge(panel, Rect2(rect.position.x + 15, rect.end.y - 7, rect.size.x - 30, 5), BOTTOM, true, tint)
	_tile_edge(panel, Rect2(rect.position + Vector2(2, 15), Vector2(5, rect.size.y - 30)), LEFT, false, tint)
	_tile_edge(panel, Rect2(rect.end.x - 7, rect.position.y + 15, 5, rect.size.y - 30), RIGHT, false, tint)


static func _tile_edge(panel: Control, destination: Rect2, source: Rect2, horizontal: bool, tint: Color) -> void:
	var length := destination.size.x if horizontal else destination.size.y
	var tile_length := source.size.x if horizontal else source.size.y
	var offset := 0.0
	while offset < length:
		var part := minf(tile_length, length - offset)
		var target := destination
		var region := source
		if horizontal:
			target.position.x += offset
			target.size.x = part
			region.size.x = part
		else:
			target.position.y += offset
			target.size.y = part
			region.size.y = part
		panel.draw_texture_rect_region(TEXTURE, target, region, tint)
		offset += part
