extends "res://works_gate/works_slim_sound.gd"
## ロー・ハイ共通。再生の時計は演技と同じ。命中・掴み・破断は戦闘側で確定してから鳴らす。
const Moves = preload("res://kite_gate/kite_moves.gd")
const LOOPS := ["turbine", "vector", "actuator", "reheat", "skid", "wing_edge", "slipstream", "rotor"]
const HITS := [
    "approach", "tuck", "deploy", "bolt", "rise", "brace", "rotate", "cock", "mark",
    "recover", "cool", "foot_l", "foot_r", "step_up", "land", "brake", "pulse", "boost",
    "evade", "pass", "bank", "dive", "prime", "flare", "spiral", "rattle", "gust_l", "gust_r",
    "pierce", "sweep", "slice", "heel", "round", "talon", "rush", "reach", "catch", "lift",
    "unclamp", "bury", "extract", "throw", "quake", "cut", "blunt", "guard", "drill_1",
    "drill_2", "drill_3", "eject", "armor", "wing", "tear", "stagger", "knee", "arc_fault",
    "fail", "sputter", "crash", "rebound", "shutdown"
]
## [クリップ秒, 音, dB, 任意の音程]。MOVES にない関節動作だけをここに置く。
const ENTRY := [
    [Moves.ENTRY_FROM, "approach", -9], [1.62, "deploy", -10], [2.43, "bolt", -12],
    [2.74, "brake", -15], [Moves.ENTRY_LAND, "land", -7], [3.10, "foot_r", -15],
    [3.95, "rise", -12], [4.36, "foot_l", -16], [4.85, "boost", -12, 1.09]
]
## 壊れる、よろける、倒れる動作。もがく時の咳き込みと、点き直す時の噴射も、ここだけで決める
const HURT := {
    "下半身破壊": [[0.0, "stagger", -9, 0.82], [0.54, "crash", -7], [0.74, "knee", -12], [1.20, "sputter", -11], [1.84, "knee", -11, 0.84], [2.34, "prime", -10],
        [Moves.RELIGHT, "flare", -6], [2.74, "rise", -10, 0.88], [3.42, "cool", -14]],
    "片翼折れ": [[0.0, "stagger", -11], [0.46, "land", -9, 0.92], [0.62, "brace", -14, 0.8], [1.14, "sputter", -12], [1.60, "boost", -9], [2.24, "rebound", -15]],
    "両翼折れ": [[0.0, "stagger", -10, 0.9], [0.47, "crash", -6, 1.05], [0.74, "rebound", -12], [1.26, "extract", -12], [1.44, "rise", -11, 0.86], [1.72, "prime", -10, 1.15], [2.64, "boost", -9, 1.1], [3.10, "cool", -15]],
    "Down": [[0.0, "arc_fault", -10], [0.36, "land", -9, 0.86], [0.74, "sputter", -10], [1.42, "knee", -9, 0.8], [1.62, "sputter", -11, 0.88], [2.44, "stagger", -12, 0.74], [2.90, "crash", -6], [3.06, "rebound", -11], [3.24, "shutdown", -9]],
    "よろけ・前": [[0.02, "stagger", -13, 1.1], [0.30, "knee", -12], [0.74, "brace", -14, 0.8], [0.94, "sputter", -14], [1.24, "knee", -15], [1.42, "boost", -13], [1.60, "rise", -13]],
    "よろけ・横": [[0.02, "stagger", -13, 1.05], [0.34, "knee", -11], [0.72, "brace", -14, 0.78], [0.98, "boost", -13], [1.46, "brake", -14]],
    "よろけ・平手": [[0.02, "stagger", -13, 1.05], [0.36, "knee", -11], [0.66, "brace", -14, 0.78], [0.98, "boost", -13], [1.46, "brake", -14]],
    "よろけ・払い": [[0.02, "stagger", -13, 1.05], [0.34, "knee", -11], [0.66, "brace", -14, 0.78], [0.98, "boost", -13], [1.46, "brake", -14]],
    "よろけ・転輪": [[0.02, "stagger", -13, 1.1], [0.30, "knee", -12], [0.60, "brace", -14, 0.8], [0.78, "sputter", -14], [1.10, "knee", -15], [1.24, "boost", -13], [1.42, "rise", -13]],
    "よろけ・着地": [[0.02, "stagger", -13], [0.10, "land", -10, 0.86], [0.36, "knee", -12], [1.04, "sputter", -12], [1.64, "knee", -13, 0.88], [2.08, "boost", -11], [2.24, "rise", -13]]
}
const WHIFF := [[1.27, "bury", -8], [1.88, "brace", -13, 0.82], [2.34, "extract", -10], [2.86, "recover", -14]]
const SWEEP := [[0.0, "rotate", -12], [0.40, "brace", -15], [1.20, "brake", -13], [1.85, "recover", -15]]
const ARC := [[0.14, "tuck", -11], [0.72, "bolt", -14], [1.08, "pass", -10], [1.62, "deploy", -12], [3.23, "recover", -13]]
const JOINTS := {
    1: SWEEP, 2: SWEEP,
    3: [[0.0, "brace", -12], [0.72, "mark", -12], [0.98, "dive", -12, 1.42], [1.84, "brace", -13, 0.83], [2.30, "extract", -10]],
    4: [[0.0, "brace", -12], [0.80, "rotate", -14, 1.26], [1.52, "recover", -14]],
    5: [[0.15, "tuck", -11], [0.73, "bolt", -13], [0.96, "pass", -9], [1.45, "deploy", -12], [3.05, "recover", -13]],
    6: ARC, 7: ARC,
    8: [[0.13, "tuck", -11], [0.75, "bolt", -13], [0.90, "pass", -10], [1.46, "bank", -10],
        [2.20, "pass", -9, 0.91], [2.72, "deploy", -11], [4.41, "recover", -13]],
    9: [[0.15, "tuck", -11], [0.68, "bolt", -13], [1.26, "deploy", -12], [Moves.SETTLED, "mark", -8],
        [1.72, "dive", -9], [2.42, "foot_r", -12], [3.33, "rise", -13]],
    10: [[0.0, "cock", -12], [0.82, "reach", -10], [1.42, "tuck", -13], [1.55, "lift", -10],
        [2.14, "bank", -13], [2.38, "deploy", -14, 1.45], [2.43, "dive", -11, 1.35], [3.40, "rise", -12]],
    11: [[0.0, "rotate", -12, 1.22], [0.30, "brace", -15], [1.40, "recover", -13]],
    12: [[0.0, "cock", -11], [0.32, "foot_r", -16], [0.98, "step_up", -15], [1.26, "foot_l", -16],
        [1.60, "foot_r", -14], [1.80, "rotate", -13], [2.22, "cock", -11, 1.15], [2.39, "bolt", -10], [3.01, "tuck", -12, 1.3], [3.35, "bolt", -14],
        [3.39, "pass", -10], [3.91, "deploy", -12], [5.47, "recover", -13]],
    13: [[0.0, "cock", -12], [0.40, "brace", -14], [1.19, "talon", -12, 0.89],
        [1.46, "brake", -11], [2.40, "rise", -12], [2.90, "foot_l", -14]],
    14: [[0.0, "step_up", -14], [0.18, "evade", -9], [0.62, "brake", -12], [1.05, "bolt", -15]],
    15: [[0.12, "tuck", -12], [0.64, "bolt", -13], [0.70, "spiral", -9]],
    16: [[0.0, "pierce", -7], [0.70, "deploy", -12], [1.60, "knee", -15], [3.45, "recover", -13]],
    17: [[1.10, "deploy", -12], [2.00, "knee", -15], [3.87, "recover", -13]],
    19: [[0.0, "rotate", -12], [0.38, "cock", -12, 0.9], [0.90, "dive", -12, 1.4]],
    20: [[0.0, "cock", -12, 1.1], [0.86, "bolt", -13], [1.00, "rotate", -9, 1.3], [1.46, "brake", -13]],
    21: [[0.0, "rotate", -12], [0.38, "cock", -12, 0.9], [0.90, "dive", -12, 1.4]],
    22: [[0.0, "cock", -12], [0.40, "brace", -14], [1.19, "talon", -12, 0.89], [1.46, "brake", -11], [2.40, "rise", -12]],
    18: [[0.0, "rotate", -12, 1.1], [0.44, "cock", -12, 0.85], [0.90, "bolt", -11], [1.00, "rotate", -9, 1.2], [1.34, "rotate", -10, 1.3], [1.66, "brake", -12]]
}
## 振り始めは判定の少し前。1つの軌跡に複数の斬撃がある場合も、判定の本数に合わせる。
const SWINGS := {
    1: ["sweep"], 2: ["sweep"], 3: ["heel"], 4: ["round", "heel"], 5: ["slice"],
    6: ["sweep"], 7: ["sweep"], 8: ["slice", "slice"], 9: ["talon"], 11: ["heel"],
    12: ["talon", "talon", "round", "slice"], 13: ["rush"], 18: ["sweep"], 19: ["talon"], 20: ["sweep"], 21: ["talon"], 22: ["rush"]
}
var _phase := ""
var _clip := ""
var _time := -1.0
var _open := false
var _range_db := 0.0
var _yaw := 0.0
var _turn := 0.0
var _pitch := 1.0

