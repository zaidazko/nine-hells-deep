extends SceneTree

## Run with a rendering display driver, not --headless. Does not change the HUD.
const OPTIONS := [
	["01  SILKSCREEN", preload("res://assets/fonts/hud_candidates/silkscreen/Silkscreen-Regular.ttf")],
	["02  PIXELIFY SANS", preload("res://assets/fonts/hud_candidates/pixelifysans/pixelify_10.fnt")],
	["03  TINY5", preload("res://assets/fonts/hud_candidates/tiny5/Tiny5.ttf")],
]
const POLICY := preload("res://ui/pixel_fonts.gd")
const CAPTION_FONT := preload("res://assets/fonts/press_start_2p/PressStart2P-Regular.ttf")


func _initialize() -> void:
	_render.call_deferred()


func _render() -> void:
	# Independent viewport provides an exact 448 x 252 sample at any window size.
	var viewport := SubViewport.new()
	viewport.size = Vector2i(448, 252)
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	viewport.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	var background := ColorRect.new()
	background.size = Vector2(448, 252)
	background.color = Color("111015")
	viewport.add_child(background)
	for i in OPTIONS.size():
		var font: Font = OPTIONS[i][1]
		var native := POLICY.native_size(font)
		var y := 8 + i * 80
		var panel := ColorRect.new()
		panel.position = Vector2(8, y)
		panel.size = Vector2(432, 74)
		panel.color = Color("211e27")
		viewport.add_child(panel)
		_label(viewport, OPTIONS[i][0], Vector2(16, y + 3), 8, CAPTION_FONT, Color("dfbd7b"))
		_label(viewport, "%dpx" % (native * 2), Vector2(402, y + 23), 8, CAPTION_FONT, Color("b5aebf"))
		_label(viewport, "%dpx" % native, Vector2(402, y + 49), 8, CAPTION_FONT, Color("b5aebf"))
		_label(viewport, "HP 100/100   COINS 0250", Vector2(16, y + 18), native * 2, font, Color("f5eee1"))
		_label(viewport, "LV 12   XP 075/100   TIME 04:59", Vector2(16, y + 43), native, font, Color("f5eee1"))
		_label(viewport, "Open shop   Talk to shop keeper", Vector2(16, y + 57), native, font, Color("c9c2d1"))
	await process_frame
	await RenderingServer.frame_post_draw
	var image := viewport.get_texture().get_image()
	DirAccess.make_dir_recursive_absolute("res://docs/font_preview")
	assert(image.save_png("res://docs/font_preview/hud_fonts_native.png") == OK)
	image.resize(1344, 756, Image.INTERPOLATE_NEAREST)
	assert(image.save_png("res://docs/font_preview/hud_fonts_comparison.png") == OK)
	print("FONT PREVIEW: rendered each font at native and 2x sizes; saved native and 3x comparisons.")
	viewport.queue_free()
	await process_frame
	quit()


func _label(parent: Node, text: String, at: Vector2, size: int, font: Font, color: Color) -> void:
	var label := Label.new()
	label.text = text
	label.position = at
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	if font != null:
		label.add_theme_font_override("font", font)
	parent.add_child(label)
