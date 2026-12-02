extends Node2D

const COLLECT_RADIUS := 6.0
const MAX_SPEED := 260.0
const VACUUM_SPEED := 520.0
const ACCELERATION := 600.0
const SHADOW := preload("res://assets/sprites/fx/shadow.png")

@export var base_magnet_radius := 48.0

@onready var sprite: Node2D = get_child(0)
var value := 1
var target: Node2D
var speed := 0.0
var bob := randf() * TAU
var _collected := false
var _vacuum := false


func _ready() -> void:
	add_to_group("pickups")
	# Grounded shadow stays still while the pickup sprite bobs above it.
	var shadow := Sprite2D.new()
	shadow.name = "Shadow"
	shadow.texture = SHADOW
	shadow.position = Vector2(0, 4)
	shadow.scale = Vector2(7, 3) / SHADOW.get_size()
	shadow.modulate.a = 0.3
	shadow.show_behind_parent = true
	add_child(shadow)
	if sprite is AnimatedSprite2D:
		sprite.frame = randi() % sprite.sprite_frames.get_frame_count("spin")


func vacuum_to_player() -> void:
	## Level-clear suck: ignore magnet radius and fly straight to the player.
	_vacuum = true
	speed = VACUUM_SPEED


func despawn_uncollected() -> void:
	## End-of-round timeout: leftover floor loot vanishes without awarding.
	if _collected:
		return
	_collected = true
	queue_free()


func _process(delta: float) -> void:
	if _collected:
		return
	if not is_instance_valid(target):
		target = get_tree().get_first_node_in_group("player") as Node2D
	if target == null or target.current_health <= 0:
		return
	var to_target := target.global_position - global_position
	var distance := to_target.length()
	if distance < COLLECT_RADIUS:
		_collected = true
		_award()
		queue_free()
		return
	var magnet_radius := base_magnet_radius
	if "xp_magnet_multiplier" in target:
		magnet_radius *= float(target.xp_magnet_multiplier)
	if _vacuum or speed > 0.0 or distance < magnet_radius:
		var cap := VACUUM_SPEED if _vacuum else MAX_SPEED
		speed = minf(speed + ACCELERATION * delta, cap)
		if _vacuum:
			speed = cap
		global_position += to_target.normalized() * minf(speed * delta, distance)
	bob += delta * 6.0
	sprite.position.y = roundf(sin(bob))


func _award() -> void:
	pass
