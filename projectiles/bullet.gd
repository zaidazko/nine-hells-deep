extends Area2D

@export var speed: float = 420.0
@export var lifetime: float = 3.0
@export var damage: float = 2.0
@export var knockback_strength: float = 105.0

var direction := Vector2.RIGHT
## How many more enemies this shot passes through before it's spent.
var pierce := 0
var _hit_targets: Dictionary = {}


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


# Hard walls (mesas/cliffs) stop shots. Cover like rocks is on another layer, so shots fly over.
func _on_body_entered(body: Node2D) -> void:
	if body is TileMapLayer:
		queue_free()


func _on_area_entered(area: Area2D) -> void:
	var target := area.get_parent()
	if target == null or not target.has_method("take_damage"):
		return
	var target_id := target.get_instance_id()
	if _hit_targets.has(target_id):
		return
	_hit_targets[target_id] = true
	target.call("take_damage", damage, direction, knockback_strength)
	if pierce > 0:
		pierce -= 1
	else:
		queue_free()
