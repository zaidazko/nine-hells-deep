extends Area2D

# trail left by fire pact. longer rolls leave a longer flame.

var _player: Node
var _life := 1.6
var _tick := 0.15
var _reach := 12.0


func setup(player: Node, direction: Vector2, ratio: float) -> void:
	_player = player
	_reach = 12.0 * ratio
	rotation = direction.angle()
	add_to_group("combat_effects")
	collision_layer = 0
	collision_mask = 4 | 16
	monitorable = false
	var shape := CollisionShape2D.new()
	var capsule := CapsuleShape2D.new()
	capsule.radius = 5.0
	capsule.height = maxf(_reach, 11.0)
	shape.shape = capsule
	shape.rotation = PI * 0.5
	add_child(shape)


func _draw() -> void:
	var half := _reach * 0.5
	draw_line(Vector2(-half, 0), Vector2(half, 0), Color(1.0, 0.4, 0.1, 0.85), 8.0)
	draw_circle(Vector2(half, 0), 4.0, Color(1.0, 0.85, 0.35, 0.9))
	draw_circle(Vector2(-half, 0), 3.5, Color(1.0, 0.45, 0.1, 0.75))


func _process(delta: float) -> void:
	queue_redraw()
	_life -= delta
	if _life <= 0.0:
		queue_free()
		return
	_tick -= delta
	if _tick > 0.0:
		return
	_tick = 0.45
	var dealt := {}
	for area in get_overlapping_areas():
		var body := area.get_parent()
		if body == null or dealt.has(body):
			continue
		dealt[body] = true
		if body == _player:
			if body.has_method("hurt_from_own_fire"):
				body.hurt_from_own_fire(1.0)
		elif body.has_method("take_damage") and _player != null:
			var mult: float = _player.damageMultiplier * _player.boon_outgoing_mult
			body.take_damage(3.0 * mult, Vector2.ZERO, 20.0)
