extends Control

const INTRO_SCENE := "res://ui/intro_cutscene.tscn"
const INTRO_SCRIPT := preload("res://ui/intro_cutscene.gd")
const SETTINGS_PATH := "user://settings.cfg"
const AUDIO_SECTION := "audio"
const MAPS := [
	{"name": "LIMBO", "scene": "res://levels/limbo/limbo.tscn"},
	{"name": "LUST", "scene": "res://levels/lust/lust.tscn"},
	{"name": "WRATH", "scene": "res://levels/wrath/wrath.tscn"},
]

@onready var main_panel: VBoxContainer = $Center/Content/MainPanel
@onready var map_panel: VBoxContainer = $Center/Content/MapPanel
@onready var options_panel: VBoxContainer = $Center/Content/OptionsPanel
@onready var start_button: Button = $Center/Content/MainPanel/StartButton
@onready var options_button: Button = $Center/Content/MainPanel/OptionsButton
@onready var quit_button: Button = $Center/Content/MainPanel/QuitButton
@onready var limbo_button: Button = $Center/Content/MapPanel/LimboButton
@onready var lust_button: Button = $Center/Content/MapPanel/LustButton
@onready var wrath_button: Button = $Center/Content/MapPanel/WrathButton
@onready var map_back_button: Button = $Center/Content/MapPanel/BackButton
@onready var music_slider: HSlider = $Center/Content/OptionsPanel/MusicSlider
@onready var sfx_slider: HSlider = $Center/Content/OptionsPanel/SfxSlider
@onready var back_button: Button = $Center/Content/OptionsPanel/BackButton


func _ready() -> void:
	music.playTrack("main", 1.0)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

	_load_volumes()
	music_slider.value_changed.connect(_set_bus_volume.bind("music"))
	sfx_slider.value_changed.connect(_set_bus_volume.bind("sfx"))

	start_button.pressed.connect(_open_map_select)
	options_button.pressed.connect(_open_options)
	quit_button.pressed.connect(get_tree().quit)
	back_button.pressed.connect(_close_options)
	map_back_button.pressed.connect(_close_map_select)
	limbo_button.pressed.connect(_on_map_selected.bind(MAPS[0]))
	lust_button.pressed.connect(_on_map_selected.bind(MAPS[1]))
	wrath_button.pressed.connect(_on_map_selected.bind(MAPS[2]))

	# Hovering moves keyboard focus too, so only one entry is ever highlighted.
	for control: Control in [
		start_button, options_button, quit_button,
		limbo_button, lust_button, wrath_button, map_back_button,
		music_slider, sfx_slider, back_button,
	]:
		control.mouse_entered.connect(control.grab_focus)

	start_button.grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("ui_cancel"):
		return
	if options_panel.visible:
		_close_options()
		get_viewport().set_input_as_handled()
	elif map_panel.visible:
		_close_map_select()
		get_viewport().set_input_as_handled()


func _open_map_select() -> void:
	main_panel.hide()
	map_panel.show()
	limbo_button.grab_focus()


func _close_map_select() -> void:
	map_panel.hide()
	main_panel.show()
	start_button.grab_focus()


func _on_map_selected(map: Dictionary) -> void:
	for button: Button in [
		start_button, options_button, quit_button,
		limbo_button, lust_button, wrath_button, map_back_button,
	]:
		button.disabled = true
	var stage_index := MAPS.find(map)
	if stage_index < 0:
		for i in MAPS.size():
			if MAPS[i]["scene"] == map["scene"]:
				stage_index = i
				break
	RunState.begin_run(maxi(stage_index, 0))
	INTRO_SCRIPT.selected_level_path = String(map["scene"])
	INTRO_SCRIPT.selected_level_name = String(map["name"])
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
