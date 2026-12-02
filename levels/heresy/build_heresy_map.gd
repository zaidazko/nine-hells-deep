extends SceneTree

# Builds levels/heresy/heresy.tscn from levels/heresy/heresy_layout.txt.
# Run from the project root:
#   Godot --headless --path . --script res://levels/heresy/build_heresy_map.gd
# Re-running overwrites the scene, so hand-painted tile edits in the editor are
# lost. Either keep editing the layout file, or stop re-running once you start
# painting by hand.

const LAYOUT_PATH := "res://levels/heresy/heresy_layout.txt"
const OUTPUT_PATH := "res://levels/heresy/heresy.tscn"
const TILE_SET_PATH := "res://levels/heresy/heresy_tileset.tres"
const LEVEL_SCRIPT := "res://levels/test_map.gd"
const WAVE_SCRIPT := "res://levels/wave_controller.gd"
const PLAYER_SCENE := "res://player/player.tscn"
const CROSSHAIR_SCENE := "res://ui/crosshair.tscn"
const COIN_SCENE := "res://pickups/coin.tscn"
const TILE := 16
const DECOR_SEED := 31
const WATER_MODULATE := Color(1.0, 0.55, 0.35)

const TERRAIN := 0
const DETAILS_TEMPERATE := 1
const DETAILS_BOREAL := 2

const POND_ORIGIN := Vector2i(0, 8)
const DIRT_ORIGIN := Vector2i(0, 2)
const MESA_LEFT := 5
const MESA_TOP_ROW := 2
const MESA_MID_ROW := 3
const MESA_BASE_ROWS: Array[int] = [6, 5, 4]
const MESA_UNDERLAY := Vector2i(1, 1)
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
const DIRT_CHARS := {":": true, "r": true, "R": true, "o": true, "Q": true, "P": true}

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


func _is_cliff(x: int, y: int) -> bool:
	return _at(x, y) == "M"


func _is_dirt(x: int, y: int) -> bool:
	return DIRT_CHARS.has(_at(x, y))


func _is_dirt_floor(x: int, y: int) -> bool:
	return _is_dirt(x, y) or _is_cliff(x, y)


