extends Node

## Snapshot living enemy positions once per physics tick for flocking queries.
const CELL_SIZE := 16.0

var _cells: Dictionary = {}
var _positions: Dictionary[Node2D, Vector2] = {}
var _built_physics_frame: int = -1


func separation_force(self_node: Node2D, radius: float, strength: float) -> Vector2:
	if radius <= 0.0 or strength == 0.0:
		return Vector2.ZERO

	_ensure_built()
	var origin: Vector2 = _positions.get(self_node, self_node.global_position)
	var extent := Vector2(radius, radius)
	var first := _cell_of(origin - extent)
	var last := _cell_of(origin + extent)
	var radius_sq := radius * radius
	var push := Vector2.ZERO

	for cell_x in range(first.x, last.x + 1):
		for cell_y in range(first.y, last.y + 1):
			var bucket: Variant = _cells.get(Vector2i(cell_x, cell_y))
			if bucket == null:
				continue
			for position: Vector2 in bucket:
				var away := origin - position
				var dist_sq := away.length_squared()
				if dist_sq >= radius_sq or dist_sq < 0.0001:
					continue
				var distance := sqrt(dist_sq)
				push += away / distance * (1.0 - distance / radius)

	return push * strength


func _ensure_built() -> void:
	var frame := Engine.get_physics_frames()
	if frame == _built_physics_frame:
		return
	_built_physics_frame = frame
	_cells.clear()
	_positions.clear()

	for enemy in get_tree().get_nodes_in_group("enemies"):
		if not enemy is Node2D:
			continue
		var node := enemy as Node2D
		if not is_instance_valid(node):
			continue
		var position := node.global_position
		_positions[node] = position
		var cell := _cell_of(position)
		if not _cells.has(cell):
			_cells[cell] = []
		_cells[cell].append(position)


func _cell_of(pos: Vector2) -> Vector2i:
	return Vector2i(floori(pos.x / CELL_SIZE), floori(pos.y / CELL_SIZE))
