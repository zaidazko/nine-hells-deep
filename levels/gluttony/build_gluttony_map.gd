extends SceneTree

# Builds levels/gluttony/gluttony.tscn from levels/gluttony/gluttony_layout.txt.
# Run from the project root:
#   Godot --headless --path . --script res://levels/gluttony/build_gluttony_map.gd
# Re-running overwrites the scene, so hand-painted tile edits in the editor are
# lost. Either keep editing the layout file, or stop re-running once you start
# painting by hand.

const LAYOUT_PATH := "res://levels/gluttony/gluttony_layout.txt"
const OUTPUT_PATH := "res://levels/gluttony/gluttony.tscn"
const TILE_SET_PATH := "res://levels/gluttony/gluttony_tileset.tres"
const LEVEL_SCRIPT := "res://levels/test_map.gd"
const WAVE_SCRIPT := "res://levels/wave_controller.gd"
const PLAYER_SCENE := "res://player/player.tscn"
const CROSSHAIR_SCENE := "res://ui/crosshair.tscn"
const CLEAR_BOSS_SCENE := "res://enemies/orc_rider_boss.tscn"
const TILE := 16
const DECOR_SEED := 21
const WATER_MODULATE := Color(0.55, 0.75, 0.55)
## Pond alt tile with no player collision — used under plank cells.
const WATER_NO_COLLISION_ALT := 1

const TERRAIN := 0
const DETAILS := 1

const POND_ORIGIN := Vector2i(0, 8)
const DIRT_ORIGIN := Vector2i(0, 2)
const BOULDERS: Array[Vector2i] = [
	Vector2i(12, 14), Vector2i(13, 14), Vector2i(14, 14),
	Vector2i(12, 15), Vector2i(13, 15), Vector2i(14, 15),
]
const ROCKS: Array[Vector2i] = [
	Vector2i(0, 6), Vector2i(1, 6), Vector2i(8, 6), Vector2i(9, 6),
	Vector2i(12, 15), Vector2i(13, 15),
]
const RUIN_STONES: Array[Vector2i] = [
	Vector2i(12, 14), Vector2i(13, 14), Vector2i(14, 14),
]
const PLANK_TILES: Array[Vector2i] = [
	Vector2i(10, 1), Vector2i(11, 1), Vector2i(12, 1), Vector2i(13, 1),
]
const CHAPEL_WALL_TILES: Array[Vector2i] = [
	Vector2i(13, 6), Vector2i(14, 6), Vector2i(15, 6),
]
const GRASS_TILES: Array[Vector2i] = [
	Vector2i(0, 1), Vector2i(0, 1), Vector2i(0, 1), Vector2i(2, 1), Vector2i(2, 1),
	Vector2i(1, 1),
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
	# Planks (=) count as water neighbors so pond edges autotile around the crossing.
	return _at(x, y) in ["~", "="]


func _is_dirt(x: int, y: int) -> bool:
	var c := _at(x, y)
	if c in [":", "="]:
		return true
	if c == "P":
		return _at(x - 1, y) in [":", "="] or _at(x + 1, y) in [":", "="] \
			or _at(x, y - 1) in [":", "="] or _at(x, y + 1) in [":", "="]
	# Keep authored stones visually grounded in their dirt landmark instead of
	# placing a square of grass beneath them.
	if c in ["W", "o", "r", "R"]:
		return true
	return false


func _build_scene() -> Node2D:
	var root := Node2D.new()
	root.name = "Gluttony"
	root.y_sort_enabled = true
	root.set_script(load(LEVEL_SCRIPT))
	root.set("map_pixel_width", width * TILE)
	root.set("map_pixel_height", height * TILE)

	var tile_set := load(TILE_SET_PATH) as TileSet
	var ground := _add_layer(root, "Ground", tile_set, -4)
	var water := _add_layer(root, "Water", tile_set, -3)
	water.modulate = WATER_MODULATE
	var walls := _add_layer(root, "Walls", tile_set, -2)
	var bridges := _add_layer(root, "Bridges", tile_set, -2)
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
				# = plank: muddy path over flood water (no water collision).
				var alt := WATER_NO_COLLISION_ALT if c == "=" else 0
				water.set_cell(cell, TERRAIN, POND_ORIGIN + _edge_offset(x, y, _is_water), alt)

			match c:
				"W":
					walls.set_cell(cell, TERRAIN, CHAPEL_WALL_TILES[posmod(x, CHAPEL_WALL_TILES.size())])
				"o":
					walls.set_cell(cell, TERRAIN, BOULDERS[rng.randi() % BOULDERS.size()])
				"r":
					walls.set_cell(cell, DETAILS, ROCKS[rng.randi() % ROCKS.size()])
				"R":
					walls.set_cell(cell, TERRAIN, RUIN_STONES[rng.randi() % RUIN_STONES.size()])
				"T":
					for dy in 3:
						for dx in 2:
							tall.set_cell(cell + Vector2i(dx, dy), DETAILS, TREE_ORIGIN + Vector2i(dx, dy))
							blocked[cell + Vector2i(dx, dy)] = true
				"=":
					bridges.set_cell(cell, TERRAIN, PLANK_TILES[posmod(x, PLANK_TILES.size())])
					blocked[cell] = true
				"P":
					player_cell = cell

	var wave_rect := Rect2(0, 0, width * TILE, height * TILE)
	root.set("wave_rect", wave_rect)

	var player := (load(PLAYER_SCENE) as PackedScene).instantiate() as Node2D
	player.position = _cell_center(player_cell)
	_add(root, player)

	# Survive the timer, then Orc Rider drops in instead of the exit portal.
	root.set("clear_boss_scene", load(CLEAR_BOSS_SCENE))
	root.set("clear_boss_display_name", "ORC RIDER")
	root.set("boss_cleared_message", "GLUTTONY CONQUERED")

	var waves := Node.new()
	waves.name = "WaveController"
	waves.set_script(load(WAVE_SCRIPT))
	waves.set("map_tier", 3)
	waves.set("spawn_rect", wave_rect.grow(-48.0))
	# Timed surround pressure — ring packs around the player.
	waves.set("win_mode", 1) # WaveController.WinMode.SURVIVE_TIME
	waves.set("level_duration", 90.0)
	waves.set("max_alive_start", 100)
	waves.set("max_alive_end", 300)
	waves.set("global_max_enemies", 300)
	waves.set("spawn_batch_start", 22)
	waves.set("spawn_batch_end", 48)
	waves.set("spawn_interval_start", 0.15)
	waves.set("spawn_interval_end", 0.07)
	waves.set("spawn_face_aware", true)
	waves.set("spawn_min_separation", 72.0)
	waves.set("enemy_speed_multiplier", 0.35)
	waves.set("enemy_health_multiplier", 2.2)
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
	tint.name = "GluttonyTint"
	tint.color = Color(0.72, 0.82, 0.68)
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
	player_light.color = Color(0.9, 0.98, 0.88)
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
	fade.set_color(0, Color(0.75, 0.88, 0.7, 0.0))
	fade.set_color(1, Color(0.65, 0.8, 0.62, 0.0))
	fade.add_point(0.25, Color(0.82, 0.92, 0.78, 0.35))
	fade.add_point(0.7, Color(0.72, 0.85, 0.68, 0.2))
	motes.color_ramp = fade
	_add(player, motes, root)