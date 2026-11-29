extends RefCounted

## Compact opaque menu buttons wrapped in the shared pixel menu border.

const BONE := Color(0.92, 0.88, 0.82, 1)
const CHARCOAL := Color(0.14, 0.12, 0.13, 1)
const DEEP_RED := Color(0.48, 0.06, 0.12, 1)
const BORDER := Color(0.45, 0.38, 0.4, 1)
const BORDER_FOCUS := Color(0.95, 0.35, 0.38, 1)
const PRESSED_RED := Color(0.32, 0.04, 0.08, 1)
const PRESSED_STONE := Color(0.08, 0.07, 0.08, 1)


static func style_start(button: Button) -> void:
	button.custom_minimum_size = Vector2(108, 22)
	_apply(button, DEEP_RED, PRESSED_RED, BONE)


static func style_secondary(button: Button) -> void:
	button.custom_minimum_size = Vector2(108, 18)
	_apply(button, CHARCOAL, PRESSED_STONE, BONE)


static func style_setup(button: Button, primary := false) -> void:
	button.custom_minimum_size = Vector2(108, 20 if primary else 18)
	_apply(button, DEEP_RED if primary else CHARCOAL, PRESSED_RED if primary else PRESSED_STONE, BONE)


static func attach_rune(button: Button) -> void:
	var base := button.text
	button.set_meta("stone_base_text", base)
	button.focus_entered.connect(func() -> void:
		button.text = "+ %s" % str(button.get_meta("stone_base_text", base))
	)
	button.focus_exited.connect(func() -> void:
		button.text = str(button.get_meta("stone_base_text", base))
	)


static func wrap_framed(button: Button, padding := Vector2(6, 4)) -> PanelContainer:
	var frame := PanelContainer.new()
	frame.name = "%sFrame" % button.name
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Opaque backplate so the ornamental border never looks hollow.
	var back := StyleBoxFlat.new()
	back.bg_color = Color(0.08, 0.06, 0.07, 1)
	back.set_corner_radius_all(0)
	frame.add_theme_stylebox_override("panel", back)
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", int(padding.x))
	margin.add_theme_constant_override("margin_right", int(padding.x))
	margin.add_theme_constant_override("margin_top", int(padding.y))
	margin.add_theme_constant_override("margin_bottom", int(padding.y))
	frame.add_child(margin)
	if button.get_parent() != null:
		button.get_parent().remove_child(button)
	margin.add_child(button)
	preload("res://ui/menu_frame.gd").apply(frame, Vector2(3, 3))
	attach_rune(button)
	return frame


static func _apply(button: Button, fill: Color, pressed: Color, text: Color) -> void:
	button.focus_mode = Control.FOCUS_ALL
	button.add_theme_color_override("font_color", text)
	button.add_theme_color_override("font_hover_color", Color(1, 0.95, 0.92, 1))
	button.add_theme_color_override("font_focus_color", Color(1, 0.9, 0.88, 1))
	button.add_theme_color_override("font_pressed_color", Color(0.85, 0.8, 0.75, 1))
	button.add_theme_color_override("font_disabled_color", Color(0.45, 0.42, 0.42, 1))
	button.add_theme_stylebox_override("normal", _box(fill, BORDER, 1))
	button.add_theme_stylebox_override("hover", _box(fill.lightened(0.08), BORDER_FOCUS, 2))
	button.add_theme_stylebox_override("focus", _box(fill.lightened(0.1), BORDER_FOCUS, 2))
	button.add_theme_stylebox_override("pressed", _box(pressed, BORDER_FOCUS.darkened(0.15), 2))
	button.add_theme_stylebox_override("disabled", _box(fill.darkened(0.2), BORDER.darkened(0.15), 1))


static func _box(fill: Color, border: Color, width: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(fill.r, fill.g, fill.b, 1.0)
	style.border_color = Color(border.r, border.g, border.b, 1.0)
	style.set_border_width_all(width)
	style.set_corner_radius_all(0)
	style.content_margin_left = 8
	style.content_margin_right = 8
	style.content_margin_top = 3
	style.content_margin_bottom = 3
	return style
