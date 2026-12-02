extends SceneTree

# Builds levels/violence/violence.tscn from levels/violence/violence_layout.txt.
# Run from the project root:
#   Godot --headless --path . --script res://levels/violence/build_violence_map.gd
# Re-running overwrites the scene, so hand-painted tile edits in the editor are
# lost. Either keep editing the layout file, or stop re-running once you start
# painting by hand.

const LAYOUT_PATH := "res://levels/violence/violence_layout.txt"
const OUTPUT_PATH := "res://levels/violence/violence.tscn"
const TILE_SET_PATH := "res://levels/violence/violence_tileset.tres"
const LEVEL_SCRIPT := "res://levels/test_map.gd"
const WAVE_SCRIPT := "res://levels/wave_controller.gd"
const PLAYER_SCENE := "res://player/player.tscn"
const CROSSHAIR_SCENE := "res://ui/crosshair.tscn"
const CLEAR_BOSS_A := "res://enemies/black_knight_a.tscn"
const CLEAR_BOSS_B := "res://enemies/black_knight_b.tscn"
const TILE := 16
const DECOR_SEED := 41
const WATER_MODULATE := Color(1.0, 0.45, 0.3)

const TERRAIN := 0
const DETAILS_TEMPERATE := 1
const DETAILS_BOREAL := 2

const POND_ORIGIN := Vector2i(0, 8)
const DIRT_ORIGIN := Vector2i(0, 2)
const BOULDERS: Array[Vector2i] = [
	Vector2i(12, 14), Vector2i(13, 14), Vector2i(14, 14),
	Vector2i(12, 15), Vector2i(13, 15), Vector2i(14, 15),
]
const ROCKS: Array[Vector2i] = [Vector2i(0, 6), Vector2i(1, 6)]
const BIG_ROCKS: Array[Vector2i] = [Vector2i(0, 14), Vector2i(1, 14)]
const GRASS_TILES: Array[Vector2i] = [
	Vector2i(0, 1), Vector2i(0, 1), Vector2i(0, 1), Vector2i(2, 1), Vector2i(2, 1),
	Vector2i(1, 1), Vector2i(1, 0), Vector2i(2, 0),
]
const TREE_ORIGIN := Vector2i(3, 0)

var grid: Array[String] = []
var width := 0
var height := 0


func _initialize() -> void:
	_load_layout()
	var root := _build_scene()
	var packed := PackedScene.new()
	var pack_error := packed.pack(root)
	var save_error := ResourceSaver.save(packed, OUTPUT_PATH)
	print("saved %s (%dx%d, pack error %d, save error %d)" % [OUTPUT_PATH, width, height, pack_error, save_error])
	root.free()
	quit()


func _load_layout() -> void:
	var file := FileAccess.open(LAYOUT_PATH, FileAccess.READ)
	while not file.eof_reached():
		var line := file.get_line().strip_edges(false, true)
		if line.is_empty() or line.begins_with("#"):
			continue
		grid.append(line)
	height = grid.size()
	width = grid[0].length()


func _at(x: int, y: int) -> String:
	if x < 0 or y < 0 or y >= height or x >= grid[y].length():
		return ""
	return grid[y][x]


func _is_water(x: int, y: int) -> bool:
	return _at(x, y) == "~"


func _is_dirt(x: int, y: int) -> bool:
	var c := _at(x, y)
	if c == ":":
		return true
	if c == "P":
		return _at(x - 1, y) == ":" or _at(x + 1, y) == ":" or _at(x, y - 1) == ":" or _at(x, y + 1) == ":"
	return false


