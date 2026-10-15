extends CanvasLayer

# xp bar + the pick-one-of-three upgrade screen, built in code

const font:=preload("res://assets/fonts/press_start_2p/PressStart2P-Regular.ttf")
const inputDelay = 0.35
const cardSize := Vector2(96, 128)
const iconWell := 36
const pipSize := 6
const cardBackground := Color(0.165, 0.17, 0.227)
const wellBackground := Color(0.09, 0.09, 0.13)
const textColor := Color(0.9, 0.9, 0.95)
const rarityColors := {
	"common": Color(0.604, 0.604, 0.69),
	"rare": Color(0.373, 0.816, 0.91),
	"epic": Color(0.941, 0.478, 0.141),
}

var leveling:Node
var xpFill:ColorRect
var levelLabel: Label
var menu:Control
var cardRow :HBoxContainer
var cards:Array[Button]=[]
var cardIds:Array=[]
var picking := false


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
	dim.color = Color(0.04, 0.04, 0.07, 0.6)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	menu.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	menu.add_child(center)
	var column:=VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	center.add_child(column)

	var title := makeLabel("LEVEL UP!",Color(1, 0.85,0.5), 16)
	title.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(title)

	cardRow = HBoxContainer.new()
	cardRow.add_theme_constant_override("separation",6)
	cardRow.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_child(cardRow)

	var hint:=makeLabel("click or press 1-3", Color(0.75,0.75, 0.82))
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(hint)


# The card sits in a plain slot so it can be lifted and slid without the row's layout snapping it back.
func makeCard(choice:Dictionary, index: int) -> Control:
	var rarityColor:Color = rarityColors.get(choice.rarity, rarityColors.common)
	var slot := Control.new()
	slot.custom_minimum_size = cardSize
	slot.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var card:=Button.new()
	card.size = cardSize
	card.pivot_offset = cardSize * 0.5
	card.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	var normal := makeCardStyle(rarityColor)
	var hover := makeCardStyle(rarityColor.lerp(Color.WHITE, 0.45))
	card.add_theme_stylebox_override("normal", normal)
	card.add_theme_stylebox_override("hover", hover)
	card.add_theme_stylebox_override("pressed", hover)
	card.add_theme_stylebox_override("disabled", normal)
	card.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	card.pressed.connect(pick.bind(index))
	card.mouse_entered.connect(setLifted.bind(card, true))
	card.mouse_exited.connect(setLifted.bind(card, false))
	card.focus_entered.connect(setLifted.bind(card, true))
	card.focus_exited.connect(setLifted.bind(card, false))
	slot.add_child(card)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.mouse_filter=Control.MOUSE_FILTER_IGNORE
	for side in ["left","top", "right","bottom"]:
		margin.add_theme_constant_override("margin_"+side, 4)
	card.add_child(margin)

	var column:=VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_theme_constant_override("separation",3)
	margin.add_child(column)

	column.add_child(makeBanner(choice.name, rarityColor))
	column.add_child(makeIcon(choice.icon))

	var tag := makeLabel(String(choice.rarity).to_upper(), rarityColor)
	tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(tag)

	column.add_child(makePips(choice.level, choice.maxLevel, rarityColor))

	var description := makeLabel(choice.text, textColor)
	description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	description.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	description.custom_minimum_size.x = cardSize.x - 8
	column.add_child(description)

	if choice.rarity == "epic":
		var pulse := card.create_tween().set_loops()
		pulse.tween_property(normal, "border_color", rarityColor.lerp(Color(1, 0.9, 0.6), 0.6), 0.5)
		pulse.tween_property(normal, "border_color", rarityColor, 0.5)
	cards.append(card)
	return slot


func makeCardStyle(border: Color) -> StyleBoxFlat:
	var style:=StyleBoxFlat.new()
	style.bg_color = cardBackground
	style.border_color=border
	style.set_border_width_all(2)
	style.set_corner_radius_all(2)
	style.shadow_color = Color(0, 0, 0, 0.5)
	style.shadow_size = 3
	style.shadow_offset = Vector2(0, 2)
	return style


func makeBanner(text:String, color:Color) -> Control:
	var banner := PanelContainer.new()
	banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	banner.custom_minimum_size.y = 20
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(1)
	banner.add_theme_stylebox_override("panel", style)
	var label := makeLabel(text.to_upper(), wellBackground)
	label.remove_theme_constant_override("outline_size")
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	banner.add_child(label)
	return banner


