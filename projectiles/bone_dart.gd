extends Area2D

## Side-fired bone splinters. Short range chip damage — flanks only.

const SHEET := preload("res://assets/sprites/projectiles/New_All_Fire_Bullet_Pixel_16x16/All_Fire_Bullet_Pixel_16x16_00.png")
const FRAME_REGIONS := [
	Rect2(256, 128, 16, 16),
	Rect2(272, 128, 16, 16),
	Rect2(288, 128, 16, 16),
	Rect2(304, 128, 16, 16),
]
const BONE_MODULATE := Color(1.45, 1.28, 1.05, 1.0)

@export var speed: float = 260.0
@export var lifetime: float = 0.55
@export var damage: float = 1.0
@export var knockback_strength: float = 40.0

var direction := Vector2.RIGHT
var _sprite: Sprite2D
var _frame_clock := 0.0
var _frame_index := 0
var _hit := false


func _ready() -> void:
	collision_layer = 2 # PlayerProjectiles
	collision_mask = 5 # World + EnemyHurtboxes
	monitoring = true
	monitorable = false
	area_entered.connect(_on_area_entered)
	body_entered.connect(_on_body_entered)
	_build_visual()
	rotation = direction.angle()
	add_to_group(RunState.PLAYER_PROJECTILE_GROUP)
	RunState.apply_player_projectile_opacity(self)


func setup(travel_direction: Vector2, dart_damage: float) -> void:
	direction = travel_direction.normalized()
	damage = dart_damage
	rotation = direction.angle()


func _build_visual() -> void:
	_sprite = Sprite2D.new()
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_sprite.modulate = BONE_MODULATE
	_sprite.scale = Vector2(0.85, 0.85)
	add_child(_sprite)
	_set_frame(0)

	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 3.5
	shape.shape = circle
	add_child(shape)


func _set_frame(index: int) -> void:
	_frame_index = clampi(index, 0, FRAME_REGIONS.size() - 1)
	var atlas := AtlasTexture.new()
	atlas.atlas = SHEET
	atlas.region = FRAME_REGIONS[_frame_index]
	_sprite.texture = atlas


func _physics_process(delta: float) -> void:
	global_position += direction * speed * delta
	lifetime -= delta
	_frame_clock += delta
	if _frame_clock >= 0.07:
		_frame_clock = 0.0
		_set_frame((_frame_index + 1) % FRAME_REGIONS.size())
	if lifetime <= 0.0:
		queue_free()


func _on_body_entered(body: Node2D) -> void:
	if body is TileMapLayer:
		queue_free()


func _on_area_entered(area: Area2D) -> void:
	if _hit:
		return
	var target := area.get_parent()
	if target == null or not target.has_method("take_damage"):
		return
	_hit = true
	target.call("take_damage", damage, direction, knockback_strength)
	queue_free()
