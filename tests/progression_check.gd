extends SceneTree

var completions := 0

func _initialize() -> void:
	check.call_deferred()


func check() -> void:
	var controller = load("res://levels/wave_controller.gd").new()
	# Profiles contain only enemies already introduced on the current map.
	var lust_allowed := [
		"Orc", "Hellhound", "Werewolf", "Elite Orc",
	]
	var legacy_lust_allowed := [
		"Swarmer", "Skeleton Archer", "Demoness",
		"Warlock", "Hellbat", "Werebear",
	]
	var wrath_allowed := [
		"Swarmer", "Demoness", "Flame Golem",
	]
	var gluttony_allowed := [
		"Orc", "Werewolf", "Greatsword Skeleton",
	]
	var greed_allowed := [
		"Skeleton", "Bat", "Skeleton Archer",
	]
	var heresy_allowed := [
		"Swarmer", "Demoness", "Werewolf",
	]
	var violence_allowed := [
		"Swarmer", "Demoness_A", "Hellbat", "Warlock", "Flame Golem",
	]
	var fraud_allowed := [
		"Bat", "Demoness_A", "Warlock", "Armored Skeleton", "Black Knight",
	]
	var legacy_wrath_allowed := [
		"Slime", "Orc", "Skeleton Archer", "Demoness", "Hellhound",
		"Warlock", "Hellbat",
		"Flame Golem", "Werebear", "Orc Rider",
	]
	var allowed := [
		["Slime", "Orc"],
		lust_allowed,
		wrath_allowed,
		gluttony_allowed, # Gluttony
		greed_allowed, # Greed
		heresy_allowed, # Heresy
		violence_allowed, # Violence
		fraud_allowed, # Fraud
		legacy_wrath_allowed, # Treachery
	]
	for tier in allowed.size():
		controller.map_tier = tier
		controller.win_mode = controller.WinMode.KILL_TARGET
		# Limbo gates orcs by elapsed time; open the full pool for weight checks.
		controller._run_time = 30.0 if tier == 0 else 0.0
		for kills in [0, 29, 30, 59, 60, 89, 90, 99]:
			controller.kills = kills
			var chances: Dictionary = controller.spawn_chances()
			assert(chances.size() == allowed[tier].size())
			var total := 0.0
			for id in chances:
				assert(id in allowed[tier])
				total += chances[id]
			assert(is_equal_approx(total, 100.0))
			for id in controller.PROFILES[tier].strong:
				var base: float = controller.PROFILES[tier].strong[id]
				assert(is_equal_approx(chances[id], base * pow(1.5, floori(kills / 30.0))))
		for kills in [0, 90]:
			controller.kills = kills
			controller._rng.seed = 1234
			var counts := {}
			for i in 20000:
				var id: String = controller.pick_enemy()
				assert(id in allowed[tier])
				counts[id] = counts.get(id, 0) + 1
			for id in controller.spawn_chances():
				assert(absf(counts[id] / 200.0 - controller.spawn_chances()[id]) < 1.0)
		# Aggressive custom difficulty must still normalize and keep commons.
		controller.kills = 10000
		assert(is_equal_approx(controller._total(controller.spawn_chances()), 100.0))

	# Limbo: Slime only at start, Orcs at 0:30 (half in testing). No ranged/strongs.
	var rs: Node = root.get_node("RunState")
	controller.map_tier = 0
	controller.kills = 0
	controller.win_mode = controller.WinMode.KILL_TARGET
	rs.testing_mode = false
	controller._run_time = 0.0
	var early: Dictionary = controller.spawn_chances()
	assert(early.size() == 1 and early.has("Slime") and not early.has("Orc"))
	controller._run_time = 29.9
	assert(not controller.spawn_chances().has("Orc"))
	controller._run_time = 30.0
	var after_orc: Dictionary = controller.spawn_chances()
	assert(after_orc.size() == 2 and after_orc.has("Slime") and after_orc.has("Orc"))
	assert(not after_orc.has("Skeleton Archer"))
	assert(not after_orc.has("Werebear"))
	rs.testing_mode = true
	controller._run_time = 14.9
	assert(not controller.spawn_chances().has("Orc"))
	controller._run_time = 15.0
	assert(controller.spawn_chances().has("Orc"))
	rs.testing_mode = false

	assert(not controller.ENEMIES.has("Chort"))
	assert(not controller.ENEMIES.has("Black Knight"))
	controller.map_tier = 0
	controller.kills = 0
	controller._run_time = 30.0
	controller.win_mode = controller.WinMode.KILL_TARGET

	var arena = load("res://levels/developer/developer_arena.tscn").instantiate()
	root.add_child(arena)
	current_scene = arena
	arena.player.god_mode = true
	controller.spawn_rect = Rect2(-1400, -1400, 2800, 2800)
	arena.add_child(controller)
	controller.level_completed.connect(func(): completions += 1)
	controller.start(arena.player)
	await process_frame
	for i in 20:
		controller._spawn_batch()
	assert(controller._living.size() == controller.max_alive)
	# Clearing an enemy replaces its slot but never increments the kill counter.
	controller._living.values()[0].queue_free()
	await process_frame
	assert(controller.kills == 0 and controller._living.size() == controller.max_alive - 1)
	controller._spawn_batch()
	assert(controller._living.size() == controller.max_alive)
	for i in 100:
		assert(not controller._living.is_empty())
		var enemy: Node = controller._living.values()[0]
		var id := enemy.get_instance_id()
		enemy.died.emit()
		controller._on_enemy_died(id) # Repeated notifications must not double-count.
		enemy.queue_free()
		await process_frame
		assert(controller.kills == i + 1)
		controller._spawn_batch()
		assert(controller._living.size() <= controller.max_alive)
		assert(controller.kills + controller._living.size() <= controller.kill_target)
	assert(controller.completed and completions == 1 and controller._living.is_empty())
	controller._process(10)
	assert(controller._living.is_empty() and completions == 1)
	arena.queue_free()
	await process_frame
	current_scene = null
	paused = false

	# Timed survival completion (Limbo-style) — no world spawn, just the timer.
	var timed = load("res://levels/wave_controller.gd").new()
	timed.win_mode = timed.WinMode.SURVIVE_TIME
	timed.level_duration = 2.0
	timed.map_tier = 0
	var timed_done := [0]
	timed.level_completed.connect(func(): timed_done[0] += 1)
	var timed_host := Node2D.new()
	root.add_child(timed_host)
	timed_host.add_child(timed)
	var dummy_player = load("res://player/player.tscn").instantiate()
	timed_host.add_child(dummy_player)
	await process_frame
	dummy_player.current_health = dummy_player.max_health
	timed._started = true
	timed._player = dummy_player
	timed._run_time = 0.0
	timed._process(2.1)
	assert(timed.completed)
	assert(timed_done[0] == 1)
	assert(timed.time_remaining() == 0.0)
	timed_host.queue_free()
	await process_frame

	# Authored maps wire progression and HUD correctly.
	var map_tiers := {
		"res://levels/limbo/limbo.tscn": 0,
		"res://levels/lust/lust.tscn": 1,
		"res://levels/gluttony/gluttony.tscn": 3,
		"res://levels/greed/greed.tscn": 4,
		"res://levels/wrath/wrath.tscn": 2,
		"res://levels/heresy/heresy.tscn": 5,
		"res://levels/violence/violence.tscn": 6,
		"res://levels/fraud/fraud.tscn": 7,
		"res://levels/treachery/treachery.tscn": 8,
		"res://levels/test_map.tscn": 0,
	}
	for path in map_tiers.keys():
		var map = load(path).instantiate()
		root.add_child(map)
		current_scene = map
		paused = true
		await process_frame
		await process_frame
		var hud = map.get_node("Player/PlayerHUD")
		var progression = map.get_node("WaveController")
		var expected_tier: int = map_tiers[path]
		assert(progression.map_tier == expected_tier)
		assert(not hud.has_node("SpawnChances"))
		for id in progression.spawn_chances():
			assert(id in allowed[expected_tier])

		var is_survive: bool = progression.win_mode == progression.WinMode.SURVIVE_TIME
		if is_survive:
			var expected_duration := 60.0 if path.ends_with("wrath/wrath.tscn") else 90.0
			assert(is_equal_approx(progression.level_duration, expected_duration))
			# Force a timed HUD refresh as if the run just started.
			progression._emit_progress()
			assert(hud.wave_counter.text.begins_with("TIME "))
			assert("KILLS" in hud.enemy_counter.text and "ALIVE" in hud.enemy_counter.text)
			# Time-based difficulty: past the first 30% step (skip if this tier has no strongs).
			progression._run_time = progression.level_duration * 0.3
			var strong_timed: Dictionary = progression.PROFILES[expected_tier].strong
			if not strong_timed.is_empty():
				var strongest_timed: String = strong_timed.keys()[0]
				var baseline_timed: float = strong_timed[strongest_timed]
				var timed_steps := floorf(progression._pressure_t() / progression.difficulty_step)
				assert(is_equal_approx(
					progression.spawn_chances()[strongest_timed],
					baseline_timed * pow(1.5, timed_steps)
				))
		else:
			assert(progression.win_mode == progression.WinMode.KILL_TARGET)
			assert(hud.wave_counter.text == "KILLS 0/100")
			# Limbo-tier maps gate orcs by elapsed time; open the full pool for the weight check.
			progression._run_time = 30.0
			var strong_kill: Dictionary = progression.PROFILES[expected_tier].strong
			progression.kills = 30
			progression._emit_progress()
			if not strong_kill.is_empty():
				var strongest: String = strong_kill.keys()[0]
				var baseline: float = strong_kill[strongest]
				assert(is_equal_approx(progression.spawn_chances()[strongest], baseline * 1.5))
			assert(hud.wave_counter.text == "KILLS 30/100")

		map._on_level_completed()
		if map.has_node("BossGate"):
			var gate = map.get_node("BossGate")
			assert(hud.wave_message.text == "LEVEL CLEARED - THE GATE AWAITS")
			assert(not gate.is_open)
			# Gate opens after GATE_OPEN_DELAY; timers need an unpaused tree.
			paused = false
			await create_timer(map.GATE_OPEN_DELAY + 0.1).timeout
			assert(gate.is_open)
			assert(hud.wave_message.text == "THE GATE IS OPEN")
		else:
			assert(hud.wave_message.text == "LEVEL CLEARED")
		map.queue_free()
		await process_frame
		current_scene = null
		paused = false
	print("PROGRESSION CHECKS PASSED")
	quit()
