extends SceneTree

## Vertical tower: off-camera spawns should land mostly above/below the player.

func _initialize() -> void:
	check.call_deferred()


func check() -> void:
	var map = load("res://levels/treachery/treachery.tscn").instantiate()
	root.add_child(map)
	current_scene = map
	await process_frame
	await process_frame
	var waves: Node = map.get_node("WaveController")
	var player: CharacterBody2D = map.get_node("Player")
	assert(waves.spawn_axis.is_equal_approx(Vector2(0, 1)))
	assert(waves.spawn_prefer_cutoff)
	assert(map.get_node_or_null("Player/Snowfall") != null or player.get_node_or_null("Snowfall") != null)
	assert(player.get_node_or_null("Snowfall") != null)
	assert(player.get_node_or_null("SnowDrift") != null)

	waves.start(player)
	await process_frame
	var north := 0
	var south := 0
	var ok := 0
	var total := 80
	player.velocity = Vector2(0, -120) # climbing north — cutoff should favor north
	for i in total:
		var at: Vector2 = waves._spawn_position()
		if at.x < INF:
			ok += 1
			if at.y < player.global_position.y:
				north += 1
			else:
				south += 1
	var rate := float(ok) / float(total)
	print("TREACHERY SPAWN ok=%d/%d rate=%.2f north=%d south=%d" % [ok, total, rate, north, south])
	assert(rate >= 0.9, "spawn success below 90%%: %.2f" % rate)
	assert(north > 0 and south > 0, "need both poles")
	# With northward travel, cutoff bias should favor ahead (north).
	assert(north >= south, "cutoff should prefer ahead of travel")
	print("TREACHERY SPAWN CHECK PASSED")
	map.queue_free()
	quit()
