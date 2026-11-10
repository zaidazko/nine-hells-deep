extends CanvasLayer

const UNLOCK_MESSAGE_TIME := 3.0
const ACTIVATION_BANNER_TIME := 1.2
const LEVELING := preload("res://levels/leveling.gd")
const SLOT_SIZE := 36
const TINY_FONT := preload("res://assets/fonts/tiny/tiny_3x5.fnt")

@onready var health_bar: Panel = $HealthBar
@onready var health_fill: ColorRect = $HealthBar/Fill
@onready var health_label: Label = $HealthLabel
@onready var xp_bar: Panel = $XpBar
@onready var xp_fill: ColorRect = $XpBar/Fill
@onready var level_label: Label = $LevelLabel
@onready var death_screen: ColorRect = $DeathScreen
@onready var restart_button: Button = $DeathScreen/Center/Content/RestartButton
@onready var wave_counter: Label = $WaveCounters/WaveCounter
@onready var enemy_counter: Label = $WaveCounters/EnemyCounter
@onready var wave_message: Label = $WaveMessage

var _player: Node
var _rare_slot: Control
var _rare_icon: TextureRect
var _rare_overlay: ColorRect
var _rare_status: Label
var _rare_name: Label
var _rare_key: Label
var _shown_rare_id := ""
var _activation_label: Label
var _activation_token := 0


func update_progress(kills: int, target: int, alive: int, remaining_time: float = -1.0) -> void:
	$WaveCounters.show()
	if remaining_time >= 0.0:
		var total_seconds := int(ceil(remaining_time))
		var minutes := total_seconds / 60
		var seconds := total_seconds % 60
		wave_counter.text = "TIME %d:%02d" % [minutes, seconds]
		enemy_counter.text = "KILLS %d  ALIVE: %d" % [kills, alive]
	else:
		wave_counter.text = "KILLS %d/%d" % [kills, target]
		enemy_counter.text = "ALIVE: %d" % alive


func hide_wave_message() -> void:
	wave_message.hide()
	$UnlockMessage.hide()


## Shows a center-screen banner; it stays up when duration is 0.
func show_message(text: String, duration: float = 0.0) -> void:
	wave_message.text = text
	wave_message.show()
	if duration > 0.0:
		get_tree().create_timer(duration).timeout.connect(func() -> void:
			if wave_message.text == text:
				wave_message.hide())


func hide_wave_counters() -> void:
	$WaveCounters.hide()


func _on_rare_unlocked() -> void:
	_refresh_rare_slot(true)
	$UnlockMessage.show()
	await get_tree().create_timer(UNLOCK_MESSAGE_TIME).timeout
	$UnlockMessage.hide()


func _ready() -> void:
	_player = get_parent()
	_player.connect("health_changed", _on_health_changed)
	_player.connect("died", _on_player_died)
	_player.connect("rare_unlocked", _on_rare_unlocked)
	_player.connect("ability_announced", show_activation_banner)
	_player.coins_changed.connect(_on_coins_changed)
	_on_coins_changed(_player.coins)
	restart_button.pressed.connect(_restart)
	_build_activation_banner()
	_build_rare_slot()
	_refresh_rare_slot(true)


func _build_activation_banner() -> void:
	# Own layer so banners stay visible above the level-up menu.
	var layer := CanvasLayer.new()
	layer.layer = 130
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(layer)
	_activation_label = Label.new()
	_activation_label.visible = false
	_activation_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Sit in the lower third so the banner does not cover the player.
	_activation_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_activation_label.offset_top = 148.0
	_activation_label.offset_bottom = -24.0
	_activation_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_activation_label.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	_activation_label.add_theme_font_override("font", TINY_FONT)
	_activation_label.add_theme_font_size_override("font_size", 6)
	_activation_label.add_theme_color_override("font_shadow_color", Color(0.05, 0.02, 0.02, 1))
	_activation_label.add_theme_constant_override("shadow_offset_x", 1)
	_activation_label.add_theme_constant_override("shadow_offset_y", 1)
	layer.add_child(_activation_label)


