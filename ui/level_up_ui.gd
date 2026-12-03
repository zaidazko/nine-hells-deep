extends CanvasLayer

# the pick-one-of-three upgrade screen, built in code

const UI_SHADOWS := preload("res://ui/ui_shadows.gd")
const CARD_FONT := preload("res://assets/fonts/press_start_2p/PressStart2P-Regular.ttf")
const inputDelay = 0.35
## Tall enough for Press Start at native 8px with multi-line combined commons.
const cardSize := Vector2(120, 168)
const iconWell := 32
const pipSize := 6
const cardBackground := Color(0.165, 0.17, 0.227)
const wellBackground := Color(0.09, 0.09, 0.13)
const textColor := Color(0.9, 0.9, 0.95)
const cardTextures := {
	"common": preload("res://assets/sprites/cards assets/common.png"),
	"common_max": preload("res://assets/sprites/cards assets/commonmax.png"),
	"rare": preload("res://assets/sprites/cards assets/rare.png"),
	"epic": preload("res://assets/sprites/cards assets/epic.png"),
	"legendary": preload("res://assets/sprites/cards assets/legendary.png"),
}
const rarityColors := {
	"common": Color(0.604, 0.604, 0.69),
	"common_max": Color(0.85, 0.82, 0.95),
	"rare": Color(0.373, 0.816, 0.91),
	"epic": Color(1.0, 0.3, 0.42),
	"legendary": Color(1.0, 0.82, 0.28),
}
const MUSIC_DUCK_LINEAR := 0.18

var leveling:Node
var menu:Control
var cardRow :HBoxContainer
var cards:Array[Button]=[]
var cardIds:Array=[]
var picking := false
var music_bus_index := -1
var music_volume_before_duck := 0.0
var music_is_ducked := false
var confirmPanel: Control
var confirmTitle: Label
var confirmLabel: Label
var _confirmResolve: Callable = Callable()
var skipButton: Button
var hintLabel: Label
## First word of the replace-ability warning ("Selecting X will remove Y").
var confirmVerb := "Selecting"


func _ready()->void:
	layer=105
	process_mode = Node.PROCESS_MODE_ALWAYS
	buildMenu()


func bind(newLeveling:Node) -> void:
	leveling=newLeveling
	leveling.choicesReady.connect(showChoices)
	leveling.levelUpDone.connect(closeMenu)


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

	hintLabel = makeLabel("click or press 1-3  ·  ESC skip", Color(0.75,0.75, 0.82))
	hintLabel.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(hintLabel)

	skipButton = Button.new()
	skipButton.text = "SKIP"
	skipButton.focus_mode = Control.FOCUS_ALL
	skipButton.disabled = true
	_styleConfirmButton(skipButton, rarityColors.common)
	skipButton.pressed.connect(skip)
	var skip_wrap := CenterContainer.new()
	skip_wrap.add_child(skipButton)
	column.add_child(skip_wrap)

	_build_confirmation(menu)


func _build_confirmation(parent: Control) -> void:
	confirmPanel = Control.new()
	confirmPanel.visible = false
	confirmPanel.set_anchors_preset(Control.PRESET_FULL_RECT)
	confirmPanel.mouse_filter = Control.MOUSE_FILTER_STOP
	parent.add_child(confirmPanel)

	var confirmDim := ColorRect.new()
	confirmDim.color = Color(0.02, 0.02, 0.04, 0.72)
	confirmDim.set_anchors_preset(Control.PRESET_FULL_RECT)
	confirmPanel.add_child(confirmDim)

	var confirmCenter := CenterContainer.new()
	confirmCenter.set_anchors_preset(Control.PRESET_FULL_RECT)
	confirmPanel.add_child(confirmCenter)

	var box := PanelContainer.new()
	var boxStyle := StyleBoxEmpty.new()
	boxStyle.set_content_margin_all(16)
	box.add_theme_stylebox_override("panel", boxStyle)
	preload("res://ui/menu_frame.gd").apply(box)
	confirmCenter.add_child(box)

	var confirmColumn := VBoxContainer.new()
	confirmColumn.add_theme_constant_override("separation", 10)
	box.add_child(confirmColumn)

	confirmTitle = makeLabel("REPLACE ABILITY?", Color(1, 0.85, 0.5), 8)
	confirmTitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	confirmColumn.add_child(confirmTitle)

	confirmLabel = makeLabel("", textColor, 8)
	confirmLabel.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	confirmLabel.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	confirmLabel.custom_minimum_size.x = 220
	confirmColumn.add_child(confirmLabel)

	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", 8)
	confirmColumn.add_child(buttons)

	var cancelBtn := Button.new()
	cancelBtn.text = "CANCEL"
	cancelBtn.focus_mode = Control.FOCUS_ALL
	_styleConfirmButton(cancelBtn, rarityColors.common)
	cancelBtn.pressed.connect(_resolveConfirm.bind(false))
	buttons.add_child(cancelBtn)

	var confirmBtn := Button.new()
	confirmBtn.text = "REPLACE"
	confirmBtn.focus_mode = Control.FOCUS_ALL
	_styleConfirmButton(confirmBtn, rarityColors.rare)
	confirmBtn.pressed.connect(_resolveConfirm.bind(true))
	buttons.add_child(confirmBtn)


