extends CanvasLayer

const UNLOCK_MESSAGE_TIME := 3.0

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


func update_progress(kills: int, target: int, alive: int) -> void:
	$WaveCounters.show()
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


func _on_slash_unlocked() -> void:
	$UnlockMessage.show()
	await get_tree().create_timer(UNLOCK_MESSAGE_TIME).timeout
	$UnlockMessage.hide()


func _ready() -> void:
	var player := get_parent()
	player.connect("health_changed", _on_health_changed)
	player.connect("died", _on_player_died)
	player.connect("slash_unlocked", _on_slash_unlocked)
	player.coins_changed.connect(_on_coins_changed)
	_on_coins_changed(player.coins)
	restart_button.pressed.connect(_restart)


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
	var tree := get_tree()
	var error := tree.reload_current_scene()
	if error == OK:
		tree.paused = false
	else:
		push_error("Could not restart the current scene: %s" % error_string(error))
