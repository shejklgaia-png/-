extends Node
## The collector and its contact with the girder. Weather owns the rain.
## The common player still owns footsteps, guard and the basic strike sound.

const Foley = preload("res://opening/audio/foley.gd")
# Preserve the deep drive on a separate channel. These are physical
# contacts from the same bank as the film, with bounded tails.
const METAL := {
    "mark": ["jaw", 1.12, -21.0, 0.95],
    "close": ["clamp", 0.83, -15.0, 0.29],
    "impact": ["land", 0.88, -15.5, 0.54],
    "jam": ["snap", 0.80, -14.5, 0.40],
    "shutdown": ["spin", 0.93, -16.5, 0.72],
}
const HIT_DB := [-16.0, -16.0, -11.0]
var _hits: Array[AudioStreamPlayer] = []
var _stop_hit: AudioStreamPlayer
var _metal: Dictionary = {}
var _tails: Dictionary = {}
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


func _clip_player(clip: AudioStreamWAV, sound_bus: StringName, label: String) -> AudioStreamPlayer:
    if clip == null:
        return null
    var player := AudioStreamPlayer.new()
    player.name = label
    player.stream = clip
    player.bus = sound_bus
    add_child(player)
    return player


func setup(sound_bus: StringName) -> void:
    for take in range(1, 4):
        _hits.append(_clip_player(Foley.clip("op_strike", take), sound_bus, "GirderHit" + str(take)))
    _stop_hit = _clip_player(Foley.clip("op_stop"), sound_bus, "CollectorStop")
    for id: String in METAL:
        var layer: Array = METAL[id]
        var accent_player := _clip_player(Foley.clip(str(layer[0])), sound_bus, "CollectorMetal_" + id)
        if accent_player == null:
            continue
        accent_player.pitch_scale = float(layer[1])
        _metal[id] = accent_player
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


func strike(stage: int, final_hit: bool) -> void:
    if stage < 0 or stage >= _hits.size():
        return
    var hit := _hits[stage]
    if is_instance_valid(hit):
        hit.volume_db = float(HIT_DB[stage]) - (3.0 if final_hit else 0.0)
        hit.play()


func accent(id: String) -> void:
    if id == "shutdown" or id == "jam":
        # Keep the actual hit that stopped the drive.
        _stop_machine()
    if id == "shutdown" and is_instance_valid(_stop_hit):
        _stop_hit.volume_db = -9.5
        _stop_hit.play()
    var contact := _metal.get(id) as AudioStreamPlayer
    if is_instance_valid(contact):
        var old := _tails.get(id) as Tween
        if old != null and old.is_valid():
            old.kill()
        var row: Array = METAL[id]
        contact.volume_db = float(row[2])
        contact.play()
        var tail := create_tween()
        _tails[id] = tail
        tail.tween_interval(float(row[3]) - 0.1)
        tail.tween_property(contact, "volume_db", -65.0, 0.1)
        tail.tween_callback(contact.stop)
    var voice := _voices.get(id) as AudioStreamPlayer
    if not is_instance_valid(voice):
        return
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


func silence(keep_impact := false) -> void:
    _stop_machine(keep_impact)
    for hit: AudioStreamPlayer in _hits:
        if is_instance_valid(hit):
            hit.stop()


func _stop_machine(keep_impact := false) -> void:
    if is_instance_valid(_stop_hit):
        _stop_hit.stop()
    if _fall != null and _fall.is_valid():
        _fall.kill()
    # A KO may keep only the bounded 0.54 s contact, including its fade.
    # Keep its handle so an immediate cancel or retry still stops it.
    for id: String in _metal:
        if keep_impact and id == "impact":
            continue
        var tail := _tails.get(id) as Tween
        if tail != null and tail.is_valid():
            tail.kill()
        _tails.erase(id)
        var contact := _metal[id] as AudioStreamPlayer
        contact.stop()
    for voice: AudioStreamPlayer in _voices.values():
        voice.stop()
