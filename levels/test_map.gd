extends Node2D

signal level_cleared

const PAUSE_MENU_SCENE := preload("res://ui/pause_menu.tscn")
const NEXT_LEVEL_DELAY := 10.0

## Size of the map in pixels; the camera stops at these edges.
@export var map_pixel_width: int = 3200
@export var map_pixel_height: int = 3200
## Pixel rect of the boss arena north of the gate. Empty on maps without one.
@export var arena_rect := Rect2()
## Authored combat area; retained for map generators.
@export var wave_rect := Rect2()

@onready var _hud := $Player/PlayerHUD
@onready var _camera := get_node_or_null("Player/Camera2D") as Camera2D

var _leveling: Node
var _transitioning := false


func _ready() -> void:
	music.playTrack("waves", 1.0)
	add_child(PAUSE_MENU_SCENE.instantiate())
	# Lets colors brighter than white (lava highlights, bullets, embers) feed the glow.
	get_viewport().use_hdr_2d = true
	_leveling = preload("res://levels/leveling.gd").new()
	add_child(_leveling)
	var levelUi := preload("res://ui/level_up_ui.gd").new()
	add_child(levelUi)
	levelUi.bind(_leveling)
	_leveling.xpChanged.connect(_hud.update_xp)
	_leveling.setup($Player)
	if RunState.has_pending_restore:
		RunState.restore(_leveling, $Player)

	var progression := $WaveController
	progression.progress_changed.connect(_hud.update_progress)
	progression.level_completed.connect(_on_level_completed)
	# Defer until camera limits and the physics map are ready.
	progression.start.call_deferred($Player)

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


func _on_level_completed() -> void:
	_hud.show_message("LEVEL CLEARED - GATHER XP")
	level_cleared.emit()
	_begin_next_stage_transition()


func _begin_next_stage_transition() -> void:
	if _transitioning:
		return
	var next_path := RunState.next_stage_path()
	if next_path.is_empty():
		return
	_transitioning = true
	# Grace window to vacuum XP / level up; timer keeps ticking even if a level-up pauses the tree.
	await get_tree().create_timer(NEXT_LEVEL_DELAY, true).timeout
	if not is_inside_tree():
		return
	# Never tear down the scene while the level-up UI still owns tree.paused.
	while is_inside_tree() and _leveling != null and (_leveling.choosing or _leveling.pendingLevelUps > 0):
		await get_tree().process_frame
	if not is_inside_tree():
		return
	if get_tree().paused:
		get_tree().paused = false
	RunState.capture(_leveling, $Player)
	RunState.advance_and_get_next_path()
	await SceneFader.change_scene(next_path)
