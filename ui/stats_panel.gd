extends CanvasLayer

# Tab character sheet: live stats on the left, owned abilities on the right.

const FONT := preload("res://assets/fonts/press_start_2p/PressStart2P-Regular.ttf")
const LEVELING := preload("res://levels/leveling.gd")
const ICON_DIR := "res://assets/sprites/abilities/icons/"

const PANEL_SIZE := Vector2(404, 210)
const ICON_WELL := 18
const ROW_H := 20
const ACCENT := Color(0.86, 0.22, 0.28)
const PANEL_BG := Color(0.07, 0.06, 0.09, 0.96)
const WELL_BG := Color(0.11, 0.1, 0.14, 1)
const TEXT := Color(0.92, 0.9, 0.88)
const MUTED := Color(0.62, 0.6, 0.66)
const RARITY_COLORS := {
	"common": Color(0.604, 0.604, 0.69),
	"rare": Color(0.373, 0.816, 0.91),
	"epic": Color(0.941, 0.478, 0.141),
	"legendary": Color(1.0, 0.82, 0.28),
}

## Fire Rate uses Yellow2 — the pack has no Orange icons.
const STAT_DEFS := [
	{"id": "damage", "name": "Damage", "icon": "Red13.png"},
	{"id": "fire_rate", "name": "Fire Rate", "icon": "Yellow2.png"},
	{"id": "move_speed", "name": "Move Speed", "icon": "Blue2.png"},
	{"id": "max_health", "name": "Max Health", "icon": "Green2.png"},
	{"id": "xp_gain", "name": "XP Gain", "icon": "Green15.png"},
	{"id": "roll_cooldown", "name": "Roll CD", "icon": "Blue15.png"},
	{"id": "roll_distance", "name": "Roll Dist", "icon": "Blue1.png"},
]

var _leveling: Node
var _player: Node
var _root: Control
var _dim: ColorRect
var _frame: PanelContainer
var _stats_list: VBoxContainer
var _ability_list: VBoxContainer
var _empty_abilities: Label
var _open := false
var _previous_mouse_mode := Input.MOUSE_MODE_HIDDEN
var _stat_value_labels: Dictionary = {}


func _ready() -> void:
	layer = 110
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("stats_panel")
	visible = false
	_build()


func bind(leveling: Node, player: Node) -> void:
	_leveling = leveling
	_player = player


func is_open() -> bool:
	return _open


func close_if_open() -> bool:
	if not _open:
		return false
	_close()
	return true


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("stats_panel"):
		if _open:
			_close()
		elif _can_open():
			_open_panel()
		get_viewport().set_input_as_handled()
		return

	if _open and event.is_action_pressed("ui_cancel"):
		_close()
		get_viewport().set_input_as_handled()


func _can_open() -> bool:
	if _player == null or _leveling == null:
		return false
	if float(_player.get("current_health")) <= 0.0:
		return false
	if _leveling.get("choosing") == true:
		return false
	var pause := get_tree().get_first_node_in_group("pause_menu")
	if pause != null and pause.visible:
		return false
	var hud := _player.get_node_or_null("PlayerHUD")
	if hud != null:
		var death := hud.get_node_or_null("DeathScreen")
		if death != null and death.visible:
			return false
	return true


