extends SceneTree

## Run: Godot --headless --path . --script res://tools/build_shop_tileset.gd
## Rebuilds generated tile resources/cuts. Existing map scenes are NEVER overwritten.
const PACK := "res://assets/S Frisk - Fantasy Interior Tileset/"
const OUTPUT := "res://levels/shop/"
const CUTS := "res://assets/tiles/shop/cut_tiles/"
const SHEETS := [
	["Floors", "Floors/Floors.png"],
	["Walls", "Walls/All Walls.png"],
	["Carpets", "Carpet/All Carpets.png"],
	["Furniture", "Furniture/All Furniture.png"],
	["Chairs", "Chair/Chair.png"],
	["Items", "Items/All Items.png"],
	["Wall Decor", "Wall Decor/All Wall Decor.png"],
	["Exterior Border", "Border/Exterior Border.png"],
	["Background", "Background/background.png"],
]

var tiles := TileSet.new()
var blockers := TileSet.new()
var manifest: Array[Dictionary] = []
var patterns: Array[String] = []


func _initialize() -> void:
	tiles.tile_size = Vector2i(16, 16)
	tiles.resource_name = "S Frisk - Fantasy Interior (16 x 16)"
	DirAccess.make_dir_recursive_absolute(CUTS)
	for id in SHEETS.size():
		var source := TileSetAtlasSource.new()
		source.resource_name = SHEETS[id][0]
		source.texture = load(PACK + SHEETS[id][1])
		assert(source.texture != null, "Import the project before running the builder")
		source.texture_region_size = Vector2i(16, 16)
		tiles.add_source(source, id)
		var image := Image.new()
		assert(image.load_png_from_buffer(FileAccess.get_file_as_bytes(PACK + SHEETS[id][1])) == OK)
		var folder := CUTS + str(SHEETS[id][0]).to_snake_case() + "/"
		DirAccess.make_dir_recursive_absolute(folder)
		for y in image.get_height() / 16:
			for x in image.get_width() / 16:
				var cut := image.get_region(Rect2i(x * 16, y * 16, 16, 16))
				if cut.is_invisible():
					continue
				source.create_tile(Vector2i(x, y))
				var path := folder + "tile_%02d_%02d.png" % [x, y]
				assert(cut.save_png(path) == OK)
				manifest.append({"source_id": id, "category": SHEETS[id][0],
					"sheet": PACK + SHEETS[id][1], "atlas": [x, y], "png": path})
	# Complete 16 x 48 wall columns, preserving the author's corner/door variants.
	var wall_names := ["Wainscoting", "Stone", "Paneling", "Paneling with stone", "Plaster with stone"]
	for row in 5:
		for column in 14:
			_stamp(1, Rect2i(column, row * 3, 1, 3), "%s column %d" % [wall_names[row], column])
	_stamp(3, Rect2i(0, 0, 3, 4), "Large table")
	_stamp(3, Rect2i(3, 0, 3, 4), "U-shaped counter")
	_stamp(3, Rect2i(0, 4, 2, 2), "Small cabinet")
	_stamp(3, Rect2i(0, 6, 3, 1), "Bench")
	_stamp(3, Rect2i(3, 4, 1, 4), "Bookcase left")
	_stamp(3, Rect2i(4, 4, 1, 4), "Bookcase middle")
	_stamp(3, Rect2i(5, 4, 1, 4), "Bookcase right")
	_stamp(4, Rect2i(0, 0, 2, 2), "Chair left")
	_stamp(4, Rect2i(2, 0, 2, 2), "Chair right")
	_stamp(5, Rect2i(0, 1, 1, 2), "Red barrel")
	_stamp(5, Rect2i(1, 1, 1, 2), "Gold barrel")
	_stamp(6, Rect2i(3, 0, 2, 2), "Double door")
	_stamp(6, Rect2i(5, 0, 1, 4), "Fireplace")
	_stamp(6, Rect2i(0, 2, 3, 2), "Shop sign")
	for column in 3:
		_stamp(6, Rect2i(column, 0, 1, 2), "Banner %d" % column)
	_stamp(6, Rect2i(0, 4, 3, 1), "Shelf")
	_stamp(6, Rect2i(3, 3, 1, 1), "Painting")
	_stamp(6, Rect2i(6, 0, 1, 2), "Narrow window dark")
	_stamp(6, Rect2i(7, 0, 2, 2), "Wide window dark")
	_stamp(6, Rect2i(6, 2, 1, 2), "Narrow window light")
	_stamp(6, Rect2i(7, 2, 2, 2), "Wide window light")
	for row in 4:
		_stamp(2, Rect2i(0, row * 7, 4, 3), "Carpet %d small" % row)
		_stamp(2, Rect2i(0, row * 7 + 3, 4, 4), "Carpet %d large" % row)
	load("res://tools/add_medieval_shop_tiles.gd").install(tiles)
	assert(ResourceSaver.save(tiles, OUTPUT + "shop_tileset.tres", ResourceSaver.FLAG_CHANGE_PATH) == OK)
	_build_blockers()
	_write(CUTS + "manifest.json", JSON.stringify(manifest, "\t") + "\n")
	_write(OUTPUT + "PATTERNS.md", "# TileMap Patterns\n\nZero-based pattern indices, in palette order.\n\n" + "\n".join(patterns) + "\n")
	_make_scene(false)
	_make_scene(true)
	print("SHOP: %d original tiles plus Medieval tiles, %d patterns, %d sheets; existing layouts preserved." % [manifest.size(), tiles.get_patterns_count(), tiles.get_source_count()])
	quit()


