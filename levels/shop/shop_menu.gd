extends "res://ui/level_up_ui.gd"

## The shopkeeper's wares: the level-up ability cards, but each one costs coins.
## Every card can be bought once; the stock is not restocked during a visit.

signal closed

## Four cards plus gaps must fit the 448px-wide viewport.
const SHOP_CARD_SIZE := Vector2(104, 176)
const CARD_GAP := 4
const GOLD := Color(1, 0.85, 0.5)
const DENY_COLOR := Color(1.0, 0.42, 0.36)
const HINT_TEXT := "CLICK OR 1-4 TO BUY"
const STATUS_TIME := 1.6
const COIN_ICON := preload("res://pickups/coin_icon.tres")

var inventory
var coinLabel: Label
var leaveButton: Button
var rerollButton: Button
var _statusToken := 0


func _ready() -> void:
	super._ready()
	confirmVerb = "Buying"


func bind_inventory(newInventory) -> void:
	inventory = newInventory
	leveling = inventory.leveling
	inventory.player.coins_changed.connect(_on_coins_changed)


func is_open() -> bool:
	return menu.visible


func buildMenu() -> void:
	var menuLayer := CanvasLayer.new()
	menuLayer.layer = 115
	add_child(menuLayer)

	menu = Control.new()
	menu.name = "ShopMenu"
	menu.set_anchors_preset(Control.PRESET_FULL_RECT)
	menu.visible = false
	menuLayer.add_child(menu)

	var dim := ColorRect.new()
	dim.color = Color(0.04, 0.03, 0.07, 0.72)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	menu.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	menu.add_child(center)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	center.add_child(column)

	var header := HBoxContainer.new()
	column.add_child(header)
	var title := makeLabel("THE GRIM BAZAAR", GOLD, 8)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	var coinIcon := TextureRect.new()
	coinIcon.texture = COIN_ICON
	coinIcon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	coinIcon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	coinIcon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	coinIcon.custom_minimum_size = Vector2(8, 8)
	coinIcon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	header.add_child(coinIcon)
	UI_SHADOWS.add_texture(coinIcon)
	coinLabel = makeLabel("0", GOLD, 8)
	coinLabel.name = "CoinLabel"
	header.add_child(coinLabel)

	cardRow = HBoxContainer.new()
	cardRow.add_theme_constant_override("separation", CARD_GAP)
	cardRow.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_child(cardRow)

	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 6)
	column.add_child(footer)
	hintLabel = makeLabel(HINT_TEXT, Color(0.75, 0.75, 0.82), 8)
	hintLabel.name = "StatusLabel"
	hintLabel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hintLabel.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	footer.add_child(hintLabel)
	rerollButton = Button.new()
	rerollButton.name = "RerollButton"
	rerollButton.text = "REROLL (%d)" % (
		inventory.next_reroll_cost if inventory != null else 2
	)
	rerollButton.focus_mode = Control.FOCUS_ALL
	_styleConfirmButton(rerollButton, rarityColors.rare)
	rerollButton.custom_minimum_size = Vector2(88, 20)
	rerollButton.pressed.connect(_reroll_stock)
	footer.add_child(rerollButton)
	leaveButton = Button.new()
	leaveButton.name = "LeaveButton"
	leaveButton.text = "LEAVE"
	leaveButton.focus_mode = Control.FOCUS_ALL
	_styleConfirmButton(leaveButton, rarityColors.common)
	leaveButton.custom_minimum_size = Vector2(64, 20)
	leaveButton.pressed.connect(close_shop)
	footer.add_child(leaveButton)

	_build_confirmation(menu)


func open() -> void:
	if inventory == null or menu.visible:
		return
	_confirmResolve = Callable()
	confirmPanel.visible = false
	picking = false
	_rebuild_cards()
	_on_coins_changed(inventory.player.coins)
	_set_status(HINT_TEXT if not inventory.offers.is_empty() else "SOLD OUT", Color(0.75, 0.75, 0.82))
	menu.visible = true
	# The header shows the coins; the HUD's bars would collide with it.
	setHudVisible(false)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

	_set_cards_interactive(false)
	leaveButton.disabled = true
	if rerollButton != null:
		rerollButton.disabled = true
		_refresh_reroll_button()
	for i in cards.size():
		var card := cards[i]
		card.position.y = 24.0
		card.modulate.a = 0.0
		var slide := card.create_tween().set_parallel()
		slide.tween_property(card, "position:y", 0.0, 0.22).set_delay(i * 0.06).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		slide.tween_property(card, "modulate:a", 1.0, 0.15).set_delay(i * 0.06)
	# Stops the click that opened the shop from also buying a card.
	await get_tree().create_timer(inputDelay).timeout
	if not menu.visible:
		return
	_set_cards_interactive(true)
	leaveButton.disabled = false
	if rerollButton != null:
		rerollButton.disabled = false
	_focus_from(0)


func close_shop() -> void:
	if not menu.visible:
		return
	if confirmPanel.visible:
		_resolveConfirm(false)
	menu.visible = false
	setHudVisible(true)
	get_viewport().gui_release_focus()
	closed.emit()


func _refresh_reroll_button() -> void:
	if rerollButton == null or inventory == null:
		return
	rerollButton.text = "REROLL (%d)" % inventory.next_reroll_cost


func _reroll_stock() -> void:
	if picking or inventory == null or not menu.visible:
		return
	if confirmPanel.visible:
		_resolveConfirm(false)
	var cost: int = inventory.next_reroll_cost
	var reason: String = inventory.reroll()
	if not reason.is_empty():
		if reason == "NOT ENOUGH COINS":
			var short: int = cost - int(inventory.player.coins)
			reason = "NEED %d MORE COIN%s" % [short, "" if short == 1 else "S"]
		_set_status(reason, DENY_COLOR, STATUS_TIME)
		sfx.play("menuClick")
		return
	sfx.play("levelUp")
	_rebuild_cards()
	_set_cards_interactive(true)
	_refresh_reroll_button()
	_set_status("REROLLED!", GOLD, STATUS_TIME)
	_focus_from(0)