func _styleConfirmButton(button: Button, border: Color) -> void:
	var normal := makeCardStyle(border)
	var hover := makeCardStyle(border.lerp(Color.WHITE, 0.45))
	UiFonts.apply_text_font(button, 8)
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", hover)
	button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	button.custom_minimum_size = Vector2(84, 28)
	UI_SHADOWS.apply_button_text(button)


func _askReplaceUpgrade(newId: String) -> bool:
	var replaced: String = leveling.get_replaced_upgrade(newId)
	var newName: String = leveling.upgrades[newId].name
	var oldName: String = leveling.upgrades[replaced].name
	var rarity: String = str(leveling.upgrades[replaced].rarity)
	if confirmTitle:
		confirmTitle.text = "REPLACE %s?" % rarity.to_upper()
	confirmLabel.text = "%s %s will remove %s (%s)." % [confirmVerb, newName, oldName, rarity]
	confirmPanel.visible = true
	var result: Array = [false]
	var done: Array = [false]
	_confirmResolve = func(accepted: bool) -> void:
		result[0] = accepted
		done[0] = true
	while not done[0]:
		await get_tree().process_frame
	confirmPanel.visible = false
	_confirmResolve = Callable()
	return result[0]


func _resolveConfirm(accepted: bool) -> void:
	if _confirmResolve.is_valid():
		_confirmResolve.call(accepted)


# The card sits in a plain slot so it can be lifted and slid without the row's layout snapping it back.
func makeCard(choice:Dictionary, index: int, dimensions: Vector2 = cardSize) -> Control:
	var card_rarity: String = str(choice.get("card_rarity", choice.rarity))
	var rarityColor:Color = rarityColors.get(card_rarity, rarityColors.get(choice.rarity, rarityColors.common))
	var slot := Control.new()
	slot.add_to_group("ability_card_slots")
	slot.custom_minimum_size = dimensions
	slot.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var card:=Button.new()
	card.size = dimensions
	card.pivot_offset = dimensions * 0.5
	card.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	card.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var normal := makeAbilityCardStyle(card_rarity)
	var hover := makeAbilityCardStyle(card_rarity)
	hover.modulate_color = Color(1.2, 1.2, 1.2)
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
		margin.add_theme_constant_override("margin_"+side, 8)
	card.add_child(margin)

	var column:=VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_theme_constant_override("separation",1)
	margin.add_child(column)

	column.add_child(makeBanner(choice.name, rarityColor))
	column.add_child(makeIcon(choice.icon))

	var tag_text := str(choice.get("tag", String(choice.rarity).to_upper()))
	var tag := makeCardLabel(tag_text, rarityColor, 8)
	tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(tag)

	column.add_child(makePips(choice.level, choice.maxLevel, rarityColor))

	var description := makeCardLabel(choice.text, textColor, 8)
	description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	description.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	description.custom_minimum_size.x = dimensions.x - 16
	var description_margin := MarginContainer.new()
	description_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	description_margin.add_theme_constant_override("margin_top", 5)
	column.add_child(description_margin)
	description_margin.add_child(description)
	if choice.has("price_text"):
		var price_label := makeCardLabel(choice.price_text, choice.get("price_color", Color(1, 0.85, 0.5)), 8)
		price_label.name = "PriceLabel"
		price_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		column.add_child(price_label)

	if choice.rarity == "epic" or choice.rarity == "legendary" or bool(choice.get("is_secret", false)):
		var pulse := card.create_tween().set_loops()
		pulse.tween_property(normal, "modulate_color", Color(1.18, 1.12, 1.04), 0.5)
		pulse.tween_property(normal, "modulate_color", Color.WHITE, 0.5)
	UI_SHADOWS.add_card(card, normal)
	cards.append(card)
	return slot