func _stamp(source_id: int, rect: Rect2i, label: String) -> void:
	var source := tiles.get_source(source_id) as TileSetAtlasSource
	var pattern := TileMapPattern.new()
	for y in rect.size.y:
		for x in rect.size.x:
			var coords := rect.position + Vector2i(x, y)
			if source.has_tile(coords):
				pattern.set_cell(Vector2i(x, y), source_id, coords, 0)
	if not pattern.is_empty():
		patterns.append("- %d: %s" % [tiles.add_pattern(pattern), label])


func _build_blockers() -> void:
	blockers.tile_size = Vector2i(16, 16)
	blockers.add_physics_layer()
	blockers.set_physics_layer_collision_layer(0, 1) # Existing World layer.
	blockers.set_physics_layer_collision_mask(0, 0)
	var source := TileSetAtlasSource.new()
	source.resource_name = "Solid World Cell"
	source.texture = load(OUTPUT + "blocker.svg")
	source.texture_region_size = Vector2i(16, 16)
	blockers.add_source(source, 0)
	source.create_tile(Vector2i.ZERO)
	var data := source.get_tile_data(Vector2i.ZERO, 0)
	data.add_collision_polygon(0)
	data.set_collision_polygon_points(0, 0, PackedVector2Array([
		Vector2(-8, -8), Vector2(8, -8), Vector2(8, 8), Vector2(-8, 8)]))
	assert(ResourceSaver.save(blockers, OUTPUT + "shop_blockers.tres", ResourceSaver.FLAG_CHANGE_PATH) == OK)


