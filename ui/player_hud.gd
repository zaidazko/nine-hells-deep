extends CanvasLayer

const UNLOCK_MESSAGE_TIME := 3.0
const ACTIVATION_BANNER_TIME := 1.2
const LEVELING := preload("res://levels/leveling.gd")
const SLOT_SIZE := 12
const SLOT_ROW_GAP := 2
const SLOT_LABEL_GAP := 3
const SLOT_STACK_LEFT := 4.0
const SLOT_STACK_BOTTOM := 6.0
const TINY_FONT := preload("res://assets/fonts/tiny/tiny_3x5.fnt")
const UI_SHADOWS := preload("res://ui/ui_shadows.gd")
## Red bars occupy the six cells after the outline in the sheet's first row.
const HEALTH_STAGE_RATIOS := [1.0, 0.8, 0.6, 0.5, 0.3, 0.0]
const HEALTH_FRAME_STRIDE := 48.0
## Short yellow bars, from full to empty, in the sheet's sixth row.
const XP_STAGE_RATIOS := [1.0, 0.8, 0.6, 0.4, 0.0]

@onready var health_bar: TextureRect = $HealthBar
@onready var health_label: Label = $HealthLabel
@onready var xp_bar: TextureRect = $XpBar
@onready var level_label: Label = $LevelLabel
@onready var death_screen: ColorRect = $DeathScreen
@onready var retry_level_button: Button = $DeathScreen/Center/Content/RetryLevelButton
@onready var restart_limbo_button: Button = $DeathScreen/Center/Content/RestartLimboButton
@onready var wave_counter: Label = $WaveCounters/WaveCounter
@onready var enemy_counter: Label = $WaveCounters/EnemyCounter
@onready var wave_message: Label = $WaveMessage

var _player: Node
var _lab_mode := false
var _ability_stack: VBoxContainer
var _roll_slot: Control
var _roll_overlay: ColorRect
var _roll_status: Label
var _phantom_slot: Control
var _phantom_overlay: ColorRect
var _phantom_status: Label
var _aegis_slot: Control
var _aegis_overlay: ColorRect
var _aegis_status: Label
var _ash_nova_slot: Control
var _ash_nova_overlay: ColorRect
var _ash_nova_status: Label
var _fireball_slot: Control
var _fireball_overlay: ColorRect
var _fireball_status: Label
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
	_apply_select_font(wave_message)
	wave_message.text = text
	wave_message.show()
	if duration > 0.0:
		get_tree().create_timer(duration).timeout.connect(func() -> void:
			if wave_message.text == text:
				wave_message.hide())


## End-of-round prompt in the player's selected UI font.
func show_advance_prompt(seconds_left: int, portal_prompt: String, leveling_paused: bool = false) -> void:
	_apply_select_font(wave_message)
	var lines := PackedStringArray()
	if not portal_prompt.is_empty():
		lines.append(portal_prompt)
	if seconds_left > 0:
		lines.append("XP timer paused" if leveling_paused else "XP Disappearing in %d" % seconds_left)
	wave_message.text = "\n".join(lines)
	wave_message.visible = not lines.is_empty()


func _apply_select_font(label: Label) -> void:
	var fonts := get_node_or_null("/root/UiFonts")
	if fonts == null or label == null:
		return
	if fonts.has_method("current_font"):
		label.add_theme_font_override("font", fonts.current_font())
	if fonts.has_method("size_for"):
		label.add_theme_font_size_override("font_size", int(fonts.size_for("section")))


func hide_wave_counters() -> void:
	$WaveCounters.hide()


func _on_rare_unlocked() -> void:
	_refresh_rare_slot(true)
	$UnlockMessage.show()
	await get_tree().create_timer(UNLOCK_MESSAGE_TIME).timeout
	$UnlockMessage.hide()