func show_activation_banner(text: String, color: Color, duration: float = ACTIVATION_BANNER_TIME) -> void:
	if _activation_label == null:
		return
	_activation_token += 1
	var token := _activation_token
	_activation_label.text = text.to_upper()
	_activation_label.add_theme_color_override("font_color", color)
	_activation_label.modulate = Color(1, 1, 1, 1)
	_activation_label.visible = true
	var tween := create_tween()
	tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tween.tween_interval(duration * 0.65)
	tween.tween_property(_activation_label, "modulate:a", 0.0, duration * 0.35)
	tween.tween_callback(func() -> void:
		if token == _activation_token:
			_activation_label.visible = false
			_activation_label.modulate.a = 1.0
	)


func _process(_delta: float) -> void:
	if _player == null:
		return
	_refresh_rare_slot(false)


func _build_rare_slot() -> void:
	_rare_slot = Control.new()
	_rare_slot.name = "RareAbilitySlot"
	_rare_slot.visible = false
	_rare_slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rare_slot.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_rare_slot.offset_left = 8.0
	_rare_slot.offset_top = -52.0
	_rare_slot.offset_right = 8.0 + SLOT_SIZE + 70.0
	_rare_slot.offset_bottom = -8.0
	add_child(_rare_slot)

	var well := Panel.new()
	well.mouse_filter = Control.MOUSE_FILTER_IGNORE
	well.position = Vector2.ZERO
	well.size = Vector2(SLOT_SIZE, SLOT_SIZE)
	var well_style := StyleBoxFlat.new()
	well_style.bg_color = Color(0.08, 0.07, 0.11, 0.92)
	well_style.border_color = Color(0.373, 0.816, 0.91, 1)
	well_style.set_border_width_all(1)
	well_style.set_corner_radius_all(2)
	well.add_theme_stylebox_override("panel", well_style)
	_rare_slot.add_child(well)

	_rare_icon = TextureRect.new()
	_rare_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rare_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_rare_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_rare_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_rare_icon.position = Vector2(2, 2)
	_rare_icon.size = Vector2(SLOT_SIZE - 4, SLOT_SIZE - 4)
	well.add_child(_rare_icon)

	_rare_overlay = ColorRect.new()
	_rare_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rare_overlay.color = Color(0.02, 0.02, 0.05, 0.72)
	_rare_overlay.position = Vector2(1, 1)
	_rare_overlay.size = Vector2(SLOT_SIZE - 2, 0)
	well.add_child(_rare_overlay)

	_rare_status = Label.new()
	_rare_status.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rare_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_rare_status.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_rare_status.position = Vector2(0, 0)
	_rare_status.size = Vector2(SLOT_SIZE, SLOT_SIZE)
	_rare_status.add_theme_font_override("font", TINY_FONT)
	_rare_status.add_theme_font_size_override("font_size", 6)
	_rare_status.add_theme_color_override("font_color", Color(0.95, 0.95, 1.0))
	_rare_status.add_theme_color_override("font_shadow_color", Color(0.05, 0.02, 0.02, 1))
	well.add_child(_rare_status)

	_rare_name = Label.new()
	_rare_name.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rare_name.position = Vector2(SLOT_SIZE + 4, 4)
	_rare_name.size = Vector2(64, 12)
	_rare_name.add_theme_font_override("font", TINY_FONT)
	_rare_name.add_theme_font_size_override("font_size", 6)
	_rare_name.add_theme_color_override("font_color", Color(0.9, 0.9, 0.95))
	_rare_name.add_theme_color_override("font_shadow_color", Color(0.05, 0.02, 0.02, 1))
	_rare_slot.add_child(_rare_name)

	_rare_key = Label.new()
	_rare_key.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rare_key.position = Vector2(SLOT_SIZE + 4, 18)
	_rare_key.size = Vector2(64, 12)
	_rare_key.add_theme_font_override("font", TINY_FONT)
	_rare_key.add_theme_font_size_override("font_size", 6)
	_rare_key.add_theme_color_override("font_color", Color(0.373, 0.816, 0.91))
	_rare_key.add_theme_color_override("font_shadow_color", Color(0.05, 0.02, 0.02, 1))
	_rare_key.text = "RMB"
	_rare_slot.add_child(_rare_key)


