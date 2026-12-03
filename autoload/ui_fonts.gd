extends Node

const FONT := preload("res://assets/fonts/hud_candidates/tiny5/Tiny5.ttf")
const PIXEL_FONTS := preload("res://ui/pixel_fonts.gd")


func _ready() -> void:
	get_tree().root.min_size = Vector2i(448, 252)


func size_for(role: String) -> int:
	return 16 if role == "title" else 8


func apply_text_font(control: Control, requested := -1) -> void:
	PIXEL_FONTS.apply(control, FONT, requested)


func register_themed_root(control: Control) -> void:
	PIXEL_FONTS.apply_tree(control, FONT)
