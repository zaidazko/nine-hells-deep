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
}

var owned: Array[String] = []
var _player: Node
var _eye: Node2D
var _trail_mark := Vector2.INF
var _spark_label: Label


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


static func has_alternative(owned_ids: Array, shown: Array, avoid: String) -> bool:
	for id: String in BOONS:
		if id != avoid and not owned_ids.has(id) and not shown.has(id):
			return true
	return false


static func reroll_id(owned_ids: Array, shown: Array, avoid: String, rng: RandomNumberGenerator) -> String:
	var pool: Array[String] = []
	for id: String in BOONS:
		if id == avoid or owned_ids.has(id) or shown.has(id):
			continue
		pool.append(id)
	if pool.is_empty():
		return ""
	return pool[rng.randi_range(0, pool.size() - 1)]


func _ready() -> void:
	_player = get_parent()


func grant(id: String, fresh := true) -> void:
	if owned.has(id) or not BOONS.has(id) or _player == null:
		return
	owned.append(id)
	match id:
		"secondEye":
			_player.boon_fire_rate_mult = 0.65
			if _eye == null:
				_eye = preload("res://player/second_eye.gd").new()
				_eye.name = "SecondEye"
				_player.add_child(_eye)
		"styxBargain":
			_player.boon_speed_mult = 0.88
			_player.set_collision_mask_value(7, false)
			if fresh:
				_player.max_health = maxf(1.0, _player.max_health - 1.0)
				_player.current_health = minf(_player.current_health, _player.max_health)
				_player.health_changed.emit(_player.current_health, _player.max_health)
		"glassSoul":
			_player.boon_outgoing_mult = 2.0
			_player.boon_damage_taken_mult = 2.0
	if _player.has_method("announce_ability"):
		_player.announce_ability(BOONS[id].name, Color(0.95, 0.45, 0.3))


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
	if _player == null or _player.temp_buff_remaining <= 0.0:
		if _spark_label:
			_spark_label.visible = false
		return
	_player.temp_buff_remaining = maxf(_player.temp_buff_remaining - delta, 0.0)
	if _player.temp_buff_remaining <= 0.0:
		_player.temp_speed_mult = 1.0
		_player.temp_fire_mult = 1.0
	_show_spark()


func _physics_process(_delta: float) -> void:
	if _player == null or not owned.has("firePact"):
		return
	if not _player._is_rolling():
		_trail_mark = Vector2.INF
		return
	if _trail_mark != Vector2.INF and _player.global_position.distance_to(_trail_mark) < 14.0:
		return
	_trail_mark = _player.global_position
	var parent := get_tree().current_scene
	if parent == null:
		return
	var patch := preload("res://player/fire_patch.gd").new()
	parent.add_child(patch)
	patch.global_position = _player.global_position
	patch.setup(_player)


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
