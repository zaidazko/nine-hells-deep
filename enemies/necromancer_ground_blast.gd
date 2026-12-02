extends Node2D

## Fixed red circle telegraph. Outline flashes for `warn_time`, damages once,
## then holds a solid red glow for `glow_time` before freeing.

const PLAYER_HURT_OFFSET := Vector2(0, 4)

@export var radius: float = 38.0
@export var damage: float = 3.0
@export var warn_time: float = 1.0
@export var glow_time: float = 1.0

var elapsed := 0.0
var exploded := false
var _glow_left := 0.0


func setup(blast_radius: float, blast_damage: float, delay: float = 1.0, hold: float = 1.0) -> void:
	radius = blast_radius
	damage = blast_damage
	warn_time = delay
	glow_time = hold


func _ready() -> void:
	z_index = 3
	add_to_group("combat_effects")


func _physics_process(delta: float) -> void:
	if exploded:
		_glow_left -= delta
		queue_redraw()
		if _glow_left <= 0.0:
			queue_free()
		return
	elapsed += delta
	if elapsed >= warn_time:
		_detonate()
		return
	queue_redraw()


func _detonate() -> void:
	exploded = true
	_glow_left = glow_time
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if is_instance_valid(player):
		var offset := player.global_position + PLAYER_HURT_OFFSET - global_position
		if offset.length() <= radius + 6.0:
			if not (player.has_method("is_invulnerable") and player.is_invulnerable()):
				player.call("take_damage", damage, offset)
	queue_redraw()


func _draw() -> void:
	if exploded:
		# Solid red glow while the blast lingers after impact.
		var pulse := 0.55 + 0.2 * sin(_glow_left * 10.0)
		draw_circle(Vector2.ZERO, radius, Color(1.0, 0.08, 0.05, pulse * 0.55))
		draw_circle(Vector2.ZERO, radius * 0.7, Color(1.0, 0.2, 0.08, pulse * 0.35))
		draw_arc(Vector2.ZERO, radius, 0.0, TAU, 40, Color(1.0, 0.35, 0.2, 0.95), 3.0)
		return
	var flash_on := int(elapsed / 0.1) % 2 == 0
	var fill := Color(1.0, 0.18, 0.12, 0.22 if flash_on else 0.12)
	var outline := Color(1.0, 0.72, 0.72, 0.95) if flash_on else Color(1.0, 0.15, 0.12, 0.9)
	draw_circle(Vector2.ZERO, radius, fill)
	draw_arc(Vector2.ZERO, radius, 0.0, TAU, 40, outline, 2.0)
	var progress := clampf(elapsed / maxf(warn_time, 0.01), 0.0, 1.0)
	draw_arc(Vector2.ZERO, maxf(2.0, radius * (1.0 - progress)), 0.0, TAU, 32, outline, 1.2)
