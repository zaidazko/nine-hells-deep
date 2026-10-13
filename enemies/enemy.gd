extends CharacterBody2D

signal died

@export var max_health: float = 30.0
@export var xpValue:int = 1
@export var movement_speed: float = 40.0
@export var detection_range: float = 500.0
@export var attack_range: float = 140.0
@export_range(0.1, 30.0, 0.1, "or_greater") var fire_rate: float = 1.0
@export var projectile_scene: PackedScene = preload("res://projectiles/enemy_bullet.tscn")
@export var flash_duration: float = 0.06
@export var knockback_decay: float = 450.0
@export var hit_pause_duration: float = 0.025

@onready var visual: Polygon2D = $Visual
@onready var projectile_spawn: Marker2D = $ProjectileSpawn

var current_health: float
var _base_visual_color: Color = Color(0.75, 0.18, 0.18, 1.0)
var _flash_time_remaining: float = 0.0
var _knockback_velocity := Vector2.ZERO
var _player: Node2D
var _fire_cooldown: float = 0.0


func _ready() -> void:
	current_health = max_health
	_base_visual_color = visual.color
	_player = get_tree().get_first_node_in_group("player") as Node2D


func _physics_process(delta: float) -> void:
	_update_flash(delta)
	_process_shooting(delta)

	var chase_velocity := _get_chase_velocity()
	_knockback_velocity = _knockback_velocity.move_toward(Vector2.ZERO, knockback_decay * delta)
	velocity = chase_velocity + _knockback_velocity
	move_and_slide()


func take_damage(amount: float, hit_direction: Vector2 = Vector2.ZERO, knockback_strength: float = 0.0) -> void:
	if amount <= 0.0 or current_health <= 0.0:
		return

	_apply_damage(amount)
	_play_hit_flash()
	_apply_knockback(hit_direction, knockback_strength)
	_request_hit_pause()

	if current_health <= 0.0:
		died.emit()
		sfx.play("enemyDeath",global_position)
		get_tree().call_group("leveling", "dropXp",global_position, xpValue)
		queue_free()
	else:
		sfx.play("enemyHit", global_position)


func _update_flash(delta: float) -> void:
	if _flash_time_remaining <= 0.0:
		return

	_flash_time_remaining = maxf(_flash_time_remaining - delta, 0.0)
	if _flash_time_remaining <= 0.0:
		visual.color = _base_visual_color


func _process_shooting(delta: float) -> void:
	_fire_cooldown = maxf(_fire_cooldown - delta, 0.0)

	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node2D
		if _player == null:
			return

	if _fire_cooldown > 0.0:
		return

	var to_player := _player.global_position - global_position
	if to_player.length() > attack_range:
		return

	_shoot(to_player)
	_fire_cooldown = 1.0 / maxf(fire_rate, 0.01)


func _shoot(shot_direction: Vector2) -> void:
	if projectile_scene == null or shot_direction.is_zero_approx():
		return

	var bullet := projectile_scene.instantiate() as Area2D
	var projectile_parent := get_tree().current_scene
	if bullet == null or projectile_parent == null:
		return

	projectile_parent.add_child(bullet)
	bullet.global_position = projectile_spawn.global_position
	bullet.call("setup", shot_direction)
	sfx.play("enemyShoot",  global_position)


func _get_chase_velocity() -> Vector2:
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node2D
		if _player == null:
			return Vector2.ZERO

	var to_player := _player.global_position - global_position
	if to_player.length() > detection_range:
		return Vector2.ZERO

	return to_player.normalized() * movement_speed


func _apply_damage(amount: float) -> void:
	current_health = maxf(current_health - amount, 0.0)


func _play_hit_flash() -> void:
	visual.color = Color.WHITE
	_flash_time_remaining = flash_duration


func _apply_knockback(hit_direction: Vector2, knockback_strength: float) -> void:
	if knockback_strength <= 0.0 or hit_direction.is_zero_approx():
		return

	_knockback_velocity += hit_direction.normalized() * knockback_strength


func _request_hit_pause() -> void:
	var hit_stop := get_node_or_null("/root/HitStop")
	if hit_stop != null and hit_stop.has_method("request"):
		hit_stop.call("request", hit_pause_duration)
