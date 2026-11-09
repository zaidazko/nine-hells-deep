extends Node2D

const BOSS_SCENE := preload("res://enemies/black_knight.tscn")
const BOSS_BAR_SCENE := preload("res://ui/boss_bar.tscn")
const PAUSE_MENU_SCENE := preload("res://ui/pause_menu.tscn")
## Pause between the last wave's "completed" banner and the gate opening.
const GATE_OPEN_DELAY := 1.5

## Size of the map in pixels; the camera stops at these edges.
@export var map_pixel_width: int = 3200
@export var map_pixel_height: int = 3200
## Pixel rect of the boss arena north of the gate. Empty on maps without one.
@export var arena_rect := Rect2()
## Pixel rect of the area the waves are fought in.
@export var wave_rect := Rect2()
## During the boss fight the camera leans this fraction of the way from the player toward the boss.
@export var boss_camera_lean: float = 0.5
## Furthest the camera leans, so the player always stays well inside the screen.
@export var boss_camera_max_lean := Vector2(110, 50)
## Higher catches up to the target lean faster.
@export var boss_camera_follow_speed: float = 4.0

var _boss_started := false
var _boss: Node2D
var _camera_lean := Vector2.ZERO
@onready var _hud := $Player/PlayerHUD
@onready var _camera := get_node_or_null("Player/Camera2D") as Camera2D


func _ready() -> void:
	music.playTrack("waves", 1.0)
	add_child(PAUSE_MENU_SCENE.instantiate())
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

	_add_map_bounds()
	_hud.get_node("Minimap").setup(self, $Player, Rect2(0, 0, map_pixel_width, map_pixel_height))

	if _camera == null:
		return

	_camera.enabled = true
	_camera.position_smoothing_enabled = false
	_camera.limit_enabled = true
	_camera.limit_left = 0
	_camera.limit_top = 0
	_camera.limit_right = map_pixel_width
	_camera.limit_bottom = map_pixel_height
	_camera.make_current()


## Invisible walls on the World physics layer so bodies can't walk off the tilemap.
func _add_map_bounds() -> void:
	if map_pixel_width <= 0 or map_pixel_height <= 0:
		return
	if get_node_or_null("MapBounds") != null:
		return

	var bounds := StaticBody2D.new()
	bounds.name = "MapBounds"
	bounds.collision_layer = 1
	bounds.collision_mask = 0
	add_child(bounds)

	const THICKNESS := 64.0
	var w := float(map_pixel_width)
	var h := float(map_pixel_height)
	_add_bound_rect(bounds, Rect2(-THICKNESS, -THICKNESS, w + THICKNESS * 2.0, THICKNESS))
	_add_bound_rect(bounds, Rect2(-THICKNESS, h, w + THICKNESS * 2.0, THICKNESS))
	_add_bound_rect(bounds, Rect2(-THICKNESS, 0.0, THICKNESS, h))
	_add_bound_rect(bounds, Rect2(w, 0.0, THICKNESS, h))


func _add_bound_rect(parent: StaticBody2D, rect: Rect2) -> void:
	var shape := CollisionShape2D.new()
	var box := RectangleShape2D.new()
	box.size = rect.size
	shape.shape = box
	shape.position = rect.get_center()
	parent.add_child(shape)


# Leaning instead of zooming out keeps every sprite pixel-perfect; at fractional zoom
# the 448x252 viewport drops rows of pixels and sprites wobble as they move.
func _physics_process(delta: float) -> void:
	if _camera == null or (_boss == null and _camera_lean.is_zero_approx()):
		return
	var target := Vector2.ZERO
	if is_instance_valid(_boss) and _boss.is_in_group("enemies"):
		target = (_boss.global_position - $Player.global_position) * boss_camera_lean
		target = target.clamp(-boss_camera_max_lean, boss_camera_max_lean)
	_camera_lean = _camera_lean.lerp(target, 1.0 - exp(-boss_camera_follow_speed * delta))
	if _camera_lean.length() < 0.5 and target.is_zero_approx():
		_camera_lean = Vector2.ZERO
		_boss = null
	# Whole pixels only, so the player doesn't shimmer against the camera.
	_camera.position = _camera_lean.round()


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
	music.playTrack("boss", 1.5)
	gate.close()
	_hud.hide_wave_counters()
	_hud.hide_wave_message()

	var boss := BOSS_SCENE.instantiate()
	var spawn := get_node_or_null("BossSpawn") as Node2D
	boss.position = spawn.position if spawn != null else arena_rect.get_center()
	add_child(boss)
	_boss = boss
	var bar := BOSS_BAR_SCENE.instantiate()
	add_child(bar)
	bar.show_for(boss)
	boss.died.connect(_on_boss_died)


func _on_boss_died() -> void:
	music.stop(2.0)
	_hud.show_message("WRATH CONQUERED")
