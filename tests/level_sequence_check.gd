extends SceneTree

# Godot --headless --path . --script res://tests/level_sequence_check.gd

func _initialize() -> void:
	check.call_deferred()


func check() -> void:
	var rs: Node = root.get_node("RunState")
	rs.god_mode = false
	rs.begin_run(0)

	var packed: PackedScene = load("res://levels/limbo/limbo.tscn")
	var limbo: Node = packed.instantiate()
	root.add_child(limbo)
	await process_frame
	await process_frame

	var leveling: Node = null
	for child in limbo.get_children():
		if child.get_script() != null and String(child.get_script().resource_path).ends_with("leveling.gd"):
			leveling = child
			break
	assert(leveling != null)

	leveling.grant("strength")
	leveling.grant("freeze")
	var player: Node = limbo.get_node("Player")
	player.coins = 11
	player.current_health = 4.0

	# Bypass the 3s wait: capture + advance like the map would after clear.
	rs.capture(leveling, player)
	var next: String = rs.advance_and_get_next_path()
	assert(next == "res://levels/lust/lust.tscn")
	assert(rs.stage_index == 1)
	assert(rs.has_pending_restore)

	limbo.queue_free()
	await process_frame

	var lust: Node = load(next).instantiate()
	root.add_child(lust)
	await process_frame
	await process_frame

	var leveling2: Node = null
	for child in lust.get_children():
		if child.get_script() != null and String(child.get_script().resource_path).ends_with("leveling.gd"):
			leveling2 = child
			break
	assert(leveling2 != null)
	var player2: Node = lust.get_node("Player")
	assert(leveling2.upgradeLevels.get("strength", 0) == 1)
	assert(leveling2.upgradeLevels.get("freeze", 0) == 1)
	assert(player2.active_rare_id == "freeze")
	assert(player2.coins == 11)
	assert(is_equal_approx(player2.current_health, 4.0))
	assert(is_equal_approx(rs.enemy_health_multiplier(), 1.5))
	assert(not rs.has_pending_restore)

	print("LEVEL SEQUENCE CHECKS PASSED")
	quit()
