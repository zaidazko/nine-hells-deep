extends Node

## Uniform grid over living enemies so flocking queries stay O(neighbors), not O(n²).
## Cell size should stay >= the largest separation radius that queries this grid.
const CELL_SIZE: float = 32.0

var _cells: Dictionary = {}
var _built_physics_frame: int = -1


func separation_force(self_node: Node2D, radius: float, strength: float) -> Vector2:
	if radius <= 0.0 or strength == 0.0:
		return Vector2.ZERO

	_ensure_built()
	var origin := self_node.global_position
	var origin_cell := _cell_of(origin)
	var cell_radius := ceili(radius / CELL_SIZE)
	var radius_sq := radius * radius
	var push := Vector2.ZERO

	for cell_x in range(origin_cell.x - cell_radius, origin_cell.x + cell_radius + 1):
		for cell_y in range(origin_cell.y - cell_radius, origin_cell.y + cell_radius + 1):
			var bucket: Variant = _cells.get(Vector2i(cell_x, cell_y))
			if bucket == null:
				continue
			for other: Node2D in bucket:
				if other == self_node or not is_instance_valid(other):
					continue
				var away := origin - other.global_position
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

	for enemy in get_tree().get_nodes_in_group("enemies"):
		if not enemy is Node2D:
			continue
		var node := enemy as Node2D
		if not is_instance_valid(node):
			continue
		var cell := _cell_of(node.global_position)
		if not _cells.has(cell):
			_cells[cell] = []
		_cells[cell].append(node)


func _cell_of(pos: Vector2) -> Vector2i:
	return Vector2i(floori(pos.x / CELL_SIZE), floori(pos.y / CELL_SIZE))
