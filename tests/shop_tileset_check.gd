extends SceneTree

## Checks atlas coverage, exact PNG cuts, patterns, and actual physics in the example.
func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var tiles := load("res://levels/shop/shop_tileset.tres") as TileSet
	assert(tiles.tile_size == Vector2i(16, 16))
	assert(tiles.get_source_count() >= 10)
	var manifest: Array = JSON.parse_string(FileAccess.get_file_as_string("res://assets/tiles/shop/cut_tiles/manifest.json"))
	var medieval_manifest: Array = JSON.parse_string(FileAccess.get_file_as_string("res://assets/tiles/shop/cut_tiles/medieval_dev_essentials/manifest.json"))
	assert(medieval_manifest.size() == 384)
	manifest.append_array(medieval_manifest)
	var count := 0
	for source_index in tiles.get_source_count():
		var source_id := tiles.get_source_id(source_index)
		if source_id > 9:
			continue # User-created sources are independent of the imported packs.
		var source := tiles.get_source(source_id) as TileSetAtlasSource
		var image := source.texture.get_image()
		for y in image.get_height() / 16:
			for x in image.get_width() / 16:
				var nonempty := not image.get_region(Rect2i(x * 16, y * 16, 16, 16)).is_invisible()
				if source_id == 9 and Rect2i(0, 11, 14, 5).has_point(Vector2i(x, y)):
					nonempty = false
				assert(source.has_tile(Vector2i(x, y)) == nonempty)
		count += source.get_tiles_count()
	assert(count == 790 and manifest.size() == count)
	for entry in manifest:
		var image := Image.new()
		assert(image.load_png_from_buffer(FileAccess.get_file_as_bytes(entry.sheet)) == OK)
		var region := image.get_region(Rect2i(int(entry.atlas[0]) * 16, int(entry.atlas[1]) * 16, 16, 16))
		var cut := Image.new()
		assert(cut.load_png_from_buffer(FileAccess.get_file_as_bytes(entry.png)) == OK)
		region.convert(Image.FORMAT_RGBA8)
		cut.convert(Image.FORMAT_RGBA8)
		assert(cut.get_size() == Vector2i(16, 16) and cut.get_data() == region.get_data())
	assert(tiles.get_patterns_count() >= 136)
	for i in tiles.get_patterns_count():
		var pattern := tiles.get_pattern(i)
		for cell in pattern.get_used_cells():
			var source := tiles.get_source(pattern.get_cell_source_id(cell)) as TileSetAtlasSource
			assert(source.has_tile(pattern.get_cell_atlas_coords(cell)))
			assert(pattern.get_cell_alternative_tile(cell) == 0)
	var blank := load("res://levels/shop/shop_area.tscn").instantiate() as Node2D
	for child in blank.get_children():
		if child is TileMapLayer:
			# The user's shop may already be painted; never require it to stay blank.
			if child.name != "Blockers":
				assert(child.tile_set == tiles, "Visual layers must share the external TileSet")
	root.add_child(blank)
	await physics_frame
	await physics_frame
	var blank_space := blank.get_world_2d().direct_space_state
	for end in [Vector2(0, 136), Vector2(448, 136), Vector2(224, 0), Vector2(224, 280)]:
		var perimeter_ray := PhysicsRayQueryParameters2D.create(Vector2(224, 136), end, 1)
		assert(not blank_space.intersect_ray(perimeter_ray).is_empty(), "All four room edges must block movement")
	var camera := blank.get_node("Camera2D") as Camera2D
	var camera_position := camera.global_position
	blank.get_node("PreviewPlayer").position += Vector2(16, 0)
	assert(camera.global_position == camera_position, "Shop camera must stay fixed")
	assert(camera_position == Vector2(224, 136))
	blank.queue_free()
	await physics_frame
	var example := load("res://levels/shop/shop_example.tscn").instantiate() as Node2D
	root.add_child(example)
	await physics_frame
	await physics_frame
	assert(example.get_node("Blockers").self_modulate.a == 0.0)
	assert(example.get_node("Blockers").collision_enabled)
	assert(example.get_node("PreviewPlayer").position == example.get_node("PlayerSpawn").position)
	var space := example.get_world_2d().direct_space_state
	var wall_ray := PhysicsRayQueryParameters2D.create(Vector2(80, 100), Vector2(80, 30), 1)
	assert(not space.intersect_ray(wall_ray).is_empty(), "Top wall must stop movement")
	var floor_ray := PhysicsRayQueryParameters2D.create(Vector2(80, 160), Vector2(160, 160), 1)
	assert(space.intersect_ray(floor_ray).is_empty(), "Floor must stay walkable")
	# Optional visual QA when launched with a rendering display driver.
	if DisplayServer.get_name() != "headless":
		await process_frame
		await RenderingServer.frame_post_draw
		var screenshot := root.get_texture().get_image()
		assert(screenshot.get_pixel(0, 0) == Color.BLACK, "Outside the room must be black")
		screenshot.save_png("user://shop_example_preview.png")
	example.queue_free()
	await process_frame
	print("SHOP CHECK PASSED: tiles, patterns, blank layout, four solid room edges, fixed camera, and example collisions.")
	quit()
