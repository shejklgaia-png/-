extends RefCounted
## Sole owner of this encounter's timeline, advanced only from the shared battle
## physics tick. One attack is one clip; the table below says when it may still
## turn, where it commits, how the root travels and when it can hurt.
const Cue = preload("res://kite_gate/kite_telegraph.gd")
const Wind = preload("res://kite_gate/kite_wind.gd")
const Actor = preload("res://kite_gate/kite_actor.gd")
const COUNT := 14
const GRAB := 14
const WHIFF := "天鉤・空振り"
const SERA_RADIUS := 0.29
const LINK := 0.26
const WALK_CLIP_SPEED := 1.14
const WALK_SPEED := 2.2

## 時刻はすべて動作の中の秒。前=+Z、KITEの左=+X。
##  range 使う間合い / wings 要る翼の数(max 上限) / weight 選ばれやすさ / rest 次までの間
##  aim   [開始, 終了, 向き直る速さ(rad/s), 回る向き(0=近い方)]
##  go    移動。at で行き先が決まり(床に合図)、t の間に進む
##        gap 間合いを d の幅へ直す / reach 打点 site を相手へ合わせる / pass 相手の先 past まで抜ける
##        orbit 相手の周りを turn 回る / coast 向いた方へ流れる / far 画面の外で遠くへ回る
##  hit   [開始, 終了, 部位の線の組, 半径, 威力]      ring 着地の衝撃 [時刻, 中心の前後, 半径, 威力]
##  lead  走り続ける相手の何秒先を狙うか(合図が出てから向きを変えれば外れる)   tall 上へ伸びる技でカメラが引く高さ
##  pass  体がすり抜ける時間   air カメラが振り向かない時間   trail 軌跡を引く時間
const MOVES := {
    1: {"clip": "浮遊・斜閃", "range": Vector2(1.6, 5.4), "weight": 1.2, "rest": 0.55,
        "aim": [[0.0, 0.42, 2.8, 0]],
        "go": [{"kind": "reach", "at": 0.42, "t": [0.58, 0.80], "site": Vector3(0.35, 0, 3.0), "z": Vector2(-0.9, 2.6), "cue": ["lane", 0.55], "off": 0.86}],
        "hit": [[0.72, 0.92, [["knee_r", "foot_r"]], 0.22, 20]], "pass": [], "air": [], "trail": [[0.66, 0.98]]},
    2: {"clip": "浮遊・銀弧", "range": Vector2(0.0, 4.4), "weight": 1.0, "rest": 0.60,
        "aim": [[0.0, 0.46, 2.8, 0]],
        "go": [{"kind": "reach", "at": 0.46, "t": [0.56, 0.86], "site": Vector3(0, 0, 2.1), "z": Vector2(-0.4, 2.2), "cue": ["arc", 2.95, -1.5, 1.0, 1], "off": 1.0}],
        "hit": [[0.83, 1.05, [["knee_l", "foot_l"]], 0.24, 24]], "pass": [], "air": [], "trail": [[0.76, 1.16]]},
    3: {"clip": "浮遊・交差双閃", "range": Vector2(0.8, 4.6), "weight": 1.0, "rest": 0.65,
        "aim": [[0.0, 0.32, 2.8, 0], [0.76, 0.92, 3.4, 0]],
        "go": [{"kind": "reach", "at": 0.32, "t": [0.44, 0.64], "site": Vector3(0.2, 0, 2.2), "z": Vector2(-0.5, 2.0), "cue": ["arc", 2.75, -0.55, 0.95, 1], "off": 0.74},
            {"kind": "reach", "at": 0.93, "t": [1.08, 1.28], "site": Vector3(-0.7, 0, 3.0), "z": Vector2(-0.9, 2.6), "cue": ["lane", 0.55], "off": 1.36}],
        "hit": [[0.58, 0.74, [["knee_l", "foot_l"]], 0.24, 16], [1.21, 1.42, [["knee_r", "foot_r"]], 0.22, 20]], "pass": [], "air": [], "trail": [[0.52, 0.80], [1.14, 1.48]]},
    4: {"clip": "前方着地打ち", "lead": 0.30, "tall": 3.0, "range": Vector2(1.4, 8.6), "weight": 0.9, "rest": 0.60,
        "aim": [[0.0, 0.76, 2.6, 0]],
        "go": [{"kind": "reach", "at": 0.78, "t": [0.78, 1.33], "site": Vector3(0, 0, 0.75), "z": Vector2(-0.8, 8.2), "cue": ["ring", 2.2, 0.5], "off": 1.36}],
        "hit": [], "ring": [1.36, 0.5, 2.2, 32], "pass": [[0.60, 1.42]], "air": [[0.78, 1.34]], "trail": [[1.18, 1.40]]},
    5: {"clip": "変形発進", "lead": 0.15, "range": Vector2(2.6, 8.5), "wings": 2, "weight": 1.0, "rest": 0.60,
        "aim": [[0.0, 0.84, 2.6, 0]],
        "go": [{"kind": "gap", "at": 0.10, "t": [0.16, 0.80], "d": Vector2(4.6, 8.0)},
            {"kind": "pass", "at": 0.84, "t": [0.98, 1.62], "past": 3.4, "z": Vector2(6.0, 12.0), "cue": ["lane", 1.05], "off": 1.36}],
        "hit": [[1.02, 1.56, [["wing_l", "wing_r"], ["body", "nose"]], 0.34, 24]], "pass": [[0.20, 2.30]], "air": [[0.98, 1.56]], "trail": [[0.98, 1.66]]},
    6: {"clip": "低空直線通過", "lead": 0.35, "range": Vector2(4.5, 15.0), "wings": 2, "weight": 1.0, "rest": 0.65,
        "aim": [[0.0, 0.98, 2.4, 0]],
        "go": [{"kind": "gap", "at": 0.16, "t": [0.20, 1.10], "d": Vector2(6.8, 10.0)},
            {"kind": "pass", "at": 1.00, "t": [1.34, 2.16], "past": 6.4, "z": Vector2(10.0, 17.0), "cue": ["lane", 2.05], "off": 1.90}],
        "hit": [[1.46, 2.10, [["wing_l", "body"], ["wing_r", "body"], ["body", "nose"]], 0.26, 28]], "pass": [[0.20, 2.94]], "air": [[1.34, 2.10]], "trail": [[1.40, 2.20]]},
    7: {"clip": "二方向の折り返し", "lead": 0.22, "range": Vector2(3.5, 12.0), "wings": 2, "weight": 0.9, "rest": 0.70,
        "aim": [[0.0, 0.90, 2.4, 0], [1.50, 2.38, 5.0, 1]],
        "go": [{"kind": "gap", "at": 0.14, "t": [0.18, 0.86], "d": Vector2(5.0, 9.0)},
            {"kind": "pass", "at": 0.92, "t": [1.04, 1.58], "past": 3.6, "z": Vector2(7.0, 14.0), "cue": ["lane", 1.40], "off": 1.38},
            {"kind": "coast", "at": 1.58, "t": [1.58, 2.40], "speed": Vector2(6.0, 1.0)},
            {"kind": "pass", "at": 2.40, "t": [2.56, 3.14], "past": 3.6, "z": Vector2(7.0, 14.0), "cue": ["lane", 1.40], "off": 2.92}],
        "hit": [[1.10, 1.54, [["wing_l", "wing_r"], ["body", "nose"]], 0.32, 20], [2.62, 3.08, [["wing_l", "wing_r"], ["body", "nose"]], 0.32, 22]],
        "pass": [[0.20, 3.80]], "air": [[1.04, 1.50], [2.56, 3.04]], "trail": [[1.04, 1.72], [2.56, 3.18]]},
    8: {"clip": "着地払い", "lead": 0.25, "range": Vector2(2.0, 9.5), "wings": 2, "weight": 1.0, "rest": 0.60,
        "aim": [[0.0, 0.84, 2.6, 0], [1.20, 1.48, 2.6, 0]],
        "go": [{"kind": "reach", "at": 0.84, "t": [0.86, 1.34], "site": Vector3(0, 0, 1.9), "z": Vector2(-1.4, 8.5)},
            {"kind": "stay", "at": 1.48, "t": [1.48, 1.50], "cue": ["arc", 2.85, -0.75, 1.75, 1], "off": 1.96}],
        "hit": [[1.74, 1.98, [["wing_l", "body"], ["elbow_l", "hand_l"]], 0.26, 26]], "pass": [[0.20, 1.40]], "air": [[0.86, 1.24]], "trail": [[0.88, 1.10], [1.70, 2.02]]},
    9: {"clip": "よろけ着地", "range": Vector2(0.0, 4.2), "wings": 0, "max": 1, "weight": 0.8, "rest": 0.50,
        "aim": [[0.0, 0.55, 2.2, 0]],
        "go": [{"kind": "reach", "at": 0.58, "t": [0.62, 1.02], "site": Vector3(0, 0, 0.9), "z": Vector2(-0.4, 2.2), "cue": ["ring", 1.55, 0.35], "off": 1.06}],
        "hit": [], "ring": [1.05, 0.35, 1.55, 16], "pass": [[0.50, 1.10]], "air": [], "trail": [[0.90, 1.08]]},
    10: {"clip": "地上突進", "range": Vector2(2.6, 8.0), "weight": 1.1, "rest": 0.60,
        "aim": [[0.0, 0.42, 3.0, 0]],
        "go": [{"kind": "pass", "at": 0.44, "t": [0.70, 1.26], "past": 3.2, "z": Vector2(5.5, 10.5), "cue": ["lane", 0.95], "off": 1.04}],
        "hit": [[0.74, 1.14, [["body", "nose"], ["hand_l", "hand_r"]], 0.42, 24]], "pass": [[0.66, 1.50]], "air": [[0.70, 1.10]], "trail": [[0.70, 1.26]]},
    11: {"clip": "キリモミ・銀鷹", "lead": 0.30, "tall": 3.0, "range": Vector2(1.6, 9.0), "wings": 2, "weight": 1.0, "rest": 0.65,
        "aim": [[0.0, 1.04, 2.6, 0]],
        "go": [{"kind": "gap", "at": 0.30, "t": [0.34, 1.02], "d": Vector2(2.4, 4.6)},
            {"kind": "reach", "at": 1.06, "t": [1.24, 1.62], "site": Vector3(-0.8, 0, 2.7), "z": Vector2(-2.4, 5.2), "cue": ["spot", 0.95], "off": 1.68}],
        "hit": [[1.48, 1.72, [["knee_r", "foot_r"]], 0.34, 30]], "pass": [[0.34, 1.80]], "air": [[1.24, 1.66]], "trail": [[1.30, 1.74]]},
    12: {"clip": "螺旋上昇から低空突入", "lead": 0.40, "range": Vector2(5.0, 18.0), "wings": 2, "weight": 0.7, "rest": 0.90,
        "aim": [[0.0, 0.60, 2.4, 0], [1.60, 1.80, 60.0, 0]],
        "go": [{"kind": "far", "at": 1.24, "t": [1.24, 2.10], "d": 11.5},
            {"kind": "pass", "at": 1.80, "t": [2.14, 3.16], "past": 6.0, "z": Vector2(14.0, 20.0), "cue": ["lane", 2.05], "off": 2.92}],
        "lift": [[1.20, 0.0], [1.62, 8.0], [2.06, 8.0], [2.52, 0.0]],
        "hit": [[2.54, 3.12, [["wing_l", "body"], ["wing_r", "body"], ["body", "nose"]], 0.26, 32]], "pass": [[0.20, 4.08]], "air": [[1.10, 3.10]], "trail": [[0.70, 1.20], [2.40, 3.22]]},
    13: {"clip": "サイドスライド", "range": Vector2(1.6, 4.8), "weight": 1.1, "rest": 0.55,
        "aim": [[0.0, 0.36, 2.6, 0], [0.40, 1.02, 5.0, 0]],
        "go": [{"kind": "orbit", "at": 0.38, "t": [0.42, 0.90], "turn": 1.05, "d": Vector2(2.7, 3.4)},
            {"kind": "reach", "at": 1.02, "t": [1.22, 1.36], "site": Vector3(0.3, 0, 2.4), "z": Vector2(-0.5, 1.5), "cue": ["arc", 2.9, -0.60, 0.70, -1], "off": 1.42}],
        "hit": [[1.27, 1.52, [["knee_r", "foot_r"]], 0.22, 22]], "pass": [[0.40, 0.92]], "air": [], "trail": [[0.44, 0.90], [1.24, 1.56]]},
    14: {"clip": "天鉤・反転落とし", "tall": 2.6, "range": Vector2(1.2, 5.0), "weight": 0.9, "rest": 0.80,
        "aim": [[0.0, 0.76, 2.6, 0]],
        "go": [{"kind": "reach", "at": 0.78, "t": [0.92, 1.08], "site": Vector3(-0.35, 0, 1.65), "z": Vector2(-0.6, 3.4), "cue": ["lane", 0.60], "off": 1.10}],
        "hit": [], "grab": [1.00, 1.17, 0.20], "throw": 2.20, "damage": 34, "pass": [[0.96, 2.60]], "air": [], "trail": [[0.94, 1.18], [2.04, 2.26]]},
}

