extends Node

# Keep this scene path so existing maps retain their authored spawn bounds.
## kills/target/alive always set. remaining_time >= 0 only in SURVIVE_TIME mode.
signal progress_changed(kills: int, target: int, alive: int, remaining_time: float)
signal chances_changed(chances: Dictionary, multiplier: float)
signal level_completed

const ENEMIES := {
	"Swarmer": preload("res://enemies/swarmer.tscn"),
	"Slime": preload("res://enemies/slime.tscn"),
	"Orc": preload("res://enemies/orc.tscn"),
	"Skeleton Archer": preload("res://enemies/skeleton_archer.tscn"),
	"Hellhound": preload("res://enemies/hellhound.tscn"),
	"Demoness": preload("res://enemies/demoness.tscn"),
	"Demoness_A": preload("res://enemies/demoness_a.tscn"),
	"Hellbat": preload("res://enemies/hellbat.tscn"),
	"Warlock": preload("res://enemies/warlock.tscn"),
	"Werebear": preload("res://enemies/werebear.tscn"),
	"Werewolf": preload("res://enemies/werewolf.tscn"),
	"Greatsword Skeleton": preload("res://enemies/greatsword_skeleton.tscn"),
	"Armored Skeleton": preload("res://enemies/armored_skeleton.tscn"),
	"Elite Orc": preload("res://enemies/elite_orc.tscn"),
	"Skeleton": preload("res://enemies/skeleton.tscn"),
	"Bat": preload("res://enemies/bat.tscn"),
	"Orc Rider": preload("res://enemies/orc_rider.tscn"),
	"Flame Golem": preload("res://enemies/flame_golem.tscn"),
	"Black Knight": preload("res://enemies/black_knight_elite.tscn"),
}
enum MapTier {
	LIMBO, LUST, WRATH,
	GLUTTONY, GREED, HERESY, VIOLENCE, FRAUD, TREACHERY,
}
enum WinMode { KILL_TARGET, SURVIVE_TIME }
## Seconds until a type may roll. Testing mode uses half these delays.
const UNLOCK_SCALE_TESTING := 0.5
## New circles reuse Lust/Wrath pools until dedicated enemy art lands.
const PROFILES := [
	{
		# Limbo: soft slime swarm, then orcs after 30s. No ranged/strongs yet.
		"common": {"Slime": 60.0, "Orc": 40.0},
		"strong": {},
		"unlock_at": {
			"Orc": 30.0,
		},
	},
	{
		# Lust: mostly orcs, some werewolves; hellhounds / elite orcs as rare strongs.
		"common": {
			"Orc": 75.0, "Werewolf": 25.0,
		},
		"strong": {"Hellhound": 4.0, "Elite Orc": 3.0},
	},
	{
		# Wrath: survive a dense swarm — swarmer core, some flame golems, light demoness pressure.
		"common": {
			"Swarmer": 75.0, "Demoness": 10.0, "Flame Golem": 15.0,
		},
		"strong": {},
	},
	# Gluttony: melee only — orcs + werewolves, greatsword summoner as the strong.
	{
		"common": {
			"Orc": 73.0, "Werewolf": 22.0,
		},
		"strong": {"Greatsword Skeleton": 5.0},
	},
	# Greed: skeleton walls + bat packs; archers replace werebears (slightly rarer), leftover → bats.
	{
		"common": {
			"Skeleton": 55.0, "Bat": 41.0,
			"Skeleton Archer": 4.0,
		},
		"strong": {},
	},
	# Heresy: swarmer fodder, demoness backline, werewolf pounce pressure.
	{
		"common": {
			"Swarmer": 70.0, "Demoness": 15.0, "Werewolf": 15.0,
		},
		"strong": {},
	},
	# Violence: swarmer tide with melee demonesses, rare golems, sparse casters.
	{
		"common": {
			"Swarmer": 70.0, "Demoness_A": 20.0, "Flame Golem": 6.0, "Warlock": 2.0, "Hellbat": 2.0,
		},
		"strong": {},
	},
	# Fraud: bat swarm, melee demonesses, sparse casters/tanks, rare black knights.
	{
		"common": {
			"Bat": 50.0, "Demoness_A": 41.0, "Warlock": 4.0,
			"Armored Skeleton": 4.0, "Black Knight": 1.0,
		},
		"strong": {},
	},
	# Treachery (Wrath pool)
	{
		"common": {
			"Slime": 18.0, "Orc": 14.0, "Skeleton Archer": 14.0,
			"Demoness": 12.0, "Hellhound": 10.0, "Warlock": 8.0, "Hellbat": 8.0,
		},
		"strong": {"Flame Golem": 5.0, "Werebear": 6.0, "Orc Rider": 5.0},
	},
]

