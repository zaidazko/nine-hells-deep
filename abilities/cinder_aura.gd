extends Node2D

## Close-range ember ring. Chips enemies that walk into the player — not a screen clear.

const TICK_INTERVAL := 0.5
const KNOCKBACK := 28.0
## Soft ring only — no filled disc (that read as a distracting orange blob).
const RING_COLOR := Color(1.35, 0.45, 0.12, 0.28)

var radius := 28.0
var damage := 0.9
var _player: Node2D
var _tick_clock := 0.0
var _pulse := 0.0
var _hit_cooldowns: Dictionary = {}


func configure(aura_radius: float, aura_damage: float, player: Node2D) -> void:
	_player = player
	radius = maxf(aura_radius, 8.0)
	damage = maxf(aura_damage, 0.1)
	set_physics_process(true)
	queue_redraw()


func clear() -> void:
	radius = 0.0
	damage = 0.0
	_hit_cooldowns.clear()
	set_physics_process(false)
	queue_redraw()


func _ready() -> void:
	z_index = 1
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func _physics_process(delta: float) -> void:
	if radius <= 0.0 or _player == null:
		return
	_pulse += delta * 3.2
	_tick_clock += delta
	_decay_cooldowns(delta)
	queue_redraw()
	if _tick_clock >= TICK_INTERVAL:
		_tick_clock = 0.0
		_damage_nearby()


func _decay_cooldowns(delta: float) -> void:
	var keys := _hit_cooldowns.keys()
	for key in keys:
		_hit_cooldowns[key] = float(_hit_cooldowns[key]) - delta
		if float(_hit_cooldowns[key]) <= 0.0:
			_hit_cooldowns.erase(key)


func _damage_nearby() -> void:
	var tree := get_tree()
	if tree == null:
		return
	var center := global_position
	var dealt := damage
	if _player != null and "damageMultiplier" in _player:
		dealt *= float(_player.damageMultiplier)
	for enemy in tree.get_nodes_in_group("enemies"):
		if not is_instance_valid(enemy) or not enemy.has_method("take_damage"):
			continue
		if center.distance_to(enemy.global_position) > radius:
			continue
		var id := enemy.get_instance_id()
		if float(_hit_cooldowns.get(id, 0.0)) > 0.0:
			continue
		_hit_cooldowns[id] = TICK_INTERVAL
		var away: Vector2 = enemy.global_position - center
		if away.is_zero_approx():
			away = Vector2.RIGHT
		enemy.take_damage(dealt, away.normalized(), KNOCKBACK)


func _draw() -> void:
	if radius <= 0.0:
		return
	var pulse := 1.0 + sin(_pulse) * 0.04
	var draw_radius := radius * pulse
	draw_arc(Vector2.ZERO, draw_radius, 0.0, TAU, 48, RING_COLOR, 1.2, true)
