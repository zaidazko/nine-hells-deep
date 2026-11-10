extends Control

const FONT := preload("res://assets/fonts/press_start_2p/PressStart2P-Regular.ttf")
const MENU := "res://ui/main_menu.tscn"

var _heaven := false
var _ready_for_input := false
var _leaving := false


func _ready() -> void:
	_heaven = RunState.bosses_spared > RunState.bosses_killed
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = Color(0.93, 0.9, 0.82) if _heaven else Color(0.08, 0.04, 0.05)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 14)
	add_child(box)
	var title := _label(_title(), Color(0.35, 0.28, 0.12) if _heaven else Color(0.95, 0.45, 0.32))
	title.name = "Title"
	box.add_child(title)
	var body := _label(_body(), Color(0.2, 0.16, 0.12) if _heaven else Color(0.86, 0.8, 0.78))
	body.name = "Body"
	box.add_child(body)
	var hint := _label("click to return", Color(0.4, 0.35, 0.3) if _heaven else Color(0.55, 0.48, 0.48))
	box.add_child(hint)
	music.playTrack("main", 1.0)
	var tween := create_tween()
	tween.tween_interval(0.45)
	tween.tween_callback(func() -> void: _ready_for_input = true)


func _title() -> String:
	return "ASCENT" if _heaven else "KING OF HELL"


func _body() -> String:
	if _heaven:
		return "you spared more than you killed.\nthe scales tip, and the circles let go.\nheaven takes you in."
	return "you cut down every judge in your way.\nhell does not forgive that.\nit crowns you."


func _unhandled_input(event: InputEvent) -> void:
	if not _ready_for_input or _leaving:
		return
	if event is InputEventMouseButton and event.pressed:
		_leave()
	elif event.is_action_pressed("ui_accept") or event.is_action_pressed("ui_cancel"):
		_leave()


func _leave() -> void:
	if _leaving:
		return
	_leaving = true
	RunState.clear()
	SceneFader.change_scene(MENU)


func _label(text: String, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_override("font", FONT)
	label.add_theme_font_size_override("font_size", 8)
	label.add_theme_color_override("font_color", color)
	return label
