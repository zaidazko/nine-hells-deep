extends Area2D

## Wide bone shield. Blocks player projectiles only; bodies walk straight through.

const PLAYER_PROJECTILES_LAYER_BIT := 2

@export var lifetime := 4.2
## Local size: x = depth along facing, y = width across the front.
@export var size := Vector2(18, 192)

var _life := 0.0
var _pulse := 0.0


func setup(wall_size: Vector2, facing: Vector2) -> void:
	size = wall_size
	if not facing.is_zero_approx():
		rotation = facing.angle()
	if is_inside_tree():
		_ensure_shape()
		queue_redraw()


func _ready() -> void:
	_life = lifetime
	collision_layer = 0
	collision_mask = PLAYER_PROJECTILES_LAYER_BIT
	monitoring = true
	monitorable = false
	z_index = 2
	area_entered.connect(_on_area_entered)
	_ensure_shape()


func _ensure_shape() -> void:
	var existing := get_node_or_null("CollisionShape2D") as CollisionShape2D
	if existing == null:
		existing = CollisionShape2D.new()
		existing.name = "CollisionShape2D"
		add_child(existing)
	var rect := existing.shape as RectangleShape2D
	if rect == null:
		rect = RectangleShape2D.new()
		existing.shape = rect
	rect.size = size


func _physics_process(delta: float) -> void:
	_life -= delta
	_pulse += delta * 6.0
	queue_redraw()
	if _life <= 0.0:
		queue_free()


func _on_area_entered(area: Area2D) -> void:
	# Mask already limits us to PlayerProjectiles; free any shot that crosses the wall.
	if (area.collision_layer & PLAYER_PROJECTILES_LAYER_BIT) == 0:
		return
	area.queue_free()


func _draw() -> void:
	var alpha := clampf(_life / maxf(lifetime * 0.35, 0.01), 0.0, 1.0) * 0.9
	var pulse := 1.0 + sin(_pulse) * 0.03
	var draw_size := size * pulse
	var glow := Color(0.72, 0.7, 0.6, 0.22 * alpha)
	var fill := Color(0.82, 0.78, 0.68, 0.35 * alpha)
	var edge := Color(0.95, 0.9, 0.8, alpha)
	var rect := Rect2(-draw_size * 0.5, draw_size)
	draw_rect(rect, glow, true)
	draw_rect(rect.grow(-2.0), fill, true)
	draw_rect(rect, edge, false, 1.5)
	# Rib accents so the barrier reads as a wall, not a floating box.
	var ribs := 5
	for i in ribs:
		var t := (float(i) + 0.5) / float(ribs)
		var y := lerpf(-draw_size.y * 0.5, draw_size.y * 0.5, t)
		draw_line(Vector2(-draw_size.x * 0.35, y), Vector2(draw_size.x * 0.35, y), Color(0.9, 0.86, 0.76, 0.55 * alpha), 1.0)
