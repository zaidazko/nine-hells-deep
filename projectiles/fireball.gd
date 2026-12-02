extends "res://projectiles/bullet.gd"

const SHEET := preload("res://assets/sprites/projectiles/New_All_Fire_Bullet_Pixel_16x16/All_Fire_Bullet_Pixel_16x16_01.png")
const FIRST_FRAME := Vector2(448, 192)
const FRAME_SIZE := Vector2(32, 32)
const FRAME_TIME := 0.06
const ART_SCALE := 1.5
const FLAME_SIZES := [
	Vector2(20, 7), Vector2(24, 13), Vector2(28, 13), Vector2(32, 13), Vector2(32, 17),
]

var _flame: Sprite2D
var _hit_shape: CapsuleShape2D
var _growth_time := 0.0
var _growth_frame := 0


func _init() -> void:
	speed = 420.0
	lifetime = 6.0
	damage = 18.0
	knockback_strength = 60.0
	unlimited_pierce = true


func _ready() -> void:
	collision_layer = 2 # PlayerProjectiles
	collision_mask = 4 # EnemyHurtboxes
	monitorable = false
	super._ready()

	_flame = Sprite2D.new()
	_flame.texture = SHEET
	_flame.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_flame.region_enabled = true
	_flame.region_filter_clip_enabled = true
	_flame.scale = Vector2.ONE * ART_SCALE
	add_child(_flame)

	_hit_shape = CapsuleShape2D.new()
	var collider := CollisionShape2D.new()
	collider.shape = _hit_shape
	collider.rotation = PI * 0.5
	add_child(collider)
	_set_growth_frame(0)


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if _growth_frame >= FLAME_SIZES.size() - 1:
		return
	_growth_time += delta
	var frame := mini(int(_growth_time / FRAME_TIME), FLAME_SIZES.size() - 1)
	if frame != _growth_frame:
		_set_growth_frame(frame)


func _set_growth_frame(frame: int) -> void:
	_growth_frame = frame
	_flame.region_rect = Rect2(FIRST_FRAME + Vector2(frame * FRAME_SIZE.x, 0), FRAME_SIZE)
	var size: Vector2 = FLAME_SIZES[frame] * ART_SCALE
	_hit_shape.height = size.x
	_hit_shape.radius = size.y * 0.5
