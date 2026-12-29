extends Node
## Iron Fang 改訂B。操作区間の長さは戦闘側が決める。m は本編、h は出口直前の短い反復。
## m7 は首の崩落→穴の前、m10 は覚醒→降着→第1段階をそれぞれ一続きで収録。
const LOOP := {
    "m0": 2.5, "m1": 2.5, "m2": 10.0 / 3.0, "m3": 5.0 / 3.0,
    "m4": 5.0 / 3.0, "m5": 2.5, "m6": 2.5, "m7": 65.0 / 6.0,
    "m9": 5.0, "m10": 30.0, "m11": 2.25, "m12": 3.75, "m13": 2.25,
    "m14": 5.0, "m15": -1.0
}
const JOIN := {"m7": 0.72, "h8": 0.33, "m9": 0.46, "m10": 0.43,
    "m14": 0.366, "m15": 0.046, "h14": 0.205, "h16": 0.112}
const Mix = preload("res://scripts/sera_audio_mix.gd")
const LEVEL_DB := -1.0
# 崩落から内部へ入る間だけ少し補う。着地と最後の余韻には触れない。
const INNER := ["m7", "h8", "m9", "h9"]
const LAND := 21.63
var c: Node
var bank := {}
var front: AudioStreamPlayer
var back: AudioStreamPlayer
var cue := ""
var phase := -1
var span := 0.0
var elapsed := 0.0
var exit_gain := 0.0
var level := 1.0
var active := false
var cue_seconds := 0.0

func prepare(climb: Node) -> void:
    c = climb
    front = AudioStreamPlayer.new()
    back = AudioStreamPlayer.new()
    front.name = "IronFangAMusic"
    back.name = "IronFangBMusic"
    front.bus = Mix.MUSIC
    back.bus = Mix.MUSIC
    add_child(front)
    add_child(back)
    for k in LOOP:
        _read(k, LOOP[k])
    for i in [0, 1, 2, 3, 4, 5, 6, 8, 9, 11, 12, 13, 14, 16]:
        _read("h%d" % i, 0.0)
    c.connect(&"phase", _phase)
    # show は Node3D のメソッド名でもあるので台本ノードをプロパティから明示的に取る。
    var director := c.get("show") as Node
    if director != null and director.has_signal(&"guard_landed"):
        director.connect(&"guard_landed", landed)

func _read(k: String, offset: float) -> void:
    var path := "res://mega/snd/iron_%s.snd" % k
    var stream := AudioStreamOggVorbis.load_from_buffer(FileAccess.get_file_as_bytes(path))
    if stream == null: stream = AudioStreamOggVorbis.load_from_file(path)
    if stream == null:
        push_warning("Iron Fang: " + k)
        return
    stream.loop = offset >= 0.0
    stream.loop_offset = maxf(0.0, offset)
    bank[k] = stream

func _phase(n: int) -> void:
    phase = n

func start() -> void:
    active = true
    _choose()

func stop() -> void:
    active = false
    front.stop()
    back.stop()

func _physics_process(dt: float) -> void:
    if not active: return
    if c.over:
        stop()
        return
    if elapsed < span:
        elapsed = minf(elapsed + dt, span)
        var angle := PI * 0.5 * elapsed / span
        front.volume_linear = level * pow(sin(angle), 1.24)
        back.volume_linear = maxf(0.00001, exit_gain * pow(maxf(0.0, cos(angle)), 1.24))
        if elapsed >= span: back.stop()
    cue_seconds += dt
    if cue == "m15": return
    # 復帰時に再生だけが止まった場合。着地・崩落の一発目や核破壊の余韻は繰り返さない。
    if not front.playing and not front.stream_paused and front.stream != null:
        var restart := 0.0
        if cue == "m7": restart = minf(10.77, cue_seconds)
        if cue == "m10": restart = minf(27.75, cue_seconds)
        front.play(restart)
    _choose()

func _period(k: String) -> float:
    # 覚醒の終端からは160 BPM。撃破で144へ戻す時にも拍内の位置を引き継ぐ。
    return 0.75 if k in ["m10", "m11", "m12", "m13", "h11", "h12", "h13"] else 5.0 / 6.0

func _play(k: String) -> void:
    if k == cue or not bank.has(k): return
    var period := _period(k)
    var pos := 0.0
    if front.playing and not k in ["m7", "m10", "m11", "m15"]:
        # 同じ拍の途中へ継ぐ。ボタン入力やダメージ確定を次の拍まで待たせない。
        var prev := _period(cue)
        pos = fposmod(front.get_playback_position() + AudioServer.get_time_since_last_mix(), prev) * period / prev
        if k == "h16": pos = fposmod(pos, period * 0.5)
    var tmp := back
    back = front
    front = tmp
    front.stop()
    front.stream = bank[k]
    exit_gain = back.volume_linear
    span = JOIN.get(k, 0.121 if k.begins_with("h") else 0.154) if back.playing else 0.0
    elapsed = 0.0
    level = db_to_linear(LEVEL_DB + (2.0 if k in INNER else 0.0))
    front.volume_linear = level if span == 0.0 else 0.00001
    front.play(pos)
    cue = k
    cue_seconds = pos

func landed() -> void:
    # 通常は再生を継続。長い描画停止で画と音がずれた場合だけ、着地の頭に戻す。
    if cue == "m10" and absf(front.get_playback_position() - LAND) > 0.12:
        front.seek(LAND)

func _choose() -> void:
    var f: Dictionary = c.foes
    var s: String = c.surf
    var jumping: bool = not c.leap.is_empty()
    if s == "core":
        if f.core.hp <= 0.0:
            _play("m15")
        elif f.warden.hp <= 0.0:
            if f.core.hp <= 0.5: _play("h16")
            elif f.core.hp < 1.0 or (c.gate_open and c.me().z > 21.0): _play("h14")
            else: _play("m14")
        elif phase < 0:
            _play("m10")
        elif phase < c.gstage or f.warden.hp <= float(c.FLOORS[phase]) + 0.06:
            _play("h%d" % (11 + phase))
        elif phase != 0 or cue != "m10":
            # 再戦は直接 m11。初回は同じストリームが27.75秒で戦闘へ入る。
            _play("m%d" % (11 + phase))
        return
    if s in ["sh0", "sh1", "sh2", "sh3", "keel"]:
        _play("h9" if s == "keel" and c.me().z > -14.0 else "m9")
        return
    match c.pt:
        "S9":
            if cue != "m7": _play("h8")
        "S7":
            if f.raw.hp <= 0.0: _play("m7")
            else: _play("h6" if f.raw.hp <= 0.30 else "m6")
        "S6": _play("h5" if f.face.hp <= 0.35 else "m5")
        "S5": _play("h4" if s == "bed" and jumping else "m4")
        "S4": _play("h3" if s == "deck3" and jumping else "m3")
        _:
            if s == "deck1_m" and jumping: _play("h1")
            elif s in ["roof", "deck2"]: _play("h2")
            elif s in ["deck1_m", "barrel"] or c.hd != "": _play("m2")
            elif f.track.hp <= 0.0: _play("m1")
            else: _play("h0" if f.track.hp <= 0.30 else "m0")
