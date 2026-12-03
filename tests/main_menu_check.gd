extends SceneTree

# Godot --headless --path . --script res://tests/main_menu_check.gd

func _initialize() -> void:
	check.call_deferred()


func check() -> void:
	var run_state := root.get_node("RunState")
	var menu: Control = load("res://ui/main_menu.tscn").instantiate()
	root.add_child(menu)
	current_scene = menu
	await process_frame
	await process_frame

	assert(menu.has_node("Background"))
	assert(menu.has_node("UI/Content/MainPanel"))
	assert(menu.start_button != null and menu.start_button.text.ends_with("START RUN"))
	assert(menu.options_button != null and menu.quit_button != null)
	assert(menu.main_panel.visible)
	assert(not menu.run_setup_panel.visible)
	assert(menu.background.texture.resource_path.ends_with("03_cindervault.png"))
	var embers: CPUParticles2D = menu.get_node("MenuEmbers")
	assert(embers.emitting and embers.direction.y < 0.0)
	assert(embers.get_index() > menu.background.get_index())
	assert(embers.get_index() < menu.get_node("UI").get_index())
	if OS.get_cmdline_user_args().has("--capture"):
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://.godot/opening_menu.png")

	menu._open_run_setup()
	await process_frame
	assert(menu.run_setup_panel.visible)
	assert(menu.background.texture.resource_path.ends_with("04_cindervault.png"))
	assert(not menu.main_panel.visible)
	assert(menu.stage_buttons.size() == run_state.STAGE_NAMES.size())
	assert(menu.begin_run_button != null)
	await process_frame
	var screen := Rect2(Vector2.ZERO, root.get_visible_rect().size)
	for i in menu.stage_buttons.size():
		var card: Button = menu.stage_buttons[i]
		assert(card.get_node("MapPreview").texture != null)
		assert(card.get_node("StageTitle").text.contains(run_state.STAGE_NAMES[i]))
		assert(screen.encloses(card.get_global_rect()), "Stage card must fit on screen")
		assert(menu.begin_run_button.get_global_rect().end.y < card.global_position.y)
		card.pressed.emit()
		assert(menu.selected_stage == i)
		assert(card.button_pressed)
		for j in menu.stage_buttons.size():
			assert(menu.stage_buttons[j].button_pressed == (i == j))
	menu._select_stage(0)
	menu.stage_buttons[0].grab_focus()
	await _press_action("ui_right")
	assert(menu.stage_buttons[1].has_focus())
	await _press_action("ui_down")
	assert(menu.stage_buttons[4].has_focus())
	await _press_action("ui_accept")
	assert(menu.selected_stage == 4)
	menu._select_stage(0)
	menu.begin_run_button.grab_focus()
	if OS.get_cmdline_user_args().has("--capture"):
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://.godot/stage_selection.png")
	if menu.dev_tools_button != null:
		menu._toggle_dev_tools()
		await process_frame
		await process_frame
		assert(menu.dev_tools_panel.visible)
		assert(screen.encloses(menu.run_setup_panel.get_global_rect()))
		assert(menu.load_map_button.get_global_rect().end.y < menu.stage_grid.global_position.y)
		if OS.get_cmdline_user_args().has("--capture"):
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("res://.godot/stage_selection_dev.png")
		menu._toggle_dev_tools()

	menu._toggle_mode()
	assert(run_state.testing_mode)
	assert(not menu.stage_grid.visible)
	run_state.begin_run()
	assert(run_state.current_stage_path() == run_state.STAGE_PATHS[1])
	assert(run_state.timed_level_duration(90.0) == 60.0)
	assert(run_state.advance_and_get_next_path() == run_state.STAGE_PATHS[2])
	assert(run_state.advance_and_get_next_path() == run_state.STAGE_PATHS[4])
	assert(run_state.advance_and_get_next_path() == run_state.STAGE_PATHS[6])
	assert(run_state.next_stage_path().is_empty())
	menu._toggle_mode()
	assert(not run_state.testing_mode)

	menu._close_run_setup()
	await process_frame
	assert(menu.main_panel.visible)
	assert(menu.background.texture.resource_path.ends_with("03_cindervault.png"))

	menu._open_options()
	await process_frame
	assert(menu.options_panel.visible)
	menu._close_options()
	await process_frame
	assert(menu.main_panel.visible)

	menu._disable_launch_controls()
	for card in menu.stage_buttons:
		assert(card.disabled)
	menu.queue_free()
	await process_frame
	print("MAIN MENU CHECK PASSED")
	quit()


func _press_action(action: String) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = true
	root.push_input(event)
	await process_frame
	event = InputEventAction.new()
	event.action = action
	event.pressed = false
	root.push_input(event)
	await process_frame