@export var map_tier: MapTier = MapTier.LIMBO
@export var win_mode: WinMode = WinMode.KILL_TARGET

@export_range(1, 10000, 1) var kill_target := 100
@export_range(1, 200, 1) var max_alive := 14
@export_range(1, 20, 1) var spawn_batch := 2
@export_range(0.1, 10.0, 0.1) var spawn_interval := 0.9
## Survival length when win_mode is SURVIVE_TIME.
@export_range(30.0, 1800.0, 1.0) var level_duration := 90.0
@export_range(1, 1000, 1) var max_alive_start := 100
@export_range(1, 1000, 1) var max_alive_end := 300
## Hard ceiling on active enemies (tracked + untracked + pending spawns).
@export_range(1, 1000, 1) var global_max_enemies := 300
@export_range(1, 80, 1) var spawn_batch_start := 18
@export_range(1, 80, 1) var spawn_batch_end := 40
@export_range(0.05, 10.0, 0.01) var spawn_interval_start := 0.35
@export_range(0.05, 10.0, 0.01) var spawn_interval_end := 0.12
@export_range(16.0, 256.0, 1.0) var spawn_ring_margin := 50.0
@export_range(16.0, 256.0, 1.0) var spawn_ring_depth := 100.0
@export_range(16, 128, 1) var spawn_ring_attempts := 96
## When non-zero, ring samples prefer ±this axis (e.g. Vector2(0, 1) for a N/S tower).
@export var spawn_axis := Vector2.ZERO
## 0 = isotropic ring; 1 = tight cones along ±spawn_axis.
@export_range(0.0, 1.0, 0.05) var spawn_axis_strength := 0.0
## With spawn_axis, bias half of spawns ahead of the player's travel (cuts off retreat).
@export var spawn_prefer_cutoff := false
## Bias ring spawns vs player aim: rear / flanks / front. Off = equal surround slots.
@export var spawn_face_aware := false
## Share of face-aware spawns in the rear half (behind aim).
@export_range(0.0, 1.0, 0.05) var spawn_rear_weight := 0.6
## Share of face-aware spawns on the flanks. Remainder goes in front.
@export_range(0.0, 1.0, 0.05) var spawn_flank_weight := 0.28
## Reject ring points this close to living enemies / same-batch spawns. 0 = off.
@export_range(0.0, 160.0, 1.0) var spawn_min_separation := 0.0
## Multiplies spawned enemies' movement_speed (and dash/pounce speeds).
@export_range(0.05, 3.0, 0.05) var enemy_speed_multiplier := 0.2
## Extra health scale for every enemy spawned on this map (stacks with RunState stage scaling).
@export_range(0.05, 10.0, 0.05) var enemy_health_multiplier := 1.0
## Optional per-type health scale on top of enemy_health_multiplier. Keys match ENEMIES ids.
@export var enemy_health_by_type: Dictionary = {}
## Optional per-type speed scale; when set, replaces enemy_speed_multiplier for that id.
@export var enemy_speed_by_type: Dictionary = {}
## Flat add to every exported *damage property on spawned enemies (Fraud +1, etc.).
@export_range(0.0, 10.0, 0.5) var enemy_damage_bonus := 0.0
## Hard cap on concurrent living enemies by ENEMIES id (e.g. {"Black Knight": 4}).
@export var enemy_max_alive_by_type: Dictionary = {}
## Difficulty increases at 30%, 60%, and 90% of kill target (or level duration).
@export_range(0.05, 1.0, 0.05) var difficulty_step := 0.3
@export_range(1.0, 3.0, 0.1) var strong_chance_multiplier := 1.5
@export var spawn_rect := Rect2(32, 32, 3136, 3136)

