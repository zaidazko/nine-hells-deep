extends SceneTree

## Adds to the existing TileSet without rebuilding the user's other sources or maps.
const TILESET_PATH := "res://levels/shop/shop_tileset.tres"
const SHEET := "res://assets/S Frisk - Fantasy Interior Tileset/Medieval Free Pack ( Dev Essentials ).png"
const CUTS := "res://assets/tiles/shop/cut_tiles/medieval_dev_essentials/"
const SOURCE_ID := 9
const PROMO := Rect2i(0, 11, 14, 5)
const STAMPS := [
	["Empty tub", Rect2i(1, 2, 3, 2)],
	["Water tub", Rect2i(4, 2, 3, 2)],
	["Straw rug", Rect2i(11, 2, 4, 3)],
	["Cabinet narrow", Rect2i(16, 2, 1, 2)],
	["Cabinet wide", Rect2i(17, 2, 2, 2)],
	["Cabinet narrow variant", Rect2i(19, 2, 1, 2)],
	["Cabinet wide variant", Rect2i(20, 2, 2, 2)],
	["Stocked tall cabinet", Rect2i(22, 2, 2, 2)],
	["Cupboard", Rect2i(23, 4, 2, 4)],
	["Fireplace", Rect2i(25, 2, 3, 3)],
	["Stone furnace", Rect2i(28, 1, 3, 4)],
	["U-shaped counter", Rect2i(7, 6, 4, 4)],
	["Cooking station", Rect2i(11, 6, 2, 2)],
	["Counter", Rect2i(15, 6, 4, 2)],
	["Stocked counter", Rect2i(15, 8, 4, 2)],
	["Stocked shelves", Rect2i(20, 6, 3, 2)],
	["Noticeboard", Rect2i(25, 5, 3, 2)],
	["Bed", Rect2i(25, 7, 3, 4)],
	["Desk with papers", Rect2i(28, 6, 3, 2)],
	["Bench", Rect2i(31, 6, 3, 2)],
	["Blue display table", Rect2i(28, 8, 2, 3)],
	["Wood display table", Rect2i(30, 8, 2, 3)],
	["Stocked display table", Rect2i(32, 8, 2, 3)],
	["Round table", Rect2i(15, 11, 3, 2)],
	["Round table with bottles", Rect2i(18, 10, 3, 3)],
	["Round table with meal", Rect2i(15, 13, 3, 2)],
	["Blue market stall", Rect2i(21, 11, 3, 3)],
	["Stocked market stall", Rect2i(25, 11, 3, 3)],
	["Chair left", Rect2i(29, 11, 1, 2)],
	["Chair back", Rect2i(30, 11, 1, 2)],
	["Tall chair", Rect2i(31, 11, 1, 2)],
	["Chair right", Rect2i(32, 11, 1, 2)],
	["Wall panel", Rect2i(38, 2, 4, 3)],
	["Dark floor panel", Rect2i(36, 6, 3, 3)],
	["Wood floor panel", Rect2i(40, 6, 3, 3)],
	["Window dark", Rect2i(36, 11, 2, 2)],
	["Window lit", Rect2i(38, 11, 2, 2)],
	["Window blue glass", Rect2i(40, 11, 2, 2)],
	["Window amber glass", Rect2i(42, 11, 2, 2)],
	["Wall with window", Rect2i(45, 6, 5, 3)],
	["Doorway", Rect2i(45, 10, 5, 3)],
]


func _initialize() -> void:
	var tiles := load(TILESET_PATH) as TileSet
	assert(tiles != null)
	install(tiles)
	assert(ResourceSaver.save(tiles, TILESET_PATH) == OK)
	quit()


static func install(tiles: TileSet) -> void:
	var source: TileSetAtlasSource
	if tiles.has_source(SOURCE_ID):
		source = tiles.get_source(SOURCE_ID) as TileSetAtlasSource
		assert(source != null and source.texture.resource_path == SHEET,
			"Source 9 is already used by another asset; do not overwrite it")
	else:
		source = TileSetAtlasSource.new()
		source.resource_name = "Medieval Dev Essentials"
		source.texture = load(SHEET)
		assert(source.texture != null, "Import the PNG in Godot first")
		source.texture_region_size = Vector2i(16, 16)
		tiles.add_source(source, SOURCE_ID)
	var image := Image.new()
	assert(image.load_png_from_buffer(FileAccess.get_file_as_bytes(SHEET)) == OK)
	assert(image.get_size() == Vector2i(800, 256))
	DirAccess.make_dir_recursive_absolute(CUTS)
	var manifest: Array[Dictionary] = []
	for y in image.get_height() / 16:
		for x in image.get_width() / 16:
			var cell := Vector2i(x, y)
			var cut := image.get_region(Rect2i(cell * 16, Vector2i(16, 16)))
			if PROMO.has_point(cell) or cut.is_invisible():
				continue
			if not source.has_tile(cell):
				source.create_tile(cell)
			var path := CUTS + "tile_%02d_%02d.png" % [x, y]
			assert(cut.save_png(path) == OK)
			manifest.append({"source_id": SOURCE_ID, "category": "Medieval Dev Essentials",
				"sheet": SHEET, "atlas": [x, y], "png": path})
	var catalog := "# Medieval Dev Essentials stamps\n\nIndices in the shared TileMap Patterns tab.\n\n"
	for stamp in STAMPS:
		var name := "Medieval - " + str(stamp[0])
		var index := -1
		for i in tiles.get_patterns_count():
			if tiles.get_pattern(i).resource_name == name:
				index = i
				break
		var pattern := TileMapPattern.new()
		pattern.resource_name = name
		var rect: Rect2i = stamp[1]
		for y in rect.size.y:
			for x in rect.size.x:
				var offset := Vector2i(x, y)
				if source.has_tile(rect.position + offset):
					pattern.set_cell(offset, SOURCE_ID, rect.position + offset, 0)
		assert(not pattern.is_empty())
		if index == -1:
			index = tiles.add_pattern(pattern)
		else:
			# Refresh only this importer's named stamp, keeping its palette index stable.
			tiles.remove_pattern(index)
			tiles.add_pattern(pattern, index)
		catalog += "- %d: %s\n" % [index, name]
	var manifest_file := FileAccess.open(CUTS + "manifest.json", FileAccess.WRITE)
	manifest_file.store_string(JSON.stringify(manifest, "\t") + "\n")
	var catalog_file := FileAccess.open("res://levels/shop/MEDIEVAL_PATTERNS.md", FileAccess.WRITE)
	catalog_file.store_string(catalog)
	print("MEDIEVAL: %d tiles, %d object stamps. Existing sources and layouts preserved." % [manifest.size(), STAMPS.size()])
