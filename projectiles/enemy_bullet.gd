extends Area2D

@export var speed: float = 160.0
@export var damage: float = 1.0
@export var lifetime: float = 3.0

var direction := Vector2.RIGHT


func _ready() -> void:
	area_entered.connect(_on_area_entered)
	body_entered.connect(_on_body_entered)


func setup(travel_direction: Vector2) -> void:
	direction = travel_direction.normalized()
	rotation = direction.angle()


func _physics_process(delta: float) -> void:
	global_position += direction * speed * delta

	lifetime -= delta
	if lifetime <= 0.0:
		queue_free()


# Rock walls stop shots. The player's body shares that physics layer, so only tiles count.
func _on_body_entered(body: Node2D) -> void:
	if body is TileMapLayer:
		queue_free()


func _on_area_entered(area: Area2D) -> void:
	var target := area.get_parent()
	if target == null:
		return

	if target.has_method("is_invulnerable") and target.call("is_invulnerable"):
		return

	if target.has_method("take_damage"):
		target.call("take_damage", damage, direction)
		queue_free()
