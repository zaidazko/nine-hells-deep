extends Area2D

# trail left by fire pact. hurts enemies, and the player if they walk back in.

var _player: Node
var _life := 1.6
var _tick := 0.15


func setup(player: Node) -> void:
	_player = player
	collision_layer = 0
	collision_mask = 4 | 16
	monitorable = false
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 7.0
	shape.shape = circle
	add_child(shape)


func _draw() -> void:
	draw_circle(Vector2.ZERO, 6.0, Color(1.0, 0.4, 0.1, 0.8))
	draw_circle(Vector2.ZERO, 3.0, Color(1.0, 0.85, 0.35, 0.9))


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
