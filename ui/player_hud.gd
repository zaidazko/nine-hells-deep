extends CanvasLayer

const HEALTH_TEXTURES: Array[Texture2D] = [
	preload("res://assets/sprites/heart sprites/health1-5.png"),
	preload("res://assets/sprites/heart sprites/health2-5.png"),
	preload("res://assets/sprites/heart sprites/health3-5.png"),
	preload("res://assets/sprites/heart sprites/health4-5.png"),
	preload("res://assets/sprites/heart sprites/health5-5.png"),
]

@onready var health_sprite: TextureRect = $HealthSprite
@onready var death_screen: ColorRect = $DeathScreen
@onready var restart_button: Button = $DeathScreen/Center/Content/RestartButton
@onready var wave_counter: Label = $WaveCounters/WaveCounter
@onready var enemy_counter: Label = $WaveCounters/EnemyCounter
@onready var wave_message: Label = $WaveMessage


func update_wave(current: int, total: int) -> void:
	$WaveCounters.show()
	wave_counter.text = "WAVE %d/%d" % [current, total]


func update_enemies(remaining: int) -> void:
	enemy_counter.text = "ENEMIES LEFT: %d" % remaining


func show_wave_completed(wave: int) -> void:
	wave_message.text = "wave %d completed!" % wave
	wave_message.show()


func hide_wave_message() -> void:
	wave_message.hide()
	$UnlockMessage.hide()


func _on_slash_unlocked() -> void:
	$UnlockMessage.show()
	$SlashHint.show()


func _ready() -> void:
	var player := get_parent()
	player.connect("health_changed", _on_health_changed)
	player.connect("died", _on_player_died)
	player.connect("slash_unlocked", _on_slash_unlocked)
	restart_button.pressed.connect(_restart)


func _on_health_changed(current: float, _maximum: float) -> void:
	var health_points := clampi(ceili(current), 0, HEALTH_TEXTURES.size())
	health_sprite.visible = health_points > 0
	if health_points > 0:
		health_sprite.texture = HEALTH_TEXTURES[health_points - 1]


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
