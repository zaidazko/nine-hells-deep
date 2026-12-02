extends SceneTree

# Builds levels/fraud/fraud.tscn from levels/fraud/fraud_layout.txt.
# Run from the project root:
#   Godot --headless --path . --script res://levels/fraud/build_fraud_map.gd
# Re-running overwrites the scene, so hand-painted tile edits in the editor are
# lost. Either keep editing the layout file, or stop re-running once you start
# painting by hand.

const LAYOUT_PATH := "res://levels/fraud/fraud_layout.txt"
const OUTPUT_PATH := "res://levels/fraud/fraud.tscn"
const TILE_SET_PATH := "res://levels/fraud/fraud_tileset.tres"
const LEVEL_SCRIPT := "res://levels/test_map.gd"
const WAVE_SCRIPT := "res://levels/wave_controller.gd"
const PLAYER_SCENE := "res://player/player.tscn"
const CROSSHAIR_SCENE := "res://ui/crosshair.tscn"
const SHOP_TILE_SET_PATH := "res://levels/shop/shop_tileset.tres"
const SHOP_BLOCKERS_PATH := "res://levels/shop/shop_blockers.tres"
const TILE := 16
const DECOR_SEED := 29
const GROUND_MODULATE := Color(0.62, 0.74, 0.95)
const WATER_MODULATE := Color(0.45, 0.62, 0.98)
const WALLS_MODULATE := Color(0.58, 0.7, 0.92)
const ARCHITECTURE_MODULATE := Color(0.58, 0.7, 0.9)
const FURNITURE_MODULATE := Color(0.6, 0.72, 0.93)
## Light blue wash — readable tiles, still clearly Fraud.
const FRAUD_TINT := Color(0.55, 0.68, 0.92)

const TERRAIN := 0
const DETAILS := 1
const SPECIALS := 2
const SHOP_PATTERN_IDS := {
	"Bookcase left": 68,
	"Bookcase middle": 69,
	"Bookcase right": 70,
	"Double door": 75,
	"Banner 0": 78,
	"Banner 2": 80,
	"Carpet 1 large": 90,
	"Carpet 3 large": 94,
}

