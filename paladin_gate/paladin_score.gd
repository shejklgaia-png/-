extends AudioStreamPlayer
## 教皇シルベスタイン「断罪の鐘」R2。曲の進行に部位名を持ち込まない。
enum Phase { INTACT, FIRST, REMAINING, PURGE, FURY, CODA }
const ROOT := "res://paladin_gate/music/"
const CLIPS := ["01_intact.ogg", "02_first.ogg", "03_remaining.ogg",
    "04_purge.ogg", "05_fury.ogg", "06_coda.ogg"]
const BPMS: Array[float] = [120.0, 116.0, 112.0, 0.0, 168.0, 0.0]
const BEATS: Array[int] = [64, 64, 64, 0, 112, 0]
const CROSS := 0.020
const RELEASE := 3.0
const BUILD := 17.0
var _playback: AudioStreamPlaybackInteractive
var _target := -1
var _sent := -1
var _coda: AudioStreamOggVorbis


func _init() -> void:
    name = "PaladinMusic"
    volume_db = -8.0
    set_process(false)


func _read_clip(i: int) -> AudioStreamOggVorbis:
    var path := ROOT + String(CLIPS[i])
    var sound: AudioStreamOggVorbis
    if ResourceLoader.exists(path):
        sound = ResourceLoader.load(path) as AudioStreamOggVorbis
        if sound != null:
            sound = sound.duplicate() as AudioStreamOggVorbis
    if sound == null and FileAccess.file_exists(path):
        sound = AudioStreamOggVorbis.load_from_buffer(FileAccess.get_file_as_bytes(path))
    if sound == null:
        push_warning("PALADIN: missing score clip " + path)
        return null
    sound.loop = BEATS[i] > 0
    sound.loop_offset = 0.0
    sound.bpm = BPMS[i]
    sound.bar_beats = 4
    sound.beat_count = BEATS[i]
    return sound


func start_battle() -> void:
    stop_battle()
    _coda = _read_clip(Phase.CODA)
    var score := AudioStreamInteractive.new()
    score.clip_count = Phase.CODA
    score.initial_clip = Phase.INTACT
    for i in Phase.CODA:
        var clip := _read_clip(i)
        if clip == null:
            return
        score.set_clip_name(i, Phase.keys()[i])
        score.set_clip_stream(i, clip)
        if i < Phase.PURGE:
            score.add_transition(i, i + 1, AudioStreamInteractive.TRANSITION_FROM_TIME_NEXT_BEAT,
                AudioStreamInteractive.TRANSITION_TO_TIME_START, AudioStreamInteractive.FADE_CROSS,
                CROSS * BPMS[i] / 60.0)
    # 震えとパージからの加速は連続した20秒。末尾で猛攻の頭へつなぐ。
    score.set_clip_auto_advance_next_clip(Phase.PURGE, Phase.FURY)
    score.set_clip_auto_advance(Phase.PURGE, AudioStreamInteractive.AUTO_ADVANCE_ENABLED)
    score.add_transition(Phase.PURGE, Phase.FURY, AudioStreamInteractive.TRANSITION_FROM_TIME_END,
        AudioStreamInteractive.TRANSITION_TO_TIME_START, AudioStreamInteractive.FADE_CROSS, CROSS)
    stream = score
    play()
    _playback = get_stream_playback() as AudioStreamPlaybackInteractive
    _target = Phase.INTACT
    _sent = Phase.INTACT


func stop_battle() -> void:
    set_process(false)
    stop()
    _playback = null
    _target = -1
    _sent = -1


func on_defeated() -> float:
    # 破壊音楽の予約や自動進行をここで破棄。撃破音を一度だけ頭から鳴らす。
    stop_battle()
    if _coda == null:
        return 0.0
    stream = _coda
    play()
    return _coda.get_length()


func set_break_count(count: int) -> void:
    if _playback == null or not playing or count <= _target:
        return
    _target = mini(count, Phase.PURGE)
    _schedule_next()


func passage_started() -> bool:
    # 音源を読めない場合も戦闘は進める。
    return _playback == null or not playing or _playback.get_current_clip_index() >= Phase.PURGE


func _schedule_next() -> void:
    # 連続破壊でも再生中の区間が切り替わってから次の拍を予約する。
    if _sent < _target and _playback.get_current_clip_index() == _sent:
        _sent += 1
        _playback.switch_to_clip(_sent)
    set_process(_sent < _target)


func _process(_delta: float) -> void:
    if playing and _playback != null:
        _schedule_next()
    else:
        set_process(false)