func _ready() -> void:
	preload("res://ui/menu_frame.gd").apply($DeathScreen/Center/Content, Vector2(18, 16))
	for image: TextureRect in [health_bar, xp_bar, $CoinIcon]:
		UI_SHADOWS.add_texture(image)
	for label: Label in [health_label, level_label, $CoinLabel]:
		UI_SHADOWS.apply_text(label)
	_apply_select_font(wave_message)
	var fonts := get_node_or_null("/root/UiFonts")
	if fonts != null and fonts.has_signal("font_changed"):
		fonts.font_changed.connect(func(_font): _apply_select_font(wave_message))
	_player = get_parent()
	_player.connect("health_changed", _on_health_changed)
	_player.connect("died", _on_player_died)
	_player.connect("rare_unlocked", _on_rare_unlocked)
	_player.connect("ability_announced", show_activation_banner)
	_player.coins_changed.connect(_on_coins_changed)
	_on_coins_changed(_player.coins)
	retry_level_button.pressed.connect(_retry_level)
	if RunState.testing_mode:
		restart_limbo_button.text = "Restart from " + RunState.STAGE_NAMES[RunState.TESTING_STAGES[0]].capitalize()
	restart_limbo_button.pressed.connect(_restart_from_limbo)
	_build_activation_banner()
	_build_ability_stack()
	# Bottom-up visual order: rare / fireball / ash / aegis / phantom sit above roll.
	_build_rare_slot()
	_build_fireball_slot()
	_build_ash_nova_slot()
	_build_aegis_slot()
	_build_phantom_slot()
	_build_roll_slot()
	_refresh_roll_slot()
	_refresh_phantom_slot()
	_refresh_aegis_slot()
	_refresh_ash_nova_slot()
	_refresh_fireball_slot()
	_refresh_rare_slot(true)


## Dev lab keeps ability cooldown slots but uses its own HP / death chrome.
func set_lab_mode(enabled: bool) -> void:
	_lab_mode = enabled
	for path in [
		"HealthBar", "HealthLabel", "XpBar", "LevelLabel",
		"CoinIcon", "CoinLabel", "DeathScreen", "WaveCounters",
		"WaveMessage", "UnlockMessage", "Minimap",
	]:
		var node := get_node_or_null(path) as CanvasItem
		if node != null:
			node.visible = not enabled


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
	_refresh_roll_slot()
	_refresh_phantom_slot()
	_refresh_aegis_slot()
	_refresh_ash_nova_slot()
	_refresh_fireball_slot()
	_refresh_rare_slot(false)


func _build_ability_stack() -> void:
	_ability_stack = VBoxContainer.new()
	_ability_stack.name = "AbilityStack"
	_ability_stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ability_stack.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_ability_stack.offset_left = SLOT_STACK_LEFT
	_ability_stack.offset_right = SLOT_STACK_LEFT + 180.0
	# Tall enough for roll + rare + optional passives without collapsing to zero height.
	_ability_stack.offset_top = -(SLOT_STACK_BOTTOM + 6.0 * (SLOT_SIZE + SLOT_ROW_GAP))
	_ability_stack.offset_bottom = -SLOT_STACK_BOTTOM
	_ability_stack.alignment = BoxContainer.ALIGNMENT_END
	_ability_stack.add_theme_constant_override("separation", SLOT_ROW_GAP)
	add_child(_ability_stack)


func _build_roll_slot() -> void:
	_roll_slot = _build_ability_slot("RollAbilitySlot")
	var icon: TextureRect = _roll_slot.get_node("Well/Icon")
	icon.texture = preload("res://assets/sprites/abilities/icons/Blue2.png")
	_roll_overlay = _roll_slot.get_node("Well/CooldownOverlay")
	_roll_status = _roll_slot.get_node("Well/Status")
	_roll_slot.get_node("AbilityName").text = "ROLL"
	_roll_slot.get_node("Key").text = "SPACE"


func _build_phantom_slot() -> void:
	_phantom_slot = _build_ability_slot("PhantomAbilitySlot")
	_phantom_slot.visible = false
	var icon: TextureRect = _phantom_slot.get_node("Well/Icon")
	icon.texture = preload("res://assets/sprites/abilities/icons/Blue2.png")
	icon.modulate = Color(0.7, 0.9, 1.35)
	_phantom_overlay = _phantom_slot.get_node("Well/CooldownOverlay")
	_phantom_status = _phantom_slot.get_node("Well/Status")
	_phantom_slot.get_node("AbilityName").text = "PHANTOM"
	_phantom_slot.get_node("Key").text = "2xSPACE"


func _build_aegis_slot() -> void:
	_aegis_slot = _build_ability_slot("AegisAbilitySlot")
	_aegis_slot.visible = false
	var icon: TextureRect = _aegis_slot.get_node("Well/Icon")
	icon.texture = preload("res://assets/sprites/abilities/icons/Green4.png")
	_aegis_overlay = _aegis_slot.get_node("Well/CooldownOverlay")
	_aegis_status = _aegis_slot.get_node("Well/Status")
	_aegis_slot.get_node("AbilityName").text = "AEGIS"
	_aegis_slot.get_node("Key").text = "PASSIVE"


