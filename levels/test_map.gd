extends Node2D

const MAP_PIXEL_SIZE := 3200


func _ready() -> void:
	var leveling:=preload("res://levels/leveling.gd").new()
	add_child(leveling)
	var levelUi := preload("res://ui/level_up_ui.gd").new()
	add_child(levelUi)
	levelUi.bind(leveling)
	leveling.setup($Player)

	var waves := $WaveController
	var hud := $Player/PlayerHUD
	waves.wave_changed.connect(hud.update_wave)
	waves.enemies_changed.connect(hud.update_enemies)
	waves.wave_completed.connect(hud.show_wave_completed)
	waves.wave_completed.connect($Player.on_wave_completed)
	waves.wave_started.connect(hud.hide_wave_message)
	waves.start($Player)

	var camera := get_node_or_null("Player/Camera2D") as Camera2D
	if camera == null:
		return

	camera.enabled = true
	camera.position_smoothing_enabled = false
	camera.limit_enabled = true
	camera.limit_left = 0
	camera.limit_top = 0
	camera.limit_right = MAP_PIXEL_SIZE
	camera.limit_bottom = MAP_PIXEL_SIZE
	camera.make_current()
