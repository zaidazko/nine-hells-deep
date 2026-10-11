extends Area2D

@export var damage: float = 20.0
@export var knockback_strength: float = 280.0

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var hitbox: CollisionShape2D = $CollisionShape2D

var direction := Vector2.RIGHT
var _hit_targets: Dictionary = {}


func _ready() -> void:
	area_entered.connect(_on_area_entered)
	sprite.frame_changed.connect(_update_hitbox)
	sprite.animation_finished.connect(queue_free)
	_update_hitbox()
	sprite.play("slash")


func setup(aim_direction: Vector2) -> void:
	direction = aim_direction.normalized()
	rotation = direction.angle()


func _update_hitbox() -> void:
	# The source images are cropped: align the opening/closing tips with
	# the top/bottom of the full scratch, keeping its outer edge in place.
	var offsets: Array[Vector2] = [Vector2(3.5, -20.0), Vector2.ZERO, Vector2(-2.0, 21.5)]
	sprite.offset = offsets[sprite.frame]
	var shape := RectangleShape2D.new()
	shape.size = sprite.sprite_frames.get_frame_texture("slash", sprite.frame).get_size()
	hitbox.set_deferred("shape", shape)
	hitbox.set_deferred("position", sprite.offset)


func _on_area_entered(area: Area2D) -> void:
	var target := area.get_parent()
	if target == null or not target.has_method("take_damage"):
		return
	var target_id := target.get_instance_id()
	if _hit_targets.has(target_id):
		return
	_hit_targets[target_id] = true
	target.call("take_damage", damage, direction, knockback_strength)
