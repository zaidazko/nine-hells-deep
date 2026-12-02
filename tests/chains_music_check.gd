extends SceneTree

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var m: Node = root.get_node("music")
	var stream: AudioStream = m.loadTrack("Chains_of_the_Unholy_Inquisition_Loop")
	assert(stream is AudioStreamWAV)
	var w := stream as AudioStreamWAV
	print("format=", w.format, " (expect 1=16-bit) data=", w.data.size(), " loop=", w.loop_mode, "/", w.loop_begin, "/", w.loop_end)
	assert(w.format == AudioStreamWAV.FORMAT_16_BITS, "must be PCM16 not QOA/ADPCM")
	m._apply_loop(w, "Chains_of_the_Unholy_Inquisition_Loop")
	assert(w.loop_mode == AudioStreamWAV.LOOP_FORWARD)
	assert(w.loop_begin == 438436)
	await m.playTrack("Chains_of_the_Unholy_Inquisition_Loop", 0.0)
	await process_frame
	assert(m.player.playing)
	assert(m.currentTrack == "Chains_of_the_Unholy_Inquisition_Loop")
	assert(m.player.get_playback_position() < 1.0, "should start at intro, pos=%s" % m.player.get_playback_position())
	# Stage mapping
	assert(m.track_for_stage(3) == "Chains_of_the_Unholy_Inquisition_Loop")
	assert(m.track_for_stage(4) == "Chains_of_the_Unholy_Inquisition_Loop")
	print("CHAINS MUSIC CHECK PASSED")
	quit()