var id := 0
var phase := "stopped"
var passing := false
var trailing := false
var airborne := false
var dirty := true
var clip := "Idle"
var clip_time := 0.0
var link := 1.0
var lift := 0.0
## 自動で技を選ぶか。技デバッグで1技ずつ見る時に切る
var automatic := true
## つかんでいる間、相手を持つ右手の位置(世界)
var holding := false
var wind: Wind

var _root: Node3D
var _actor: Actor
var _cue: Cue
var _shock: Cue
var _m: Dictionary = {}
var _wait := 0.0
var _stage_t := 0.0
var _queued := 0
var _legs: Array[Dictionary] = []
var _leg := -1
var _spent := {}
var _ringed := false
var _missed := false
var _reaction: Array[Dictionary] = []
var _step := -1
var _step_t := 0.0
var _fold := 2.0
var _lift_from := 0.0
var _recent: Array[int] = []
var _still := 0.0
var _player_last := Vector3.INF
var _player_run := Vector3.ZERO
var _wing := {"l": true, "r": true}
var _rng := RandomNumberGenerator.new()

func setup(world: Node3D, target: Node3D, actor: Actor, floor_origin: Vector3) -> void:
    _root = target
    _actor = actor
    _cue = Cue.new()
    world.add_child(_cue)
    _shock = Cue.new()
    _shock.name = "KiteGroundShock"
    world.add_child(_shock)
    wind = Wind.new()
    wind.name = "KiteIronScraps"
    world.add_child(wind)
    wind.prepare_arena(floor_origin)
    _rng.randomize()

