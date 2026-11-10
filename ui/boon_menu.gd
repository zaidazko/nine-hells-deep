extends CanvasLayer

# 3 cursed boons, each can be rerolled once, or take the spark and walk

const FONT := preload("res://assets/fonts/press_start_2p/PressStart2P-Regular.ttf")
const STATE := preload("res://player/boon_state.gd")
const CARD := Vector2(120, 168)
const GREEN := Color(0.55, 0.9, 0.55)
const RED := Color(1.0, 0.42, 0.36)
const GOLD := Color(1.0, 0.85, 0.5)
const BG := Color(0.12, 0.09, 0.1)

var _player: Node
var _state: Node
var _offers: Array[String] = []
var _seen: Array[String] = []
var _spent: Array[int] = []
var _cards: Array[Control] = []
var _picking := false
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 120


func open(player: Node) -> void:
	_player = player
	_state = player.get_node("BoonState")
	_rng.randomize()
	_offers.clear()
	_seen.clear()
	for id in STATE.roll_offers(_state.owned, 3, _rng):
		_offers.append(str(id))
		_seen.append(str(id))
	_build()
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func reroll_slot(index: int) -> void:
	if _picking or _spent.has(index) or index < 0 or index >= _offers.size():
		return
	var shown: Array = []
	for i in _offers.size():
		if i != index:
			shown.append(_offers[i])
	var nxt: String = STATE.reroll_id(_state.owned, shown, _offers[index], _rng, _seen)
	if nxt.is_empty():
		return
	_spent.append(index)
	_offers[index] = nxt
	if not _seen.has(nxt):
		_seen.append(nxt)
	_fill_card.call_deferred(_cards[index], index)


func take_slot(index: int) -> void:
	if _picking or index < 0 or index >= _offers.size():
		return
	_picking = true
	_state.grant(_offers[index], true)
	_finish(false)


func take_spark() -> void:
	if _picking:
		return
	_picking = true
	_finish(true)


func _finish(spark: bool) -> void:
	var leveling := get_tree().get_first_node_in_group("leveling")
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	if spark and leveling != null:
		leveling.addXp(STATE.SPARK_XP)
		_state.start_spark()
	queue_free()


func _build() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(root)

	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.02, 0.04, 0.72)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(center)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	center.add_child(column)

	var title := _label("CURSED CHEST", GOLD, 8)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(title)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 6)
	column.add_child(row)
	if _offers.is_empty():
		var empty := _label("nothing left but the spark", Color(0.75, 0.75, 0.82), 8)
		empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		row.add_child(empty)
	for i in _offers.size():
		var card := PanelContainer.new()
		card.custom_minimum_size = CARD
		row.add_child(card)
		_cards.append(card)
		_fill_card(card, i)

	var spark := Button.new()
	spark.text = "4  SPARK: +30 xp, +40% speed for 30s"
	spark.focus_mode = Control.FOCUS_ALL
	_style_button(spark, GOLD)
	spark.custom_minimum_size = Vector2(360, 22)
	spark.pressed.connect(take_spark)
	column.add_child(spark)
	spark.grab_focus()

	var hint := _label("1-3 take   z x c reroll once", Color(0.7, 0.7, 0.78), 8)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(hint)


func _fill_card(card: PanelContainer, index: int) -> void:
	while card.get_child_count() > 0:
		var old := card.get_child(0)
		card.remove_child(old)
		old.free()
	var id := _offers[index]
	var data: Dictionary = STATE.BOONS[id]
	var style := StyleBoxFlat.new()
	style.bg_color = BG
	style.border_color = RED
	style.set_border_width_all(2)
	style.set_corner_radius_all(2)
	style.set_content_margin_all(6)
	card.add_theme_stylebox_override("panel", style)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 4)
	card.add_child(column)
	var name := _label(str(data.name).to_upper(), GOLD, 8)
	name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(name)
	var buff := _label(data.buff, GREEN, 8)
	buff.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(buff)
	var curse := _label(data.curse, RED, 8)
	curse.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(curse)

	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", 4)
	column.add_child(buttons)
	var take := Button.new()
	take.text = "%d TAKE" % (index + 1)
	_style_button(take, GREEN)
	take.pressed.connect(take_slot.bind(index))
	buttons.add_child(take)
	var reroll := Button.new()
	var shown: Array = []
	for i in _offers.size():
		if i != index:
			shown.append(_offers[i])
	var can := not _spent.has(index) and STATE.has_alternative(_state.owned, shown, id, _seen)
	reroll.text = "REROLL" if not _spent.has(index) else "USED"
	reroll.disabled = not can
	_style_button(reroll, GOLD)
	reroll.pressed.connect(reroll_slot.bind(index))
	buttons.add_child(reroll)


func _unhandled_input(event: InputEvent) -> void:
	if _picking or not event is InputEventKey or not event.pressed or event.echo:
		return
	var key: Key = (event as InputEventKey).physical_keycode
	if key >= KEY_1 and key <= KEY_3:
		take_slot(key - KEY_1)
		get_viewport().set_input_as_handled()
	elif key == KEY_4:
		take_spark()
		get_viewport().set_input_as_handled()
	elif key == KEY_Z:
		reroll_slot(0)
		get_viewport().set_input_as_handled()
	elif key == KEY_X:
		reroll_slot(1)
		get_viewport().set_input_as_handled()
	elif key == KEY_C:
		reroll_slot(2)
		get_viewport().set_input_as_handled()


func _style_button(button: Button, border: Color) -> void:
	var normal := StyleBoxFlat.new()
	normal.bg_color = BG
	normal.border_color = border
	normal.set_border_width_all(1)
	normal.set_content_margin_all(3)
	var hover := normal.duplicate()
	hover.border_color = border.lerp(Color.WHITE, 0.45)
	button.add_theme_font_override("font", FONT)
	button.add_theme_font_size_override("font_size", 8)
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", hover)
	button.add_theme_stylebox_override("disabled", normal)
	button.focus_mode = Control.FOCUS_ALL


func _label(text: String, color: Color, size: int) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_override("font", FONT)
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_constant_override("outline_size", 3)
	label.custom_minimum_size.x = CARD.x - 16
	return label
