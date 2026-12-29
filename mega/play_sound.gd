extends Node
## 操作版の音。snd() で積まれた「時刻・名前・大きさ」を、その時刻に鳴らす。本編のBGMは iron_fang.gd が担当する
const LOUD := {"foot": 0.5, "shot": 0.7, "roar": 1.25, "slam": 1.1}
var c: Node; var bank := {}; var pool: Array = []; var last := {}; var next := 0; var slow := 1.0
func _ready() -> void:
    c = get_parent()
    for i in 18: var p := AudioStreamPlayer.new(); add_child(p); pool.append(p)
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

func _physics_process(_d: float) -> void:
    if slow != c.pace: slow = c.pace; for q in pool: q.pitch_scale = lerpf(0.42, 1.0, slow)      # 時間が遅くなると、音も低く伸びる
    var keep: Array = []
    for q in c.log_snd:
        if q[0] > c.T: keep.append(q); continue
        var k: String = q[1]
        if not bank.has(k) or c.T - last.get(k, -9.0) < 0.06 or c.T - q[0] > 0.3: continue      # 同じ音の重なりを抑える
        last[k] = c.T; var p: AudioStreamPlayer = pool[next]; next = (next + 1) % pool.size(); p.stream = bank[k]; p.volume_db = linear_to_db(clampf(q[2] * 0.62 * LOUD.get(k, 1.0), 0.02, 1.2)); p.play()
    c.log_snd = keep