@export_group("Enemy Recycling")
## Extra padding beyond the camera rect before an enemy is considered off-screen.
@export_range(0.0, 256.0, 1.0) var camera_safety_margin := 48.0
## Must be farther than max recycle spawn distance to avoid thrashing.
@export_range(64.0, 2000.0, 1.0) var min_despawn_distance := 560.0
@export_range(64.0, 2000.0, 1.0) var min_spawn_distance := 280.0
@export_range(64.0, 2000.0, 1.0) var max_spawn_distance := 380.0
@export_range(0.1, 5.0, 0.05) var recycle_interval := 0.5
@export_range(0, 64, 1) var max_recycled_per_check := 12
@export var recycle_debug := false

var kills := 0
var completed := false
var _started := false
var _spawn_clock := 0.0
var _recycle_clock := 0.0
var _run_time := 0.0
var _player: Node2D
var _living: Dictionary = {}
## Parallel to _living: instance_id -> ENEMIES id string (for type caps).
var _living_ids: Dictionary = {}
## Reserved slots for in-flight spawn attempts so concurrent batches can't overshoot.
var _pending_spawns := 0
var _shape: RectangleShape2D
var _rng := RandomNumberGenerator.new()
var _spawn_pole := 1.0
var _recycle_total := 0
var _recycle_last_batch := 0
var _debug_label: Label
## Cached during a spawn batch so we don't rescan the enemies group per instantiate.
var _untracked_cache := -1


func is_timed_mode() -> bool:
	return win_mode == WinMode.SURVIVE_TIME


func time_remaining() -> float:
	if not is_timed_mode():
		return -1.0
	return maxf(level_duration - _run_time, 0.0)


func _pressure_t() -> float:
	if not is_timed_mode() or level_duration <= 0.0:
		return 0.0
	return clampf(_run_time / level_duration, 0.0, 1.0)


func _current_batch() -> int:
	if not is_timed_mode():
		return spawn_batch
	return int(round(lerpf(float(spawn_batch_start), float(spawn_batch_end), _pressure_t())))


func _current_interval() -> float:
	if not is_timed_mode():
		return spawn_interval
	return lerpf(spawn_interval_start, spawn_interval_end, _pressure_t())


func _current_max_alive() -> int:
	var soft: int
	if not is_timed_mode():
		soft = max_alive
	else:
		soft = int(round(lerpf(float(max_alive_start), float(max_alive_end), _pressure_t())))
	return mini(soft, global_max_enemies)


## Living wave enemies + untracked (bosses/summons) + pending spawn reservations.
func active_enemy_count() -> int:
	return _living.size() + _untracked_alive_count() + _pending_spawns


func _untracked_alive_count() -> int:
	if _untracked_cache >= 0:
		return _untracked_cache
	if not is_inside_tree():
		return 0
	var count := 0
	for node in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(node) or node.is_queued_for_deletion():
			continue
		if _living.has(node.get_instance_id()):
			continue
		if "current_health" in node and float(node.current_health) <= 0.0:
			continue
		count += 1
	return count


func _spawn_room() -> int:
	return maxi(0, _current_max_alive() - _living.size() - _pending_spawns - _untracked_alive_count())


func difficulty_multiplier() -> float:
	var strong_total := _total(_unlocked_weights(PROFILES[map_tier].strong))
	if strong_total <= 0.0:
		return 1.0
	var steps: float
	if is_timed_mode():
		steps = floorf(_pressure_t() / difficulty_step)
	else:
		var step := maxi(1, roundi(kill_target * difficulty_step))
		steps = floori(float(kills) / step)
	return minf(pow(strong_chance_multiplier, steps), 80.0 / strong_total)


func _total(weights: Dictionary) -> float:
	var total := 0.0
	for weight in weights.values():
		total += weight
	return total


func _unlock_delay(base_seconds: float) -> float:
	if RunState.testing_mode:
		return base_seconds * UNLOCK_SCALE_TESTING
	return base_seconds


func _is_unlocked(id: String) -> bool:
	var unlocks: Dictionary = PROFILES[map_tier].get("unlock_at", {})
	if not unlocks.has(id):
		return true
	return _run_time >= _unlock_delay(float(unlocks[id]))


