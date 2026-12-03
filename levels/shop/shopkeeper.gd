extends Node2D

const UI_THEME := preload("res://levels/shop/interaction_theme.tres")
const SHOP_MENU := preload("res://levels/shop/shop_menu.gd")
const MENU_FRAME := preload("res://ui/menu_frame.gd")
const COIN_ICON := preload("res://pickups/coin_icon.tres")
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
var save_checkpoint_button: Button
var load_checkpoint_button: Button
var checkpoint_panel: VBoxContainer
var shop_menu: CanvasLayer
var _checkpoint_mode := "" # "save" | "load" | ""
var _last_quip := -1
var _last_greeting := -1
var _speech_tween: Tween
signal final_choice_picked

var _final_transaction := false
var _final_choice_row: VBoxContainer
var _close_hint: Label
var _dialogue_layout: HBoxContainer
var _dialogue_panel: PanelContainer
var _speech_space: Control
var _portrait_panel: PanelContainer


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
    if _final_transaction:
        prompt.hide()
        return
    var nearby := can_interact()
    if dialog.visible and not nearby:
        close_dialog()
    prompt.visible = nearby and not dialog.visible and not is_shop_open() \
        and not player.interaction_locked


func _unhandled_key_input(event: InputEvent) -> void:
    # The open shop menu handles its own keys.
    if not event.is_pressed() or event.is_echo() or SceneFader.is_fading() or is_shop_open():
        return
    if _final_transaction:
        return
    if dialog.visible and (event.is_action_pressed("ui_cancel") or event.is_action_pressed("interact")):
        close_dialog()
        get_viewport().set_input_as_handled()
    elif event.is_action_pressed("interact") and can_interact() and not player.interaction_locked:
        open_dialog()
        get_viewport().set_input_as_handled()


## Door confrontation after Treachery. Locks the normal shop chat until the line ends.
func play_final_transaction() -> void:
    if _final_transaction:
        return
    _final_transaction = true
    if is_shop_open():
        shop_menu.close_shop()
    Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
    if is_instance_valid(player):
        player.set_interaction_locked(true)
    prompt.hide()
    _apply_final_dialog_layout(true)
    dialog.show()
    _hide_main_choices()
    if _close_hint != null:
        _close_hint.hide()
    var nameplate := dialog.find_child("Nameplate", true, false)
    if nameplate != null:
        for child in nameplate.get_children():
            if child is Label:
                child.text = "NECROMANCER"
                break
    await _final_line("Not so fast.", "*continue*")
    await _final_line(
        "I'm afraid you still owe me something.",
        "*give remaining gold (%d)*" % (player.coins if is_instance_valid(player) else 0),
        true
    )
    await _final_line("No, no... keep your gold.", "*continue*")
    await _final_line("You've been a wonderful customer. Truly.", "*continue*")
    # pays off the eye he handed over in the intro
    await _final_line("My eye kept you alive, you know.", "*continue*")
    await _final_line("Did you never wonder why it followed you?", "*continue*")
    await _final_line("It was someone, once. Just like you'll be.", "*continue*")
    await _final_line("But every transaction comes at a price.", "*continue*")
    await _final_line("And for our final transaction...", "*continue*")
    await _final_line("I'll be taking your soul.", "")
    _clear_final_choices()
    _stop_speech()
    dialog.hide()
    _apply_final_dialog_layout(false)
    get_viewport().gui_release_focus()


func _final_line(speech_line: String, choice_text: String, with_coin_icon := false) -> void:
    _say(speech_line)
    _clear_final_choices()
    if choice_text.is_empty():
        if is_inside_tree():
            await get_tree().create_timer(1.1).timeout
        return
    var button := _choice(_final_choice_row, choice_text)
    _style_italic_choice(button)
    if with_coin_icon:
        button.icon = COIN_ICON
        button.expand_icon = true
        button.add_theme_constant_override("icon_max_width", 10)
    button.pressed.connect(_on_final_choice_pressed)
    button.grab_focus()
    await final_choice_picked


func _on_final_choice_pressed() -> void:
    final_choice_picked.emit()


