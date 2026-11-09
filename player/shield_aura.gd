extends Node2D

# White ring drawn around the player while Guardian Shield is active.

@export var radius: float = 14.0
@export var thickness: float = 1.5
@export var color := Color(1, 1, 1, 0.95)
@export var pulse_speed: float = 3.0
@export var pulse_amount: float = 0.12

var _pulse := 0.0


func _ready() -> void:
	z_index = 1
	visible = false
	set_process(false)


func set_active(active: bool) -> void:
	visible = active
	set_process(active)
	_pulse = 0.0
	queue_redraw()


func _process(delta: float) -> void:
	_pulse += delta * pulse_speed
	queue_redraw()


func _draw() -> void:
	var pulse := 1.0 + sin(_pulse) * pulse_amount
	var draw_radius := radius * pulse
	draw_arc(Vector2.ZERO, draw_radius, 0.0, TAU, 48, color, thickness, true)
	var inner := color
	inner.a *= 0.35
	draw_arc(Vector2.ZERO, draw_radius - thickness, 0.0, TAU, 48, inner, 1.0, true)
