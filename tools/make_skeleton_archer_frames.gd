extends SceneTree

# Builds enemies/skeleton_archer_frames.tres from Pack 01 Skeleton Archer strips.
#   Godot --headless --path . --script res://tools/make_skeleton_archer_frames.gd

const DIR := "res://assets/sprites/enemies/Tiny RPG Character Asset Pack 01 v2.0 -Full 22 Characters/Characters(100x100 split)/Skeleton Archer/Skeleton Archer/"
const OUTPUT_PATH := "res://enemies/skeleton_archer_frames.tres"
const CELL := 100
const ANIMATIONS := {
	"idle": ["Idle", 8.0, true],
	"walk": ["Walk", 10.0, true],
	"attack": ["Attack", 12.0, false],
	"hurt": ["Hurt", 12.0, false],
	"death": ["Death", 10.0, false],
}


func _initialize() -> void:
	var frames := SpriteFrames.new()
	frames.remove_animation("default")
	for anim: String in ANIMATIONS:
		var info: Array = ANIMATIONS[anim]
		var texture := load(DIR + "Skeleton Archer_%s.png" % info[0]) as Texture2D
		frames.add_animation(anim)
		frames.set_animation_speed(anim, info[1])
		frames.set_animation_loop(anim, info[2])
		for i in texture.get_width() / CELL:
			var atlas := AtlasTexture.new()
			atlas.atlas = texture
			atlas.region = Rect2(i * CELL, 0, CELL, CELL)
			frames.add_frame(anim, atlas)
	var error := ResourceSaver.save(frames, OUTPUT_PATH)
	print("saved %s (error %d)" % [OUTPUT_PATH, error])
	quit()
