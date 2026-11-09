extends SceneTree

# Builds levels/lust/lust_tileset.tres from the gray alpine recolored sheets.
# Run from the project root:
#   Godot --headless --path . --script res://levels/lust/build_lust_tileset.gd

const OUTPUT_PATH := "res://levels/lust/lust_tileset.tres"
const TERRAIN_TEXTURE := "res://assets/tiles/lust/lust_terrain.png"
const CLIFF_TEXTURE := "res://assets/tiles/lust/lust_terrain_3x3.png"
const TERRAIN_SPECIALS_TEXTURE := "res://assets/tiles/lust/lust_terrain_specials.png"
const DETAILS_TEXTURE := "res://assets/tiles/lust/lust_details.png"
const TILE := 16

const TERRAIN_SOURCE := 0
const DETAILS_SOURCE := 1
const SPECIALS_SOURCE := 2
const CLIFF_SOURCE := 3

const WALL_PHYSICS := 0   # collision layer 1 (world): blocks bodies and bullets
const WATER_PHYSICS := 1  # collision layer 7 (water): blocks only the player
const COVER_PHYSICS := 2  # collision layer 8 (cover): blocks bodies; bullets fly over
const WALL_LAYER_BITS := 1
const WATER_LAYER_BITS := 1 << 6
const COVER_LAYER_BITS := 1 << 7

const WATER_NO_COLLISION_ALT := 1

const POND := Rect2i(0, 8, 3, 3)
const MESA := Rect2i(5, 2, 3, 5)
const BOULDERS := Rect2i(12, 14, 3, 2)
## Self-contained single-tile rocks on the terrain sheet.
const SMALL_ROCKS: Array[Vector2i] = [Vector2i(10, 14), Vector2i(11, 14)]
## Complete 2x2 rock cluster (ruin stamp) on the terrain sheet.
const ROCK_CLUSTER: Array[Vector2i] = [
	Vector2i(11, 4), Vector2i(12, 4),
	Vector2i(11, 5), Vector2i(12, 5),
]
## Specials-sheet pebble variants used for ruin scatter.
const SPECIALS_ROCKS: Array[Vector2i] = [
	Vector2i(9, 14), Vector2i(9, 15), Vector2i(10, 15), Vector2i(11, 15),
]

const DETAIL_ROCKS: Array[Vector2i] = [
	Vector2i(0, 6), Vector2i(1, 6),
	Vector2i(0, 14), Vector2i(1, 14), Vector2i(0, 15), Vector2i(1, 15),
]
const TREE_TRUNKS: Array[Vector2i] = [Vector2i(3, 2), Vector2i(4, 2)]

const DETAIL_SORT_ORIGINS := {
	Vector2i(3, 0): 32, Vector2i(4, 0): 32, Vector2i(3, 1): 16, Vector2i(4, 1): 16,
	Vector2i(9, 0): 16,
	Vector2i(2, 1): 16,
	Vector2i(3, 12): 16,
}


func _initialize() -> void:
	var tile_set := TileSet.new()
	tile_set.tile_size = Vector2i(TILE, TILE)
	tile_set.add_physics_layer()
	tile_set.set_physics_layer_collision_layer(WALL_PHYSICS, WALL_LAYER_BITS)
	tile_set.set_physics_layer_collision_mask(WALL_PHYSICS, 0)
	tile_set.add_physics_layer()
	tile_set.set_physics_layer_collision_layer(WATER_PHYSICS, WATER_LAYER_BITS)
	tile_set.set_physics_layer_collision_mask(WATER_PHYSICS, 0)
	tile_set.add_physics_layer()
	tile_set.set_physics_layer_collision_layer(COVER_PHYSICS, COVER_LAYER_BITS)
	tile_set.set_physics_layer_collision_mask(COVER_PHYSICS, 0)

	var terrain := _make_source(TERRAIN_TEXTURE)
	var details := _make_source(DETAILS_TEXTURE)
	var specials := _make_source(TERRAIN_SPECIALS_TEXTURE)
	var cliffs := _make_source(CLIFF_TEXTURE)
	tile_set.add_source(terrain, TERRAIN_SOURCE)
	tile_set.add_source(details, DETAILS_SOURCE)
	tile_set.add_source(specials, SPECIALS_SOURCE)
	tile_set.add_source(cliffs, CLIFF_SOURCE)

	var full := _rect_polygon(-8, -8, 8, 8)
	for coords in _cells(POND):
		_set_collision(terrain, coords, WATER_PHYSICS, full)
		terrain.create_alternative_tile(coords, WATER_NO_COLLISION_ALT)
		_set_collision(specials, coords, WATER_PHYSICS, full)
		specials.create_alternative_tile(coords, WATER_NO_COLLISION_ALT)
	for coords in _cells(MESA):
		_set_collision(terrain, coords, WALL_PHYSICS, full)
	for coords in _cells(BOULDERS):
		_set_collision(terrain, coords, COVER_PHYSICS, _rect_polygon(-7, -6, 7, 7))
	for coords in SMALL_ROCKS:
		_set_collision(terrain, coords, COVER_PHYSICS, _rect_polygon(-6, -5, 6, 6))
	for coords in ROCK_CLUSTER:
		_set_collision(terrain, coords, COVER_PHYSICS, _rect_polygon(-6, -5, 6, 6))
	for coords in SPECIALS_ROCKS:
		_set_collision(specials, coords, COVER_PHYSICS, _rect_polygon(-5, -4, 5, 5))
	# Alpine's dedicated 3x3 atlas produces continuous rocky canyon corners.
	for coords in _cells(Rect2i(0, 0, 3, 3)):
		_set_collision(cliffs, coords, WALL_PHYSICS, full)

	for coords in DETAIL_ROCKS:
		_set_collision(details, coords, COVER_PHYSICS, full)
	for coords in TREE_TRUNKS:
		_set_collision(details, coords, COVER_PHYSICS, _rect_polygon(-8, -2, 8, 6))

	for coords: Vector2i in DETAIL_SORT_ORIGINS:
		if details.has_tile(coords):
			details.get_tile_data(coords, 0).y_sort_origin = DETAIL_SORT_ORIGINS[coords]

	var error := ResourceSaver.save(tile_set, OUTPUT_PATH)
	print("saved %s (error %d)" % [OUTPUT_PATH, error])
	quit()


func _make_source(texture_path: String) -> TileSetAtlasSource:
	var texture := load(texture_path) as Texture2D
	var image := texture.get_image()
	var source := TileSetAtlasSource.new()
	source.texture = texture
	source.texture_region_size = Vector2i(TILE, TILE)
	for y in image.get_height() / TILE:
		for x in image.get_width() / TILE:
			if not image.get_region(Rect2i(x * TILE, y * TILE, TILE, TILE)).is_invisible():
				source.create_tile(Vector2i(x, y))
	return source


func _set_collision(source: TileSetAtlasSource, coords: Vector2i, physics_layer: int, points: PackedVector2Array) -> void:
	if not source.has_tile(coords):
		push_warning("no tile at %s" % coords)
		return
	var data := source.get_tile_data(coords, 0)
	data.add_collision_polygon(physics_layer)
	data.set_collision_polygon_points(physics_layer, 0, points)


func _cells(rect: Rect2i) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for y in range(rect.position.y, rect.end.y):
		for x in range(rect.position.x, rect.end.x):
			cells.append(Vector2i(x, y))
	return cells


func _rect_polygon(left: float, top: float, right: float, bottom: float) -> PackedVector2Array:
	return PackedVector2Array([Vector2(left, top), Vector2(right, top), Vector2(right, bottom), Vector2(left, bottom)])