func makeAbilityCardStyle(rarity: String) -> StyleBoxTexture:
	var style := StyleBoxTexture.new()
	style.texture = cardTextures.get(rarity, cardTextures.common)
	# Preserve the pixel-art corners when shop cards are narrower and taller.
	for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		style.set_texture_margin(side, 8.0)
	style.set_content_margin_all(8.0)
	return style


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
	banner.custom_minimum_size.y = 18
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_content_margin_all(2)
	# Keep long single-word names inside the narrower shop cards.
	style.set_content_margin(SIDE_LEFT, 0)
	style.set_content_margin(SIDE_RIGHT, 0)
	style.set_corner_radius_all(1)
	banner.add_theme_stylebox_override("panel", style)
	var label := makeCardLabel(text.to_upper(), wellBackground, 8)
	label.remove_theme_constant_override("outline_size")
	# Dark lettering on bright banners needs a lighter shadow to stay crisp.
	label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.3))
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
	# Reserve the icon's space without covering the rarity card artwork.
	well.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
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
	image.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	image.custom_minimum_size = sourceSize * iconScale
	image.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	image.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	image.modulate = icon.get("tint", Color.WHITE)
	well.add_child(image)

	UI_SHADOWS.add_texture(image)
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
	duckMusic()
	if confirmPanel:
		confirmPanel.visible = false
	_confirmResolve = Callable()
	for slot in cardRow.get_children():
		slot.queue_free()
	cards.clear()
	cardIds.clear()
	picking = false
	if skipButton:
		skipButton.disabled = true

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
	if not menu.visible:
		return
	for card in cards:
		if is_instance_valid(card):
			card.disabled = false
	if skipButton:
		skipButton.disabled = false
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
	if skipButton:
		skipButton.disabled = true

	var chosenId: String = cardIds[index]
	if leveling.would_replace_upgrade(chosenId):
		var accepted: bool = await _askReplaceUpgrade(chosenId)
		if not accepted:
			picking = false
			for card in cards:
				if is_instance_valid(card):
					card.disabled = false
			if skipButton:
				skipButton.disabled = false
			if index < cards.size() and is_instance_valid(cards[index]):
				cards[index].grab_focus()
			return

	var chosen := cards[index]
	var flash := ColorRect.new()
	flash.color = Color(1, 1, 1, 0.8)
	flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	chosen.add_child(flash)

	var outro := chosen.create_tween().set_parallel()
	outro.tween_property(flash, "color:a", 0.0, 0.2)
	for card in cards:
		if card != chosen:
			outro.tween_property(card, "modulate:a", 0.0, 0.15)
	await outro.finished
	leveling.choose(chosenId)


func skip() -> void:
	if picking or not menu.visible or (confirmPanel != null and confirmPanel.visible):
		return
	if skipButton != null and skipButton.disabled:
		return
	picking = true
	for card in cards:
		if is_instance_valid(card):
			card.disabled = true
	if skipButton:
		skipButton.disabled = true
	leveling.skip()


func closeMenu()->void:
	if confirmPanel:
		confirmPanel.visible = false
	_confirmResolve = Callable()
	restoreMusic()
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
	if not menu.visible or not event is InputEventKey or not event.pressed or event.echo:
		return
	if event.is_action_pressed("ui_cancel"):
		if confirmPanel != null and confirmPanel.visible:
			_resolveConfirm(false)
		else:
			skip()
		get_viewport().set_input_as_handled()
		return
	var index:int = event.physical_keycode - KEY_1
	if index>=0 and index < cards.size():
		pick(index)
		get_viewport().set_input_as_handled()


func makeCardLabel(text: String, color: Color, size: int = 8) -> Label:
	var label := makeLabel(text, color, size)
	label.add_theme_font_override("font", CARD_FONT)
	return label


func makeLabel(text:String, color: Color, size:int=8)->Label:
	var label := Label.new()
	UI_SHADOWS.apply_text(label)
	label.text=text
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiFonts.apply_text_font(label, size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color",Color(0.05, 0.02,0.02))
	label.add_theme_constant_override("outline_size", 2)
	return label


func duckMusic() -> void:
	if music_is_ducked:
		return

	music_bus_index = AudioServer.get_bus_index("music")
	if music_bus_index == -1:
		return

	music_volume_before_duck = AudioServer.get_bus_volume_db(music_bus_index)
	AudioServer.set_bus_volume_db(
		music_bus_index,
		music_volume_before_duck + linear_to_db(MUSIC_DUCK_LINEAR)
	)
	music_is_ducked = true


func restoreMusic() -> void:
	if not music_is_ducked or music_bus_index == -1:
		return

	AudioServer.set_bus_volume_db(music_bus_index, music_volume_before_duck)
	music_is_ducked = false
