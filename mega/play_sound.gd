extends Node
## 操作版の音。snd() で積まれた「時刻・名前・大きさ」を、その時刻に鳴らす。本編のBGMは iron_fang.gd が担当する
const LOUD := {"foot": 0.5, "shot": 0.7, "roar": 1.25, "slam": 1.1}
# 機構の反復にわずかな個体差を付ける。予告音、着地、核破壊のタイミングは固定。
const TEXTURE := ["foot", "shot", "clank", "break", "boom", "drag", "creak", "steam", "swing", "chain"]
const PITCH := [1.0, 0.958, 1.018, 0.982, 0.942, 1.01, 0.977]
var turns := {}
var pitches: Array[float] = []
var c: Node; var bank := {}; var pool: Array = []; var last := {}; var next := 0; var slow := 1.0
func _ready() -> void:
    c = get_parent()
    for i in 18:
        var p := AudioStreamPlayer.new()
        add_child(p)
        pool.append(p)
        pitches.append(1.0)
    for k in ["alarm", "siren", "boom", "boost", "break", "cannon", "chain", "charge", "clank", "creak", "drag", "engine", "foot", "guard", "hit1", "hit2", "hit3", "lock", "missile", "pop", "roar", "shot", "slam", "steam", "step", "sting", "swing", "winch",
            "sole", "jet", "exhaust", "armor", "ricochet", "shield",
            "wall", "land", "coil", "crack", "shatter"]:
        var b := FileAccess.get_file_as_bytes("res://mega/snd/%s.snd" % k)
        if b.size() > 0: bank[k] = AudioStreamOggVorbis.load_from_buffer(b)

var second_hit: AudioStreamPlayer

## 専用シーン内の再生ノードだけを差し替える。接地、命中、噴射の判定は本編と共通。
func bind_combat(battle: Node) -> void:
    var slots := {"footstep_audio": "sole", "hit_audio": "hit1",
        "melee_finisher_audio": "hit3", "player_hit_audio": "armor",
        "player_bullet_hit_audio": "ricochet", "guard_bullet_hit_audio": "shield"}
    for k in slots:
        var p := battle.get(k) as AudioStreamPlayer
        if p != null and bank.has(slots[k]): p.stream = bank[slots[k]]
    # 同じプレイヤーの stream を替えると、初段の余韻まで切れてしまう。
    if battle.hit_audio != null and bank.has("hit2"):
        second_hit = AudioStreamPlayer.new()
        second_hit.stream = bank.hit2
        second_hit.volume_db = battle.hit_audio.volume_db
        second_hit.max_polyphony = battle.hit_audio.max_polyphony
        add_child(second_hit)
    var engine: Node = battle.thruster_audio
    if engine != null and bank.has("exhaust") and bank.has("jet"):
        var stream: AudioStreamOggVorbis = bank.exhaust
        stream.loop = true
        engine.sustained.stream = stream
        engine.acceleration.stream = bank.jet
        engine.sound_ready = true

## 鳴っている音を、sec 秒で消す。まだ鳴っていない予約も取り消す
func hush(k: String, sec: float) -> void:
    c.log_snd = c.log_snd.filter(func(q): return q[1] != k)
    for p in pool: if p.playing and p.stream == bank.get(k): var w := create_tween(); w.tween_property(p, "volume_db", -50.0, sec); w.tween_callback(p.stop)

func _voice() -> int:
    # 残響を切らないように、空きがあれば順番を飛ばす。
    for offset in pool.size():
        var slot := (next + offset) % pool.size()
        if not pool[slot].playing:
            next = (slot + 1) % pool.size()
            return slot
    var oldest := next
    next = (next + 1) % pool.size()
    return oldest

func _physics_process(_d: float) -> void:
    if slow != c.pace:
        slow = c.pace
        for i in pool.size():
            pool[i].pitch_scale = pitches[i] * lerpf(0.42, 1.0, slow)
    var keep: Array = []
    for q in c.log_snd:
        if q[0] > c.T: keep.append(q); continue
        var k: String = q[1]
        if not bank.has(k) or c.T - last.get(k, -9.0) < 0.06 or c.T - q[0] > 0.3: continue
        last[k] = c.T
        var slot := _voice()
        var p: AudioStreamPlayer = pool[slot]
        pitches[slot] = 1.0
        if k in TEXTURE:
            var turn: int = turns.get(k, 0)
            pitches[slot] = PITCH[turn]
            turns[k] = (turn + 1) % PITCH.size()
        p.stream = bank[k]
        p.pitch_scale = pitches[slot] * lerpf(0.42, 1.0, slow)
        p.volume_db = linear_to_db(clampf(q[2] * 0.62 * LOUD.get(k, 1.0), 0.02, 1.2))
        p.play()
    c.log_snd = keep
