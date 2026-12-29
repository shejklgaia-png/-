extends Node
## オプションの試聴。戦闘用の音源をその場で読み、画面を閉じる時に元の曲を再開する。
const Mix = preload("res://scripts/sera_audio_mix.gd")
const Score = preload("res://mega/iron_fang.gd")
const CLIPS := ["iron_m10", "land", "clank", "hit1", "hit2", "hit3"]
var _bank := {}
var _song := AudioStreamPlayer.new()
var _effects: Array[AudioStreamPlayer] = []
var _paused: AudioStreamPlayer
var _sequence: Tween

func _ready() -> void:
    _song.name = "PreviewMusic"
    _song.bus = Mix.MUSIC
    _song.volume_db = Score.LEVEL_DB
    add_child(_song)
    for i in 5:
        var p := AudioStreamPlayer.new()
        p.bus = Mix.EFFECTS
        add_child(p)
        _effects.append(p)

func _hit(index: int, gain: float) -> void:
    var p := _effects[index]
    p.stream = _bank[CLIPS[index + 1]]
    p.volume_linear = gain
    p.play()

func listen(nexus: AudioStreamPlayer, with_music: bool) -> bool:
    stop()
    for k in CLIPS:
        if not _bank.has(k):
            var sound := AudioStreamOggVorbis.load_from_buffer(FileAccess.get_file_as_bytes("res://mega/snd/%s.snd" % k))
            if sound == null: return false
            _bank[k] = sound
    if is_instance_valid(nexus) and nexus.playing and not nexus.stream_paused:
        _paused = nexus
        nexus.stream_paused = true
    _sequence = create_tween().set_parallel(true)
    var lead := 1.4 if with_music else 0.0
    if with_music:
        _song.stream = _bank.iron_m10
        _song.play(Score.LAND - lead)
    _sequence.tween_callback(_hit.bind(0, 0.97 * 0.62)).set_delay(lead)
    _sequence.tween_callback(_hit.bind(1, 0.70 * 0.62)).set_delay(lead)
    var cut := lead + (7.35 if with_music else 1.42)
    for i in 3:
        _sequence.tween_callback(_hit.bind(i + 2, db_to_linear(-5.0))).set_delay(cut + [0.0, 0.36, 0.82][i])
    _sequence.tween_callback(stop).set_delay(cut + 2.15)
    return true

func stop() -> void:
    if _sequence != null:
        _sequence.kill()
        _sequence = null
    _song.stop()
    for p in _effects: p.stop()
    if is_instance_valid(_paused): _paused.stream_paused = false
    _paused = null
