extends Node2D

const BEAM := preload("res://assets/sprites/enemies/Tiny RPG Character Asset Pack 02 -Full 20 Characters/Projectile/Eyeball Monster_Beam.png")
var caster: Node2D
var target: Node2D
var direction := Vector2.RIGHT
var max_length := 520.0
var length := 520.0
var damage := 2.0
var beam_width := 8.0
var fired := false
var elapsed := 0.0
var _hit := false


func _ready() -> void:
	add_to_group("combat_effects")


func _physics_process(delta: float) -> void:
	if not is_instance_valid(caster) or not caster.is_in_group("enemies"):
		queue_free()
		return
	_update_length()
	if fired:
		elapsed += delta
		if elapsed >= 0.25:
			queue_free()
			return
		if not _hit and is_instance_valid(target) and not target.is_invulnerable():
			var point := target.global_position + Vector2(0, 4)
			var closest := Geometry2D.get_closest_point_to_segment(point, global_position, global_position + direction * length)
			if point.distance_to(closest) <= beam_width * 0.5 + 6:
				_hit = true
				target.take_damage(damage, direction)
	queue_redraw()


func _update_length() -> void:
	var query := PhysicsRayQueryParameters2D.create(global_position, global_position + direction * max_length, 1)
	# The player shares the world layer; only scenery should stop the beam.
	var excluded: Array[RID] = [caster.get_rid()]
	if is_instance_valid(target):
		excluded.append(target.get_rid())
	query.exclude = excluded
	var hit := get_world_2d().direct_space_state.intersect_ray(query)
	length = global_position.distance_to(hit.position) if not hit.is_empty() else max_length


func fire() -> void:
	fired = true
	elapsed = 0
	_update_length()
	queue_redraw()


func _draw() -> void:
	if not fired:
		draw_line(Vector2.ZERO, direction * length, Color(1, 0.15, 0.25, 0.2), beam_width)
		draw_line(Vector2.ZERO, direction * length, Color(1, 0.15, 0.25, 0.9), 1)
	else:
		# Frame 1 is the bright horizontal beam; frame 2 is its fading tail.
		var frame := 1 if elapsed < 0.18 else 2
		draw_set_transform(Vector2.ZERO, direction.angle())
		draw_texture_rect_region(BEAM, Rect2(0, -8, length, 16), Rect2(frame * 100, 42, 100, 16))