func _build_scene() -> Node2D:
	var root := Node2D.new()
	root.name = "Violence"
	root.y_sort_enabled = true
	root.set_script(load(LEVEL_SCRIPT))
	root.set("map_pixel_width", width * TILE)
	root.set("map_pixel_height", height * TILE)

	var tile_set := load(TILE_SET_PATH) as TileSet
	var ground := _add_layer(root, "Ground", tile_set, -4)
	var water := _add_layer(root, "Lava", tile_set, -3)
	water.modulate = WATER_MODULATE
	var walls := _add_layer(root, "Walls", tile_set, -2)
	var decor := _add_layer(root, "Decor", tile_set, -1)
	var tall := _add_layer(root, "TallDecor", tile_set, 0)
	tall.y_sort_enabled = true

	var rng := RandomNumberGenerator.new()
	rng.seed = DECOR_SEED
	var player_cell := Vector2i(width / 2, height / 2)
	var blocked := {}

	for y in height:
		for x in width:
			var c := _at(x, y)
			var cell := Vector2i(x, y)
			if _is_dirt(x, y):
				ground.set_cell(cell, TERRAIN, DIRT_ORIGIN + _edge_offset(x, y, _is_dirt))
			else:
				ground.set_cell(cell, TERRAIN, GRASS_TILES[rng.randi() % GRASS_TILES.size()])

			if _is_water(x, y):
				water.set_cell(cell, TERRAIN, POND_ORIGIN + _edge_offset(x, y, _is_water))

			match c:
				"o":
					walls.set_cell(cell, TERRAIN, BOULDERS[rng.randi() % BOULDERS.size()])
				"r":
					walls.set_cell(cell, DETAILS_BOREAL, ROCKS[rng.randi() % ROCKS.size()])
				"R":
					walls.set_cell(cell, DETAILS_BOREAL, BIG_ROCKS[rng.randi() % BIG_ROCKS.size()])
					for offset: Vector2i in [Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 1)]:
						var n: Vector2i = cell + offset
						if _at(n.x, n.y) in [".", ":"] and not blocked.has(n):
							decor.set_cell(n, DETAILS_TEMPERATE, ROCKS[rng.randi() % ROCKS.size()])
							blocked[n] = true
				"T":
					for dy in 3:
						for dx in 2:
							tall.set_cell(cell + Vector2i(dx, dy), DETAILS_BOREAL, TREE_ORIGIN + Vector2i(dx, dy))
							blocked[cell + Vector2i(dx, dy)] = true
				"G":
					for dy in 3:
						for dx in 2:
							tall.set_cell(cell + Vector2i(dx, dy), DETAILS_TEMPERATE, TREE_ORIGIN + Vector2i(dx, dy))
							blocked[cell + Vector2i(dx, dy)] = true
				"P":
					player_cell = cell

	var wave_rect := Rect2(0, 0, width * TILE, height * TILE)
	root.set("wave_rect", wave_rect)

	var player := (load(PLAYER_SCENE) as PackedScene).instantiate() as Node2D
	player.position = _cell_center(player_cell)
	_add(root, player)

	# Survive the timer, then Lancer + Shield Knight drop into a spike cage.
	root.set("clear_boss_scenes", [
		load(CLEAR_BOSS_A),
		load(CLEAR_BOSS_B),
	])
	root.set("clear_boss_display_names", PackedStringArray(["LANCER KNIGHT", "SHIELD KNIGHT"]))
	root.set("clear_boss_drop_enclosure", true)
	root.set("boss_cleared_message", "VIOLENCE CONQUERED")

	var waves := Node.new()
	waves.name = "WaveController"
	waves.set_script(load(WAVE_SCRIPT))
	waves.set("map_tier", 6)
	waves.set("spawn_rect", wave_rect.grow(-48.0))
	waves.set("win_mode", 1) # WaveController.WinMode.SURVIVE_TIME
	waves.set("level_duration", 90.0)
	waves.set("max_alive_start", 100)
	waves.set("max_alive_end", 120)
	waves.set("global_max_enemies", 300)
	waves.set("enemy_speed_multiplier", 0.37)
	waves.set("enemy_health_multiplier", 1.4)
	waves.set("enemy_health_by_type", {
		"Swarmer": 1.5,
		"Demoness_A": 1.6,
		"Hellbat": 1.4,
		"Warlock": 1.4,
		"Flame Golem": 1.4,
	})
	waves.set("spawn_batch_start", 18)
	waves.set("spawn_batch_end", 30)
	waves.set("spawn_interval_start", 0.3)
	waves.set("spawn_interval_end", 0.15)
	_add(root, waves)

	_add(root, (load(CROSSHAIR_SCENE) as PackedScene).instantiate())
	_add_atmosphere(root, player)
	return root


func _add_layer(root: Node, layer_name: String, tile_set: TileSet, z: int) -> TileMapLayer:
	var layer := TileMapLayer.new()
	layer.name = layer_name
	layer.tile_set = tile_set
	layer.z_index = z
	_add(root, layer)
	return layer


func _add(parent: Node, node: Node, owner_node: Node = null) -> void:
	parent.add_child(node)
	node.owner = owner_node if owner_node != null else (parent if parent.owner == null else parent.owner)


func _cell_center(cell: Vector2i) -> Vector2:
	return Vector2(cell * TILE) + Vector2(TILE, TILE) * 0.5


func _edge_offset(x: int, y: int, same: Callable) -> Vector2i:
	var col := 1
	if not same.call(x - 1, y):
		col = 0
	elif not same.call(x + 1, y):
		col = 2
	var row := 1
	if not same.call(x, y - 1):
		row = 0
	elif not same.call(x, y + 1):
		row = 2
	return Vector2i(col, row)


func _add_atmosphere(root: Node2D, player: Node2D) -> void:
	var tint := CanvasModulate.new()
	tint.name = "ViolenceTint"
	tint.color = Color(0.85, 0.55, 0.52)
	_add(root, tint)

	var light_falloff := Gradient.new()
	light_falloff.set_color(0, Color(1, 1, 1, 1))
	light_falloff.set_color(1, Color(1, 1, 1, 0))
	var light_texture := GradientTexture2D.new()
	light_texture.gradient = light_falloff
	light_texture.fill = GradientTexture2D.FILL_RADIAL
	light_texture.fill_from = Vector2(0.5, 0.5)
	light_texture.fill_to = Vector2(0.5, 0.0)
	light_texture.width = 256
	light_texture.height = 256
	var player_light := PointLight2D.new()
	player_light.name = "PlayerLight"
	player_light.texture = light_texture
	player_light.color = Color(1.0, 0.7, 0.55)
	player_light.energy = 0.3
	_add(player, player_light, root)

	var motes := CPUParticles2D.new()
	motes.name = "DustMotes"
	motes.z_index = 5
	motes.amount = 50
	motes.lifetime = 4.5
	motes.preprocess = 4.5
	motes.local_coords = false
	motes.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	motes.emission_rect_extents = Vector2(200, 130)
	motes.direction = Vector2(0.15, -0.35)
	motes.spread = 45.0
	motes.gravity = Vector2(0, -3)
	motes.initial_velocity_min = 3.0
	motes.initial_velocity_max = 10.0
	motes.scale_amount_min = 0.9
	motes.scale_amount_max = 1.8
	var fade := Gradient.new()
	fade.set_color(0, Color(0.9, 0.45, 0.4, 0.0))
	fade.set_color(1, Color(0.75, 0.35, 0.3, 0.0))
	fade.add_point(0.25, Color(1.0, 0.5, 0.45, 0.4))
	fade.add_point(0.7, Color(0.85, 0.4, 0.35, 0.22))
	motes.color_ramp = fade
	_add(player, motes, root)