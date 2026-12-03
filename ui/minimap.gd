extends Control

# Terrain is rasterized once and the markers are drawn over it.
const RESOLUTION := 32
const FLOOR_COLOR := Color.TRANSPARENT
const WALL_COLOR := Color("77717c")
const WATER_COLOR := Color("347ca8")
const LAVA_COLOR := Color("ec6535")
var world_bounds := Rect2()
var map_rect := Rect2()
var terrain: ImageTexture
var player: Node2D
var portal: Node2D
var _map: Node2D


func setup(map: Node2D, tracked_player: Node2D, bounds: Rect2) -> void:
	_map = map
	portal = null
	player = tracked_player
	world_bounds = bounds
	if bounds.size.x <= 0 or bounds.size.y <= 0:
		hide()
		return
	var ratio := minf(RESOLUTION / bounds.size.x, RESOLUTION / bounds.size.y)
	var dimensions := Vector2i(maxi(1, roundi(bounds.size.x * ratio)), maxi(1, roundi(bounds.size.y * ratio)))
	# Corridor maps (Greed/Treachery) collapse the short axis to 1px; keep a
	# few pixels so walls/water and the player marker remain readable.
	if dimensions.x < 3 and bounds.size.y > bounds.size.x:
		dimensions.x = 3
		dimensions.y = mini(RESOLUTION, maxi(3, roundi(bounds.size.y / bounds.size.x * 3.0)))
	elif dimensions.y < 3 and bounds.size.x > bounds.size.y:
		dimensions.y = 3
		dimensions.x = mini(RESOLUTION, maxi(3, roundi(bounds.size.x / bounds.size.y * 3.0)))
	map_rect = Rect2(Vector2(size.x - dimensions.x - 2, 2).round(), Vector2(dimensions))
	var image := Image.create(dimensions.x, dimensions.y, false, Image.FORMAT_RGBA8)
	image.fill(FLOOR_COLOR)
	for node in map.find_children("*", "TileMapLayer", true, false):
		var layer := node as TileMapLayer
		if not layer.enabled or not layer.visible or layer.tile_set == null:
			continue
		var layer_name := String(layer.name).to_lower()
		var liquid := "water" in layer_name or "lava" in layer_name
		var bridge := "bridge" in layer_name
		var map_path := map.scene_file_path.to_lower()
		var lava_map := "wrath" in map_path or "violence" in map_path or "heresy" in map_path
		var liquid_color := LAVA_COLOR if "lava" in layer_name or lava_map else WATER_COLOR
		for cell in layer.get_used_cells():
			var data := layer.get_cell_tile_data(cell)
			if data == null:
				continue
			var blocked := false
			for physics_layer in layer.tile_set.get_physics_layers_count():
				if data.get_collision_polygons_count(physics_layer) > 0:
					blocked = true
					break
			if not blocked and not bridge:
				continue
			var color := FLOOR_COLOR if bridge else (liquid_color if liquid else WALL_COLOR)
			var half_tile := Vector2(layer.tile_set.tile_size) * 0.5
			var corner := map.to_local(layer.to_global(layer.map_to_local(cell) - half_tile))
			var opposite := map.to_local(layer.to_global(layer.map_to_local(cell) + half_tile))
			var start := (corner - bounds.position) / bounds.size * Vector2(dimensions)
			var end := (opposite - bounds.position) / bounds.size * Vector2(dimensions)
			var pixel_rect := Rect2i(Vector2i(start.floor()), Vector2i(end.ceil() - start.floor()))
			image.fill_rect(pixel_rect.intersection(Rect2i(Vector2i.ZERO, dimensions)), color)
	terrain = ImageTexture.create_from_image(image)
	show()
	queue_redraw()


func player_map_position() -> Vector2:
	return _marker_position(player)


func _marker_position(target: Node2D) -> Vector2:
	var point := _map.to_local(target.global_position)
	var normalized := ((point - world_bounds.position) / world_bounds.size).clamp(Vector2.ZERO, Vector2.ONE)
	var inset := Vector2(minf(1.0, map_rect.size.x * 0.5), minf(1.0, map_rect.size.y * 0.5))
	return (map_rect.position + normalized * map_rect.size).clamp(map_rect.position + inset, map_rect.end - inset)


func _process(_delta: float) -> void:
	if terrain != null and is_instance_valid(player):
		queue_redraw()


func _draw() -> void:
	if terrain == null:
		return
	draw_texture_rect(terrain, map_rect, false)
	# Pixel-aligned solid strips keep the map boundary clean and unbroken.
	var border := Color("b4a69a")
	draw_rect(Rect2(map_rect.position - Vector2.ONE, Vector2(map_rect.size.x + 2, 1)), border)
	draw_rect(Rect2(Vector2(map_rect.position.x - 1, map_rect.end.y), Vector2(map_rect.size.x + 2, 1)), border)
	draw_rect(Rect2(map_rect.position - Vector2(1, 0), Vector2(1, map_rect.size.y)), border)
	draw_rect(Rect2(Vector2(map_rect.end.x, map_rect.position.y), Vector2(1, map_rect.size.y)), border)
	var has_player := is_instance_valid(player)
	var marker := Vector2.ZERO
	if has_player:
		marker = player_map_position().round()
		draw_rect(Rect2(marker - Vector2.ONE, Vector2(3, 3)), Color.BLACK)
	if is_instance_valid(portal):
		var center := _marker_position(portal).round().clamp(map_rect.position + Vector2.ONE, map_rect.end - Vector2(2, 2))
		# Four bright pixels leave the player dot visible when the markers overlap.
		for direction: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
			draw_rect(Rect2(center + direction, Vector2.ONE), Color("53ef72"))
	if has_player:
		draw_rect(Rect2(marker, Vector2.ONE), Color("fff29a"))
