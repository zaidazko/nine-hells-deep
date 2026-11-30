extends SceneTree

const DIR := "res://assets/sprites/enemies/Tiny RPG Character Asset Pack 02 -Full 20 Characters/Characters(100x100 split)/Black Knight_B/Black Knight_B/"
const ANIMATIONS := {
	"idle": ["Idle", 8.0, true],
	"walk": ["Walk", 8.0, true],
	"earth": ["Attack01", 10.0, false],
	"fire": ["Attack03", 10.0, false],
	"laser": ["Attack02", 10.0, false],
	"death": ["Death", 10.0, false],
}


func _initialize() -> void:
	var frames := SpriteFrames.new()
	frames.remove_animation("default")
	for animation: String in ANIMATIONS:
		var info: Array = ANIMATIONS[animation]
		var texture := load(DIR + "Black Knight_B_%s.png" % info[0]) as Texture2D
		frames.add_animation(animation)
		frames.set_animation_speed(animation, info[1])
		frames.set_animation_loop(animation, info[2])
		for i in texture.get_width() / 100:
			var atlas := AtlasTexture.new()
			atlas.atlas = texture
			atlas.region = Rect2(i * 100, 0, 100, 100)
			frames.add_frame(animation, atlas)
	var error := ResourceSaver.save(frames, "res://enemies/black_knight_b_frames.tres")
	quit(error)
