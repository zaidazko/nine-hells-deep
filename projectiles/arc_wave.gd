extends Node2D

# Expanding crescent of fire from the Black Knight's sweep. Too wide to walk around,
# so the player has to roll through it. Hits are checked with ring math instead of a
# physics shape because the arc's size changes every frame.

const BODY_COLOR := Color(0.85, 0.1, 0.14)
## Above 1 so the core feeds the glow.
const CORE_COLOR := Color(2.2, 0.75, 0.45)
const POINTS := 48
## Rough radius of the player's hurtbox.
const PLAYER_RADIUS := 6.0
const PLAYER_HURTBOX_OFFSET := Vector2(0, 4)

@export var speed: float = 130.0
@export var start_radius: float = 20.0
@export var max_radius: float = 280.0
@export var span_degrees: float = 140.0
@export var thickness: float = 8.0
@export var damage: float = 1.0

var direction := Vector2.RIGHT
var radius: float = 0.0
var _has_hit := false


func setup(travel_direction: Vector2) -> void:
	direction = travel_direction.normalized()
	rotation = direction.angle()


func _ready() -> void:
	radius = start_radius
	z_index = 2


func _physics_process(delta: float) -> void:
	radius += speed * delta
	if radius >= max_radius:
		queue_free()
		return
	_check_player()
	queue_redraw()


func _check_player() -> void:
	if _has_hit:
		return
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if player == null or (player.has_method("is_invulnerable") and player.is_invulnerable()):
		return
	var offset := player.global_position + PLAYER_HURTBOX_OFFSET - global_position
	var distance := offset.length()
	if absf(distance - radius) > thickness * 0.5 + PLAYER_RADIUS:
		return
	# The tapered tips don't hurt, so only the inner 90% of the span counts.
	if absf(direction.angle_to(offset)) > deg_to_rad(span_degrees) * 0.45:
		return
	_has_hit = true
	player.call("take_damage", damage, offset)


func _draw() -> void:
	var fade := clampf((max_radius - radius) / (max_radius * 0.2), 0.0, 1.0)
	_draw_band(thickness, Color(BODY_COLOR, fade))
	_draw_band(thickness * 0.35, Color(CORE_COLOR, fade))


# Crescent band around the origin, thickest in the middle and tapering to points.
func _draw_band(width: float, color: Color) -> void:
	var half_span := deg_to_rad(span_degrees) * 0.5
	var outer := PackedVector2Array()
	var inner := PackedVector2Array()
	for i in POINTS + 1:
		var t := float(i) / POINTS * 2.0 - 1.0
		var half_width := width * 0.5 * sqrt(1.0 - t * t)
		var angle := t * half_span
		outer.append(Vector2.from_angle(angle) * (radius + half_width))
		inner.append(Vector2.from_angle(angle) * (radius - half_width))
	inner.reverse()
	draw_colored_polygon(outer + inner, color)
