extends SceneTree

# Builds levels/wrath/wrath.tscn from levels/wrath/wrath_layout.txt.
# Run from the project root:
#   Godot --headless --path . --script res://levels/wrath/build_wrath_map.gd
# Re-running overwrites the scene, so hand-painted tile edits in the editor are
# lost. Either keep editing the layout file, or stop re-running once you start
# painting by hand.

const LAYOUT_PATH := "res://levels/wrath/wrath_layout.txt"
const OUTPUT_PATH := "res://levels/wrath/wrath.tscn"
const TILE_SET_PATH := "res://levels/wrath/wrath_tileset.tres"
const LEVEL_SCRIPT := "res://levels/test_map.gd"
const WAVE_SCRIPT := "res://levels/wave_controller.gd"
const PLAYER_SCENE := "res://player/player.tscn"
const CROSSHAIR_SCENE := "res://ui/crosshair.tscn"
const GATE_SCRIPT := "res://levels/boss_gate.gd"
## Tiles the player has to walk past the end of the arena bridge before the fight starts.
const TRIGGER_INSET_ROWS := 2
const TILE := 16
const DECOR_SEED := 7
## Decor clusters around rocks and water; open ground stays mostly clean so units read clearly.
const DECOR_CHANCE_NEAR_FEATURE := 0.14
const DECOR_CHANCE_OPEN := 0.012
## Values above 1 push the lava highlights past the glow threshold.
const WATER_GLOW := Color(1.25, 1.2, 1.15)

const TERRAIN := 0
const DETAILS := 1
const WATER_NO_COLLISION_ALT := 1

const POND_ORIGIN := Vector2i(0, 8)
const DIRT_ORIGIN := Vector2i(0, 2)
const MESA_LEFT := 5
const MESA_TOP_ROW := 2
const MESA_MID_ROW := 3
## Bottom three rows of the plateau (rim, cliff face, cliff base), counted up from the bottom.
const MESA_BASE_ROWS: Array[int] = [6, 5, 4]
const BOULDERS: Array[Vector2i] = [Vector2i(12, 14), Vector2i(13, 14), Vector2i(14, 14), Vector2i(12, 15), Vector2i(13, 15), Vector2i(14, 15)]
const ROCKS: Array[Vector2i] = [Vector2i(0, 6), Vector2i(1, 6)]
const ASH_TILES: Array[Vector2i] = [Vector2i(0, 1), Vector2i(0, 1), Vector2i(0, 1), Vector2i(2, 1), Vector2i(2, 1), Vector2i(1, 1), Vector2i(1, 0), Vector2i(2, 0)]
const SMALL_DECOR: Array[Vector2i] = [
	Vector2i(2, 0), Vector2i(0, 1), Vector2i(0, 2), Vector2i(1, 2), Vector2i(2, 6),
	Vector2i(0, 12), Vector2i(1, 12), Vector2i(2, 12), Vector2i(0, 13), Vector2i(1, 13), Vector2i(2, 13),
]
## Two-tile-tall decor, given by its top cell.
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
	return _at(x, y) in ["~", "|", "=", "G"]


func _is_vertical_bridge(x: int, y: int) -> bool:
	return _at(x, y) in ["|", "G"]


func _is_dirt(x: int, y: int) -> bool:
	var c := _at(x, y)
	if c == ":":
		return true
	# Markers sit on whatever terrain surrounds them.
	if c in ["P", "X"]:
		return _at(x - 1, y) == ":" or _at(x + 1, y) == ":" or _at(x, y - 1) == ":" or _at(x, y + 1) == ":"
	return false


