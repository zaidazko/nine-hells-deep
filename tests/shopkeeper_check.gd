extends SceneTree

## Exercises real keyboard input, range, modal movement, talk/open-shop choices,
## idle animation, and the round trip through the developer tools menu.
## Purchases and the exit door are covered by shop_flow_check.gd.
func _initialize() -> void:
	_run.call_deferred()


func _tap(key: Key, echo: bool = false) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = key
	event.keycode = key
	event.pressed = true
	event.echo = echo
	root.push_input(event)
	event = event.duplicate()
	event.pressed = false
	event.echo = false
	root.push_input(event)


func _capture(name: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("user://" + name + ".png")


func _run() -> void:
	var shop = load("res://levels/shop/shop_area.tscn").instantiate()
	root.add_child(shop)
	current_scene = shop
	await process_frame
	await physics_frame
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	await process_frame
	await process_frame
	assert(Input.mouse_mode == Input.MOUSE_MODE_VISIBLE, "Shop must restore a cursor hidden by a combat scene")
	var keeper = shop.get_node("ShopkeeperSpot/Shopkeeper")
	var player = shop.get_node("ShopPlayer")
	# Opened outside a run (developer tools): spending money, door back to the lab.
	assert(player.coins == shop.DEVELOPER_COINS)
	assert(shop.get_node("ExitSpot").prompt.text == "[E] Back to the lab")
	var sprite: AnimatedSprite2D = keeper.get_node("AnimatedSprite2D")
	assert(sprite.sprite_frames.get_animation_names() == PackedStringArray(["idle"]))
	assert(sprite.sprite_frames.get_frame_count("idle") == 6 and sprite.is_playing())
	assert(keeper.z_index < shop.get_node("Furniture").z_index)
	assert(not keeper.can_interact() and not keeper.prompt.visible)
	_tap(KEY_E)
	await process_frame
	assert(not keeper.dialog.visible, "E must do nothing outside interaction range")
	# Stand in front of the user's counter, measured from the collision shape/feet.
	player.position = Vector2(224, 122)
	await physics_frame
	await process_frame
	await process_frame
	assert(keeper.can_interact() and keeper.prompt.visible, "near=%s prompt=%s dialog=%s" % [keeper.can_interact(), keeper.prompt.visible, keeper.dialog.visible])
	await _capture("shopkeeper_near_preview")
	_tap(KEY_E)
	await process_frame
	assert(keeper.dialog.visible and player.interaction_locked)
	assert(keeper.speech.visible and keeper.GREETINGS.has(keeper.speech.text.trim_prefix("\"").trim_suffix("\"")))
	var first_greeting: String = keeper.speech.text
	assert(keeper.speech.visible_characters < keeper.speech.get_total_character_count())
	assert(not keeper.prompt.visible and Input.mouse_mode == Input.MOUSE_MODE_VISIBLE)
	assert(keeper.open_shop_button.text == "Open shop")
	assert(keeper.talk_button.text == "Talk to shop keeper")
	var before: Vector2 = player.position
	var animation_before := sprite.frame + sprite.frame_progress
	Input.action_press("move_right")
	await create_timer(0.2).timeout
	Input.action_release("move_right")
	assert(player.position == before and player.velocity == Vector2.ZERO)
	assert(sprite.frame + sprite.frame_progress != animation_before, "NPC must keep idling while menu is open")
	assert(keeper.speech.visible_characters > 0 and keeper.speech.visible_characters < keeper.speech.get_total_character_count(), "Greeting must reveal gradually")
	await create_timer(keeper.speech.get_total_character_count() * keeper.SECONDS_PER_CHARACTER).timeout
	assert(keeper.speech.visible_characters == keeper.speech.get_total_character_count(), "Greeting must finish typing")
	await _capture("shopkeeper_greeting_preview")
	keeper.talk_button.pressed.emit()
	assert(keeper.speech.visible_characters == 0, "Jokes must start typing from the beginning")
	assert(keeper.dialog.visible and keeper.speech.visible)
	assert(keeper.QUIPS.has(keeper.speech.text.trim_prefix("\"").trim_suffix("\"")))
	var first_quip: String = keeper.speech.text
	await create_timer(0.15).timeout
	assert(keeper.speech.visible_characters > 0 and keeper.speech.visible_characters < keeper.speech.get_total_character_count(), "Jokes must reveal gradually")
	keeper.talk_button.pressed.emit()
	assert(keeper.speech.text != first_quip, "Talking twice must not repeat the same line")
	assert(keeper.speech.visible_characters == 0, "New speech must cancel and restart the previous animation")
	# Open shop swaps the dialog for the cards; closing it returns to walking.
	keeper.open_shop_button.pressed.emit()
	assert(keeper.is_shop_open() and not keeper.dialog.visible and player.interaction_locked)
	await create_timer(0.5).timeout
	assert(keeper.speech.visible_characters == 0, "Opening the shop must stop hidden dialogue")
	assert(keeper.shop_menu.cards.size() == 4)
	assert(not keeper.prompt.visible, "Prompt must stay hidden under the shop")
	_tap(KEY_E)
	await process_frame
	assert(not keeper.is_shop_open() and not keeper.dialog.visible and not player.interaction_locked)
	_tap(KEY_E)
	await process_frame
	assert(keeper.dialog.visible and keeper.speech.visible and keeper.GREETINGS.has(keeper.speech.text.trim_prefix("\"").trim_suffix("\"")), "Reopened dialog must start a greeting")
	assert(keeper.speech.text != first_greeting, "Consecutive greetings must not repeat")
	_tap(KEY_E, true)
	await process_frame
	assert(keeper.dialog.visible, "Holding E must not repeatedly toggle the popup")
	await _capture("shopkeeper_menu_preview")
	_tap(KEY_ESCAPE)
	await process_frame
	assert(not keeper.dialog.visible and not player.interaction_locked and not paused)
	_tap(KEY_E)
	await process_frame
	assert(keeper.dialog.visible)
	_tap(KEY_E)
	await process_frame
	assert(not keeper.dialog.visible and not player.interaction_locked)
	Input.action_press("move_left")
	await create_timer(0.1).timeout
	Input.action_release("move_left")
	assert(player.position.x < before.x, "Movement must resume after closing the popup")
	# Leaving with 0 must also work with the interaction menu open.
	_tap(KEY_E)
	await process_frame
	assert(keeper.dialog.visible)
	_tap(KEY_0)
	await create_timer(1.2).timeout
	assert(current_scene.scene_file_path == "res://levels/developer/developer_arena.tscn")
	var arena = current_scene
	assert(arena.menu.visible, "0 should open the developer tools")
	var shop_button := arena.find_child("ShopRoomButton", true, false) as Button
	assert(shop_button != null and shop_button.visible)
	shop_button.pressed.emit()
	await create_timer(1.2).timeout
	assert(current_scene.scene_file_path == "res://levels/shop/shop_area.tscn")
	assert(not paused and not current_scene.get_node("ShopPlayer").interaction_locked)
	assert(not current_scene.get_node("ShopkeeperSpot/Shopkeeper").dialog.visible)
	print("SHOPKEEPER CHECK PASSED: idle, E range, talk, open shop, movement lock, close/reopen, developer room selection.")
	quit()