func begin() -> void:
    if phase == "stopped":
        _idle(0.60)

func title() -> String:
    return name_of(id)

static func name_of(n: int) -> String:
    return MOVES[n].clip if MOVES.has(n) else ""

func stop() -> void:
    if _cue != null:
        _cue.hide()
        _shock.hide()
    phase = "stopped"
    id = 0
    passing = false
    trailing = false
    airborne = false
    holding = false
    _queued = 0
    _legs.clear()
    _reaction.clear()

## 技デバッグ: 今の動きが終わりしだい、この技を1回だけ出す
func select_attack(n: int) -> void:
    if MOVES.has(n) and phase != "stopped":
        automatic = false
        _queued = n
        if phase == "idle" or phase == "stage":
            _wait = 0.0
            phase = "idle"

func set_automatic(on: bool) -> void:
    automatic = on
    _queued = 0
    if phase == "stage" and not on:
        _idle(0.0)

static func _floor(p: Vector3) -> Vector3:
    return Vector3(p.x, 0.0, p.z)

func _forward() -> Vector3:
    return Vector3.BACK.rotated(Vector3.UP, _root.rotation.y)

func _show(next: String, time: float) -> void:
    if next != clip:
        _actor.capture_link()
        link = 0.0
        clip = next
    clip_time = time
    dirty = true

