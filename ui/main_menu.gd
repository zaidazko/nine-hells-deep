extends Control

const INTRO_SCENE := "res://ui/intro_cutscene.tscn"
const INTRO_SCRIPT := preload("res://ui/intro_cutscene.gd")
const STONE := preload("res://ui/menu_stone_button.gd")
const SETTINGS_PATH := "user://settings.cfg"
const AUDIO_SECTION := "audio"
const MAIN_BACKGROUND := preload("res://assets/ui/stage_previews/03_cindervault.png")
const STAGE_BACKGROUND := preload("res://assets/ui/stage_previews/04_cindervault.png")
const MENU_EMBERS := preload("res://ui/menu_embers.gd")

var background: TextureRect
var background_shade: ColorRect
var main_panel: VBoxContainer
var options_panel: VBoxContainer
var run_setup_panel: VBoxContainer
var start_button: Button
var options_button: Button
var quit_button: Button
var mode_button: Button
var stage_grid: GridContainer
var stage_buttons: Array[Button] = []
var selected_stage := 0
var selection_label: Label
var begin_run_button: Button
var setup_back_button: Button
var load_map_button: Button
var dev_tools_button: Button
var dev_tools_panel: VBoxContainer
var music_slider: HSlider
var sfx_slider: HSlider
var projectile_opacity_slider: HSlider
var font_selector: OptionButton
var god_mode_button: Button
var options_back_button: Button
var _launching := false


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_build_ui()
	music.playTrack("main", 1.0)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

	UiFonts.register_themed_root(self)
	UiFonts.font_changed.connect(_on_ui_font_changed)
	_refresh_stage_card_layout()
	_populate_font_selector()
	_select_stage(clampi(RunState.stage_index, 0, RunState.STAGE_NAMES.size() - 1))
	_refresh_mode_button()
	_refresh_god_mode_button()
	_load_volumes()

	music_slider.value_changed.connect(_set_bus_volume.bind("music"))
	sfx_slider.value_changed.connect(_set_bus_volume.bind("sfx"))
	projectile_opacity_slider.value_changed.connect(_set_projectile_opacity)
	font_selector.item_selected.connect(_on_font_selected)
	start_button.pressed.connect(_open_run_setup)
	options_button.pressed.connect(_open_options)
	quit_button.pressed.connect(get_tree().quit)
	god_mode_button.pressed.connect(_toggle_god_mode)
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
	background = TextureRect.new()
	background.name = "Background"
	background.texture = MAIN_BACKGROUND
	background.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	background.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	background.set_anchors_preset(Control.PRESET_FULL_RECT)
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(background)

	background_shade = ColorRect.new()
	background_shade.name = "BackgroundShade"
	background_shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	background_shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(background_shade)

	var embers := MENU_EMBERS.new()
	embers.name = "MenuEmbers"
	add_child(embers)

	var center := CenterContainer.new()
	center.name = "UI"
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)

	var column := VBoxContainer.new()
	column.name = "Content"
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_theme_constant_override("separation", 6)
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
	title.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.6))
	title.add_theme_constant_override("shadow_offset_x", 3)
	title.add_theme_constant_override("shadow_offset_y", 4)
	title.add_theme_constant_override("shadow_outline_size", 2)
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
	_add_label(options_panel, "SHOT OPACITY")
	projectile_opacity_slider = _add_slider(options_panel)
	_add_label(options_panel, "UI FONT")
	font_selector = OptionButton.new()
	font_selector.custom_minimum_size = Vector2(140, 22)
	options_panel.add_child(font_selector)
	god_mode_button = Button.new()
	god_mode_button.name = "GodModeButton"
	god_mode_button.text = "GOD MODE: OFF"
	STONE.style_secondary(god_mode_button)
	options_panel.add_child(STONE.wrap_framed(god_mode_button))
	options_back_button = Button.new()
	options_back_button.text = "BACK"
	STONE.style_secondary(options_back_button)
	options_panel.add_child(STONE.wrap_framed(options_back_button))

	run_setup_panel = VBoxContainer.new()
	run_setup_panel.name = "RunSetupPanel"
	run_setup_panel.visible = false
	run_setup_panel.add_theme_constant_override("separation", 4)
	run_setup_panel.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_child(run_setup_panel)

	var toolbar := HBoxContainer.new()
	toolbar.name = "RunControls"
	toolbar.add_theme_constant_override("separation", 6)
	run_setup_panel.add_child(toolbar)
	setup_back_button = _add_setup_button(toolbar, "BACK", 52)
	mode_button = _add_setup_button(toolbar, "MODE: NORMAL", 120)
	if OS.is_debug_build():
		dev_tools_button = _add_setup_button(toolbar, "DEV TOOLS", 96)
	begin_run_button = _add_setup_button(toolbar, "BEGIN RUN", 106, true)

	dev_tools_panel = VBoxContainer.new()
	dev_tools_panel.name = "DeveloperControls"
	dev_tools_panel.visible = false
	run_setup_panel.add_child(dev_tools_panel)
	load_map_button = _add_setup_button(dev_tools_panel, "LOAD SELECTED MAP", 0)

	selection_label = _add_label(run_setup_panel, "CHOOSE YOUR STARTING STAGE")
	selection_label.add_theme_font_size_override("font_size", 8)
	stage_grid = GridContainer.new()
	stage_grid.name = "StageGrid"
	stage_grid.columns = 3
	stage_grid.add_theme_constant_override("h_separation", 6)
	stage_grid.add_theme_constant_override("v_separation", 6)
	run_setup_panel.add_child(stage_grid)
	_build_stage_cards()


