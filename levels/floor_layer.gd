extends TileMapLayer

const TILE_TEXTURE: Texture2D = preload("res://assets/tiles/Tile.png")
const MAP_WIDTH: int = 200
const MAP_HEIGHT: int = 200


func _ready() -> void:
	if tile_set == null:
		_setup_tileset()
	if get_used_cells().is_empty():
		_fill_map()


func _setup_tileset() -> void:
	var new_tileset := TileSet.new()
	new_tileset.tile_size = Vector2i(16, 16)

	var source := TileSetAtlasSource.new()
	source.texture = TILE_TEXTURE
	source.texture_region_size = Vector2i(16, 16)
	source.create_tile(Vector2i(0, 0))
	new_tileset.add_source(source, 0)

	tile_set = new_tileset


func _fill_map() -> void:
	for x in MAP_WIDTH:
		for y in MAP_HEIGHT:
			set_cell(Vector2i(x, y), 0, Vector2i(0, 0))
