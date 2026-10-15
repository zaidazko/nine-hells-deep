extends SceneTree

# Builds player/player_frames.tres from the Inanis sheets.
#   Godot --headless --path . --script res://tools/make_player_frames.gd
# Each sheet is 24x24 cells: row 0 faces down, row 2 faces right, row 4 faces up
# (rows 1 and 3 are empty). Facing left is the right row flipped in player.gd.

const OUTPUT_PATH := "res://player/player_frames.tres"
## player.tscn refers to the frames by this uid, so keep it when regenerating.
const OUTPUT_UID := "uid://bqu246pfndvsn"
const CELL := 24
const DIRECTION_ROWS := {"down": 0, "right": 2, "up": 4}

## prefix: [sheet, fps]
const SHEETS := {
	"idle": ["res://assets/sprites/player/inanis_idle.png", 5.0],
	"run": ["res://assets/sprites/player/inanis_run.png", 10.0],
}


func _initialize() -> void:
	var frames := SpriteFrames.new()
	frames.remove_animation("default")
	for prefix: String in SHEETS:
		var texture := load(SHEETS[prefix][0]) as Texture2D
		var frame_count := texture.get_width() / CELL
		for direction: String in DIRECTION_ROWS:
			var animation := "%s_%s" % [prefix, direction]
			frames.add_animation(animation)
			frames.set_animation_speed(animation, SHEETS[prefix][1])
			frames.set_animation_loop(animation, true)
			for i in frame_count:
				var atlas := AtlasTexture.new()
				atlas.atlas = texture
				atlas.region = Rect2(i * CELL, DIRECTION_ROWS[direction] * CELL, CELL, CELL)
				frames.add_frame(animation, atlas)
	var error := ResourceSaver.save(frames, OUTPUT_PATH)
	ResourceSaver.set_uid(OUTPUT_PATH, ResourceUID.text_to_id(OUTPUT_UID))
	print("saved %s (error %d)" % [OUTPUT_PATH, error])
	quit()
