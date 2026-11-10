extends Node

# Persists player level/build across Limbo -> Lust -> Wrath in a single run.

const STAGE_PATHS := [
	"res://levels/limbo/limbo.tscn",
	"res://levels/lust/lust.tscn",
	"res://levels/wrath/wrath.tscn",
]
const STAGE_NAMES := ["LIMBO", "LUST", "WRATH"]
const SHOP_PATH := "res://levels/shop/shop_area.tscn"
## Testing-mode overrides (Normal leaves authored values alone).
const TESTING_LEVEL_DURATION := 150.0 # 2:30
const TESTING_XP_MULT := 1.3
const TESTING_START_HEALTH := 8.0

var stage_index := 0
var testing_mode := false
var has_pending_restore := false
var _snapshot := {}
## True between beating a stage and walking out of the shop's door.
var in_shop := false
## Hidden. spares and kills move it. the player never sees the number.
var karma := 0
var bosses_spared := 0
var bosses_killed := 0
var bench_used := false
var gift_taken := false


func begin_run(new_stage_index: int = 0) -> void:
	stage_index = clampi(new_stage_index, 0, STAGE_PATHS.size() - 1)
	has_pending_restore = false
	_snapshot.clear()
	in_shop = false
	karma = 0
	bosses_spared = 0
	bosses_killed = 0
	bench_used = false
	gift_taken = false


## Called by a stage once it is beaten; the shop restores this snapshot.
func enter_shop(leveling: Node, player: Node) -> void:
	capture(leveling, player)
	in_shop = true
	bench_used = false
	gift_taken = false


func choose_spare() -> void:
	karma += 2
	bosses_spared += 1


func choose_kill() -> void:
	karma -= 3
	bosses_killed += 1


## 0 normal, 1 after one kill, 2 after two.
func karma_tier() -> int:
	if karma < -5:
		return 2
	if karma <= -3:
		return 1
	return 0


func boss_health_multiplier() -> float:
	return [1.0, 1.25, 1.45][karma_tier()]


func boss_recover_scale() -> float:
	return [1.0, 0.82, 0.68][karma_tier()]


func boss_starts_enraged() -> bool:
	return karma_tier() == 2


func ending_is_heaven() -> bool:
	return bosses_spared > bosses_killed


## Testing reloads the circle you died on. Normal sends you back to Limbo.
func death_restart_path() -> String:
	var stay := testing_mode
	var stage := stage_index
	if stay:
		begin_run(stage)
		return ""
	begin_run(0)
	return STAGE_PATHS[0]


## Saves the post-shopping build and returns the scene the door leads to.
## Returns "" when the shop was not reached from a run (developer tools).
func leave_shop(leveling: Node, player: Node) -> String:
	if not in_shop:
		return ""
	var next := next_stage_path()
	if next.is_empty():
		# The final stage is behind us: the run is over.
		clear()
		return "res://ui/main_menu.tscn"
	capture(leveling, player)
	advance_and_get_next_path()
	in_shop = false
	return next


## Name of the stage the shop door leads to, e.g. "Lust"; "" after the final stage.
func next_stage_name() -> String:
	var next := next_stage_path()
	return "" if next.is_empty() else next.get_file().get_basename().capitalize()


func clear() -> void:
	begin_run(0)


func enemy_health_multiplier() -> float:
	return 1.0 + 0.50 * float(stage_index)


func xp_gain_multiplier() -> float:
	return TESTING_XP_MULT if testing_mode else 1.0


func timed_level_duration(authored: float) -> float:
	return TESTING_LEVEL_DURATION if testing_mode else authored


func apply_starting_health(player: Node) -> void:
	if not testing_mode or player == null:
		return
	player.max_health = TESTING_START_HEALTH
	player.current_health = TESTING_START_HEALTH
	if player.has_signal("health_changed"):
		player.health_changed.emit(player.current_health, player.max_health)


func next_stage_path() -> String:
	var next := stage_index + 1
	if next >= STAGE_PATHS.size():
		return ""
	return STAGE_PATHS[next]


func capture(leveling: Node, player: Node) -> void:
	if leveling == null or player == null:
		return
	_snapshot = {
		"xp": leveling.xp,
		"level": leveling.level,
		"pendingLevelUps": leveling.pendingLevelUps,
		"upgradeLevels": leveling.upgradeLevels.duplicate(true),
		"xp_multiplier": leveling.xp_multiplier,
		"_xp_fraction": leveling._xp_fraction,
		"regenTimer": leveling.regenTimer,
		"max_health": player.max_health,
		"current_health": player.current_health,
		"coins": player.coins,
		"has_second_chance": player.has_second_chance,
		"boon_ids": player.get_node("BoonState").owned.duplicate(),
		"temp_buff_remaining": player.temp_buff_remaining,
	}
	has_pending_restore = true


func advance_and_get_next_path() -> String:
	var path := next_stage_path()
	if path.is_empty():
		return ""
	stage_index += 1
	return path


func restore(leveling: Node, player: Node) -> void:
	if not has_pending_restore or leveling == null or player == null or _snapshot.is_empty():
		has_pending_restore = false
		return

	leveling.xp = int(_snapshot.get("xp", 0))
	leveling.level = int(_snapshot.get("level", 1))
	leveling.pendingLevelUps = int(_snapshot.get("pendingLevelUps", 0))
	leveling.xp_multiplier = float(_snapshot.get("xp_multiplier", 1.0))
	leveling._xp_fraction = float(_snapshot.get("_xp_fraction", 0.0))
	leveling.regenTimer = float(_snapshot.get("regenTimer", 0.0))

	var levels: Dictionary = _snapshot.get("upgradeLevels", {})
	leveling.upgradeLevels = levels.duplicate(true)

	for id in leveling.upgradeLevels.keys():
		var owned_level: int = int(leveling.upgradeLevels[id])
		if owned_level <= 0:
			continue
		if id == "divineAscension":
			# Ascension bumps are already baked into upgradeLevels.
			continue
		if id == "vitality":
			for step in range(1, owned_level + 1):
				leveling.apply(id, step)
		else:
			leveling.apply(id, owned_level)

	player.max_health = float(_snapshot.get("max_health", player.max_health))
	# Applying Blood Regen resets its timer; restore the saved progress afterwards.
	leveling.regenTimer = float(_snapshot.get("regenTimer", 0.0))
	player.current_health = float(_snapshot.get("current_health", player.current_health))
	player.coins = int(_snapshot.get("coins", 0))
	player.has_second_chance = bool(_snapshot.get("has_second_chance", false))
	var boon_state := player.get_node_or_null("BoonState")
	if boon_state != null:
		boon_state.restore_owned(_snapshot.get("boon_ids", []), float(_snapshot.get("temp_buff_remaining", 0.0)))
	player.health_changed.emit(player.current_health, player.max_health)
	player.coins_changed.emit(player.coins)
	leveling.xpChanged.emit(leveling.xp, leveling.xpNeeded(), leveling.level)

	has_pending_restore = false
	_snapshot.clear()
