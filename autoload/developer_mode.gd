extends Node

const ARENA := "res://levels/developer/developer_arena.tscn"
const SHOP := "res://levels/shop/shop_area.tscn"


func open_shop() -> void:
	if not SceneFader.is_fading():
		_change_scene.call_deferred(SHOP)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func _input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	var scene := get_tree().current_scene
	if scene == null or SceneFader.is_fading():
		return
	if RunState.testing_mode:
		var key: Key = event.keycode if event.keycode != KEY_NONE else event.physical_keycode
		var path := ""
		match key:
			KEY_N: path = RunState.STAGE_PATHS[2]
			KEY_M: path = RunState.STAGE_PATHS[4]
			KEY_COMMA: path = RunState.STAGE_PATHS[6]
			KEY_PERIOD: path = RunState.FINAL_VOID_PATH
		if not path.is_empty():
			get_viewport().set_input_as_handled()
			RunState.start_boss_showcase(path)
			return
	var in_arena := scene.scene_file_path == ARENA
	if event.physical_keycode == KEY_0 or event.keycode == KEY_KP_0:
		get_viewport().set_input_as_handled()
		_change_scene.call_deferred("res://ui/main_menu.tscn" if in_arena else ARENA)
	elif in_arena and event.keycode in [KEY_TAB, KEY_ESCAPE]:
		get_viewport().set_input_as_handled()
		scene.toggle_menu()


func _change_scene(path: String) -> void:
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	SceneFader.change_scene(path)
