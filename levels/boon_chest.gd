extends Node2D

# flat boxes until the artist draws a chest

const FONT := preload("res://assets/fonts/press_start_2p/PressStart2P-Regular.ttf")
const MENU := preload("res://ui/boon_menu.gd")
const REACH := 34.0

var _player: Node2D
var _near := false


static func scatter(map: Node2D, player: Node2D, area: Rect2) -> void:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var placed: Array[Vector2] = []
	for n in 3:
		var spot := Vector2(INF, INF)
		for attempt in 50:
			var point := Vector2(
				rng.randf_range(area.position.x + 64.0, area.end.x - 64.0),
				rng.randf_range(area.position.y + 64.0, area.end.y - 64.0)
			)
			if point.distance_to(player.global_position) < 220.0:
				continue
			var crowded := false
			for other in placed:
				if point.distance_to(other) < 180.0:
					crowded = true
					break
			if crowded or not _spot_open(player, point):
				continue
			spot = point
			break
		if not spot.is_finite():
			continue
		var chest := preload("res://levels/boon_chest.gd").new()
		chest.position = map.to_local(spot)
		map.add_child(chest)
		placed.append(spot)


static func _spot_open(player: Node2D, point: Vector2) -> bool:
	var shape := RectangleShape2D.new()
	shape.size = Vector2(20, 16)
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = shape
	query.transform = Transform2D(0, point)
	query.collision_mask = 1 | 64 | 128
	var space := player.get_world_2d().direct_space_state
	if space == null:
		return false
	return space.intersect_shape(query, 1).is_empty()


func _ready() -> void:
	add_to_group("boon_chests")
	z_index = 2
	_player = get_tree().get_first_node_in_group("player") as Node2D


func _process(_delta: float) -> void:
	var near := _can_open()
	if near != _near:
		_near = near
		queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(-8, -1, 16, 10), Color(0.4, 0.24, 0.13))
	draw_rect(Rect2(-8, -5, 16, 5), Color(0.62, 0.38, 0.18))
	draw_rect(Rect2(-1, 1, 2, 3), Color(0.95, 0.78, 0.25))
	if not _near:
		return
	draw_string(FONT, Vector2(-46, -12), "E  open", HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color(1, 0.85, 0.45))


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("interact") or not _can_open():
		return
	get_viewport().set_input_as_handled()
	var menu := MENU.new()
	get_tree().current_scene.add_child(menu)
	menu.open(_player)
	queue_free()


func _can_open() -> bool:
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node2D
	if _player == null or _player.current_health <= 0.0 or get_tree().paused:
		return false
	return global_position.distance_to(_player.global_position) <= REACH