func _unlocked_weights(weights: Dictionary) -> Dictionary:
	var result := {}
	for id in weights:
		if _is_unlocked(id):
			result[id] = weights[id]
	return result


func _living_count_of(id: String) -> int:
	var count := 0
	for typed in _living_ids.values():
		if typed == id:
			count += 1
	return count


func _at_type_cap(id: String) -> bool:
	if not enemy_max_alive_by_type.has(id):
		return false
	return _living_count_of(id) >= int(enemy_max_alive_by_type[id])


func _without_capped(weights: Dictionary) -> Dictionary:
	var result := {}
	for id in weights:
		if _at_type_cap(id):
			continue
		result[id] = weights[id]
	return result


func spawn_chances() -> Dictionary:
	var result := {}
	# Actual percentages, keeping at least 20% commons with extreme settings.
	var common: Dictionary = _without_capped(_unlocked_weights(PROFILES[map_tier].common))
	var strong: Dictionary = _without_capped(_unlocked_weights(PROFILES[map_tier].strong))
	var multiplier := difficulty_multiplier()
	var strong_share := _total(strong) * multiplier
	var common_total := _total(common)
	if common_total <= 0.0 and strong_share <= 0.0:
		return result
	for id in common:
		result[id] = common[id] / common_total * (100.0 - strong_share)
	for id in strong:
		result[id] = strong[id] * multiplier
	return result


func pick_enemy() -> String:
	var chances := spawn_chances()
	if chances.is_empty():
		return ""
	var roll := _rng.randf_range(0.0, 100.0)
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
	add_to_group("wave_controller")
	if is_timed_mode():
		level_duration = RunState.timed_level_duration(level_duration)
	_rng.randomize()
	_ensure_debug_label()
	_emit_progress()
	_spawn_batch()


func _process(delta: float) -> void:
	if not _started or completed or not is_instance_valid(_player) or _player.current_health <= 0:
		return
	_run_time += delta
	if is_timed_mode() and _run_time >= level_duration:
		_complete_level()
		return
	_spawn_clock += delta
	var interval := _current_interval()
	if _spawn_clock >= interval:
		_spawn_clock = 0.0
		_spawn_batch()
	elif is_timed_mode():
		# Keep the countdown smooth even between spawn ticks.
		_emit_progress()
	_recycle_clock += delta
	if _recycle_clock >= recycle_interval:
		_recycle_clock = 0.0
		_recycle_distant_enemies()
	_update_debug_label()


func _spawn_batch() -> void:
	if completed or not is_instance_valid(_player) or _player.current_health <= 0:
		return
	var living := _living.size()
	var room := _spawn_room()
	var count: int
	if is_timed_mode():
		count = mini(_current_batch(), room)
	else:
		count = mini(spawn_batch, mini(room, kill_target - kills - living))
	if count <= 0:
		_emit_progress()
		return
	# Reserve slots up front so nested / overlapping spawn requests can't exceed the cap.
	_pending_spawns += count
	_untracked_cache = _untracked_alive_count()
	# Spread this batch around the player so pressure comes from every side.
	# Formation enemies (Skeleton walls / Bat packs) consume multiple slots per roll.
	var base_yaw := _rng.randf() * TAU
	var batch_points: Array[Vector2] = []
	var rolls := 0
	var spawned := 0
	while spawned < count and rolls < count:
		rolls += 1
		var remaining := count - spawned
		if remaining <= 0:
			break
		var id := pick_enemy()
		if id.is_empty() or _at_type_cap(id):
			continue
		var points := _formation_points(id, remaining, batch_points, base_yaw, rolls, count)
		if points.is_empty():
			break
		for point in points:
			batch_points.append(point)
			if _at_type_cap(id):
				break
			if _spawn_enemy(id, point):
				spawned += 1
				# Convert reservation into a living slot so active_enemy_count stays accurate.
				_pending_spawns = maxi(0, _pending_spawns - 1)
			if spawned >= count:
				break
	# Release any reservations that never became living enemies.
	_pending_spawns = maxi(0, _pending_spawns - (count - spawned))
	_untracked_cache = -1
	_emit_progress()


