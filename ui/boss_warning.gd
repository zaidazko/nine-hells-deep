extends CanvasLayer

## Full-screen red alarm + "BOSS INCOMING" before every boss fight.

const WARNING_PATH := "res://assets/audio/sfx/bossWarning.mp3"
const FONT_PATH := "res://assets/fonts/press_start_2p/PressStart2P-Regular.ttf"
## Quiet freeze before the alarm starts.
const FREEZE_BEAT := 1.75
## How long the red flash + banner + warning SFX stay up.
const ALARM_DURATION := 3.25
const FLASH_INTERVAL := 0.16

var _flash: ColorRect
var _label: Label
var _audio: AudioStreamPlayer
var _flash_on := false


func _ready() -> void:
	layer = 120
	process_mode = Node.PROCESS_MODE_ALWAYS


## Freeze the player, hold, then run the alarm. Leaves the player frozen for the caller.
func play(player: CharacterBody2D = null) -> void:
	if is_instance_valid(player):
		_set_player_frozen(player, true)
	await get_tree().create_timer(FREEZE_BEAT).timeout
	if not is_inside_tree():
		return
	_build_overlay()
	_start_audio()
	var elapsed := 0.0
	while elapsed < ALARM_DURATION and is_inside_tree():
		_flash_on = not _flash_on
		_apply_flash()
		await get_tree().create_timer(FLASH_INTERVAL).timeout
		elapsed += FLASH_INTERVAL
	_teardown()


func _build_overlay() -> void:
	_flash = ColorRect.new()
	_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flash.color = Color(0.75, 0.02, 0.02, 0.55)
	add_child(_flash)

	_label = Label.new()
	_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_label.text = "BOSS INCOMING"
	var font := load(FONT_PATH) as Font
	if font != null:
		_label.add_theme_font_override("font", font)
	_label.add_theme_font_size_override("font_size", 22)
	_label.add_theme_color_override("font_color", Color(1.0, 0.92, 0.82, 1.0))
	_label.add_theme_color_override("font_shadow_color", Color(0.35, 0.0, 0.0, 1.0))
	_label.add_theme_constant_override("shadow_offset_x", 2)
	_label.add_theme_constant_override("shadow_offset_y", 2)
	add_child(_label)
	_apply_flash()


func _apply_flash() -> void:
	if is_instance_valid(_flash):
		_flash.color = Color(0.85, 0.0, 0.0, 0.62) if _flash_on else Color(0.35, 0.0, 0.0, 0.28)
	if is_instance_valid(_label):
		_label.modulate = Color(1, 1, 1, 1) if _flash_on else Color(1, 1, 1, 0.15)


func _start_audio() -> void:
	var stream := load(WARNING_PATH) as AudioStream
	if stream == null:
		push_warning("boss_warning: missing %s" % WARNING_PATH)
		return
	_audio = AudioStreamPlayer.new()
	_audio.stream = stream
	_audio.bus = &"sfx"
	_audio.volume_db = 0.0
	_audio.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_audio)
	_audio.play()


func _teardown() -> void:
	if is_instance_valid(_audio):
		_audio.stop()
		_audio.queue_free()
		_audio = null
	if is_instance_valid(_flash):
		_flash.queue_free()
		_flash = null
	if is_instance_valid(_label):
		_label.queue_free()
		_label = null


func _set_player_frozen(player: CharacterBody2D, frozen: bool) -> void:
	if player.has_method("set_cinematic_frozen"):
		player.call("set_cinematic_frozen", frozen)
		return
	player.set_physics_process(not frozen)
	player.set_process(not frozen)
	player.set_process_unhandled_input(not frozen)
	if frozen:
		player.velocity = Vector2.ZERO


func _exit_tree() -> void:
	_teardown()