const POND_ORIGIN := Vector2i(0, 8)
const DIRT_ORIGIN := Vector2i(0, 2)
## Raised maze walls use mesa tiles on the fraud terrain sheet (same layout as Lust).
const MESA_LEFT := 5
const MESA_TOP_ROW := 2
const MESA_MID_ROW := 3
## Bottom three rows of the plateau (rim, cliff face, cliff base), counted up from the bottom.
const MESA_BASE_ROWS: Array[int] = [6, 5, 4]
## Uniform fill under mesa so transparent cliff edges don't flash random ground speckles.
const MESA_UNDERLAY := Vector2i(1, 1)
## Single-cell boulder pillars from fraud_terrain (each tile is a complete sprite).
const BOULDERS: Array[Vector2i] = [
	Vector2i(12, 14), Vector2i(13, 14), Vector2i(14, 14),
	Vector2i(12, 15), Vector2i(13, 15), Vector2i(14, 15),
]
## Self-contained single-tile rocks. Do NOT use (11,4)/(12,5) alone — those are halves of a 2x2.
const ROCKS: Array[Vector2i] = [Vector2i(10, 14), Vector2i(11, 14)]
## Top-left of the complete 2x2 rock cluster on fraud_terrain.
const ROCK_CLUSTER_ORIGIN := Vector2i(11, 4)
const GROUND_TILES: Array[Vector2i] = [
	Vector2i(0, 1), Vector2i(0, 1), Vector2i(0, 1), Vector2i(2, 1), Vector2i(2, 1),
	Vector2i(1, 1), Vector2i(1, 0), Vector2i(2, 0),
]
## Props and landmark markers sit on flagstone floor.
const DIRT_CHARS := {
	":": true, "r": true, "o": true, "R": true,
	"C": true, "A": true, "K": true, "T": true, "P": true,
}
const WALK_CHARS := {
	".": true, ":": true, "r": true, "o": true, "R": true,
	"C": true, "A": true, "K": true, "T": true, "P": true,
}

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
	root.name = "Fraud"
	root.y_sort_enabled = true
	root.set_script(load(LEVEL_SCRIPT))
	root.set("map_pixel_width", width * TILE)
	root.set("map_pixel_height", height * TILE)

	var tile_set := load(TILE_SET_PATH) as TileSet
	var shop_tile_set := load(SHOP_TILE_SET_PATH) as TileSet
	var blocker_tile_set := load(SHOP_BLOCKERS_PATH) as TileSet
	var ground := _add_layer(root, "Ground", tile_set, -4)
	ground.modulate = GROUND_MODULATE
	var water := _add_layer(root, "Water", tile_set, -3)
	water.modulate = WATER_MODULATE
	var walls := _add_layer(root, "Walls", tile_set, -2)
	walls.modulate = WALLS_MODULATE
	var architecture := _add_layer(root, "Architecture", shop_tile_set, -1)
	architecture.modulate = ARCHITECTURE_MODULATE
	var furniture := _add_layer(root, "Furniture", shop_tile_set, 0)
	furniture.y_sort_enabled = true
	furniture.modulate = FURNITURE_MODULATE
	var foreground := _add_layer(root, "Foreground", shop_tile_set, 3)
	foreground.modulate = ARCHITECTURE_MODULATE
	var furniture_blockers := _add_layer(root, "FurnitureBlockers", blocker_tile_set, 4)
	furniture_blockers.visible = false

	var rng := RandomNumberGenerator.new()
	rng.seed = DECOR_SEED
	var player_cell := Vector2i(width / 2, height / 2)
	var landmarks := {}
	var blocked := {}

	for y in height:
		for x in width:
			var c := _at(x, y)
			var cell := Vector2i(x, y)
			# Props/trees keep dirt continuity; cliffs get a flat underlay for transparent mesa edges.
			# Open ground + mesa art from fraud_terrain; soft dirt/water edges from fraud_terrain_specials.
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
				"C", "A", "K", "T":
					landmarks[c] = cell
				"P":
					player_cell = cell

	_stamp_landmarks(
		architecture, furniture, foreground, furniture_blockers,
		shop_tile_set, landmarks
	)

	var wave_rect := Rect2(0, 0, width * TILE, height * TILE)
	root.set("wave_rect", wave_rect)

	var player := (load(PLAYER_SCENE) as PackedScene).instantiate() as Node2D
	player.position = _cell_center(player_cell)
	_add(root, player)

	var waves := Node.new()
	waves.name = "WaveController"
	waves.set_script(load(WAVE_SCRIPT))
	waves.set("map_tier", 7)
	waves.set("spawn_rect", wave_rect.grow(-48.0))
	waves.set("win_mode", 1) # WaveController.WinMode.SURVIVE_TIME
	waves.set("level_duration", 90.0)
	waves.set("max_alive_start", 100)
	waves.set("max_alive_end", 300)
	waves.set("global_max_enemies", 300)
	waves.set("enemy_speed_multiplier", 0.4)
	waves.set("enemy_health_multiplier", 1.8)
	waves.set("enemy_damage_bonus", 1.0)
	waves.set("enemy_max_alive_by_type", {"Black Knight": 4})
	waves.set("spawn_batch_start", 18)
	waves.set("spawn_batch_end", 40)
	waves.set("spawn_interval_start", 0.35)
	waves.set("spawn_interval_end", 0.12)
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


func _stamp_landmarks(
		architecture: TileMapLayer,
		furniture: TileMapLayer,
		foreground: TileMapLayer,
		blockers: TileMapLayer,
		shop_tiles: TileSet,
		landmarks: Dictionary
	) -> void:
	if landmarks.has("C"):
		_stamp_courthouse(
			architecture, furniture, foreground, blockers, shop_tiles,
			landmarks["C"]
		)
	if landmarks.has("A"):
		_stamp_archive(architecture, furniture, blockers, shop_tiles, landmarks["A"])
	if landmarks.has("K"):
		_stamp_market(furniture, blockers, shop_tiles, landmarks["K"])
	if landmarks.has("T"):
		_stamp_tribunal(architecture, furniture, blockers, shop_tiles, landmarks["T"])


func _stamp_courthouse(
		architecture: TileMapLayer,
		furniture: TileMapLayer,
		foreground: TileMapLayer,
		blockers: TileMapLayer,
		shop_tiles: TileSet,
		marker: Vector2i
	) -> void:
	var wall_y := marker.y - 4
	for x in range(marker.x - 18, marker.x + 19):
		if x >= marker.x - 2 and x <= marker.x + 2:
			continue
		_stamp_named(architecture, shop_tiles, Vector2i(x, wall_y), "Stone column %d" % posmod(x, 12))
		_block_rect(blockers, Vector2i(x, wall_y), Vector2i(1, 3))
	_stamp_named(foreground, shop_tiles, marker + Vector2i(-1, -3), "Double door")
	_stamp_named(foreground, shop_tiles, marker + Vector2i(-9, 1), "Banner 0")
	_stamp_named(foreground, shop_tiles, marker + Vector2i(8, 1), "Banner 2")
	_stamp_named(architecture, shop_tiles, marker + Vector2i(-2, 7), "Carpet 1 large")
	for offset in [Vector2i(-13, 11), Vector2i(10, 11)]:
		var at: Vector2i = marker + offset
		_stamp_named(furniture, shop_tiles, at, "Medieval - Bench")
		_block_rect(blockers, at, Vector2i(3, 2))


