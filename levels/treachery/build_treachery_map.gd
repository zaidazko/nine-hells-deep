extends SceneTree

# Builds levels/treachery/treachery.tscn from levels/treachery/treachery_layout.txt.
# Run from the project root:
#   Godot --headless --path . --script res://levels/treachery/build_treachery_map.gd
# Re-running overwrites the scene, so hand-painted tile edits in the editor are
# lost. Either keep editing the layout file, or stop re-running once you start
# painting by hand.

const LAYOUT_PATH := "res://levels/treachery/treachery_layout.txt"
const OUTPUT_PATH := "res://levels/treachery/treachery.tscn"
const TILE_SET_PATH := "res://levels/treachery/treachery_tileset.tres"
const LEVEL_SCRIPT := "res://levels/test_map.gd"
const WAVE_SCRIPT := "res://levels/wave_controller.gd"
const PLAYER_SCENE := "res://player/player.tscn"
const CROSSHAIR_SCENE := "res://ui/crosshair.tscn"
const TILE := 16
const DECOR_SEED := 51
const WATER_MODULATE := Color(0.72, 0.86, 1.0)

const TERRAIN := 0
const DETAILS := 1
const SPECIALS := 2

const POND_ORIGIN := Vector2i(0, 8)
const DIRT_ORIGIN := Vector2i(0, 2)
## Raised ice walls use mesa tiles on the treachery terrain sheet.
const MESA_LEFT := 5
const MESA_TOP_ROW := 2
const MESA_MID_ROW := 3
const MESA_BASE_ROWS: Array[int] = [6, 5, 4]
const MESA_UNDERLAY := Vector2i(1, 1)
const BOULDERS: Array[Vector2i] = [
	Vector2i(12, 14), Vector2i(13, 14), Vector2i(14, 14),
	Vector2i(12, 15), Vector2i(13, 15), Vector2i(14, 15),
]
const ROCKS: Array[Vector2i] = [Vector2i(10, 14), Vector2i(11, 14)]
const ROCK_CLUSTER_ORIGIN := Vector2i(11, 4)
const GROUND_TILES: Array[Vector2i] = [
	Vector2i(0, 1), Vector2i(0, 1), Vector2i(0, 1), Vector2i(2, 1), Vector2i(2, 1),
	Vector2i(1, 1), Vector2i(1, 0), Vector2i(2, 0),
]
const DIRT_CHARS := {":": true, "r": true, "o": true, "R": true, "P": true}
const WALK_CHARS := {".": true, ":": true, "r": true, "o": true, "R": true, "P": true}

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


func _is_walkable(x: int, y: int) -> bool:
	return WALK_CHARS.has(_at(x, y))


