extends SceneTree

## Run with a display for screenshots/window/fullscreen checks; headless checks
## the same fonts, layouts, live switching and text transforms without captures.
const POLICY := preload("res://ui/pixel_fonts.gd")
const OUTPUT := "res://.godot/font_checks/"
var failures: Array[String] = []
var fonts: Node
var capture_enabled := false


func _initialize() -> void:
	_run.call_deferred()


func _check(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)
		push_error(message)


func _settle() -> void:
	for i in 4:
		await process_frame


func _capture(name: String) -> void:
	if not capture_enabled:
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OUTPUT + name + ".png")


func _audit(node: Node) -> void:
	if POLICY.is_text(node):
		var control := node as Control
		if (control is Button or control is Label) and control.text.is_empty():
			return
		var font_key := "normal_font" if control is RichTextLabel else "font"
		var size_key := "normal_font_size" if control is RichTextLabel else "font_size"
		var font := control.get_theme_font(font_key)
		var native := POLICY.native_size(font)
		var size := control.get_theme_font_size(size_key)
		var where := str(control.get_path())
		_check(native > 0, "Unmanaged font: " + where)
		if native > 0:
			_check(size % native == 0, "Non-native size %d for %s at %s" % [size, font.resource_path, where])
		var transform := control.get_global_transform_with_canvas()
		_check(transform.get_scale().is_equal_approx(Vector2.ONE), "Scaled text: " + where)
		_check(is_zero_approx(transform.get_rotation()), "Rotated text: " + where)
	for child in node.get_children(true):
		_audit(child)


func _inside(control: Control, message: String) -> void:
	_check(root.get_visible_rect().grow(1).encloses(control.get_global_rect()), message)


func _check_raster(font: Font, id: String) -> void:
	if not capture_enabled:
		return
	var viewport := SubViewport.new()
	viewport.size = Vector2i(448, 96)
	viewport.transparent_bg = true
	viewport.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var sample := Control.new()
	viewport.add_child(sample)
	var native := POLICY.native_size(font)
	sample.draw.connect(func():
		font.draw_string(sample.get_canvas_item(), Vector2(2, 20), "HAMBURGiv0123", HORIZONTAL_ALIGNMENT_LEFT, -1, native)
		font.draw_string(sample.get_canvas_item(), Vector2(2, 70), "HAMBURGiv0123", HORIZONTAL_ALIGNMENT_LEFT, -1, native * 2)
	)
	sample.queue_redraw()
	await _settle()
	await RenderingServer.frame_post_draw
	var raster := viewport.get_texture().get_image()
	raster.save_png(OUTPUT + id + "_raster.png")
	var small := raster.get_region(Rect2i(0, 0, 448, 32))
	var large := raster.get_region(Rect2i(0, 32, 448, 64))
	small = small.get_region(small.get_used_rect())
	large = large.get_region(large.get_used_rect())
	small.resize(small.get_width() * 2, small.get_height() * 2, Image.INTERPOLATE_NEAREST)
	_check(small.get_size() == large.get_size() and small.get_data() == large.get_data(), id + " 2x raster differs from integer nearest scaling")
	for y in raster.get_height():
		for x in raster.get_width():
			var alpha := raster.get_pixel(x, y).a
			if alpha != 0.0 and alpha != 1.0:
				_check(false, id + " has antialiased glyph edges")
				viewport.queue_free()
				return
	viewport.queue_free()


func _all_card_layouts(leveling: Node) -> void:
	var builder = load("res://ui/level_up_ui.gd").new()
	root.add_child(builder)
	for option in fonts.OPTIONS:
		fonts.selected_id = option.id
		fonts._apply_all(true)
		for shop_card in [false, true]:
			var scratch := Control.new()
			scratch.mouse_filter = Control.MOUSE_FILTER_IGNORE
			root.add_child(scratch)
			for id in leveling.upgrades:
				var data: Dictionary = leveling.upgrades[id]
				if shop_card and data.rarity == "common":
					continue
				for rank in data.text.size():
					var choice := {"name": data.name, "rarity": data.rarity, "icon": leveling.icon_for_upgrade(data), "level": rank + 1, "maxLevel": data.values.size(), "text": data.text[rank]}
					if shop_card:
						choice.price_text = "12 COINS"
					scratch.add_child(builder.makeCard(choice, 0, Vector2(104, 176) if shop_card else Vector2(120, 152)))
			await _settle()
			for card: Button in builder.cards:
				for label: Node in card.find_children("*", "Label", true, false):
					_check(card.get_global_rect().grow(1).encloses(label.get_global_rect()), "%s %s card overflow: %s" % [option.id, "shop" if shop_card else "level-up", label.text])
			scratch.free()
			builder.cards.clear()
		for id in ["strength", "guardianShield", "divineAscension"]:
			var data: Dictionary = leveling.upgrades[id]
			builder.cardRow.add_child(builder.makeCard({"name": data.name, "rarity": data.rarity, "icon": leveling.icon_for_upgrade(data), "level": 1, "maxLevel": data.values.size(), "text": data.text[0]}, 0))
		builder.menu.show()
		await _settle()
		_audit(builder.menu)
		_inside(builder.cardRow.get_parent(), option.id + " level-up menu overflow")
		await _capture(option.id + "_level_up")
		builder.menu.hide()
		for slot in builder.cardRow.get_children():
			slot.free()
		builder.cards.clear()
	builder.queue_free()


