extends RefCounted
## この戦闘の時間割。共通の戦闘の物理コマからだけ進める。1つの技は1つの動作で、機体は動作に書いてある
## 道筋(左・上・前・向き)をなぞる。相手との間合いだけを go の区間で伸び縮みさせる。
## 当てるのは実際の脚・翼・腕・胴だけ。前触れは構えと噴射の光と土煙で、床には何も描かない。
const Wind = preload("res://kite_gate/kite_wind.gd")
const Actor = preload("res://kite_gate/kite_actor.gd")
const Jets = preload("res://kite_gate/kite_jets.gd")
const Impact = preload("res://boss_motion/impact.gd")
const Shots = preload("res://quartet_gate/quartet_shots.gd")
const COUNT := 14
const GRAB := 14
const WHIFF := "天鉤・空振り"
const HOVER := "浮遊待機"
const STAGGER := "よろけ着地"
const SERA_RADIUS := 0.29
const LINK := 0.26
## 歩きと足踏みは、この速さの時に足が床に止まる
const WALK_SPEED := 2.2
const TURN_RATE := 1.047
const TURN_PACE := 1.6
## 宙の移動。欲しい速さとの差で傾き(TILT で追いつく速さ)、傾いた分だけ押される
const GLIDE := 4.6
const TILT := 6.0
const PULL := 2.6
const PUSH := 9.0
## 点火の光は、出る何秒前から細く灯るか
const PILOT := 0.24

