extends SceneTree

# Godot --headless --path . --script res://tests/black_knight_b_check.gd
var failures := 0


func _initialize() -> void:
	check.call_deferred()


func expect(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)


func check() -> void:
	var arena = load("res://levels/developer/developer_arena.tscn").instantiate()
	root.add_child(arena)
	current_scene = arena
	arena.spawn_enemy(arena.ENEMIES.keys().find("Black Knight B"), 1, Vector2.ZERO)
	var knight = get_nodes_in_group("enemies")[0]
	var knight_a = load("res://enemies/black_knight_a.tscn").instantiate()
	expect(knight.max_health == knight_a.max_health, "B must share A's health")
	expect(knight.sprite.scale == knight_a.get_node("AnimatedSprite2D").scale, "B must share A's scale")
	expect(knight.movement_speed < knight_a.movement_speed, "B must move slower than A")
	knight_a.free()
	arena.player.god_mode = true
	arena.player.set_physics_process(false)
	knight._recovery = 5.0
	arena.player.position = Vector2(60, 0)
	knight._physics_process(0.01)
	expect(knight.velocity.x < 0, "Retreat when the player is close")
	arena.player.position = Vector2(180, 0)
	knight._physics_process(0.01)
	expect(knight.velocity.is_zero_approx(), "Hold position at ranged distance")
	arena.player.position = Vector2(260, 0)
	knight._physics_process(0.01)
	expect(knight.velocity.x > 0, "Approach when outside preferred range")
	knight.position = Vector2.ZERO
	knight.set_physics_process(false)
	arena.player.position = Vector2(180, 0)
	knight._begin_attack(&"earth")
	expect(knight.sprite.speed_scale > 1.0, "Earth attack animation is accelerated")
	paused = false
	await create_timer(0.25).timeout
	expect(get_nodes_in_group("combat_effects").is_empty(), "Ground wave must wait for the animation to finish")
	await create_timer(0.35).timeout
	paused = true
	var effects := get_nodes_in_group("combat_effects")
	expect(effects.size() == 1, "Ground wave must spawn when the animation finishes")
	if effects.is_empty():
		quit(1)
		return
	var wave = effects[0]
	expect(wave.distance > 0 and wave._trail.size() > 1, "Ground wave travels and leaves spikes")
	expect(wave._spikes.size() == wave._trail.size() - 1, "Each trail step places one spike")
	expect(wave._spikes[0].position.is_equal_approx(wave._trail[1]), "Spike base follows the trail centerline")
	expect(is_zero_approx(wave._spikes[0].rotation), "Ground spikes remain upright")
	var reveal: float = wave._spikes[0].material.get_shader_parameter("reveal")
	expect(reveal > 0.0 and reveal <= 1.0, "Ground spikes rise from their baseline")
	if wave._spikes.size() > 1:
		var next_reveal: float = wave._spikes[1].material.get_shader_parameter("reveal")
		expect(next_reveal < reveal, "Individual spikes rise in sequence")
	expect(wave._barrier.get_collision_layer_value(10), "Ground spikes use the roll-through collision layer")
	var barrier_size: Vector2 = wave._barrier_shape.shape.size
	expect(is_equal_approx(barrier_size.x, wave.distance), "Spike collision grows with the trail")
	expect(is_equal_approx(barrier_size.y, wave.GROUND_WIDTH), "Spike collision matches the visible ground width")
	var trail_side: Vector2 = wave.direction.orthogonal()
	arena.player.global_position = wave.global_position + wave.direction * wave.distance * 0.5 + trail_side * 40.0
	await physics_frame
	expect(arena.player.move_and_collide(-trail_side * 80.0, true) != null, "Normal movement is blocked by spikes")
	arena.player._try_start_roll(-trail_side)
	arena.player._update_phase_collision()
	expect(not arena.player.get_collision_mask_value(10), "Rolling disables spike collision")
	expect(arena.player.move_and_collide(-trail_side * 80.0, true) == null, "A roll can pass through spikes")
	arena.player.global_position = wave.global_position + trail_side * 50.0
	arena.player._roll_time_remaining = 0.0
	arena.player._roll_invuln_time_remaining = 0.0
	arena.player._update_phase_collision()
	expect(arena.player.get_collision_mask_value(10), "Spike collision returns after the roll")
	arena.player.god_mode = false
	arena.player.current_health = 5
	arena.player._hit_invuln_time_remaining = 0
	arena.player.global_position = wave.global_position + wave.direction * (wave.distance + 10) + trail_side * 8.0 - wave.TARGET_OFFSET
	wave._physics_process(0.1)
	expect(arena.player.current_health == 5, "The ground wave misses a player outside its visible footprint")
	arena.player.global_position = wave.global_position + wave.direction * (wave.distance + 10) - wave.TARGET_OFFSET
	wave._physics_process(0.1)
	expect(arena.player.current_health == 1, "Moving ground deals four damage")
	wave.stopped = true
	wave._physics_process(wave.TRAIL_LIFETIME - wave.SINK_DURATION * 0.75)
	var sinking_reveal: float = wave._spikes[0].material.get_shader_parameter("reveal")
	expect(sinking_reveal < 1.0, "Spikes sink before the ability expires")
	expect(wave._barrier.collision_layer == 0, "Sinking spikes stop blocking movement")
	var settled_spike: Sprite2D = wave._spikes[0]
	var rest_offset: float = settled_spike.texture.get_width() * 0.5 - wave.SPIKE_BASE_CENTER_X
	expect(is_equal_approx(absf(settled_spike.offset.x), rest_offset), "A spike stops shaking after it settles")
	wave._physics_process(0.4)
	expect(wave.is_queued_for_deletion(), "Spike wall expires after sinking")
	await process_frame
	arena.player.god_mode = true
	arena.player.position = Vector2(180, 0)
	knight._begin_attack(&"fire")
	paused = false
	await create_timer(1.0).timeout
	paused = true
	var orbs: Array[Node] = []
	for child in arena.get_children():
		if child is Area2D:
			orbs.append(child)
	expect(orbs.size() == 15, "Fire attack releases three waves of five projectiles")
	for orb in orbs:
		expect(orb.position.x > 0 and orb.damage == 3.0, "Fireballs travel toward the target")
		orb.queue_free()
	knight._begin_attack(&"laser")
	expect(knight._spells.size() == 8, "Laser attack spawns an 8-spoke ring")
	var beam = knight._spell
	expect(is_instance_valid(beam) and not beam.active, "Laser warning appears before the beam fires")
	var angles: Array[float] = []
	for spell in knight._spells:
		angles.append(spell.direction.angle())
	angles.sort()
	var step := TAU / 8.0
	expect(is_equal_approx(angles[1] - angles[0], step) or is_equal_approx(absf(angles[1] - angles[0]), step), "Lasers are spaced evenly")
	var direct_aim: Vector2 = beam.global_position.direction_to(arena.player.global_position + Vector2(0, 4))
	expect(absf(beam.direction.angle_to(direct_aim)) < 0.05, "One spoke aims at the player")
	paused = false
	await create_timer(0.65).timeout
	paused = true
	expect(is_instance_valid(beam), "Laser fires during its animation")
	if not is_instance_valid(beam):
		quit(1)
		return
	expect(beam.active and not knight.sprite.is_playing() and knight.sprite.frame == 6, "Firing pose freezes while laser is active")
	var aim: Vector2 = beam.direction
	arena.player.position = Vector2(180, 80)
	beam._physics_process(0.1)
	expect(beam.direction.angle() > aim.angle() - 0.01, "Radial lasers slowly sweep in one direction")
	expect(absf(aim.angle_to(beam.direction)) < 0.2, "Radial laser sweep stays gradual")
	# A wall must stop the ray before it reaches the player.
	var wall := StaticBody2D.new()
	wall.position = Vector2(90, 0)
	var collision := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = Vector2(16, 140)
	collision.shape = shape
	wall.add_child(collision)
	arena.add_child(wall)
	await physics_frame
	beam.direction = Vector2.RIGHT
	beam._physics_process(0.01)
	expect(beam.length < 110, "World geometry blocks the laser")
	wall.queue_free()
	await process_frame
	await physics_frame
	arena.player.position = Vector2(180, -14)
	arena.player.god_mode = false
	arena.player.current_health = 5
	arena.player._hit_invuln_time_remaining = 0
	beam.direction = beam.global_position.direction_to(arena.player.position + Vector2(0, 4))
	beam._damage_cooldown = 0.0
	beam._physics_process(0.01)
	expect(arena.player.current_health == 3.0, "Laser deals 2 damage")
	beam._physics_process(0.01)
	expect(arena.player.current_health == 3.0, "Laser damage is rate limited")
	arena.player.god_mode = true
	knight._physics_process(1.99)
	expect(not knight.sprite.is_playing(), "Pose remains frozen until two seconds elapse")
	knight._physics_process(0.02)
	expect(beam.is_queued_for_deletion() and knight.sprite.is_playing(), "Two seconds ends beam and resumes animation")
	await process_frame
	knight._begin_attack(&"laser")
	knight.sprite.frame = 6
	beam = knight._spell
	knight.take_damage(knight.max_health)
	expect(beam.is_queued_for_deletion(), "Death cancels active laser")
	expect(knight.sprite.animation == &"death", "Death interrupts frozen firing pose")
	paused = false
	await create_timer(1.5).timeout
	expect(not is_instance_valid(knight), "Knight is freed after death animation")
	expect(get_nodes_in_group("combat_effects").is_empty(), "Combat effects are cleaned up")
	print("BLACK KNIGHT B CHECKS PASSED" if failures == 0 else "BLACK KNIGHT B CHECKS FAILED: %d" % failures)
	quit(1 if failures else 0)
