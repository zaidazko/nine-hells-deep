extends Control

const MAIN_MENU := "res://ui/main_menu.tscn"
const LOGO_PATH := "res://assets/ui/skeptik_studios_logo.png"
const FADE_IN_TIME := 1.0
const HOLD_TIME := 3.2

@onready var content: VBoxContainer = $Content
@onready var logo: TextureRect = $Content/Logo
@onready var placeholder: Label = $Content/LogoPlaceholder

var _leaving := false


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	_load_logo()
	content.modulate.a = 0.0
	var fade_in := create_tween()
	fade_in.tween_property(content, "modulate:a", 1.0, FADE_IN_TIME)
	await fade_in.finished
	await get_tree().create_timer(HOLD_TIME).timeout
	_finish()


func _load_logo() -> void:
	if not ResourceLoader.exists(LOGO_PATH):
		logo.hide()
		placeholder.show()
		return
	var texture := load(LOGO_PATH) as Texture2D
	if texture == null:
		logo.hide()
		placeholder.show()
		return
	logo.texture = texture
	logo.show()
	placeholder.hide()


func _finish() -> void:
	if _leaving:
		return
	_leaving = true
	SceneFader.change_scene(MAIN_MENU, 0.8)