func _refresh_rare_slot(force_icon: bool) -> void:
	var rare_id: String = str(_player.get("active_rare_id"))
	if rare_id.is_empty():
		_rare_slot.visible = false
		_shown_rare_id = ""
		return

	_rare_slot.visible = true
	if force_icon or rare_id != _shown_rare_id:
		_shown_rare_id = rare_id
		_apply_rare_icon(rare_id)
		var data: Dictionary = LEVELING.upgrades.get(rare_id, {})
		_rare_name.text = str(data.get("name", rare_id)).to_upper()
		_rare_key.text = "RMB"

	var shield_left: float = float(_player.call("get_shield_time_remaining"))
	var cd_left: float = float(_player.call("get_rare_cooldown_remaining"))
	var cd_total: float = float(_player.get("rare_cooldown"))

	if shield_left > 0.0:
		_rare_overlay.size.y = 0.0
		_rare_status.text = "ON"
		_rare_status.add_theme_color_override("font_color", Color(0.75, 1.0, 1.0))
		return

	if cd_left > 0.0 and cd_total > 0.0:
		var ratio := clampf(cd_left / cd_total, 0.0, 1.0)
		_rare_overlay.size.y = (SLOT_SIZE - 2) * ratio
		_rare_overlay.position.y = 1.0 + (SLOT_SIZE - 2) * (1.0 - ratio)
		if cd_left >= 10.0:
			_rare_status.text = "%d" % ceili(cd_left)
		else:
			_rare_status.text = "%.1f" % cd_left
		_rare_status.add_theme_color_override("font_color", Color(0.95, 0.95, 1.0))
	else:
		_rare_overlay.size.y = 0.0
		_rare_status.text = "RDY"
		_rare_status.add_theme_color_override("font_color", Color(0.55, 1.0, 0.65))


func _apply_rare_icon(rare_id: String) -> void:
	var data: Dictionary = LEVELING.upgrades.get(rare_id, {})
	if data.is_empty():
		_rare_icon.texture = null
		return
	var icon: Dictionary = LEVELING.icon_for_upgrade(data)
	var texture: Texture2D = load(icon.texture)
	_rare_icon.texture = texture
	_rare_icon.modulate = Color.WHITE


func _on_health_changed(current: float, maximum: float) -> void:
	_set_fill(health_bar, health_fill, current / maxf(maximum, 1.0))
	health_label.text = "%d/%d" % [ceili(current), roundi(maximum)]


func _on_coins_changed(total: int) -> void:
	$CoinLabel.text = "COINS %d" % total


func update_xp(current: int, needed: int, level: int) -> void:
	_set_fill(xp_bar, xp_fill, float(current) / maxf(float(needed), 1.0))
	level_label.text = "LV %d" % level


# Fills sit 1px inside the bar so the gray border stays visible.
func _set_fill(bar: Control, fill: ColorRect, ratio: float) -> void:
	var inner_width := bar.size.x - 2.0
	fill.size.x = roundf(inner_width * clampf(ratio, 0.0, 1.0))
	fill.visible = fill.size.x > 0.0


func _on_player_died() -> void:
	death_screen.show()
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	restart_button.grab_focus()


func _restart() -> void:
	# Scene replacement must happen after the button's input callback finishes.
	_restart_scene.call_deferred()


func _restart_scene() -> void:
	var path := RunState.death_restart_path()
	var tree := get_tree()
	tree.paused = false
	if path.is_empty():
		var error := tree.reload_current_scene()
		if error != OK:
			push_error("Could not restart the current scene: %s" % error_string(error))
		return
	tree.change_scene_to_file(path)
