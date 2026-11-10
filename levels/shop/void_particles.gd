extends CPUParticles2D

## Screen-space ambience, masked away from the room's painted walls and doorway.
var _room_layers: Array[TileMapLayer] = []
var _viewport_size := Vector2.ZERO


func _ready() -> void:
	for layer_name in ["Walls", "Foreground"]:
		var layer := get_node_or_null("../../" + layer_name) as TileMapLayer
		if layer != null:
			_room_layers.append(layer)
	_refresh_bounds()
	emitting = true


func _process(_delta: float) -> void:
	_refresh_bounds()


func _refresh_bounds() -> void:
	var view_size := get_viewport_rect().size
	if view_size != _viewport_size:
		_viewport_size = view_size
		position = view_size * 0.5
		emission_rect_extents = view_size * 0.5 + Vector2(16, 16)
	var room := Rect2()
	var has_room := false
	for layer in _room_layers:
		var cells := layer.get_used_rect()
		if cells.size == Vector2i.ZERO or layer.tile_set == null:
			continue
		var tile_size := Vector2(layer.tile_set.tile_size)
		var local_rect := Rect2(Vector2(cells.position) * tile_size, Vector2(cells.size) * tile_size)
		var screen_rect := layer.get_global_transform_with_canvas() * local_rect
		room = room.merge(screen_rect) if has_room else screen_rect
		has_room = true
	# Blank templates still reserve their marked room area for painting.
	if not has_room:
		var bounds := get_node_or_null("../../RoomBounds") as Node2D
		if bounds != null:
			room = bounds.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, bounds.ROOM_SIZE)
	(material as ShaderMaterial).set_shader_parameter("room_rect", Vector4(room.position.x, room.position.y, room.end.x, room.end.y))
