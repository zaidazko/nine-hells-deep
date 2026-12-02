extends Node2D

const UI_THEME := preload("res://levels/shop/interaction_theme.tres")
const SHOP_MENU := preload("res://levels/shop/shop_menu.gd")
const MENU_FRAME := preload("res://ui/menu_frame.gd")
const GREETINGS := [
	"Welcome to my shop",
	"Welcome! People are dying to get in here.",
	"Ah, a living customer. How refreshing.",
	"Come in! I don't bite. That's another department.",
	"Take your time. Actually, that's usually my job.",
	"Well, well... you're early. For shopping, I mean.",
	"Welcome to my humble abode. Business has been dead lately.",
	"Fancy seeing you on this side of existence.",
	"You look familiar. Have I collected you before?",
]
const SECONDS_PER_CHARACTER := 0.035
const FREE_HEAL_RATIO := 0.5
const PAID_HEAL_RATIO := 0.4
const PAID_HEAL_COST := 3
## A retired reaper, now in retail. One line per chat, never the same twice in a row.
const QUIPS := [
	"I used to be a grim reaper. Now I'm a grim retailer.",
	"My prices are to die for. Please don't.",
	"No refunds. All sales are final. Like me.",
	"Spend it all. You can't take it with you. I checked.",
	"I don't do discounts. I'm a scythe-ntist, not a saint.",
	"I tried stand-up comedy once. The audience was dead silent.",
	"I used to be a farmer. Turns out reaping was my calling.",
	"I'd laugh, but I don't have the guts.",
	"My doctor says I need more calcium.",
	"You know what's killing me? These operating costs.",
	"I haven't taken a breath in centuries. Very relaxing.",
	"I'd shake your hand, but I'm a little cold.",
	"People say I'm intimidating. I'm really just skin and bones. Minus the skin.",
	"My love life? Nonexistent. Everyone ghosts me.",
	"I tried retirement. Death benefits were surprisingly disappointing.",
	"Being immortal is exhausting. The taxes never end.",
	"I have a bone to pick with my supplier. Several, actually.",
	"I used to have a heart for business. Misplaced it somewhere.",
	"Between you and me, the afterlife has terrible customer service.",
]

## Press E within this distance of the player's feet to talk.
@export var interaction_radius := 56.0

var player: CharacterBody2D
var prompt: Label
var dialog: Control
var speech: Label
var open_shop_button: Button
var free_heal_button: Button
var paid_heal_button: Button
var talk_button: Button
var shop_menu: CanvasLayer
var _last_quip := -1
var _last_greeting := -1
var _speech_tween: Tween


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
	dialog.show()
	_refresh_heal_labels()
	var pick := randi() % GREETINGS.size()
	if pick == _last_greeting:
		pick = (pick + 1) % GREETINGS.size()
	_last_greeting = pick
	_say(GREETINGS[pick])
	prompt.hide()
	if open_shop_button.disabled:
		talk_button.grab_focus()
	else:
		open_shop_button.grab_focus()


func close_dialog() -> void:
	if not dialog.visible:
		return
	_stop_speech()
	dialog.hide()
	if is_instance_valid(player):
		player.set_interaction_locked(false)
	get_viewport().gui_release_focus()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func open_shop() -> void:
	if shop_menu == null or not dialog.visible:
		return
	# The player stays locked while browsing; the menu returns control when it closes.
	_stop_speech()
	dialog.hide()
	get_viewport().gui_release_focus()
	shop_menu.open()


func talk() -> void:
	if not dialog.visible:
		return
	var pick := randi() % QUIPS.size()
	if pick == _last_quip:
		pick = (pick + 1) % QUIPS.size()
	_last_quip = pick
	_say(QUIPS[pick])


func restore_health_free() -> void:
	if not dialog.visible or not is_instance_valid(player):
		return
	if not RunState.can_use_free_heal():
		_say("Come back when you've conquered %s." % RunState.free_heal_return_stage_name())
		return
	if player.current_health >= player.max_health:
		_say("You're already whole. Don't waste my time.")
		return
	player.restore_health_ratio(FREE_HEAL_RATIO)
	RunState.mark_free_heal_used()
	_refresh_heal_labels()
	_say("A gift from the grave. Don't squander it.")


func restore_health_paid() -> void:
	if not dialog.visible or not is_instance_valid(player):
		return
	if player.current_health >= player.max_health:
		_say("You're already whole. Don't squander coin.")
		return
	if player.coins < PAID_HEAL_COST:
		_say("Come back with %d coins." % PAID_HEAL_COST)
		return
	player.coins -= PAID_HEAL_COST
	player.coins_changed.emit(player.coins)
	player.restore_health_ratio(PAID_HEAL_RATIO)
	_refresh_heal_labels()
	_say("Paid in full. Flesh mended.")


