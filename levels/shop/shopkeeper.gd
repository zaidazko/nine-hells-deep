extends Node2D

const UI_THEME := preload("res://assets/fonts/press_start_2p/menu_theme.tres")
const SHOP_MENU := preload("res://levels/shop/shop_menu.gd")
## A retired reaper, now in retail. One line per chat, never the same twice in a row.
const QUIPS := [
	"I used to be a grim reaper. Now I'm a grim retailer.",
	"My prices are to die for. Please don't.",
	"No refunds. All sales are final. Like me.",
	"Spend it all. You can't take it with you. I checked.",
	"I don't do discounts. I'm a scythe-ntist, not a saint.",
]

## Press E within this distance of the player's feet to talk.
@export var interaction_radius := 56.0

var player: CharacterBody2D
var prompt: Label
var dialog: Control
var speech: Label
var open_shop_button: Button
var talk_button: Button
var shop_menu: CanvasLayer
var _last_quip := -1


func _ready() -> void:
	_build_ui()


## Without an inventory the dialog still works, but "Open shop" stays disabled.
func setup(shop_player: CharacterBody2D, inventory = null) -> void:
	player = shop_player
	if inventory == null:
		open_shop_button.disabled = true
		return
	shop_menu = SHOP_MENU.new()
	shop_menu.name = "ShopMenu"
	add_child(shop_menu)
	shop_menu.bind_inventory(inventory)
	shop_menu.closed.connect(_on_shop_closed)


func is_shop_open() -> bool:
	return shop_menu != null and shop_menu.is_open()


func can_interact() -> bool:
	if not is_instance_valid(player):
		return false
	# Measure from the player's actual feet; this scene offsets its sprite/body.
	var feet := player.get_node("CollisionShape2D") as Node2D
	return global_position.distance_to(feet.global_position) <= interaction_radius


func _process(_delta: float) -> void:
	var nearby := can_interact()
	if dialog.visible and not nearby:
		close_dialog()
	prompt.visible = nearby and not dialog.visible and not is_shop_open() \
		and not player.interaction_locked


func _unhandled_key_input(event: InputEvent) -> void:
	# The open shop menu handles its own keys.
	if not event.is_pressed() or event.is_echo() or SceneFader.is_fading() or is_shop_open():
		return
	if dialog.visible and (event.is_action_pressed("ui_cancel") or event.is_action_pressed("interact")):
		close_dialog()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("interact") and can_interact() and not player.interaction_locked:
		open_dialog()
		get_viewport().set_input_as_handled()


func open_dialog() -> void:
	if dialog.visible or not can_interact():
		return
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	player.set_interaction_locked(true)
	speech.hide()
	dialog.show()
	prompt.hide()
	if open_shop_button.disabled:
		talk_button.grab_focus()
	else:
		open_shop_button.grab_focus()


func close_dialog() -> void:
	if not dialog.visible:
		return
	dialog.hide()
	if is_instance_valid(player):
		player.set_interaction_locked(false)
	get_viewport().gui_release_focus()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func open_shop() -> void:
	if shop_menu == null or not dialog.visible:
		return
	# The player stays locked while browsing; the menu returns control when it closes.
	dialog.hide()
	get_viewport().gui_release_focus()
	shop_menu.open()


func talk() -> void:
	var pick := randi() % QUIPS.size()
	if pick == _last_quip:
		pick = (pick + 1) % QUIPS.size()
	_last_quip = pick
	speech.text = "\"%s\"" % QUIPS[pick]
	speech.show()


func _on_shop_closed() -> void:
	if is_instance_valid(player):
		player.set_interaction_locked(false)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _build_ui() -> void:
	var canvas := CanvasLayer.new()
	canvas.layer = 25
	add_child(canvas)
	var ui := Control.new()
	ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(ui)
	ui.theme = UI_THEME
	prompt = Label.new()
	prompt.text = "[E] Talk to shopkeeper"
	prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	prompt.offset_top = -24
	prompt.offset_bottom = -6
	prompt.add_theme_color_override("font_color", Color(1.0, 0.85, 0.55))
	prompt.add_theme_constant_override("outline_size", 4)
	prompt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	prompt.hide()
	ui.add_child(prompt)
	dialog = Control.new()
	dialog.name = "InteractionMenu"
	dialog.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui.add_child(dialog)
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.65)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dialog.add_child(shade)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dialog.add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(220, 0)
	var style := StyleBoxFlat.new()
	style.bg_color = Color("201b29")
	style.border_color = Color("a88b54")
	style.set_border_width_all(1)
	style.content_margin_left = 14
	style.content_margin_right = 14
	style.content_margin_top = 12
	style.content_margin_bottom = 12
	panel.add_theme_stylebox_override("panel", style)
	center.add_child(panel)
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 8)
	panel.add_child(rows)
	var title := Label.new()
	title.text = "SHOPKEEPER"
	title.add_theme_font_size_override("font_size", 16)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_color_override("font_color", Color("e2c895"))
	rows.add_child(title)
	speech = Label.new()
	speech.name = "Speech"
	speech.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	speech.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	speech.custom_minimum_size.x = 192
	speech.add_theme_color_override("font_color", Color("c9b8e8"))
	speech.hide()
	rows.add_child(speech)
	open_shop_button = _choice(rows, "Open shop")
	open_shop_button.pressed.connect(open_shop)
	talk_button = _choice(rows, "Talk to shop keeper")
	talk_button.pressed.connect(talk)
	var close_hint := Label.new()
	close_hint.text = "E / Esc to close"
	close_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rows.add_child(close_hint)
	dialog.hide()


func _choice(parent: Node, text: String) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size.y = 26
	button.mouse_entered.connect(button.grab_focus)
	parent.add_child(button)
	return button