func _ease_link(dt: float) -> void:
    if link < 1.0:
        link = minf(1.0, link + dt / LINK)

func _idle(pause: float) -> void:
    phase = "idle"
    id = 0
    passing = false
    trailing = false
    airborne = false
    holding = false
    _fold = 2.0
    lift = 0.0
    _wait = pause
    _legs.clear()
    _reaction.clear()
    _cue.hide()
    _show("Idle", 0.0)

# --- choosing -----------------------------------------------------------

func _allowed(n: int, wings: int) -> bool:
    return wings >= int(MOVES[n].get("wings", 0)) and wings <= int(MOVES[n].get("max", 2))

## 間合いに合う技から、最近出していないものを選ぶ。遠すぎれば0(歩いて詰める)。
func _choose(distance: float, wings: int) -> int:
    var total := 0.0
    var pool: Array[int] = []
    var odds: Array[float] = []
    for n: int in MOVES:
        var band: Vector2 = MOVES[n].range
        if not _allowed(n, wings) or distance < band.x or distance > band.y:
            continue
        var w := float(MOVES[n].weight)
        var ago := _recent.rfind(n)
        if ago >= 0:
            # 直前の技は出さない。2〜5回前の技も出にくくする
            var back := _recent.size() - ago
            w *= [0.0, 0.0, 0.15, 0.35, 0.6, 0.8][mini(back, 5)]
        if n == GRAB:
            # 固まって待つ相手への答え
            w *= 2.6 if _still > 0.9 else 0.7
        if w > 0.0:
            total += w
            pool.append(n)
            odds.append(w)
    if pool.is_empty():
        return 0
    var roll := _rng.randf() * total
    for i in pool.size():
        roll -= odds[i]
        if roll <= 0.0:
            return pool[i]
    return pool.back()

