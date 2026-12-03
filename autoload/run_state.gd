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
const FINAL_VOID_PATH := "res://levels/shop/necromancer_void.tscn"
const SETTINGS_PATH := "user://settings.cfg"
const CHECKPOINT_PATH := "user://run_checkpoints.json"
const CHECKPOINT_SLOTS := 3
const GAMEPLAY_SECTION := "gameplay"
const GRAPHICS_SECTION := "graphics"
const PLAYER_PROJECTILE_GROUP := "player_projectiles"
## Testing-mode overrides (Normal leaves authored values alone).
const TESTING_STAGES: Array[int] = [1, 2, 4, 6] # Lust, Gluttony, Wrath, Violence (zero-based).
const TESTING_LEVEL_DURATION := 60.0
const TESTING_XP_MULT := 1.495 # was 1.3; +15%
const TESTING_START_HEALTH := 20.0
const SHOWCASE_HEALTH := 1000.0
const TESTING_DAMAGE_MULT := 2.0
const GOD_MODE_HEALTH := 9999.0
const BASE_HEALTH := 5.0

var stage_index := 0
var testing_mode := false
var _showcase_destination := ""
## Persistent cheat: 100 max/current HP while on; restores to base 5 when off.
var god_mode := false
## Visual-only fade for player-owned projectiles (enemy shots stay full).
var player_projectile_opacity := 1.0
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
	load_player_projectile_opacity()


func begin_run(new_stage_index: int = -1) -> void:
	_showcase_destination = ""
	if new_stage_index < 0:
		new_stage_index = TESTING_STAGES[0] if testing_mode else 0
	stage_index = clampi(new_stage_index, 0, STAGE_PATHS.size() - 1)
	has_pending_restore = false
	_snapshot.clear()
	_stage_entry.clear()
	has_stage_entry = false
	in_shop = false
	free_heal_ready_at_stage = 0


func start_boss_showcase(path: String) -> void:
	if not testing_mode or SceneFader.is_fading():
		return
	var leveling := get_tree().get_first_node_in_group("leveling")
	var destination_index := STAGE_PATHS.find(path) if path != FINAL_VOID_PATH else TESTING_STAGES.back() as int
	if leveling != null and leveling.player != null:
		capture(leveling, leveling.player)
		stage_index = destination_index
		in_shop = false
	else:
		begin_run(destination_index)
	_showcase_destination = path
	SceneFader.change_scene(path, 0.1)


func enter_boss_showcase(path: String, player: Node) -> bool:
	if not testing_mode or _showcase_destination != path:
		return false
	_showcase_destination = ""
	player.max_health = SHOWCASE_HEALTH
	player.current_health = SHOWCASE_HEALTH
	player.health_changed.emit(player.current_health, player.max_health)
	return true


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


func shop_price(base_price: int) -> int:
	return ceili(base_price * 0.5) if testing_mode else base_price


func player_base_damage_multiplier() -> float:
	return TESTING_DAMAGE_MULT if testing_mode else 1.0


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


func load_player_projectile_opacity() -> void:
	var config := ConfigFile.new()
	config.load(SETTINGS_PATH)
	player_projectile_opacity = clampf(
		float(config.get_value(GRAPHICS_SECTION, "player_projectile_opacity", 1.0)),
		0.0,
		1.0
	)


func save_player_projectile_opacity() -> void:
	var config := ConfigFile.new()
	config.load(SETTINGS_PATH)
	config.set_value(GRAPHICS_SECTION, "player_projectile_opacity", player_projectile_opacity)
	config.save(SETTINGS_PATH)


func set_player_projectile_opacity(value: float) -> void:
	player_projectile_opacity = clampf(value, 0.0, 1.0)
	var tree := get_tree()
	if tree == null:
		return
	for node in tree.get_nodes_in_group(PLAYER_PROJECTILE_GROUP):
		if node is CanvasItem:
			apply_player_projectile_opacity(node as CanvasItem)


func apply_player_projectile_opacity(node: CanvasItem) -> void:
	if node == null:
		return
	var color := node.modulate
	color.a = player_projectile_opacity
	node.modulate = color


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


