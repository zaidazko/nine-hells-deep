extends CharacterBody2D

@export var movement_speed: float = 80.0

@onready var animated_sprite: AnimatedSprite2D = $AnimatedSprite2D

var facing_direction := Vector2.DOWN


func _physics_process(_delta: float) -> void:
	var input_direction := Input.get_vector(
		"move_left",
		"move_right",
		"move_up",
		"move_down"
	)

	velocity = input_direction * movement_speed

	if input_direction != Vector2.ZERO:
		facing_direction = input_direction
		_play_directional_animation("run")
	else:
		_play_directional_animation("idle")

	move_and_slide()


func _play_directional_animation(prefix: String) -> void:
	var direction_name := "down"
	var should_flip := false

	if facing_direction.y < -0.1:
		if absf(facing_direction.x) > 0.1:
			direction_name = "up_right"
			should_flip = facing_direction.x < 0.0
		else:
			direction_name = "up"
	elif facing_direction.y > 0.1:
		if absf(facing_direction.x) > 0.1:
			direction_name = "down_right"
			should_flip = facing_direction.x < 0.0
	else:
		direction_name = "right"
		should_flip = facing_direction.x < 0.0

	animated_sprite.flip_h = should_flip
	animated_sprite.play("%s_%s" % [prefix, direction_name])
