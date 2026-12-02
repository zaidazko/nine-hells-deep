extends Node2D

## A rapid, non-recursive chain. Each living enemy is struck at most once per chain.
const JUMP_RANGE := 140.0
const JUMP_DELAY := 0.035
const STUN_DURATION := 0.5
const ARC_LIFETIME := 0.18
const IMPACT_OFFSET := Vector2(0, -5)

var _damage := 2.0
var _target_limit := 5
var _visited: Dictionary = {}
var _origin := Vector2.ZERO
var _jump_clock := 0.0
var _finished := false
var _arcs: Array[Dictionary] = []
var _sparks: Array[Dictionary] = []
var _flicker_clock := 0.0


func _ready() -> void:
	z_index = 12
	add_to_group("electric_shocks")
	add_to_group("combat_effects")
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var glow := CanvasItemMaterial.new()
	glow.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	material = glow


func start(primary: Node2D, limit: int, shock_damage: float) -> void:
	_target_limit = maxi(limit, 1)
	_damage = shock_damage
	_origin = primary.global_position + IMPACT_OFFSET
	# A lethal triggering hit still launches a chain from its impact point.
	if _can_hit(primary):
		_strike(primary)
	else:
		_jump()


func _physics_process(delta: float) -> void:
	for arc in _arcs:
		arc.age += delta
	for spark in _sparks:
		spark.age += delta
	_arcs = _arcs.filter(func(arc: Dictionary) -> bool: return arc.age < ARC_LIFETIME)
	_sparks = _sparks.filter(func(spark: Dictionary) -> bool: return spark.age < STUN_DURATION)
	_jump_clock += delta
	while not _finished and _jump_clock >= JUMP_DELAY:
		_jump_clock -= JUMP_DELAY
		_jump()
	_flicker_clock += delta
	if _flicker_clock >= 0.045:
		_flicker_clock = 0.0
		for arc in _arcs:
			arc.points = _bolt_points(arc.from, arc.to)
	queue_redraw()
	if _finished and _arcs.is_empty() and _sparks.is_empty():
		queue_free()


func _can_hit(enemy: Node) -> bool:
	return is_instance_valid(enemy) and not enemy.is_queued_for_deletion() \
		and enemy.is_in_group("enemies") and not enemy.is_in_group("bosses") \
		and float(enemy.get("current_health")) > 0.0 \
		and not _visited.has(enemy.get_instance_id())


func _jump() -> void:
	if _visited.size() >= _target_limit:
		_finished = true
		return
	var nearest: Node2D
	var closest_sq := JUMP_RANGE * JUMP_RANGE
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if not _can_hit(enemy):
			continue
		var distance_sq := _origin.distance_squared_to(enemy.global_position + IMPACT_OFFSET)
		if distance_sq < closest_sq:
			closest_sq = distance_sq
			nearest = enemy
	if nearest == null:
		_finished = true
		return
	_strike(nearest)


func _strike(enemy: Node2D) -> void:
	var impact := enemy.global_position + IMPACT_OFFSET
	if not impact.is_equal_approx(_origin):
		_arcs.append({"from": _origin, "to": impact, "points": _bolt_points(_origin, impact), "age": 0.0})
	_sparks.append({"target": weakref(enemy), "at": impact, "age": 0.0})
	_visited[enemy.get_instance_id()] = true
	_origin = impact
	# This damage does not count toward the player's next Electric Shock.
	enemy.take_damage(_damage, Vector2.ZERO, 0.0, false)
	if _can_stun(enemy):
		enemy.apply_stun(STUN_DURATION)
	_finished = _visited.size() >= _target_limit
	queue_redraw()


func _can_stun(enemy: Node) -> bool:
	return is_instance_valid(enemy) and not enemy.is_queued_for_deletion() \
		and float(enemy.get("current_health")) > 0.0 \
		and not bool(enemy.get("stun_immune"))


func _bolt_points(from: Vector2, to: Vector2) -> PackedVector2Array:
	var points := PackedVector2Array([to_local(from).round()])
	var perpendicular := from.direction_to(to).orthogonal()
	var steps := maxi(3, ceili(from.distance_to(to) / 7.0))
	for i in range(1, steps):
		var point := from.lerp(to, float(i) / steps) + perpendicular * randf_range(-5.0, 5.0)
		points.append(to_local(point).round())
	points.append(to_local(to).round())
	return points


func _draw() -> void:
	for arc in _arcs:
		var fade := 1.0 - float(arc.age) / ARC_LIFETIME
		draw_polyline(arc.points, Color(0.12, 0.35, 1.0, fade * 0.2), 7.0)
		draw_polyline(arc.points, Color(0.2, 0.7, 1.0, fade * 0.8), 3.0)
		draw_polyline(arc.points, Color(0.85, 0.98, 1.0, fade), 1.0)
	for spark in _sparks:
		var target: Node2D = spark.target.get_ref()
		var at: Vector2 = target.global_position + IMPACT_OFFSET if is_instance_valid(target) else spark.at
		at = to_local(at).round()
		var fade := 1.0 - float(spark.age) / STUN_DURATION
		var radius := 5.0 + sin(float(spark.age) * 90.0) * 2.0
		for i in 4:
			var direction := Vector2.RIGHT.rotated(i * PI * 0.5 + float(spark.age) * 16.0)
			var tip := (at + direction * radius).round()
			draw_line(tip, tip + direction.orthogonal() * 3.0, Color(0.35, 0.8, 1.0, fade), 1.0)
		if float(spark.age) < 0.1:
			draw_rect(Rect2(at - Vector2.ONE, Vector2(3, 3)), Color(0.85, 0.98, 1.0, fade))