## 時刻はすべて動作の中の秒。前=+Z、KITEの左=+X。
##  range 使う間合い / wings 要る翼の数(max 上限) / weight 選ばれやすさ / rest 次までの間
##  aim   [開始, 終了, 向き直る速さ(rad/s)]     lead 走り続ける相手の何秒先を狙うか
##  go    道筋のうち、始めの時刻に相手を見て長さを決める区間 t。ほかの間は動作の道筋のまま進む
##        gap   間合いを d の幅へ直す(引いて助走を取る)
##        reach 時刻 at に、相手が機体の前 site(m)へ来るように進む(z 進む量の幅 / part そのうちの割合だけ)
##        pass  相手の先 past まで抜ける
##        slide 相手の横へ回る。回り終えた時の前後の間を site にする
##        far   画面の外で、相手から d の所へ回る
##  hit   [開始, 終了, 実体の線の組, 半径, 威力]
##  burn  噴射 [開始, 終了, 強さ]
##  beat  [時刻, 起きること, 部位, 強さ]  strike 石片と土煙 / dust 土煙
##  skid  [開始, 終了, 部位の組, 強さ] 床を滑る間や、床すれすれを飛ぶ間の土煙
##  tall  上へ伸びる技でカメラが引く高さ   pass 体がすり抜ける時間   air カメラが振り向かない時間   trail 軌跡を引く時間
const MOVES := {
    1: {"clip": "浮遊・斜閃", "range": Vector2(1.6, 5.2), "weight": 1.2, "rest": 0.55,
        "aim": [[0.0, 0.52, 3.0]],
        "go": [{"kind": "reach", "t": [0.56, 0.86], "at": 0.72, "site": 2.45, "z": Vector2(0.0, 4.0)}],
        "hit": [[0.64, 0.86, [["knee_r", "foot_r"]], 0.22, 20]],
        "burn": [[0.56, 0.80, 0.8]], "beat": [[0.33, "dust", "Foot_L", 0.5]],
        "pass": [[0.50, 1.10]], "air": [], "trail": [[0.63, 0.82]]},
    2: {"clip": "浮遊・銀弧", "range": Vector2(0.0, 4.4), "weight": 1.0, "rest": 0.60,
        "aim": [[0.0, 0.60, 3.0]],
        "go": [{"kind": "reach", "t": [0.64, 0.92], "at": 0.81, "site": 2.2, "z": Vector2(0.0, 3.4)}],
        "hit": [[0.74, 0.94, [["knee_l", "foot_l"]], 0.24, 24]],
        "burn": [[0.62, 0.86, 0.7]], "beat": [[0.39, "dust", "Foot_R", 0.5]],
        "pass": [[0.58, 1.10]], "air": [], "trail": [[0.73, 0.94]]},
    3: {"clip": "浮遊・交差双閃", "range": Vector2(0.8, 4.4), "weight": 1.0, "rest": 0.65,
        "aim": [[0.0, 0.46, 3.0], [0.84, 1.18, 3.4]],
        "go": [{"kind": "reach", "t": [0.50, 0.76], "at": 0.61, "site": 2.1, "z": Vector2(0.0, 3.4)},
            {"kind": "reach", "t": [1.20, 1.46], "at": 1.34, "site": 1.8, "z": Vector2(0.0, 3.4)}],
        "hit": [[0.55, 0.72, [["knee_l", "foot_l"]], 0.24, 16], [1.26, 1.50, [["knee_r", "foot_r"]], 0.22, 20]],
        "burn": [[0.50, 0.70, 0.6], [1.20, 1.42, 0.8]], "beat": [[0.27, "dust", "Foot_R", 0.5], [0.97, "dust", "Foot_L", 0.5]],
        "pass": [[0.44, 1.70]], "air": [], "trail": [[0.54, 0.72], [1.25, 1.44]]},
    4: {"clip": "前方着地打ち", "lead": 0.20, "tall": 3.4, "range": Vector2(1.4, 7.6), "weight": 0.9, "rest": 0.60,
        "aim": [[0.0, 1.08, 2.6]],
        "go": [{"kind": "reach", "t": [0.60, 1.08], "at": 1.08, "site": 1.2, "part": 0.2, "z": Vector2(0.0, 1.6)},
            {"kind": "reach", "t": [1.08, 1.60], "at": 1.31, "site": 1.2, "z": Vector2(0.0, 7.6)}],
        "hit": [[1.17, 1.36, [["knee_l", "foot_l"]], 0.28, 32]],
        "burn": [[0.62, 0.88, 0.8], [1.10, 1.30, 1.0]], "beat": [[0.63, "dust", "Foot_R", 0.6], [1.345, "strike", "Foot_L", 1.1]],
        "pass": [[0.56, 1.80]], "air": [[0.62, 1.34]], "trail": [[1.14, 1.345]]},
    5: {"clip": "変形発進", "lead": 0.35, "range": Vector2(2.6, 8.5), "wings": 2, "weight": 1.0, "rest": 0.60,
        "aim": [[0.0, 1.02, 2.6], [1.95, 2.50, 3.0]],
        "go": [{"kind": "gap", "t": [0.16, 1.04], "d": Vector2(5.4, 8.4)},
            {"kind": "pass", "t": [1.08, 2.55], "past": 5.6, "z": Vector2(9.0, 15.0)}],
        "hit": [[1.12, 1.72, [["wing_l", "root_l"], ["body", "nose"], ["root_l", "root_r"]], 0.30, 24]],
        "burn": [[1.08, 1.70, 1.0], [1.84, 2.12, 0.5]], "beat": [[1.09, "dust", "Pelvis", 0.8]],
        "skid": [[1.26, 1.62, ["Shell"], 0.35]], "pass": [[0.30, 2.40]], "air": [[1.08, 1.62]], "trail": [[1.14, 1.68]]},
    6: {"clip": "低空直線通過", "lead": 0.40, "range": Vector2(4.5, 15.0), "wings": 2, "weight": 1.0, "rest": 0.65,
        "aim": [[0.0, 1.28, 2.4], [2.40, 2.95, 3.0]],
        "go": [{"kind": "gap", "t": [0.20, 1.28], "d": Vector2(7.4, 10.8)},
            {"kind": "pass", "t": [1.30, 3.00], "past": 6.4, "z": Vector2(13.0, 18.5)}],
        "hit": [[1.62, 2.12, [["wing_l", "root_l"], ["wing_r", "root_r"], ["body", "nose"]], 0.26, 28]],
        "burn": [[0.60, 1.00, 0.7], [1.30, 2.10, 1.0], [2.24, 2.60, 0.5]], "beat": [[0.62, "dust", "Pelvis", 0.6], [1.31, "dust", "Pelvis", 0.9]],
        "skid": [[1.60, 2.12, ["Shell"], 0.45]], "pass": [[0.30, 2.80]], "air": [[1.30, 2.06]], "trail": [[1.60, 2.14]]},
    7: {"clip": "二方向の折り返し", "lead": 0.22, "range": Vector2(3.5, 12.0), "wings": 2, "weight": 0.9, "rest": 0.70,
        "aim": [[0.0, 1.08, 2.4], [2.06, 2.68, 4.5], [3.50, 4.10, 3.0]],
        "go": [{"kind": "gap", "t": [0.20, 1.08], "d": Vector2(5.4, 9.0)},
            {"kind": "pass", "t": [1.14, 2.20], "past": 6.6, "z": Vector2(10.0, 16.5)},
            {"kind": "pass", "t": [2.72, 3.95], "past": 5.4, "z": Vector2(8.0, 16.0)}],
        "hit": [[1.20, 1.74, [["wing_r", "root_r"], ["body", "nose"], ["root_l", "root_r"]], 0.30, 20],
            [2.78, 3.24, [["wing_l", "root_l"], ["body", "nose"], ["root_l", "root_r"]], 0.30, 22]],
        "burn": [[1.14, 1.70, 1.0], [1.88, 2.30, 0.6], [2.72, 3.22, 1.0], [3.34, 3.60, 0.5]],
        "beat": [[1.15, "dust", "Pelvis", 0.8], [2.73, "dust", "Pelvis", 0.7]],
        "skid": [[1.30, 1.66, ["Shell"], 0.35], [2.84, 3.16, ["Shell"], 0.35]],
        "pass": [[0.30, 3.90]], "air": [[1.14, 1.62], [2.72, 3.14]], "trail": [[1.20, 1.72], [2.76, 3.22]]},
    8: {"clip": "着地払い", "lead": 0.25, "range": Vector2(2.0, 9.5), "wings": 2, "weight": 1.0, "rest": 0.60,
        "aim": [[0.0, 0.84, 2.6], [1.24, 1.58, 1.4]],
        "go": [{"kind": "reach", "t": [0.42, 1.38], "at": 1.38, "site": 1.72, "z": Vector2(0.0, 8.4)}],
        "hit": [[1.78, 2.04, [["wing_l", "root_l"]], 0.24, 26]],
        "burn": [[0.42, 0.90, 0.7], [1.04, 1.32, 0.5]], "beat": [[1.36, "strike", "Foot_L", 0.6], [1.37, "dust", "Foot_R", 0.6]],
        "pass": [[0.40, 2.30]], "air": [[0.44, 1.24]], "trail": [[1.76, 2.04]]},
    9: {"clip": "よろけ着地", "range": Vector2(0.0, 4.2), "wings": 0, "max": 1, "weight": 0.8, "rest": 0.50,
        "aim": [[0.0, 0.64, 2.2]],
        "go": [{"kind": "reach", "t": [0.70, 1.70], "at": 1.10, "site": 1.2, "z": Vector2(0.0, 5.0)}],
        "hit": [[0.98, 1.20, [["knee_l", "foot_l"]], 0.26, 16]],
        "burn": [[0.70, 0.92, 0.6]], "beat": [[0.72, "dust", "Foot_R", 0.6], [1.145, "strike", "Foot_L", 0.9], [1.52, "dust", "Shin_R", 0.5]],
        "pass": [[0.60, 1.90]], "air": [], "trail": [[0.98, 1.145]]},
    10: {"clip": "地上突進", "range": Vector2(2.6, 8.0), "weight": 1.1, "rest": 0.60,
        "aim": [[0.0, 0.66, 3.0], [2.00, 2.60, 2.6]],
        "go": [{"kind": "pass", "t": [0.76, 1.90], "past": 4.2, "z": Vector2(6.0, 12.6)}],
        "hit": [[0.82, 1.32, [["elbow_l", "hand_l"], ["hood", "body"], ["root_l", "root_r"]], 0.30, 24]],
        "burn": [[0.76, 1.26, 1.0], [1.34, 1.62, 0.5]], "beat": [[0.41, "dust", "Foot_L", 0.5], [0.41, "dust", "Foot_R", 0.5], [0.77, "strike", "Foot_R", 0.7]],
        "skid": [[1.36, 1.84, ["Foot_L", "Foot_R"], 0.5]], "pass": [[0.70, 2.10]], "air": [[0.76, 1.24]], "trail": [[0.84, 1.28]]},
    11: {"clip": "キリモミ・銀鷹", "lead": 0.30, "tall": 3.4, "range": Vector2(1.6, 9.0), "wings": 2, "weight": 1.0, "rest": 0.65,
        "aim": [[0.0, 1.10, 2.6], [2.10, 2.55, 3.0]],
        "go": [{"kind": "gap", "t": [0.54, 1.10], "d": Vector2(4.4, 8.4)},
            {"kind": "pass", "t": [1.12, 2.55], "past": 5.6, "z": Vector2(9.0, 15.0)}],
        "hit": [[1.34, 1.72, [["palm_r", "hood"], ["root_l", "root_r"], ["body", "hip"]], 0.34, 30]],
        "burn": [[0.56, 0.84, 0.8], [1.12, 1.66, 1.0], [1.80, 2.10, 0.5]], "beat": [[0.58, "dust", "Pelvis", 0.7]],
        "skid": [[1.42, 1.66, ["Shell"], 0.4]], "pass": [[0.50, 2.30]], "air": [[0.60, 1.64]], "trail": [[1.24, 1.70]]},
    12: {"clip": "螺旋上昇から低空突入", "lead": 0.40, "range": Vector2(5.0, 18.0), "wings": 2, "weight": 0.7, "rest": 0.90,
        "aim": [[0.0, 0.78, 2.4], [1.66, 1.90, 60.0], [1.90, 2.50, 1.6], [3.90, 4.50, 3.0]],
        "go": [{"kind": "far", "t": [1.62, 2.50], "d": 12.5},
            {"kind": "pass", "t": [2.52, 4.45], "past": 6.0, "z": Vector2(15.0, 22.0)}],
        "hit": [[2.92, 3.58, [["wing_l", "root_l"], ["wing_r", "root_r"], ["body", "nose"]], 0.26, 32]],
        "burn": [[0.82, 1.62, 1.0], [2.52, 3.56, 1.0], [3.72, 4.05, 0.5]], "beat": [[0.84, "dust", "Pelvis", 1.0]],
        "skid": [[2.98, 3.56, ["Shell"], 0.45]], "pass": [[0.30, 4.30]], "air": [[0.90, 3.40]], "trail": [[2.94, 3.58]]},
    13: {"clip": "サイドスライド", "range": Vector2(1.6, 4.8), "weight": 1.1, "rest": 0.55,
        "aim": [[0.0, 0.40, 2.6], [0.44, 1.18, 4.0]],
        "go": [{"kind": "slide", "t": [0.42, 1.22], "site": 1.42, "z": Vector2(0.0, 3.6)},
            {"kind": "reach", "t": [1.22, 1.46], "at": 1.325, "site": 2.1, "z": Vector2(0.0, 2.2)}],
        "hit": [[1.25, 1.46, [["knee_r", "foot_r"]], 0.22, 22]],
        "burn": [[0.42, 0.78, 0.7], [1.22, 1.40, 0.7]], "beat": [[0.43, "dust", "Foot_R", 0.6], [0.99, "dust", "Foot_L", 0.5]],
        "pass": [[0.40, 1.70]], "air": [], "trail": [[1.24, 1.44]]},
    14: {"clip": "天鉤・反転落とし", "tall": 4.6, "range": Vector2(1.2, 5.0), "weight": 0.9, "rest": 0.80,
        "aim": [[0.0, 0.78, 2.6]],
        "go": [{"kind": "reach", "t": [0.82, 1.17], "at": 1.04, "site": 1.62, "z": Vector2(0.0, 4.4)}],
        "hit": [], "grab": [1.00, 1.17, 0.20], "throw": 2.265, "damage": 34,
        "burn": [[0.82, 1.02, 0.8], [1.40, 1.80, 1.0], [2.13, 2.25, 1.0]],
        "beat": [[0.58, "dust", "Foot_R", 0.5], [2.265, "strike", "Hand_R", 1.4]],
        "pass": [[0.80, 3.30]], "air": [], "trail": [[2.14, 2.265]]},
}
## 空を切った後の手は床へ刺さる。そこで起きること
const WHIFF_BEAT := [[1.40, "strike", "Hand_R", 0.7], [2.36, "dust", "Hand_R", 0.5]]
## 落ちてきた足が床に着く、動作の中の秒
const LANDS := {"Down": 0.36, "Hit_Ground": 0.0}
const GRAVITY := 26.0
const FALL_BEAT := [[0.36, "strike", "Foot_L", 0.8], [0.38, "dust", "Foot_R", 0.7], [1.46, "strike", "Shin_R", 0.5]]
## つかんだ瞬間と叩きつけた瞬間だけ、機体が止まる秒
const BITE := 0.05
const SLAM := 0.09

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
## 加減速で傾く角度(前, 右)
var tilt := Vector2.ZERO
## 発光部の明るさ
var lamp := 1.0
## 自動で技を選ぶか。技デバッグで1技ずつ見る時に切る
var automatic := true
## つかんでいる間、相手を持つ右手の位置(世界)
var holding := false
var wind: Wind