func _begin(n: int) -> void:
    id = n
    _m = MOVES[n]
    _recent.append(n)
    if _recent.size() > 5:
        _recent.pop_front()
    phase = "attack"
    lift = 0.0
    _legs.assign(_m.go.map(func(g: Dictionary) -> Dictionary: return {"from": Vector3.ZERO, "to": Vector3.ZERO, "live": false}))
    _leg = -1
    _spent.clear()
    _ringed = false
    _missed = false
    holding = false
    _show(_m.clip, 0.0)

# --- movement -----------------------------------------------------------

func _face(player_pos: Vector3, rate: float, dt: float, way: int = 0) -> float:
    var delta := _floor(player_pos - _root.global_position)
    if delta.length_squared() < 0.30:
        return 0.0
    var want := atan2(delta.x, delta.z)
    var gap := angle_difference(_root.rotation.y, want)
    if way != 0 and signf(gap) != signf(way) and absf(gap) > 0.7:
        gap += TAU * way
    # Ease into the look, so a moving SERA never causes a discrete snap.
    _root.rotation.y += clampf(gap * (1.0 - exp(-dt * 7.0)), -dt * rate, dt * rate)
    return absf(gap)

## 足りない距離は歩いて詰める。技デバッグで遠くから選んだ時も同じ。
func _stage(dt: float, player_pos: Vector3, wings: int) -> void:
    _stage_t += dt
    var away := _floor(player_pos - _root.global_position)
    _face(player_pos, 2.6, dt)
    var near := 3.6 if _queued == 0 else minf(3.6, float(MOVES[_queued].range.y))
    if away.length() > near:
        _root.position += away.normalized() * minf(away.length() - near, WALK_SPEED * dt)
        _show("Walk", fmod((clip_time if clip == "Walk" else 0.0) + dt * WALK_SPEED / WALK_CLIP_SPEED, _actor.clip_length("Walk")))
    else:
        _show("Idle", fmod((clip_time if clip == "Idle" else 0.0) + dt, _actor.clip_length("Idle")))
    _ease_link(dt)
    var next := _queued if _queued != 0 else _choose(away.length(), wings)
    if next != 0 and (_queued == 0 and _stage_t > 0.5 or away.length() <= float(MOVES[next].range.y) or _stage_t > 6.0):
        _queued = 0
        _begin(next)

