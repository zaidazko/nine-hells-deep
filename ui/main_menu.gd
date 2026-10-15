extends Control

const INTRO_SCENE := "res://ui/intro_cutscene.tscn"
const SETTINGS_PATH := "user://settings.cfg"
const AUDIO_SECTION := "audio"

@onready var main_panel: VBoxContainer = $Center/Content/MainPanel
@onready var options_panel: VBoxContainer = $Center/Content/OptionsPanel
@onready var start_button: Button = $Center/Content/MainPanel/StartButton
@onready var options_button: Button = $Center/Content/MainPanel/OptionsButton
@onready var quit_button: Button = $Center/Content/MainPanel/QuitButton
@onready var music_slider: HSlider = $Center/Content/OptionsPanel/MusicSlider
@onready var sfx_slider: HSlider = $Center/Content/OptionsPanel/SfxSlider
@onready var back_button: Button = $Center/Content/OptionsPanel/BackButton


func _ready() -> void:
	music.playTrack("main", 1.0)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

	_load_volumes()
	music_slider.value_changed.connect(_set_bus_volume.bind("music"))
	sfx_slider.value_changed.connect(_set_bus_volume.bind("sfx"))

	start_button.pressed.connect(_on_start_pressed)
	options_button.pressed.connect(_open_options)
	quit_button.pressed.connect(get_tree().quit)
	back_button.pressed.connect(_close_options)

	# Hovering moves keyboard focus too, so only one entry is ever highlighted.
	for control: Control in [start_button, options_button, quit_button, music_slider, sfx_slider, back_button]:
		control.mouse_entered.connect(control.grab_focus)

	start_button.grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if options_panel.visible and event.is_action_pressed("ui_cancel"):
		_close_options()
		get_viewport().set_input_as_handled()


func _on_start_pressed() -> void:
	for button: Button in [start_button, options_button, quit_button]:
		button.disabled = true
	SceneFader.change_scene(INTRO_SCENE)


func _open_options() -> void:
	main_panel.hide()
	options_panel.show()
	music_slider.grab_focus()


func _close_options() -> void:
	_save_volumes()
	options_panel.hide()
	main_panel.show()
	options_button.grab_focus()


func _set_bus_volume(value: float, bus_name: String) -> void:
	var bus := AudioServer.get_bus_index(bus_name)
	if bus == -1:
		return
	AudioServer.set_bus_volume_db(bus, linear_to_db(value))
	AudioServer.set_bus_mute(bus, value <= 0.0)


func _load_volumes() -> void:
	var config := ConfigFile.new()
	config.load(SETTINGS_PATH)
	music_slider.value = config.get_value(AUDIO_SECTION, "music", 1.0)
	sfx_slider.value = config.get_value(AUDIO_SECTION, "sfx", 1.0)
	_set_bus_volume(music_slider.value, "music")
	_set_bus_volume(sfx_slider.value, "sfx")


func _save_volumes() -> void:
	var config := ConfigFile.new()
	config.load(SETTINGS_PATH)
	config.set_value(AUDIO_SECTION, "music", music_slider.value)
	config.set_value(AUDIO_SECTION, "sfx", sfx_slider.value)
	config.save(SETTINGS_PATH)
