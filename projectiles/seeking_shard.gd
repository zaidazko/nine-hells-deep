extends Area2D

## Slow auto-homing crystal. One target at a time — support DPS, not a delete button.

const SHEET := preload("res://assets/sprites/projectiles/New_All_Fire_Bullet_Pixel_16x16/All_Fire_Bullet_Pixel_16x16_06.png")
const FRAME_REGIONS := [
	Rect2(176, 0, 16, 16),
	Rect2(192, 0, 16, 16),
	Rect2(208, 0, 16, 16),
	Rect2(224, 0, 16, 16),
]
const SHARD_MODULATE := Color(0.7, 1.45, 1.55, 1.0)

@export var speed: float = 190.0
@export var turn_rate: float = 7.5
@export var lifetime: float = 2.2
@export var damage: float = 1.5
@export var knockback_strength: float = 0.0
@export var retarget_range: float = 220.0

var direction := Vector2.RIGHT
var _target: Node2D
var _sprite: Sprite2D
var _frame_clock := 0.0
var _frame_index := 0
var _spin := 0.0
var _hit := false


func _ready() -> void:
	collision_layer = 2 # PlayerProjectiles
	collision_mask = 5 # World + EnemyHurtboxes
	monitoring = true
	monitorable = false
	area_entered.connect(_on_area_entered)
	body_entered.connect(_on_body_entered)
	_build_visual()
	if direction.is_zero_approx():
		direction = Vector2.RIGHT
	rotation = direction.angle()
	add_to_group(RunState.PLAYER_PROJECTILE_GROUP)
	RunState.apply_player_projectile_opacity(self)


func setup(start_direction: Vector2, shard_damage: float, target: Node2D = null) -> void:
	direction = start_direction.normalized() if not start_direction.is_zero_approx() else Vector2.RIGHT
	damage = shard_damage
	_target = target
	rotation = direction.angle()


func _build_visual() -> void:
	_sprite = Sprite2D.new()
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_sprite.modulate = SHARD_MODULATE
	_sprite.scale = Vector2(1.7, 1.7)
	add_child(_sprite)
	_set_frame(0)

	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 6.5
	shape.shape = circle
	add_child(shape)


func _set_frame(index: int) -> void:
	_frame_index = clampi(index, 0, FRAME_REGIONS.size() - 1)
	var atlas := AtlasTexture.new()
	atlas.atlas = SHEET
	atlas.region = FRAME_REGIONS[_frame_index]
	_sprite.texture = atlas


func _physics_process(delta: float) -> void:
	_acquire_target()
	if is_instance_valid(_target):
		var desired: Vector2 = (_target.global_position - global_position).normalized()
		direction = direction.lerp(desired, clampf(turn_rate * delta, 0.0, 1.0)).normalized()
	global_position += direction * speed * delta
	_spin += delta * 10.0
	if _sprite != null:
		_sprite.rotation = _spin
	lifetime -= delta
	_frame_clock += delta
	if _frame_clock >= 0.1:
		_frame_clock = 0.0
		_set_frame((_frame_index + 1) % FRAME_REGIONS.size())
	if lifetime <= 0.0:
		queue_free()


func _acquire_target() -> void:
	if is_instance_valid(_target) and not _target.is_queued_for_deletion():
		if "current_health" in _target and float(_target.current_health) <= 0.0:
			_target = null
		else:
			return
	_target = null
	var tree := get_tree()
	if tree == null:
		return
	var best: Node2D = null
	var best_dist := retarget_range
	for enemy in tree.get_nodes_in_group("enemies"):
		if not is_instance_valid(enemy):
			continue
		if "current_health" in enemy and float(enemy.current_health) <= 0.0:
			continue
		var dist := global_position.distance_to(enemy.global_position)
		if dist < best_dist:
			best_dist = dist
			best = enemy
	_target = best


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
