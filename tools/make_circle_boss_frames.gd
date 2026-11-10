extends SceneTree

# builds the limbo and lust boss frame sets from the tiny rpg strips.
#   godot --headless --path . --script res://tools/make_circle_boss_frames.gd

const CELL := 100


func _initialize() -> void:
	_save(_frames(
		"res://assets/sprites/enemies/Tiny RPG Character Asset Pack 01 v2.0 -Full 22 Characters/Characters(100x100 split)/Greatsword Skeleton/Greatsword Skeleton/",
		"Greatsword Skeleton",
		true
	), "res://enemies/greatsword_skeleton_frames.tres")
	_save(_frames(
		"res://assets/sprites/enemies/Tiny RPG Character Asset Pack 02 -Full 20 Characters/Characters(100x100 split)/Minotaur/Minotaur/",
		"Minotaur",
		false
	), "res://enemies/minotaur_frames.tres")
	quit()


func _frames(dir: String, prefix: String, summon: bool) -> SpriteFrames:
	var anims := {
		"idle": ["Idle", 8.0, true],
		"walk": ["Walk", 10.0, true],
		"attack1": ["Attack01", 12.0, false],
		"attack2": ["Attack02", 12.0, false],
		"attack3": ["Attack03", 12.0, false],
		"hurt": ["Hurt", 12.0, false],
		"death": ["Death", 10.0, false],
	}
	if summon:
		anims["summon"] = ["Summon", 8.0, false]
	var frames := SpriteFrames.new()
	frames.remove_animation("default")
	for anim: String in anims:
		var info: Array = anims[anim]
		var texture := load(dir + "%s_%s.png" % [prefix, info[0]]) as Texture2D
		frames.add_animation(anim)
		frames.set_animation_speed(anim, info[1])
		frames.set_animation_loop(anim, info[2])
		for i in texture.get_width() / CELL:
			var atlas := AtlasTexture.new()
			atlas.atlas = texture
			atlas.region = Rect2(i * CELL, 0, CELL, CELL)
			frames.add_frame(anim, atlas)
		print("%s %s frames %d" % [prefix, anim, frames.get_frame_count(anim)])
	return frames


func _save(frames: SpriteFrames, path: String) -> void:
	var error := ResourceSaver.save(frames, path)
	print("saved %s (error %d)" % [path, error])