func _build_scene() -> Node2D:
	var root := Node2D.new()
	root.name = "Wrath"
	root.y_sort_enabled = true
	root.set_script(load(LEVEL_SCRIPT))
	root.set("map_pixel_width", width * TILE)
	root.set("map_pixel_height", height * TILE)

	var tile_set := load(TILE_SET_PATH) as TileSet
	var ground := _add_layer(root, "Ground", tile_set, -4)
	var water := _add_layer(root, "Water", tile_set, -3)
	water.modulate = WATER_GLOW
	var walls := _add_layer(root, "Walls", tile_set, -2)
	var bridges := _add_layer(root, "Bridges", tile_set, -2)
	var decor := _add_layer(root, "Decor", tile_set, -1)
	var tall := _add_layer(root, "TallDecor", tile_set, 0)
	tall.y_sort_enabled = true

	var rng := RandomNumberGenerator.new()
	rng.seed = DECOR_SEED
	var player_cell := Vector2i(width / 2, height / 2)
	var boss_cell := Vector2i(-1, -1)
	var gate_cells: Array[Vector2i] = []
	var blocked := {}  # cells already holding a tree, so decor skips them

	for y in height:
		for x in width:
			var c := _at(x, y)
			var cell := Vector2i(x, y)
			if _is_dirt(x, y):
				ground.set_cell(cell, TERRAIN, DIRT_ORIGIN + _edge_offset(x, y, _is_dirt))
			else:
				ground.set_cell(cell, TERRAIN, ASH_TILES[rng.randi() % ASH_TILES.size()])

			if _is_water(x, y):
				var alt := WATER_NO_COLLISION_ALT if c in ["|", "=", "G"] else 0
				water.set_cell(cell, TERRAIN, POND_ORIGIN + _edge_offset(x, y, _is_water), alt)

			match c:
				"|":
					bridges.set_cell(cell, TERRAIN, _vertical_bridge_tile(x, y))
				"G":
					bridges.set_cell(cell, TERRAIN, _vertical_bridge_tile(x, y))
					gate_cells.append(cell)
				"=":
					bridges.set_cell(cell, TERRAIN, _horizontal_bridge_tile(x, y))
				"M":
					walls.set_cell(cell, TERRAIN, _mesa_tile(x, y))
				"o":
					walls.set_cell(cell, TERRAIN, BOULDERS[rng.randi() % BOULDERS.size()])
				"r":
					walls.set_cell(cell, DETAILS, ROCKS[rng.randi() % ROCKS.size()])
				"T":
					for dy in 3:
						for dx in 2:
							tall.set_cell(cell + Vector2i(dx, dy), DETAILS, TREE_ORIGIN + Vector2i(dx, dy))
							blocked[cell + Vector2i(dx, dy)] = true
				"P":
					player_cell = cell
				"X":
					boss_cell = cell

	_scatter_decor(decor, tall, rng, blocked, player_cell)

	if boss_cell.x >= 0:
		var boss_marker := Marker2D.new()
		boss_marker.name = "BossSpawn"
		boss_marker.position = _cell_center(boss_cell)
		_add(root, boss_marker)

	# Everything above the gated bridge is the boss arena; everything below it is the wave area.
	var wave_rect := Rect2(0, 0, width * TILE, height * TILE)
	if not gate_cells.is_empty():
		var arena_rect := _add_gate(root, gate_cells)
		wave_rect = Rect2(0, arena_rect.end.y, width * TILE, height * TILE - arena_rect.end.y)
		root.set("arena_rect", arena_rect)
	root.set("wave_rect", wave_rect)

	var player := (load(PLAYER_SCENE) as PackedScene).instantiate() as Node2D
	player.position = _cell_center(player_cell)
	_add(root, player)

	var waves := Node.new()
	waves.name = "WaveController"
	waves.set_script(load(WAVE_SCRIPT))
	waves.set("map_tier", 2)
	waves.set("win_mode", 1) # WaveController.WinMode.SURVIVE_TIME
	waves.set("level_duration", 60.0)
	waves.set("max_alive_start", 100)
	waves.set("max_alive_end", 100)
	waves.set("enemy_speed_multiplier", 0.3)
	waves.set("spawn_rect", wave_rect.grow(-48.0))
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


# Picks the matching cell of a 3x3 corner/edge/center block from the cardinal neighbors.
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
	var col := MESA_LEFT + 1
	if _at(x - 1, y) != "M":
		col = MESA_LEFT
	elif _at(x + 1, y) != "M":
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


# Places the fire gate over the G cells and the trigger that starts the fight.
# Returns the arena's pixel rect: every row above the gated bridge.
func _add_gate(root: Node2D, gate_cells: Array[Vector2i]) -> Rect2:
	var cells := Rect2i(gate_cells[0], Vector2i.ONE)
	for cell in gate_cells:
		cells = cells.expand(cell).expand(cell + Vector2i.ONE)

	var gate := StaticBody2D.new()
	gate.name = "BossGate"
	gate.set_script(load(GATE_SCRIPT))
	gate.position = Vector2(cells.position * TILE) + Vector2(cells.size * TILE) * 0.5
	gate.set("size", Vector2(cells.size * TILE))
	_add(root, gate)

	var bridge_top := cells.position.y
	while _is_vertical_bridge(cells.position.x, bridge_top - 1):
		bridge_top -= 1
	var arena_rect := Rect2(0, 0, width * TILE, bridge_top * TILE)

	# Covers the arena floor except the last rows by the bridge, so the gate seals
	# only once the player has stepped well inside.
	var trigger := Area2D.new()
	trigger.name = "BossTrigger"
	trigger.collision_layer = 0
	trigger.collision_mask = 16
	trigger.monitorable = false
	var shape := CollisionShape2D.new()
	shape.name = "CollisionShape2D"
	var rect := RectangleShape2D.new()
	var floor_rect := Rect2(arena_rect.position, arena_rect.size - Vector2(0, TRIGGER_INSET_ROWS * TILE))
	rect.size = floor_rect.size
	shape.shape = rect
	trigger.position = floor_rect.get_center()
	_add(root, trigger)
	_add(trigger, shape)
	return arena_rect


