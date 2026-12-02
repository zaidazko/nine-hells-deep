extends SceneTree

# Godot --headless --path . --script res://tests/heresy_checkpoint_check.gd

class MockLeveling:
	var xp := 0
	var level := 1
	var pendingLevelUps := 0
	var upgradeLevels := {}
	var xp_multiplier := 1.0
	var _xp_fraction := 0.0
	var regenTimer := 0.0


class MockPlayer:
	var max_health := 5.0
	var current_health := 5.0
	var coins := 0
	var has_second_chance := false
	var _fireball_clock := 0.0
	var fireball_interval := 10.0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var waves = load("res://levels/wave_controller.gd").new()
	waves.map_tier = 5
	var chances: Dictionary = waves.spawn_chances()
	assert(is_equal_approx(chances["Swarmer"], 70.0))
	assert(is_equal_approx(chances["Demoness"], 15.0))
	assert(is_equal_approx(chances["Werewolf"], 15.0))
	assert(chances.size() == 3)

	var rs: Node = root.get_node("RunState")
	rs.begin_run(4)
	rs.in_shop = true
	rs.testing_mode = true
	var leveling = MockLeveling.new()
	leveling.level = 12
	leveling.xp = 3
	leveling.upgradeLevels = {"strength": 2, "explosiveShot": 1}
	var player = MockPlayer.new()
	player.coins = 17
	player.max_health = 8.0
	player.current_health = 6.0
	var label: String = rs.save_checkpoint_slot(0, leveling, player)
	assert(label.find("Wrath") >= 0, label)
	assert(rs.has_checkpoint_slot(0))
	rs.begin_run(0)
	assert(rs.load_checkpoint_slot(0))
	assert(rs.stage_index == 4)
	assert(rs.in_shop and rs.testing_mode and rs.has_pending_restore)
	assert(int(rs._snapshot["level"]) == 12)
	assert(int(rs._snapshot["coins"]) == 17)

	# Authored Heresy wave exports.
	var packed: PackedScene = load("res://levels/heresy/heresy.tscn")
	var state := packed.get_state()
	var found := false
	for i in state.get_node_count():
		if String(state.get_node_name(i)) != "WaveController":
			continue
		found = true
		var props := {}
		for p in state.get_node_property_count(i):
			props[String(state.get_node_property_name(i, p))] = state.get_node_property_value(i, p)
		assert(int(props["max_alive_start"]) == 100)
		assert(int(props["max_alive_end"]) == 120)
		assert(is_equal_approx(float(props["enemy_speed_multiplier"]), 0.28))
		assert(is_equal_approx(float(props["enemy_health_multiplier"]), 1.0))
		var by_type: Dictionary = props["enemy_health_by_type"]
		assert(is_equal_approx(float(by_type["Swarmer"]), 1.1))
		assert(is_equal_approx(float(by_type["Demoness"]), 1.2))
		assert(is_equal_approx(float(by_type["Werewolf"]), 1.5))
	assert(found)

	print("HERESY + CHECKPOINT CHECK PASSED")
	quit()
