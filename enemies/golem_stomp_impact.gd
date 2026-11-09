extends Node2D

# Cosmetic ground impact, anchored at the stomp rather than following the golem.
var radius := 48.0
var elapsed := 0.0
const DURATION := 0.65
var cracks: Array[PackedVector2Array] = []


func _ready() -> void:
	add_to_group("combat_effects")
	z_index = 0 # Combat effects render over ground pickups.
	for i in 9:
		var direction := Vector2.RIGHT.rotated(TAU * i / 9.0 + randf_range(-0.15, 0.15))
		var side := direction.orthogonal()
		cracks.append(PackedVector2Array([
			direction * 7,
			direction * radius * 0.35 + side * randf_range(-4, 4),
			direction * radius * 0.6 + side * randf_range(-5, 5),
			direction * radius * randf_range(0.75, 0.95),
		]))


func _process(delta: float) -> void:
	elapsed += delta
	if elapsed >= DURATION:
		queue_free()
	else:
		queue_redraw()


func _draw() -> void:
	var progress := clampf(elapsed / DURATION, 0.0, 1.0)
	var fade := 1.0 - progress
	var expansion := 1.0 - pow(1.0 - clampf(elapsed / 0.22, 0, 1), 3)
	# A brief flash, followed by a fast ring and cooling ground fissures.
	if elapsed < 0.1:
		draw_circle(Vector2.ZERO, radius * expansion, Color(1.0, 0.55, 0.12, (1.0 - elapsed / 0.1) * 0.4))
	draw_arc(Vector2.ZERO, maxf(2.0, radius * expansion), 0, TAU, 32,
		Color(0.9, 0.36, 0.08, fade * fade), maxf(1.0, 4.0 * fade))
	for crack in cracks:
		draw_polyline(crack, Color(0.18, 0.09, 0.06, fade), 3.0)
		draw_polyline(crack, Color(1.0, 0.4, 0.05, fade * fade), 1.0)
	# Small angular dust chunks burst outward and settle back to the ground.
	for i in 12:
		var direction := Vector2.RIGHT.rotated(TAU * i / 12.0)
		var point := direction * radius * (0.3 + 0.7 * expansion)
		point.y -= sin(progress * PI) * (6.0 + (i % 3) * 3.0)
		var size := 2.0 + (i % 3)
		draw_rect(Rect2(point.round(), Vector2.ONE * size), Color(0.4, 0.26, 0.16, fade))
