extends SceneTree

## Run with a rendering display driver, not --headless. Does not change the HUD.
const OPTIONS := [
	["01  SILKSCREEN", "res://assets/fonts/hud_candidates/silkscreen/Silkscreen-Regular.ttf"],
	["02  PIXELIFY SANS", "res://assets/fonts/hud_candidates/pixelifysans/PixelifySans.ttf"],
	["03  TINY5", "res://assets/fonts/hud_candidates/tiny5/Tiny5.ttf"],
]


func _initialize() -> void:
	_render.call_deferred()


func _render() -> void:
	# Independent viewport provides an exact 448 x 252 sample at any window size.
	var viewport := SubViewport.new()
	viewport.size = Vector2i(448, 252)
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var background := ColorRect.new()
	background.size = Vector2(448, 252)
	background.color = Color("111015")
	viewport.add_child(background)
	for i in OPTIONS.size():
		var font := FontFile.new()
		assert(font.load_dynamic_font(OPTIONS[i][1]) == OK)
		font.antialiasing = TextServer.FONT_ANTIALIASING_NONE
		font.hinting = TextServer.HINTING_NONE
		font.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
		font.oversampling = 1.0
		var y := 8 + i * 80
		var panel := ColorRect.new()
		panel.position = Vector2(8, y)
		panel.size = Vector2(432, 74)
		panel.color = Color("211e27")
		viewport.add_child(panel)
		_label(viewport, OPTIONS[i][0], Vector2(16, y + 3), 10, null, Color("dfbd7b"))
		_label(viewport, "16px", Vector2(402, y + 23), 8, null, Color("b5aebf"))
		_label(viewport, "10px", Vector2(402, y + 49), 8, null, Color("b5aebf"))
		_label(viewport, "HP 100/100   COINS 0250", Vector2(16, y + 18), 16, font, Color("f5eee1"))
		_label(viewport, "LV 12   XP 075/100   TIME 04:59", Vector2(16, y + 43), 10, font, Color("f5eee1"))
		_label(viewport, "Open shop   Talk to shop keeper", Vector2(16, y + 57), 10, font, Color("c9c2d1"))
	await process_frame
	await RenderingServer.frame_post_draw
	var image := viewport.get_texture().get_image()
	DirAccess.make_dir_recursive_absolute("res://docs/font_preview")
	assert(image.save_png("res://docs/font_preview/hud_fonts_native.png") == OK)
	image.resize(1344, 756, Image.INTERPOLATE_NEAREST)
	assert(image.save_png("res://docs/font_preview/hud_fonts_comparison.png") == OK)
	print("FONT PREVIEW: rendered all 3 downloaded fonts at 16px and 10px; saved native and 3x comparisons.")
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
