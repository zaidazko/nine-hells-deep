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
# the necromancer in disguise, sets up the betrayal after treachery
const guideName:="???"
const guideColor := Color(0.78, 0.66, 1.0)
const guideFadeTime=0.8
const guideBeats := [
	"Ah. Another one.",
	"Welcome, little soul.\nI'll be your guide through the trials.",
	"Nine circles. Nine tests.\nBetween each, I keep a little shop.",
	"You'll need this.\nA little eye to watch over you.",
	"It sees what you aim at...\nand bites.",
]
# index of the guide line where the eye drifts over to the soul
const eyeLine := 3
const eyeRestPos:=Vector2(190, 146)
const eyeFlyTime = 1.8

static var selected_level_path := DEFAULT_LEVEL_PATH
static var selected_level_name := DEFAULT_LEVEL_NAME

@onready var story: VBoxContainer = $StoryArea/Story
@onready var title_label: Label = $StoryArea/Story/Title
@onready var body_label: Label = $StoryArea/Story/Body
@onready var soul: AnimatedSprite2D = $Soul
@onready var guide:AnimatedSprite2D = $Guide
@onready var guideShadow: Sprite2D=$GuideShadow
@onready var eye :AnimatedSprite2D = $Eye

var _finishing := false
var _elapsed := 0.0
var titleColor:Color
var guideShown := false


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	UiFonts.register_themed_root(self)
	titleColor = title_label.get_theme_color("font_color")
	_play_story()


func _process(delta: float) -> void:
	_elapsed += delta
	soul.position.y = SOUL_BASE_Y + sin(_elapsed * 1.8) * 1.5
	eye.offset.y = sin(_elapsed*2.6)*1.0


func _input(event: InputEvent) -> void:
	if _finishing:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		_finish_cutscene()
		get_viewport().set_input_as_handled()


func _play_story() -> void:
	var beats := STORY_BEATS.duplicate()
	var lines:Array = guideBeats.duplicate()
	lines.append("Go on, then. %s awaits." % selected_level_name.capitalize())
	for i in lines.size():
		beats.append({"title":guideName, "body":lines[i], "guide": true, "eye": i==eyeLine})
	beats.append({
		"title": "NOW ENTERING",
		"body": selected_level_name,
	})
	for beat in beats:
		if _finishing:
			return
		var isGuide:bool = beat.get("guide", false)
		if isGuide and not guideShown:
			guideShown=true
			var appear := create_tween().set_parallel()
			appear.tween_property(guide, "modulate:a", 1.0, guideFadeTime)
			appear.tween_property(guideShadow,"modulate:a", 0.55, guideFadeTime)
		if beat.get("eye", false):
			handOverEye()
		title_label.add_theme_color_override("font_color", guideColor if isGuide else titleColor)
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


# eye appears at the guide then floats over to settle beside the soul
func handOverEye()->void:
	var fly := create_tween()
	fly.tween_property(eye, "modulate:a", 1.0, 0.5)
	fly.tween_property(eye,"position", eyeRestPos, eyeFlyTime).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	fly.tween_callback(func(): eye.flip_h = false)


func _finish_cutscene() -> void:
	if _finishing:
		return
	_finishing = true
	SceneFader.change_scene(selected_level_path, 0.7)
