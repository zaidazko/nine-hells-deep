extends Node2D

# one rest per shop visit. heals half of whatever hp is missing.

const SHEET := preload("res://assets/S Frisk - Fantasy Interior Tileset/Furniture/All Furniture.png")
const REACH := 42.0

var _player: Node2D
var _prompt: Label


func bind(player: Node2D) -> void:
	_player = player


func _ready() -> void:
	var atlas := AtlasTexture.new()
	atlas.atlas = SHEET
	atlas.region = Rect2(0, 96, 48, 16)
	var sprite := Sprite2D.new()
	sprite.texture = atlas
	sprite.scale = Vector2(2, 2)
	add_child(sprite)
	_prompt = Label.new()
	_prompt.text = "E  rest"
	_prompt.position = Vector2(-28, -28)
	_prompt.add_theme_font_size_override("font_size", 8)
	_prompt.hide()
	add_child(_prompt)


func _process(_delta: float) -> void:
	if _player == null:
		_prompt.hide()
		return
	var close := global_position.distance_to(_player.global_position) <= REACH
	_prompt.visible = close and not RunState.bench_used
	if close and not RunState.bench_used and Input.is_action_just_pressed("interact"):
		rest()


func rest() -> bool:
	if _player == null or RunState.bench_used:
		return false
	var missing: float = float(_player.max_health) - float(_player.current_health)
	if missing <= 0.0:
		RunState.bench_used = true
		_prompt.hide()
		return false
	_player.current_health = minf(float(_player.current_health) + missing * 0.5, float(_player.max_health))
	if _player.has_signal("health_changed"):
		_player.health_changed.emit(_player.current_health, _player.max_health)
	RunState.bench_used = true
	_prompt.text = "rested"
	_prompt.show()
	return true
