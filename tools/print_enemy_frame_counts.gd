extends SceneTree

func _initialize() -> void:
	for path in ["werewolf", "greatsword_skeleton", "armored_skeleton", "elite_orc"]:
		var frames: SpriteFrames = load("res://enemies/%s_frames.tres" % path)
		print(path, ":")
		for anim in frames.get_animation_names():
			print("  ", anim, " frames=", frames.get_frame_count(anim), " speed=", frames.get_animation_speed(anim))
	quit()