func pick(index: int) -> void:
	if picking or index < 0 or index >= cards.size() or cards[index].disabled:
		return
	var reason: String = inventory.unavailable_reason(index)
	if not reason.is_empty():
		_deny(index, reason)
		return

	picking = true
	var id: String = cardIds[index]
	if leveling.would_replace_upgrade(id):
		var accepted: bool = await _askReplaceUpgrade(id)
		if not accepted or not menu.visible:
			picking = false
			_focus_from(index)
			return

	reason = inventory.purchase(index, true)
	if not reason.is_empty():
		picking = false
		_deny(index, reason)
		return

	sfx.play("levelUp")
	var bought := cards[index]
	var flash := ColorRect.new()
	flash.color = Color(1, 1, 1, 0.8)
	flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	bought.add_child(flash)
	var outro := bought.create_tween().set_parallel()
	outro.tween_property(flash, "color:a", 0.0, 0.2)
	await outro.finished

	# Prices, ranks and affordability of the other cards can all change after a purchase.
	_rebuild_cards()
	_set_cards_interactive(menu.visible)
	picking = false
	_set_status("BOUGHT %s!" % String(leveling.upgrades[id].name).to_upper(), GOLD, STATUS_TIME)
	if menu.visible:
		_focus_from(index)


func _rebuild_cards() -> void:
	for slot in cardRow.get_children():
		cardRow.remove_child(slot)
		slot.queue_free()
	cards.clear()
	cardIds.clear()
	for i in inventory.offers.size():
		var choice: Dictionary = inventory.choice(i)
		var reason: String = inventory.unavailable_reason(i)
		choice.price_text = "%d COINS" % inventory.price(i)
		choice.price_color = DENY_COLOR if reason == "NOT ENOUGH COINS" else GOLD
		cardRow.add_child(makeCard(choice, i, SHOP_CARD_SIZE))
		cardIds.append(choice.id)
		if reason == "SOLD" or reason == "MAX RANK":
			_stamp(cards[i], reason)


## Sold-out and maxed cards stay in the row, dimmed, under a stamp.
func _stamp(card: Button, text: String) -> void:
	card.set_meta("unavailable", true)
	card.modulate = Color(0.35, 0.35, 0.4)
	var stamp := makeLabel(text, DENY_COLOR, 8 if text.length() > 4 else 16)
	stamp.name = "Stamp"
	stamp.remove_theme_constant_override("outline_size")
	stamp.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stamp.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var badge := StyleBoxFlat.new()
	badge.bg_color = Color(0.1, 0.03, 0.04, 0.92)
	badge.border_color = DENY_COLOR
	badge.set_border_width_all(2)
	badge.set_corner_radius_all(2)
	badge.set_content_margin_all(5)
	stamp.add_theme_stylebox_override("normal", badge)
	card.get_parent().add_child(stamp)
	# Keep the stamp on the pixel grid; rotating text distorts its glyphs.
	stamp.size = stamp.get_combined_minimum_size()
	stamp.position = ((SHOP_CARD_SIZE - stamp.size) * 0.5).round()
	stamp.pivot_offset = stamp.size * 0.5


## Unaffordable cards stay clickable so the player is told why they can't buy them.
func _set_cards_interactive(enabled: bool) -> void:
	for card in cards:
		if is_instance_valid(card):
			card.disabled = not enabled or card.has_meta("unavailable")


func _focus_from(index: int) -> void:
	for offset in cards.size():
		var card := cards[(index + offset) % cards.size()]
		if is_instance_valid(card) and not card.disabled:
			card.grab_focus()
			return
	if rerollButton != null and not rerollButton.disabled:
		rerollButton.grab_focus()
		return
	leaveButton.grab_focus()


func _deny(index: int, reason: String) -> void:
	sfx.play("menuClick")
	if reason == "NOT ENOUGH COINS":
		var short: int = inventory.price(index) - int(inventory.player.coins)
		reason = "NEED %d MORE COIN%s" % [short, "" if short == 1 else "S"]
	_set_status(reason, DENY_COLOR, STATUS_TIME)
	var card := cards[index]
	var shake := card.create_tween()
	for step in [-3.0, 3.0, -2.0, 0.0]:
		shake.tween_property(card, "position:x", step, 0.04)


func _set_status(text: String, color: Color, duration: float = 0.0) -> void:
	_statusToken += 1
	var token := _statusToken
	hintLabel.text = text
	hintLabel.add_theme_color_override("font_color", color)
	if duration <= 0.0:
		return
	await get_tree().create_timer(duration).timeout
	if token == _statusToken and is_instance_valid(hintLabel):
		var soldOut: bool = inventory != null and inventory.sold.size() >= inventory.offers.size()
		_set_status("SOLD OUT" if soldOut else HINT_TEXT, Color(0.75, 0.75, 0.82))


func _on_coins_changed(total: int) -> void:
	if coinLabel != null:
		coinLabel.text = str(total)


func _unhandled_input(event: InputEvent) -> void:
	if not menu.visible or not event is InputEventKey or not event.pressed or event.echo:
		return
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("interact"):
		if confirmPanel.visible:
			_resolveConfirm(false)
		else:
			close_shop()
		get_viewport().set_input_as_handled()
		return
	var index: int = event.physical_keycode - KEY_1
	if index >= 0 and index < cards.size() and not confirmPanel.visible:
		pick(index)
		get_viewport().set_input_as_handled()
