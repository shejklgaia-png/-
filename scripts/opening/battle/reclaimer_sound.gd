extends Node
## Only the collector. The film still owns the rain bed during combat and
## resumes full playback after victory. The common player's footsteps, guard
## and contact sounds have a separate owner; a miss plays no player hit here.

const CUES := {
    "mark": ["roll", 0.93, -20.0],
    "close": ["thud", 0.72, -16.0],
    "impact": ["thud", 0.81, -10.5],
    "jam": ["roll", 0.71, -16.0],
    "shutdown": ["roll", 1.24, -9.0],
}
const BANK := "res://opening/cinema/audio/"
var _voices: Dictionary = {}
var _fall: Tween


func setup(sound_bus: StringName) -> void:
    for id: String in CUES:
        var data: Array = CUES[id]
        var path := BANK + str(data[0]) + ".res"
        if not ResourceLoader.exists(path):
            push_warning("SCENE 12: sound missing: " + path)
            continue
        var player := AudioStreamPlayer.new()
        player.name = "Collector_" + id
        player.stream = load(path) as AudioStreamWAV
        player.pitch_scale = float(data[1])
        player.volume_db = float(data[2])
        player.bus = sound_bus
        add_child(player)
        _voices[id] = player


func accent(id: String) -> void:
    var voice := _voices.get(id) as AudioStreamPlayer
    if not is_instance_valid(voice):
        return
    if id == "shutdown" or id == "jam":
        silence()
    if id == "shutdown":
        # An already turning drive loses power; expire before the 0.82 s cut.
        voice.pitch_scale = float(CUES.shutdown[1])
        voice.volume_db = float(CUES.shutdown[2])
        voice.play(0.65)
        _fall = create_tween().set_parallel(true)
        _fall.tween_property(voice, "pitch_scale", 0.42, 0.73)
        _fall.tween_property(voice, "volume_db", -55.0, 0.39).set_delay(0.39)
    else:
        voice.play()


func silence() -> void:
    if _fall != null and _fall.is_valid():
        _fall.kill()
    for voice: AudioStreamPlayer in _voices.values():
        voice.stop()
