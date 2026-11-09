extends Node

signal wave_changed(current: int, total: int)
signal enemies_changed(remaining: int)
signal wave_completed(wave: int)
signal wave_started
signal all_waves_completed

const WAVE_SIZES: Array[int] = [15, 30]
## Ranged enemies per wave, on top of WAVE_SIZES. They spawn alone, never in packs.
const WAVE_RANGED: Array[int] = [2, 4]
const WAVE_HEAVY: Array[int] = [1, 1]

@export var enemy_scene: PackedScene = preload("res://enemies/swarmer.tscn")
@export var ranged_scene: PackedScene = preload("res://enemies/demoness.tscn")
@export var heavy_scene: PackedScene = preload("res://enemies/flame_golem.tscn")
@export var hellhound_scene: PackedScene = preload("res://enemies/hellhound.tscn")
@export var hellhound_start_wave: int = 2
## Enemies spawn in clusters of this many around one point.
@export var pack_size: int = 5
@export var pack_spread: float = 20.0
@export var spawn_interval: float = 0.8
@export var completion_duration: float = 2.0
## Enemies only spawn inside this pixel rect (the wave area, already inset from its edges).
@export var spawn_rect := Rect2(32, 32, 3136, 3136)

var current_wave: int = 0
var enemies_remaining: int = 0
var _pending_spawns: int = 0
var _pending_ranged: int = 0
var _pending_heavy: int = 0
var _timer: Timer
var _player: Node2D
var _spawn_check_shape: RectangleShape2D


func _ready() -> void:
	_timer = Timer.new()
	_timer.one_shot = true
	add_child(_timer)
	_timer.timeout.connect(_on_timeout)


func start(player: Node2D) -> void:
	if current_wave != 0:
		return
	_player = player
	_start_next_wave()


func _start_next_wave() -> void:
	current_wave += 1
	_pending_spawns = WAVE_SIZES[current_wave - 1]
	_pending_ranged = WAVE_RANGED[current_wave - 1]
	_pending_heavy = WAVE_HEAVY[current_wave - 1] if heavy_scene != null else 0
	enemies_remaining = _pending_spawns + _pending_ranged + _pending_heavy
	wave_started.emit()
	wave_changed.emit(current_wave, WAVE_SIZES.size())
	enemies_changed.emit(enemies_remaining)
	_spawn_pack()


func _spawn_pack() -> void:
	var center := _spawn_position()
	var count := mini(pack_size, _pending_spawns)
	for i in count:
		# Replace two common enemies per pack in later waves; total counts stay the same.
		var scene := hellhound_scene if current_wave >= hellhound_start_wave and i < 2 and hellhound_scene != null else enemy_scene
		_spawn_enemy(scene, center + Vector2.RIGHT.rotated(randf() * TAU) * randf_range(0.0, pack_spread))
	_pending_spawns -= count
	# One ranged enemy joins alongside each pack until they've all arrived.
	if _pending_ranged > 0 and ranged_scene != null:
		_spawn_enemy(ranged_scene, _spawn_position())
		_pending_ranged -= 1
	# A single heavy joins late in each wave, outside the normal packs.
	if _pending_spawns == 0 and _pending_heavy > 0:
		_spawn_enemy(heavy_scene, _spawn_position())
		_pending_heavy -= 1
	if _pending_spawns > 0 or _pending_ranged > 0 or _pending_heavy > 0:
		_timer.start(spawn_interval)


func _spawn_enemy(scene: PackedScene, at: Vector2) -> void:
	var enemy := scene.instantiate() as CharacterBody2D
	enemy.position = at
	# Wave enemies keep pursuing even if the player moves beyond detection range.
	enemy.detection_range = INF
	enemy.died.connect(_on_enemy_died)
	get_parent().add_child(enemy)


func _spawn_position() -> Vector2:
	for attempt in range(32):
		var candidate := _player.global_position + Vector2.RIGHT.rotated(randf() * TAU) * randf_range(160.0, 200.0)
		if spawn_rect.has_point(candidate) and _is_open(candidate):
			return candidate
	var inward := _player.global_position.direction_to(spawn_rect.get_center())
	return (_player.global_position + inward * 180.0).clamp(spawn_rect.position, spawn_rect.end)


# True when nothing on the World physics layer (trees, ponds, cliffs) or the
# enemy body layer overlaps an enemy-sized box at this point.
func _is_open(point: Vector2) -> bool:
	if _spawn_check_shape == null:
		_spawn_check_shape = RectangleShape2D.new()
		_spawn_check_shape.size = Vector2(48.0, 48.0)
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = _spawn_check_shape
	query.transform = Transform2D(0.0, point)
	# World + Cover + EnemyBodies — don't spawn inside walls, rocks, or packs.
	query.collision_mask = 1 | 128 | 32
	return _player.get_world_2d().direct_space_state.intersect_shape(query, 1).is_empty()


func _on_enemy_died() -> void:
	enemies_remaining -= 1
	enemies_changed.emit(enemies_remaining)
	if enemies_remaining == 0:
		wave_completed.emit(current_wave)
		if current_wave < WAVE_SIZES.size():
			_timer.start(completion_duration)
		elif _pending_spawns == 0 and _pending_ranged == 0 and _pending_heavy == 0:
			all_waves_completed.emit()


func _on_timeout() -> void:
	if _pending_spawns > 0 or _pending_ranged > 0 or _pending_heavy > 0:
		_spawn_pack()
	elif enemies_remaining == 0 and current_wave < WAVE_SIZES.size():
		_start_next_wave()
