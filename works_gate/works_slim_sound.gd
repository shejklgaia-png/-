extends Node
## 戦闘共通のプレイヤー音源と白色工廠の専用音源。戦闘中はファイルを開かない。
## SeraAudioMix がシーン内の AudioStreamPlayer を SERA SE バスへ振り分ける。
const ROOT := "res://works_gate/slim_se/"
var include_boss := false
const PLAYER_LOOPS := ["run", "jet"]
const BOSS_LOOPS := ["idle", "drive", "turn", "focus", "piston", "drag", "fill", "beam"]
const BOSS_HITS := [
    "start", "stride", "brace", "foot_a", "foot_b", "foot_c", "foot_d",
    "raise", "fold", "swing_load", "aim", "plunge", "flick", "arc", "stomp",
    "gouge", "scrape", "connect", "brake_boss", "return", "open", "shut",
    "buckle", "break", "plate", "spark", "collapse", "bounce", "recover_boss",
    "mount", "charge", "pin", "fire", "discharge", "death", "sag", "dying", "off"
]
const PLAYER_HITS := [
    "step_a", "step_b", "ignite", "engage", "brake", "dash", "jump", "land", "draw",
    "swing1", "swing2", "swing3", "heavy1", "heavy2", "heavy3",
    "cut_hit", "finish_hit", "bash", "bash_hit",
    "kick", "kick_hit", "flip", "guard_up", "guard_down", "block", "beam_block",
    "beam_hit", "shatter", "damage", "flinch", "slam", "rise", "empty", "recover", "lock", "ko"
]
const VOICES := 14
var _bank: Dictionary = {}
var _pool: Array[AudioStreamPlayer] = []
var _channels: Array[AudioStreamPlayer] = []
var _motors: Dictionary = {}
var _gain: Dictionary = {}
var _next := 0
var active := false


func _ready() -> void:
    var loops := PLAYER_LOOPS.duplicate()
    var hits := PLAYER_HITS.duplicate()
    if include_boss:
        loops.append_array(BOSS_LOOPS)
        hits.append_array(BOSS_HITS)
    _prepare_bank(ROOT, loops, hits)


## make_update.py が戦闘別にまとめた元の Ogg を、入場時に一度だけ展開する。
## 先頭は展開長 u32。各レコードは名前長 u8、音源長 u32、UTF-8 名、音源の順。
static func _read_packed_clips(path: String) -> Dictionary:
    var packed := FileAccess.get_file_as_bytes(path)
    if packed.size() <= 4:
        return {}
    var size := packed.decode_u32(0)
    if size == 0 or size > 16 * 1024 * 1024:
        return {}
    var raw := packed.slice(4).decompress(size, FileAccess.COMPRESSION_ZSTD)
    if raw.size() != size:
        return {}
    packed.clear()
    var clips := {}
    var offset := 0
    while offset < size:
        if size - offset < 5:
            return {}
        var name_size := raw.decode_u8(offset)
        var clip_size := raw.decode_u32(offset + 1)
        offset += 5
        if name_size == 0 or clip_size == 0 or name_size + clip_size > size - offset:
            return {}
        var key := raw.slice(offset, offset + name_size).get_string_from_utf8()
        offset += name_size
        if key.is_empty() or clips.has(key):
            return {}
        clips[key] = AudioStreamOggVorbis.load_from_buffer(raw.slice(offset, offset + clip_size))
        offset += clip_size
    return clips


## 音源と同時発音枠は機体ごとに独立。エディタや個別音源のみの構成も維持する。
func _prepare_bank(folder: String, loops: Array, hits: Array) -> void:
    var path := folder + "bank.sbz"
    var clips := {}
    if folder != ROOT and FileAccess.file_exists(path):
        clips = _read_packed_clips(path)
    for key: String in loops + hits:
        var clip: AudioStreamOggVorbis = clips.get(key)
        if clip == null:
            var data := FileAccess.get_file_as_bytes(folder + key + ".snd")
            if not data.is_empty():
                clip = AudioStreamOggVorbis.load_from_buffer(data)
        if clip == null:
            push_error("SE: " + folder + key)
            continue
        clip.loop = key in loops
        _bank[key] = clip
    for i in VOICES:
        _pool.append(_channel("Hit%d" % i))
    for key: String in loops:
        if _bank.has(key) and key != "beam" and key != "jet": # 砲とノズルは親のフェードを使う
            _motors[key] = channel(key, -80.0)
            _gain[key] = 0.0


func _channel(label: String) -> AudioStreamPlayer:
    var p := AudioStreamPlayer.new()
    p.name = "WorksSE_" + label
    add_child(p)
    return p


func bind_clip(p: AudioStreamPlayer, key: String) -> void:
    if p == null or not _bank.has(key):
        return
    p.stream = _bank[key]
    _channels.append(p)


func channel(key: String, db: float) -> AudioStreamPlayer:
    var p := _channel(key)
    bind_clip(p, key)
    p.volume_db = db
    return p


func one(key: String, db: float = -10.0, pitch: float = 1.0) -> void:
    if not active or not _bank.has(key):
        return
    # 短音が密集しても、まず空き、次に一番小さい音から使う。
    var slot := _next
    for i in VOICES:
        var k := (_next + i) % VOICES
        if not _pool[k].playing:
            slot = k
            break
        if _pool[k].volume_db < _pool[slot].volume_db:
            slot = k
    var p := _pool[slot]
    # 破片などの小音で、発音中の砲撃や撃破音を切らない。
    if p.playing and db < p.volume_db - 4.0:
        return
    _next = (slot + 1) % VOICES
    p.stream = _bank[key]
    p.pitch_scale = pitch
    p.volume_db = db
    p.play()


## 始動と停止だけで再生を切り替え、継続中は同じ音の回転とゲインを追従させる。
func looping(key: String, moving: bool, db: float, pitch: float, delta: float) -> void:
    if not active or not _motors.has(key):
        return
    var p: AudioStreamPlayer = _motors[key]
    var level: float = _gain[key]
    if not moving and level <= 0.0:
        return
    level = move_toward(level, 1.0 if moving else 0.0, delta / (0.065 if moving else 0.145))
    _gain[key] = level
    if level <= 0.0:
        p.stop()
        return
    p.volume_db = db + linear_to_db(level)
    if p.playing:
        p.pitch_scale = move_toward(p.pitch_scale, pitch, 3.4 * delta)
    else:
        p.pitch_scale = pitch
        p.play()


func clear() -> void:
    active = false
    for p in _pool:
        p.stop()
    for p in _channels:
        if is_instance_valid(p):
            p.stop()
    for key in _gain:
        _gain[key] = 0.0