func _open_panel() -> void:
	_open = true
	_previous_mouse_mode = Input.mouse_mode
	_refresh()
	visible = true
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_dim.modulate.a = 0.0
	_frame.modulate.a = 0.0
	_frame.scale = Vector2(0.96, 0.96)
	var tween := create_tween()
	tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tween.set_parallel(true)
	tween.tween_property(_dim, "modulate:a", 1.0, 0.12)
	tween.tween_property(_frame, "modulate:a", 1.0, 0.14)
	tween.tween_property(_frame, "scale", Vector2.ONE, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _close() -> void:
	if not _open:
		return
	_open = false
	visible = false
	get_tree().paused = false
	Input.mouse_mode = _previous_mouse_mode


func _build() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_root)

	_dim = ColorRect.new()
	_dim.color = Color(0.02, 0.01, 0.03, 0.78)
	_dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.add_child(_dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(center)

	_frame = PanelContainer.new()
	_frame.custom_minimum_size = PANEL_SIZE
	_frame.pivot_offset = PANEL_SIZE * 0.5
	_frame.add_theme_stylebox_override("panel", _panel_style())
	center.add_child(_frame)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 10)
	margin.add_theme_constant_override("margin_right", 10)
	margin.add_theme_constant_override("margin_top", 8)
	margin.add_theme_constant_override("margin_bottom", 8)
	_frame.add_child(margin)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	margin.add_child(column)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 8)
	column.add_child(header)

	var title := _label("CHARACTER", ACCENT, 10)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)

	var hint := _label("TAB / ESC", MUTED, 6)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	header.add_child(hint)

	var rule := ColorRect.new()
	rule.custom_minimum_size = Vector2(0, 1)
	rule.color = Color(ACCENT, 0.55)
	column.add_child(rule)

	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 10)
	column.add_child(body)

	var stats_col := _section("STATS")
	stats_col.custom_minimum_size.x = 178
	body.add_child(stats_col)
	_stats_list = VBoxContainer.new()
	_stats_list.add_theme_constant_override("separation", 2)
	stats_col.add_child(_stats_list)
	for def in STAT_DEFS:
		_stats_list.add_child(_make_stat_row(def))

	var divider := ColorRect.new()
	divider.custom_minimum_size = Vector2(1, 0)
	divider.size_flags_vertical = Control.SIZE_EXPAND_FILL
	divider.color = Color(0.35, 0.2, 0.24, 0.9)
	body.add_child(divider)

	var ability_col := _section("ABILITIES")
	ability_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(ability_col)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	ability_col.add_child(scroll)

	_ability_list = VBoxContainer.new()
	_ability_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_ability_list.add_theme_constant_override("separation", 2)
	scroll.add_child(_ability_list)

	_empty_abilities = _label("NO ABILITIES YET", MUTED, 6)
	_empty_abilities.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_ability_list.add_child(_empty_abilities)


func _section(title_text: String) -> VBoxContainer:
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 4)
	var title := _label(title_text, MUTED, 7)
	col.add_child(title)
	return col


func _panel_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = PANEL_BG
	style.border_color = Color(0.55, 0.18, 0.22, 1)
	style.set_border_width_all(1)
	style.set_corner_radius_all(2)
	style.shadow_color = Color(0, 0, 0, 0.55)
	style.shadow_size = 6
	style.shadow_offset = Vector2(0, 2)
	style.set_content_margin_all(0)
	return style


func _make_stat_row(def: Dictionary) -> Control:
	var row := HBoxContainer.new()
	row.custom_minimum_size.y = ROW_H
	row.add_theme_constant_override("separation", 6)

	row.add_child(_icon_well("%s%s" % [ICON_DIR, def.icon], Color.WHITE))

	var name_label := _label(str(def.name).to_upper(), TEXT, 6)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(name_label)

	var value := _label("-", ACCENT, 6)
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	value.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	value.custom_minimum_size.x = 48
	row.add_child(value)
	_stat_value_labels[def.id] = value
	return row


func _make_ability_row(id: String, level: int) -> Control:
	var data: Dictionary = LEVELING.upgrades.get(id, {})
	var rarity: String = str(data.get("rarity", "common"))
	var accent: Color = RARITY_COLORS.get(rarity, MUTED)

	var row := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.1, 0.09, 0.13, 0.95)
	style.border_color = Color(accent, 0.55)
	style.set_border_width_all(1)
	style.set_corner_radius_all(2)
	style.content_margin_left = 3
	style.content_margin_right = 4
	style.content_margin_top = 2
	style.content_margin_bottom = 2
	row.add_theme_stylebox_override("panel", style)

	var inner := HBoxContainer.new()
	inner.add_theme_constant_override("separation", 6)
	row.add_child(inner)

	var icon_info: Dictionary = LEVELING.icon_for_upgrade(data)
	inner.add_child(_icon_well(str(icon_info.texture), accent.lerp(Color.WHITE, 0.15)))

	var name_label := _label(str(data.get("name", id)).to_upper(), TEXT, 6)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	inner.add_child(name_label)

	var level_label := _label("LV %d" % level, accent, 6)
	level_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	level_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	inner.add_child(level_label)
	return row


