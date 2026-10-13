extends TileMapLayer
# This script is attached to the "Floor" node in test_map.tscn.
# A TileMapLayer is a grid: every cell in the grid can hold one tile image.
# When the game starts, this script builds the tile set and fills the
# whole 200 x 200 grid with rock tiles.


# SETTINGS (change these to tweak the floor)
const TILE_TEXTURE: Texture2D = preload("res://assets/tiles/rock_floor_tiles.png")

# Size of one tile in pixels (width and height)
const TILE_SIZE: int = 16

# How many tiles are in the image above (0 through 10 = 11 tiles)
# increase number if we ever wanna add more tiles
const TILE_COUNT: int = 11

# Size of the map, counted in tiles (not pixels)
# 200 tiles * 16 px = 3200 px
const MAP_WIDTH: int = 200
const MAP_HEIGHT: int = 200

# Chance that a cell gets a cracked-rock tile instead of plain rock
const DETAIL_CHANCE: float = 0.22

# The seed for the random number generator
const FLOOR_SEED: int = 6

# _ready() runs once, when this node enters the game
func _ready() -> void:
	# The tile set is built in code, so it starts empty
	if tile_set == null:
		_setup_tileset()

	# get_used_cells() returns a list of every cell that has a tile in it
	if get_used_cells().is_empty():
		_fill_map()



func _setup_tileset() -> void:
	# A TileSet is the "palette" of tiles this TileMapLayer is allowed to use
	var new_tileset := TileSet.new()
	new_tileset.tile_size = Vector2i(TILE_SIZE, TILE_SIZE)   # each grid cell is 16x16 px

	# An "atlas source" takes one big image and slices it into a grid of tiles
	var source := TileSetAtlasSource.new()
	source.texture = TILE_TEXTURE  #the image to slice                                
	source.texture_region_size = Vector2i(TILE_SIZE, TILE_SIZE) #slice it into 16x16 pieces

	# Register each 16x16 slice as a usable tile
	for i in TILE_COUNT:
		source.create_tile(Vector2i(i, 0))

	# Add the source to the tile set and give it ID 0
	# We use this ID later in set_cell() to say "take the tile from source 0"
	new_tileset.add_source(source, 0)

	tile_set = new_tileset

func _fill_map() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = FLOOR_SEED

	# Visit every cell: x = columns, y = rows in Godot
	for x in MAP_WIDTH:
		for y in MAP_HEIGHT:
			# Start by assuming this cell is plain rock/tile 0
			var tile_index := 0

			if rng.randf() < DETAIL_CHANCE:
				# Pick one of the cracked tiles at random: 1 to 10 (skips 0, the plain one)
				tile_index = rng.randi_range(1, TILE_COUNT - 1)

			# Put the chosen tile in this cell
			# set_cell(cell position, source ID, tile's (column, row) in the image)
			set_cell(Vector2i(x, y), 0, Vector2i(tile_index, 0))
