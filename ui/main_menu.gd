extends Control

const INTRO_SCENE := "res://ui/intro_cutscene.tscn"
const INTRO_SCRIPT := preload("res://ui/intro_cutscene.gd")
const SETTINGS_PATH := "user://settings.cfg"
const AUDIO_SECTION := "audio"

@onready var main_panel: VBoxContainer = $Center/Content/MainPanel
@onready var options_panel: VBoxContainer = $Center/Content/OptionsPanel
@onready var start_button: Button = $Center/Content/MainPanel/StartButton
@onready var mode_button: Button = $Center/Content/MainPanel/ModeButton
@onready var map_selector: OptionButton = $Center/Content/MainPanel/MapSelector
@onready var load_map_button: Button = $Center/Content/MainPanel/LoadMapButton
@onready var options_button: Button = $Center/Content/MainPanel/OptionsButton
@onready var quit_button: Button = $Center/Content/MainPanel/QuitButton
@onready var music_slider: HSlider = $Center/Content/OptionsPanel/MusicSlider
@onready var sfx_slider: HSlider = $Center/Content/OptionsPanel/SfxSlider
@onready var back_button: Button = $Center/Content/OptionsPanel/BackButton


func _ready() -> void:
	preload("res://ui/menu_frame.gd").apply($Center/Content, Vector2(18, 16))
	music.playTrack("main", 1.0)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

	_load_volumes()
	music_slider.value_changed.connect(_set_bus_volume.bind("music"))
	sfx_slider.value_changed.connect(_set_bus_volume.bind("sfx"))

	start_button.pressed.connect(_start_game)
	mode_button.pressed.connect(_toggle_mode)
	load_map_button.pressed.connect(_load_selected_map)
	options_button.pressed.connect(_open_options)
	quit_button.pressed.connect(get_tree().quit)
	back_button.pressed.connect(_close_options)

	_populate_map_selector()
	_refresh_mode_button()

	# Hovering moves keyboard focus too, so only one entry is ever highlighted.
	for control: Control in [
		start_button, mode_button, map_selector, load_map_button, options_button, quit_button,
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


func _toggle_mode() -> void:
	RunState.testing_mode = not RunState.testing_mode
	_refresh_mode_button()


func _refresh_mode_button() -> void:
	mode_button.text = "MODE: TESTING" if RunState.testing_mode else "MODE: NORMAL"


func _populate_map_selector() -> void:
	map_selector.clear()
	for index in RunState.STAGE_NAMES.size():
		map_selector.add_item(RunState.STAGE_NAMES[index], index)
	map_selector.select(clampi(RunState.stage_index, 0, RunState.STAGE_NAMES.size() - 1))


func _start_game() -> void:
	_disable_main_buttons()
	RunState.begin_run(0)
	INTRO_SCRIPT.selected_level_path = RunState.STAGE_PATHS[0]
	INTRO_SCRIPT.selected_level_name = RunState.STAGE_NAMES[0]
	SceneFader.change_scene(INTRO_SCENE)


func _load_selected_map() -> void:
	var index := map_selector.get_selected_id()
	if index < 0 or index >= RunState.STAGE_PATHS.size():
		return
	_disable_main_buttons()
	RunState.begin_run(index)
	SceneFader.change_scene(RunState.STAGE_PATHS[index])


func _disable_main_buttons() -> void:
	for button: Button in [start_button, mode_button, load_map_button, options_button, quit_button]:
		button.disabled = true
	map_selector.disabled = true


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