func _commit(i: int, player_pos: Vector3) -> void:
    var g: Dictionary = _m.go[i]
    var leg := _legs[i]
    var here := _floor(_root.global_position)
    if i > 0 and _m.go[i - 1].kind in ["gap", "far"]:
        here = _legs[i - 1].to
    var away := _floor(player_pos) - here
    var axis := _forward()
    if g.kind == "pass" and away.length_squared() > 0.3 and i > 0 and _m.go[i - 1].kind == "far":
        # 空の上で向きを合わせてから、床の進路を出す
        axis = away.normalized()
        _root.rotation.y = atan2(axis.x, axis.z)
    var yaw := atan2(axis.x, axis.z)
    leg.from = here
    leg.to = here
    leg.live = true
    match g.kind:
        "gap":
            var d := away.length()
            leg.to = here + (away.normalized() if d > 0.2 else axis) * (d - clampf(d, g.d.x, g.d.y))
        "reach":
            var local := away.rotated(Vector3.UP, -yaw) - (g.site as Vector3)
            leg.to = here + Vector3(clampf(local.x, -0.9, 0.9), 0.0, clampf(local.z, g.z.x, g.z.y)).rotated(Vector3.UP, yaw)
        "pass":
            leg.to = here + axis * clampf(away.dot(axis) + float(g.past), g.z.x, g.z.y)
        "far":
            leg.to = _floor(player_pos) - (away.normalized() if away.length() > 0.2 else axis) * float(g.d)
        "orbit":
            leg["hub"] = _floor(player_pos)
            leg["arm"] = -away if away.length() > 0.5 else -axis
            leg["reach"] = clampf(away.length(), g.d.x, g.d.y)
            leg.to = here
        "coast":
            leg["last"] = float(g.t[0])
    if not g.has("cue"):
        return
    var c: Array = g.cue
    match c[0]:
        "lane":
            var along: Vector3 = (leg.to as Vector3) - here
            var length := along.dot(axis)
            var side := along - axis * length
            if g.kind == "reach":
                side += Vector3((g.site as Vector3).x, 0, 0).rotated(Vector3.UP, yaw)
                length += (g.site as Vector3).z + 0.2
            _cue.lane(here + side, axis, maxf(1.0, length), c[1], c[1], minf(0.9, float(c[1])))
        "ring":
            _cue.arc((leg.to as Vector3) + axis * float(c[2]), axis, c[1], 1, 0.0, TAU)
        "spot":
            _cue.arc((leg.to as Vector3) + (g.site as Vector3).rotated(Vector3.UP, yaw), axis, c[1], 1, 0.0, TAU)
        "arc":
            _cue.arc(leg.to, axis, c[1], c[4], c[2], c[3])

func _travel(t: float) -> void:
    var live := -1
    for i in _legs.size():
        if _legs[i].live and t >= float(_m.go[i].t[0]):
            live = i
    if live < 0:
        return
    var g: Dictionary = _m.go[live]
    var leg := _legs[live]
    var t0 := float(g.t[0])
    var u := clampf((t - t0) / (float(g.t[1]) - t0), 0.0, 1.0)
    var p := _floor(_root.global_position)
    match g.kind:
        "stay":
            return
        "coast":
            var dt := clampf(t - float(leg.last), 0.0, 0.1)
            leg.last = t
            p += _forward() * lerpf(g.speed.x, g.speed.y, smoothstep(0.0, 1.0, u)) * dt
        "orbit":
            var s := smoothstep(0.0, 1.0, u)
            var arm: Vector3 = leg.arm
            p = (leg.hub as Vector3) + arm.normalized().rotated(Vector3.UP, -float(g.turn) * s) * lerpf(arm.length(), leg.reach, s)
        "pass":
            # 出だしを鋭く、抜けた後はゆるやかに
            p = (leg.from as Vector3).lerp(leg.to, smoothstep(0.0, 1.0, pow(u, 0.86)))
        _:
            p = (leg.from as Vector3).lerp(leg.to, smoothstep(0.0, 1.0, u))
    _root.position.x = p.x
    _root.position.z = p.z

# --- contact ------------------------------------------------------------

func _place(key: String, t: float, at: Vector3, yaw: float, up: float) -> Vector3:
    return at + _actor.clip_point(clip, t, key).rotated(Vector3.UP, yaw) + Vector3.UP * up

func _touches(a: Vector3, b: Vector3, foot: Vector3, radius: float) -> bool:
    # SERA's 2 m standing envelope against one edge of the blade.
    var low := foot + Vector3.UP * 0.29
    var high := foot + Vector3.UP * 1.71
    if a.distance_squared_to(b) < 0.0000001:
        return Geometry3D.get_closest_point_to_segment(a, low, high).distance_squared_to(a) <= radius * radius
    var ends := Geometry3D.get_closest_points_between_segments(a, b, low, high)
    return ends[0].distance_squared_to(ends[1]) <= radius * radius

