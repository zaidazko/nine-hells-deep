extends Node

# lives outside the level so it survives the reload on death
# tracks go in musicDir as name.ogg/mp3/wav, switch with music.playTrack("boss")

const musicDir := "res://assets/audio/music/"
const extensions:Array[String]=["ogg","mp3", "wav"]
const startupTrack="main"
const busName := &"music"
const volumeDb:=-6.0
const SETTINGS_PATH := "user://settings.cfg"
const AUDIO_SECTION := "audio"
## Shop keeps the stage theme playing, just quieter.
const SHOP_DUCK_LINEAR := 0.22
const DEFAULT_STAGE_TRACK := "LimboLustGluttony"
## Early circles share LimboLustGluttony; Greed/Wrath (+ late Fraud/Treachery)
## play the GreedWrath intro then loop bed. Heresy/Violence reuse LimboLustGluttony.
const STAGE_TRACKS := {
	0: "LimboLustGluttony", # Limbo
	1: "LimboLustGluttony", # Lust
	2: "LimboLustGluttony", # Gluttony
	3: "GreedWrath", # Greed
	4: "GreedWrath", # Wrath
	5: "LimboLustGluttony", # Heresy
	6: "LimboLustGluttony", # Violence
	7: "GreedWrath", # Fraud
	8: "GreedWrath", # Treachery
}
## When this track ends, switch to the follow-up (instead of replaying).
const TRACK_FOLLOWUPS := {
	"GreedWrath": "GreedWrathLoop",
}
## Tracks that share a stage theme (don't restart when crossing shop → next circle).
const TRACK_THEMES := {
	"LimboLustGluttony": "limbo_lust_gluttony",
	"GreedWrath": "greed_wrath",
	"GreedWrathLoop": "greed_wrath",
}
## WAV loop points applied at load (samples). Import should match.
const WAV_LOOPS := {
	"Chains_of_the_Unholy_Inquisition_Loop": {"begin": 438436, "end": -1},
}

var player:AudioStreamPlayer
var currentTrack := ""
var fadeTween: Tween


func _ready() -> void:
	process_mode=Node.PROCESS_MODE_ALWAYS
	_apply_saved_bus_volume()
	player = AudioStreamPlayer.new()
	player.bus=busName
	player.volume_db = volumeDb
	player.finished.connect(_on_track_finished)
	add_child(player)
	playTrack(startupTrack, 0.0)


func _apply_saved_bus_volume() -> void:
	var config := ConfigFile.new()
	config.load(SETTINGS_PATH)
	var saved_volume := clampf(float(config.get_value(AUDIO_SECTION, "music", 1.0)), 0.0, 1.0)
	var bus := AudioServer.get_bus_index(busName)
	if bus < 0:
		return
	AudioServer.set_bus_volume_db(bus, linear_to_db(saved_volume))
	AudioServer.set_bus_mute(bus, saved_volume <= 0.0)


func track_for_stage(stage_index: int) -> String:
	return String(STAGE_TRACKS.get(stage_index, DEFAULT_STAGE_TRACK))


func play_for_stage(stage_index: int, fadeDuration: float = 1.0) -> void:
	await playTrack(track_for_stage(stage_index), fadeDuration)


func playTrack(trackName:String, fadeDuration:float=1.0)->void:
	if _same_theme(trackName, currentTrack) and player.playing:
		# Same theme across shop → next circle: just restore full volume.
		await fadeTo(db_to_linear(volumeDb), fadeDuration if fadeDuration > 0.0 else 0.0)
		return

	var stream := loadTrack(trackName)
	if stream==null:
		if OS.is_debug_build():
			print("music: no file yet for '%s'"%trackName)
		return

	_apply_loop(stream, trackName)
	currentTrack = trackName

	if player.playing and fadeDuration>0.0:
		await fadeTo(0.0, fadeDuration*0.5)

	player.stream=stream
	player.volume_linear = 0.0 if fadeDuration > 0.0 else db_to_linear(volumeDb)
	player.play(0.0)
	if fadeDuration>0.0:
		fadeTo(db_to_linear(volumeDb),fadeDuration*0.5)


## Keep the current track; fade it down while browsing the shop.
func duck_for_shop(fadeDuration: float = 1.0) -> void:
	if not player.playing:
		return
	await fadeTo(db_to_linear(volumeDb) * SHOP_DUCK_LINEAR, fadeDuration)


func stop(fadeDuration:float = 1.0) -> void:
	currentTrack=""
	if fadeDuration > 0.0:
		await fadeTo(0.0,fadeDuration)
	player.stop()


func fadeTo(volumeLinear:float, duration: float)->void:
	if duration <= 0.0:
		if fadeTween!=null:
			fadeTween.kill()
			fadeTween = null
		player.volume_linear = volumeLinear
		return
	if fadeTween!=null:
		fadeTween.kill()
	fadeTween = create_tween().set_ignore_time_scale(true)
	fadeTween.tween_property(player,"volume_linear", volumeLinear, duration)
	await fadeTween.finished


func loadTrack(trackName: String) -> AudioStream:
	for extension in extensions:
		var path:="%s%s.%s"%[musicDir, trackName,extension]
		if ResourceLoader.exists(path):
			var stream := load(path) as AudioStream
			# Duplicate so per-track loop edits don't mutate the cached import.
			return stream.duplicate() as AudioStream if stream != null else null
	return null


func _same_theme(a: String, b: String) -> bool:
	if a.is_empty() or b.is_empty():
		return false
	if a == b:
		return true
	var theme_a := String(TRACK_THEMES.get(a, ""))
	var theme_b := String(TRACK_THEMES.get(b, ""))
	return not theme_a.is_empty() and theme_a == theme_b


func _apply_loop(stream: AudioStream, trackName: String) -> void:
	# Intro tracks with a follow-up must end so finished can swap beds.
	var should_loop := not TRACK_FOLLOWUPS.has(trackName)
	if stream is AudioStreamOggVorbis or stream is AudioStreamMP3:
		stream.loop = should_loop
	elif stream is AudioStreamWAV:
		var wav := stream as AudioStreamWAV
		if not should_loop:
			wav.loop_mode = AudioStreamWAV.LOOP_DISABLED
			return
		var points: Dictionary = WAV_LOOPS.get(trackName, {})
		if wav.format != AudioStreamWAV.FORMAT_16_BITS and wav.format != AudioStreamWAV.FORMAT_8_BITS:
			push_warning("music: '%s' is compressed (format %d); reimport WAV as uncompressed for looping" % [trackName, wav.format])
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = int(points.get("begin", 0))
		wav.loop_end = int(points.get("end", -1))


## Intro → loop bed, or restart a looping track if it somehow ends.
func _on_track_finished() -> void:
	if currentTrack.is_empty() or player.stream == null:
		return
	if TRACK_FOLLOWUPS.has(currentTrack):
		var next: String = String(TRACK_FOLLOWUPS[currentTrack])
		# Hard cut into the loop bed — intros are authored to meet the loop.
		var stream := loadTrack(next)
		if stream == null:
			return
		_apply_loop(stream, next)
		currentTrack = next
		player.stream = stream
		player.play(0.0)
		return
	var from := 0.0
	if player.stream is AudioStreamWAV:
		var wav := player.stream as AudioStreamWAV
		if wav.loop_mode == AudioStreamWAV.LOOP_FORWARD and wav.loop_begin > 0:
			from = float(wav.loop_begin) / float(maxi(wav.mix_rate, 1))
	player.play(from)
