extends Node2D

const DURATION := 2.0
const TURN_SPEED := 0.27
## Slow clockwise sweep for the radial ring (radians / sec).
const SPIN_SPEED := 0.55
const WIDTH := 24.0
const MAX_LENGTH := 580.0
const DAMAGE := 2.0
const DAMAGE_INTERVAL := 0.75
var caster: Node2D
var target: Node2D
var direction := Vector2.RIGHT
var length := MAX_LENGTH
var elapsed := 0.0
var warning_elapsed := 0.0
var active := false
## Radial ring beams sweep instead of tracking; set true for a homing single beam.
var track_target := false
var spin := true
var _damage_cooldown := 0.0


func _ready() -> void:
	add_to_group("combat_effects")
	z_index = 2


func _physics_process(delta: float) -> void:
	if not is_instance_valid(caster) or not caster.is_in_group("enemies"):
		queue_free()
		return
	global_position = caster.get_firing_origin()
	var point := (
		target.global_position + Vector2(0, 4)
		if is_instance_valid(target)
		else global_position + direction * 64.0
	)
	if active:
		elapsed += delta
		if elapsed >= DURATION:
			queue_free()
			return
		if track_target and is_instance_valid(target):
			var desired := global_position.direction_to(point)
			direction = Vector2.RIGHT.rotated(rotate_toward(direction.angle(), desired.angle(), TURN_SPEED * delta))
			caster.sprite.flip_h = direction.x < 0.0
		elif spin:
			direction = direction.rotated(SPIN_SPEED * delta)
	else:
		warning_elapsed += delta
		if spin and not track_target:
			direction = direction.rotated(SPIN_SPEED * delta)
	var query := PhysicsRayQueryParameters2D.create(global_position, global_position + direction * MAX_LENGTH, 1)
	var excluded: Array[RID] = [caster.get_rid()]
	if is_instance_valid(target):
		excluded.append(target.get_rid())
	query.exclude = excluded
	var wall := get_world_2d().direct_space_state.intersect_ray(query)
	length = global_position.distance_to(wall.position) if not wall.is_empty() else MAX_LENGTH
	if active and is_instance_valid(target):
		_damage_cooldown = maxf(0.0, _damage_cooldown - delta)
		var closest := Geometry2D.get_closest_point_to_segment(point, global_position, global_position + direction * length)
		if _damage_cooldown <= 0.0 and point.distance_to(closest) <= WIDTH * 0.5 + 6.0 and not target.is_invulnerable():
			target.take_damage(DAMAGE, direction)
			_damage_cooldown = DAMAGE_INTERVAL
	queue_redraw()


func fire() -> void:
	active = true
	elapsed = 0.0
	_damage_cooldown = 0.0
	queue_redraw()


func _draw() -> void:
	var end := direction * length
	if not active:
		var flash_on := int(warning_elapsed / 0.09) % 2 == 0
		var warning_color := Color(1.0, 0.18, 0.04, 0.8 if flash_on else 0.18)
		draw_line(Vector2.ZERO, end, warning_color, 3.0 if flash_on else 1.0)
		for distance in range(20, int(length), 30):
			draw_circle(direction * distance, 2.5, warning_color)
		draw_circle(Vector2.ZERO, 10.0 if flash_on else 7.0, warning_color)
		return
	var pulse := sin(elapsed * 45.0) * 2.0
	draw_line(Vector2.ZERO, end, Color(1.0, 0.12, 0.02, 0.22), WIDTH + 14 + pulse)
	draw_line(Vector2.ZERO, end, Color(0.95, 0.19, 0.02), WIDTH + pulse)
	draw_line(Vector2.ZERO, end, Color(1.0, 0.55, 0.08), WIDTH * 0.65)
	draw_line(Vector2.ZERO, end, Color(1.0, 0.95, 0.65), WIDTH * 0.25)
	draw_circle(Vector2.ZERO, WIDTH * 0.65 + pulse, Color(1.0, 0.55, 0.08, 0.85))
	_draw_embers()


func _draw_embers() -> void:
	var side := direction.orthogonal()
	for i in range(ceili(length / 22.0)):
		var cycle := elapsed * (2.2 + 0.2 * (i % 4)) + i * 0.618
		var progress := fposmod(cycle, 1.0)
		# Keep the launch parameters stable for each ember's lifetime.
		var launch := hash(Vector3i(i, floori(cycle), get_instance_id()))
		var forward_travel := float((launch >> 6) & 63) - 31.5
		var outward_travel := 7.0 + float((launch >> 12) & 31) * 0.3
		var along := i * 22.0 + float(launch & 63) / 3.0 + progress * forward_travel
		var edge_fade := clampf(minf(along, length - along) / 12.0, 0.0, 1.0)
		var glow := sin(progress * PI) * edge_fade
		if glow <= 0.0:
			continue
		var outward := side if (launch & (1 << 17)) == 0 else -side
		var point := direction * along + outward * (WIDTH * 0.4 + progress * outward_travel)
		var travel := direction * forward_travel + outward * outward_travel
		var tail := point - travel.normalized() * (3.0 + progress * 4.0)
		draw_circle(point, 6.0, Color(1.0, 0.22, 0.02, glow * 0.16))
		draw_circle(point, 3.5, Color(1.0, 0.42, 0.03, glow * 0.35))
		draw_line(tail, point, Color(1.0, 0.48, 0.06, glow * 0.75), 2.0)
		draw_circle(point, 1.4, Color(1.0, 0.9, 0.5, glow))