func _build_scene() -> Node2D:
	var root := Node2D.new()
	root.name = "Heresy"
	root.y_sort_enabled = true
	root.set_script(load(LEVEL_SCRIPT))
	root.set("map_pixel_width", width * TILE)
	root.set("map_pixel_height", height * TILE)

	var tile_set := load(TILE_SET_PATH) as TileSet
	var ground := _add_layer(root, "Ground", tile_set, -4)
	var water := _add_layer(root, "Water", tile_set, -3)
	water.modulate = WATER_MODULATE
	var walls := _add_layer(root, "Walls", tile_set, -2)
	var decor := _add_layer(root, "Decor", tile_set, -1)
	var tall := _add_layer(root, "TallDecor", tile_set, 0)
	tall.y_sort_enabled = true

	var rng := RandomNumberGenerator.new()
	rng.seed = DECOR_SEED
	var player_cell := Vector2i(width / 2, height / 2)
	var reward_cells: Array[Vector2i] = []
	var blocked := {}

	for y in height:
		for x in width:
			var c := _at(x, y)
			var cell := Vector2i(x, y)
			if _is_cliff(x, y):
				ground.set_cell(cell, TERRAIN, MESA_UNDERLAY)
			elif _is_dirt(x, y):
				ground.set_cell(cell, TERRAIN, DIRT_ORIGIN + _edge_offset(x, y, _is_dirt_floor))
			else:
				ground.set_cell(cell, TERRAIN, GRASS_TILES[rng.randi() % GRASS_TILES.size()])

			if _is_water(x, y):
				water.set_cell(cell, TERRAIN, POND_ORIGIN + _edge_offset(x, y, _is_water))

			match c:
				"M":
					walls.set_cell(cell, TERRAIN, _mesa_tile(x, y))
				"o":
					walls.set_cell(cell, TERRAIN, BOULDERS[rng.randi() % BOULDERS.size()])
				"r":
					walls.set_cell(cell, DETAILS_BOREAL, ROCKS[rng.randi() % ROCKS.size()])
				"R":
					walls.set_cell(cell, DETAILS_BOREAL, BIG_ROCKS[rng.randi() % BIG_ROCKS.size()])
				"T":
					var detail_src := DETAILS_BOREAL if rng.randf() < 0.55 else DETAILS_TEMPERATE
					for dy in 3:
						for dx in 2:
							tall.set_cell(cell + Vector2i(dx, dy), detail_src, TREE_ORIGIN + Vector2i(dx, dy))
							blocked[cell + Vector2i(dx, dy)] = true
				"P":
					player_cell = cell
				"Q":
					reward_cells.append(cell)

	var wave_rect := Rect2(0, 0, width * TILE, height * TILE)
	root.set("wave_rect", wave_rect)

	var player := (load(PLAYER_SCENE) as PackedScene).instantiate() as Node2D
	player.position = _cell_center(player_cell)
	_add(root, player)

	for reward_cell in reward_cells:
		_add_reward(root, reward_cell)

	var waves := Node.new()
	waves.name = "WaveController"
	waves.set_script(load(WAVE_SCRIPT))
	waves.set("map_tier", 5)
	waves.set("spawn_rect", wave_rect.grow(-48.0))
	waves.set("win_mode", 1) # WaveController.WinMode.SURVIVE_TIME
	waves.set("level_duration", 90.0)
	waves.set("max_alive_start", 100)
	waves.set("max_alive_end", 120)
	waves.set("global_max_enemies", 300)
	waves.set("enemy_speed_multiplier", 0.33)
	waves.set("enemy_health_multiplier", 1.0)
	waves.set("enemy_health_by_type", {
		"Swarmer": 1.1,
		"Demoness": 1.2,
		"Werewolf": 1.5,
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


func _mesa_tile(x: int, y: int) -> Vector2i:
	var left := _at(x - 1, y) == "M"
	var right := _at(x + 1, y) == "M"
	var col := MESA_LEFT + 1
	if not left:
		col = MESA_LEFT
	elif not right:
		col = MESA_LEFT + 2

	var cells_below := 0
	while _at(x, y + cells_below + 1) == "M":
		cells_below += 1
	var row := MESA_MID_ROW
	if cells_below < MESA_BASE_ROWS.size():
		row = MESA_BASE_ROWS[cells_below]
	elif _at(x, y - 1) != "M":
		row = MESA_TOP_ROW
	return Vector2i(col, row)


func _add_reward(root: Node2D, cell: Vector2i) -> void:
	var anchor := Node2D.new()
	anchor.name = "Reward_%d_%d" % [cell.x, cell.y]
	anchor.position = _cell_center(cell)
	_add(root, anchor)

	var offsets: Array[Vector2] = [
		Vector2.ZERO,
		Vector2(-12, 0), Vector2(12, 0),
		Vector2(-6, -10), Vector2(6, -10),
		Vector2(-6, 10), Vector2(6, 10),
	]
	for offset in offsets:
		var coin := (load(COIN_SCENE) as PackedScene).instantiate() as Node2D
		coin.position = offset
		coin.set("value", 2)
		_add(anchor, coin, root)

	var glow_falloff := Gradient.new()
	glow_falloff.set_color(0, Color(1.0, 0.75, 0.2, 0.8))
	glow_falloff.set_color(1, Color(1.0, 0.45, 0.05, 0.0))
	var glow_texture := GradientTexture2D.new()
	glow_texture.gradient = glow_falloff
	glow_texture.fill = GradientTexture2D.FILL_RADIAL
	glow_texture.fill_from = Vector2(0.5, 0.5)
	glow_texture.fill_to = Vector2(0.5, 0.0)
	glow_texture.width = 96
	glow_texture.height = 96
	var glow := PointLight2D.new()
	glow.name = "RewardGlow"
	glow.texture = glow_texture
	glow.color = Color(1.0, 0.65, 0.2)
	glow.energy = 1.1
	_add(anchor, glow, root)


func _add_atmosphere(root: Node2D, player: Node2D) -> void:
	var tint := CanvasModulate.new()
	tint.name = "HeresyTint"
	tint.color = Color(0.82, 0.82, 0.84)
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
	player_light.color = Color(0.92, 0.9, 0.88)
	player_light.energy = 0.34
	_add(player, player_light, root)

	var motes := CPUParticles2D.new()
	motes.name = "DustMotes"
	motes.z_index = 5
	motes.amount = 45
	motes.lifetime = 5.0
	motes.preprocess = 5.0
	motes.local_coords = false
	motes.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	motes.emission_rect_extents = Vector2(200, 130)
	motes.direction = Vector2(0.2, -0.4)
	motes.spread = 50.0
	motes.gravity = Vector2(0, -2)
	motes.initial_velocity_min = 2.0
	motes.initial_velocity_max = 8.0
	motes.scale_amount_min = 0.8
	motes.scale_amount_max = 1.6
	var fade := Gradient.new()
	fade.set_color(0, Color(0.95, 0.7, 0.5, 0.0))
	fade.set_color(1, Color(0.85, 0.55, 0.4, 0.0))
	fade.add_point(0.25, Color(1.0, 0.75, 0.5, 0.35))
	fade.add_point(0.7, Color(0.9, 0.6, 0.45, 0.2))
	motes.color_ramp = fade
	_add(player, motes, root)