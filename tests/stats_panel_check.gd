extends SceneTree

# Godot --headless --path . --script res://tests/stats_panel_check.gd

func _initialize() -> void:
	check.call_deferred()


func check() -> void:
	var map = load("res://levels/limbo/limbo.tscn").instantiate()
	root.add_child(map)
	current_scene = map
	await process_frame
	await process_frame

	var panel: Node = null
	for child in map.get_children():
		if child.is_in_group("stats_panel"):
			panel = child
			break
	assert(panel != null)
	assert(not panel.is_open())

	var leveling = null
	for child in map.get_children():
		if child.get_script() != null and String(child.get_script().resource_path).ends_with("leveling.gd"):
			leveling = child
			break
	assert(leveling != null)
	leveling.grant("strength")
	leveling.grant("quickHands")
	leveling.grant("freeze")

	panel._open_panel()
	assert(panel.is_open())
	assert(paused)
	assert(panel._stat_value_labels.damage.text.begins_with("x"))
	assert(panel._ability_list.get_child_count() >= 4) # empty label + 3 abilities

	panel.close_if_open()
	assert(not panel.is_open())
	assert(not paused)

	print("STATS PANEL CHECKS PASSED")
	quit()