func _next_stage_index() -> int:
	if testing_mode:
		for index in TESTING_STAGES:
			if index > stage_index:
				return index
		return STAGE_PATHS.size()
	return stage_index + 1


func next_stage_path() -> String:
	var next := _next_stage_index()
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


func _build_snapshot(leveling, player) -> Dictionary:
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
	stage_index = _next_stage_index()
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

	var had_suppress := bool(player.get("suppress_ability_ui"))
	player.suppress_ability_ui = true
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
	player.suppress_ability_ui = had_suppress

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


## Disk checkpoint from the shop. Slot is 0..CHECKPOINT_SLOTS-1.
func save_checkpoint_slot(slot: int, leveling, player) -> String:
	if slot < 0 or slot >= CHECKPOINT_SLOTS or leveling == null or player == null:
		return ""
	var snap := _build_snapshot(leveling, player)
	var from_name: String = STAGE_NAMES[stage_index].capitalize() if stage_index < STAGE_NAMES.size() else "?"
	var next_name: String = next_stage_name()
	var label := "After %s → %s" % [from_name, next_name if not next_name.is_empty() else "End"]
	var entry := {
		"label": label,
		"saved_at": Time.get_datetime_string_from_system(),
		"stage_index": stage_index,
		"testing_mode": testing_mode,
		"in_shop": true,
		"free_heal_ready_at_stage": free_heal_ready_at_stage,
		"snapshot": snap,
	}
	var slots := _read_checkpoint_slots()
	slots[slot] = entry
	_write_checkpoint_slots(slots)
	return label


func has_checkpoint_slot(slot: int) -> bool:
	if slot < 0 or slot >= CHECKPOINT_SLOTS:
		return false
	var entry = _read_checkpoint_slots()[slot]
	return entry is Dictionary and not (entry as Dictionary).is_empty()


func checkpoint_slot_label(slot: int) -> String:
	if not has_checkpoint_slot(slot):
		return "Empty"
	var entry: Dictionary = _read_checkpoint_slots()[slot]
	return str(entry.get("label", "Checkpoint %d" % (slot + 1)))


## Loads a disk checkpoint into pending restore. Caller should reload the shop scene.
func load_checkpoint_slot(slot: int) -> bool:
	if not has_checkpoint_slot(slot):
		return false
	var entry: Dictionary = _read_checkpoint_slots()[slot]
	var snap: Dictionary = entry.get("snapshot", {})
	if snap.is_empty():
		return false
	stage_index = clampi(int(entry.get("stage_index", 0)), 0, STAGE_PATHS.size() - 1)
	testing_mode = bool(entry.get("testing_mode", false))
	free_heal_ready_at_stage = int(entry.get("free_heal_ready_at_stage", 0))
	in_shop = true
	_snapshot = snap.duplicate(true)
	if _snapshot.has("upgradeLevels"):
		_snapshot["upgradeLevels"] = (_snapshot["upgradeLevels"] as Dictionary).duplicate(true)
	_stage_entry.clear()
	has_stage_entry = false
	has_pending_restore = true
	return true


func _read_checkpoint_slots() -> Array:
	var slots: Array = []
	for _i in CHECKPOINT_SLOTS:
		slots.append({})
	if not FileAccess.file_exists(CHECKPOINT_PATH):
		return slots
	var file := FileAccess.open(CHECKPOINT_PATH, FileAccess.READ)
	if file == null:
		return slots
	var parsed = JSON.parse_string(file.get_as_text())
	if parsed is Dictionary and parsed.has("slots") and parsed["slots"] is Array:
		var raw: Array = parsed["slots"]
		for i in mini(CHECKPOINT_SLOTS, raw.size()):
			if raw[i] is Dictionary:
				slots[i] = raw[i]
	elif parsed is Array:
		for i in mini(CHECKPOINT_SLOTS, parsed.size()):
			if parsed[i] is Dictionary:
				slots[i] = parsed[i]
	return slots


func _write_checkpoint_slots(slots: Array) -> void:
	var file := FileAccess.open(CHECKPOINT_PATH, FileAccess.WRITE)
	if file == null:
		push_warning("RunState: could not write %s" % CHECKPOINT_PATH)
		return
	file.store_string(JSON.stringify({"slots": slots}, "\t"))