var _root: Node3D
var _actor: Actor
var _jets: Jets
var _impact: Impact
var _m: Dictionary = {}
var _wait := 0.0
var _stage_t := 0.0
var _queued := 0
var _over := false
var _link_time := LINK
## 動作の「前」が向いている世界の向き
var _base := 0.0
var _leg := -1
var _reach := Vector3.ZERO
var _spent := {}
var _missed := false
var _caught := false
var _stall := 0.0
var _jolt := 0.0
var _takeoff := 0.0
var _skid := 0.0
var _reaction: Array[Dictionary] = []
var _step := -1
var _step_t := 0.0
var _fold := INF
var _sink := 0.0
var _drop := false
var _drift := Vector3.ZERO
## 技の中で進んでいる速さ。止められた時に、その勢いで少し流れる
var _pace := Vector3.ZERO
var _push := Vector3.ZERO
var _recent: Array[int] = []
var _still := 0.0
var _player_last := Vector3.INF
var _player_run := Vector3.ZERO
var _wing := {"l": true, "r": true}
var _rng := RandomNumberGenerator.new()

func setup(world: Node3D, target: Node3D, actor: Actor, floor_origin: Vector3) -> void:
    _root = target
    _actor = actor
    # 炎も石片も機体の下に置く。枠線より後に描かれ、機体の線が上に出ない
    _jets = Jets.new([_actor.joints.Foot_L, _actor.joints.Foot_R] as Array[Node3D])
    Shots.under(_jets, _actor.model)
    _impact = Impact.new()
    Shots.under(_impact, _actor.model)
    wind = Wind.new()
    wind.name = "KiteIronScraps"
    world.add_child(wind)
    wind.prepare_arena(floor_origin)
    _rng.randomize()

