extends Node2D

const BULLET := preload("res://projectiles/bullet.tscn")
const FRAMES := preload("res://player/eyeball_frames.tres")

var _player: Node2D
var _cooldown := 0.3
var _angle := PI


func _ready() -> void:
	top_level = true
	_player = get_parent() as Node2D
	var sprite := AnimatedSprite2D.new()
	sprite.sprite_frames = FRAMES
	sprite.play("idle")
	add_child(sprite)


func _physics_process(delta: float) -> void:
	if _player == null or _player._is_dead:
		return
	var camera := _player.get_node_or_null("Camera2D") as Camera2D
	if camera != null and not camera.enabled:
		visible = false
		return
	visible = true

	var center: Vector2 = _player.global_position + Vector2(0, -2)
	var away := center - _player.get_global_mouse_position()
	if away.length() < 4.0:
		away = Vector2.LEFT
	_angle = lerp_angle(_angle, away.angle(), 1.0 - exp(-8.0 * delta))
	global_position = center + Vector2.RIGHT.rotated(_angle) * 22.0

	_cooldown -= delta
	if _cooldown > 0.0:
		return
	var target := _nearest_enemy()
	if target == null:
		return
	_cooldown = 0.55
	var aim := global_position.direction_to(target.global_position)
	if aim.is_zero_approx():
		return
	var parent := get_tree().current_scene
	if parent == null:
		return
	var bullet := BULLET.instantiate() as Area2D
	bullet.damage = 1.4 * _player.damageMultiplier * _player.boon_outgoing_mult
	parent.add_child(bullet)
	bullet.global_position = global_position
	bullet.call("setup", aim)


func _nearest_enemy() -> Node2D:
	var best: Node2D
	var best_distance := 260.0
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(enemy):
			continue
		var distance := global_position.distance_to(enemy.global_position)
		if distance < best_distance:
			best_distance = distance
			best = enemy
	return best
