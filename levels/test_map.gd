extends Node2D

const BOSS_SCENE := preload("res://enemies/black_knight.tscn")
const BOSS_BAR_SCENE := preload("res://ui/boss_bar.tscn")
## Pause between the last wave's "completed" banner and the gate opening.
const GATE_OPEN_DELAY := 1.5

## Size of the map in pixels; the camera stops at these edges.
@export var map_pixel_width: int = 3200
@export var map_pixel_height: int = 3200
## Pixel rect of the boss arena north of the gate. Empty on maps without one.
@export var arena_rect := Rect2()
## Pixel rect of the area the waves are fought in.
@export var wave_rect := Rect2()

var _boss_started := false
@onready var _hud := $Player/PlayerHUD


func _ready() -> void:
	# Lets colors brighter than white (lava highlights, bullets, embers) feed the glow.
	get_viewport().use_hdr_2d = true
	var leveling:=preload("res://levels/leveling.gd").new()
	add_child(leveling)
	var levelUi := preload("res://ui/level_up_ui.gd").new()
	add_child(levelUi)
	levelUi.bind(leveling)
	leveling.xpChanged.connect(_hud.update_xp)
	leveling.setup($Player)

	var waves := $WaveController
	waves.wave_changed.connect(_hud.update_wave)
	waves.enemies_changed.connect(_hud.update_enemies)
	waves.wave_completed.connect(_hud.show_wave_completed)
	waves.wave_started.connect(_hud.hide_wave_message)
	waves.all_waves_completed.connect(_on_all_waves_completed)
	waves.start($Player)

	var trigger := get_node_or_null("BossTrigger") as Area2D
	if trigger != null:
		trigger.area_entered.connect(_on_boss_trigger_entered)

	var camera := get_node_or_null("Player/Camera2D") as Camera2D
	if camera == null:
		return

	camera.enabled = true
	camera.position_smoothing_enabled = false
	camera.limit_enabled = true
	camera.limit_left = 0
	camera.limit_top = 0
	camera.limit_right = map_pixel_width
	camera.limit_bottom = map_pixel_height
	camera.make_current()


func _on_all_waves_completed() -> void:
	var gate := get_node_or_null("BossGate")
	if gate == null:
		return
	await get_tree().create_timer(GATE_OPEN_DELAY).timeout
	gate.open()
	_hud.show_message("THE GATE IS OPEN", 3.0)


func _on_boss_trigger_entered(area: Area2D) -> void:
	var gate := get_node_or_null("BossGate")
	if _boss_started or area.get_parent() != $Player or gate == null or not gate.is_open:
		return
	_boss_started = true
	# Physics state can't change while the trigger's overlap signal is being flushed.
	_start_boss_fight.call_deferred(gate)


func _start_boss_fight(gate: Node) -> void:
	gate.close()
	_hud.hide_wave_counters()
	_hud.hide_wave_message()

	var boss := BOSS_SCENE.instantiate()
	var spawn := get_node_or_null("BossSpawn") as Node2D
	boss.position = spawn.position if spawn != null else arena_rect.get_center()
	add_child(boss)
	var bar := BOSS_BAR_SCENE.instantiate()
	add_child(bar)
	bar.show_for(boss)
	boss.died.connect(_on_boss_died)


func _on_boss_died() -> void:
	_hud.show_message("WRATH CONQUERED")