## 床に立って待っていた機体が、噴射でゆっくり浮いて構える
func begin() -> void:
    if phase == "stopped":
        _idle(1.2, 1.0)
        _takeoff = 0.8
        _dust_feet(0.8)

func title() -> String:
    return name_of(id)

static func name_of(n: int) -> String:
    return MOVES[n].clip if MOVES.has(n) else ""

func stop() -> void:
    if _jets != null:
        _jets.quiet()
        _impact.clear()
    phase = "stopped"
    id = 0
    passing = false
    trailing = false
    airborne = false
    holding = false
    _queued = 0
    _reaction.clear()

## SERAが倒れた後。今の動作を最後まで出し終え、あとは静かに見下ろす
func stand_down() -> void:
    _over = true
    _queued = 0
    if phase == "stage":
        _idle(0.0)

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

func _show(next: String, time: float, blend: float = LINK) -> void:
    if next != clip:
        _actor.capture_link()
        link = 0.0
        _link_time = blend
        clip = next
    clip_time = time
    dirty = true

func _ease_link(dt: float) -> void:
    if link < 1.0:
        link = minf(1.0, link + dt / _link_time)

## 翼がそろっている間は宙に浮き、どちらかを失うと床に立つ
func _flying() -> bool:
    return _wing.l and _wing.r

