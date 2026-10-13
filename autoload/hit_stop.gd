extends Node

var _end_msec: int = 0
var _previous_time_scale: float = 1.0
var _is_active: bool = false


func _ready() -> void:
	# Finish an active hit stop even if the death screen pauses gameplay.
	process_mode = Node.PROCESS_MODE_ALWAYS


func request(duration: float) -> void:
	if duration <= 0.0:
		return

	if not _is_active:
		_previous_time_scale = Engine.time_scale
		_is_active = true
		Engine.time_scale = 0.0

	var requested_end := Time.get_ticks_msec() + int(duration * 1000.0)
	_end_msec = maxi(_end_msec, requested_end)


func _process(_delta: float) -> void:
	if not _is_active:
		return

	if Time.get_ticks_msec() >= _end_msec:
		_is_active = false
		_end_msec = 0
		Engine.time_scale = _previous_time_scale
