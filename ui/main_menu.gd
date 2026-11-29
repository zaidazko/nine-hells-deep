extends Control

const INTRO_SCENE := "res://ui/intro_cutscene.tscn"
const INTRO_SCRIPT := preload("res://ui/intro_cutscene.gd")
const STONE := preload("res://ui/menu_stone_button.gd")
const SETTINGS_PATH := "user://settings.cfg"
const AUDIO_SECTION := "audio"
const BG_COLOR := Color(0.18, 0.04, 0.06, 1)

var main_panel: VBoxContainer
var options_panel: VBoxContainer
var run_setup_panel: VBoxContainer
var start_button: Button
var options_button: Button
var quit_button: Button
var mode_button: Button
var map_selector: OptionButton
var begin_run_button: Button
var setup_back_button: Button
var load_map_button: Button
var dev_tools_button: Button
var dev_tools_panel: VBoxContainer
var music_slider: HSlider
var sfx_slider: HSlider
var font_selector: OptionButton
var options_back_button: Button
var _launching := false


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_build_ui()
	music.playTrack("main", 1.0)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

	UiFonts.register_themed_root(self)
	UiFonts.font_changed.connect(_on_ui_font_changed)
	_populate_font_selector()
	_populate_map_selector()
	_refresh_mode_button()
	_load_volumes()

	music_slider.value_changed.connect(_set_bus_volume.bind("music"))
	sfx_slider.value_changed.connect(_set_bus_volume.bind("sfx"))
	font_selector.item_selected.connect(_on_font_selected)
	start_button.pressed.connect(_open_run_setup)
	options_button.pressed.connect(_open_options)
	quit_button.pressed.connect(get_tree().quit)
	options_back_button.pressed.connect(_close_options)
	mode_button.pressed.connect(_toggle_mode)
	begin_run_button.pressed.connect(_begin_run)
	setup_back_button.pressed.connect(_close_run_setup)
	load_map_button.pressed.connect(_load_selected_map)
	if dev_tools_button != null:
		dev_tools_button.pressed.connect(_toggle_dev_tools)

	for control: Control in _focusable_controls():
		control.mouse_entered.connect(control.grab_focus)
	_wire_vertical_focus([start_button, options_button, quit_button])
	_wire_vertical_focus([begin_run_button, mode_button, setup_back_button])

	_show_panel(main_panel)
	start_button.grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("ui_cancel") or _launching:
		return
	if options_panel.visible:
		_close_options()
		get_viewport().set_input_as_handled()
	elif run_setup_panel.visible:
		_close_run_setup()
		get_viewport().set_input_as_handled()


