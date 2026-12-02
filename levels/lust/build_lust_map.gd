extends SceneTree

# Builds levels/lust/lust.tscn from levels/lust/lust_layout.txt.
# Run from the project root:
#   Godot --headless --path . --script res://levels/lust/build_lust_map.gd
# Re-running overwrites the scene, so hand-painted tile edits in the editor are
# lost. Either keep editing the layout file, or stop re-running once you start
# painting by hand.

const LAYOUT_PATH := "res://levels/lust/lust_layout.txt"
const OUTPUT_PATH := "res://levels/lust/lust.tscn"
const TILE_SET_PATH := "res://levels/lust/lust_tileset.tres"
const LEVEL_SCRIPT := "res://levels/test_map.gd"
const WAVE_SCRIPT := "res://levels/wave_controller.gd"
const PLAYER_SCENE := "res://player/player.tscn"
const CROSSHAIR_SCENE := "res://ui/crosshair.tscn"
const TILE := 16
const DECOR_SEED := 19
const DECOR_CHANCE_NEAR_FEATURE := 0.11
const DECOR_CHANCE_OPEN := 0.008
const WATER_MODULATE := Color(0.8, 0.86, 0.94)

const TERRAIN := 0
const DETAILS := 1
const SPECIALS := 2

const POND_ORIGIN := Vector2i(0, 8)
const DIRT_ORIGIN := Vector2i(0, 2)
## Raised canyon walls use Alpine mesa tiles on the Lust terrain sheet (same layout as Wrath).
const MESA_LEFT := 5
const MESA_TOP_ROW := 2
const MESA_MID_ROW := 3
## Bottom three rows of the plateau (rim, cliff face, cliff base), counted up from the bottom.
const MESA_BASE_ROWS: Array[int] = [6, 5, 4]
## Uniform fill under mesa so transparent cliff edges don't flash random ground speckles.
const MESA_UNDERLAY := Vector2i(1, 1)
## Single-cell boulder pillars from lust_terrain (each tile is a complete sprite).
const BOULDERS: Array[Vector2i] = [
	Vector2i(12, 14), Vector2i(13, 14), Vector2i(14, 14),
	Vector2i(12, 15), Vector2i(13, 15), Vector2i(14, 15),
]
## Self-contained single-tile rocks. Do NOT use (11,4)/(12,5) alone — those are halves of a 2x2.
const ROCKS: Array[Vector2i] = [Vector2i(10, 14), Vector2i(11, 14)]
## Specials-sheet pebble variants for ruin scatter (same atlas slots, alternate art).
const ROCKS_SPECIALS: Array[Vector2i] = [
	Vector2i(9, 14), Vector2i(9, 15), Vector2i(10, 15), Vector2i(11, 15),
]
## Top-left of the complete 2x2 rock cluster on lust_terrain.
const ROCK_CLUSTER_ORIGIN := Vector2i(11, 4)
const GROUND_TILES: Array[Vector2i] = [
	Vector2i(0, 1), Vector2i(0, 1), Vector2i(0, 1), Vector2i(2, 1), Vector2i(2, 1),
	Vector2i(1, 1), Vector2i(1, 0), Vector2i(2, 0),
]
const SMALL_DECOR: Array[Vector2i] = [
	Vector2i(2, 0), Vector2i(0, 1), Vector2i(0, 2), Vector2i(1, 2), Vector2i(2, 6),
	Vector2i(0, 12), Vector2i(1, 12), Vector2i(2, 12), Vector2i(0, 13), Vector2i(1, 13), Vector2i(2, 13),
]
const TALL_DECOR: Array[Vector2i] = [Vector2i(9, 0), Vector2i(2, 1), Vector2i(3, 12)]
const TREE_ORIGIN := Vector2i(3, 0)
## Props and trees sit on ruin floors; keep dirt under them so path autotile stays continuous.
const DIRT_CHARS := {":": true, "r": true, "o": true, "R": true, "T": true, "P": true}
const WALK_CHARS := {".": true, ":": true, "r": true, "o": true, "R": true, "T": true, "P": true}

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


## Dirt path autotile neighbor test: cliffs count as "same" so edges don't rim against walls.
func _is_dirt_floor(x: int, y: int) -> bool:
	return _is_dirt(x, y) or _is_cliff(x, y)


func _is_walkable(x: int, y: int) -> bool:
	return WALK_CHARS.has(_at(x, y))


