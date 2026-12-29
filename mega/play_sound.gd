extends Node
## 操作版の音。snd() で積まれた「時刻・名前・大きさ」を、その時刻に鳴らす。BGMはページ側が流す
const LOUD := {"foot": 0.5, "shot": 0.7, "roar": 1.25, "slam": 1.1}
var c: Node; var bank := {}; var pool: Array = []; var last := {}; var next := 0; var slow := 1.0
func _ready() -> void:
    c = get_parent()
    for i in 18: var p := AudioStreamPlayer.new(); add_child(p); pool.append(p)
    for k in ["alarm", "siren", "boom", "boost", "break", "cannon", "chain", "charge", "clank", "creak", "drag", "engine", "foot", "guard", "hit1", "hit2", "hit3", "lock", "missile", "pop", "roar", "shot", "slam", "steam", "step", "sting", "swing", "winch"]:
        var b := FileAccess.get_file_as_bytes("res://mega/snd/%s.snd" % k)
        if b.size() > 0: bank[k] = AudioStreamOggVorbis.load_from_buffer(b)
func _physics_process(_d: float) -> void:
    if slow != c.pace: slow = c.pace; for q in pool: q.pitch_scale = lerpf(0.42, 1.0, slow)      # 時間が遅くなると、音も低く伸びる
    var keep: Array = []
    for q in c.log_snd:
        if q[0] > c.T: keep.append(q); continue
        var k: String = q[1]
        if not bank.has(k) or c.T - last.get(k, -9.0) < 0.06 or c.T - q[0] > 0.3: continue      # 同じ音の重なりを抑える
        last[k] = c.T; var p: AudioStreamPlayer = pool[next]; next = (next + 1) % pool.size(); p.stream = bank[k]; p.volume_db = linear_to_db(clampf(q[2] * 0.62 * LOUD.get(k, 1.0), 0.02, 1.2)); p.play()
    c.log_snd = keep
