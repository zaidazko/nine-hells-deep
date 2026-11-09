extends SceneTree

# Builds enemies/hellbat_frames.tres from the Hellbat strips.
#   Godot --headless --path . --script res://tools/make_hellbat_frames.gd
# Keep full 100x100 cells for the melee swipe and laser attack animation.
# hellbat.tscn offsets the sprite to align its feet with the body.

const DIR := "res://assets/sprites/enemies/Tiny RPG Character Asset Pack 02 -Full 20 Characters/Characters(100x100 split)/Hellbat/Hellbat/"
const OUTPUT_PATH := "res://enemies/hellbat_frames.tres"
const CELL := 100

## animation name: [sheet suffix, fps, loops]
const ANIMATIONS := {
	"idle": ["Flying", 8.0, true],
	"walk": ["Flying", 10.0, true],
	"attack1": ["Attack01", 12.0, false],
	"attack2": ["Attack02", 12.0, false],
	"hurt": ["Hurt", 12.0, false],
	"death": ["Death", 10.0, false],
}


func _initialize() -> void:
	var frames := SpriteFrames.new()
	frames.remove_animation("default")
	for anim: String in ANIMATIONS:
		var info: Array = ANIMATIONS[anim]
		var texture := load(DIR + "Hellbat_%s.png" % info[0]) as Texture2D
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




