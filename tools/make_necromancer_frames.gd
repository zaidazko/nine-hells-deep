extends SceneTree

# Builds enemies/necromancer_frames.tres from the Pack 01 Necromancer strips.
#   Godot --headless --path . --script res://tools/make_necromancer_frames.gd
# Death sheet is Necromancer_DEATH.png (capital DEATH).

const DIR := "res://assets/sprites/enemies/Tiny RPG Character Asset Pack 01 v2.0 -Full 22 Characters/Characters(100x100 split)/Necromancer/Necromancer/"
const OUTPUT_PATH := "res://enemies/necromancer_frames.tres"
const CELL := 100

## animation name: [sheet suffix, fps, loops]
const ANIMATIONS := {
	"idle": ["Idle", 8.0, true],
	"walk": ["Walk", 10.0, true],
	"attack1": ["Attack01", 12.0, false],
	"attack2": ["Attack02", 12.0, false],
	"summon": ["Summon", 10.0, false],
	"hurt": ["Hurt", 12.0, false],
	"death": ["DEATH", 10.0, false],
}


func _initialize() -> void:
	var frames := SpriteFrames.new()
	frames.remove_animation("default")
	for anim: String in ANIMATIONS:
		var info: Array = ANIMATIONS[anim]
		var texture := load(DIR + "Necromancer_%s.png" % info[0]) as Texture2D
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