func _idle(pause: float, blend: float = LINK) -> void:
    if phase == "attack" and not _flying() and clip != STAGGER:
        _dust_feet(0.5)
    phase = "idle"
    id = 0
    passing = false
    trailing = false
    airborne = false
    holding = false
    _fold = INF
    _pace = Vector3.ZERO
    lift = 0.0
    _wait = pause
    _reaction.clear()
    _show(HOVER if _flying() else "Idle", 0.0, blend)

# --- choosing -----------------------------------------------------------

func _allowed(n: int, wings: int) -> bool:
    return wings >= int(MOVES[n].get("wings", 0)) and wings <= int(MOVES[n].get("max", 2))

## 間合いに合う技から、最近出していないものを選ぶ。遠すぎれば0(詰める)。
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
    _base = _root.rotation.y
    _leg = -1
    _skid = 0.0
    _stall = 0.0
    _spent.clear()
    _missed = false
    _caught = false
    holding = false
    _show(_m.clip, 0.0)
    if not _flying() and _m.clip != STAGGER:
        # 片翼では足の噴射だけで跳ぶ
        _dust_feet(0.5)

# --- waiting and closing in ---------------------------------------------

func _gap_to(player_pos: Vector3, yaw: float) -> float:
    var away := _floor(player_pos - _root.global_position)
    return 0.0 if away.length_squared() < 0.30 else angle_difference(yaw, atan2(away.x, away.z))

## Ease into the look, so a moving SERA never causes a discrete snap.
static func _ease_turn(gap: float, rate: float, dt: float) -> float:
    return clampf(gap * (1.0 - exp(-dt * 7.0)), -dt * rate, dt * rate)

## 傾いてから進む。欲しい速さとの差だけ機体を倒し、倒した分だけ押される。止まる時は逆へ起きる。
func _glide(dt: float, want: Vector3) -> void:
    var need := ((want - _drift) * PULL).limit_length(PUSH)
    _push = _push.lerp(need, 1.0 - exp(-dt * TILT))
    _drift += _push * dt
    _root.position.x += _drift.x * dt
    _root.position.z += _drift.z * dt

## 技の始まりには、詰めてきた勢いだけが少し残る
func _settle(dt: float) -> void:
    _push = Vector3.ZERO
    _drift *= exp(-dt * 7.0)
    _root.position.x += _drift.x * dt
    _root.position.z += _drift.z * dt

func _lean(dt: float) -> void:
    var push := _push.rotated(Vector3.UP, -_root.rotation.y)
    var drift := _drift.rotated(Vector3.UP, -_root.rotation.y)
    var goal := Vector2.ZERO
    if phase == "idle" or phase == "stage":
        goal = Vector2(push.z * 0.030 + drift.z * 0.022, -push.x * 0.032 - drift.x * 0.018)
    _jolt = move_toward(_jolt * exp(-dt * 9.0), 0.0, dt * 0.02)
    tilt = tilt.lerp(goal, 1.0 - exp(-dt * (7.0 if phase == "stage" or phase == "idle" else 12.0)))
    if not tilt.is_zero_approx() or _jolt > 0.0:
        dirty = true

## 傾きと、打たれた瞬間ののけぞり
func sway() -> Vector2:
    return tilt - Vector2(_jolt, 0.0)

func _wait_on(name: String, dt: float, pace: float = 1.0) -> void:
    _show(name, fposmod((clip_time if clip == name else 0.0) + dt * pace, _actor.clip_length(name)))

