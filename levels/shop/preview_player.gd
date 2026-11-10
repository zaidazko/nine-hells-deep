extends CharacterBody2D

## A movement-only mannequin for testing the shop with F6.
var facing := "down"
var interaction_locked := false


func set_interaction_locked(locked: bool) -> void:
	interaction_locked = locked
	if locked:
		velocity = Vector2.ZERO
		_play_animation(false)


func _physics_process(_delta: float) -> void:
	if interaction_locked:
		return
	var direction := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	velocity = direction * 85.0
	move_and_slide()
	if direction != Vector2.ZERO:
		if absf(direction.x) > absf(direction.y):
			facing = "right" if direction.x > 0.0 else "left"
		else:
			facing = "down" if direction.y > 0.0 else "up"
	_play_animation(direction != Vector2.ZERO)


func _play_animation(moving: bool) -> void:
	# The player sheet supplies right-facing frames; mirror them to face left.
	$AnimatedSprite2D.flip_h = facing == "left"
	var animation_direction := "right" if facing == "left" else facing
	$AnimatedSprite2D.play(("run_" if moving else "idle_") + animation_direction)
