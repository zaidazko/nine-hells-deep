extends Node

signal wave_changed(current: int, total: int)
signal enemies_changed(remaining: int)
signal wave_completed(wave: int)
signal wave_started

const WAVE_SIZES: Array[int] = [15, 30]

@export var enemy_scene: PackedScene = preload("res://enemies/swarmer.tscn")
## Enemies spawn in clusters of this many around one point.
@export var pack_size: int = 5
@export var pack_spread: float = 20.0
@export var spawn_interval: float = 0.8
@export var completion_duration: float = 2.0
@export var map_size: float = 3200.0
## Enemies never spawn closer than this to the map edge.
@export var spawn_margin: float = 32.0

var current_wave: int = 0
var enemies_remaining: int = 0
var _pending_spawns: int = 0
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
	enemies_remaining = WAVE_SIZES[current_wave - 1]
	_pending_spawns = enemies_remaining
	wave_started.emit()
	wave_changed.emit(current_wave, WAVE_SIZES.size())
	enemies_changed.emit(enemies_remaining)
	_spawn_pack()


func _spawn_pack() -> void:
	var center := _spawn_position()
	var count := mini(pack_size, _pending_spawns)
	for i in count:
		var enemy := enemy_scene.instantiate() as CharacterBody2D
		enemy.position = center + Vector2.RIGHT.rotated(randf() * TAU) * randf_range(0.0, pack_spread)
		# Wave enemies keep pursuing even if the player moves beyond detection range.
		enemy.detection_range = INF
		enemy.died.connect(_on_enemy_died)
		get_parent().add_child(enemy)
	_pending_spawns -= count
	if _pending_spawns > 0:
		_timer.start(spawn_interval)


func _spawn_position() -> Vector2:
	var bounds := Rect2(spawn_margin, spawn_margin, map_size - spawn_margin * 2.0, map_size - spawn_margin * 2.0)
	for attempt in range(32):
		var candidate := _player.global_position + Vector2.RIGHT.rotated(randf() * TAU) * randf_range(160.0, 200.0)
		if bounds.has_point(candidate) and _is_open(candidate):
			return candidate
	var inward := _player.global_position.direction_to(Vector2.ONE * map_size * 0.5)
	return (_player.global_position + inward * 180.0).clamp(bounds.position, bounds.end)


# True when nothing on the World physics layer (trees, ponds, cliffs) or the
# enemy body layer overlaps an enemy-sized box at this point.
func _is_open(point: Vector2) -> bool:
	if _spawn_check_shape == null:
		_spawn_check_shape = RectangleShape2D.new()
		_spawn_check_shape.size = Vector2(16.0, 16.0)
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = _spawn_check_shape
	query.transform = Transform2D(0.0, point)
	query.collision_mask = 1 | 32
	return _player.get_world_2d().direct_space_state.intersect_shape(query, 1).is_empty()


func _on_enemy_died() -> void:
	enemies_remaining -= 1
	enemies_changed.emit(enemies_remaining)
	if enemies_remaining == 0:
		wave_completed.emit(current_wave)
		if current_wave < WAVE_SIZES.size():
			_timer.start(completion_duration)


func _on_timeout() -> void:
	if _pending_spawns > 0:
		_spawn_pack()
	elif enemies_remaining == 0 and current_wave < WAVE_SIZES.size():
		_start_next_wave()
