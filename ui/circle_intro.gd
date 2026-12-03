extends CanvasLayer

## Brief arrival sequence shown before each circle begins.

const FONT_PATH := "res://assets/fonts/press_start_2p/PressStart2P-Regular.ttf"
const DROP_HEIGHT := 120.0
const DROP_TIME := 1.25
const HOLD_TIME := 0.65


func _ready() -> void:
	layer = 110


func play(player: CharacterBody2D, circle_name: String) -> void:
	if not is_instance_valid(player):
		return

	player.call("set_cinematic_frozen", true)
	var screen := Control.new()
	screen.set_anchors_preset(Control.PRESET_FULL_RECT)
	screen.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(screen)

	var background := ColorRect.new()
	background.set_anchors_preset(Control.PRESET_FULL_RECT)
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	background.color = Color(0.025, 0.005, 0.008, 0.62)
	screen.add_child(background)

	var text_stack := VBoxContainer.new()
	text_stack.set_anchors_preset(Control.PRESET_TOP_WIDE)
	text_stack.offset_top = 30.0
	text_stack.offset_bottom = 85.0
	text_stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text_stack.alignment = BoxContainer.ALIGNMENT_CENTER
	text_stack.add_theme_constant_override("separation", 6)
	text_stack.modulate.a = 0.0
	screen.add_child(text_stack)

	var font := load(FONT_PATH) as Font
	var heading := _make_label("NOW ENTERING", font, 9, Color(0.7, 0.64, 0.66))
	var circle_label := _make_label(circle_name.to_upper(), font, 16, Color(0.88, 0.06, 0.1))
	text_stack.add_child(heading)
	text_stack.add_child(circle_label)

	var soul := player.get_node_or_null("AnimatedSprite2D") as AnimatedSprite2D
	var eye := player.get_node_or_null("Companion") as Node2D
	var shadow := player.get_node_or_null("Shadow") as Sprite2D
	var eye_was_processing := eye.is_physics_processing() if eye != null else false
	var soul_rest := soul.position if soul != null else Vector2.ZERO
	var eye_rest := eye.position if eye != null else Vector2.ZERO
	var shadow_alpha := shadow.modulate.a if shadow != null else 1.0
	if soul != null:
		soul.position.y -= DROP_HEIGHT
	if eye != null:
		eye.set_physics_process(false)
		eye.position.y -= DROP_HEIGHT
	if shadow != null:
		shadow.modulate.a = 0.0

	var arrival := create_tween().set_parallel()
	arrival.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	arrival.tween_property(text_stack, "modulate:a", 1.0, 0.35)
	if soul != null:
		arrival.tween_property(soul, "position", soul_rest, DROP_TIME)
	if eye != null:
		arrival.tween_property(eye, "position", eye_rest, DROP_TIME)
	if shadow != null:
		arrival.tween_property(shadow, "modulate:a", shadow_alpha, DROP_TIME)
	await arrival.finished
	await get_tree().create_timer(HOLD_TIME).timeout

	var fade := create_tween()
	fade.tween_property(screen, "modulate:a", 0.0, 0.45)
	await fade.finished
	if eye != null:
		eye.set_physics_process(eye_was_processing)
	player.call("set_cinematic_frozen", false)
	queue_free()


func _make_label(text: String, font: Font, size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if font != null:
		label.add_theme_font_override("font", font)
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color(0.06, 0.0, 0.01))
	label.add_theme_constant_override("outline_size", 3)
	return label