## 立つ・浮く・詰める。near は詰める間合い(負ならその場)
func _stand(dt: float, player_pos: Vector3, near: float) -> void:
    var away := _floor(player_pos - _root.global_position)
    var gap := _gap_to(player_pos, _root.rotation.y)
    var far := away.length() - near if near >= 0.0 else 0.0
    if _flying():
        _root.rotation.y += _ease_turn(gap, 2.2, dt)
        _glide(dt, away.normalized() * clampf(far * 2.0, 0.0, GLIDE))
        _wait_on(HOVER, dt)
        return
    _glide(dt, Vector3.ZERO)
    _push = Vector3.ZERO
    _drift = Vector3.ZERO
    if far > 0.0 and absf(gap) < 0.9:
        _root.rotation.y += _ease_turn(gap, TURN_RATE, dt)
        _root.position += _forward() * minf(far, WALK_SPEED * dt)
        _wait_on("Walk", dt)
    elif absf(gap) > (0.10 if clip == "Turn" else 0.42):
        # 足を踏み替えて向き直る。動作の速さと回る速さをそろえ、足を滑らせない
        _root.rotation.y += signf(gap) * TURN_RATE * TURN_PACE * dt
        _wait_on("Turn", dt, signf(gap) * TURN_PACE)
    else:
        _wait_on("Idle", dt)

## 足りない距離は詰める。技デバッグで遠くから選んだ時も同じ。
func _stage(dt: float, player_pos: Vector3, wings: int) -> void:
    _stage_t += dt
    var near := 3.6 if _queued == 0 else minf(3.6, float(MOVES[_queued].range.y))
    _stand(dt, player_pos, near)
    var distance := _floor(player_pos - _root.global_position).length()
    var next := _queued if _queued != 0 else _choose(distance, wings)
    if next != 0 and (_queued == 0 and _stage_t > 0.5 or distance <= float(MOVES[next].range.y) or _stage_t > 6.0):
        _queued = 0
        _begin(next)

# --- travel -------------------------------------------------------------

## 区間の始めから今までに進んだ割合
func _share(g: Dictionary, at: Vector3) -> float:
    var from := _actor.clip_point(clip, g.t[0], "ride")
    var way := _floor(_actor.clip_point(clip, g.t[1], "ride") - from)
    return _floor(at - from).dot(way) / maxf(0.0001, way.length_squared())

## 区間の始めに、相手を見て進む量を決める。以後は追わない。
func _commit(g: Dictionary, here: Vector3, aimed: Vector3) -> void:
    var ahead := Vector3.BACK.rotated(Vector3.UP, _base + _actor.clip_value(clip, g.t[0], "turn"))
    var away := _floor(aimed) - _floor(here)
    match g.kind:
        "gap":
            _reach = ahead * (away.length() - clampf(away.length(), g.d.x, g.d.y))
        "reach":
            var share := 1.0 / float(g.part) if g.has("part") else _share(g, _actor.clip_point(clip, g.at, "ride"))
            _reach = ahead * clampf((away.dot(ahead) - float(g.site)) / share, g.z.x, g.z.y)
        "pass":
            _reach = ahead * clampf(away.dot(ahead) + float(g.past), g.z.x, g.z.y)
        "slide":
            _reach = ahead * clampf(away.dot(ahead) - float(g.site), g.z.x, g.z.y)
        "far":
            var out := away.normalized() if away.length() > 0.5 else ahead
            _reach = away - out * float(g.d)

## 動作の道筋を t0 から t1 まで進む。go の区間だけは、始めに決めた長さへ伸び縮みさせる。
func _travel(t0: float, t1: float, aimed: Vector3) -> void:
    var p := _floor(_root.position)
    var s := t0
    while s < t1 - 0.00001:
        var e := t1
        var leg := -1
        for i in _m.go.size():
            var span: Array = _m.go[i].t
            if s < float(span[0]) - 0.00001:
                e = minf(e, float(span[0]))
            elif s < float(span[1]) - 0.00001:
                leg = i
                e = minf(e, float(span[1]))
        var a := _actor.clip_point(clip, s, "ride")
        var b := _actor.clip_point(clip, e, "ride")
        if leg < 0:
            p += _floor(b - a).rotated(Vector3.UP, _base)
        else:
            var g: Dictionary = _m.go[leg]
            if leg != _leg:
                _leg = leg
                _commit(g, p, aimed)
            if g.kind == "slide":
                var whole := _actor.clip_point(clip, g.t[1], "ride") - _actor.clip_point(clip, g.t[0], "ride")
                p += Vector3(b.x - a.x, 0.0, 0.0).rotated(Vector3.UP, _base) + _reach * (b.z - a.z) / whole.z
            else:
                p += _reach * (_share(g, b) - _share(g, a))
        s = e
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
                if _lost(edge[0]) or _lost(edge[1]):
                    continue
                if _touches(_place(edge[0], t, at, yaw, up), _place(edge[1], t, at, yaw, up), player_pos, float(h[3]) + SERA_RADIUS):
                    _spent[i] = true
                    return _result(h[4], player_pos, at0)
    return {}