func _build_scene() -> Node2D:
	var root := Node2D.new()
	root.name = "Lust"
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
			# Props/trees keep dirt continuity; cliffs get a flat underlay for transparent mesa edges.
			# Open ground + mesa art from lust_terrain; soft dirt/water edges from lust_terrain_specials.
			if _is_cliff(x, y):
				ground.set_cell(cell, TERRAIN, MESA_UNDERLAY)
			elif _is_dirt(x, y):
				# Treat cliffs as dirt neighbors so path edges don't double-border against walls.
				ground.set_cell(cell, SPECIALS, DIRT_ORIGIN + _edge_offset(x, y, _is_dirt_floor))
			else:
				ground.set_cell(cell, TERRAIN, GROUND_TILES[rng.randi() % GROUND_TILES.size()])

			if _is_water(x, y):
				water.set_cell(cell, SPECIALS, POND_ORIGIN + _edge_offset(x, y, _is_water))

			match c:
				"M":
					walls.set_cell(cell, TERRAIN, _mesa_tile(x, y))
				"o":
					walls.set_cell(cell, TERRAIN, BOULDERS[rng.randi() % BOULDERS.size()])
				"r":
					walls.set_cell(cell, TERRAIN, ROCKS[rng.randi() % ROCKS.size()])
				"R":
					_stamp_rock_cluster(walls, cell, blocked)
					for offset: Vector2i in [Vector2i(2, 0), Vector2i(0, 2), Vector2i(2, 2), Vector2i(-1, 1)]:
						var n: Vector2i = cell + offset
						if _is_walkable(n.x, n.y) and not _is_cliff(n.x, n.y) and not blocked.has(n):
							if _is_dirt(n.x, n.y) or _at(n.x, n.y) == ".":
								# Specials pebbles for ruin scatter — complete single-tile art.
								decor.set_cell(n, SPECIALS, ROCKS_SPECIALS[rng.randi() % ROCKS_SPECIALS.size()])
								blocked[n] = true
				"T":
					for dy in 3:
						for dx in 2:
							var footprint: Vector2i = cell + Vector2i(dx, dy)
							tall.set_cell(footprint, DETAILS, TREE_ORIGIN + Vector2i(dx, dy))
							blocked[footprint] = true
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
	waves.set("map_tier", 1)
	waves.set("spawn_rect", wave_rect.grow(-48.0))
	# Timed surround pressure: denser than Limbo's open, with orc-weight packs.
	waves.set("win_mode", 1) # WaveController.WinMode.SURVIVE_TIME
	waves.set("level_duration", 90.0)
	waves.set("max_alive_start", 100)
	waves.set("max_alive_end", 300)
	waves.set("global_max_enemies", 300)
	waves.set("spawn_batch_start", 18)
	waves.set("spawn_batch_end", 40)
	waves.set("spawn_interval_start", 0.35)
	waves.set("spawn_interval_end", 0.12)
	waves.set("spawn_face_aware", true)
	waves.set("spawn_min_separation", 72.0)
	waves.set("enemy_speed_multiplier", 0.28)
	waves.set("enemy_health_multiplier", 1.4)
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
	# Thin pillars use the solid center column; edge columns are open on one side.
	if left and right:
		col = MESA_LEFT + 1
	elif not left and not right:
		col = MESA_LEFT + 1
	elif not left:
		col = MESA_LEFT
	else:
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


func _stamp_rock_cluster(walls: TileMapLayer, origin: Vector2i, blocked: Dictionary) -> void:
	for dy in 2:
		for dx in 2:
			var cell := origin + Vector2i(dx, dy)
			if _is_cliff(cell.x, cell.y):
				continue
			walls.set_cell(cell, TERRAIN, ROCK_CLUSTER_ORIGIN + Vector2i(dx, dy))
			blocked[cell] = true


func _scatter_decor(decor: TileMapLayer, tall: TileMapLayer, rng: RandomNumberGenerator, blocked: Dictionary, player_cell: Vector2i) -> void:
	for y in height:
		for x in width:
			var cell := Vector2i(x, y)
			var chance := DECOR_CHANCE_NEAR_FEATURE if _near_feature(x, y) else DECOR_CHANCE_OPEN
			if _at(x, y) != "." or blocked.has(cell) or rng.randf() >= chance:
				continue
			if cell.distance_to(player_cell) < 5.0:
				continue
			# Avoid decor clipping into cliff art / pond banks.
			if _is_water(x, y) or _is_cliff(x - 1, y) or _is_cliff(x + 1, y) or _is_cliff(x, y - 1) or _is_cliff(x, y + 1):
				continue
			if rng.randf() < 0.18 and _at(x, y + 1) == "." and not blocked.has(cell + Vector2i.DOWN):
				var top := TALL_DECOR[rng.randi() % TALL_DECOR.size()]
				tall.set_cell(cell, DETAILS, top)
				tall.set_cell(cell + Vector2i.DOWN, DETAILS, top + Vector2i.DOWN)
				blocked[cell + Vector2i.DOWN] = true
			else:
				decor.set_cell(cell, DETAILS, SMALL_DECOR[rng.randi() % SMALL_DECOR.size()])
			blocked[cell] = true


func _near_feature(x: int, y: int) -> bool:
	for dy in range(-2, 3):
		for dx in range(-2, 3):
			if _at(x + dx, y + dy) in ["~", "o", "r", "R", "T", ""]:
				return true
	return false


func _add_atmosphere(root: Node2D, player: Node2D) -> void:
	var tint := CanvasModulate.new()
	tint.name = "LustTint"
	tint.color = Color(0.78, 0.82, 0.88)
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
	player_light.color = Color(0.85, 0.9, 1.0)
	player_light.energy = 0.3
	_add(player, player_light, root)

	# Sideways storm wind — denser and faster than Limbo dust.
	var wind := CPUParticles2D.new()
	wind.name = "StormWind"
	wind.z_index = 5
	wind.amount = 90
	wind.lifetime = 2.8
	wind.preprocess = 2.8
	wind.local_coords = false
	wind.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	wind.emission_rect_extents = Vector2(260, 160)
	wind.direction = Vector2(1.0, 0.15)
	wind.spread = 18.0
	wind.gravity = Vector2(20, 4)
	wind.initial_velocity_min = 60.0
	wind.initial_velocity_max = 120.0
	wind.scale_amount_min = 0.6
	wind.scale_amount_max = 1.4
	var fade := Gradient.new()
	fade.set_color(0, Color(0.7, 0.74, 0.8, 0.0))
	fade.set_color(1, Color(0.55, 0.6, 0.68, 0.0))
	fade.add_point(0.15, Color(0.82, 0.86, 0.92, 0.45))
	fade.add_point(0.6, Color(0.7, 0.75, 0.82, 0.28))
	wind.color_ramp = fade
	_add(player, wind, root)
