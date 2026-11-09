extends Node2D

## Vampire Survivors-style floating hit number. Lives in world space briefly, then frees itself.

const RISE_PIXELS := 16.0
const DURATION := 0.4

@onready var label: Label = $Label


func _ready() -> void:
	z_as_relative = false
	z_index = 80


func setup(amount: float) -> void:
	if not is_node_ready():
		await ready
	label.text = _format_amount(amount)
	label.reset_size()
	label.position = -label.size * 0.5 + Vector2(randf_range(-3.0, 3.0), randf_range(-6.0, -2.0))

	var start_y := global_position.y
	var tween := create_tween().set_ignore_time_scale(true)
	tween.set_parallel(true)
	tween.tween_property(self, "global_position:y", start_y - RISE_PIXELS, DURATION).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(label, "modulate:a", 0.0, DURATION).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.chain().tween_callback(queue_free)


func _format_amount(amount: float) -> String:
	if is_equal_approx(amount, roundf(amount)):
		return str(int(roundf(amount)))
	return "%.1f" % amount