func _make_scene(example: bool) -> void:
	var path := OUTPUT + ("shop_example.tscn" if example else "shop_area.tscn")
	if FileAccess.file_exists(path):
		return
	var root := Node2D.new()
	root.name = "ShopExample" if example else "ShopArea"
	root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	root.set_script(load(OUTPUT + "shop_area.gd"))
	var bounds := load(OUTPUT + "room_bounds.tscn").instantiate() as Node2D
	bounds.position = Vector2(48, 32)
	_add(root, bounds, root)
	var layers := {}
	var names := ["Floor", "Rugs", "Walls", "Furniture", "Decor", "Foreground", "Blockers"]
	var depths := [-10, -9, -8, -5, -4, 5, 10]
	for index in names.size():
		var layer := TileMapLayer.new()
		layer.name = names[index]
		layer.z_index = depths[index]
		layer.tile_set = blockers if names[index] == "Blockers" else tiles
		_add(root, layer, root)
		layers[names[index]] = layer
	for marker_name in ["PlayerSpawn", "ShopkeeperSpot", "ExitSpot"]:
		var marker := Marker2D.new()
		marker.name = marker_name
		marker.position = Vector2(224, 152) if marker_name == "PlayerSpawn" else Vector2(224, 80)
		if marker_name == "ExitSpot":
			marker.position = Vector2(224, 216)
		_add(root, marker, root)
	var player := CharacterBody2D.new()
	player.name = "PreviewPlayer"
	player.position = Vector2(224, 152)
	player.collision_layer = 256
	player.collision_mask = 1
	player.motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	player.set_script(load(OUTPUT + "preview_player.gd"))
	_add(root, player, root)
	var sprite := AnimatedSprite2D.new()
	sprite.name = "AnimatedSprite2D"
	sprite.sprite_frames = load("res://player/player_frames.tres")
	sprite.animation = "idle_down"
	_add(player, sprite, root)
	var shape := CollisionShape2D.new()
	shape.name = "CollisionShape2D"
	shape.shape = RectangleShape2D.new()
	shape.shape.size = Vector2(10, 8)
	shape.position.y = 8
	_add(player, shape, root)
	var camera := Camera2D.new()
	camera.name = "Camera2D"
	camera.position = Vector2(224, 136)
	_add(root, camera, root)
	if example:
		_paint_example(layers)
	var scene := PackedScene.new()
	assert(scene.pack(root) == OK)
	assert(ResourceSaver.save(scene, path) == OK)
	root.free()


func _paint_example(layers: Dictionary) -> void:
	for y in range(2, 15):
		for x in range(3, 25):
			layers.Floor.set_cell(Vector2i(x, y), 0, Vector2i(1, 0))
	for x in range(3, 25):
		var column := 0 if x == 3 else (2 if x == 24 else 1)
		for row in 3:
			layers.Walls.set_cell(Vector2i(x, row + 2), 1, Vector2i(column, row))
			layers.Blockers.set_cell(Vector2i(x, row + 2), 0, Vector2i.ZERO)
		layers.Blockers.set_cell(Vector2i(x, 15), 0, Vector2i.ZERO)
	for y in range(5, 15):
		for x in [3, 24]:
			layers.Walls.set_cell(Vector2i(x, y), 7, Vector2i(0, 0))
			layers.Blockers.set_cell(Vector2i(x, y), 0, Vector2i.ZERO)
	_paint_rect(layers.Rugs, 2, Rect2i(0, 14, 4, 3), Vector2i(12, 9))
	_paint_rect(layers.Furniture, 3, Rect2i(3, 0, 3, 4), Vector2i(12, 5))
	_paint_rect(layers.Decor, 6, Rect2i(0, 2, 3, 2), Vector2i(12, 2))
	for y in range(5, 9):
		for x in range(12, 15):
			if y >= 7 or x != 13:
				layers.Blockers.set_cell(Vector2i(x, y), 0, Vector2i.ZERO)


func _paint_rect(layer: TileMapLayer, source_id: int, rect: Rect2i, at: Vector2i) -> void:
	var source := tiles.get_source(source_id) as TileSetAtlasSource
	for y in rect.size.y:
		for x in rect.size.x:
			var offset := Vector2i(x, y)
			if source.has_tile(rect.position + offset):
				layer.set_cell(at + offset, source_id, rect.position + offset)


func _add(parent: Node, child: Node, owner_node: Node) -> void:
	parent.add_child(child)
	child.owner = owner_node


func _write(path: String, contents: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	assert(file != null)
	file.store_string(contents)