func _heal_preview(ratio: float) -> int:
	if not is_instance_valid(player) or player.current_health >= player.max_health:
		return 0
	var raw := minf(player.max_health * ratio, player.max_health - player.current_health)
	# Match restore_health_ratio: .5 and up rounds up, below .5 rounds down.
	return int(floor(raw + 0.5))


func _refresh_heal_labels() -> void:
	if free_heal_button == null or paid_heal_button == null:
		return
	var free_amt := _heal_preview(FREE_HEAL_RATIO)
	var paid_amt := _heal_preview(PAID_HEAL_RATIO)
	free_heal_button.text = "Restore health (+%d)" % free_amt
	paid_heal_button.text = "Restore more health (+%d, %d coins)" % [paid_amt, PAID_HEAL_COST]


func _say(line: String) -> void:
	_stop_speech()
	speech.text = "\"%s\"" % line
	speech.visible_characters = 0
	speech.show()
	var character_count := speech.get_total_character_count()
	_speech_tween = create_tween()
	_speech_tween.tween_property(speech, "visible_characters", character_count,
		character_count * SECONDS_PER_CHARACTER)


func _stop_speech() -> void:
	if _speech_tween != null:
		_speech_tween.kill()
		_speech_tween = null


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
	shade.color = Color(0, 0, 0, 0.35)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dialog.add_child(shade)
	# A nameplate above the portrait, with the conversation alongside it.
	var layout := HBoxContainer.new()
	layout.name = "DialogueLayout"
	layout.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	layout.offset_left = -180
	layout.offset_right = 180
	layout.offset_top = -156
	layout.offset_bottom = -8
	layout.grow_vertical = Control.GROW_DIRECTION_BEGIN
	layout.add_theme_constant_override("separation", 4)
	dialog.add_child(layout)
	var portrait_column := VBoxContainer.new()
	portrait_column.add_theme_constant_override("separation", 0)
	layout.add_child(portrait_column)
	var nameplate := _framed_panel("Nameplate", Vector2(104, 32), 8)
	portrait_column.add_child(nameplate)
	var title := Label.new()
	title.text = "GRIM REAPER"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_color_override("font_color", Color("e2c895"))
	nameplate.add_child(title)
	var portrait_panel := _framed_panel("PortraitPanel", Vector2(104, 76))
	portrait_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	portrait_column.add_child(portrait_panel)
	var portrait_center := CenterContainer.new()
	portrait_panel.add_child(portrait_center)
	var portrait_space := Control.new()
	portrait_space.custom_minimum_size = Vector2(80, 52)
	portrait_space.mouse_filter = Control.MOUSE_FILTER_IGNORE
	portrait_center.add_child(portrait_space)
	var portrait := AnimatedSprite2D.new()
	portrait.name = "IdlePortrait"
	portrait.sprite_frames = $AnimatedSprite2D.sprite_frames
	portrait.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	# The source's 100px frames have transparent padding around the character.
	portrait.position = Vector2(44, 36)
	portrait.scale = Vector2(2, 2)
	portrait_space.add_child(portrait)
	portrait.play("idle")
	var choices_panel := _framed_panel("DialoguePanel", Vector2(0, 148), 12)
	choices_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	layout.add_child(choices_panel)
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 2)
	choices_panel.add_child(rows)
	# Reserve room for speech so talking never shifts the portrait or choices.
	var speech_space := Control.new()
	speech_space.custom_minimum_size.y = 32
	speech_space.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rows.add_child(speech_space)
	speech = Label.new()
	speech.add_theme_font_size_override("font_size", 8)
	speech.name = "Speech"
	speech.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	# Shape the whole line first so words stay put as characters are revealed.
	speech.visible_characters_behavior = TextServer.VC_CHARS_AFTER_SHAPING
	speech.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	speech.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	speech.add_theme_color_override("font_color", Color("c9b8e8"))
	speech.hide()
	speech_space.add_child(speech)
	open_shop_button = _choice(rows, "Open shop")
	open_shop_button.pressed.connect(open_shop)
	free_heal_button = _choice(rows, "Restore health (+0)")
	free_heal_button.pressed.connect(restore_health_free)
	paid_heal_button = _choice(rows, "Restore more health (+0, %d coins)" % PAID_HEAL_COST)
	paid_heal_button.pressed.connect(restore_health_paid)
	talk_button = _choice(rows, "Talk to shop keeper")
	talk_button.pressed.connect(talk)
	var close_hint := Label.new()
	close_hint.text = "E / Esc to close"
	close_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rows.add_child(close_hint)
	dialog.hide()


func _framed_panel(node_name: String, minimum: Vector2, padding := 8) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.name = node_name
	panel.custom_minimum_size = minimum
	var style := StyleBoxEmpty.new()
	style.set_content_margin_all(padding)
	panel.add_theme_stylebox_override("panel", style)
	MENU_FRAME.apply(panel)
	return panel


func _choice(parent: Node, text: String) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size.y = 18
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.mouse_entered.connect(button.grab_focus)
	parent.add_child(button)
	return button
