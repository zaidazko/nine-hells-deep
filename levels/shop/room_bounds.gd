@tool
extends Node2D

## The room includes its painted walls. Coordinates are relative to its top-left.
const ROOM_SIZE := Vector2(352, 208) # 22 x 13 tiles.
const MASK_EXTENT := 65536.0


func _draw() -> void:
	# Cover artwork outside the room in both the editor and the game.
	draw_rect(Rect2(-MASK_EXTENT, -MASK_EXTENT, MASK_EXTENT, MASK_EXTENT * 2), Color.BLACK)
	draw_rect(Rect2(ROOM_SIZE.x, -MASK_EXTENT, MASK_EXTENT, MASK_EXTENT * 2), Color.BLACK)
	draw_rect(Rect2(0, -MASK_EXTENT, ROOM_SIZE.x, MASK_EXTENT), Color.BLACK)
	draw_rect(Rect2(0, ROOM_SIZE.y, ROOM_SIZE.x, MASK_EXTENT), Color.BLACK)
	if not Engine.is_editor_hint():
		return
	# This guide remains visible when any painting layer is selected.
	for x in range(16, int(ROOM_SIZE.x), 16):
		draw_line(Vector2(x, 0), Vector2(x, ROOM_SIZE.y), Color(1, 1, 1, 0.12))
	for y in range(16, int(ROOM_SIZE.y), 16):
		draw_line(Vector2(0, y), Vector2(ROOM_SIZE.x, y), Color(1, 1, 1, 0.12))
	draw_rect(Rect2(Vector2.ZERO, ROOM_SIZE), Color(1, 0.78, 0.25), false, 2.0)
	draw_string(ThemeDB.fallback_font, Vector2(0, -10),
		"SHOP PAINT AREA - 22 x 13 tiles (walls included)", HORIZONTAL_ALIGNMENT_LEFT,
		-1, 12, Color(1, 0.78, 0.25))
