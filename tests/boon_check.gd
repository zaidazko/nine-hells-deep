extends SceneTree

# Godot --headless --path . --script res://tests/boon_check.gd

func _initialize() -> void:
	check.call_deferred()


func check() -> void:
	var state_script: Script = load("res://player/boon_state.gd")
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var three: Array = state_script.roll_offers([], 3, rng)
	assert(three.size() == 3)
	var seen := {}
	for id in three:
		assert(not seen.has(id))
		seen[id] = true
		assert(state_script.BOONS[id].buff != "")
		assert(state_script.BOONS[id].curse != "")
	var leftover: Array = state_script.roll_offers(three, 20, rng)
	assert(leftover.size() == state_script.BOONS.size() - 3)
	var others: Array = [three[1], three[2]]
	var nxt: String = state_script.reroll_id([], others, three[0], rng, three)
	assert(leftover.has(nxt))
	assert(not three.has(nxt))
	assert(state_script.reroll_id(leftover, others, three[0], rng) == "")
	assert(not state_script.has_alternative(leftover, others, three[0]))

	var map := Node2D.new()
	root.add_child(map)
	current_scene = map
	var player: Node = load("res://player/player.tscn").instantiate()
	map.add_child(player)
	await process_frame

	var state: Node = player.get_node("BoonState")
	var hp: float = player.max_health
	state.grant("styxBargain")
	assert(is_equal_approx(player.max_health, hp - 1.0))
	assert(not player.get_collision_mask_value(7))
	assert(is_equal_approx(player.boon_speed_mult, 0.88))
	state.grant("styxBargain")
	assert(is_equal_approx(player.max_health, hp - 1.0))

	var restored: Node = load("res://player/player.tscn").instantiate()
	map.add_child(restored)
	await process_frame
	restored.max_health = player.max_health
	restored.current_health = player.max_health
	restored.get_node("BoonState").restore_owned(["styxBargain"], 12.0)
	assert(is_equal_approx(restored.max_health, player.max_health))
	assert(is_equal_approx(restored.temp_buff_remaining, 12.0))
	assert(not restored.get_collision_mask_value(7))

	state.grant("glassSoul")
	var before: float = player.current_health
	player.take_damage(1.0)
	assert(is_equal_approx(player.current_health, before - 2.0))

	state.grant("secondEye")
	assert(player.get_node_or_null("SecondEye") != null)
	assert(is_equal_approx(player.boon_fire_rate_mult, 0.65))
	assert(is_equal_approx(player.effective_fire_rate(), player.fire_rate * 0.65))
	state.grant("firePact")
	assert(state.owned.size() == 4)

	player.global_position = Vector2(80, 80)
	load("res://levels/boon_chest.gd").scatter(map, player, Rect2(0, 0, 2400, 2400))
	var chests := get_nodes_in_group("boon_chests")
	assert(chests.size() == 3, "expected 3 chests, got %d" % chests.size())
	for chest in chests:
		assert(chest.global_position.distance_to(player.global_position) >= 200.0)

	var leveling: Node = load("res://levels/leveling.gd").new()
	map.add_child(leveling)
	leveling.setup(player)
	leveling.grant("leaper")
	assert(is_equal_approx(player.roll_distance_ratio(), 1.15))
	player._roll_time_remaining = 0.2
	player._roll_direction = Vector2.RIGHT
	player.global_position = Vector2(400, 80)
	state._trail_mark = Vector2.INF
	state._physics_process(0.016)
	var first_flame := _latest_flame(map)
	assert(first_flame != null)
	assert(is_equal_approx(first_flame._reach, 12.0 * 1.15))
	player.global_position = Vector2(460, 80)
	state._physics_process(0.016)
	assert(_flame_count(map) >= 5)
	state.grant("crackedAnkle")
	assert(is_equal_approx(player.roll_distance_ratio(), 1.15 * 0.7))
	state.grant("ashenLeap")
	assert(is_equal_approx(player.roll_distance_ratio(), 1.15 * 0.7 * 1.4))

	for id in state_script.BOONS:
		state.grant(str(id))
	assert(state.owned.size() == state_script.BOONS.size())
	var menu: Node = load("res://ui/boon_menu.gd").new()
	map.add_child(menu)
	menu.open(player)
	assert(menu._offers.is_empty())
	var level_before: int = leveling.level
	menu.take_spark()
	assert(leveling.level > level_before)
	assert(is_equal_approx(player.temp_buff_remaining, state_script.SPARK_TIME))
	assert(is_equal_approx(player.temp_speed_mult, state_script.SPARK_SPEED))
	assert(not paused)

	var fresh: Node = load("res://player/player.tscn").instantiate()
	map.add_child(fresh)
	await process_frame
	var menu2: Node = load("res://ui/boon_menu.gd").new()
	map.add_child(menu2)
	menu2.open(fresh)
	assert(menu2._offers.size() == 3)
	var first: String = menu2._offers[0]
	menu2.reroll_slot(0)
	assert(menu2._offers[0] != first)
	assert(menu2._offers[0] != menu2._offers[1])
	assert(menu2._offers[0] != menu2._offers[2])
	menu2.reroll_slot(1)
	assert(menu2._offers[1] != first)
	assert(menu2._offers[1] != menu2._offers[0])
	assert(menu2._offers[1] != menu2._offers[2])
	assert(menu2._spent.has(0))
	var rolled: String = menu2._offers[0]
	menu2.reroll_slot(0)
	assert(menu2._offers[0] == rolled)
	var taken: String = menu2._offers[1]
	menu2.take_slot(1)
	assert(fresh.get_node("BoonState").owned.has(taken))

	var rs: Node = root.get_node("RunState")
	rs.capture(leveling, player)
	assert(rs._snapshot.boon_ids.has("glassSoul"))
	assert(rs._snapshot.boon_ids.has("firePact"))

	print("BOON CHECKS PASSED")
	quit()


func _flame_count(map: Node) -> int:
	var count := 0
	for child in map.get_children():
		var script: Script = child.get_script()
		if script != null and str(script.resource_path).ends_with("fire_patch.gd"):
			count += 1
	return count


func _latest_flame(map: Node) -> Node:
	var found: Node = null
	for child in map.get_children():
		var script: Script = child.get_script()
		if script != null and str(script.resource_path).ends_with("fire_patch.gd"):
			found = child
	return found
