extends CanvasLayer

# spare or kill, then one card. shop gift skips the verdict.

signal resolved

const FONT := preload("res://assets/fonts/press_start_2p/PressStart2P-Regular.ttf")
const CARD := Vector2(128, 150)

var _leveling: Node
var _offers: Array = []
var _phase := ""
var _picking := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 118


func open_verdict(leveling: Node) -> void:
	_leveling = leveling
	_phase = "verdict"
	_clear()
	_dim()
	var box := _column(Vector2(0, 36))
	box.add_child(_label("THE CIRCLE JUDGES", 8, Color(1.0, 0.82, 0.45)))
	var body := _label("spare them and take something that\nkeeps you breathing. cut them down\nand take a weapon. the circles remember.", 8, Color(0.9, 0.86, 0.84))
	body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(body)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(_button("1  SPARE", pick_spare))
	row.add_child(_button("2  KILL", pick_kill))
	box.add_child(row)
	_pause()


func open_gift(leveling: Node) -> void:
	_leveling = leveling
	_offers = leveling.reward_offers(false)
	if _offers.is_empty():
		resolved.emit()
		queue_free()
		return
	_phase = "cards"
	_show_cards("THE ROOM OFFERS A KINDNESS")
	_pause()


func pick_spare() -> void:
	_pick_verdict(false)


func pick_kill() -> void:
	_pick_verdict(true)


func pick_card(index: int) -> void:
	if _picking or (_phase != "cards") or index < 0 or index >= _offers.size():
		return
	_picking = true
	var id: String = str(_offers[index].id)
	get_tree().paused = false
	_mouse_after()
	_leveling.grant(id)
	resolved.emit()
	queue_free()


func _pick_verdict(kill: bool) -> void:
	if _picking or _phase != "verdict":
		return
	if kill:
		RunState.choose_kill()
	else:
		RunState.choose_spare()
	_offers = _leveling.reward_offers(kill)
	_phase = "cards"
	if _offers.is_empty():
		_picking = true
		get_tree().paused = false
		_mouse_after()
		resolved.emit()
		queue_free()
		return
	_show_cards.call_deferred("TAKE A WEAPON" if kill else "TAKE SOMETHING SAFER")


func _show_cards(title: String) -> void:
	_clear()
	_dim()
	var box := _column(Vector2(0, 18))
	box.add_child(_label(title, 8, Color(1.0, 0.82, 0.45)))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	for i in _offers.size():
		row.add_child(_card(i))
	box.add_child(row)


func _card(index: int) -> Control:
	var offer: Dictionary = _offers[index]
	var panel := PanelContainer.new()
	panel.custom_minimum_size = CARD
	var inner := VBoxContainer.new()
	inner.add_theme_constant_override("separation", 6)
	panel.add_child(inner)
	inner.add_child(_label(str(offer.name), 8, Color(0.95, 0.92, 0.88)))
	inner.add_child(_label(str(offer.rarity), 8, Color(0.7, 0.62, 0.85)))
	var text := _label(str(offer.text), 8, Color(0.8, 0.78, 0.74))
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.custom_minimum_size = Vector2(112, 64)
	inner.add_child(text)
	inner.add_child(_button("%d  TAKE" % (index + 1), pick_card.bind(index)))
	return panel


func _unhandled_input(event: InputEvent) -> void:
	if _picking or not event is InputEventKey or not event.pressed or event.echo:
		return
	var key: Key = (event as InputEventKey).physical_keycode
	if _phase == "verdict":
		if key == KEY_1:
			pick_spare()
		elif key == KEY_2:
			pick_kill()
		else:
			return
	elif _phase == "cards":
		if key == KEY_1:
			pick_card(0)
		elif key == KEY_2:
			pick_card(1)
		elif key == KEY_3:
			pick_card(2)
		else:
			return
	else:
		return
	get_viewport().set_input_as_handled()


func _pause() -> void:
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _mouse_after() -> void:
	var player := get_tree().get_first_node_in_group("player")
	if player != null and str(player.name) == "ShopPlayer":
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	else:
		Input.mouse_mode = Input.MOUSE_MODE_HIDDEN


func _dim() -> void:
	var fade := ColorRect.new()
	fade.color = Color(0.05, 0.03, 0.04, 0.72)
	fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	fade.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(fade)


func _column(offset: Vector2) -> VBoxContainer:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 10)
	box.offset_top = offset.y
	root.add_child(box)
	return box


func _clear() -> void:
	for child in get_children():
		child.queue_free()


func _label(text: String, size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_override("font", FONT)
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	return label


func _button(text: String, callback: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.add_theme_font_override("font", FONT)
	button.add_theme_font_size_override("font_size", 8)
	button.pressed.connect(callback)
	return button
