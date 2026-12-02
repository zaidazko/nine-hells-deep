extends Area2D

## First bullet set, row below the top — pulsing orbs from All_Fire_Bullet_…_06.
const SHOTGUN_FRAMES := preload("res://projectiles/shotgun_bullet_frames.tres")

@export var speed: float = 420.0
@export var lifetime: float = 3.0
@export var damage: float = 2.0
@export var knockback_strength: float = 105.0
@export var explosion_radius: float = 40.0
## Distance over which shotgun pellets lose almost all speed.
@export var shotgun_falloff_distance: float = 110.0

var direction := Vector2.RIGHT
## How many more enemies this shot passes through before it's spent.
var pierce := 0
var unlimited_pierce := false
var explosive := false
var explosion_damage_ratio := 0.0
var shotgun_pellet := false
var counts_for_shock := false
var is_crit := false
var _hit_targets: Dictionary = {}
var _initial_speed: float = 420.0
var _distance_traveled: float = 0.0
var _shotgun_visual_applied := false


func _ready() -> void:
	area_entered.connect(_on_area_entered)
	body_entered.connect(_on_body_entered)
	if shotgun_pellet:
		_apply_shotgun_visual()
	add_to_group(RunState.PLAYER_PROJECTILE_GROUP)
	RunState.apply_player_projectile_opacity(self)


func setup(travel_direction: Vector2) -> void:
	direction = travel_direction.normalized()
	rotation = direction.angle()
	_initial_speed = speed
	_distance_traveled = 0.0
	if shotgun_pellet:
		_apply_shotgun_visual()


func _apply_shotgun_visual() -> void:
	if _shotgun_visual_applied:
		return
	_shotgun_visual_applied = true
	var sprite := get_node_or_null("AnimatedSprite2D") as AnimatedSprite2D
	if sprite != null:
		sprite.sprite_frames = SHOTGUN_FRAMES
		sprite.animation = &"travel"
		sprite.scale = Vector2.ONE * randf_range(0.9, 1.15)
		sprite.modulate = Color(1.4, 1.4, 1.4, 1.0)
		sprite.play("travel")
		sprite.frame = randi() % maxi(sprite.sprite_frames.get_frame_count("travel"), 1)
	# Keep the default 16x16 bullet hitbox (radius 5).


func _physics_process(delta: float) -> void:
	var step := direction * speed * delta
	global_position += step
	_distance_traveled += step.length()
	if shotgun_pellet and shotgun_falloff_distance > 0.0:
		# Steep linear decay so close range hits hard and pellets vanish quickly.
		var t := clampf(_distance_traveled / shotgun_falloff_distance, 0.0, 1.0)
		speed = _initial_speed * (1.0 - t)
		# Cut pellets once they've mostly spent their travel, before they crawl.
		if speed <= 70.0 or t >= 0.92:
			queue_free()
			return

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
	target.call("take_damage", damage, direction, knockback_strength, counts_for_shock, is_crit)
	if explosive and explosion_damage_ratio > 0.0:
		_explode_around(target)
	if unlimited_pierce:
		return
	# Shotgun pellets always disappear on contact; other shots may pierce.
	if shotgun_pellet or pierce <= 0:
		queue_free()
	else:
		pierce -= 1


func _explode_around(primary: Node) -> void:
	var splash := damage * explosion_damage_ratio
	if splash <= 0.0:
		return
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if enemy == primary or not is_instance_valid(enemy):
			continue
		if not enemy.has_method("take_damage"):
			continue
		if global_position.distance_to(enemy.global_position) > explosion_radius:
			continue
		enemy.call("take_damage", splash, direction, knockback_strength * 0.45)