func _build_ash_nova_slot() -> void:
	_ash_nova_slot = _build_ability_slot("AshNovaAbilitySlot")
	_ash_nova_slot.visible = false
	var icon: TextureRect = _ash_nova_slot.get_node("Well/Icon")
	icon.texture = preload("res://assets/sprites/abilities/icons/Red8.png")
	_ash_nova_overlay = _ash_nova_slot.get_node("Well/CooldownOverlay")
	_ash_nova_status = _ash_nova_slot.get_node("Well/Status")
	_ash_nova_slot.get_node("AbilityName").text = "ASH NOVA"
	_ash_nova_slot.get_node("Key").text = "ON HIT"


func _build_fireball_slot() -> void:
	_fireball_slot = _build_ability_slot("FireballAbilitySlot")
	_fireball_slot.visible = false
	var icon: TextureRect = _fireball_slot.get_node("Well/Icon")
	icon.texture = preload("res://assets/sprites/abilities/icons/Red6.png")
	_fireball_overlay = _fireball_slot.get_node("Well/CooldownOverlay")
	_fireball_status = _fireball_slot.get_node("Well/Status")
	_fireball_slot.get_node("AbilityName").text = "FIREBALL"
	_fireball_slot.get_node("Key").text = "AUTO"


func _build_rare_slot() -> void:
	_rare_slot = _build_ability_slot("RareAbilitySlot")
	_rare_slot.visible = false
	_rare_icon = _rare_slot.get_node("Well/Icon")
	_rare_overlay = _rare_slot.get_node("Well/CooldownOverlay")
	_rare_status = _rare_slot.get_node("Well/Status")
	_rare_name = _rare_slot.get_node("AbilityName")
	_rare_key = _rare_slot.get_node("Key")


func _refresh_roll_slot() -> void:
	_update_cooldown_display(_roll_overlay, _roll_status,
		float(_player.call("get_roll_cooldown_remaining")), float(_player.get("roll_cooldown")))


func _refresh_phantom_slot() -> void:
	if _phantom_slot == null:
		return
	var unlocked := bool(_player.get("phantom_barrage_unlocked"))
	_phantom_slot.visible = unlocked
	if not unlocked:
		return
	var cd_left := float(_player.call("get_phantom_barrage_cooldown_remaining"))
	var cd_total := float(_player.get("PHANTOM_BARRAGE_COOLDOWN"))
	if bool(_player.call("_is_phantom_barraging")):
		_phantom_overlay.size.y = 0.0
		_phantom_status.text = "ON"
		_phantom_status.add_theme_color_override("font_color", Color(0.75, 1.0, 1.0))
		return
	_update_cooldown_display(_phantom_overlay, _phantom_status, cd_left, cd_total)


func _refresh_aegis_slot() -> void:
	if _aegis_slot == null:
		return
	var unlocked := float(_player.get("aegis_regen_time")) > 0.0
	_aegis_slot.visible = unlocked
	if not unlocked:
		return
	if bool(_player.get("aegis_ready")):
		_aegis_overlay.size.y = 0.0
		_aegis_status.text = "ON"
		_aegis_status.add_theme_color_override("font_color", Color(0.65, 1.0, 0.7))
		return
	var cd_left := float(_player.call("get_aegis_regen_remaining"))
	var cd_total := float(_player.get("aegis_regen_time"))
	_update_cooldown_display(_aegis_overlay, _aegis_status, cd_left, cd_total)


func _refresh_ash_nova_slot() -> void:
	if _ash_nova_slot == null:
		return
	var unlocked := float(_player.get("ash_nova_radius")) > 0.0
	_ash_nova_slot.visible = unlocked
	if not unlocked:
		return
	var cd_left := float(_player.call("get_ash_nova_cooldown_remaining"))
	var cd_total := float(_player.get("ASH_NOVA_RECHARGE"))
	if cd_left <= 0.0:
		_ash_nova_overlay.size.y = 0.0
		_ash_nova_status.text = "RDY"
		_ash_nova_status.add_theme_color_override("font_color", Color(1.0, 0.75, 0.45))
		return
	_update_cooldown_display(_ash_nova_overlay, _ash_nova_status, cd_left, cd_total)