func _ready() -> void:
    _prepare_bank("res://kite_gate/se/", LOOPS, HITS)

func _cue(key: String, db: float, pitch: float = 1.0) -> void:
    one(key, db + _range_db, pitch * _pitch)

func _sequence(rows: Array, t: float) -> void:
    for row: Array in rows:
        if float(row[0]) > _time and float(row[0]) <= t:
            _cue(row[1], row[2], float(row[3]) if row.size() == 4 else 1.0)

func _attack(m: Moves, t: float) -> void:
    if m.clip == Moves.WHIFF:
        _sequence(WHIFF, t)
        return
    var data: Dictionary = Moves.MOVES[m.id]
    _sequence(JOINTS[m.id], t)
    if SWINGS.has(m.id):
        for i in data.hit.size():
            var at := float(data.hit[i][0]) - 0.065
            if _time < at and t >= at:
                _cue(SWINGS[m.id][i], -9.0, 1.04 if i == 0 else 0.96)
    if data.has("shock") and _time < float(data.shock[0]) and t >= float(data.shock[0]):
        _cue("quake", -6.0, 0.91 if m.id == 9 else 1.0)
    for beat: Array in data.beat:
        if beat[1] == "strike" and beat[2] != "Hand_R" and _time < float(beat[0]) and t >= float(beat[0]):
            _cue("foot_r" if m.id == 13 else "land", -10.0)
    # 強い噴射だけ点火の頭を足す。離脱と錐揉みの頭には専用のジェット音がある。
    for burn: Array in data.burn:
        if _time >= float(burn[0]) or t < float(burn[0]) or m.id == Moves.RETREAT or float(burn[0]) == 0.0:
            continue
        if float(burn[2]) >= 0.95:
            _cue("boost", -13.0)
        else:
            _cue("pulse", -17.0, 0.85 + float(burn[2]) * 0.33)