func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.name = "Background"
	bg.color = BG_COLOR
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)

	var center := CenterContainer.new()
	center.name = "UI"
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)

	var column := VBoxContainer.new()
	column.name = "Content"
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_theme_constant_override("separation", 14)
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	center.add_child(column)

	var title := Label.new()
	title.name = "Title"
	title.text = "NINE HELLS DEEP"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 16)
	title.add_theme_color_override("font_color", Color(0.86, 0.08, 0.24))
	title.add_theme_color_override("font_outline_color", Color(0.12, 0.0, 0.03))
	title.add_theme_constant_override("outline_size", 4)
	column.add_child(title)

	main_panel = VBoxContainer.new()
	main_panel.name = "MainPanel"
	main_panel.add_theme_constant_override("separation", 8)
	main_panel.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_child(main_panel)

	start_button = Button.new()
	start_button.name = "StartRunButton"
	start_button.text = "START RUN"
	STONE.style_start(start_button)
	main_panel.add_child(STONE.wrap_framed(start_button))

	options_button = Button.new()
	options_button.name = "OptionsButton"
	options_button.text = "OPTIONS"
	STONE.style_secondary(options_button)
	main_panel.add_child(STONE.wrap_framed(options_button))

	quit_button = Button.new()
	quit_button.name = "QuitButton"
	quit_button.text = "QUIT"
	STONE.style_secondary(quit_button)
	main_panel.add_child(STONE.wrap_framed(quit_button))

	options_panel = VBoxContainer.new()
	options_panel.name = "OptionsPanel"
	options_panel.visible = false
	options_panel.add_theme_constant_override("separation", 8)
	options_panel.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_child(options_panel)
	_add_label(options_panel, "MUSIC")
	music_slider = _add_slider(options_panel)
	_add_label(options_panel, "SFX")
	sfx_slider = _add_slider(options_panel)
	_add_label(options_panel, "UI FONT")
	font_selector = OptionButton.new()
	font_selector.custom_minimum_size = Vector2(140, 22)
	options_panel.add_child(font_selector)
	options_back_button = Button.new()
	options_back_button.text = "BACK"
	STONE.style_secondary(options_back_button)
	options_panel.add_child(STONE.wrap_framed(options_back_button))

	run_setup_panel = VBoxContainer.new()
	run_setup_panel.name = "RunSetupPanel"
	run_setup_panel.visible = false
	run_setup_panel.add_theme_constant_override("separation", 8)
	run_setup_panel.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_child(run_setup_panel)

	_add_label(run_setup_panel, "STAGE")
	map_selector = OptionButton.new()
	map_selector.custom_minimum_size = Vector2(140, 22)
	map_selector.alignment = HORIZONTAL_ALIGNMENT_CENTER
	run_setup_panel.add_child(map_selector)

	mode_button = Button.new()
	mode_button.text = "MODE: NORMAL"
	STONE.style_secondary(mode_button)
	run_setup_panel.add_child(STONE.wrap_framed(mode_button))

	begin_run_button = Button.new()
	begin_run_button.text = "BEGIN RUN"
	STONE.style_setup(begin_run_button, true)
	run_setup_panel.add_child(STONE.wrap_framed(begin_run_button))

	setup_back_button = Button.new()
	setup_back_button.text = "BACK"
	STONE.style_secondary(setup_back_button)
	run_setup_panel.add_child(STONE.wrap_framed(setup_back_button))

	if OS.is_debug_build():
		dev_tools_button = Button.new()
		dev_tools_button.text = "DEV TOOLS"
		STONE.style_secondary(dev_tools_button)
		run_setup_panel.add_child(STONE.wrap_framed(dev_tools_button))
		dev_tools_panel = VBoxContainer.new()
		dev_tools_panel.visible = false
		dev_tools_panel.add_theme_constant_override("separation", 6)
		run_setup_panel.add_child(dev_tools_panel)
		load_map_button = Button.new()
		load_map_button.text = "LOAD MAP"
		STONE.style_secondary(load_map_button)
		dev_tools_panel.add_child(STONE.wrap_framed(load_map_button))
	else:
		load_map_button = Button.new()
		load_map_button.visible = false
		run_setup_panel.add_child(load_map_button)