func _formation_points(
	id: String,
	room: int,
	batch_points: Array,
	base_yaw: float,
	roll_index: int,
	roll_count: int
) -> Array[Vector2]:
	match id:
		"Skeleton":
			return _skeleton_wall_points(mini(5, room), batch_points)
		"Bat":
			return _bat_pack_points(mini(_rng.randi_range(8, 12), room), batch_points)
		_:
			var slot_angle := (
				_face_biased_angle()
				if spawn_face_aware
				else base_yaw + TAU * float(roll_index - 1) / float(maxi(roll_count, 1))
			)
			var point := _spawn_position(slot_angle, batch_points)
			if not point.is_finite():
				point = _spawn_position(NAN, batch_points)
			var single: Array[Vector2] = []
			if point.is_finite():
				single.append(point)
			return single


func _horizontal_side() -> float:
	if spawn_axis != Vector2.ZERO and absf(spawn_axis.x) >= absf(spawn_axis.y) and spawn_axis_strength > 0.0:
		return _pick_spawn_pole()
	return -1.0 if _rng.randf() < 0.5 else 1.0


func _camera_view() -> Dictionary:
	var camera := _player.get_viewport().get_camera_2d() if is_instance_valid(_player) else null
	var half_view := _player.get_viewport_rect().size * 0.5 if is_instance_valid(_player) else Vector2(224, 126)
	if camera != null:
		half_view /= camera.zoom
	var center := camera.get_screen_center_position() if camera != null else _player.global_position
	return {
		"half_view": half_view,
		"center": center,
		"visible_rect": Rect2(center - half_view, half_view * 2).grow(camera_safety_margin),
		"radius": maxf(half_view.x, half_view.y) + spawn_ring_margin,
	}


func _offscreen_radius() -> Dictionary:
	return _camera_view()


func _try_accept_point(candidate: Vector2, batch_points: Array, sep_override: float = -1.0) -> bool:
	var info := _offscreen_radius()
	var visible_rect: Rect2 = info.visible_rect
	return (
		spawn_rect.has_point(candidate)
		and not visible_rect.has_point(candidate)
		and _is_open(candidate)
		and _is_spaced(candidate, batch_points, sep_override)
	)


func _skeleton_wall_points(n: int, batch_points: Array) -> Array[Vector2]:
	var out: Array[Vector2] = []
	if n <= 0:
		return out
	var info := _offscreen_radius()
	var radius: float = info.radius
	var side := _horizontal_side()
	var base_x := _player.global_position.x + side * _rng.randf_range(radius, radius + spawn_ring_depth)
	var spacing := 22.0
	var start_y := _player.global_position.y - spacing * float(n - 1) * 0.5
	for i in n:
		var placed := false
		for attempt in 8:
			var candidate := Vector2(
				base_x + _rng.randf_range(-8.0, 8.0),
				start_y + spacing * float(i) + _rng.randf_range(-3.0, 3.0)
			)
			candidate.y = clampf(candidate.y, spawn_rect.position.y + 8.0, spawn_rect.end.y - 8.0)
			if _try_accept_point(candidate, batch_points + out, 12.0):
				out.append(candidate)
				placed = true
				break
		if not placed:
			break
	return out


func _bat_pack_points(n: int, batch_points: Array) -> Array[Vector2]:
	var out: Array[Vector2] = []
	if n <= 0:
		return out
	var info := _offscreen_radius()
	var radius: float = info.radius
	var side := _horizontal_side()
	var center := _player.global_position + Vector2(
		side * _rng.randf_range(radius, radius + spawn_ring_depth),
		_rng.randf_range(-36.0, 36.0)
	)
	center.y = clampf(center.y, spawn_rect.position.y + 16.0, spawn_rect.end.y - 16.0)
	for i in n:
		var placed := false
		for attempt in 10:
			var offset := Vector2(_rng.randf_range(-28.0, 28.0), _rng.randf_range(-40.0, 40.0))
			var candidate := center + offset
			candidate.y = clampf(candidate.y, spawn_rect.position.y + 8.0, spawn_rect.end.y - 8.0)
			if _try_accept_point(candidate, batch_points + out, 14.0):
				out.append(candidate)
				placed = true
				break
		if not placed:
			break
	return out