func _motors_tick(m: Moves, dt: float, t: float) -> void:
    var visible_now := not m.hidden() and m.phase != "stopped"
    var operating := visible_now and m.phase != "fall" and not (m._over and m.phase == "idle")
    var attack := m.phase == "attack" and m.clip != Moves.WHIFF
    var power := m._burning() if operating else 0.0
    var plume := m._plume(power) if visible_now and (operating or m.phase == "fall") else 0.0
    var speed := clampf(m._drift.length() / Moves.GLIDE, 0.0, 1.0)
    var hot := 1.085 if m.furious else 1.0
    var skid := false
    var stream := false
    var edge := false
    if attack:
        var data: Dictionary = Moves.MOVES[m.id]
        for span: Array in data.get("skid", []):
            if t >= float(span[0]) and t < float(span[1]):
                if "Shell" in span[2]:
                    stream = true
                else:
                    skid = true
        edge = data.has("sweep") and t >= float(data.sweep[0]) and t < float(data.sweep[1])
    var spinning := attack and (m.spiralling() or m.id == Moves.PIERCE and t < 0.80 or m.id == Moves.BORE and t < 1.06)
    var joints := m.clip == "Transform_Back" or _turn > 0.10 or m.phase in ["attack", "hurt", "reel", "entry"]
    var level := _range_db
    var motor_db := -29.0 + power * 7.0
    var rpm := 0.88 + 0.30 * power + speed * 0.12
    looping("turbine", operating and power > 0.0, motor_db + level, rpm * hot, dt)
    looping("vector", operating and (power >= 0.30 or speed > 0.08), -30.0 + level + power * 8.0, 0.82 + power * 0.32 + speed * 0.14, dt)
    looping("actuator", operating and joints and not m.stopped(), -32.0 + level + _turn * 4.0, 0.81 + 0.32 * _turn + 0.12 * speed, dt)
    looping("reheat", plume > 0.0, -32.0 + level + 11.0 * plume, 0.85 + 0.28 * plume, dt)
    looping("skid", operating and skid, -17.0 + level, 1.06 if m.id == 13 else 0.93, dt)
    looping("wing_edge", operating and edge, -21.0 + level, _pitch, dt)
    looping("slipstream", operating and stream, -19.0 + level, hot, dt)
    looping("rotor", operating and spinning, -18.0 + level, 0.89 + minf(t, 1.20) * 0.26, dt)

