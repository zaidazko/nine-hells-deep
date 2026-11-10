extends Marker2D

## The shop's way out. Place this marker on the painted door; standing near it and
## pressing E continues the run.

signal exit_requested

const UI_THEME := preload("res://assets/fonts/press_start_2p/menu_theme.tres")

## Press E within this distance of the player's feet to leave.
@export var interaction_radius := 30.0

var player: CharacterBody2D
var prompt: Label


func _ready() -> void:
	var canvas := CanvasLayer.new()
	canvas.layer = 25
	add_child(canvas)
	prompt = Label.new()
	prompt.name = "ExitPrompt"
	prompt.theme = UI_THEME
	prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	prompt.offset_top = -24
	prompt.offset_bottom = -6
	prompt.add_theme_color_override("font_color", Color(0.8, 0.65, 1.0))
	prompt.add_theme_constant_override("outline_size", 4)
	prompt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	prompt.hide()
	canvas.add_child(prompt)


## `destination` completes the prompt, e.g. "Descend to Lust".
func setup(shop_player: CharacterBody2D, destination: String) -> void:
	player = shop_player
	prompt.text = "[E] " + destination


func can_interact() -> bool:
	if not is_instance_valid(player) or player.interaction_locked:
		return false
	var feet := player.get_node("CollisionShape2D") as Node2D
	return global_position.distance_to(feet.global_position) <= interaction_radius


func _process(_delta: float) -> void:
	prompt.visible = can_interact() and not SceneFader.is_fading()


func _unhandled_key_input(event: InputEvent) -> void:
	if not event.is_pressed() or event.is_echo() or SceneFader.is_fading():
		return
	if event.is_action_pressed("interact") and can_interact():
		get_viewport().set_input_as_handled()
		exit_requested.emit()