func _icon_well(path: String, tint: Color) -> Control:
	var well := PanelContainer.new()
	well.custom_minimum_size = Vector2(ICON_WELL, ICON_WELL)
	var style := StyleBoxFlat.new()
	style.bg_color = WELL_BG
	style.border_color = Color(0.22, 0.2, 0.26, 1)
	style.set_border_width_all(1)
	style.set_corner_radius_all(2)
	well.add_theme_stylebox_override("panel", style)

	var image := TextureRect.new()
	image.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	image.custom_minimum_size = Vector2(ICON_WELL - 4, ICON_WELL - 4)
	image.modulate = tint
	if ResourceLoader.exists(path):
		image.texture = load(path)
	well.add_child(image)
	return well


func _label(text: String, color: Color, size: int) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_override("font", FONT)
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_shadow_color", Color(0.02, 0.01, 0.02, 0.85))
	label.add_theme_constant_override("shadow_offset_x", 1)
	label.add_theme_constant_override("shadow_offset_y", 1)
	return label


func _make_boon_row(id: String) -> Control:
	var data: Dictionary = preload("res://player/boon_state.gd").BOONS.get(id, {})
	var row := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.14, 0.08, 0.08, 0.95)
	style.border_color = Color(1.0, 0.42, 0.36, 0.7)
	style.set_border_width_all(1)
	style.set_corner_radius_all(2)
	style.content_margin_left = 4
	style.content_margin_right = 4
	style.content_margin_top = 2
	style.content_margin_bottom = 2
	row.add_theme_stylebox_override("panel", style)
	var inner := HBoxContainer.new()
	row.add_child(inner)
	var name_label := _label(str(data.get("name", id)).to_upper(), TEXT, 6)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inner.add_child(name_label)
	inner.add_child(_label("CURSE", Color(1.0, 0.42, 0.36), 6))
	return row


func _refresh() -> void:
	if _player == null or _leveling == null:
		return

	_stat_value_labels.damage.text = "x%.2f" % (float(_player.get("damageMultiplier")) * float(_player.get("boon_outgoing_mult")))
	var fire_rate := float(_player.get("fire_rate"))
	if _player.has_method("effective_fire_rate"):
		fire_rate = float(_player.call("effective_fire_rate"))
	_stat_value_labels.fire_rate.text = "%.1f" % fire_rate
	var move := float(_player.get("movement_speed")) * float(_player.get("boon_speed_mult")) * float(_player.get("temp_speed_mult"))
	_stat_value_labels.move_speed.text = str(roundi(move))
	_stat_value_labels.max_health.text = str(roundi(float(_player.get("max_health"))))
	var xp_bonus: float = (float(_leveling.get("xp_multiplier")) - 1.0) * 100.0
	_stat_value_labels.xp_gain.text = "+%d%%" % roundi(xp_bonus)
	_stat_value_labels.roll_cooldown.text = "%.2fs" % float(_player.get("roll_cooldown"))
	_stat_value_labels.roll_distance.text = str(roundi(float(_player.get("roll_speed"))))

	for child in _ability_list.get_children():
		if child != _empty_abilities:
			child.queue_free()

	var owned: Array = []
	var levels: Dictionary = _leveling.upgradeLevels
	for id in LEVELING.upgrades.keys():
		var level: int = int(levels.get(id, 0))
		if level > 0:
			owned.append({"id": id, "level": level})

	var boon_state := _player.get_node_or_null("BoonState")
	var boon_ids: Array = boon_state.owned if boon_state != null else []
	_empty_abilities.visible = owned.is_empty() and boon_ids.is_empty()
	for entry in owned:
		_ability_list.add_child(_make_ability_row(str(entry.id), int(entry.level)))
	for boon_id in boon_ids:
		_ability_list.add_child(_make_boon_row(str(boon_id)))