func _lost(key: String) -> bool:
    return key == "wing_l" and not _wing.l or key == "wing_r" and not _wing.r

func _result(power: int, player_pos: Vector3, from: Vector3) -> Dictionary:
    var push := _floor(player_pos - from).normalized()
    if push.is_zero_approx():
        push = _forward()
    return {"id": id, "damage": power, "direction": push}

func _contact(t0: float, t1: float, at0: Vector3, yaw0: float, lift0: float, player_pos: Vector3) -> Dictionary:
    var at1 := _floor(_root.global_position)
    if _m.has("ring") and not _ringed and t1 >= float(_m.ring[0]):
        _ringed = true
        var r: Array = _m.ring
        var hub := at1 + _forward() * float(r[1])
        _shock.shock(hub, r[2])
        if player_pos.y < 0.45 and _floor(player_pos).distance_to(hub) <= float(r[2]) + 0.10:
            return _result(r[3], player_pos, hub)
    for i in _m.hit.size():
        var h: Array = _m.hit[i]
        if _spent.has(i) or t1 < float(h[0]) or t0 > float(h[1]):
            continue
        # 1コマの間も細かく刻み、速い振りがすり抜けないようにする
        for s in 4:
            var u := (s + 1) / 4.0
            var t := lerpf(t0, t1, u)
            if t < float(h[0]) or t > float(h[1]):
                continue
            var at := at0.lerp(at1, u)
            var yaw := lerp_angle(yaw0, _root.rotation.y, u)
            var up := lerpf(lift0, lift, u)
            for edge: Array in h[2]:
                if _lost(edge[0]) and _lost(edge[1]):
                    continue
                var a := _place("body" if _lost(edge[0]) else edge[0], t, at, yaw, up)
                var b := _place("body" if _lost(edge[1]) else edge[1], t, at, yaw, up)
                if _touches(a, b, player_pos, float(h[3]) + SERA_RADIUS):
                    _spent[i] = true
                    return _result(h[4], player_pos, at0)
    return {}

## 右手が今つかめる位置にあるか。つかむかどうかは戦闘側が決める。
func can_grab(player_pos: Vector3) -> bool:
    if phase != "attack" or not _m.has("grab") or holding or _missed or clip == WHIFF:
        return false
    if clip_time < float(_m.grab[0]) or clip_time > float(_m.grab[1]):
        return false
    var hand := grip()
    return _touches(hand, hand, player_pos, float(_m.grab[2]) + SERA_RADIUS)

func grip() -> Vector3:
    return _place("hand_r", clip_time, _floor(_root.global_position), _root.rotation.y, lift)

## つかみの叩きつけの瞬間を過ぎたか
func thrown() -> bool:
    return phase == "attack" and _m.has("throw") and clip_time >= float(_m.throw)

func throw_damage() -> int:
    return int(_m.damage)

func show_shock(at: Vector3, radius: float) -> void:
    _shock.shock(_floor(at), radius)

## 上へ伸びる技では、頂点の構えまで画面に収める
func headroom() -> float:
    return float(_m.get("tall", 2.15)) if phase == "attack" else 2.15

# --- being hit ----------------------------------------------------------

func _react(quick: float, last: Dictionary, next: String) -> void:
    _cue.hide()
    _reaction.clear()
    if _fold < 1.97:
        # Unfold from however far the transformation had come.
        _reaction.append({"clip": "Transform_Back", "from": _fold, "to": 2.0, "time": maxf(0.25, quick * (1.0 - _fold / 2.0))})
    _reaction.append(last)
    phase = next
    id = 0
    trailing = false
    airborne = false
    holding = false
    passing = next == "fall" or _reaction.size() > 1
    _step = 0
    _step_t = 0.0
    _lift_from = lift
    _legs.clear()
    # Re-link even when the same clip is already on screen.
    clip = ""

func interrupt() -> void:
    if phase == "stopped" or phase == "fall":
        return
    _react(0.85, {"clip": "Hit", "from": 0.0, "to": 0.6667, "time": 0.6667}, "hurt")

## The final performance. Advanced by the host after its physics has stopped.
func fall() -> void:
    _react(0.55, {"clip": "Down", "from": 0.0, "to": 2.0, "time": 2.0}, "fall")