func _build_scene() -> Node2D:
	var root := Node2D.new()
	root.name = "Treachery"
	root.y_sort_enabled = true
	root.set_script(load(LEVEL_SCRIPT))
	root.set("map_pixel_width", width * TILE)
	root.set("map_pixel_height", height * TILE)

	var tile_set := load(TILE_SET_PATH) as TileSet
	var ground := _add_layer(root, "Ground", tile_set, -4)
	var water := _add_layer(root, "Water", tile_set, -3)
	water.modulate = WATER_MODULATE
	var walls := _add_layer(root, "Walls", tile_set, -2)

	var rng := RandomNumberGenerator.new()
	rng.seed = DECOR_SEED
	var player_cell := Vector2i(width / 2, height / 2)
	var blocked := {}

	for y in height:
		for x in width:
			var c := _at(x, y)
			var cell := Vector2i(x, y)
			if _is_cliff(x, y):
				ground.set_cell(cell, TERRAIN, MESA_UNDERLAY)
			elif _is_dirt(x, y):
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
				"P":
					player_cell = cell

	var wave_rect := Rect2(0, 0, width * TILE, height * TILE)
	root.set("wave_rect", wave_rect)

	var player := (load(PLAYER_SCENE) as PackedScene).instantiate() as Node2D
	player.position = _cell_center(player_cell)
	_add(root, player)

	var waves := Node.new()
	waves.name = "WaveController"
	waves.set_script(load(WAVE_SCRIPT))
	waves.set("map_tier", 8)
	waves.set("spawn_rect", wave_rect.grow(-48.0))
	waves.set("win_mode", 1) # WaveController.WinMode.SURVIVE_TIME
	waves.set("level_duration", 90.0)
	waves.set("max_alive_start", 250)
	waves.set("max_alive_end", 250)
	waves.set("global_max_enemies", 250)
	waves.set("enemy_speed_multiplier", 0.2)
	waves.set("spawn_batch_start", 18)
	waves.set("spawn_batch_end", 40)
	waves.set("spawn_interval_start", 0.35)
	waves.set("spawn_interval_end", 0.12)
	# Vertical tower: approach from north and south; prefer the travel axis so
	# retreat gets cut off ahead while pursuers fill in behind.
	waves.set("spawn_axis", Vector2(0, 1))
	waves.set("spawn_axis_strength", 0.85)
	waves.set("spawn_prefer_cutoff", true)
	_add(root, waves)

	var crosshair := (load(CROSSHAIR_SCENE) as PackedScene).instantiate()
	# Snow tower reads bright; black reticle stays visible on ice.
	crosshair.get_node("Crosshair").modulate = Color.BLACK
	_add(root, crosshair)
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


func _add_atmosphere(root: Node2D, player: Node2D) -> void:
	var tint := CanvasModulate.new()
	tint.name = "TreacheryTint"
	tint.color = Color(0.78, 0.88, 0.98)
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
	player_light.texture_scale = 3.4
	player_light.color = Color(0.86, 0.92, 1.0)
	player_light.energy = 0.7
	_add(player, player_light, root)

	# Falling snow — dense flakes drifting down the tower shaft.
	var snow := CPUParticles2D.new()
	snow.name = "Snowfall"
	snow.z_index = 5
	snow.amount = 140
	snow.lifetime = 3.4
	snow.preprocess = 3.4
	snow.local_coords = false
	snow.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	snow.emission_rect_extents = Vector2(220, 200)
	snow.direction = Vector2(0.12, 1.0)
	snow.spread = 22.0
	snow.gravity = Vector2(8, 55)
	snow.initial_velocity_min = 28.0
	snow.initial_velocity_max = 70.0
	snow.scale_amount_min = 0.5
	snow.scale_amount_max = 1.5
	var fade := Gradient.new()
	fade.set_color(0, Color(0.92, 0.96, 1.0, 0.0))
	fade.set_color(1, Color(0.78, 0.86, 0.96, 0.0))
	fade.add_point(0.12, Color(1.0, 1.0, 1.0, 0.7))
	fade.add_point(0.55, Color(0.9, 0.94, 1.0, 0.4))
	snow.color_ramp = fade
	_add(player, snow, root)

	# Soft ground blizzard near the feet for depth.
	var drift := CPUParticles2D.new()
	drift.name = "SnowDrift"
	drift.z_index = 4
	drift.amount = 50
	drift.lifetime = 1.8
	drift.preprocess = 1.8
	drift.local_coords = false
	drift.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	drift.emission_rect_extents = Vector2(180, 40)
	drift.direction = Vector2(1.0, 0.2)
	drift.spread = 28.0
	drift.gravity = Vector2(0, 8)
	drift.initial_velocity_min = 35.0
	drift.initial_velocity_max = 90.0
	drift.scale_amount_min = 0.35
	drift.scale_amount_max = 0.9
	var drift_fade := Gradient.new()
	drift_fade.set_color(0, Color(0.88, 0.92, 0.98, 0.0))
	drift_fade.set_color(1, Color(0.8, 0.86, 0.94, 0.0))
	drift_fade.add_point(0.2, Color(0.95, 0.97, 1.0, 0.35))
	drift_fade.add_point(0.65, Color(0.85, 0.9, 0.96, 0.18))
	drift.color_ramp = drift_fade
	_add(player, drift, root)
