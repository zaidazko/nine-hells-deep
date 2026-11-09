extends CanvasLayer

# Black overlay that survives scene changes, so fade out + fade in reads as one transition.

const DEFAULT_DURATION := 0.4

var _overlay: ColorRect
var _is_fading := false


func _ready() -> void:
	layer = 128
	process_mode = Node.PROCESS_MODE_ALWAYS

	_overlay = ColorRect.new()
	_overlay.color = Color(0.0, 0.0, 0.0, 0.0)
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_overlay)


func is_fading() -> bool:
	return _is_fading


func change_scene(path: String, duration: float = DEFAULT_DURATION) -> void:
	if _is_fading:
		return
	_is_fading = true
	_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	# Level-up / pause menus can leave the tree paused across a scene swap.
	get_tree().paused = false

	await _fade_to(1.0, duration)

	get_tree().paused = false
	var error := get_tree().change_scene_to_file(path)
	if error != OK:
		push_error("SceneFader: could not load %s: %s" % [path, error_string(error)])
		_overlay.color.a = 0.0
		_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_is_fading = false
		return

	await get_tree().process_frame
	await get_tree().process_frame

	get_tree().paused = false
	await _fade_to(0.0, duration)
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.color.a = 0.0
	_is_fading = false


func _fade_to(alpha: float, duration: float) -> void:
	var tween := create_tween()
	tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tween.tween_property(_overlay, "color:a", alpha, duration)
	await tween.finished
