extends SceneTree

# Builds SpriteFrames for Werewolf, Greatsword Skeleton, Armored Skeleton, Elite Orc.
#   Godot --headless --path . --script res://tools/make_new_enemy_frames.gd

const PACK := "res://assets/sprites/enemies/Tiny RPG Character Asset Pack 01 v2.0 -Full 22 Characters/Characters(100x100 split)/"
const CELL := 100

const CHARACTERS := [
	{
		"dir": "Werewolf/Werewolf/",
		"prefix": "Werewolf",
		"output": "res://enemies/werewolf_frames.tres",
		"anims": {
			"idle": ["Idle", 8.0, true],
			"walk": ["Walk", 10.0, true],
			"attack1": ["Attack01", 12.0, false],
			"attack2": ["Attack02", 12.0, false],
			"hurt": ["Hurt", 12.0, false],
			"death": ["Death", 10.0, false],
		},
	},
	{
		"dir": "Greatsword Skeleton/Greatsword Skeleton/",
		"prefix": "Greatsword Skeleton",
		"output": "res://enemies/greatsword_skeleton_frames.tres",
		"anims": {
			"idle": ["Idle", 8.0, true],
			"walk": ["Walk", 10.0, true],
			"attack1": ["Attack01", 12.0, false],
			"attack2": ["Attack02", 12.0, false],
			"attack3": ["Attack03", 12.0, false],
			"summon": ["Summon", 10.0, false],
			"hurt": ["Hurt", 12.0, false],
			"death": ["Death", 10.0, false],
		},
	},
	{
		"dir": "Armored Skeleton/Armored Skeleton/",
		"prefix": "Armored Skeleton",
		"output": "res://enemies/armored_skeleton_frames.tres",
		"anims": {
			"idle": ["Idle", 8.0, true],
			"walk": ["Walk", 10.0, true],
			"attack1": ["Attack01", 12.0, false],
			"attack2": ["Attack02", 12.0, false],
			"summon": ["Summon", 10.0, false],
			"hurt": ["Hurt", 12.0, false],
			"death": ["Death", 10.0, false],
		},
	},
	{
		"dir": "Elite Orc/Elite Orc/",
		"prefix": "Elite Orc",
		"output": "res://enemies/elite_orc_frames.tres",
		"anims": {
			"idle": ["Idle", 8.0, true],
			"walk": ["Walk", 10.0, true],
			"attack1": ["Attack01", 12.0, false],
			"attack2": ["Attack02", 12.0, false],
			"attack3": ["Attack03", 12.0, false],
			"hurt": ["Hurt", 12.0, false],
			"death": ["Death", 10.0, false],
		},
	},
]


func _initialize() -> void:
	for character: Dictionary in CHARACTERS:
		_build_character(character)
	quit()


func _build_character(character: Dictionary) -> void:
	var frames := SpriteFrames.new()
	frames.remove_animation("default")
	var dir: String = PACK + str(character.dir)
	var prefix: String = str(character.prefix)
	var anims: Dictionary = character.anims
	for anim: String in anims:
		var info: Array = anims[anim]
		var path := "%s%s_%s.png" % [dir, prefix, info[0]]
		var texture := load(path) as Texture2D
		if texture == null:
			push_error("Missing texture: %s" % path)
			continue
		frames.add_animation(anim)
		frames.set_animation_speed(anim, float(info[1]))
		frames.set_animation_loop(anim, bool(info[2]))
		for i in texture.get_width() / CELL:
			var atlas := AtlasTexture.new()
			atlas.atlas = texture
			atlas.region = Rect2(i * CELL, 0, CELL, CELL)
			frames.add_frame(anim, atlas)
	var output: String = str(character.output)
	var error := ResourceSaver.save(frames, output)
	print("saved %s (error %d, anims=%d)" % [output, error, frames.get_animation_names().size()])
