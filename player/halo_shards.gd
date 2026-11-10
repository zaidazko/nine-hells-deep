extends Node2D

# Orbiting shards deal tick damage with light knockback. Tanky enemies can walk through;
# weak ones usually die before reaching the player.

const SHARD_COLOR := Color(1.15, 0.85, 0.35, 0.95)
const SHARD_CORE := Color(1.4, 1.2, 0.75, 1.0)
const TICK_INTERVAL := 0.1
## Keep in sync with projectiles/bullet.gd export default.
const BULLET_BASE_DAMAGE := 2.0
## Halo ticks at 1.5× current bullet damage (after damageMultiplier).
const DAMAGE_RATIO := 1.5
## Soft shove only — chase speed can overcome this if the enemy survives.
const KNOCKBACK := 52.0
const ANGULAR_SPEED := 18.0
## Match the drawn diamond size.
const SHARD_HIT_RADIUS := 3.3

var shard_count := 0
var orbit_radius := 18.0
var _angle := 0.0
var _tick_clock := 0.0
var _hit_cooldowns: Dictionary = {}
var _shards: Array[Area2D] = []
var _player: Node2D


func configure(count: int, radius: float, player: Node2D) -> void:
	_player = player
	shard_count = maxi(count, 0)
	orbit_radius = maxf(radius, 8.0)
	_rebuild()


func clear() -> void:
	shard_count = 0
	_rebuild()


func _physics_process(delta: float) -> void:
	if shard_count <= 0:
		return
	_angle = wrapf(_angle + ANGULAR_SPEED * delta, 0.0, TAU)
	_tick_clock += delta
	_update_shard_positions()
	_decay_cooldowns(delta)
	if _tick_clock >= TICK_INTERVAL:
		_tick_clock = 0.0
		_damage_overlaps()


func _rebuild() -> void:
	for shard in _shards:
		if is_instance_valid(shard):
			shard.queue_free()
	_shards.clear()
	_hit_cooldowns.clear()
	if shard_count <= 0:
		set_physics_process(false)
		return
	set_physics_process(true)
	for i in shard_count:
		_shards.append(_make_shard())
	_update_shard_positions()


func _make_shard() -> Area2D:
	var shard := Area2D.new()
	shard.collision_layer = 2 # PlayerProjectiles
	shard.collision_mask = 4 # EnemyHurtboxes
	shard.monitoring = true
	shard.monitorable = false
	shard.area_entered.connect(_on_shard_area_entered)
	add_child(shard)

	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = SHARD_HIT_RADIUS
	shape.shape = circle
	shard.add_child(shape)

	var body := Polygon2D.new()
	body.color = SHARD_COLOR
	body.polygon = PackedVector2Array([
		Vector2(0, -3.2),
		Vector2(2.5, 0),
		Vector2(0, 3.2),
		Vector2(-2.5, 0),
	])
	shard.add_child(body)

	var core := Polygon2D.new()
	core.color = SHARD_CORE
	core.polygon = PackedVector2Array([
		Vector2(0, -1.5),
		Vector2(1.25, 0),
		Vector2(0, 1.5),
		Vector2(-1.25, 0),
	])
	shard.add_child(core)
	return shard


func _update_shard_positions() -> void:
	if _shards.is_empty():
		return
	for i in _shards.size():
		var shard: Area2D = _shards[i]
		if not is_instance_valid(shard):
			continue
		var theta := _angle + TAU * float(i) / float(_shards.size())
		shard.position = Vector2(cos(theta), sin(theta)) * orbit_radius
		shard.rotation = theta + PI * 0.5


func _decay_cooldowns(delta: float) -> void:
	var keys := _hit_cooldowns.keys()
	for key in keys:
		_hit_cooldowns[key] = float(_hit_cooldowns[key]) - delta
		if float(_hit_cooldowns[key]) <= 0.0:
			_hit_cooldowns.erase(key)


func _on_shard_area_entered(area: Area2D) -> void:
	_strike_enemy(area.get_parent())


func _damage_overlaps() -> void:
	for shard in _shards:
		if not is_instance_valid(shard):
			continue
		for area in shard.get_overlapping_areas():
			_strike_enemy(area.get_parent())


func _strike_enemy(enemy: Node) -> void:
	if enemy == null or not enemy.is_in_group("enemies") or not enemy.has_method("take_damage"):
		return
	var id := enemy.get_instance_id()
	if float(_hit_cooldowns.get(id, 0.0)) > 0.0:
		return
	_hit_cooldowns[id] = TICK_INTERVAL
	var bullet_damage := BULLET_BASE_DAMAGE
	if _player != null and "damageMultiplier" in _player:
		bullet_damage *= float(_player.damageMultiplier)
	if _player != null and "boon_outgoing_mult" in _player:
		bullet_damage *= float(_player.boon_outgoing_mult)
	var damage := bullet_damage * DAMAGE_RATIO
	var away := _away_from_player(enemy)
	# Soft knockback only — surviving enemies keep walking inward between ticks.
	enemy.take_damage(damage, away, KNOCKBACK)


func _away_from_player(enemy: Node) -> Vector2:
	var center := _player.global_position if _player != null else global_position
	var away: Vector2 = enemy.global_position - center
	if away.is_zero_approx():
		away = Vector2.RIGHT.rotated(_angle)
	return away
