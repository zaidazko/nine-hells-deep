extends SceneTree

# Godot --headless --path . --script res://tests/polish_run_check.gd

func _initialize() -> void:
	check.call_deferred()


func check() -> void:
	var rs: Node = root.get_node("RunState")
	rs.god_mode = false
	assert(is_equal_approx(rs.enemy_health_multiplier(), 1.0))
	rs.begin_run(1)
	assert(is_equal_approx(rs.enemy_health_multiplier(), 1.5))
	rs.begin_run(2)
	assert(is_equal_approx(rs.enemy_health_multiplier(), 2.0))
	assert(rs.next_stage_path() == "res://levels/greed/greed.tscn")
	rs.begin_run(8) # Treachery — final circle
	assert(is_equal_approx(rs.enemy_health_multiplier(), 5.0))
	assert(rs.next_stage_path() == "")
	rs.begin_run(0)
	assert(rs.next_stage_path() == "res://levels/lust/lust.tscn")
	assert(rs.STAGE_PATHS.size() == 9)

	var leveling_script = load("res://levels/leveling.gd")
	var player_scene = load("res://player/player.tscn")
	var leveling = leveling_script.new()
	var player = player_scene.instantiate()
	root.add_child(leveling)
	root.add_child(player)
	player.current_health = player.max_health
	leveling.setup(player)

	assert(is_equal_approx(leveling.GLOBAL_XP_RATE, 0.5796))
	# 5 XP raw * 0.5796 = 2 leveled XP at base multiplier (fraction carries).
	leveling.addXp(5)
	assert(leveling.xp == 2)
	assert(leveling.level == 1)

	leveling.grant("strength")
	leveling.grant("explosiveShot")
	leveling.grant("freeze")
	player.current_health = 3.0
	player.coins = 7
	var saved_max: float = player.max_health
	rs.capture(leveling, player)
	assert(rs.has_pending_restore)

	var leveling2 = leveling_script.new()
	var player2 = player_scene.instantiate()
	root.add_child(leveling2)
	root.add_child(player2)
	leveling2.setup(player2)
	rs.restore(leveling2, player2)

	assert(leveling2.xp == 2)
	assert(leveling2.upgradeLevels.get("strength", 0) == 1)
	assert(leveling2.upgradeLevels.get("explosiveShot", 0) == 1)
	assert(leveling2.upgradeLevels.get("freeze", 0) == 1)
	assert(player2.active_rare_id == "freeze")
	assert(is_equal_approx(player2.max_health, saved_max))
	assert(is_equal_approx(player2.current_health, 3.0))
	assert(player2.coins == 7)
	assert(not rs.has_pending_restore)

	var next: String = rs.advance_and_get_next_path()
	assert(next == "res://levels/lust/lust.tscn")
	assert(rs.stage_index == 1)
	assert(is_equal_approx(rs.enemy_health_multiplier(), 1.5))

	print("POLISH RUN CHECKS PASSED")
	quit()
