extends Node

# Keep this scene path so existing maps retain their authored spawn bounds.
signal progress_changed(kills: int, target: int, alive: int)
signal chances_changed(chances: Dictionary, multiplier: float)
signal level_completed

const ENEMIES := {
	"Swarmer": preload("res://enemies/swarmer.tscn"),
	"Hellhound": preload("res://enemies/hellhound.tscn"),
	"Demoness": preload("res://enemies/demoness.tscn"),
	"Hellbat": preload("res://enemies/hellbat.tscn"),
	"Warlock": preload("res://enemies/warlock.tscn"),
	"Flame Golem": preload("res://enemies/flame_golem.tscn"),
}
enum MapTier { LIMBO, LUST, WRATH }
const PROFILES := [
	{"common": {"Swarmer": 80.0}, "strong": {"Demoness": 10.0, "Hellhound": 10.0}},
	{"common": {"Swarmer": 40.0, "Demoness": 25.0, "Hellhound": 20.0}, "strong": {"Warlock": 8.0, "Hellbat": 7.0}},
	{"common": {"Swarmer": 30.0, "Demoness": 22.0, "Hellhound": 20.0, "Warlock": 12.0, "Hellbat": 11.0}, "strong": {"Flame Golem": 5.0}},
]

@export var map_tier: MapTier = MapTier.LIMBO

@export_range(1, 10000, 1) var kill_target := 100
@export_range(1, 100, 1) var max_alive := 14
@export_range(1, 20, 1) var spawn_batch := 2
@export_range(0.1, 10.0, 0.1) var spawn_interval := 0.9
## Difficulty increases at 30%, 60%, and 90% of the kill target.
@export_range(0.05, 1.0, 0.05) var difficulty_step := 0.3
@export_range(1.0, 3.0, 0.1) var strong_chance_multiplier := 1.5
@export var spawn_rect := Rect2(32, 32, 3136, 3136)

var kills := 0
var completed := false
var _started := false
var _elapsed := 0.0
var _player: Node2D
var _living: Dictionary = {}
var _shape: RectangleShape2D
var _rng := RandomNumberGenerator.new()


func difficulty_multiplier() -> float:
	var step := maxi(1, roundi(kill_target * difficulty_step))
	var strong_total := _total(PROFILES[map_tier].strong)
	return minf(pow(strong_chance_multiplier, floori(float(kills) / step)), 80.0 / strong_total)


func _total(weights: Dictionary) -> float:
	var total := 0.0
	for weight in weights.values():
		total += weight
	return total


func spawn_chances() -> Dictionary:
	var result := {}
	# Actual percentages, keeping at least 20% commons with extreme settings.
	var multiplier := difficulty_multiplier()
	var common: Dictionary = PROFILES[map_tier].common
	var strong: Dictionary = PROFILES[map_tier].strong
	for id in common:
		result[id] = common[id] / _total(common) * (100.0 - _total(strong) * multiplier)
	for id in strong:
		result[id] = strong[id] * multiplier
	return result


func pick_enemy() -> String:
	var roll := _rng.randf_range(0.0, 100.0)
	var chances := spawn_chances()
	for id in chances:
		roll -= chances[id]
		if roll <= 0:
			return id
	return chances.keys().back() # Rounding fallback must also belong to this map.


func start(player: Node2D) -> void:
	if _started:
		return
	_started = true
	_player = player
	_rng.randomize()
	_emit_progress()
	_spawn_batch()


func _process(delta: float) -> void:
	if not _started or completed or not is_instance_valid(_player) or _player.current_health <= 0:
		return
	_elapsed += delta
	if _elapsed >= spawn_interval:
		_elapsed = 0.0
		_spawn_batch()


func _spawn_batch() -> void:
	if completed or not is_instance_valid(_player) or _player.current_health <= 0:
		return
	var count := mini(spawn_batch, mini(max_alive - _living.size(), kill_target - kills - _living.size()))
	for i in count:
		var point := _spawn_position()
		if not point.is_finite():
			break # Retry later rather than spawning inside obstacles.
		_spawn_enemy(pick_enemy(), point)
	progress_changed.emit(kills, kill_target, _living.size())


func _spawn_enemy(id: String, at: Vector2) -> void:
	var enemy := ENEMIES[id].instantiate() as CharacterBody2D
	enemy.position = get_parent().to_local(at)
	enemy.detection_range = INF
	var health_mult := RunState.enemy_health_multiplier()
	if health_mult != 1.0 and "max_health" in enemy:
		enemy.max_health = enemy.max_health * health_mult
		enemy.current_health = enemy.max_health
	var instance := enemy.get_instance_id()
	_living[instance] = enemy
	enemy.died.connect(_on_enemy_died.bind(instance), CONNECT_ONE_SHOT)
	enemy.tree_exiting.connect(_on_enemy_removed.bind(instance), CONNECT_ONE_SHOT)
	get_parent().add_child(enemy)


func _spawn_position() -> Vector2:
	var camera := _player.get_viewport().get_camera_2d()
	var half_view := _player.get_viewport_rect().size * 0.5
	if camera != null:
		half_view /= camera.zoom
	var center := camera.get_screen_center_position() if camera != null else _player.global_position
	var visible_rect := Rect2(center - half_view, half_view * 2).grow(24)
	var radius := maxf(half_view.x, half_view.y) + 50.0
	for attempt in 64:
		var candidate := _player.global_position + Vector2.RIGHT.rotated(_rng.randf() * TAU) * _rng.randf_range(radius, radius + 100)
		if attempt >= 32:
			candidate = Vector2(_rng.randf_range(spawn_rect.position.x, spawn_rect.end.x), _rng.randf_range(spawn_rect.position.y, spawn_rect.end.y))
		if spawn_rect.has_point(candidate) and not visible_rect.has_point(candidate) and _is_open(candidate):
			return candidate
	return Vector2(INF, INF)


func _is_open(point: Vector2) -> bool:
	if _shape == null:
		_shape = RectangleShape2D.new()
		_shape.size = Vector2(48, 48)
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = _shape
	query.transform = Transform2D(0, point)
	query.collision_mask = 1 | 32 | 64 | 128 # World, enemies, water/lava, cover.
	return _player.get_world_2d().direct_space_state.intersect_shape(query, 1).is_empty()


func _on_enemy_died(instance: int) -> void:
	if completed or not _living.has(instance):
		return
	_living.erase(instance)
	kills += 1
	if kills >= kill_target:
		completed = true
	_emit_progress()
	if completed:
		level_completed.emit()


func _on_enemy_removed(instance: int) -> void:
	# Despawning does not award kills; the budget will replace removed enemies.
	if _living.erase(instance) and is_inside_tree():
		progress_changed.emit(kills, kill_target, _living.size())


func _emit_progress() -> void:
	progress_changed.emit(kills, kill_target, _living.size())
	chances_changed.emit(spawn_chances(), difficulty_multiplier())
