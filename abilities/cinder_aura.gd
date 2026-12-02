extends Node2D

## Fire bursts and damage share one physics clock: each fade ends on a hit.

const TICK_INTERVAL := 0.5
const KNOCKBACK := 28.0
const BURST_FRAMES := preload("res://abilities/cinder_burst_frames.gd")

var radius := 28.0
var damage := 0.9
var _player: Node2D
var _tick_clock := 0.0
var _burst: AnimatedSprite2D


func configure(aura_radius: float, aura_damage: float, player: Node2D) -> void:
	_player = player
	radius = maxf(aura_radius, 8.0)
	damage = maxf(aura_damage, 0.1)
	set_physics_process(true)
	if _burst == null:
		_burst = AnimatedSprite2D.new()
		_burst.name = "FireExplosion"
		_burst.self_modulate.a = 0.55
		_burst.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_burst.scale = Vector2.ONE * BURST_FRAMES.PIXEL_SIZE
		add_child(_burst)
	var frames := BURST_FRAMES.for_radius(radius)
	if _burst.sprite_frames != frames:
		_burst.sprite_frames = frames
	_burst.show()
	_burst.animation = "explode"
	_burst.pause()
	_update_burst(_tick_clock / TICK_INTERVAL)


func clear() -> void:
	radius = 0.0
	damage = 0.0
	_tick_clock = 0.0
	set_physics_process(false)
	if _burst != null:
		_burst.stop()
		_burst.hide()


func _ready() -> void:
	# Draw below combatants regardless of their Y sort position.
	z_as_relative = false
	z_index = -1
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func _physics_process(delta: float) -> void:
	if radius <= 0.0 or _player == null:
		return
	_tick_clock += delta
	if _tick_clock >= TICK_INTERVAL or is_equal_approx(_tick_clock, TICK_INTERVAL):
		# Finish the fade on the same physics step that applies damage. Preserve
		# the remainder so timing cannot drift; skip catch-up hits after a hitch.
		_tick_clock = fmod(maxf(_tick_clock - TICK_INTERVAL, 0.0), TICK_INTERVAL)
		_update_burst(1.0)
		_damage_nearby()
	else:
		_update_burst(_tick_clock / TICK_INTERVAL)


func _update_burst(progress: float) -> void:
	# Reserve the fully transparent final frame for the damage boundary.
	var frame_position := clampf(progress, 0.0, 1.0) * (BURST_FRAMES.FRAME_COUNT - 1)
	_burst.set_frame_and_progress(int(frame_position), fmod(frame_position, 1.0))


func _damage_nearby() -> void:
	var tree := get_tree()
	if tree == null:
		return
	var center := global_position
	var dealt := damage
	if _player != null and _player.has_method("combat_damage_multiplier"):
		dealt *= float(_player.call("combat_damage_multiplier"))
	elif _player != null and "damageMultiplier" in _player:
		dealt *= float(_player.damageMultiplier)
	for enemy in tree.get_nodes_in_group("enemies"):
		if not is_instance_valid(enemy) or not enemy.has_method("take_damage"):
			continue
		if center.distance_to(enemy.global_position) > radius:
			continue
		var away: Vector2 = enemy.global_position - center
		if away.is_zero_approx():
			away = Vector2.RIGHT
		enemy.take_damage(dealt, away.normalized(), KNOCKBACK)
