extends Node2D

## Vampire Survivors-style floating hit number. Lives in world space briefly, then frees itself.

const RISE_PIXELS := 16.0
const DURATION := 0.4
## Combat math stays fractional; popups show amount * DISPLAY_SCALE.
const DISPLAY_SCALE := 10.0
const COLOR_GRAY := Color(0.62, 0.62, 0.66, 1)
const COLOR_WHITE := Color(1, 1, 1, 1)
const COLOR_YELLOW := Color(1.0, 0.92, 0.2, 1)
const COLOR_ORANGE := Color(1.0, 0.55, 0.12, 1)
const COLOR_RED := Color(1.0, 0.22, 0.18, 1)
const COLOR_LIGHT_BLUE := Color(0.45, 0.82, 1.0, 1)
const COLOR_PURPLE := Color(0.72, 0.35, 1.0, 1)
const COLOR_PINK := Color(1.0, 0.45, 0.78, 1)
const COLOR_CRIT := Color(0.35, 0.75, 1.0, 1)

@onready var label: Label = $Label


func _ready() -> void:
	z_as_relative = false
	z_index = 80


func setup(amount: float, is_crit: bool = false, opacity: float = 1.0) -> void:
	if not is_node_ready():
		await ready
	var displayed := amount * DISPLAY_SCALE
	label.text = _format_amount(displayed)
	label.add_theme_color_override("font_color", _color_for_amount(displayed, is_crit))
	label.reset_size()
	label.position = (-label.size * 0.5).round() + Vector2(randi_range(-3, 3), randi_range(-6, -2))
	var start_alpha := clampf(opacity, 0.0, 1.0)
	label.modulate.a = start_alpha

	global_position = global_position.round()
	var start_y := global_position.y
	var tween := create_tween().set_ignore_time_scale(true)
	tween.set_parallel(true)
	tween.tween_method(func(y: float): global_position.y = roundf(y), start_y, start_y - RISE_PIXELS, DURATION).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(label, "modulate:a", 0.0, DURATION).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.chain().tween_callback(queue_free)


func _color_for_amount(displayed: float, is_crit: bool) -> Color:
	if is_crit:
		return COLOR_CRIT
	if displayed < 10.0:
		return COLOR_GRAY
	if displayed < 20.0:
		return COLOR_WHITE
	if displayed < 30.0:
		return COLOR_YELLOW
	if displayed < 40.0:
		return COLOR_ORANGE
	if displayed < 50.0:
		return COLOR_RED
	if displayed < 60.0:
		return COLOR_LIGHT_BLUE
	if displayed < 70.0:
		return COLOR_PURPLE
	return COLOR_PINK


func _format_amount(displayed: float) -> String:
	if is_equal_approx(displayed, roundf(displayed)):
		return str(int(roundf(displayed)))
	return "%.1f" % displayed
