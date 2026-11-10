extends Node

# cursed chest picks. strong buff, real downside, kept for the run.

const SPARK_XP := 30
const SPARK_TIME := 30.0
const SPARK_SPEED := 1.4
const SPARK_FIRE := 1.25
const BOONS := {
	"secondEye": {
		"name": "Second Eye",
		"buff": "a spare eyeball shoots the nearest enemy",
		"curse": "your own fire rate drops 35%",
		"icon_color": "Purple", "icon_index": 4,
	},
	"firePact": {
		"name": "Fire Pact",
		"buff": "rolling leaves a burning trail",
		"curse": "walk back through it and you burn too",
		"icon_color": "Red", "icon_index": 8,
	},
	"styxBargain": {
		"name": "Styx Bargain",
		"buff": "walk across water and lava",
		"curse": "-1 max hp, and you move a bit slower",
		"icon_color": "Blue", "icon_index": 6,
	},
	"glassSoul": {
		"name": "Glass Soul",
		"buff": "you deal double damage",
		"curse": "you take double damage",
		"icon_color": "White", "icon_index": 13,
	},
	"recklessHands": {
		"name": "Reckless Hands",
		"buff": "fire rate +40%",
		"curse": "rolls take 50% longer to come back",
		"icon_color": "Yellow", "icon_index": 9,
	},
	"ashenLeap": {
		"name": "Ashen Leap",
		"buff": "rolls cover 40% more ground",
		"curse": "you move 18% slower on foot",
		"icon_color": "Red", "icon_index": 12,
	},
	"crackedAnkle": {
		"name": "Cracked Ankle",
		"buff": "move speed +25%",
		"curse": "rolls cover 30% less ground",
		"icon_color": "Blue", "icon_index": 2,
	},
	"coinHunger": {
		"name": "Coin Hunger",
		"buff": "coins you pick up are worth double",
		"curse": "you gain half as much xp",
		"icon_color": "Yellow", "icon_index": 1,
	},
	"crowdedBarrel": {
		"name": "Crowded Barrel",
		"buff": "every volley fires one extra shot",
		"curse": "all of your damage is cut 30%",
		"icon_color": "Yellow", "icon_index": 14,
	},
	"bloodToll": {
		"name": "Blood Toll",
		"buff": "you deal 25% more damage",
		"curse": "lose 1 hp every 8s, down to 1",
		"icon_color": "Red", "icon_index": 1,
	},
}

const TOLL_INTERVAL := 8.0
const FLAME_SPACING := 14.0

var owned: Array[String] = []
var _player: Node
var _eye: Node2D
var _trail_mark := Vector2.INF
var _spark_label: Label
var _toll := 0.0


static func roll_offers(owned_ids: Array, count: int, rng: RandomNumberGenerator) -> Array:
	var pool: Array[String] = []
	for id: String in BOONS:
		if not owned_ids.has(id):
			pool.append(id)
	for i in pool.size():
		var j := rng.randi_range(i, pool.size() - 1)
		var swap := pool[i]
		pool[i] = pool[j]
		pool[j] = swap
	if pool.size() > count:
		pool.resize(count)
	return pool


static func has_alternative(owned_ids: Array, shown: Array, avoid: String, banned: Array = []) -> bool:
	for id: String in BOONS:
		if _offer_taken(id, owned_ids, shown, avoid, banned):
			continue
		return true
	return false


static func reroll_id(owned_ids: Array, shown: Array, avoid: String, rng: RandomNumberGenerator, banned: Array = []) -> String:
	var pool: Array[String] = []
	for id: String in BOONS:
		if _offer_taken(id, owned_ids, shown, avoid, banned):
			continue
		pool.append(id)
	if pool.is_empty():
		return ""
	return pool[rng.randi_range(0, pool.size() - 1)]


static func _offer_taken(id: String, owned_ids: Array, shown: Array, avoid: String, banned: Array) -> bool:
	return id == avoid or owned_ids.has(id) or shown.has(id) or banned.has(id)


func _ready() -> void:
	_player = get_parent()


func grant(id: String, fresh := true) -> void:
	if owned.has(id) or not BOONS.has(id) or _player == null:
		return
	owned.append(id)
	if id == "secondEye" and _eye == null:
		_eye = preload("res://player/second_eye.gd").new()
		_eye.name = "SecondEye"
		_player.add_child(_eye)
	if id == "styxBargain":
		_player.set_collision_mask_value(7, false)
		if fresh:
			_player.max_health = maxf(1.0, _player.max_health - 1.0)
			_player.current_health = minf(_player.current_health, _player.max_health)
			_player.health_changed.emit(_player.current_health, _player.max_health)
	_apply_boon_stats()
	if _player.has_method("announce_ability"):
		_player.announce_ability(BOONS[id].name, Color(0.95, 0.45, 0.3))


