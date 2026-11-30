extends SceneTree

const AURA := preload("res://abilities/cinder_aura.gd")
const FRAMES := preload("res://abilities/cinder_burst_frames.gd")
const OUTPUT := "res://.godot/cinder_aura/"

class TestPlayer extends Node2D:
	var damageMultiplier := 2.0

class Target extends Node2D:
	var hits := 0
	var total_damage := 0.0
	var burst: AnimatedSprite2D
	func take_damage(amount: float, _direction: Vector2, _knockback: float) -> void:
		if burst != null:
			assert(burst.frame == FRAMES.FRAME_COUNT - 1, "Every hit must coincide with the final explosion frame")
		hits += 1
		total_damage += amount


func _initialize() -> void:
	_run.call_deferred()


func _target(stage: Node, at: Vector2) -> Target:
	var target := Target.new()
	target.position = at
	target.add_to_group("enemies")
	stage.add_child(target)
	return target


func _run() -> void:
	var stage := Node2D.new()
	root.add_child(stage)
	current_scene = stage
	var background := ColorRect.new()
	background.color = Color("181321")
	background.size = Vector2(448, 252)
	stage.add_child(background)
	var player := TestPlayer.new()
	player.position = Vector2(224, 126)
	stage.add_child(player)
	var avatar := AnimatedSprite2D.new()
	avatar.sprite_frames = load("res://player/player_frames.tres")
	avatar.animation = "idle_down"
	player.add_child(avatar)
	var aura := AURA.new()
	player.add_child(aura)
	aura.configure(44.0, 0.9, player)
	aura.set_physics_process(false)
	var inside := _target(stage, player.position + Vector2(20, 0))
	var edge := _target(stage, player.position + Vector2(44, 0))
	var outside := _target(stage, player.position + Vector2(45, 0))
	inside.burst = aura._burst
	aura._physics_process(0.25)
	assert(inside.hits == 0)
	assert(aura._burst.frame == 5, "Explosion must be halfway through before damage")
	aura._physics_process(0.25)
	assert(inside.hits == 1 and edge.hits == 1 and outside.hits == 0)
	assert(is_equal_approx(inside.total_damage, 1.8))
	assert(aura._burst.frame == 11)
	aura._physics_process(0.5)
	assert(inside.hits == 2 and outside.hits == 0)
	var frames := aura._burst.sprite_frames
	assert(frames.get_frame_count("explode") == 12)
	assert(not aura._burst.is_playing(), "A separate animation clock would drift from damage")
	assert(frames.get_frame_texture("explode", 0).get_image().get_used_rect().size.x < frames.get_frame_texture("explode", 5).get_image().get_used_rect().size.x)
	assert(frames.get_frame_texture("explode", 11).get_image().is_empty() == false)
	assert(not frames.get_frame_texture("explode", 11).get_image().get_used_rect().has_area())
	assert(FRAMES.for_radius(44.0) == frames, "Animation frames should be cached")
	for tick in 180:
		aura._physics_process(1.0 / 60.0)
		assert(inside.hits == 2 + (tick + 1) / 30, "Damage must repeat every 30 physics steps without drift")
		if tick % 30 == 0:
			assert(aura._burst.frame == 0, "Explosion must restart after each hit")
	paused = true
	aura.set_physics_process(true)
	var held_frame := aura._burst.frame
	var held_hits := inside.hits
	await create_timer(0.2).timeout
	assert(aura._burst.frame == held_frame, "Animation must pause with gameplay")
	assert(inside.hits == held_hits)
	aura.set_physics_process(false)
	paused = false
	var original_width := frames.get_frame_texture("explode", 0).get_width()
	aura._physics_process(0.25)
	aura.configure(55.0, 1.2, player)
	aura.set_physics_process(false)
	assert(aura._burst.frame == 5, "Upgrading must preserve the current damage/animation phase")
	assert(aura._burst.sprite_frames.get_frame_texture("explode", 0).get_width() > original_width)
	aura._physics_process(0.25)
	assert(outside.hits == 1 and is_equal_approx(outside.total_damage, 2.4))
	aura.clear()
	assert(not aura._burst.visible and not aura._burst.is_playing())
	aura._physics_process(1.0)
	assert(outside.hits == 1)
	aura.configure(44.0, 0.9, player)
	aura.set_physics_process(false)
	assert(aura._burst.frame == 0 and is_zero_approx(aura._tick_clock))
	# Variable frame times retain the shared phase rather than delaying hits.
	aura._physics_process(0.3)
	aura._physics_process(0.3)
	var variable_hits := inside.hits
	aura._physics_process(0.4)
	assert(inside.hits == variable_hits + 1 and aura._burst.frame == 11)
	if DisplayServer.get_name() != "headless":
		DirAccess.make_dir_recursive_absolute(OUTPUT)
		aura._burst.pause()
		for frame in 12:
			aura._burst.frame = frame
			await process_frame
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(OUTPUT + "frame_%02d.png" % frame)
		await _contact_sheet(frames)
	stage.queue_free()
	await process_frame
	print("CINDER AURA CHECK PASSED: synchronized 0.5s bursts/hits, repeated cycles, variable delta, pause, fade-out, upgrades, cache, damage/range and cleanup.")
	quit()


func _contact_sheet(frames: SpriteFrames) -> void:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(672, 232)
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var background := ColorRect.new()
	background.color = Color("181321")
	background.size = viewport.size
	viewport.add_child(background)
	for frame in 12:
		var sprite := AnimatedSprite2D.new()
		sprite.sprite_frames = frames
		sprite.animation = "explode"
		sprite.frame = frame
		sprite.scale = Vector2(2, 2)
		sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		sprite.position = Vector2(56 + (frame % 6) * 112, 52 + (frame / 6) * 116)
		viewport.add_child(sprite)
		var label := Label.new()
		label.text = "%02d" % (frame + 1)
		label.position = sprite.position + Vector2(-8, 49)
		label.add_theme_font_override("font", load("res://assets/fonts/press_start_2p/PressStart2P-Regular.ttf"))
		label.add_theme_font_size_override("font_size", 8)
		viewport.add_child(label)
	await process_frame
	await RenderingServer.frame_post_draw
	viewport.get_texture().get_image().save_png(OUTPUT + "frames.png")
	viewport.queue_free()
