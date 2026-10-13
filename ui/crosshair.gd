extends CanvasLayer

@onready var crosshair: TextureRect = $Crosshair


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN


func _exit_tree() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_WM_WINDOW_FOCUS_OUT:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		NOTIFICATION_WM_WINDOW_FOCUS_IN:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if get_tree().paused else Input.MOUSE_MODE_HIDDEN


func _process(_delta: float) -> void:
	crosshair.visible = not get_tree().paused
	crosshair.position = get_viewport().get_mouse_position() - crosshair.size * 0.5
