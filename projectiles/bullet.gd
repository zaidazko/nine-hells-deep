extends Area2D

@export var speed: float = 220.0
@export var lifetime: float = 3.0

var direction := Vector2.RIGHT


func setup(travel_direction: Vector2) -> void:
	direction = travel_direction.normalized()
	rotation = direction.angle()


func _physics_process(delta: float) -> void:
	global_position += direction * speed * delta

	lifetime -= delta
	if lifetime <= 0.0:
		queue_free()
