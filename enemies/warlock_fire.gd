extends Node2D

const TEXTURE := preload("res://assets/sprites/enemies/Tiny RPG Character Asset Pack 02 -Full 20 Characters/Characters(100x100 split)/Warlock/Warlock/Warlock_Attack02_Effect.png")
var caster: Node2D
var target: Node2D
var radius := 24.0
var damage := 2.0
## Places under the player briefly, then hangs longer before detonating.
var tracking_time := 0.3
var escape_time := 0.85
var elapsed := 0.0
var exploded := false
var sprite: AnimatedSprite2D


func _ready() -> void:
	add_to_group("combat_effects")
	sprite = AnimatedSprite2D.new()
	var frames := SpriteFrames.new()
	frames.set_animation_loop("default", false)
	frames.set_animation_speed("default", 12)
	# The first three cells are the buildup; the full fire starts at cell 3.
	for i in range(3, TEXTURE.get_width() / 100):
		var atlas := AtlasTexture.new()
		atlas.atlas = TEXTURE
		atlas.region = Rect2(i * 100, 0, 100, 100)
		frames.add_frame("default", atlas)
	sprite.sprite_frames = frames
	sprite.position = Vector2(0, -15)
	sprite.scale = Vector2(1.5, 1.5)
	sprite.visible = false
	sprite.animation_finished.connect(queue_free)
	add_child(sprite)


func _physics_process(delta: float) -> void:
	if exploded:
		return
	if not is_instance_valid(caster) or not caster.is_in_group("enemies") or not is_instance_valid(target):
		queue_free()
		return
	if elapsed < tracking_time:
		global_position = target.global_position + Vector2(0, 4)
	elapsed += delta
	if elapsed >= tracking_time + escape_time:
		exploded = true
		sprite.show()
		sprite.play()
		if global_position.distance_to(target.global_position + Vector2(0, 4)) <= radius + 6:
			target.take_damage(damage, global_position.direction_to(target.global_position))
	queue_redraw()


func _draw() -> void:
	if exploded:
		return
	var locked := elapsed >= tracking_time
	var color := Color(1, 0.2, 0.02, 0.9) if locked else Color(1, 0.65, 0.1, 0.65)
	draw_circle(Vector2.ZERO, radius, Color(color, 0.15))
	draw_arc(Vector2.ZERO, radius, 0, TAU, 32, color, 2.0)
	if locked:
		var progress := clampf((elapsed - tracking_time) / escape_time, 0, 1)
		draw_arc(Vector2.ZERO, maxf(1, radius * (1 - progress)), 0, TAU, 32, color, 1.0)
	draw_line(Vector2(-5, 0), Vector2(5, 0), color)
	draw_line(Vector2(0, -5), Vector2(0, 5), color)
