extends CanvasLayer

const MAIN_MENU_SCENE := "res://ui/main_menu.tscn"
const SETTINGS_PATH := "user://settings.cfg"
const AUDIO_SECTION := "audio"
## Pause keeps the current track audible without competing with the menu.
const MUSIC_DUCK_LINEAR := 0.18

@onready var main_panel: VBoxContainer = $Center/Content/MainPanel
@onready var options_panel: VBoxContainer = $Center/Content/OptionsPanel
@onready var resume_button: Button = $Center/Content/MainPanel/ResumeButton
@onready var restart_button: Button = $Center/Content/MainPanel/RestartButton
@onready var options_button: Button = $Center/Content/MainPanel/OptionsButton
@onready var main_menu_button: Button = $Center/Content/MainPanel/MainMenuButton
@onready var music_slider: HSlider = $Center/Content/OptionsPanel/MusicSlider
@onready var sfx_slider: HSlider = $Center/Content/OptionsPanel/SfxSlider
@onready var projectile_opacity_slider: HSlider = $Center/Content/OptionsPanel/ProjectileOpacitySlider
@onready var font_selector: OptionButton = $Center/Content/OptionsPanel/FontSelector
@onready var god_mode_button: Button = $Center/Content/OptionsPanel/GodModeButton
@onready var back_button: Button = $Center/Content/OptionsPanel/BackButton

var _previous_mouse_mode := Input.MOUSE_MODE_HIDDEN
var _transitioning := false


func _ready() -> void:
	preload("res://ui/menu_frame.gd").apply($Center/Content, Vector2(18, 16))
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("pause_menu")
	UiFonts.register_themed_root($Center)
	UiFonts.font_changed.connect(_on_ui_font_changed)
	_populate_font_selector()
	_load_volumes()
	_refresh_god_mode_button()
	music_slider.value_changed.connect(_set_bus_volume.bind("music"))
	sfx_slider.value_changed.connect(_set_bus_volume.bind("sfx"))
	projectile_opacity_slider.value_changed.connect(_set_projectile_opacity)
	font_selector.item_selected.connect(_on_font_selected)

	resume_button.pressed.connect(_resume_game)
	restart_button.pressed.connect(_restart_game)
	options_button.pressed.connect(_open_options)
	main_menu_button.pressed.connect(_return_to_main_menu)
	god_mode_button.pressed.connect(_toggle_god_mode)
	back_button.pressed.connect(_close_options)

	for control: Control in [
		resume_button, restart_button, options_button, main_menu_button,
		music_slider, sfx_slider, projectile_opacity_slider, font_selector, god_mode_button, back_button,
	]:
		control.mouse_entered.connect(control.grab_focus)


func _populate_font_selector() -> void:
	font_selector.clear()
	for name in UiFonts.option_names():
		font_selector.add_item(name)
	font_selector.select(UiFonts.selected_index())


func _on_font_selected(index: int) -> void:
	UiFonts.select_by_index(index)


func _on_ui_font_changed(_font: Font) -> void:
	if font_selector.selected != UiFonts.selected_index():
		font_selector.select(UiFonts.selected_index())


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("ui_cancel") or _transitioning:
		return

	var stats := get_tree().get_first_node_in_group("stats_panel")
	if stats != null and stats.has_method("close_if_open") and stats.close_if_open():
		get_viewport().set_input_as_handled()
		return

	if visible:
		if options_panel.visible:
			_close_options()
		else:
			_resume_game()
	elif not get_tree().paused:
		_pause_game()
	else:
		return

	get_viewport().set_input_as_handled()


func _pause_game() -> void:
	_previous_mouse_mode = Input.mouse_mode
	main_panel.show()
	options_panel.hide()
	visible = true
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_set_bus_volume(music_slider.value, "music")
	resume_button.grab_focus()


func _resume_game() -> void:
	_save_volumes()
	visible = false
	get_tree().paused = false
	_set_bus_volume(music_slider.value, "music")
	Input.mouse_mode = _previous_mouse_mode


func _open_options() -> void:
	_refresh_god_mode_button()
	main_panel.hide()
	options_panel.show()
	music_slider.grab_focus()


func _close_options() -> void:
	_save_volumes()
	options_panel.hide()
	main_panel.show()
	options_button.grab_focus()


func _toggle_god_mode() -> void:
	RunState.set_god_mode(not RunState.god_mode)
	_refresh_god_mode_button()


func _refresh_god_mode_button() -> void:
	god_mode_button.text = "GOD MODE: ON" if RunState.god_mode else "GOD MODE: OFF"


func _restart_game() -> void:
	var scene_path := get_tree().current_scene.scene_file_path
	if scene_path.is_empty():
		push_error("PauseMenu: current scene has no file path")
		return
	RunState.begin_run(RunState.stage_index)
	_prepare_scene_change()
	SceneFader.change_scene(scene_path)


func _return_to_main_menu() -> void:
	RunState.clear()
	_prepare_scene_change()
	SceneFader.change_scene(MAIN_MENU_SCENE)


func _prepare_scene_change() -> void:
	_transitioning = true
	_save_volumes()
	visible = false
	get_tree().paused = false
	_set_bus_volume(music_slider.value, "music")
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	for button: Button in [resume_button, restart_button, options_button, main_menu_button, back_button]:
		button.disabled = true


func _set_bus_volume(value: float, bus_name: String) -> void:
	var bus := AudioServer.get_bus_index(bus_name)
	if bus == -1:
		return
	var output := value
	if bus_name == "music" and visible:
		output *= MUSIC_DUCK_LINEAR
	AudioServer.set_bus_volume_db(bus, linear_to_db(output))
	AudioServer.set_bus_mute(bus, output <= 0.0)


func _set_projectile_opacity(value: float) -> void:
	RunState.set_player_projectile_opacity(value)


func _load_volumes() -> void:
	var config := ConfigFile.new()
	config.load(SETTINGS_PATH)
	music_slider.value = config.get_value(AUDIO_SECTION, "music", 1.0)
	sfx_slider.value = config.get_value(AUDIO_SECTION, "sfx", 1.0)
	projectile_opacity_slider.value = float(config.get_value(
		RunState.GRAPHICS_SECTION, "player_projectile_opacity", 1.0
	))
	_set_bus_volume(music_slider.value, "music")
	_set_bus_volume(sfx_slider.value, "sfx")
	_set_projectile_opacity(projectile_opacity_slider.value)


func _save_volumes() -> void:
	var config := ConfigFile.new()
	config.load(SETTINGS_PATH)
	config.set_value(AUDIO_SECTION, "music", music_slider.value)
	config.set_value(AUDIO_SECTION, "sfx", sfx_slider.value)
	config.set_value(
		RunState.GRAPHICS_SECTION,
		"player_projectile_opacity",
		projectile_opacity_slider.value
	)
	config.save(SETTINGS_PATH)
	RunState.player_projectile_opacity = clampf(projectile_opacity_slider.value, 0.0, 1.0)
