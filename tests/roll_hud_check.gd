extends SceneTree

# Godot --headless --path . --script res://tests/roll_hud_check.gd
# Use a rendering driver and append -- --capture for a visual HUD check.


func _initialize() -> void:
	check.call_deferred()


func check() -> void:
	var stage := Node2D.new()
	root.add_child(stage)
	current_scene = stage
	var player = load("res://player/player.tscn").instantiate()
	stage.add_child(player)
	player.set_physics_process(false)
	var leveling = load("res://levels/leveling.gd").new()
	stage.add_child(leveling)
	leveling.setup(player)
	var hud = player.get_node("PlayerHUD")
	await process_frame
	assert(hud._roll_slot.visible)
	assert(not hud._rare_slot.visible)
	assert(hud._roll_slot.get_node("Well/Icon").texture.resource_path.ends_with("Blue2.png"))
	assert(hud._roll_slot.get_node("Key").text == "SPACE")
	assert(hud._roll_status.text == "RDY")
	assert(is_zero_approx(hud._roll_overlay.size.y))

	player._try_start_roll(Vector2.RIGHT)
	hud._refresh_roll_slot()
	assert(is_equal_approx(player.get_roll_cooldown_remaining(), player.roll_cooldown))
	assert(hud._roll_status.text == "2.0")
	assert(is_equal_approx(hud._roll_overlay.size.y, hud.SLOT_SIZE - 2))
	player._update_timers(1.0)
	hud._refresh_roll_slot()
	assert(is_equal_approx(hud._roll_overlay.size.y, (hud.SLOT_SIZE - 2) * 0.5))
	player._update_timers(1.0)
	hud._refresh_roll_slot()
	assert(hud._roll_status.text == "RDY")
	assert(is_zero_approx(hud._roll_overlay.size.y))

	leveling.apply("lightweight", 5)
	player._try_start_roll(Vector2.RIGHT)
	# Rank 5 = -37.5% CDR → 2.0 * 0.625 = 1.25s remaining after roll starts.
	assert(is_equal_approx(player.get_roll_cooldown_remaining(), 1.25))
	player._update_timers(0.625)
	hud._refresh_roll_slot()
	assert(is_equal_approx(hud._roll_overlay.size.y, (hud.SLOT_SIZE - 2) * 0.5))

	leveling.grant("freeze")
	player._rare_cooldown_remaining = 0.0
	player._try_freeze()
	hud._refresh_rare_slot(true)
	await process_frame
	assert(hud._rare_status.text == "20" or hud._rare_status.text == "20.0")
	assert(hud._roll_slot.visible and hud._rare_slot.visible)
	assert(not hud._roll_slot.get_global_rect().intersects(hud._rare_slot.get_global_rect()))
	assert(Rect2(Vector2.ZERO, root.get_visible_rect().size).encloses(hud._roll_slot.get_global_rect()))
	if OS.get_cmdline_user_args().has("--capture"):
		await RenderingServer.frame_post_draw
		assert(root.get_texture().get_image().save_png("res://.godot/roll_hud_freeze.png") == OK)

	leveling.grant("emergencyHeal")
	player.current_health = 1.0
	player._rare_cooldown_remaining = 0.0
	player._try_emergency_heal()
	hud._refresh_rare_slot(true)
	assert(hud._rare_name.text == "EMERGENCY HEAL")
	assert(hud._rare_status.text == "55")
	player._update_timers(player.roll_cooldown)
	hud._refresh_roll_slot()
	assert(hud._roll_status.text == "RDY")
	assert(hud._rare_status.text == "55")
	if OS.get_cmdline_user_args().has("--capture"):
		await RenderingServer.frame_post_draw
		assert(root.get_texture().get_image().save_png("res://.godot/roll_hud_heal.png") == OK)
	stage.queue_free()
	await process_frame
	print("ROLL HUD CHECK PASSED")
	quit()