## 右手が今つかめる位置にあるか。つかむかどうかは戦闘側が決める。
func can_grab(player_pos: Vector3) -> bool:
    if phase != "attack" or not _m.has("grab") or _caught or _missed:
        return false
    if clip_time < float(_m.grab[0]) or clip_time > float(_m.grab[1]):
        return false
    var hand := grip()
    return _touches(hand, hand, player_pos, float(_m.grab[2]) + SERA_RADIUS)

func grip() -> Vector3:
    return _place("palm_r", clip_time, _floor(_root.global_position), _root.rotation.y, lift)

## つかんだ手応え。機体が一瞬止まる
func bite() -> void:
    holding = true
    _caught = true
    _stall = BITE

## つかみの叩きつけの瞬間を過ぎたか
func thrown() -> bool:
    return phase == "attack" and _m.has("throw") and clip_time >= float(_m.throw)

func throw_damage() -> int:
    return int(_m.damage)

## 上へ伸びる技では、頂点の構えまで画面に収める
func headroom() -> float:
    return float(_m.get("tall", 2.75)) if phase == "attack" and clip != WHIFF else 2.75

# --- light and dust -----------------------------------------------------

func _spot(key: String) -> Vector3:
    return (_actor.joints[key] as Node3D).global_position if _actor.joints.has(key) else _root.global_position

func _beat(kind: String, key: String, size: float) -> void:
    if kind == "strike":
        _impact.strike(_spot(key), size, _forward() * 0.5)
    else:
        _impact.dust(_spot(key), size, -_forward() * 0.6)

func _dust_feet(size: float) -> void:
    _beat("dust", "Foot_L", size)
    _beat("dust", "Foot_R", size)

func _beats(list: Array, t0: float, t1: float) -> void:
    for b: Array in list:
        if float(b[0]) > t0 and float(b[0]) <= t1:
            _beat(b[1], b[2], b[3])
            if b[1] == "strike" and holding:
                _stall = SLAM

func _burning() -> float:
    if phase == "attack":
        var power := 0.12
        for w: Array in ([] if clip == WHIFF else _m.burn):
            if clip_time >= float(w[0]) and clip_time < float(w[1]):
                return w[2]
            if clip_time >= float(w[0]) - PILOT and clip_time < float(w[0]):
                power = 0.30
        return power
    if phase == "fall" or phase == "stopped" or not _flying():
        return 0.0
    return 0.16 + minf(0.4, _push.length() * 0.05)

func _ambience(dt: float) -> void:
    _takeoff = maxf(0.0, _takeoff - dt)
    var power := maxf(_burning(), 0.6 if _takeoff > 0.0 else 0.0)
    _jets.advance(power, dt)
    _impact.advance(dt)
    var glow := 1.0 + 0.9 * clampf(power - 0.12, 0.0, 1.0)
    if phase == "fall" and clip == "Down":
        glow = 1.0 - smoothstep(2.60, 2.95, clip_time)
        if clip_time < 0.7 and fposmod(clip_time, 0.13) < 0.05:
            glow = 0.25
    elif phase == "stopped" and clip == "Down":
        glow = 0.0
    lamp = lerpf(lamp, glow, 1.0 - exp(-dt * 24.0))

# --- being hit ----------------------------------------------------------

func _react(quick: float, last: Dictionary, next: String) -> void:
    _reaction.clear()
    _sink = 0.0
    var whole := _actor.clip_length("Transform_Back")
    if _fold < whole - 0.03:
        # Unfold from however far the transformation had come; a falling machine is done when it lands.
        var time := maxf(0.25, quick * (1.0 - _fold / whole))
        if next == "fall" or not _flying():
            time = minf(time, maxf(0.30, _airtime()))
        _reaction.append({"clip": "Transform_Back", "from": _fold, "to": whole, "time": time})
    _reaction.append(last)
    phase = next
    id = 0
    trailing = false
    airborne = false
    holding = false
    passing = next == "fall" or _reaction.size() > 1
    _stall = 0.0
    _drift += _pace.limit_length(8.0)
    _pace = Vector3.ZERO
    _step = 0
    _step_t = 0.0
    # 変形の途中でも、打たれた瞬間に機体がのけぞる
    _jolt = 0.20
    _again(_reaction[0].clip, _reaction[0].from)

## Re-link even when the same clip is already on screen.
func _again(next: String, time: float) -> void:
    _actor.capture_link()
    link = 0.0
    _link_time = 0.12 if next.begins_with("Hit") else LINK
    clip = next
    clip_time = time
    dirty = true

## left, right: 今も付いている翼。片方を失うと床へ落ちる
func interrupt(left: bool = true, right: bool = true) -> void:
    if phase == "stopped" or phase == "fall":
        return
    var before := _flying()
    _wing.l = left
    _wing.r = right
    var next := "Hit" if _flying() else "Hit_Ground"
    var length := _actor.clip_length(next)
    _react(0.85, {"clip": next, "from": 0.0, "to": length, "time": length}, "hurt")
    _drop = _drop or before and not _flying()

