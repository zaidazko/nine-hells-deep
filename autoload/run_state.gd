extends Node

# Persists player level/build across the nine circles in a single run.

const STAGE_PATHS := [
	"res://levels/limbo/limbo.tscn",
	"res://levels/lust/lust.tscn",
	"res://levels/gluttony/gluttony.tscn",
	"res://levels/greed/greed.tscn",
	"res://levels/wrath/wrath.tscn",
	"res://levels/heresy/heresy.tscn",
	"res://levels/violence/violence.tscn",
	"res://levels/fraud/fraud.tscn",
	"res://levels/treachery/treachery.tscn",
]
const STAGE_NAMES := [
	"LIMBO", "LUST", "GLUTTONY", "GREED", "WRATH",
	"HERESY", "VIOLENCE", "FRAUD", "TREACHERY",
]
const SHOP_PATH := "res://levels/shop/shop_area.tscn"
const SETTINGS_PATH := "user://settings.cfg"
const GAMEPLAY_SECTION := "gameplay"
## Testing-mode overrides (Normal leaves authored values alone).
const TESTING_LEVEL_DURATION := 45.0 # Half of normal 90s survival stages.
const TESTING_XP_MULT := 1.495 # was 1.3; +15%
const TESTING_START_HEALTH := 8.0
const GOD_MODE_HEALTH := 100.0
const BASE_HEALTH := 5.0

var stage_index := 0
var testing_mode := false
## Persistent cheat: 100 max/current HP while on; restores to base 5 when off.
var god_mode := false
var has_pending_restore := false
var _snapshot := {}
## Build/stats captured when a stage starts; used by death "Retry Level".
var _stage_entry := {}
var has_stage_entry := false
## True between beating a stage and walking out of the shop's door.
var in_shop := false
## Free necromancer heal is available when stage_index >= this value.
var free_heal_ready_at_stage := 0


func _ready() -> void:
	load_god_mode()


func begin_run(new_stage_index: int = 0) -> void:
	stage_index = clampi(new_stage_index, 0, STAGE_PATHS.size() - 1)
	has_pending_restore = false
	_snapshot.clear()
	_stage_entry.clear()
	has_stage_entry = false
	in_shop = false
	free_heal_ready_at_stage = 0


func can_use_free_heal() -> bool:
	return stage_index >= free_heal_ready_at_stage


func mark_free_heal_used() -> void:
	free_heal_ready_at_stage = stage_index + 2


## Stage name two circles ahead of the current shop (e.g. Lust -> Greed).
func free_heal_return_stage_name() -> String:
	var idx := mini(stage_index + 2, STAGE_NAMES.size() - 1)
	return STAGE_NAMES[idx].capitalize()


## Called by a stage once it is beaten; the shop restores this snapshot.
func enter_shop(leveling: Node, player: Node) -> void:
	capture(leveling, player)
	in_shop = true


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


func load_god_mode() -> void:
	var config := ConfigFile.new()
	config.load(SETTINGS_PATH)
	god_mode = bool(config.get_value(GAMEPLAY_SECTION, "god_mode", false))


func save_god_mode() -> void:
	var config := ConfigFile.new()
	config.load(SETTINGS_PATH)
	config.set_value(GAMEPLAY_SECTION, "god_mode", god_mode)
	config.save(SETTINGS_PATH)


func set_god_mode(enabled: bool) -> void:
	god_mode = enabled
	save_god_mode()
	apply_god_mode_health(_find_live_player())


## On: 100/100. Off mid-run: hard reset to base 5/5. No-op if player is missing.
func apply_god_mode_health(player: Node) -> void:
	if player == null:
		return
	if god_mode:
		player.max_health = GOD_MODE_HEALTH
		player.current_health = GOD_MODE_HEALTH
	else:
		player.max_health = BASE_HEALTH
		player.current_health = BASE_HEALTH
	if player.has_signal("health_changed"):
		player.health_changed.emit(player.current_health, player.max_health)


func _find_live_player() -> Node:
	var tree := get_tree()
	if tree == null:
		return null
	return tree.get_first_node_in_group("player")


func apply_starting_health(player: Node) -> void:
	if player == null:
		return
	if god_mode:
		player.max_health = GOD_MODE_HEALTH
		player.current_health = GOD_MODE_HEALTH
	elif testing_mode:
		player.max_health = TESTING_START_HEALTH
		player.current_health = TESTING_START_HEALTH
	else:
		return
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
	_snapshot = _build_snapshot(leveling, player)
	has_pending_restore = true