func _refresh_fireball_slot() -> void:
	if _fireball_slot == null:
		return
	var interval := float(_player.get("fireball_interval"))
	_fireball_slot.visible = interval > 0.0
	if interval <= 0.0:
		return
	var cd_left := float(_player.call("get_fireball_cooldown_remaining"))
	if cd_left <= 0.0:
		_fireball_overlay.size.y = 0.0
		_fireball_status.text = "RDY"
		_fireball_status.add_theme_color_override("font_color", Color(1.0, 0.7, 0.45))
		return
	_update_cooldown_display(_fireball_overlay, _fireball_status, cd_left, interval)


func _build_ability_slot(slot_name: String) -> Control:
	var slot := HBoxContainer.new()
	slot.name = slot_name
	slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Left-align icon + labels so short rows don't drift into a staircase.
	slot.alignment = BoxContainer.ALIGNMENT_BEGIN
	slot.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	slot.add_theme_constant_override("separation", SLOT_LABEL_GAP)
	slot.custom_minimum_size = Vector2(0, SLOT_SIZE)
	_ability_stack.add_child(slot)

	var well := Panel.new()
	well.name = "Well"
	well.mouse_filter = Control.MOUSE_FILTER_IGNORE
	well.custom_minimum_size = Vector2(SLOT_SIZE, SLOT_SIZE)
	well.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var well_style := StyleBoxFlat.new()
	well_style.bg_color = Color(0.08, 0.07, 0.11, 0.92)
	well_style.border_color = Color(0.373, 0.816, 0.91, 1)
	well_style.set_border_width_all(1)
	well_style.set_corner_radius_all(2)
	well.add_theme_stylebox_override("panel", well_style)
	slot.add_child(well)

	var icon := TextureRect.new()
	icon.name = "Icon"
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icon.position = Vector2(1, 1)
	icon.size = Vector2(SLOT_SIZE - 2, SLOT_SIZE - 2)
	well.add_child(icon)

	var overlay := ColorRect.new()
	overlay.name = "CooldownOverlay"
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.color = Color(0.02, 0.02, 0.05, 0.72)
	overlay.position = Vector2(1, 1)
	overlay.size = Vector2(SLOT_SIZE - 2, 0)
	well.add_child(overlay)

	var status := Label.new()
	status.name = "Status"
	status.mouse_filter = Control.MOUSE_FILTER_IGNORE
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	status.position = Vector2.ZERO
	status.size = Vector2(SLOT_SIZE, SLOT_SIZE)
	status.add_theme_font_override("font", TINY_FONT)
	status.add_theme_font_size_override("font_size", 5)
	status.add_theme_color_override("font_color", Color(0.95, 0.95, 1.0))
	status.add_theme_color_override("font_shadow_color", Color(0.05, 0.02, 0.02, 1))
	well.add_child(status)

	var ability_name := Label.new()
	ability_name.name = "AbilityName"
	ability_name.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ability_name.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	ability_name.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ability_name.add_theme_font_override("font", TINY_FONT)
	ability_name.add_theme_font_size_override("font_size", 6)
	ability_name.add_theme_color_override("font_color", Color(0.9, 0.9, 0.95))
	ability_name.add_theme_color_override("font_shadow_color", Color(0.05, 0.02, 0.02, 1))
	slot.add_child(ability_name)

	var key := Label.new()
	key.name = "Key"
	key.mouse_filter = Control.MOUSE_FILTER_IGNORE
	key.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	key.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	key.add_theme_font_override("font", TINY_FONT)
	key.add_theme_font_size_override("font_size", 6)
	key.add_theme_color_override("font_color", Color(0.373, 0.816, 0.91))
	key.add_theme_color_override("font_shadow_color", Color(0.05, 0.02, 0.02, 1))
	key.text = "RMB"
	slot.add_child(key)

	return slot


