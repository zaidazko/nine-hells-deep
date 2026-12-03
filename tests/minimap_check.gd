extends SceneTree

func _initialize() -> void:
	check.call_deferred()


func check() -> void:
	for path in [
		"res://levels/wrath/wrath.tscn",
		"res://levels/limbo/limbo.tscn",
		"res://levels/fraud/fraud.tscn",
		"res://levels/treachery/treachery.tscn",
		"res://levels/test_map.tscn",
	]:
		var map = load(path).instantiate()
		root.add_child(map)
		current_scene = map
		paused = true
		await process_frame
		var minimap = map.get_node("Player/PlayerHUD/Minimap")
		assert(minimap.visible and minimap.terrain != null)
		assert(minimap.world_bounds.size == Vector2(map.map_pixel_width, map.map_pixel_height))
		var player = map.get_node("Player")
		player.position = minimap.world_bounds.get_center()
		assert(minimap.player_map_position().distance_to(minimap.map_rect.get_center()) < 1.0)
		player.position = Vector2.ZERO
		assert(minimap.map_rect.has_point(minimap.player_map_position()))
		player.position = minimap.world_bounds.end
		assert(minimap.map_rect.has_point(minimap.player_map_position()))
		assert(minimap.portal == null)
		map._spawn_exit_portal()
		assert(minimap.portal == map.get_node("ExitPortal"))
		assert(minimap.map_rect.has_point(minimap._marker_position(minimap.portal)))
		var image: Image = minimap.terrain.get_image()
		assert(maxi(image.get_width(), image.get_height()) == 32)
		assert(minimap.position.y > map.get_node("Player/PlayerHUD/WaveCounters").position.y)
		var transparent_pixels := 0
		for x in image.get_width():
			for y in image.get_height():
				if image.get_pixel(x, y).a == 0:
					transparent_pixels += 1
		assert(transparent_pixels > 0, "Walkable areas must be transparent")
		if "test_map" not in path:
			var liquid_pixels := 0
			var obstacle_pixels := 0
			var lava_map: bool = "wrath" in path or "violence" in path or "heresy" in path
			var expected: Color = minimap.LAVA_COLOR if lava_map else minimap.WATER_COLOR
			for x in image.get_width():
				for y in image.get_height():
					var pixel := image.get_pixel(x, y)
					if pixel.is_equal_approx(expected):
						liquid_pixels += 1
					if pixel.is_equal_approx(minimap.WALL_COLOR):
						obstacle_pixels += 1
			assert(liquid_pixels > 0 and obstacle_pixels > 0)
			print(path, " liquid pixels: ", liquid_pixels, " obstacle pixels: ", obstacle_pixels)
			var tag: String = path.get_file().get_basename()
			image.save_png("user://minimap_%s.png" % tag)
		map.queue_free()
		await process_frame
		current_scene = null
		paused = false
	print("MINIMAP CHECKS PASSED")
	quit()