func _add_setup_button(parent: Container, text: String, width: float, primary := false) -> Button:
	var button := Button.new()
	button.text = text
	STONE.style_setup(button, primary)
	button.custom_minimum_size = Vector2(width, 22)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(button)
	return button


func _build_stage_cards() -> void:
	var group := ButtonGroup.new()
	for index in RunState.STAGE_NAMES.size():
		var card := Button.new()
		card.name = RunState.STAGE_NAMES[index].capitalize().replace(" ", "") + "Card"
		card.custom_minimum_size = Vector2(132, 46)
		card.toggle_mode = true
		card.button_group = group
		card.tooltip_text = "Start in " + RunState.STAGE_NAMES[index].capitalize()
		card.add_theme_stylebox_override("normal", _card_box(Color("21171d"), Color("60424c")))
		card.add_theme_stylebox_override("hover", _card_box(Color("392029"), Color("d8878b")))
		card.add_theme_stylebox_override("pressed", _card_box(Color("51222c"), Color("f0ba83"), 2))
		card.add_theme_stylebox_override("hover_pressed", _card_box(Color("612b36"), Color("ffd6a1"), 2))
		var focus := _card_box(Color.TRANSPARENT, Color("fff0dc"))
		focus.draw_center = false
		card.add_theme_stylebox_override("focus", focus)
		stage_grid.add_child(card)
		var title := Label.new()
		title.name = "StageTitle"
		title.text = "%02d %s" % [index + 1, RunState.STAGE_NAMES[index]]
		title.position = Vector2(5, 3)
		title.size = Vector2(122, 10)
		title.add_theme_font_size_override("font_size", 8)
		title.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(title)
		var preview := TextureRect.new()
		preview.name = "MapPreview"
		preview.texture = load("res://assets/ui/stage_previews/%s.png" % RunState.STAGE_NAMES[index].to_lower())
		preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		preview.position = Vector2(4, 14)
		preview.size = Vector2(124, 28)
		preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(preview)
		card.pressed.connect(_select_stage.bind(index))
		stage_buttons.append(card)


func _card_box(fill: Color, border: Color, width := 1) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = border
	box.set_border_width_all(width)
	return box


func _select_stage(index: int) -> void:
	selected_stage = index
	for i in stage_buttons.size():
		stage_buttons[i].set_pressed_no_signal(i == index)
		var title: Label = stage_buttons[i].get_node("StageTitle")
		title.add_theme_color_override("font_color", Color("ffd6a1") if i == index else Color("d8c8c5"))
	selection_label.text = "STARTING STAGE: " + RunState.STAGE_NAMES[index]


