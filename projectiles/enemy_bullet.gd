extends Area2D

@export var speed: float = 160.0
@export var damage: float = 1.0
@export var lifetime: float = 3.0

var direction := Vector2.RIGHT


func _ready() -> void:
	area_entered.connect(_on_area_entered)


func setup(travel_direction: Vector2) -> void:
	direction = travel_direction.normalized()
	rotation = direction.angle()


func _physics_process(delta: float) -> void:
	global_position += direction * speed * delta

	lifetime -= delta
	if lifetime <= 0.0:
		queue_free()


func _on_area_entered(area: Area2D) -> void:
	var target := area.get_parent()
	if target != null and target.has_method("is_invulnerable") and target.call("is_invulnerable"):
		return

	# Player hurtbox architecture only for now — no Player health system yet.
	print("EnemyBullet hit: ", area.name)
	queue_free()
