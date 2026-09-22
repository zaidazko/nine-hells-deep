extends CharacterBody2D

const BULLET_SCENE := preload("res://projectiles/bullet.tscn")

@export var movement_speed: float = 80.0
@export_range(0.1, 30.0, 0.1, "or_greater") var fire_rate: float = 5.0

@onready var animated_sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var projectile_spawn: Marker2D = $ProjectileSpawn

var facing_direction := Vector2.DOWN
var fire_cooldown := 0.0


func _physics_process(delta: float) -> void:
	var input_direction := Input.get_vector(
		"move_left",
		"move_right",
		"move_up",
		"move_down"
	)

	velocity = input_direction * movement_speed

	var aim_direction := get_global_mouse_position() - global_position
	if not aim_direction.is_zero_approx():
		facing_direction = aim_direction.normalized()

	projectile_spawn.position = (Vector2(0.0, -4.0) + facing_direction * 8.0).round()
	_process_shooting(delta)

	var animation_state := "run" if input_direction != Vector2.ZERO else "idle"
	_play_directional_animation(animation_state)

	move_and_slide()


func _process_shooting(delta: float) -> void:
	fire_cooldown = maxf(fire_cooldown - delta, 0.0)

	if Input.is_action_pressed("shoot") and fire_cooldown <= 0.0:
		_shoot()
		fire_cooldown = 1.0 / maxf(fire_rate, 0.01)


func _play_directional_animation(prefix: String) -> void:
	var direction_name := "down"
	var should_flip := false
	var octant := wrapi(roundi(facing_direction.angle() / (PI / 4.0)), 0, 8)

	match octant:
		0:
			direction_name = "right"
		1:
			direction_name = "down_right"
		2:
			direction_name = "down"
		3:
			direction_name = "down_right"
			should_flip = true
		4:
			direction_name = "right"
			should_flip = true
		5:
			direction_name = "up_right"
			should_flip = true
		6:
			direction_name = "up"
		7:
			direction_name = "up_right"

	animated_sprite.flip_h = should_flip
	animated_sprite.play("%s_%s" % [prefix, direction_name])


func _shoot() -> void:
	var shot_direction := get_global_mouse_position() - global_position
	if shot_direction.is_zero_approx():
		return

	var bullet := BULLET_SCENE.instantiate() as Area2D
	var projectile_parent := get_tree().current_scene
	if bullet == null or projectile_parent == null:
		return

	projectile_parent.add_child(bullet)
	bullet.global_position = projectile_spawn.global_position
	bullet.call("setup", shot_direction)