func _apply_damage_bonus(enemy: Object, bonus: float) -> void:
	for prop in enemy.get_property_list():
		if int(prop.type) != TYPE_FLOAT and int(prop.type) != TYPE_INT:
			continue
		var prop_name := String(prop.name)
		if not prop_name.ends_with("_damage"):
			continue
		enemy.set(prop_name, float(enemy.get(prop_name)) + bonus)


func _spawn_enemy(id: String, at: Vector2) -> bool:
	if not ENEMIES.has(id):
		return false
	# Pending reservation already counts toward the hard cap; refuse if somehow over.
	if _living.size() + _untracked_alive_count() >= global_max_enemies:
		return false
	if _at_type_cap(id):
		return false
	var enemy := ENEMIES[id].instantiate() as CharacterBody2D
	enemy.position = get_parent().to_local(at)
	enemy.detection_range = INF
	var skip_health_scale := "ignore_wave_health_scale" in enemy and bool(enemy.get("ignore_wave_health_scale"))
	var health_mult := RunState.enemy_health_multiplier() * enemy_health_multiplier
	if enemy_health_by_type.has(id):
		health_mult *= float(enemy_health_by_type[id])
	if not skip_health_scale and health_mult != 1.0 and "max_health" in enemy:
		enemy.max_health = enemy.max_health * health_mult
		enemy.current_health = enemy.max_health
	var speed_mult := enemy_speed_multiplier
	if enemy_speed_by_type.has(id):
		speed_mult = float(enemy_speed_by_type[id])
	if speed_mult != 1.0:
		if "movement_speed" in enemy:
			enemy.movement_speed = enemy.movement_speed * speed_mult
		# Keep charged moves in sync with the playtest speed scale.
		for prop in ["pounce_speed", "rush_speed", "lunge_speed"]:
			if prop in enemy:
				enemy.set(prop, float(enemy.get(prop)) * speed_mult)
	if enemy_damage_bonus != 0.0:
		_apply_damage_bonus(enemy, enemy_damage_bonus)
	var instance := enemy.get_instance_id()
	_living[instance] = enemy
	_living_ids[instance] = id
	enemy.died.connect(_on_enemy_died.bind(instance), CONNECT_ONE_SHOT)
	enemy.tree_exiting.connect(_on_enemy_removed.bind(instance), CONNECT_ONE_SHOT)
	get_parent().add_child(enemy)
	return true


func _pick_spawn_pole() -> float:
	var pole := _spawn_pole
	_spawn_pole *= -1.0
	if spawn_prefer_cutoff and _player is CharacterBody2D:
		var velocity: Vector2 = (_player as CharacterBody2D).velocity
		var along := velocity.dot(spawn_axis.normalized())
		if absf(along) > 40.0 and _rng.randf() < 0.55:
			# Prefer ahead of travel so retreat gets sealed off.
			pole = signf(along)
	return pole


func _spawn_direction(pole: float) -> Vector2:
	if spawn_face_aware:
		return Vector2.RIGHT.rotated(_face_biased_angle())
	if spawn_axis == Vector2.ZERO or spawn_axis_strength <= 0.0:
		return Vector2.RIGHT.rotated(_rng.randf() * TAU)
	var axis := spawn_axis.normalized()
	var half_cone := lerpf(PI, deg_to_rad(38.0), spawn_axis_strength)
	var yaw := _rng.randf_range(-half_cone, half_cone)
	var perp := Vector2(-axis.y, axis.x)
	return (axis * pole * cos(yaw) + perp * sin(yaw)).normalized()


func _player_facing() -> Vector2:
	if is_instance_valid(_player) and "facing_direction" in _player:
		var face: Vector2 = _player.facing_direction
		if not face.is_zero_approx():
			return face.normalized()
	if is_instance_valid(_player) and _player is CharacterBody2D:
		var velocity: Vector2 = (_player as CharacterBody2D).velocity
		if velocity.length() > 20.0:
			return velocity.normalized()
	return Vector2.DOWN


