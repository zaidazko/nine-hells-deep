extends CanvasLayer

# xp bar + the pick-one-of-three upgrade screen, built in code

const font:=preload("res://assets/fonts/press_start_2p/PressStart2P-Regular.ttf")
const inputDelay = 0.35

var leveling:Node
var xpFill:ColorRect
var levelLabel: Label
var menu:Control
var cardRow :HBoxContainer
var cards:Array[Button]=[]
var cardIds:Array=[]


func _ready()->void:
	layer=105
	process_mode = Node.PROCESS_MODE_ALWAYS
	buildXpBar()
	buildMenu()


func bind(newLeveling:Node) -> void:
	leveling=newLeveling
	leveling.xpChanged.connect(onXpChanged)
	leveling.choicesReady.connect(showChoices)
	leveling.levelUpDone.connect(closeMenu)


func buildXpBar()->void:
	var back := ColorRect.new()
	back.color=Color(0.08,0.03, 0.05, 0.85)
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	back.anchor_top=1.0
	back.anchor_right = 1.0
	back.anchor_bottom=1.0
	back.offset_top = -3.0
	add_child(back)

	xpFill=ColorRect.new()
	xpFill.color = Color(0.98, 0.95,0.21)
	xpFill.mouse_filter=Control.MOUSE_FILTER_IGNORE
	xpFill.anchor_bottom = 1.0
	xpFill.anchor_right=0.0
	back.add_child(xpFill)

	levelLabel = makeLabel("LV 1", Color(0.98,0.95, 0.21))
	levelLabel.anchor_top=1.0
	levelLabel.anchor_bottom = 1.0
	levelLabel.offset_left=6.0
	levelLabel.offset_top = -14.0
	levelLabel.offset_bottom=-5.0
	add_child(levelLabel)


func buildMenu() -> void:
	# own layer above the player hud so wave text doesnt show through
	var menuLayer := CanvasLayer.new()
	menuLayer.layer=115
	add_child(menuLayer)

	menu=Control.new()
	menu.set_anchors_preset(Control.PRESET_FULL_RECT)
	menu.visible = false
	menuLayer.add_child(menu)

	var dim:=ColorRect.new()
	dim.color = Color(0.035,0.012,0.022, 0.94)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	menu.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	menu.add_child(center)
	var column:=VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	center.add_child(column)

	var title := makeLabel("LEVEL UP!",Color(1, 0.8,0.5), 12)
	title.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(title)

	cardRow = HBoxContainer.new()
	cardRow.add_theme_constant_override("separation",6)
	column.add_child(cardRow)

	var hint:=makeLabel("click or press 1-3", Color(0.85,0.76, 0.72))
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(hint)


func makeCard(choice:Dictionary, index: int) -> Button:
	var card:=Button.new()
	card.custom_minimum_size = Vector2(118, 86)
	card.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	card.add_theme_stylebox_override("normal", makeStyle(Color(0.42,0.09, 0.12),Color(0.72,0.25,0.28)))
	card.add_theme_stylebox_override("hover",makeStyle(Color(0.55, 0.13,0.16), Color(1,0.75,0.55)))
	card.add_theme_stylebox_override("pressed", makeStyle(Color(0.55,0.13,0.16),Color(1, 0.75,0.55)))
	card.add_theme_stylebox_override("focus",makeStyle(Color(0,0,0,0), Color(1,0.75, 0.55)))
	card.add_theme_stylebox_override("disabled", makeStyle(Color(0.3,0.07,0.09),Color(0.5, 0.2,0.22)))
	card.pressed.connect(pick.bind(index))

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.mouse_filter=Control.MOUSE_FILTER_IGNORE
	for side in ["left","top", "right","bottom"]:
		margin.add_theme_constant_override("margin_"+side, 5)
	card.add_child(margin)

	var column:=VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_theme_constant_override("separation",5)
	margin.add_child(column)

	var levelText := "NEW" if choice.level==1 else "LV %d"%choice.level
	for line in [[choice.name, Color(1,0.8, 0.5)], [levelText,Color(0.45, 0.95,1.0)], [choice.text, Color(0.92,0.86,0.82)]]:
		var label:=makeLabel(line[0], line[1])
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.custom_minimum_size.x=108
		column.add_child(label)
	return card


func showChoices(choices:Array)->void:
	for card in cards:
		card.queue_free()
	cards.clear()
	cardIds.clear()

	for i in choices.size():
		var card := makeCard(choices[i], i)
		card.disabled=true
		cardRow.add_child(card)
		cards.append(card)
		cardIds.append(choices[i].id)

	menu.visible = true
	get_tree().paused=true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

	# stops a held shoot click from picking instantly
	await get_tree().create_timer(inputDelay).timeout
	for card in cards:
		if is_instance_valid(card):
			card.disabled = false
	if not cards.is_empty():
		cards[0].grab_focus()


func pick(index:int) -> void:
	if index>=cardIds.size() or cards[index].disabled:
		return
	leveling.choose(cardIds[index])


func closeMenu()->void:
	menu.visible=false
	get_tree().paused = false
	Input.mouse_mode=Input.MOUSE_MODE_HIDDEN


func _unhandled_input(event: InputEvent) -> void:
	if not menu.visible or not event is InputEventKey or not event.pressed:
		return
	var index:int = event.physical_keycode - KEY_1
	if index>=0 and index < cards.size():
		pick(index)
		get_viewport().set_input_as_handled()


func onXpChanged(current:int, needed: int, level:int) -> void:
	xpFill.anchor_right = float(current)/float(needed)
	levelLabel.text="LV %d" % level


func makeLabel(text:String, color: Color, size:int=8)->Label:
	var label := Label.new()
	label.text=text
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_override("font", font)
	label.add_theme_font_size_override("font_size",size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color",Color(0.05, 0.02,0.02))
	label.add_theme_constant_override("outline_size", 2)
	return label


func makeStyle(background:Color, border: Color) -> StyleBoxFlat:
	var style:=StyleBoxFlat.new()
	style.bg_color = background
	style.border_color=border
	style.set_border_width_all(1)
	return style
