extends Node2D

## Slow amount is fixed; upgrades only grow the aura radius.

const SLOW_AMOUNT := 0.55
const BASE_SPEED_META := "carrion_base_speed"

var slow_amount := SLOW_AMOUNT
var aura_radius := 40.0
var _player: Node2D
var _slowed: Dictionary = {} # enemy instance_id -> true


func configure(amount: float, radius: float, player: Node2D) -> void:
	_player = player
	slow_amount = clampf(amount, 0.05, 0.9)
	aura_radius = maxf(radius, 16.0)
	set_physics_process(true)
	queue_redraw()


func clear() -> void:
	_restore_all()
	slow_amount = 0.0
	aura_radius = 0.0
	set_physics_process(false)
	queue_redraw()


func _ready() -> void:
	z_as_relative = false
	z_index = -1
	modulate = Color(0.55, 0.35, 0.7, 0.55)


func _physics_process(_delta: float) -> void:
	if slow_amount <= 0.0 or aura_radius <= 0.0 or _player == null:
		return
	var tree := get_tree()
	if tree == null:
		return
	var center := global_position
	var seen := {}
	for node in tree.get_nodes_in_group("enemies"):
		if not is_instance_valid(node):
			continue
		if "current_health" in node and float(node.current_health) <= 0.0:
			_restore_enemy(node)
			continue
		var id := node.get_instance_id()
		if center.distance_to(node.global_position) <= aura_radius:
			seen[id] = true
			_apply_enemy(node)
		else:
			_restore_enemy(node)
	for id in _slowed.keys():
		if not seen.has(id):
			var enemy = instance_from_id(id)
			if is_instance_valid(enemy):
				_restore_enemy(enemy)
			_slowed.erase(id)


func _apply_enemy(enemy: Node) -> void:
	if not ("movement_speed" in enemy):
		return
	var id := enemy.get_instance_id()
	if not enemy.has_meta(BASE_SPEED_META):
		enemy.set_meta(BASE_SPEED_META, float(enemy.movement_speed))
	var base := float(enemy.get_meta(BASE_SPEED_META))
	enemy.movement_speed = base * maxf(1.0 - slow_amount, 0.12)
	_slowed[id] = true


func _restore_enemy(enemy: Node) -> void:
	if not is_instance_valid(enemy):
		return
	if enemy.has_meta(BASE_SPEED_META) and ("movement_speed" in enemy):
		enemy.movement_speed = float(enemy.get_meta(BASE_SPEED_META))
		enemy.remove_meta(BASE_SPEED_META)
	_slowed.erase(enemy.get_instance_id())


func _restore_all() -> void:
	for id in _slowed.keys():
		var enemy = instance_from_id(id)
		if is_instance_valid(enemy):
			_restore_enemy(enemy)
	_slowed.clear()


func _draw() -> void:
	if slow_amount <= 0.0 or aura_radius <= 0.0:
		return
	var fill := Color(0.45, 0.2, 0.65, 0.08 + slow_amount * 0.12)
	var edge := Color(0.7, 0.45, 0.95, 0.35 + slow_amount * 0.25)
	draw_circle(Vector2.ZERO, aura_radius, fill)
	draw_arc(Vector2.ZERO, aura_radius, 0.0, TAU, 48, edge, 1.5, true)