func tick(m: Moves, dt: float, distance: float, yaw: float) -> void:
    if not active:
        return
    var first := _clip != m.clip or _phase != m.phase
    var t := m._away_t if m.phase == "away" else m.clip_time
    _range_db = -6.0 * smoothstep(3.0, 17.0, distance)
    _turn = clampf(absf(angle_difference(_yaw, yaw)) / maxf(dt * 3.0, 0.001), 0.0, 1.0) if not first else 0.0
    _yaw = yaw
    _pitch = (0.955 if m.id in [2, 7] else 1.0) * (1.04 if m.furious else 1.0)
    if first:
        _time = -1.0
        if m.clip == "Transform_Back":
            _cue("deploy", -12.0, 1.22)
        elif _clip == "Transform_Back":
            _cue("bolt", -15.0)
        if m.phase == "idle" and _phase == "hurt":
            _cue("recover", -14.0)
    match m.phase:
        "entry":
            _sequence(ENTRY, t)
        "attack":
            if first and m.chase.live and _phase != "attack":
                _cue("mark", -9.0, 1.19)
            _attack(m, t)
        "away":
            if first:
                one("rattle", -12.0)
            if _time < float(Moves.AWAY.gust) and t >= float(Moves.AWAY.gust):
                one("gust_r" if m._side > 0.0 else "gust_l", -8.0)
        "hurt", "reel", "fall":
            _sequence(HURT.get(m.clip.trim_suffix("・右"), []), t)
            if m.clip.begins_with("Hit") and _time < 0.42 and t >= 0.42:
                _cue("rise", -15.0, 1.15)
    var cooling := m.exposed()
    if cooling and not _open:
        _cue("cool", -16.0)
    _open = cooling
    _motors_tick(m, dt, t)
    _phase = m.phase
    _clip = m.clip
    # 命中時に接触姿勢まで少し巻き戻る。通過した音は重ねない。
    _time = maxf(_time, t)

func impact(move_id: int, blocked: bool, t: float) -> void:
    if blocked:
        one("guard", -15.0)
    elif move_id in [1, 2, 5, 6, 7, 8] or move_id == Moves.CLAWS and t >= 3.35:
        one("cut", -13.0)
    else:
        one("blunt", -13.0)

func drill(index: int) -> void:
    if index == Moves.BORE_HITS:
        one("eject", -7.0)
    else:
        one("drill_%d" % (1 + (index - 1) % 3), -9.0, 0.91 + index * 0.018)

func armor(result: Dictionary, stunned: bool) -> void:
    if bool(result.get("broken", false)):
        _cue("tear", -7.0, 0.84 if result.part == "lower" else 0.96 if result.part == "wing_l" else 1.04)
    elif int(result.get("applied_damage", 0)) > 0:
        _cue("wing" if float(result.part_damage) > 0.0 else "armor", -15.0)
        if stunned:
            _cue("stagger", -10.0)