func _add_label(parent: Control, text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_color_override("font_color", Color(0.78, 0.74, 0.72))
	parent.add_child(label)
	return label


func _add_slider(parent: Control) -> HSlider:
	var slider := HSlider.new()
	slider.custom_minimum_size = Vector2(140, 10)
	slider.max_value = 1.0
	slider.step = 0.05
	slider.value = 1.0
	parent.add_child(slider)
	return slider


func _focusable_controls() -> Array[Control]:
	var list: Array[Control] = [
		start_button, options_button, quit_button,
		music_slider, sfx_slider, font_selector, options_back_button,
		map_selector, mode_button, begin_run_button, setup_back_button, load_map_button,
	]
	if dev_tools_button != null:
		list.append(dev_tools_button)
	return list


func _wire_vertical_focus(buttons: Array[Button]) -> void:
	for i in buttons.size():
		var prev: Button = buttons[(i - 1 + buttons.size()) % buttons.size()]
		var next: Button = buttons[(i + 1) % buttons.size()]
		buttons[i].focus_neighbor_top = buttons[i].get_path_to(prev)
		buttons[i].focus_neighbor_bottom = buttons[i].get_path_to(next)
		buttons[i].focus_previous = buttons[i].get_path_to(prev)
		buttons[i].focus_next = buttons[i].get_path_to(next)


func _show_panel(panel: Control) -> void:
	main_panel.visible = panel == main_panel
	options_panel.visible = panel == options_panel
	run_setup_panel.visible = panel == run_setup_panel


func _open_run_setup() -> void:
	_show_panel(run_setup_panel)
	begin_run_button.grab_focus()


func _close_run_setup() -> void:
	_show_panel(main_panel)
	start_button.grab_focus()


func _open_options() -> void:
	_show_panel(options_panel)
	music_slider.grab_focus()


func _close_options() -> void:
	_save_volumes()
	_show_panel(main_panel)
	options_button.grab_focus()


func _toggle_dev_tools() -> void:
	if dev_tools_panel == null:
		return
	dev_tools_panel.visible = not dev_tools_panel.visible
	if dev_tools_panel.visible:
		load_map_button.grab_focus()


func _toggle_mode() -> void:
	RunState.testing_mode = not RunState.testing_mode
	_refresh_mode_button()


func _refresh_mode_button() -> void:
	var label := "MODE: TESTING" if RunState.testing_mode else "MODE: NORMAL"
	mode_button.set_meta("stone_base_text", label)
	mode_button.text = ("+ %s" % label) if mode_button.has_focus() else label


func _populate_map_selector() -> void:
	map_selector.clear()
	for index in RunState.STAGE_NAMES.size():
		map_selector.add_item(RunState.STAGE_NAMES[index], index)
	map_selector.select(clampi(RunState.stage_index, 0, RunState.STAGE_NAMES.size() - 1))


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


func _begin_run() -> void:
	if _launching:
		return
	var index := map_selector.get_selected_id()
	if index < 0 or index >= RunState.STAGE_PATHS.size():
		index = 0
	_disable_launch_controls()
	RunState.begin_run(index)
	if index == 0:
		INTRO_SCRIPT.selected_level_path = RunState.STAGE_PATHS[0]
		INTRO_SCRIPT.selected_level_name = RunState.STAGE_NAMES[0]
		SceneFader.change_scene(INTRO_SCENE)
	else:
		SceneFader.change_scene(RunState.STAGE_PATHS[index])


func _load_selected_map() -> void:
	if _launching:
		return
	var index := map_selector.get_selected_id()
	if index < 0 or index >= RunState.STAGE_PATHS.size():
		return
	_disable_launch_controls()
	RunState.begin_run(index)
	SceneFader.change_scene(RunState.STAGE_PATHS[index])


func _disable_launch_controls() -> void:
	_launching = true
	for button: Button in [start_button, options_button, quit_button, begin_run_button, setup_back_button, mode_button, load_map_button]:
		if button != null:
			button.disabled = true
	map_selector.disabled = true
	if dev_tools_button != null:
		dev_tools_button.disabled = true


func _set_bus_volume(value: float, bus_name: String) -> void:
	var bus := AudioServer.get_bus_index(bus_name)
	if bus == -1:
		return
	AudioServer.set_bus_volume_db(bus, linear_to_db(value))
	AudioServer.set_bus_mute(bus, value <= 0.0)


func _load_volumes() -> void:
	var config := ConfigFile.new()
	config.load(SETTINGS_PATH)
	music_slider.value = float(config.get_value(AUDIO_SECTION, "music", 1.0))
	sfx_slider.value = float(config.get_value(AUDIO_SECTION, "sfx", 1.0))
	_set_bus_volume(music_slider.value, "music")
	_set_bus_volume(sfx_slider.value, "sfx")


func _save_volumes() -> void:
	var config := ConfigFile.new()
	config.load(SETTINGS_PATH)
	config.set_value(AUDIO_SECTION, "music", music_slider.value)
	config.set_value(AUDIO_SECTION, "sfx", sfx_slider.value)
	config.save(SETTINGS_PATH)