func _apply_boon_stats() -> void:
	var fire := 1.0
	var speed := 1.0
	var outgoing := 1.0
	var taken := 1.0
	var roll_dist := 1.0
	var roll_cd := 1.0
	var coins := 1.0
	var xp := 1.0
	var extra := 0
	if owned.has("secondEye"):
		fire *= 0.65
	if owned.has("recklessHands"):
		fire *= 1.4
		roll_cd *= 1.5
	if owned.has("styxBargain"):
		speed *= 0.88
	if owned.has("ashenLeap"):
		roll_dist *= 1.4
		speed *= 0.82
	if owned.has("crackedAnkle"):
		speed *= 1.25
		roll_dist *= 0.7
	if owned.has("glassSoul"):
		outgoing *= 2.0
		taken *= 2.0
	if owned.has("bloodToll"):
		outgoing *= 1.25
	if owned.has("crowdedBarrel"):
		extra += 1
		outgoing *= 0.7
	if owned.has("coinHunger"):
		coins *= 2.0
		xp *= 0.5
	_player.boon_fire_rate_mult = fire
	_player.boon_speed_mult = speed
	_player.boon_outgoing_mult = outgoing
	_player.boon_damage_taken_mult = taken
	_player.boon_roll_distance_mult = roll_dist
	_player.boon_roll_cd_mult = roll_cd
	_player.boon_coin_mult = coins
	_player.boon_xp_mult = xp
	_player.boon_extra_projectiles = extra


func restore_owned(ids: Array, temp_left: float) -> void:
	for id in ids:
		grant(str(id), false)
	if temp_left > 0.0:
		_player.temp_speed_mult = SPARK_SPEED
		_player.temp_fire_mult = SPARK_FIRE
		_player.temp_buff_remaining = temp_left


func start_spark() -> void:
	_player.temp_speed_mult = SPARK_SPEED
	_player.temp_fire_mult = SPARK_FIRE
	_player.temp_buff_remaining = SPARK_TIME
	if _player.has_method("announce_ability"):
		_player.announce_ability("Spark", Color(1.0, 0.85, 0.4))


func _process(delta: float) -> void:
	_tick_toll(delta)
	if _player == null or _player.temp_buff_remaining <= 0.0:
		if _spark_label:
			_spark_label.visible = false
		return
	_player.temp_buff_remaining = maxf(_player.temp_buff_remaining - delta, 0.0)
	if _player.temp_buff_remaining <= 0.0:
		_player.temp_speed_mult = 1.0
		_player.temp_fire_mult = 1.0
	_show_spark()


func _tick_toll(delta: float) -> void:
	if _player == null or not owned.has("bloodToll") or _player.current_health <= 1.0:
		_toll = 0.0
		return
	_toll += delta
	if _toll < TOLL_INTERVAL:
		return
	_toll = 0.0
	_player.current_health = maxf(1.0, _player.current_health - 1.0)
	_player.health_changed.emit(_player.current_health, _player.max_health)


func _physics_process(_delta: float) -> void:
	if _player == null or not owned.has("firePact"):
		return
	if not _player._is_rolling():
		_trail_mark = Vector2.INF
		return
	var ratio := clampf(_player.roll_distance_ratio(), 0.45, 2.5)
	if _trail_mark == Vector2.INF:
		_spawn_patch(_player.global_position, ratio)
		_trail_mark = _player.global_position
		return
	var step: Vector2 = _player.global_position - _trail_mark
	var dist: float = step.length()
	if dist < FLAME_SPACING:
		return
	var dir: Vector2 = step / dist
	var walked := FLAME_SPACING
	while walked <= dist + 0.01:
		_spawn_patch(_trail_mark + dir * walked, ratio)
		walked += FLAME_SPACING
	_trail_mark = _player.global_position


func _spawn_patch(at: Vector2, ratio: float) -> void:
	var parent := get_tree().current_scene
	if parent == null:
		return
	var patch := preload("res://player/fire_patch.gd").new()
	parent.add_child(patch)
	patch.global_position = at
	patch.setup(_player, _player._roll_direction, ratio)


func _show_spark() -> void:
	var hud := _player.get_node_or_null("PlayerHUD")
	if hud == null:
		return
	if _spark_label == null:
		_spark_label = Label.new()
		_spark_label.name = "SparkLabel"
		_spark_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_spark_label.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
		_spark_label.offset_top = 16
		_spark_label.offset_bottom = 30
		_spark_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_spark_label.add_theme_font_override("font", preload("res://assets/fonts/press_start_2p/PressStart2P-Regular.ttf"))
		_spark_label.add_theme_font_size_override("font_size", 8)
		_spark_label.add_theme_color_override("font_color", Color(1.0, 0.85, 0.4))
		_spark_label.add_theme_constant_override("outline_size", 4)
		hud.add_child(_spark_label)
	_spark_label.visible = _player.temp_buff_remaining > 0.0
	_spark_label.text = "SPARK %ds" % ceili(_player.temp_buff_remaining)