func _face_biased_angle() -> float:
	var face_angle := _player_facing().angle()
	var rear := clampf(spawn_rear_weight, 0.0, 1.0)
	var flank := clampf(spawn_flank_weight, 0.0, 1.0 - rear)
	var roll := _rng.randf()
	var offset: float
	if roll < rear:
		# Behind aim: ±90° through 180°.
		offset = _rng.randf_range(PI * 0.5, PI * 1.5)
	elif roll < rear + flank:
		# Side arcs just outside the forward cone.
		offset = _rng.randf_range(PI * 0.25, PI * 0.5)
		if _rng.randf() < 0.5:
			offset = -offset
	else:
		# Narrow forward cone so the front is never empty.
		offset = _rng.randf_range(-PI * 0.25, PI * 0.25)
	return face_angle + offset


func _is_spaced(point: Vector2, batch_points: Array = [], sep_override: float = -1.0) -> bool:
	var separation := spawn_min_separation if sep_override < 0.0 else sep_override
	if separation <= 0.0:
		return true
	for other in batch_points:
		if point.distance_to(other) < separation:
			return false
	for enemy in _living.values():
		if is_instance_valid(enemy) and point.distance_to(enemy.global_position) < separation:
			return false
	return true


func _spawn_position(preferred_angle: float = NAN, batch_points: Array = []) -> Vector2:
	var view := _camera_view()
	var visible_rect: Rect2 = view.visible_rect
	var radius: float = view.radius
	var attempts := spawn_ring_attempts if is_timed_mode() else 64
	var use_slot := preferred_angle == preferred_angle # false when NAN
	var pole := _pick_spawn_pole() if spawn_axis != Vector2.ZERO and spawn_axis_strength > 0.0 else 1.0
	for attempt in attempts:
		var candidate: Vector2
		if is_timed_mode() or attempt < attempts / 2:
			var direction: Vector2
			if use_slot and attempt < attempts / 2:
				# Keep each batch member on its surround slot, with light jitter.
				var jitter := deg_to_rad(_rng.randf_range(-22.0, 22.0))
				direction = Vector2.RIGHT.rotated(preferred_angle + jitter)
			else:
				direction = _spawn_direction(pole)
			candidate = _player.global_position + direction * _rng.randf_range(radius, radius + spawn_ring_depth)
		else:
			# Kill-target maps may fall back to authored spawn bounds.
			candidate = Vector2(
				_rng.randf_range(spawn_rect.position.x, spawn_rect.end.x),
				_rng.randf_range(spawn_rect.position.y, spawn_rect.end.y)
			)
		if (
			spawn_rect.has_point(candidate)
			and not visible_rect.has_point(candidate)
			and _is_open(candidate)
			and _is_spaced(candidate, batch_points)
		):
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


## Relocate far, off-camera trash near the player without kills/XP/loot or health resets.
func _recycle_distant_enemies() -> void:
	if max_recycled_per_check <= 0 or not is_instance_valid(_player):
		_recycle_last_batch = 0
		return
	var view := _camera_view()
	var visible_rect: Rect2 = view.visible_rect
	var player_pos := _player.global_position
	var despawn_sq := min_despawn_distance * min_despawn_distance
	var candidates: Array[Dictionary] = []
	for enemy in _living.values():
		if not _can_recycle(enemy):
			continue
		var pos: Vector2 = enemy.global_position
		if visible_rect.has_point(pos):
			continue
		var dist_sq := player_pos.distance_squared_to(pos)
		if dist_sq < despawn_sq:
			continue
		candidates.append({"enemy": enemy, "dist_sq": dist_sq})
	if candidates.is_empty():
		_recycle_last_batch = 0
		return
	candidates.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a.dist_sq) > float(b.dist_sq)
	)
	var relocated_points: Array[Vector2] = []
	var recycled := 0
	var limit := mini(max_recycled_per_check, candidates.size())
	for i in limit:
		var enemy: Node2D = candidates[i].enemy
		if not _can_recycle(enemy):
			continue
		# Re-check visibility in case the camera moved during this pass.
		if visible_rect.has_point(enemy.global_position):
			continue
		var point := _recycle_spawn_position(relocated_points)
		if not point.is_finite():
			continue
		_relocate_enemy(enemy, point)
		relocated_points.append(point)
		recycled += 1
	_recycle_last_batch = recycled
	_recycle_total += recycled