## Call after a stage finishes applying shop restore / starting health.
func remember_stage_entry(leveling: Node, player: Node) -> void:
	if leveling == null or player == null:
		return
	_stage_entry = _build_snapshot(leveling, player)
	has_stage_entry = true


## Queue the stage-entry build for the next scene load (keeps stage_index).
func prepare_retry_stage() -> bool:
	if not has_stage_entry or _stage_entry.is_empty():
		return false
	_snapshot = _stage_entry.duplicate(true)
	if _snapshot.has("upgradeLevels"):
		_snapshot["upgradeLevels"] = (_snapshot["upgradeLevels"] as Dictionary).duplicate(true)
	has_pending_restore = true
	in_shop = false
	return true


func current_stage_path() -> String:
	if stage_index < 0 or stage_index >= STAGE_PATHS.size():
		return STAGE_PATHS[0]
	return STAGE_PATHS[stage_index]


func _build_snapshot(leveling: Node, player: Node) -> Dictionary:
	return {
		"xp": leveling.xp,
		"level": leveling.level,
		"pendingLevelUps": leveling.pendingLevelUps,
		"upgradeLevels": leveling.upgradeLevels.duplicate(true),
		"xp_multiplier": leveling.xp_multiplier,
		"_xp_fraction": leveling._xp_fraction,
		"regenTimer": leveling.regenTimer,
		"fireball_clock": player._fireball_clock,
		"max_health": player.max_health,
		"current_health": player.current_health,
		"coins": player.coins,
		"has_second_chance": player.has_second_chance,
		"free_heal_ready_at_stage": free_heal_ready_at_stage,
	}


func advance_and_get_next_path() -> String:
	var path := next_stage_path()
	if path.is_empty():
		return ""
	stage_index += 1
	return path


## Fold retired common splits into the merged Lightweight / Harvester cards.
## Blood Regen left the epic pool and lives as Vitality's secret rank 9.
func _migrate_upgrade_levels(raw: Dictionary) -> Dictionary:
	var levels := raw.duplicate(true)
	var mobility := 0
	for id in ["lightweight", "leaper", "speedBoost"]:
		mobility = maxi(mobility, int(levels.get(id, 0)))
		levels.erase(id)
	if mobility > 0:
		levels["lightweight"] = mobility
	var harvest := 0
	for id in ["harvester", "soulHunger", "soulReach"]:
		harvest = maxi(harvest, int(levels.get(id, 0)))
		levels.erase(id)
	if harvest > 0:
		levels["harvester"] = harvest
	var had_blood_regen := int(levels.get("bloodRegen", 0)) > 0
	levels.erase("bloodRegen")
	if had_blood_regen:
		levels["vitality"] = maxi(int(levels.get("vitality", 0)), 9)
	# Retired rares leave the pool.
	levels.erase("slash")
	levels.erase("guardianShield")
	return levels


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

	var levels: Dictionary = _migrate_upgrade_levels(_snapshot.get("upgradeLevels", {}))
	leveling.upgradeLevels = levels

	for id in leveling.upgradeLevels.keys():
		var owned_level: int = int(leveling.upgradeLevels[id])
		if owned_level <= 0:
			continue
		if id == "divineAscension":
			# Ascension bumps are already baked into upgradeLevels.
			continue
		if not leveling.upgrades.has(id):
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
	player._fireball_clock = clampf(float(_snapshot.get("fireball_clock", 0.0)), 0.0, player.fireball_interval)
	player.coins = int(_snapshot.get("coins", 0))
	player.has_second_chance = bool(_snapshot.get("has_second_chance", false))
	free_heal_ready_at_stage = int(_snapshot.get("free_heal_ready_at_stage", free_heal_ready_at_stage))
	# God mode overrides restored HP so the setting stays authoritative across shops.
	if god_mode:
		player.max_health = GOD_MODE_HEALTH
		player.current_health = GOD_MODE_HEALTH
	player.health_changed.emit(player.current_health, player.max_health)
	player.coins_changed.emit(player.coins)
	leveling.xpChanged.emit(leveling.xp, leveling.xpNeeded(), leveling.level)

	has_pending_restore = false
	_snapshot.clear()
