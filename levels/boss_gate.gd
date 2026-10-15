extends StaticBody2D

# Wall of fire pillars across the arena bridge. Blocks the way until the waves are
# cleared, then seals again behind the player once the boss fight starts.

const BEAM_TEXTURE := preload("res://assets/sprites/enemies/Tiny RPG Character Asset Pack 02 -Full 20 Characters/Characters(100x100 split)/Black Knight_C/Beam(projectile)/Black Knight_C_Beam.png")
## Beam frames 0-2 are the full pillar; the rest is it dying out.
const PILLAR_FRAMES := 3
const PILLAR_REGION_X := 33
const PILLAR_SIZE := Vector2(32, 58)
const GLOW := Color(1.3, 1.15, 1.1)

@export var size := Vector2(32, 16)
@export var fade_time: float = 0.6

var is_open := false
var _shape: CollisionShape2D
var _visual: Node2D


func _ready() -> void:
	collision_layer = 1
	collision_mask = 0
	_shape = CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = size
	_shape.shape = rect
	add_child(_shape)

	_visual = Node2D.new()
	_visual.modulate = GLOW
	add_child(_visual)
	var frames := _make_frames()
	var pillar_count := maxi(int(size.x / 12.0), 1)
	for i in pillar_count:
		var pillar := AnimatedSprite2D.new()
		pillar.sprite_frames = frames
		pillar.centered = false
		pillar.scale = Vector2(0.55, 0.55)
		var x := -size.x * 0.5 + (i + 0.5) * size.x / pillar_count
		pillar.position = Vector2(x - PILLAR_SIZE.x * 0.55 * 0.5, size.y * 0.5 - PILLAR_SIZE.y * 0.55)
		pillar.play("burn")
		pillar.frame = i % PILLAR_FRAMES
		_visual.add_child(pillar)


func open() -> void:
	if is_open:
		return
	is_open = true
	_shape.set_deferred("disabled", true)
	var tween := create_tween()
	tween.tween_property(_visual, "modulate:a", 0.0, fade_time)
	tween.tween_callback(_visual.hide)


func close() -> void:
	if not is_open:
		return
	is_open = false
	_shape.set_deferred("disabled", false)
	_visual.show()
	var tween := create_tween()
	tween.tween_property(_visual, "modulate:a", 1.0, fade_time * 0.5)


func _make_frames() -> SpriteFrames:
	var frames := SpriteFrames.new()
	frames.add_animation("burn")
	frames.set_animation_speed("burn", 8.0)
	frames.set_animation_loop("burn", true)
	for i in PILLAR_FRAMES:
		var atlas := AtlasTexture.new()
		atlas.atlas = BEAM_TEXTURE
		atlas.region = Rect2(Vector2(i * 100 + PILLAR_REGION_X, 0), PILLAR_SIZE)
		frames.add_frame("burn", atlas)
	return frames
