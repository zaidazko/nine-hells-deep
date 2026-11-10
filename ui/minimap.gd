extends Control

# Terrain is rasterized once; only the player marker updates during gameplay.
const RESOLUTION := 32
const FLOOR_COLOR := Color.TRANSPARENT
const WALL_COLOR := Color("77717c")
const WATER_COLOR := Color("347ca8")
const LAVA_COLOR := Color("ec6535")
var world_bounds := Rect2()
var map_rect := Rect2()
var terrain: ImageTexture
var player: Node2D


func setup(map: Node2D, tracked_player: Node2D, bounds: Rect2) -> void:
	player = tracked_player
	world_bounds = bounds
	if bounds.size.x <= 0 or bounds.size.y <= 0:
		hide()
		return
	var ratio := minf(RESOLUTION / bounds.size.x, RESOLUTION / bounds.size.y)
	var dimensions := Vector2i(maxi(1, roundi(bounds.size.x * ratio)), maxi(1, roundi(bounds.size.y * ratio)))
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
		var liquid_color := LAVA_COLOR if "lava" in layer_name or "wrath" in map.scene_file_path else WATER_COLOR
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
	return _map_point(player.global_position)


func _map_point(world_position: Vector2) -> Vector2:
	var map := player.get_tree().current_scene as Node2D
	var point := map.to_local(world_position)
	var normalized := ((point - world_bounds.position) / world_bounds.size).clamp(Vector2.ZERO, Vector2.ONE)
	return (map_rect.position + normalized * map_rect.size).clamp(map_rect.position + Vector2.ONE, map_rect.end - Vector2.ONE)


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
	for chest in get_tree().get_nodes_in_group("boon_chests"):
		if chest is Node2D and is_instance_valid(chest):
			var blip := _map_point(chest.global_position).round()
			draw_rect(Rect2(blip, Vector2(2, 2)), Color("e2b340"))
	if is_instance_valid(player):
		var marker := player_map_position().round()
		draw_rect(Rect2(marker - Vector2.ONE, Vector2(3, 3)), Color.BLACK)
		draw_rect(Rect2(marker, Vector2.ONE), Color("fff29a"))