func _hide_main_choices() -> void:
    _checkpoint_mode = ""
    if checkpoint_panel != null:
        checkpoint_panel.hide()
        for child in checkpoint_panel.get_children():
            child.queue_free()
    for button in [
        open_shop_button, free_heal_button, paid_heal_button, talk_button,
        save_checkpoint_button, load_checkpoint_button,
    ]:
        if button != null:
            button.hide()
    if _final_choice_row != null:
        _final_choice_row.show()


func _clear_final_choices() -> void:
    if _final_choice_row == null:
        return
    for child in _final_choice_row.get_children():
        child.queue_free()


func _apply_final_dialog_layout(compact: bool) -> void:
    if _dialogue_layout == null or _dialogue_panel == null:
        return
    if compact:
        _dialogue_layout.offset_top = -78
        _dialogue_panel.custom_minimum_size = Vector2(0, 70)
        if _speech_space != null:
            _speech_space.custom_minimum_size.y = 28
            _speech_space.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
        if _portrait_panel != null:
            _portrait_panel.custom_minimum_size = Vector2(104, 56)
    else:
        _dialogue_layout.offset_top = -156
        _dialogue_panel.custom_minimum_size = Vector2(0, 148)
        if _speech_space != null:
            _speech_space.custom_minimum_size.y = 32
            _speech_space.size_flags_vertical = Control.SIZE_EXPAND_FILL
        if _portrait_panel != null:
            _portrait_panel.custom_minimum_size = Vector2(104, 76)


func open_dialog() -> void:
    if dialog.visible or not can_interact():
        return
    Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
    player.set_interaction_locked(true)
    dialog.show()
    _show_main_choices()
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
    _show_main_choices()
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
    var price := RunState.shop_price(PAID_HEAL_COST)
    if player.coins < price:
        _say("Come back with %d coins." % price)
        return
    player.coins -= price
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
    paid_heal_button.text = "Restore more health (+%d, %d coins)" % [paid_amt, RunState.shop_price(PAID_HEAL_COST)]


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
    _dialogue_layout = HBoxContainer.new()
    _dialogue_layout.name = "DialogueLayout"
    _dialogue_layout.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
    _dialogue_layout.offset_left = -180
    _dialogue_layout.offset_right = 180
    _dialogue_layout.offset_top = -156
    _dialogue_layout.offset_bottom = -8
    _dialogue_layout.grow_vertical = Control.GROW_DIRECTION_BEGIN
    _dialogue_layout.add_theme_constant_override("separation", 4)
    dialog.add_child(_dialogue_layout)
    var portrait_column := VBoxContainer.new()
    portrait_column.add_theme_constant_override("separation", 0)
    _dialogue_layout.add_child(portrait_column)
    var nameplate := _framed_panel("Nameplate", Vector2(104, 32), 8)
    portrait_column.add_child(nameplate)
    var title := Label.new()
    title.text = "GRIM REAPER"
    title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    title.add_theme_color_override("font_color", Color("e2c895"))
    nameplate.add_child(title)
    _portrait_panel = _framed_panel("PortraitPanel", Vector2(104, 76))
    _portrait_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
    portrait_column.add_child(_portrait_panel)
    var portrait_center := CenterContainer.new()
    _portrait_panel.add_child(portrait_center)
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
    _dialogue_panel = _framed_panel("DialoguePanel", Vector2(0, 148), 12)
    _dialogue_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    _dialogue_layout.add_child(_dialogue_panel)
    var rows := VBoxContainer.new()
    rows.add_theme_constant_override("separation", 2)
    _dialogue_panel.add_child(rows)
    # Reserve room for speech so talking never shifts the portrait or choices.
    _speech_space = Control.new()
    _speech_space.custom_minimum_size.y = 32
    _speech_space.size_flags_vertical = Control.SIZE_EXPAND_FILL
    rows.add_child(_speech_space)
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
    _speech_space.add_child(speech)
    open_shop_button = _choice(rows, "Open shop")
    open_shop_button.pressed.connect(open_shop)
    free_heal_button = _choice(rows, "Restore health (+0)")
    free_heal_button.pressed.connect(restore_health_free)
    paid_heal_button = _choice(rows, "Restore more health (+0, %d coins)" % RunState.shop_price(PAID_HEAL_COST))
    paid_heal_button.pressed.connect(restore_health_paid)
    talk_button = _choice(rows, "Talk to shop keeper")
    talk_button.pressed.connect(talk)
    save_checkpoint_button = _choice(rows, "Save checkpoint")
    save_checkpoint_button.pressed.connect(_open_checkpoint_slots.bind("save"))
    load_checkpoint_button = _choice(rows, "Load checkpoint")
    load_checkpoint_button.pressed.connect(_open_checkpoint_slots.bind("load"))
    checkpoint_panel = VBoxContainer.new()
    checkpoint_panel.name = "CheckpointSlots"
    checkpoint_panel.add_theme_constant_override("separation", 2)
    checkpoint_panel.visible = false
    rows.add_child(checkpoint_panel)
    _final_choice_row = VBoxContainer.new()
    _final_choice_row.name = "FinalChoices"
    _final_choice_row.add_theme_constant_override("separation", 2)
    _final_choice_row.hide()
    rows.add_child(_final_choice_row)
    _close_hint = Label.new()
    _close_hint.text = "E / Esc to close"
    _close_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    rows.add_child(_close_hint)
    dialog.hide()


