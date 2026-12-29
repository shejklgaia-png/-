extends Node
## 操作版の音。snd() で積まれた「時刻・名前・大きさ」を、その時刻に鳴らす。本編のBGMは iron_fang.gd が担当する
const LOUD := {"foot": 0.5, "shot": 0.7, "roar": 1.25, "slam": 1.1}
# 機構の反復にわずかな個体差を付ける。予告音、着地、核破壊のタイミングは固定。
const TEXTURE := ["foot", "shot", "clank", "break", "boom", "drag", "creak", "steam", "swing", "chain"]
const PITCH := [1.0, 0.958, 1.018, 0.982, 0.942, 1.01, 0.977]
# 弾幕と補助機構は、警報・足音・ボスの打撃に使う18声を奪わない。
# 満杯の時は、同じか低い優先度の音のうち、優先度が最も低く古いものを譲る。
const ACTIONS := {
    "mob_rotor": 0, "mob_jump": 0, "mob_land": 1, "mob_depart": 0, "mob_attach": 1,
    "mob_fly_shot": 2, "mob_run_shot": 2, "mob_ricochet": 0, "mob_wreck": 1,
    "mob_flyby": 1, "mob_release": 2, "mob_bomb": 1, "mob_rocket": 2, "mob_burst": 1,
    "mob_scan": 3, "mob_lock": 3, "mob_beam": 3, "mob_turret": 2,
    "mob_hoist": 1, "mob_brake": 1, "mob_shield": 2, "mob_vent": 1,
}
# 小型機と大型部位は別々に、実際に鳴る時だけ次の録音へ進める。
const SMALL_WRECK := ["mob_wreck", "mob_wreck_b", "mob_wreck_c"]
const LARGE_WRECK := ["wreck", "wreck_b", "wreck_c"]
var small_index := 0
var large_index := 0
const ACTION_VOICES := 10
var action_pool: Array[AudioStreamPlayer] = []
var action_pitch: Array[float] = []
var action_rank: Array[int] = []
var action_order: Array[int] = []
var pending_actions := {}
var action_serial := 0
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
    for i in ACTION_VOICES:
        var p := AudioStreamPlayer.new()
        add_child(p)
        action_pool.append(p)
        action_pitch.append(1.0)
        action_rank.append(0)
        action_order.append(0)
    for k in ["alarm", "siren", "boom", "boost", "break", "cannon", "chain", "charge", "clank", "creak", "drag", "engine", "foot", "guard", "hit1", "hit2", "hit3", "lock", "missile", "pop", "roar", "shot", "slam", "steam", "step", "sting", "swing", "winch",
            "sole", "jet", "exhaust", "armor", "ricochet", "shield",
            "wall", "land", "coil", "crack", "shatter", "wreck_core"] + ACTIONS.keys() + SMALL_WRECK.slice(1) + LARGE_WRECK:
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

func reset_actions() -> void:
    pending_actions.clear()
    for p in action_pool: p.stop()
    action_serial = 0

func queue_action(k: String, gain: float) -> void:
    if not ACTIONS.has(k) or not bank.has(k): return
    # 同一コマの同種の発音だけを合算。別のコマの連射は間引かない。
    var power: float = pending_actions.get(k, 0.0)
    pending_actions[k] = minf(1.0, power + gain * gain)

func _action_voice(rank: int) -> int:
    var best := -1
    for i in ACTION_VOICES:
        if not action_pool[i].playing: return i
        if action_rank[i] > rank: continue
        if best < 0 or action_rank[i] < action_rank[best]:
            best = i
        elif action_rank[i] == action_rank[best] and action_order[i] < action_order[best]:
            best = i
    return best

func _clip(k: String) -> AudioStream:
    var name_: String = k
    if k == "mob_wreck":
        name_ = SMALL_WRECK[small_index]
        small_index = (small_index + 1) % SMALL_WRECK.size()
    elif k == "wreck":
        name_ = LARGE_WRECK[large_index]
        large_index = (large_index + 1) % LARGE_WRECK.size()
    return bank.get(name_, bank[k])

func _flush_actions() -> void:
    for k in pending_actions:
        var rank: int = ACTIONS[k]
        var i := _action_voice(rank)
        if i < 0: continue
        action_serial += 1
        action_order[i] = action_serial
        action_rank[i] = rank
        var p := action_pool[i]
        var turn: int = turns.get(k, 0)
        action_pitch[i] = 1.0 if rank == 3 else PITCH[turn]
        turns[k] = (turn + 1) % PITCH.size()
        p.stream = _clip(k)
        p.pitch_scale = action_pitch[i] * lerpf(0.42, 1.0, slow)
        p.volume_db = linear_to_db(0.62 * sqrt(pending_actions[k]))
        p.play()
    pending_actions.clear()

func _physics_process(_d: float) -> void:
    if slow != c.pace:
        slow = c.pace
        for i in pool.size():
            pool[i].pitch_scale = pitches[i] * lerpf(0.42, 1.0, slow)
        for i in action_pool.size():
            action_pool[i].pitch_scale = action_pitch[i] * lerpf(0.42, 1.0, slow)
    var keep: Array = []
    for q in c.log_snd:
        if q[0] > c.T: keep.append(q); continue
        var k: String = q[1]
        if ACTIONS.has(k):
            if c.T - q[0] <= 0.3: queue_action(k, q[2])
            continue
        if not bank.has(k) or c.T - last.get(k, -9.0) < 0.06 or c.T - q[0] > 0.3: continue
        last[k] = c.T
        var slot := _voice()
        var p: AudioStreamPlayer = pool[slot]
        pitches[slot] = 1.0
        if k in TEXTURE:
            var turn: int = turns.get(k, 0)
            pitches[slot] = PITCH[turn]
            turns[k] = (turn + 1) % PITCH.size()
        p.stream = _clip(k)
        p.pitch_scale = pitches[slot] * lerpf(0.42, 1.0, slow)
        p.volume_db = linear_to_db(clampf(q[2] * 0.62 * LOUD.get(k, 1.0), 0.02, 1.2))
        p.play()
    c.log_snd = keep
    if not pending_actions.is_empty(): _flush_actions()
