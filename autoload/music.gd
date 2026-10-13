extends Node

# lives outside the level so it survives the reload on death
# tracks go in musicDir as name.ogg, switch with music.playTrack("boss")

const musicDir := "res://assets/audio/music/"
const extensions:Array[String]=["ogg","mp3", "wav"]
const startupTrack="main"
const busName := &"music"
const volumeDb:=-6.0

var player:AudioStreamPlayer
var currentTrack := ""
var fadeTween: Tween


func _ready() -> void:
	process_mode=Node.PROCESS_MODE_ALWAYS
	player = AudioStreamPlayer.new()
	player.bus=busName
	player.volume_db = volumeDb
	add_child(player)
	playTrack(startupTrack, 0.0)


func playTrack(trackName:String, fadeDuration:float=1.0)->void:
	if trackName==currentTrack and player.playing:
		return

	var stream := loadTrack(trackName)
	if stream==null:
		if OS.is_debug_build():
			print("music: no file yet for '%s'"%trackName)
		return

	# ogg/mp3 loop here, wav needs loop set in the import tab
	if stream is AudioStreamOggVorbis or stream is AudioStreamMP3:
		stream.loop=true
	currentTrack = trackName

	if player.playing and fadeDuration>0.0:
		await fadeTo(0.0, fadeDuration*0.5)

	player.stream=stream
	player.volume_linear = 0.0 if fadeDuration > 0.0 else db_to_linear(volumeDb)
	player.play()
	if fadeDuration>0.0:
		fadeTo(db_to_linear(volumeDb),fadeDuration*0.5)


func stop(fadeDuration:float = 1.0) -> void:
	currentTrack=""
	if fadeDuration > 0.0:
		await fadeTo(0.0,fadeDuration)
	player.stop()


func fadeTo(volumeLinear:float, duration: float)->void:
	if fadeTween!=null:
		fadeTween.kill()
	fadeTween = create_tween().set_ignore_time_scale(true)
	fadeTween.tween_property(player,"volume_linear", volumeLinear, duration)
	await fadeTween.finished


func loadTrack(trackName: String) -> AudioStream:
	for extension in extensions:
		var path:="%s%s.%s"%[musicDir, trackName,extension]
		if ResourceLoader.exists(path):
			return load(path) as AudioStream
	return null