## The final performance. Advanced by the host after its physics has stopped.
func fall() -> void:
    var from := 0.0 if _flying() else 0.34
    var length := _actor.clip_length("Down")
    _react(0.55, {"clip": "Down", "from": from, "to": length, "time": length - from}, "fall")

## 今の速さと高さから、床に着くまでの秒
func _airtime() -> float:
    return (sqrt(_sink * _sink + 2.0 * GRAVITY * lift) - _sink) / GRAVITY

func _advance_reaction(dt: float) -> void:
    var b := _reaction[_step]
    if phase != "fall" and _flying():
        lift = move_toward(lift * exp(-dt * 6.0), 0.0, dt * 0.2)
    elif lift > 0.0:
        # 推力を失った機体は、重さのまま落ちる
        _sink += GRAVITY * dt
        lift = maxf(0.0, lift - _sink * dt)
    var span := float(b.to) - float(b.from)
    var at := float(b.from) + span * (_step_t + dt) / float(b.time)
    if lift > 0.0 and LANDS.has(b.clip):
        at = minf(at, maxf(b.from, float(LANDS[b.clip]) - _airtime()))
    _step_t = (at - float(b.from)) / span * float(b.time)
    var u := clampf(_step_t / float(b.time), 0.0, 1.0)
    var before := clip_time
    _show(b.clip, lerpf(b.from, b.to, u))
    _ease_link(dt)
    _settle(dt)
    _fold = clip_time if b.clip == "Transform_Back" else INF
    passing = phase == "fall" or b.clip == "Transform_Back"
    if b.clip == "Down":
        _beats(FALL_BEAT, before, clip_time)
    elif _drop and lift <= 0.0 and b.clip == "Hit_Ground":
        _drop = false
        _beat("strike", "Foot_L", 0.6)
        _beat("dust", "Foot_R", 0.6)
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
    var hit := {}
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
            # よろけている間も息はしているが、向きは変えず、技も選ばない
            _stand(dt, player_pos if not stunned else _root.global_position, -1.0)
            _ease_link(dt)
            _wait -= dt if not stunned else 0.0
            if _wait <= 0.0 and not _over and (automatic or _queued != 0):
                phase = "stage"
                _stage_t = 0.0
                var distance := _floor(player_pos - _root.global_position).length()
                var next := _queued if _queued != 0 else _choose(distance, wings)
                if next != 0 and distance <= float(MOVES[next].range.y):
                    _queued = 0
                    _begin(next)
        "stage":
            _stage(dt, player_pos, wings)
            _ease_link(dt)
        "attack":
            hit = _advance_attack(dt, player_pos)
        _:
            _advance_reaction(dt)
    _lean(dt)
    _ambience(dt)
    return hit

func _advance_attack(dt: float, player_pos: Vector3) -> Dictionary:
    if _stall > 0.0:
        _stall -= dt
        return {}
    var t0 := clip_time
    var at0 := _floor(_root.global_position)
    var yaw0 := _root.rotation.y
    var lift0 := lift
    var length := _actor.clip_length(clip)
    var t := minf(t0 + dt, length)
    _show(clip, t)
    _ease_link(dt)
    _settle(dt)
    _fold = _actor.clip_value(clip, t, "fold")
    var turn := _actor.clip_value(clip, t, "turn")
    var aimed := player_pos + _player_run * float(_m.get("lead", 0.0))
    for a: Array in _m.aim:
        if t >= float(a[0]) and t <= float(a[1]):
            var gap := _gap_to(aimed, _base + turn)
            _base += gap if float(a[2]) > 30.0 else _ease_turn(gap, a[2], dt)
    _travel(t0, t, aimed)
    _pace = (_floor(_root.global_position) - at0) / dt
    _root.rotation.y = wrapf(_base + turn, -PI, PI)
    lift = _actor.clip_point(clip, t, "ride").y
    passing = _within(_m.pass, t)
    airborne = _within(_m.air, t)
    trailing = _within(_m.trail, t)
    var hit := _contact(t0, t, at0, yaw0, lift0, player_pos)
    _beats(WHIFF_BEAT if clip == WHIFF else _m.beat, t0, t)
    for w: Array in _m.get("skid", []):
        if t >= float(w[0]) and t <= float(w[1]) and t >= _skid:
            _skid = t + 0.06
            for key: String in w[2]:
                _beat("dust", key, w[3])
    if _m.has("grab") and not _caught and not _missed and t > float(_m.grab[1]):
        # 手が空を切った。前へ流れて大きな隙をさらす
        _missed = true
        _show(WHIFF, t)
    if t >= length:
        _idle(float(_m.rest))
    return hit
