extends SceneTree

## Mimics WaveController off-camera ring spawning for Fraud's false-city layout.

func _initialize() -> void:
	check.call_deferred()


func check() -> void:
	var map = load("res://levels/fraud/fraud.tscn").instantiate()
	root.add_child(map)
	current_scene = map
	await process_frame
	await process_frame
	var player: Node2D = map.get_node("Player")
	var camera: Camera2D = player.get_node_or_null("Camera2D")
	var spawn_rect: Rect2 = map.get("wave_rect").grow(-48.0)
	var samples: Array[Vector2] = [
		Vector2(1600, 1600), # plaza
		Vector2(1600, 560),  # courthouse
		Vector2(560, 1600),  # archive
		Vector2(2720, 1600), # market
		Vector2(1600, 2720), # tribunal
	]
	var shape := RectangleShape2D.new()
	shape.size = Vector2(48, 48)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var total := 0
	var ok := 0
	for center in samples:
		player.global_position = center
		if camera:
			camera.reset_smoothing()
			camera.global_position = center
			camera.force_update_scroll()
		await process_frame
		var half_view: Vector2 = player.get_viewport_rect().size * 0.5
		if camera != null:
			half_view /= camera.zoom
		var radius := maxf(half_view.x, half_view.y) + 160.0
		var visible_rect := Rect2(center - half_view, half_view * 2.0).grow(24.0)
		for _attempt in 40:
			total += 1
			var found := false
			for _try in 64:
				var candidate: Vector2 = center + Vector2.RIGHT.rotated(rng.randf() * TAU) * rng.randf_range(radius, radius + 220.0)
				if not spawn_rect.has_point(candidate):
					continue
				if visible_rect.has_point(candidate):
					continue
				var query := PhysicsShapeQueryParameters2D.new()
				query.shape = shape
				query.transform = Transform2D(0, candidate)
				query.collision_mask = 1 | 32 | 64 | 128
				if player.get_world_2d().direct_space_state.intersect_shape(query, 1).is_empty():
					found = true
					break
			if found:
				ok += 1
	var rate := float(ok) / float(total)
	print("FRAUD SPAWN ok=%d/%d rate=%.2f" % [ok, total, rate])
	assert(map.get_node("Architecture").get_used_cells().size() > 0)
	assert(map.get_node("Furniture").get_used_cells().size() > 0)
	assert(map.get_node("FurnitureBlockers").get_used_cells().size() > 0)
	assert(map.get_node_or_null("StormWind") == null)
	assert(rate >= 0.9, "spawn success below 90%%: %.2f" % rate)
	print("FRAUD SPAWN CHECK PASSED")
	map.queue_free()
	quit()
