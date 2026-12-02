extends Node2D

const RADIUS := 48.0
const BAND_WIDTH := 12.0
const SPEED := 76.0
const LIFETIME := 3.0
const ARM_TIME := 0.35
const DAMAGE := 3.0

var target: Node2D
var _age := 0.0
var _hit_cooldown := 0.0


func _ready() -> void:
	top_level = true
	global_position = get_parent().global_position
	z_index = 1


func _physics_process(delta: float) -> void:
	_age += delta
	if _age >= LIFETIME or not is_instance_valid(target):
		queue_free()
		return
	_hit_cooldown = maxf(0.0, _hit_cooldown - delta)
	if _age >= ARM_TIME:
		global_position = global_position.move_toward(target.global_position, SPEED * delta)
		var distance := global_position.distance_to(target.global_position)
		if _hit_cooldown <= 0.0 and absf(distance - RADIUS) <= BAND_WIDTH:
			_hit_cooldown = 0.65
			target.take_damage(DAMAGE, global_position.direction_to(target.global_position))
	queue_redraw()


func _draw() -> void:
	var opacity := minf(_age / ARM_TIME, clampf((LIFETIME - _age) / 0.4, 0.0, 1.0))
	draw_arc(Vector2.ZERO, RADIUS, 0.0, TAU, 32, Color(0.95, 0.23, 0.08, opacity * 0.8), 2.0)
	for i in 24:
		var angle := TAU * i / 24.0 + _age * 3.8
		var tip := (Vector2.from_angle(angle) * (RADIUS + 3.0 * sin(_age * 20.0 + i))).round()
		draw_rect(Rect2(tip - Vector2(2, 5), Vector2(4, 7)), Color(1.0, 0.36, 0.07, opacity))
		draw_rect(Rect2(tip - Vector2(1, 3), Vector2(2, 4)), Color(1.0, 0.78, 0.28, opacity))
