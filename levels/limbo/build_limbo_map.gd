extends SceneTree

# Builds levels/limbo/limbo.tscn from levels/limbo/limbo_layout.txt.
# Run from the project root:
#   Godot --headless --path . --script res://levels/limbo/build_limbo_map.gd
# Re-running overwrites the scene, so hand-painted tile edits in the editor are
# lost. Either keep editing the layout file, or stop re-running once you start
# painting by hand.

const LAYOUT_PATH := "res://levels/limbo/limbo_layout.txt"
const OUTPUT_PATH := "res://levels/limbo/limbo.tscn"
const TILE_SET_PATH := "res://levels/limbo/limbo_tileset.tres"
const LEVEL_SCRIPT := "res://levels/test_map.gd"
const WAVE_SCRIPT := "res://levels/wave_controller.gd"
const PLAYER_SCENE := "res://player/player.tscn"
const CROSSHAIR_SCENE := "res://ui/crosshair.tscn"
const TILE := 16
const DECOR_SEED := 11
const DECOR_CHANCE_NEAR_FEATURE := 0.12
const DECOR_CHANCE_OPEN := 0.01
const WATER_MODULATE := Color(0.85, 0.9, 0.95)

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
const SMALL_DECOR: Array[Vector2i] = [
	Vector2i(2, 0), Vector2i(0, 1), Vector2i(0, 2), Vector2i(1, 2), Vector2i(2, 6),
	Vector2i(0, 12), Vector2i(1, 12), Vector2i(2, 12), Vector2i(0, 13), Vector2i(1, 13), Vector2i(2, 13),
]
const TALL_DECOR: Array[Vector2i] = [Vector2i(9, 0), Vector2i(2, 1), Vector2i(3, 12)]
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
	root.name = "Limbo"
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
					# Ruin stamp: big rock + nearby small rocks on the walls/decor layers.
					walls.set_cell(cell, DETAILS_BOREAL, BIG_ROCKS[rng.randi() % BIG_ROCKS.size()])
					for offset: Vector2i in [Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 1)]:
						var n: Vector2i = cell + offset
						if _at(n.x, n.y) in [".", ":"] and not blocked.has(n):
							decor.set_cell(n, DETAILS_TEMPERATE, ROCKS[rng.randi() % ROCKS.size()])
							blocked[n] = true
				"T":
					var detail_src := DETAILS_BOREAL if rng.randf() < 0.55 else DETAILS_TEMPERATE
					for dy in 3:
						for dx in 2:
							tall.set_cell(cell + Vector2i(dx, dy), detail_src, TREE_ORIGIN + Vector2i(dx, dy))
							blocked[cell + Vector2i(dx, dy)] = true
				"P":
					player_cell = cell

	_scatter_decor(decor, tall, rng, blocked, player_cell)

	var wave_rect := Rect2(0, 0, width * TILE, height * TILE)
	root.set("wave_rect", wave_rect)

	var player := (load(PLAYER_SCENE) as PackedScene).instantiate() as Node2D
	player.position = _cell_center(player_cell)
	_add(root, player)

	var waves := Node.new()
	waves.name = "WaveController"
	waves.set_script(load(WAVE_SCRIPT))
	waves.set("spawn_rect", wave_rect.grow(-48.0))
	# Limbo: 90s slime swarm, orcs after 30s, dense early surround.
	waves.set("win_mode", 1) # WaveController.WinMode.SURVIVE_TIME
	waves.set("level_duration", 90.0)
	waves.set("max_alive_start", 300)
	waves.set("max_alive_end", 300)
	waves.set("global_max_enemies", 300)
	# Higher batches so the 300–500 alive cap can actually fill.
	waves.set("spawn_batch_start", 18)
	waves.set("spawn_batch_end", 40)
	waves.set("spawn_interval_start", 0.35)
	waves.set("spawn_interval_end", 0.12)
	waves.set("spawn_face_aware", true)
	waves.set("spawn_min_separation", 72.0)
	# TEMP Limbo playtest: enemies 0.2x speed. Revert by removing this line (default 1.0).
	waves.set("enemy_speed_multiplier", 0.2)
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


func _scatter_decor(decor: TileMapLayer, tall: TileMapLayer, rng: RandomNumberGenerator, blocked: Dictionary, player_cell: Vector2i) -> void:
	for y in height:
		for x in width:
			var cell := Vector2i(x, y)
			var chance := DECOR_CHANCE_NEAR_FEATURE if _near_feature(x, y) else DECOR_CHANCE_OPEN
			if _at(x, y) != "." or blocked.has(cell) or rng.randf() >= chance:
				continue
			if cell.distance_to(player_cell) < 5.0:
				continue
			var detail_src := DETAILS_BOREAL if rng.randf() < 0.5 else DETAILS_TEMPERATE
			if rng.randf() < 0.2 and _at(x, y + 1) == "." and not blocked.has(cell + Vector2i.DOWN):
				var top := TALL_DECOR[rng.randi() % TALL_DECOR.size()]
				tall.set_cell(cell, detail_src, top)
				tall.set_cell(cell + Vector2i.DOWN, detail_src, top + Vector2i.DOWN)
				blocked[cell + Vector2i.DOWN] = true
			else:
				decor.set_cell(cell, detail_src, SMALL_DECOR[rng.randi() % SMALL_DECOR.size()])
			blocked[cell] = true


func _near_feature(x: int, y: int) -> bool:
	for dy in range(-2, 3):
		for dx in range(-2, 3):
			if _at(x + dx, y + dy) in ["~", "o", "r", "R", "T", ""]:
				return true
	return false


func _add_atmosphere(root: Node2D, player: Node2D) -> void:
	var tint := CanvasModulate.new()
	tint.name = "LimboTint"
	tint.color = Color(0.88, 0.9, 0.92)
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
	player_light.color = Color(0.95, 0.95, 1.0)
	player_light.energy = 0.25
	_add(player, player_light, root)

	var motes := CPUParticles2D.new()
	motes.name = "DustMotes"
	motes.z_index = 5
	motes.amount = 40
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
	fade.set_color(0, Color(0.85, 0.88, 0.9, 0.0))
	fade.set_color(1, Color(0.75, 0.78, 0.82, 0.0))
	fade.add_point(0.25, Color(0.9, 0.92, 0.94, 0.35))
	fade.add_point(0.7, Color(0.8, 0.82, 0.86, 0.2))
	motes.color_ramp = fade
	_add(player, motes, root)
