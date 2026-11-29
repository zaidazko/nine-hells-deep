extends Control

const DEFAULT_LEVEL_PATH := "res://levels/limbo/limbo.tscn"
const DEFAULT_LEVEL_NAME := "LIMBO"
const TEXT_FADE_TIME := 0.5
const BEAT_HOLD_TIME := 2.8
const SOUL_BASE_Y := 168.0
const STORY_BEATS := [
	{
		"title": "",
		"body": "You lived an ordinary life.\nNeither saint nor monster. Neither famous nor feared.",
	},
	{
		"title": "",
		"body": "Death did not carry you to Heaven.\nIt did not cast you into Hell.",
	},
	{
		"title": "",
		"body": "Between them was purgatory, a realm\nwhere every soul is tried.",
	},
	{
		"title": "",
		"body": "Nine tests will weigh what you were...\nand decide your eternal fate.",
	},
]

static var selected_level_path := DEFAULT_LEVEL_PATH
static var selected_level_name := DEFAULT_LEVEL_NAME

@onready var story: VBoxContainer = $StoryArea/Story
@onready var title_label: Label = $StoryArea/Story/Title
@onready var body_label: Label = $StoryArea/Story/Body
@onready var soul: AnimatedSprite2D = $Soul

var _finishing := false
var _elapsed := 0.0


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	UiFonts.register_themed_root(self)
	_play_story()


func _draw() -> void:
	var view_size := size
	draw_rect(Rect2(Vector2.ZERO, view_size), Color(0.025, 0.02, 0.035))
	draw_rect(Rect2(0, view_size.y * 0.55, view_size.x, view_size.y * 0.45), Color(0.055, 0.047, 0.07))


func _process(delta: float) -> void:
	_elapsed += delta
	soul.position.y = SOUL_BASE_Y + sin(_elapsed * 1.8) * 1.5


func _input(event: InputEvent) -> void:
	if _finishing:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		_finish_cutscene()
		get_viewport().set_input_as_handled()


func _play_story() -> void:
	var beats := STORY_BEATS.duplicate()
	beats.append({
		"title": "NOW ENTERING",
		"body": selected_level_name,
	})
	for beat in beats:
		if _finishing:
			return
		title_label.text = beat.title
		title_label.visible = not title_label.text.is_empty()
		body_label.text = beat.body
		story.modulate.a = 0.0
		var fade_in := create_tween()
		fade_in.tween_property(story, "modulate:a", 1.0, TEXT_FADE_TIME)
		await fade_in.finished
		if _finishing:
			return
		await get_tree().create_timer(BEAT_HOLD_TIME).timeout
		if _finishing:
			return
		var fade_out := create_tween()
		fade_out.tween_property(story, "modulate:a", 0.0, TEXT_FADE_TIME)
		await fade_out.finished
	_finish_cutscene()


func _finish_cutscene() -> void:
	if _finishing:
		return
	_finishing = true
	SceneFader.change_scene(selected_level_path, 0.7)
