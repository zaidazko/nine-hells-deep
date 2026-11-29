extends SceneTree

# Godot --headless --path . --script res://tests/shop_flow_check.gd
# Limbo -> shop (restore, stock, prices, buy, deny, replace) -> door -> Lust keeps purchases.

const CAPTURE_DIR := "user://"


func _initialize() -> void:
	_run.call_deferred()


func _tap(key: Key) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = key
	event.keycode = key
	event.pressed = true
	root.push_input(event)
	event = event.duplicate()
	event.pressed = false
	root.push_input(event)


func _capture(file_name: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(CAPTURE_DIR + file_name + ".png")


func _find_leveling(scene: Node) -> Node:
	for child in scene.get_children():
		if child.get_script() != null and String(child.get_script().resource_path).ends_with("leveling.gd"):
			return child
	return null


func _frames(count: int) -> void:
	for i in count:
		await process_frame


func _run() -> void:
	var rs: Node = root.get_node("RunState")
	rs.begin_run(0)

	# --- Beat Limbo with a small build and some coins.
	var limbo: Node = load("res://levels/limbo/limbo.tscn").instantiate()
	root.add_child(limbo)
	current_scene = limbo
	await _frames(2)
	var limbo_leveling := _find_leveling(limbo)
	limbo_leveling.grant("strength")
	limbo_leveling.grant("slash")
	limbo_leveling.grant("vitality")
	var limbo_player: Node = limbo.get_node("Player")
	limbo_player.coins = 15
	limbo_player.current_health = 4.0
	limbo_player.fire_cooldown = 0.2
	limbo_player._roll_cooldown_remaining = 1.0
	limbo_player._rare_cooldown_remaining = 1.0
	rs.enter_shop(limbo_leveling, limbo_player)
	assert(rs.in_shop and rs.has_pending_restore)
	change_scene_to_file(rs.SHOP_PATH)
	await _frames(4)

	# --- The shop restores the run.
	var shop: Node = current_scene
	assert(shop.scene_file_path == rs.SHOP_PATH)
	var player: CharacterBody2D = shop.player
	var leveling: Node = shop.leveling
	assert(player.coins == 15, "coins carried into the shop: %d" % player.coins)
	assert(is_equal_approx(player.max_health, 6.0))
	assert(is_equal_approx(player.current_health, player.max_health))
	assert(is_zero_approx(player.fire_cooldown))
	assert(is_zero_approx(player.get_roll_cooldown_remaining()))
	assert(is_zero_approx(player.get_rare_cooldown_remaining()))
	# Exercise the refill itself with live cooldowns, not just fresh scene defaults.
	player.current_health = 1.0
	player.fire_cooldown = 0.2
	player._roll_cooldown_remaining = 1.0
	player._rare_cooldown_remaining = 30.0
	player.refill_at_shop()
	assert(is_equal_approx(player.current_health, player.max_health))
	assert(is_zero_approx(player.fire_cooldown))
	assert(is_zero_approx(player.get_roll_cooldown_remaining()))
	assert(is_zero_approx(player.get_rare_cooldown_remaining()))
	assert(player.get_node("PlayerHUD/HealthLabel").text == "6/6")
	assert(leveling.upgradeLevels.get("strength", 0) == 1 and player.active_rare_id == "slash")
	assert(not rs.has_pending_restore and rs.stage_index == 0)
	assert(player.get_viewport().get_camera_2d() == shop.get_node("Camera2D"))

	# --- Random stock: four distinct offers, all rare or better, priced by rarity.
	var inventory = shop.inventory
	var prices := {"rare": 4, "epic": 8, "legendary": 12}
	for roll in 25:
		inventory.roll_stock()
		assert(inventory.offers.size() == 4)
		var seen := {}
		for i in inventory.offers.size():
			var id: String = inventory.offers[i]
			var rarity: String = leveling.upgrades[id].rarity
			assert(prices.has(rarity), "%s is %s" % [id, rarity])
			assert(inventory.price(i) == prices[rarity])
			assert(not seen.has(id))
			seen[id] = true

	# Fix the stock so the rest of the check is deterministic.
	inventory.offers.assign(["secondChance", "bloodRegen", "guardianShield", "explosiveShot"])
	inventory.sold.clear()

	# --- Walk up to the shopkeeper and open the shop.
	var keeper: Node = shop.get_node("ShopkeeperSpot/Shopkeeper")
	player.position = Vector2(224, 122)
	await physics_frame
	await _frames(2)
	assert(keeper.can_interact())
	_tap(KEY_E)
	await process_frame
	assert(keeper.dialog.visible and player.interaction_locked)
	keeper.talk_button.pressed.emit()
	assert(keeper.speech.visible and keeper.speech.text.length() > 2)
	keeper.open_shop_button.pressed.emit()
	var menu = keeper.shop_menu
	assert(menu.is_open() and not keeper.dialog.visible and player.interaction_locked)
	await create_timer(0.5).timeout
	assert(menu.cards.size() == 4)
	assert(menu.coinLabel.text == "15")
	await _capture("shop_cards")

	# --- Buy the legendary (12 of 15 coins).
	menu.pick(0)
	await create_timer(0.4).timeout
	assert(player.coins == 3, "legendary costs 12: %d" % player.coins)
	assert(player.has_second_chance and leveling.upgradeLevels.get("secondChance", 0) == 1)
	assert(menu.coinLabel.text == "3")
	assert(menu.cards[0].disabled and menu.cards[0].get_parent().has_node("Stamp"))
	# A sold card can't be bought again.
	menu.pick(0)
	await process_frame
	assert(player.coins == 3)

	# --- Can't afford the epic: refused, nothing charged.
	menu.pick(1)
	await process_frame
	assert(player.coins == 3 and leveling.upgradeLevels.get("bloodRegen", 0) == 0)
	assert(menu.hintLabel.text == "NEED 5 MORE COINS", menu.hintLabel.text)
	await _capture("shop_denied")

	# --- The rare would replace Slash: cancel first (free), then accept.
	player.coins = 10
	player.coins_changed.emit(player.coins)
	menu.pick(2)
	await process_frame
	assert(menu.confirmPanel.visible)
	assert(menu.confirmLabel.text.begins_with("Buying Guardian Shield will remove Slash"), menu.confirmLabel.text)
	await _capture("shop_replace_confirm")
	_tap(KEY_ESCAPE)
	await _frames(2)
	assert(not menu.confirmPanel.visible and menu.is_open())
	assert(player.coins == 10 and player.active_rare_id == "slash")
	menu.pick(2)
	await process_frame
	menu._resolveConfirm(true)
	await create_timer(0.4).timeout
	assert(player.coins == 6, "rare costs 4: %d" % player.coins)
	assert(player.active_rare_id == "guardianShield" and leveling.upgradeLevels.get("slash", 0) == 0)

	# Buying the epic now that it's affordable.
	menu.pick(3)
	await create_timer(0.4).timeout
	assert(player.coins == 6, "explosiveShot (8) must be refused with 6 coins")
	player.coins = 8
	player.coins_changed.emit(player.coins)
	menu.pick(3)
	await create_timer(0.4).timeout
	assert(player.coins == 0 and leveling.upgradeLevels.get("explosiveShot", 0) == 1)

	# --- Esc closes the shop and gives movement back.
	_tap(KEY_ESCAPE)
	await _frames(2)
	assert(not menu.is_open() and not keeper.dialog.visible and not player.interaction_locked)

	# --- The door leads on to Lust and keeps everything bought.
	var door: Node = shop.get_node("ExitSpot")
	assert(door.prompt.text == "[E] Descend to Lust", door.prompt.text)
	assert(not door.can_interact())
	player.position = Vector2(224, 196)
	await physics_frame
	await _frames(2)
	assert(door.can_interact() and door.prompt.visible)
	assert(not keeper.prompt.visible)
	await _capture("shop_door")
	_tap(KEY_E)
	await _frames(2)
	assert(player.interaction_locked, "player freezes while walking out")
	await create_timer(1.5).timeout

	var lust: Node = current_scene
	assert(lust.scene_file_path == "res://levels/lust/lust.tscn", lust.scene_file_path)
	assert(rs.stage_index == 1 and not rs.in_shop)
	var lust_leveling := _find_leveling(lust)
	var lust_player: Node = lust.get_node("Player")
	assert(lust_player.coins == 0)
	assert(lust_player.has_second_chance)
	assert(lust_player.active_rare_id == "guardianShield")
	assert(lust_leveling.upgradeLevels.get("strength", 0) == 1)
	assert(lust_leveling.upgradeLevels.get("explosiveShot", 0) == 1)
	assert(is_equal_approx(lust_player.explosion_damage_ratio, lust_leveling.upgrades.explosiveShot.values[0]))
	assert(is_equal_approx(lust_player.current_health, lust_player.max_health))
	assert(is_equal_approx(lust_player.max_health, 6.0))
	assert(is_zero_approx(lust_player.get_roll_cooldown_remaining()))
	assert(is_zero_approx(lust_player.get_rare_cooldown_remaining()))

	# --- After the final stage (Treachery) the door ends the run instead.
	rs.begin_run(8)
	rs.in_shop = true
	assert(rs.next_stage_name() == "")
	assert(rs.leave_shop(lust_leveling, lust_player) == "res://ui/main_menu.tscn")
	assert(rs.stage_index == 0 and not rs.in_shop)

	print("SHOP FLOW CHECK PASSED: restore, random rare+ stock, prices, buy, deny, replace, door -> Lust, final stage.")
	quit()