func _refresh_rare_slot(force_icon: bool) -> void:
	var rare_id: String = str(_player.get("active_rare_id"))
	if rare_id.is_empty():
		_rare_slot.visible = false
		_shown_rare_id = ""
		return

	_rare_slot.visible = true
	var data: Dictionary = LEVELING.upgrades.get(rare_id, {})
	var is_passive: bool = bool(data.get("passive", false))
	if force_icon or rare_id != _shown_rare_id:
		_shown_rare_id = rare_id
		_apply_rare_icon(rare_id)
		_rare_name.text = str(data.get("name", rare_id)).to_upper()
		_rare_key.text = "PASSIVE" if is_passive else "RMB"

	var shield_left: float = float(_player.call("get_shield_time_remaining"))
	var cd_left: float = float(_player.call("get_rare_cooldown_remaining"))
	var cd_total: float = float(_player.get("rare_cooldown"))

	if shield_left > 0.0 or is_passive:
		_rare_overlay.size.y = 0.0
		_rare_status.text = "ON"
		_rare_status.add_theme_color_override("font_color", Color(0.75, 1.0, 1.0))
		return

	_update_cooldown_display(_rare_overlay, _rare_status, cd_left, cd_total)


func _update_cooldown_display(overlay: ColorRect, status: Label, cd_left: float, cd_total: float) -> void:
	if cd_left > 0.0 and cd_total > 0.0:
		var ratio := clampf(cd_left / cd_total, 0.0, 1.0)
		overlay.size.y = (SLOT_SIZE - 2) * ratio
		overlay.position.y = 1.0 + (SLOT_SIZE - 2) * (1.0 - ratio)
		if cd_left >= 10.0:
			status.text = "%d" % ceili(cd_left)
		else:
			status.text = "%.1f" % cd_left
		status.add_theme_color_override("font_color", Color(0.95, 0.95, 1.0))
	else:
		overlay.size.y = 0.0
		status.text = "RDY"
		status.add_theme_color_override("font_color", Color(0.55, 1.0, 0.65))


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
	var max_i := maxi(roundi(maximum), 1)
	var at_full := current >= maximum - 0.001
	var cur_i := 0
	if at_full:
		cur_i = max_i
	elif current > 0.0:
		# Don't ceil into a fake "full" while HP is still fractional below max.
		cur_i = clampi(ceili(current), 1, max_i - 1)
	var ratio := float(cur_i) / float(max_i)
	var stage := HEALTH_STAGE_RATIOS.size() - 1
	for i in HEALTH_STAGE_RATIOS.size():
		if ratio >= HEALTH_STAGE_RATIOS[i]:
			stage = i
			break
	var atlas := health_bar.texture as AtlasTexture
	# Rect2 is a value type — assign the whole region or the atlas never updates.
	var region := atlas.region
	region.position.x = 51.0 + stage * HEALTH_FRAME_STRIDE
	atlas.region = region
	# The sheet has no empty red-bar frame; don't show health after death.
	health_bar.visible = current > 0.0
	health_label.text = "%d/%d" % [cur_i, max_i]


func _on_coins_changed(total: int) -> void:
	$CoinLabel.text = "COINS %d" % total


func update_xp(current: int, needed: int, level: int) -> void:
	var ratio := clampf(float(current) / maxf(float(needed), 1.0), 0.0, 1.0)
	var stage := 5 # Empty frame at zero XP, including after leveling up.
	if ratio > 0.0:
		for i in XP_STAGE_RATIOS.size():
			if ratio >= XP_STAGE_RATIOS[i]:
				stage = i
				break
	var atlas := xp_bar.texture as AtlasTexture
	var region := atlas.region
	region.position.x = 55.0 + stage * 48.0
	atlas.region = region
	level_label.text = "LV %d" % level


func _on_player_died() -> void:
	if _lab_mode:
		return
	death_screen.show()
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	retry_level_button.disabled = not RunState.has_stage_entry
	retry_level_button.grab_focus()


func _retry_level() -> void:
	_retry_level_scene.call_deferred()


func _restart_from_limbo() -> void:
	_restart_limbo_scene.call_deferred()


func _retry_level_scene() -> void:
	var tree := get_tree()
	if not RunState.prepare_retry_stage():
		# No checkpoint — fall back to a clean attempt of this circle.
		RunState.begin_run(RunState.stage_index)
	var error := tree.reload_current_scene()
	if error == OK:
		tree.paused = false
	else:
		push_error("Could not retry the current stage: %s" % error_string(error))


func _restart_limbo_scene() -> void:
	var tree := get_tree()
	RunState.begin_run()
	var error := tree.change_scene_to_file(RunState.current_stage_path())
	if error == OK:
		tree.paused = false
	else:
		push_error("Could not restart from Limbo: %s" % error_string(error))