func _show_main_choices() -> void:
    _checkpoint_mode = ""
    if checkpoint_panel != null:
        checkpoint_panel.hide()
        for child in checkpoint_panel.get_children():
            child.queue_free()
    _clear_final_choices()
    if _final_choice_row != null:
        _final_choice_row.hide()
    if _close_hint != null:
        _close_hint.show()
    for button in [
        open_shop_button, free_heal_button, paid_heal_button, talk_button,
        save_checkpoint_button, load_checkpoint_button,
    ]:
        if button != null:
            button.show()


func _open_checkpoint_slots(mode: String) -> void:
    if not dialog.visible:
        return
    _checkpoint_mode = mode
    for button in [
        open_shop_button, free_heal_button, paid_heal_button, talk_button,
        save_checkpoint_button, load_checkpoint_button,
    ]:
        if button != null:
            button.hide()
    for child in checkpoint_panel.get_children():
        child.queue_free()
    var title := Label.new()
    title.text = "Save to slot" if mode == "save" else "Load from slot"
    title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    checkpoint_panel.add_child(title)
    var first_slot: Button = null
    for slot in RunState.CHECKPOINT_SLOTS:
        var label := RunState.checkpoint_slot_label(slot)
        var text := "Slot %d: %s" % [slot + 1, label]
        var button := _choice(checkpoint_panel, text)
        if mode == "load" and not RunState.has_checkpoint_slot(slot):
            button.disabled = true
        button.pressed.connect(_on_checkpoint_slot.bind(slot))
        if first_slot == null and not button.disabled:
            first_slot = button
    var back := _choice(checkpoint_panel, "Back")
    back.pressed.connect(_show_main_choices)
    checkpoint_panel.show()
    _say("Pick a slot." if mode == "save" else "Which memory shall we restore?")
    if first_slot != null:
        first_slot.grab_focus()
    else:
        back.grab_focus()


func _on_checkpoint_slot(slot: int) -> void:
    if _checkpoint_mode == "save":
        _save_checkpoint(slot)
    elif _checkpoint_mode == "load":
        _load_checkpoint(slot)


func _save_checkpoint(slot: int) -> void:
    if shop_menu == null or shop_menu.inventory == null:
        _say("Nothing to seal away yet.")
        _show_main_choices()
        return
    var leveling = shop_menu.inventory.leveling
    var label := RunState.save_checkpoint_slot(slot, leveling, player)
    if label.is_empty():
        _say("That seal failed. Try again.")
    else:
        _say("Sealed: %s" % label)
    _show_main_choices()
    save_checkpoint_button.grab_focus()


func _load_checkpoint(slot: int) -> void:
    if SceneFader.is_fading():
        return
    if not RunState.load_checkpoint_slot(slot):
        _say("That slot is empty.")
        _show_main_choices()
        return
    _say("Restoring your path...")
    player.set_interaction_locked(true)
    await SceneFader.change_scene(RunState.SHOP_PATH)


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


func _style_italic_choice(button: Button) -> void:
    # Tiny5 has no italic face; mark choices with *...* and a softer violet tint.
    button.add_theme_color_override("font_color", Color(0.86, 0.78, 1.0))
    button.add_theme_color_override("font_hover_color", Color(0.95, 0.9, 1.0))
    button.add_theme_color_override("font_focus_color", Color(1.0, 0.95, 1.0))