func _advance_reaction(dt: float) -> void:
    var b := _reaction[_step]
    _step_t += dt
    var u := clampf(_step_t / float(b.time), 0.0, 1.0)
    _show(b.clip, lerpf(b.from, b.to, u))
    _ease_link(dt)
    _fold = clip_time if b.clip == "Transform_Back" else 2.0
    lift = lerpf(_lift_from, 0.0, smoothstep(0.0, 0.6, u)) if _step == 0 else 0.0
    passing = phase == "fall" or b.clip == "Transform_Back"
    if u < 1.0:
        return
    if _step + 1 < _reaction.size():
        _step += 1
        _step_t = 0.0
    elif phase == "fall":
        phase = "stopped"
    else:
        _idle(0.35)

# --- clock --------------------------------------------------------------

func _within(spans: Array, t: float) -> bool:
    for s: Array in spans:
        if t >= float(s[0]) and t <= float(s[1]):
            return true
    return false

func advance(dt: float, player_pos: Vector3, left: bool, right: bool, stunned: bool) -> Dictionary:
    if phase == "stopped" or dt <= 0.0:
        return {}
    _shock.advance_shock(dt)
    if stunned and phase != "hurt":
        return {}
    _wing.l = left
    _wing.r = right
    if _player_last.is_finite():
        var run := _floor(player_pos - _player_last) / dt
        _still = _still + dt if run.length() < 0.6 else 0.0
        _player_run = _player_run.lerp(run.limit_length(4.5), 1.0 - exp(-dt * 9.0))
    _player_last = player_pos
    var wings := int(left) + int(right)
    match phase:
        "idle":
            _face(player_pos, 1.65, dt)
            _show("Idle", fmod(clip_time + dt, _actor.clip_length("Idle")))
            _ease_link(dt)
            _wait -= dt
            if _wait <= 0.0 and (automatic or _queued != 0):
                phase = "stage"
                _stage_t = 0.0
                var distance := _floor(player_pos - _root.global_position).length()
                var next := _queued if _queued != 0 else _choose(distance, wings)
                if next != 0 and distance <= float(MOVES[next].range.y):
                    _queued = 0
                    _begin(next)
        "stage":
            _stage(dt, player_pos, wings)
        "attack":
            return _advance_attack(dt, player_pos)
        _:
            _advance_reaction(dt)
    return {}

func _advance_attack(dt: float, player_pos: Vector3) -> Dictionary:
    var t0 := clip_time
    var at0 := _floor(_root.global_position)
    var yaw0 := _root.rotation.y
    var lift0 := lift
    var length := _actor.clip_length(clip)
    var t := minf(t0 + dt, length)
    _show(clip, t)
    _ease_link(dt)
    _fold = _actor.clip_value(clip, t, "fold")
    var aimed := player_pos + _player_run * float(_m.get("lead", 0.0))
    for a: Array in _m.aim:
        if t >= float(a[0]) and t <= float(a[1]):
            _face(aimed, a[2], dt, a[3])
    for i in range(_leg + 1, _m.go.size()):
        if t < float(_m.go[i].at):
            break
        _leg = i
        _commit(i, aimed)
    _travel(t)
    if _leg >= 0 and _m.go[_leg].has("off") and t >= float(_m.go[_leg].off):
        _cue.hide()
    if _m.has("lift"):
        lift = _curve(_m.lift, t)
    passing = _within(_m.pass, t)
    airborne = _within(_m.air, t)
    trailing = _within(_m.trail, t)
    var hit := _contact(t0, t, at0, yaw0, lift0, player_pos)
    if _m.has("grab") and not holding and not _missed and t > float(_m.grab[1]):
        # 手が空を切った。前へ流れて大きな隙をさらす
        _missed = true
        var at := t
        _show(WHIFF, at)
    if t >= length:
        _idle(float(_m.rest))
    return hit

static func _curve(keys: Array, t: float) -> float:
    if t <= float(keys[0][0]):
        return keys[0][1]
    for i in range(1, keys.size()):
        if t < float(keys[i][0]):
            return lerpf(keys[i - 1][1], keys[i][1], smoothstep(keys[i - 1][0], keys[i][0], t))
    return keys.back()[1]