func makeIcon(icon:Dictionary) -> Control:
	var holder := CenterContainer.new()
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var well := PanelContainer.new()
	well.mouse_filter = Control.MOUSE_FILTER_IGNORE
	well.custom_minimum_size = Vector2(iconWell, iconWell)
	var style := StyleBoxFlat.new()
	style.bg_color = wellBackground
	style.set_corner_radius_all(2)
	well.add_theme_stylebox_override("panel", style)
	holder.add_child(well)

	var texture:Texture2D = load(icon.texture)
	if icon.has("region"):
		var atlas := AtlasTexture.new()
		atlas.atlas = texture
		atlas.region = icon.region
		texture = atlas
	var sourceSize := texture.get_size()
	# Whole-number upscales keep pixels square; oversized art just shrinks to fit.
	var fit := float(iconWell - 2) / maxf(sourceSize.x, sourceSize.y)
	var iconScale := floorf(fit) if fit >= 1.0 else fit
	var image := TextureRect.new()
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	image.texture = texture
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	image.custom_minimum_size = sourceSize * iconScale
	image.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	image.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	image.modulate = icon.get("tint", Color.WHITE)
	well.add_child(image)
	return holder


# Owned levels are filled, the level on offer blinks, the rest are empty.
func makePips(offeredLevel:int, maxLevel:int, color:Color) -> Control:
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 2)
	for i in maxLevel:
		var pip := Panel.new()
		pip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pip.custom_minimum_size = Vector2(pipSize, pipSize)
		var style := StyleBoxFlat.new()
		var level := i + 1
		style.bg_color = color if level <= offeredLevel else wellBackground
		style.border_color = color.darkened(0.3)
		style.set_border_width_all(1)
		pip.add_theme_stylebox_override("panel", style)
		row.add_child(pip)
		if level == offeredLevel:
			var blink := pip.create_tween().set_loops()
			blink.tween_property(pip, "modulate:a", 0.25, 0.35)
			blink.tween_property(pip, "modulate:a", 1.0, 0.35)
	return row


func showChoices(choices:Array)->void:
	for slot in cardRow.get_children():
		slot.queue_free()
	cards.clear()
	cardIds.clear()
	picking = false

	for i in choices.size():
		cardRow.add_child(makeCard(choices[i], i))
		cardIds.append(choices[i].id)

	menu.visible = true
	setHudVisible(false)
	get_tree().paused=true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

	for i in cards.size():
		var card := cards[i]
		card.disabled = true
		card.position.y = 24.0
		card.modulate.a = 0.0
		var slide := card.create_tween().set_parallel()
		slide.tween_property(card, "position:y", 0.0, 0.22).set_delay(i * 0.06).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		slide.tween_property(card, "modulate:a", 1.0, 0.15).set_delay(i * 0.06)

	# stops a held shoot click from picking instantly
	await get_tree().create_timer(inputDelay).timeout
	for card in cards:
		if is_instance_valid(card):
			card.disabled = false
	if not cards.is_empty() and is_instance_valid(cards[0]):
		cards[0].grab_focus()


func setLifted(card:Button, lifted:bool) -> void:
	if picking or card.disabled:
		return
	card.create_tween().tween_property(card, "position:y", -3.0 if lifted else 0.0, 0.08)


func pick(index:int) -> void:
	if picking or index>=cardIds.size() or cards[index].disabled:
		return
	picking = true
	for card in cards:
		card.disabled = true

	var chosen := cards[index]
	var flash := ColorRect.new()
	flash.color = Color(1, 1, 1, 0.8)
	flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	chosen.add_child(flash)

	var outro := chosen.create_tween().set_parallel()
	outro.tween_property(flash, "color:a", 0.0, 0.2)
	outro.tween_property(chosen, "scale", Vector2(1.08, 1.08), 0.1)
	outro.chain().tween_property(chosen, "scale", Vector2.ONE, 0.1)
	for card in cards:
		if card != chosen:
			outro.tween_property(card, "modulate:a", 0.0, 0.15)
	await outro.finished
	leveling.choose(cardIds[index])


func closeMenu()->void:
	menu.visible=false
	setHudVisible(true)
	get_tree().paused = false
	Input.mouse_mode=Input.MOUSE_MODE_HIDDEN


# the wave counters sit right where the title goes
func setHudVisible(shown:bool) -> void:
	var player := get_tree().get_first_node_in_group("player")
	var hud:CanvasLayer = player.get_node_or_null("PlayerHUD") if player else null
	if hud:
		hud.visible = shown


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
