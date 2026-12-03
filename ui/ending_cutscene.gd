extends Control

# the one ending: after the necromancer falls the soul climbs out of hell to heaven

const menuPath:="res://ui/main_menu.tscn"
const fadeTime = 0.5
const holdTime:=2.8
const climbTime := 6.0
const soulTopY=128.0
const necroColor:=Color(0.78, 0.66,1.0)
const heavenText := Color(0.34, 0.2,0.12)
const heavenOutline=Color(1.0, 0.97, 0.9)
# music/ending.* and sfx/voidCrack.* play once the files exist
const endingTrack := "ending"

@onready var story:VBoxContainer=$StoryArea/Story
@onready var titleLabel: Label = $StoryArea/Story/Title
@onready var bodyLabel:Label=$StoryArea/Story/Body
@onready var circleLabel: Label = $CircleName
@onready var soul:AnimatedSprite2D = $Soul
@onready var soulShadow: Sprite2D = $SoulShadow
@onready var heaven:Sprite2D=$Heaven
@onready var eye: AnimatedSprite2D = $Eye

var finishing := false
var elapsed:=0.0
var titleColor: Color


func _ready()->void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	UiFonts.register_themed_root(self)
	titleColor=titleLabel.get_theme_color("font_color")
	music.stop(1.5)
	play()


func _process(delta: float) -> void:
	elapsed += delta
	soul.offset.y = sin(elapsed*1.8)*0.75
	eye.offset.y=sin(elapsed*2.6)*1.0


func _input(event:InputEvent) -> void:
	if finishing:
		return
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and event.pressed:
		finish()
		get_viewport().set_input_as_handled()


func play()->void:
	await beat("NECROMANCER", "Nine trials...\nand you still wouldn't sell.", necroColor)
	if finishing:
		return
	sfx.play("voidCrack")
	await beat("", "The void cracks.\nFar above, a thin line of light.")
	if finishing:
		return
	music.playTrack(endingTrack, 2.0)
	await climb()
	# dark text from here on, the background is bright
	bodyLabel.add_theme_color_override("font_color",heavenText)
	bodyLabel.add_theme_color_override("font_outline_color", heavenOutline)
	await beat("", "Beside you, the eye.\nIt was someone, once. Now it is free.")
	await beat("", "An ordinary soul.\nTried nine times. Found worthy.")
	await beat("YOUR TRIAL IS OVER", "")
	finish()


func beat(title:String, body: String, color:Color = titleColor)->void:
	if finishing:
		return
	titleLabel.text=title
	titleLabel.visible = not title.is_empty()
	titleLabel.add_theme_color_override("font_color", color)
	bodyLabel.text = body
	bodyLabel.visible=not body.is_empty()

	var fadeIn := create_tween()
	fadeIn.tween_property(story, "modulate:a", 1.0, fadeTime)
	await fadeIn.finished
	if finishing:
		return
	await get_tree().create_timer(holdTime).timeout
	if finishing:
		return
	var fadeOut:=create_tween()
	fadeOut.tween_property(story,"modulate:a", 0.0, fadeTime)
	await fadeOut.finished


# soul rises while the circles pass by in reverse and heaven fades in
func climb() -> void:
	if finishing:
		return
	var rise:=create_tween().set_parallel()
	rise.tween_property(soul, "position:y", soulTopY, climbTime).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	rise.tween_property(eye,"position:y", eye.position.y-(soul.position.y-soulTopY), climbTime).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	rise.tween_property(soulShadow,"modulate:a", 0.0, climbTime*0.3)
	rise.tween_property(heaven, "modulate:a", 1.0, climbTime).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	# the ghostly purgatory tint washes out as the soul rises
	rise.tween_property(soul,"modulate", Color.WHITE, climbTime)

	var names:Array = RunState.STAGE_NAMES.duplicate()
	names.reverse()
	var step := climbTime/names.size()
	for circleName in names:
		if finishing:
			return
		circleLabel.text = circleName
		circleLabel.modulate.a=1.0
		var fade := create_tween()
		fade.tween_property(circleLabel, "modulate:a", 0.0, step)
		await fade.finished


func finish() -> void:
	if finishing:
		return
	finishing=true
	SceneFader.change_scene(menuPath, 1.2)