func _can_recycle(enemy: Node) -> bool:
	if not is_instance_valid(enemy) or enemy.is_queued_for_deletion():
		return false
	if "exclude_from_recycle" in enemy and bool(enemy.exclude_from_recycle):
		return false
	if "current_health" in enemy and float(enemy.current_health) <= 0.0:
		return false
	return true


func _relocate_enemy(enemy: Node2D, global_point: Vector2) -> void:
	# Preserve type, health, and status — only move the instance off-screen near the player.
	enemy.global_position = global_point
	if enemy is CharacterBody2D:
		(enemy as CharacterBody2D).velocity = Vector2.ZERO
	if "_knockback_velocity" in enemy:
		enemy.set("_knockback_velocity", Vector2.ZERO)


func _recycle_spawn_position(batch_points: Array = []) -> Vector2:
	var view := _camera_view()
	var visible_rect: Rect2 = view.visible_rect
	var min_dist := maxf(min_spawn_distance, view.radius * 0.85)
	var max_dist := maxf(max_spawn_distance, min_dist + 16.0)
	# Prefer surround slots so recycled density stays natural around the player.
	var base_yaw := _rng.randf() * TAU
	var attempts := 24
	for attempt in attempts:
		var direction: Vector2
		if spawn_face_aware and attempt < attempts / 2:
			direction = Vector2.RIGHT.rotated(_face_biased_angle())
		elif spawn_axis != Vector2.ZERO and spawn_axis_strength > 0.0 and attempt < attempts / 2:
			direction = _spawn_direction(_pick_spawn_pole())
		else:
			var slot := base_yaw + TAU * float(attempt) / float(attempts)
			direction = Vector2.RIGHT.rotated(slot + deg_to_rad(_rng.randf_range(-18.0, 18.0)))
		var candidate := _player.global_position + direction * _rng.randf_range(min_dist, max_dist)
		if (
			spawn_rect.has_point(candidate)
			and not visible_rect.has_point(candidate)
			and _is_open(candidate)
			and _is_spaced(candidate, batch_points)
		):
			return candidate
	return Vector2(INF, INF)


func _ensure_debug_label() -> void:
	if not recycle_debug or _debug_label != null or not is_inside_tree():
		return
	_debug_label = Label.new()
	_debug_label.name = "RecycleDebug"
	_debug_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_debug_label.position = Vector2(8, 64)
	_debug_label.z_index = 100
	var layer := CanvasLayer.new()
	layer.name = "RecycleDebugLayer"
	layer.layer = 80
	layer.add_child(_debug_label)
	add_child(layer)


func _update_debug_label() -> void:
	if not recycle_debug:
		return
	_ensure_debug_label()
	if _debug_label == null:
		return
	_debug_label.text = "ENEMIES %d/%d  pending %d  recycled +%d (total %d)" % [
		active_enemy_count(),
		global_max_enemies,
		_pending_spawns,
		_recycle_last_batch,
		_recycle_total,
	]


func _on_enemy_died(instance: int) -> void:
	if not _living.has(instance):
		return
	_living.erase(instance)
	_living_ids.erase(instance)
	if completed:
		_emit_progress()
		return
	kills += 1
	if not is_timed_mode() and kills >= kill_target:
		_complete_level()
		return
	_emit_progress()


func _on_enemy_removed(instance: int) -> void:
	# Despawning does not award kills; the budget will replace removed enemies.
	_living_ids.erase(instance)
	if _living.erase(instance) and is_inside_tree():
		_emit_progress()


func _complete_level() -> void:
	if completed:
		return
	completed = true
	# Death signals remove entries from _living, so iterate over a snapshot.
	for enemy in _living.values():
		if is_instance_valid(enemy):
			enemy.die_on_level_clear(not is_timed_mode())
	_emit_progress()
	level_completed.emit()


func _emit_progress() -> void:
	var target := kill_target if not is_timed_mode() else 0
	progress_changed.emit(kills, target, _living.size(), time_remaining())
	chances_changed.emit(spawn_chances(), difficulty_multiplier())
