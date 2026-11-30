extends SceneTree

# Smoke-test Pack 01 Werewolf / Greatsword / Armored / Elite Orc + bone scrap.
#   Godot --headless --path . --script res://tests/new_enemies_check.gd

func _initialize() -> void:
	check.call_deferred()


func check() -> void:
	_assert_frames()
	var arena = load("res://levels/developer/developer_arena.tscn").instantiate()
	root.add_child(arena)
	current_scene = arena
	arena.player.god_mode = true
	arena.toggle_menu()
	assert(not paused)

	var expected := [
		"Werewolf", "Greatsword Skeleton", "Armored Skeleton", "Elite Orc",
	]
	for name in expected:
		assert(arena.ENEMIES.has(name), "Missing arena enemy: %s" % name)
		var scene_path := "res://enemies/%s.tscn" % name.to_lower().replace(" ", "_")
		assert(ResourceLoader.exists(scene_path), "Missing scene for %s" % name)

	# Werewolf: windup telegraphs, then pounce state.
	var wolf_i: int = arena.ENEMIES.keys().find("Werewolf")
	arena.spawn_enemy(wolf_i, 1, Vector2(80, 0))
	var wolf = _last_enemy()
	arena.player.position = Vector2(0, 0)
	wolf.global_position = Vector2(80, 0)
	wolf._timer = 0.0
	wolf._start_pounce()
	assert(wolf._state == wolf.State.WINDUP)
	paused = false
	await create_timer(0.7).timeout
	paused = true
	assert(wolf._state == wolf.State.POUNCE or wolf._state == wolf.State.SHRED or wolf._state == wolf.State.RECOVER or wolf._state == wolf.State.STALK)
	wolf.take_damage(999)
	await _wait_gone(wolf)

	# Greatsword: summon creates bone scraps.
	var gs_i: int = arena.ENEMIES.keys().find("Greatsword Skeleton")
	arena.spawn_enemy(gs_i, 1, Vector2(40, 0))
	var gs = _last_enemy()
	gs.global_position = Vector2(40, 0)
	gs._summon_cd = 0.0
	gs._timer = 0.0
	gs._start_attack(gs.Attack.SUMMON)
	paused = false
	await create_timer(1.0).timeout
	paused = true
	var scraps := _living_scraps()
	assert(scraps.size() >= 1, "Summon should spawn bone scraps")
	gs.take_damage(999)
	paused = false
	await create_timer(1.2).timeout
	paused = true
	assert(not is_instance_valid(gs))
	# Scraps die with summoner.
	for scrap in scraps:
		assert(not is_instance_valid(scrap), "Bone scrap should die with summoner")

	# Armored: frontal shots reduced; rear full damage.
	var as_i: int = arena.ENEMIES.keys().find("Armored Skeleton")
	arena.spawn_enemy(as_i, 1, Vector2(60, 0))
	var armored = _last_enemy()
	armored.global_position = Vector2(60, 0)
	arena.player.position = Vector2(0, 0)
	var hp: float = armored.current_health
	# Shot from the left into a right-facing skeleton = frontal (hit_direction toward enemy from left = RIGHT, face toward player = LEFT, dot negative).
	armored.take_damage(10.0, Vector2.RIGHT)
	var frontal_dealt: float = hp - armored.current_health
	assert(frontal_dealt < 10.0 and frontal_dealt > 0.0, "Frontal damage should be reduced")
	hp = armored.current_health
	armored.take_damage(10.0, Vector2.LEFT)
	var rear_dealt: float = hp - armored.current_health
	assert(is_equal_approx(rear_dealt, 10.0) or rear_dealt >= frontal_dealt * 2.0, "Rear damage should be full")
	armored._start_attack(armored.Attack.PLANT)
	paused = false
	await create_timer(1.0).timeout
	paused = true
	var wards := _find_wards(arena)
	assert(wards.size() >= 1, "Plant should create a bone ward")
	armored.take_damage(999)
	await _wait_gone(armored)

	# Elite Orc: war cry buffs ally movement speed.
	var orc_i: int = arena.ENEMIES.keys().find("Orc")
	var elite_i: int = arena.ENEMIES.keys().find("Elite Orc")
	arena.spawn_enemy(orc_i, 1, Vector2(20, 0))
	var ally = _last_enemy()
	var base_speed: float = ally.movement_speed
	arena.spawn_enemy(elite_i, 1, Vector2(30, 0))
	var elite = _last_enemy()
	elite.global_position = Vector2(30, 0)
	elite._cry_cd = 0.0
	elite._start_attack(elite.Attack.WAR_CRY)
	paused = false
	await create_timer(1.0).timeout
	paused = true
	assert(ally.get_meta(&"elite_orc_buff", false), "War cry should buff nearby ally")
	assert(ally.movement_speed > base_speed)
	elite.take_damage(999)
	ally.take_damage(999)
	paused = false
	await create_timer(1.5).timeout
	paused = true

	arena.clear_arena()
	print("NEW ENEMIES CHECKS PASSED")
	paused = false
	quit()


func _assert_frames() -> void:
	for path in [
		"res://enemies/werewolf_frames.tres",
		"res://enemies/greatsword_skeleton_frames.tres",
		"res://enemies/armored_skeleton_frames.tres",
		"res://enemies/elite_orc_frames.tres",
	]:
		var frames: SpriteFrames = load(path)
		assert(frames != null, "Missing frames %s" % path)
		assert(frames.has_animation("idle"))
		assert(frames.has_animation("walk"))
		assert(frames.has_animation("death"))
		print("%s anims=%s" % [path.get_file(), frames.get_animation_names()])


func _last_enemy() -> Node:
	var enemies := get_nodes_in_group("enemies")
	assert(not enemies.is_empty())
	return enemies[enemies.size() - 1]


func _living_scraps() -> Array:
	var out: Array = []
	for node in get_nodes_in_group("enemies"):
		var script: Script = node.get_script()
		if script != null and str(script.resource_path).ends_with("bone_scrap.gd"):
			out.append(node)
	return out


func _find_wards(root_node: Node) -> Array:
	var out: Array = []
	for child in root_node.get_children():
		if not (child is Area2D):
			continue
		var script: Script = child.get_script()
		if script != null and str(script.resource_path).ends_with("bone_ward.gd"):
			out.append(child)
	return out


func _wait_gone(node: Node) -> void:
	paused = false
	await create_timer(1.5).timeout
	paused = true
	assert(not is_instance_valid(node))
