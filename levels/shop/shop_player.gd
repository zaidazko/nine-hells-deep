extends "res://player/player.gd"

## Uses the gameplay player's stats, but only allows walking in the shop.
var interaction_locked := false
var facing := "down"


func _ready() -> void:
	super._ready()
	$Companion.hide()
	$Companion.process_mode = Node.PROCESS_MODE_DISABLED
	$Shadow.hide()
	$Hurtbox.monitorable = false
	# The room's own camera frames the whole shop.
	$Camera2D.enabled = false
	# Health, XP, coins and the rare slot stay; combat-only readouts do not apply here.
	$PlayerHUD/WaveCounters.hide()
	$PlayerHUD/Minimap.hide()


func set_interaction_locked(locked: bool) -> void:
	interaction_locked = locked
	if locked:
		velocity = Vector2.ZERO
		_play_shop_animation(false)


func _physics_process(_delta: float) -> void:
	if interaction_locked:
		return
	var direction := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	velocity = direction * minf(movement_speed, 85.0)
	move_and_slide()
	if direction != Vector2.ZERO:
		if absf(direction.x) > absf(direction.y):
			facing = "right" if direction.x > 0 else "left"
		else:
			facing = "down" if direction.y > 0 else "up"
	_play_shop_animation(direction != Vector2.ZERO)


func _play_shop_animation(moving: bool) -> void:
	animated_sprite.flip_h = facing == "left"
	var side := "right" if facing == "left" else facing
	animated_sprite.play(("run_" if moving else "idle_") + side)


func set_halo_shards(_count: int, _radius: float = 18.0) -> void:
	# Ownership is kept by Leveling; the next combat scene creates the actual shards.
	pass


func set_orbiting_knives(_count: int, _damage: float = 3.0, _spin: float = 3.5) -> void:
	pass