func _run() -> void:
	fonts = root.get_node("UiFonts")
	capture_enabled = DisplayServer.get_name() != "headless"
	DirAccess.make_dir_recursive_absolute(OUTPUT)
	var original_font: String = fonts.selected_id
	var original_size := root.size
	var original_mode := root.mode
	_check(root.content_scale_size == Vector2i(448, 252), "Base viewport changed")
	_check(root.content_scale_mode == Window.CONTENT_SCALE_MODE_VIEWPORT, "Must render into the low-resolution viewport")
	_check(root.content_scale_stretch == Window.CONTENT_SCALE_STRETCH_INTEGER, "Window scale must be integer")
	for option in fonts.OPTIONS:
		var font: FontFile = fonts._fonts[option.id]
		await _check_raster(font, option.id)
		_check(font.has_char(65) and font.has_char(97), option.id + " missing glyph cache")
		if font.fixed_size > 0:
			_check(font.fixed_size_scale_mode == TextServer.FIXED_SIZE_SCALE_INTEGER_ONLY, option.id + " fractional bitmap scaling")
			continue
		_check(font.antialiasing == TextServer.FONT_ANTIALIASING_NONE, option.id + " AA enabled")
		_check(font.hinting == TextServer.HINTING_NONE, option.id + " hinting enabled")
		_check(font.subpixel_positioning == TextServer.SUBPIXEL_POSITIONING_DISABLED, option.id + " fractional positioning")
		_check(font.oversampling == 1.0 and not font.generate_mipmaps and not font.multichannel_signed_distance_field, option.id + " filtering mismatch")
		_check(not font.allow_system_fallback and not font.keep_rounding_remainders, option.id + " fractional/fallback metrics")
		_check(POLICY.snap_size(font, 7) == POLICY.native_size(font), "Small size must use native grid")

	var main = load("res://ui/main_menu.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	for option in fonts.OPTIONS:
		# Exercise the real font-change path without persisting test preferences.
		fonts.selected_id = option.id
		fonts._apply_all(true)
		main._show_panel(main.main_panel)
		await _settle()
		_audit(main)
		await _capture(option.id + "_main")
		main._open_run_setup()
		await _settle()
		_inside(main.run_setup_panel, option.id + " stage selector overflow")
		for card: Button in main.stage_buttons:
			var title: Label = card.get_node("StageTitle")
			var preview: TextureRect = card.get_node("MapPreview")
			_check(title.get_global_rect().end.y <= preview.global_position.y, option.id + " stage title overlaps preview")
		await _capture(option.id + "_stages")
		main._open_options()
		await _settle()
		_inside(main.options_panel, option.id + " options overflow")
		await _capture(option.id + "_options")
	fonts._picker.show()
	await _settle()
	_audit(fonts._picker)
	await _capture("font_picker")
	fonts._picker.hide()
	main.queue_free()
	await _settle()
	for scene_path in ["res://ui/control_screen.tscn", "res://ui/intro_cutscene.tscn"]:
		var scene: Node = load(scene_path).instantiate()
		root.add_child(scene)
		for option in fonts.OPTIONS:
			fonts.selected_id = option.id
			fonts._apply_all(true)
			await _settle()
			_audit(scene)
			await _capture(option.id + "_" + scene_path.get_file().get_basename())
		scene.queue_free()
		await _settle()

	var shop = load("res://levels/shop/shop_area.tscn").instantiate()
	root.add_child(shop)
	current_scene = shop
	await _settle()
	var keeper = shop.get_node("ShopkeeperSpot/Shopkeeper")
	await _all_card_layouts(shop.leveling)
	# Deterministic stock includes one of the longest descriptions and names.
	shop.inventory.offers.assign(["divineAscension", "guardianShield", "secondChance", "explosiveShot"])
	shop.player.position = Vector2(224, 122)
	await physics_frame
	keeper.open_dialog()
	for line in keeper.GREETINGS + keeper.QUIPS:
		keeper._say(line)
		keeper._stop_speech()
		keeper.speech.visible_characters = -1
		await _settle()
		_check(keeper.speech.get_minimum_size().y <= keeper.speech.get_parent().size.y, "Dialogue overflow: " + line)
		_check(keeper.speech.get_global_rect().end.y <= keeper.open_shop_button.global_position.y, "Dialogue overlaps options")
	_audit(keeper.dialog)
	_audit(shop.player.get_node("PlayerHUD"))
	_audit(shop.get_node("ExitSpot"))
	await _capture("tiny5_dialogue")
	keeper.open_shop()
	await create_timer(0.5).timeout
	for option in fonts.OPTIONS:
		fonts.selected_id = option.id
		fonts._apply_all(true)
		keeper.shop_menu._rebuild_cards()
		await _settle()
		_audit(keeper.shop_menu.menu)
		_inside(keeper.shop_menu.cardRow, option.id + " shop cards overflow")
		for card: Button in keeper.shop_menu.cards:
			for label: Node in card.find_children("*", "Label", true, false):
				_check(card.get_global_rect().grow(1).encloses(label.get_global_rect()), option.id + " card label overflow: " + label.text)
		await _capture(option.id + "_cards")
	keeper.shop_menu.close_shop()
	var stats = load("res://ui/stats_panel.gd").new()
	root.add_child(stats)
	stats.bind(shop.leveling, shop.player)
	for option in fonts.OPTIONS:
		fonts.selected_id = option.id
		fonts._apply_all(true)
		stats._open_panel()
		await create_timer(0.2).timeout
		_audit(stats)
		_inside(stats._frame, option.id + " stats overflow")
		await _capture(option.id + "_stats")
		stats._close()
	stats.queue_free()
	var pause = load("res://ui/pause_menu.tscn").instantiate()
	root.add_child(pause)
	for option in fonts.OPTIONS:
		fonts.selected_id = option.id
		fonts._apply_all(true)
		pause._pause_game()
		await _settle()
		_audit(pause)
		_inside(pause.get_node("Center/Content"), option.id + " pause overflow")
		await _capture(option.id + "_pause")
		pause._open_options()
		await _settle()
		_inside(pause.get_node("Center/Content"), option.id + " pause options overflow")
		# Do not call _resume_game(), which saves user settings.
		pause.hide()
		paused = false
	pause.queue_free()
	await _settle()
	var hud = shop.player.get_node("PlayerHUD")
	hud.show_message("LEVEL CLEARED - THE GATE AWAITS")
	await _settle()
	_inside(hud.wave_message, "Long HUD message overflow")
	await _capture("hud_long_message")
	hud.hide_wave_message()
	hud.death_screen.show()
	await _settle()
	_inside(hud.get_node("DeathScreen/Center/Content"), "Death screen overflow")
	await _capture("death_screen")
	hud.death_screen.hide()
	var boss = load("res://ui/boss_bar.tscn").instantiate()
	root.add_child(boss)
	boss.root.show()
	boss.name_label.text = "BLACK KNIGHT"
	var damage = load("res://ui/damage_number.tscn").instantiate()
	shop.add_child(damage)
	damage.global_position = shop.player.global_position
	damage.setup(12.5)
	await _settle()
	_audit(boss)
	_audit(damage)
	await _capture("boss_and_damage_text")
	boss.queue_free()
	keeper.open_dialog()
	if capture_enabled:
		for window_size in [Vector2i(448, 252), Vector2i(896, 504), Vector2i(1000, 700), Vector2i(1344, 756)]:
			root.size = window_size
			await _settle()
			var scale := root.get_screen_transform().get_scale()
			_check(scale.is_equal_approx(scale.round()), "Fractional screen scale at " + str(window_size))
			_inside(keeper.dialog.find_child("DialogueLayout", true, false), "Dialogue outside resized viewport")
			await _capture("window_%dx%d" % [window_size.x, window_size.y])
		if OS.get_cmdline_user_args().has("--fullscreen"):
			root.mode = Window.MODE_FULLSCREEN
			await create_timer(0.3).timeout
			var scale := root.get_screen_transform().get_scale()
			_check(scale.is_equal_approx(scale.round()), "Fractional fullscreen scale")
			await _capture("fullscreen")
			root.mode = original_mode
		root.size = original_size
	fonts.selected_id = original_font
	fonts._apply_all(true)
	shop.queue_free()
	await _settle()
	var lab = load("res://levels/developer/developer_arena.tscn").instantiate()
	root.add_child(lab)
	current_scene = lab
	for option in fonts.OPTIONS:
		fonts.selected_id = option.id
		fonts._apply_all(true)
		await _settle()
		_audit(lab)
		_inside(lab.menu, option.id + " developer tools overflow")
		await _capture(option.id + "_developer")
	paused = false
	lab.queue_free()
	fonts.selected_id = original_font
	fonts._apply_all(true)
	await _settle()
	if failures.is_empty():
		print("PIXEL FONT CHECK PASSED: imports, 4 font choices, live switching, menus, shop, HUD, stats, pause and integer window scaling.")
	else:
		print("PIXEL FONT CHECK FAILED: %d issues" % failures.size())
	quit(0 if failures.is_empty() else 1)