func _stamp_archive(
		architecture: TileMapLayer,
		furniture: TileMapLayer,
		blockers: TileMapLayer,
		shop_tiles: TileSet,
		marker: Vector2i
	) -> void:
	for y_offset in [-16, -10, 8, 14]:
		for x_offset in [0, 1, 2]:
			var at := marker + Vector2i(-2 + x_offset, y_offset)
			var names := ["Bookcase left", "Bookcase middle", "Bookcase right"]
			_stamp_named(architecture, shop_tiles, at, names[x_offset])
			_block_rect(blockers, at, Vector2i(1, 4))
	_stamp_named(architecture, shop_tiles, marker + Vector2i(3, -17), "Medieval - Noticeboard")
	var desk_at := marker + Vector2i(10, -1)
	_stamp_named(furniture, shop_tiles, desk_at, "Medieval - Desk with papers")
	_block_rect(blockers, desk_at, Vector2i(3, 2))


func _stamp_market(
		furniture: TileMapLayer,
		blockers: TileMapLayer,
		shop_tiles: TileSet,
		marker: Vector2i
	) -> void:
	for offset in [
		Vector2i(-7, -15), Vector2i(8, -15),
		Vector2i(-7, 12), Vector2i(8, 12),
	]:
		var at: Vector2i = marker + offset
		var pattern_name := "Medieval - Blue market stall" if offset.x < 0 else "Medieval - Stocked market stall"
		_stamp_named(furniture, shop_tiles, at, pattern_name)
		_block_rect(blockers, at, Vector2i(3, 3))
	for offset in [Vector2i(-7, -2), Vector2i(4, -2)]:
		var at: Vector2i = marker + offset
		_stamp_named(furniture, shop_tiles, at, "Medieval - Stocked counter")
		_block_rect(blockers, at, Vector2i(4, 2))


func _stamp_tribunal(
		architecture: TileMapLayer,
		furniture: TileMapLayer,
		blockers: TileMapLayer,
		shop_tiles: TileSet,
		marker: Vector2i
	) -> void:
	_stamp_named(architecture, shop_tiles, marker + Vector2i(-2, 1), "Carpet 3 large")
	var fireplace_at := marker + Vector2i(-1, -8)
	_stamp_named(furniture, shop_tiles, fireplace_at, "Medieval - Fireplace")
	_block_rect(blockers, fireplace_at, Vector2i(3, 3))
	var desk_at := marker + Vector2i(-1, 10)
	_stamp_named(furniture, shop_tiles, desk_at, "Medieval - Desk with papers")
	_block_rect(blockers, desk_at, Vector2i(3, 2))
	for offset in [Vector2i(-14, 1), Vector2i(11, 1)]:
		var at: Vector2i = marker + offset
		_stamp_named(furniture, shop_tiles, at, "Medieval - Bench")
		_block_rect(blockers, at, Vector2i(3, 2))


func _stamp_named(layer: TileMapLayer, tile_set: TileSet, at: Vector2i, pattern_name: String) -> void:
	for index in tile_set.get_patterns_count():
		var pattern := tile_set.get_pattern(index)
		if pattern.resource_name == pattern_name:
			layer.set_pattern(at, pattern)
			return
	var fallback_index := -1
	if pattern_name.begins_with("Stone column "):
		fallback_index = 12 + int(pattern_name.trim_prefix("Stone column "))
	elif SHOP_PATTERN_IDS.has(pattern_name):
		fallback_index = SHOP_PATTERN_IDS[pattern_name]
	if fallback_index >= 0 and fallback_index < tile_set.get_patterns_count():
		layer.set_pattern(at, tile_set.get_pattern(fallback_index))
		return
	push_warning("Fraud landmark pattern not found: %s" % pattern_name)


func _block_rect(layer: TileMapLayer, at: Vector2i, size: Vector2i) -> void:
	for y in size.y:
		for x in size.x:
			layer.set_cell(at + Vector2i(x, y), 0, Vector2i.ZERO)


func _add_atmosphere(root: Node2D, player: Node2D) -> void:
	var tint := CanvasModulate.new()
	tint.name = "FraudTint"
	tint.color = FRAUD_TINT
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
	# Soft cool fill — lighter wash needs less aggressive light.
	player_light.color = Color(0.55, 0.72, 1.0)
	player_light.energy = 0.35
	_add(player, player_light, root)