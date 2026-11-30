extends RefCounted

const TEXT_COLOR := Color(0, 0, 0, 0.85)


static func add_texture(image: TextureRect, offset := Vector2(2, 2), opacity := 0.65) -> void:
	var shadow := TextureRect.new()
	shadow.name = "DropShadow"
	shadow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Share the texture so atlas-frame changes also update the shadow.
	shadow.texture = image.texture
	shadow.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	shadow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shadow.stretch_mode = image.stretch_mode
	shadow.modulate = Color(0, 0, 0, opacity)
	shadow.show_behind_parent = true
	image.add_child(shadow)
	shadow.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shadow.position += offset


static func add_card(card: Control, style: StyleBoxTexture) -> void:
	var shadow := Panel.new()
	shadow.name = "DropShadow"
	shadow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shadow.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var silhouette := style.duplicate() as StyleBoxTexture
	silhouette.modulate_color = Color(0, 0, 0, 0.7)
	shadow.add_theme_stylebox_override("panel", silhouette)
	shadow.show_behind_parent = true
	card.add_child(shadow)
	shadow.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shadow.position += Vector2(3, 4)


static func apply_text(label: Label) -> void:
	label.add_theme_color_override("font_shadow_color", TEXT_COLOR)
	label.add_theme_constant_override("shadow_offset_x", 1)
	label.add_theme_constant_override("shadow_offset_y", 1)


## Buttons have no font shadow theme item. A child drawn behind the button paints
## the current state's stylebox, then a dark copy of the text; the button itself
## keeps only the text on top. Safe to call before the button enters the tree.
static func apply_button_text(button: Button, offset := Vector2(1, 1)) -> void:
	if button.has_meta("text_shadow"):
		return
	button.set_meta("text_shadow", true)
	if button.is_inside_tree():
		_attach_button_shadow(button, offset)
	else:
		button.ready.connect(_attach_button_shadow.bind(button, offset), CONNECT_ONE_SHOT)


## Shadow every button already under a menu card, including ones built this frame.
static func apply_button_text_under(root: Node) -> void:
	for button: Button in root.find_children("*", "Button", true, false):
		if not button.text.is_empty():
			apply_button_text(button)


static func _attach_button_shadow(button: Button, offset: Vector2) -> void:
	var styles := {}
	var relocate := false
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		var style := button.get_theme_stylebox(state)
		styles[state] = style
		relocate = relocate or not style is StyleBoxEmpty
	# Opaque boxes would hide a shadow drawn behind the button, so move them onto
	# the shadow layer. Matching margins keep the button's size and text in place.
	if relocate:
		for state: String in styles:
			var original: StyleBox = styles[state]
			var spacer := StyleBoxEmpty.new()
			for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
				spacer.set_content_margin(side, original.get_margin(side))
			button.add_theme_stylebox_override(state, spacer)
	var shadow := Control.new()
	shadow.name = "TextShadow"
	shadow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shadow.show_behind_parent = true
	button.add_child(shadow, false, Node.INTERNAL_MODE_FRONT)
	shadow.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shadow.draw.connect(_draw_button_shadow.bind(shadow, button, styles if relocate else {}, offset))
	# Hover, press, disable and text changes all redraw the button.
	button.draw.connect(shadow.queue_redraw)


static func _draw_button_shadow(shadow: Control, button: Button, styles: Dictionary, offset: Vector2) -> void:
	var state := "normal"
	match button.get_draw_mode():
		BaseButton.DRAW_HOVER: state = "hover"
		BaseButton.DRAW_PRESSED: state = "pressed"
		BaseButton.DRAW_HOVER_PRESSED: state = "hover_pressed"
		BaseButton.DRAW_DISABLED: state = "disabled"
	var canvas := shadow.get_canvas_item()
	if styles.has(state) and not button.flat:
		(styles[state] as StyleBox).draw(canvas, Rect2(Vector2.ZERO, button.size))
	if button.text.is_empty():
		return
	# Same layout math as Button: center the text in the stylebox content area.
	var style := button.get_theme_stylebox(state)
	var top_left := Vector2(style.get_margin(SIDE_LEFT), style.get_margin(SIDE_TOP))
	var inner := button.size - top_left - Vector2(style.get_margin(SIDE_RIGHT), style.get_margin(SIDE_BOTTOM))
	var paragraph := TextParagraph.new()
	paragraph.add_string(button.text, button.get_theme_font("font"), button.get_theme_font_size("font_size"))
	var text_size := paragraph.get_size()
	var at := top_left + Vector2(0, (inner.y - text_size.y) / 2.0)
	match button.alignment:
		HORIZONTAL_ALIGNMENT_CENTER: at.x += (inner.x - text_size.x) / 2.0
		HORIZONTAL_ALIGNMENT_RIGHT: at.x += inner.x - text_size.x
	paragraph.draw(canvas, (at + offset).round(), TEXT_COLOR)


static func apply_text_theme(panel: Control) -> void:
	var theme := panel.theme.duplicate() as Theme if panel.theme != null else Theme.new()
	theme.set_color("font_shadow_color", "Label", TEXT_COLOR)
	theme.set_constant("shadow_offset_x", "Label", 1)
	theme.set_constant("shadow_offset_y", "Label", 1)
	panel.theme = theme
