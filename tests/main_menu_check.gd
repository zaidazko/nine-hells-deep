extends SceneTree

# Godot --headless --path . --script res://tests/main_menu_check.gd

func _initialize() -> void:
	check.call_deferred()


func check() -> void:
	var menu: Control = load("res://ui/main_menu.tscn").instantiate()
	root.add_child(menu)
	current_scene = menu
	await process_frame
	await process_frame

	assert(menu.has_node("Background"))
	assert(menu.has_node("UI/Content/MainPanel"))
	assert(menu.start_button != null and menu.start_button.text == "START RUN")
	assert(menu.options_button != null and menu.quit_button != null)
	assert(menu.main_panel.visible)
	assert(not menu.run_setup_panel.visible)

	menu._open_run_setup()
	await process_frame
	assert(menu.run_setup_panel.visible)
	assert(not menu.main_panel.visible)
	assert(menu.map_selector.item_count == RunState.STAGE_NAMES.size())
	assert(menu.begin_run_button != null)

	menu._toggle_mode()
	assert(RunState.testing_mode)
	menu._toggle_mode()
	assert(not RunState.testing_mode)

	menu._close_run_setup()
	await process_frame
	assert(menu.main_panel.visible)

	menu._open_options()
	await process_frame
	assert(menu.options_panel.visible)
	menu._close_options()
	await process_frame
	assert(menu.main_panel.visible)

	print("MAIN MENU CHECK PASSED")
	quit()
