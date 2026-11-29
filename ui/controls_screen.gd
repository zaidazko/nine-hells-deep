extends Control
# For the beginning "How to play" screen


# The level to load when the player is ready
const GAME_SCENE := "res://levels/lust/lust.tscn"

# Becomes true once we've started loading the game, so extra key presses
# in the same moment don't try to switch scenes a second time.
var _starting := false


func _ready() -> void:
	preload("res://ui/menu_frame.gd").apply($Center/Content, Vector2(18, 16))
	UiFonts.register_themed_root(self)


# Godot calls _input() automatically for every input event
# key presses, key releases, mouse clicks, mouse movement, and so on
func _input(event: InputEvent) -> void:
	if _starting:
		return

	# A key was pushed down (echo = the key being held and auto-repeating, so skip those)
	var key_pressed: bool = event is InputEventKey and event.is_pressed() and not event.is_echo()
	
	# A mouse button was clicked
	var mouse_clicked: bool = event is InputEventMouseButton and event.is_pressed()

	# Mouse MOVEMENT is also an input event, so we only react to presses and clicks
	if key_pressed or mouse_clicked:
		_starting = true
		# Swap this whole scene out for the game level
		get_tree().change_scene_to_file(GAME_SCENE)
