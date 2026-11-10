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
	var leftover: Array = state_script.roll_offers(three, 3, rng)
	assert(leftover.size() == 1)
	assert(not three.has(leftover[0]))
	var others: Array = [three[1], three[2]]
	assert(state_script.reroll_id([], others, three[0], rng) == leftover[0])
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