func _wire_stage_focus() -> void:
	var controls: Array[Button] = [setup_back_button, mode_button]
	if dev_tools_button != null and dev_tools_button.visible:
		controls.append(dev_tools_button)
	controls.append(begin_run_button)
	for i in controls.size():
		controls[i].focus_neighbor_left = controls[i].get_path_to(controls[(i - 1 + controls.size()) % controls.size()])
		controls[i].focus_neighbor_right = controls[i].get_path_to(controls[(i + 1) % controls.size()])
		controls[i].focus_neighbor_bottom = controls[i].get_path_to(begin_run_button if RunState.testing_mode else stage_buttons[0])
		controls[i].focus_neighbor_top = controls[i].get_path_to(begin_run_button if RunState.testing_mode else stage_buttons[6])
	for i in stage_buttons.size():
		var card := stage_buttons[i]
		var row_start := (i / 3) * 3
		card.focus_neighbor_left = card.get_path_to(stage_buttons[row_start + (i + 2) % 3])
		card.focus_neighbor_right = card.get_path_to(stage_buttons[row_start + (i + 1) % 3])
		card.focus_neighbor_top = card.get_path_to(stage_buttons[i - 3] if i >= 3 else begin_run_button)
		card.focus_neighbor_bottom = card.get_path_to(stage_buttons[i + 3] if i < 6 else begin_run_button)
		card.focus_next = card.get_path_to(stage_buttons[i + 1] if i < 8 else begin_run_button)
		card.focus_previous = card.get_path_to(stage_buttons[i - 1] if i > 0 else begin_run_button)
	load_map_button.focus_neighbor_bottom = load_map_button.get_path_to(stage_buttons[0])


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
		music_slider, sfx_slider, projectile_opacity_slider, font_selector, god_mode_button, options_back_button,
		mode_button, begin_run_button, setup_back_button, load_map_button,
	]
	list.append_array(stage_buttons)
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
	background.texture = STAGE_BACKGROUND if panel == run_setup_panel else MAIN_BACKGROUND
	background_shade.color = Color(0.02, 0.005, 0.01, 0.3 if panel == run_setup_panel else 0.12)
	$UI/Content.add_theme_constant_override("separation", 30 if panel == main_panel else 12)


func _open_run_setup() -> void:
	_show_panel(run_setup_panel)
	begin_run_button.grab_focus()


func _close_run_setup() -> void:
	_show_panel(main_panel)
	start_button.grab_focus()


func _open_options() -> void:
	_refresh_god_mode_button()
	_show_panel(options_panel)
	music_slider.grab_focus()


func _close_options() -> void:
	_save_volumes()
	_show_panel(main_panel)
	options_button.grab_focus()


func _toggle_god_mode() -> void:
	RunState.set_god_mode(not RunState.god_mode)
	_refresh_god_mode_button()


func _refresh_god_mode_button() -> void:
	if god_mode_button == null:
		return
	god_mode_button.text = "GOD MODE: ON" if RunState.god_mode else "GOD MODE: OFF"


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
	mode_button.text = label
	stage_grid.visible = not RunState.testing_mode
	if dev_tools_button != null:
		dev_tools_button.visible = not RunState.testing_mode
	if RunState.testing_mode:
		dev_tools_panel.hide()
		var route := PackedStringArray()
		for index in RunState.TESTING_STAGES:
			route.append(RunState.STAGE_NAMES[index])
		route.append("SHOPKEEPER")
		selection_label.text = " > ".join(route)
		selection_label.text += "\nBoss shortcuts   [N] Gluttony   [M] Wrath\n[,] Violence   [.] Shopkeeper"
	else:
		_select_stage(selected_stage)
	_wire_stage_focus()


func _populate_font_selector() -> void:
	font_selector.clear()
	for name in UiFonts.option_names():
		font_selector.add_item(name)
	font_selector.select(UiFonts.selected_index())


func _on_font_selected(index: int) -> void:
	UiFonts.select_by_index(index)


func _on_ui_font_changed(_font: Font) -> void:
	_refresh_stage_card_layout()
	if font_selector.selected != UiFonts.selected_index():
		font_selector.select(UiFonts.selected_index())


func _refresh_stage_card_layout() -> void:
	# Native faces have different line heights. Keep previews below their titles
	# without resizing the cards or changing the three-column stage layout.
	for card in stage_buttons:
		var title: Label = card.get_node("StageTitle")
		var preview: TextureRect = card.get_node("MapPreview")
		var title_height := ceili(title.get_theme_font("font").get_height(title.get_theme_font_size("font_size")))
		title.size.y = title_height
		preview.position.y = maxi(14, int(title.position.y) + title_height + 1)
		preview.size.y = 42 - preview.position.y


func _begin_run() -> void:
	if _launching:
		return
	var index := RunState.TESTING_STAGES[0] if RunState.testing_mode else selected_stage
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
	var index := selected_stage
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
	for card in stage_buttons:
		card.disabled = true
	if dev_tools_button != null:
		dev_tools_button.disabled = true


func _set_bus_volume(value: float, bus_name: String) -> void:
	var bus := AudioServer.get_bus_index(bus_name)
	if bus == -1:
		return
	AudioServer.set_bus_volume_db(bus, linear_to_db(value))
	AudioServer.set_bus_mute(bus, value <= 0.0)


func _set_projectile_opacity(value: float) -> void:
	RunState.set_player_projectile_opacity(value)


func _load_volumes() -> void:
	var config := ConfigFile.new()
	config.load(SETTINGS_PATH)
	music_slider.value = float(config.get_value(AUDIO_SECTION, "music", 1.0))
	sfx_slider.value = float(config.get_value(AUDIO_SECTION, "sfx", 1.0))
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
