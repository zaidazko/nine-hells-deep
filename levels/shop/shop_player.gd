extends "res://player/player.gd"

## Uses the gameplay player's stats, but only allows walking in the shop.
## `enable_combat()` unlocks the full player for the final necromancer fight.
var interaction_locked := false
var facing := "down"
var combat_enabled := false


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
		if combat_enabled:
			_play_directional_animation("idle")
		else:
			_play_shop_animation(false)


func enable_combat() -> void:
	combat_enabled = true
	interaction_locked = false
	cinder_aura_enabled = true
	$Hurtbox.monitorable = true
	$Companion.show()
	$Companion.process_mode = Node.PROCESS_MODE_INHERIT
	$Shadow.show()
	# Keep the room camera framing the shop floor as the arena.
	$Camera2D.enabled = false
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN


func set_cinematic_frozen(frozen: bool) -> void:
	if not combat_enabled:
		set_physics_process(not frozen)
		set_process(not frozen)
		set_process_unhandled_input(not frozen)
		if frozen:
			velocity = Vector2.ZERO
			_play_shop_animation(false)
		return
	super.set_cinematic_frozen(frozen)


func _physics_process(delta: float) -> void:
	if combat_enabled:
		if interaction_locked:
			return
		super._physics_process(delta)
		return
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


func set_halo_shards(count: int, radius: float = 18.0) -> void:
	if combat_enabled:
		super.set_halo_shards(count, radius)
		return
	# Ownership is kept by Leveling; the next combat scene creates the actual shards.
	pass