# The sheet's north-south bridge is column 10 (left plank) and 13 (right plank), rows 0-2.
func _vertical_bridge_tile(x: int, y: int) -> Vector2i:
	var col := 10 if not _is_vertical_bridge(x - 1, y) else 13
	var row := 1
	if not _is_vertical_bridge(x, y - 1):
		row = 0
	elif not _is_vertical_bridge(x, y + 1):
		row = 2
	return Vector2i(col, row)


# The sheet's east-west bridge is row 3: end caps at columns 10 and 13, planks at 11-12.
func _horizontal_bridge_tile(x: int, y: int) -> Vector2i:
	if _at(x - 1, y) != "=":
		return Vector2i(10, 3)
	if _at(x + 1, y) != "=":
		return Vector2i(13, 3)
	return Vector2i(11 + (x % 2), 3)


func _scatter_decor(decor: TileMapLayer, tall: TileMapLayer, rng: RandomNumberGenerator, blocked: Dictionary, player_cell: Vector2i) -> void:
	for y in height:
		for x in width:
			var cell := Vector2i(x, y)
			var chance := DECOR_CHANCE_NEAR_FEATURE if _near_feature(x, y) else DECOR_CHANCE_OPEN
			if _at(x, y) != "." or blocked.has(cell) or rng.randf() >= chance:
				continue
			if cell.distance_to(player_cell) < 4.0 or _near_bridge(x, y):
				continue
			if rng.randf() < 0.25 and _at(x, y + 1) == "." and not blocked.has(cell + Vector2i.DOWN):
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
			if _at(x + dx, y + dy) in ["~", "M", "o", "r", "T", ""]:
				return true
	return false


# Keeps bridge approaches clear so the crossings read cleanly.
func _near_bridge(x: int, y: int) -> bool:
	for dy in range(-2, 3):
		for dx in range(-2, 3):
			if _at(x + dx, y + dy) in ["|", "=", "G"]:
				return true
	return false


func _add_atmosphere(root: Node2D, player: Node2D) -> void:
	var tint := CanvasModulate.new()
	tint.name = "HellTint"
	tint.color = Color(0.9, 0.9, 0.96)
	_add(root, tint)

	var environment := Environment.new()
	environment.background_mode = Environment.BG_CANVAS
	environment.glow_enabled = true
	environment.glow_hdr_threshold = 1.0
	environment.glow_intensity = 0.7
	environment.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	var world_environment := WorldEnvironment.new()
	world_environment.name = "Glow"
	world_environment.environment = environment
	_add(root, world_environment)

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
	player_light.color = Color(1.0, 0.85, 0.65)
	player_light.energy = 0.35
	_add(player, player_light, root)

	# Lives on the player so embers always fill the screen; world coordinates
	# let them drift independently once emitted.
	var embers := CPUParticles2D.new()
	embers.name = "Embers"
	embers.z_index = 5
	embers.amount = 70
	embers.lifetime = 4.0
	embers.preprocess = 4.0
	embers.local_coords = false
	embers.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	embers.emission_rect_extents = Vector2(200, 130)
	embers.direction = Vector2(0.3, -1.0)
	embers.spread = 35.0
	embers.gravity = Vector2(0, -6)
	embers.initial_velocity_min = 4.0
	embers.initial_velocity_max = 14.0
	embers.scale_amount_min = 1.0
	embers.scale_amount_max = 2.0
	var fade := Gradient.new()
	fade.set_color(0, Color(2.0, 1.5, 0.6, 0.0))
	fade.set_color(1, Color(1.8, 0.4, 0.2, 0.0))
	fade.add_point(0.2, Color(2.0, 1.2, 0.4, 0.8))
	fade.add_point(0.7, Color(1.9, 0.6, 0.2, 0.5))
	embers.color_ramp = fade
	_add(player, embers, root)
