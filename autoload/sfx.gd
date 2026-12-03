extends Node

# files go in sfxDir as name.wav, or takes name1.wav name2.wav ... (random pick)

const sfxDir:="res://assets/audio/sfx/"
const extensions :Array[String]= ["wav","ogg", "mp3"]
const maxTakes := 8
const busName=&"sfx"

# volumeDb trim, pitchJitter 0.05 = +/-5%, maxVoices before oldest gets cut
const sounds := {
    "playerRoll": {"volumeDb":0.0,"pitchJitter": 0.05, "maxVoices":1},
    "playerHurt":{"volumeDb": 6.0, "pitchJitter":0.02,"maxVoices": 1},
    "playerDeath":  {"volumeDb":0.0,"pitchJitter":0.0, "maxVoices":1},
    "levelUp": {"volumeDb": 0.0, "pitchJitter": 0.0, "maxVoices": 1},
    "menuClick": {"volumeDb": 0.0, "pitchJitter": 0.0, "maxVoices": 2},
    # Quieter than the source so it sits with enemyHit (-3) instead of drowning it out.
    "xpPickup": {"volumeDb": -9.0, "pitchJitter": 0.04, "maxVoices": 8},
    "enemyShoot":{"volumeDb":-6.0,"pitchJitter":0.06, "maxVoices":10},
    "enemyHit": {"volumeDb": -3.0, "pitchJitter":0.08,"maxVoices":6},
    "blackKnightDeath": {"volumeDb": 0.0, "pitchJitter": 0.05, "maxVoices": 3},
    "blackKnightLunge": {"volumeDb": 0.0, "pitchJitter": 0.03, "maxVoices": 1},
    "blackKnightArc": {"volumeDb": 0.0, "pitchJitter": 0.03, "maxVoices": 2},
    "blackKnightSlam": {"volumeDb": 0.0, "pitchJitter": 0.03, "maxVoices": 2},
    "bossWarning": {"volumeDb": 0.0, "pitchJitter": 0.0, "maxVoices": 1},
    "parry": {"volumeDb": 0.0, "pitchJitter": 0.02, "maxVoices": 2},
    "voidCrack": {"volumeDb": 0.0, "pitchJitter": 0.0, "maxVoices": 1},
}

var takesByName:={}
var lastTake := {}
var voicesByName ={}


func _ready()->void:
    process_mode = Node.PROCESS_MODE_ALWAYS
    get_tree().node_added.connect(_on_node_added)
    var missing:PackedStringArray=[]
    for soundName:String in sounds:
        takesByName[soundName]= loadTakes(soundName)
        voicesByName[soundName] = []
        if takesByName[soundName].is_empty():
            missing.append(soundName)

    if OS.is_debug_build() and not missing.is_empty():
        print("sfx: no files yet for: %s"%", ".join(missing))


# pass a position for world sounds so they pan, skip it for player sounds
func play(soundName:String, atPosition:Variant=null) -> void:
    if not sounds.has(soundName):
        push_warning("sfx: unknown sound '%s'" % soundName)
        return

    var takes:Array = takesByName[soundName]
    if takes.is_empty():
        return

    var settings :Dictionary= sounds[soundName]
    var voices: Array=voicesByName[soundName]
    # Scene changes free voices parented under the old current_scene; drop stale refs first.
    _prune_voices(voices)
    if voices.size() >= settings.maxVoices:
        var oldest = voices.pop_front()
        if is_instance_valid(oldest):
            oldest.queue_free()

    var voice: Node
    var host: Node = self
    if atPosition is Vector2:
        # Parent under the active scene so Camera2D / world audio actually hear them.
        # Autoload parenting often makes 2D SFX silent in the developer arena.
        var spatial := AudioStreamPlayer2D.new()
        spatial.max_distance = 4000.0
        spatial.attenuation = 0.5
        voice = spatial
        host = get_tree().current_scene
        if host == null:
            host = self
    else:
        # UI / menu voices live on this autoload so shop/level transitions can't free them mid-pool.
        voice = AudioStreamPlayer.new()

    voice.stream = pickTake(soundName, takes)
    voice.bus = busName
    voice.volume_db = settings.volumeDb
    voice.pitch_scale = 1.0 + randf_range(-settings.pitchJitter, settings.pitchJitter)
    voice.process_mode = Node.PROCESS_MODE_ALWAYS
    voice.finished.connect(onVoiceFinished.bind(soundName, voice))
    host.add_child(voice)
    if voice is AudioStreamPlayer2D:
        voice.global_position = atPosition
    voice.play()
    voices.append(voice)


func _prune_voices(voices: Array) -> void:
    for i in range(voices.size() - 1, -1, -1):
        if not is_instance_valid(voices[i]):
            voices.remove_at(i)


func onVoiceFinished(soundName:String,voice: Node)->void:
    if voicesByName.has(soundName):
        voicesByName[soundName].erase(voice)
    if is_instance_valid(voice):
        voice.queue_free()


func pickTake(soundName: String, takes:Array) -> AudioStream:
    if takes.size()==1:
        return takes[0]
    var last:int=lastTake.get(soundName, -1)
    var index := randi_range(0, takes.size()-2)
    if last>=0 and index >= last:
        index+=1
    lastTake[soundName] = index
    return takes[index]


func loadTakes(soundName:String) -> Array[AudioStream]:
    var baseNames:Array[String] = [soundName]
    for takeNumber in range(1, maxTakes+1):
        baseNames.append("%s%d"%[soundName, takeNumber])

    var takes :Array[AudioStream]= []
    for baseName in baseNames:
        for extension in extensions:
            var path:="%s%s.%s" % [sfxDir,baseName, extension]
            if ResourceLoader.exists(path):
                var stream:=load(path) as AudioStream
                if stream!=null:
                    takes.append(stream)
                break
    return takes

func _on_node_added(node: Node) -> void:
    var button := node as BaseButton
    if button == null:
        return

    if not button.pressed.is_connected(_play_menu_click):
        button.pressed.connect(_play_menu_click)


func _play_menu_click() -> void:
    play("menuClick")
