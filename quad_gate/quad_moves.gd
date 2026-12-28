extends RefCounted
## クアッドの戦闘の進行。共通の物理の1コマごとに戦闘側から進める。
## 遠くは主砲と飛びかかりと突進、中間はバルカンと掃射、近くは脚。背後へ回られたら後ろ蹴り。
## 砲塔は相手を見続け、車体は遅れて付いてくる。弾は、見えている砲口から、砲身の向いた先へ出る。
const Drive = preload("res://quad_gate/quad_drive.gd")
const Actor = preload("res://quad_gate/quad_actor.gd")
const Impact = preload("res://boss_motion/impact.gd")
const SERA_RADIUS := 0.29
const LINK := 0.26
const CHEST := 1.0
## 車体の回る速さと、砲塔の回る速さ(毎秒ラジアン)
const TURN := 1.5
const TRAVERSE := 2.1
## 連射中、狙いが相手を追う速さ。走る相手には追いつけない
const FOLLOW := 3.0
## バルカンの弾が、砲身の向きからばらける角度(標準偏差と上限、ラジアン)。1発ごとにばらばらの向きへ散る
const SPREAD := 0.046
const SPREAD_MOST := 0.115
## 1発ごとのばらつきとは別に、連射の間に狙いそのものがゆっくりさまよう幅
const WANDER := 0.011
## 弾の速さのばらつき。弾が一直線の等間隔に並ばない
const PACE := Vector2(0.90, 1.12)
## 4発のうち、尾を明るく引く弾。左右の砲から1発ずつになる
const TRACER := [0, 3]
## バルカンの弾着は、相手の何メートル手前から始まり、どの時刻に相手まで届くか
const WALK := [Vector2(0.92, 3.2), Vector2(1.28, 1.5), Vector2(1.66, 1.5), Vector2(2.06, 0.0)]
## 掃射の銃口が、相手までの距離と高さの変化を追う速さ(毎秒メートル)
const FAN_REACH := 9.0
const FAN_RISE := 5.0
## 撃ちながら横へ滑る速さ
const GLIDE := 1.5
## 走っている、または跳んでいる途中で技が途切れた時の、滑る速さの上限と、止まろうとする強さ、落ちる速さの増え方
const COAST := 21.0
const BRAKE := 18.0
## 相手の手前で止まり切るために出せる、いちばん強い止まり方。これで足りなければ通り過ぎる
const HARD_BRAKE := 26.0
## 滑って止まった時、相手との間に空ける距離
const CLEAR := 3.4
const GRAVITY := 14.0
## 相手が正面にいない時に選ぶ技と、選ばれやすさ。回り込まれたままでも、同じ技だけにはならない
const AWAY := {"後ろ蹴り": 1.2, "二連旋回": 0.9, "バルカン": 0.7}
## これより速く動いている脚だけが、相手を跳ね飛ばす(毎秒メートル)
const STRIKE := 3.5

## 時刻はすべて動作の中の秒。溜めも余韻も動作の中にあり、ここでは止めない。
##  range 使う間合い(機体の中心から) / weight 選ばれやすさ / rest 次までの間
##  turn  車体を相手へ向けている間 / lock 砲塔の狙いが決まる時刻 / again 狙い直す間 / behind 背中を相手へ向ける技
##  guns  使う砲 / hold 砲が相手を狙い始め、狙い切り、やめ始め、やめる時刻 / level 動作の中で構えた砲の下げ角
##  fire  主砲を撃つ時刻 / burst バルカンを撃つ間 / rounds その間に撃つ数(左右の砲が交互)
##  lunge 踏み込み。[狙いを決める時刻, 脚が届く時刻, その時の脚の先(中心からの前後), 余分に進む間, 余分に進める距離の幅]
##        脚の先が、ちょうど相手の所へ来るように進む距離を足し引きする
##  around 相手が正面にいなくても、相手の方へ進む
##  hit   車輪とすねが当たる間(1つの間に1回) / damage 威力 / keep 車体の中心がこれ以上相手へ寄らない距離
const MOVES := {
    "主砲": {"clips": ["MainCannon_Fire"], "range": Vector2(10.5, 34.0), "weight": 1.3, "rest": 0.5, "turn": [Vector2(0.0, 0.62)], "lock": 1.36,
        "guns": [0], "hold": Vector4(0.70, 1.12, 3.10, 3.70), "level": 5.0, "fire": 1.62},
    "バルカン": {"clips": ["Vulcan_Fire"], "range": Vector2(5.0, 13.0), "weight": 1.0, "rest": 0.4, "turn": [Vector2(0.0, 0.80)], "lock": 9.0,
        "guns": [1, 2], "hold": Vector4(0.12, 0.55, 3.60, 4.20), "level": 10.0,
        "burst": [Vector2(0.92, 1.28), Vector2(1.66, 2.90)], "rounds": [12, 42]},
    "掃射": {"clips": ["Vulcan_Sweep_L", "Vulcan_Sweep_R"], "range": Vector2(5.5, 13.0), "weight": 0.9, "rest": 0.5, "turn": [Vector2(0.0, 0.70)],
        "lock": 1.08, "again": Vector2(2.32, 2.66), "guns": [1, 2], "hold": Vector4(0.30, 0.85, 4.30, 5.00), "level": 13.0,
        "burst": [Vector2(1.18, 2.30), Vector2(2.74, 3.74)], "rounds": [38, 34]},
    "踏みつけ": {"clips": ["Stomp_L", "Stomp_R"], "range": Vector2(0.0, 6.6), "weight": 1.2, "rest": 0.5, "turn": [Vector2(0.0, 0.90), Vector2(1.20, 1.80)], "lock": 9.0,
        "lunge": [[0.90, 1.06, 3.52, Vector2(0.92, 1.08), Vector2(-1.5, 1.8)], [1.82, 1.99, 3.55, Vector2(1.84, 2.01), Vector2(-1.2, 1.9)]],
        "hit": [Vector2(0.95, 1.16), Vector2(1.88, 2.09)], "damage": 24, "keep": 2.9},
    "脚なぎ払い": {"clips": ["LegSweep_L", "LegSweep_R"], "range": Vector2(0.0, 7.2), "weight": 1.1, "rest": 0.5, "turn": [Vector2(0.0, 0.94)], "lock": 9.0,
        "lunge": [[0.94, 1.20, 3.75, Vector2(0.98, 1.24), Vector2(-1.4, 2.0)]], "hit": [Vector2(1.00, 1.38)], "damage": 24, "keep": 3.1},
    "二連旋回": {"clips": ["DoubleSpin_L", "DoubleSpin_R"], "range": Vector2(0.0, 8.2), "weight": 1.0, "rest": 0.6, "turn": [Vector2(0.0, 0.88)], "lock": 9.0,
        "lunge": [[0.90, 1.42, 3.55, Vector2(0.92, 1.40), Vector2(-2.2, 2.4)], [1.90, 2.55, 3.50, Vector2(1.95, 2.50), Vector2(-1.8, 1.4)]],
        "hit": [Vector2(0.97, 1.60), Vector2(1.95, 2.98)], "damage": 20, "keep": 3.7, "around": true},
    "突進": {"clips": ["Charge_L", "Charge_R"], "range": Vector2(7.0, 16.0), "weight": 1.1, "rest": 0.4, "turn": [Vector2(0.0, 0.92)], "lock": 9.0,
        "lunge": [[0.92, 2.80, -6.5, Vector2(1.00, 1.90), Vector2(-4.4, 4.6)]], "hit": [Vector2(1.02, 2.10)], "damage": 30, "keep": 0.0},
    "飛びかかり": {"clips": ["Pounce"], "range": Vector2(6.6, 13.8), "weight": 1.0, "rest": 0.5, "turn": [Vector2(0.0, 0.94)], "lock": 9.0,
        "lunge": [[0.95, 1.84, 3.45, Vector2(1.00, 1.80), Vector2(-3.8, 3.4)]], "hit": [Vector2(1.60, 2.02)], "damage": 32, "keep": 2.7},
    "後ろ蹴り": {"clips": ["BackKick"], "range": Vector2(0.0, 6.6), "weight": 0.0, "rest": 0.5, "turn": [Vector2(0.0, 0.62)], "lock": 9.0, "behind": true,
        "lunge": [[0.64, 0.84, 3.65, Vector2(0.66, 0.86), Vector2(-1.8, 1.3)]], "hit": [Vector2(0.68, 1.00)], "damage": 28, "keep": 3.0},
    "後退": {"clips": ["Back"], "range": Vector2(0.0, 9.0), "weight": 0.6, "rest": 0.0, "turn": [Vector2(0.0, 0.40)], "lock": 0.40},
}
## 車輪が床に負けて滑る間と、進みのうち車輪が転がる割合
const SKID := {
    "Back": [[0.96, 1.20, 0.25]], "MainCannon_Fire": [[1.62, 2.13, 0.0]],
    "DoubleSpin_L": [[1.42, 1.78, 0.2], [2.70, 3.12, 0.15]], "DoubleSpin_R": [[1.42, 1.78, 0.2], [2.70, 3.12, 0.15]],
    "Charge_L": [[1.94, 2.74, 0.2]], "Charge_R": [[1.94, 2.74, 0.2]], "Pounce": [[1.84, 2.20, 0.2]], "BackKick": [[0.70, 1.02, 0.2]],
    "Down_FL": [[0.04, 0.66, 0.1]], "Down_FR": [[0.04, 0.66, 0.1]], "Down_RL": [[0.04, 0.66, 0.1]], "Down_RR": [[0.04, 0.66, 0.1]],
    "Intro": [[0.60, 0.80, 0.2]],
}
## 突進の前に、後ろの車輪が空回りする間と速さ
const BURN := Vector3(0.48, 1.10, 15.0)
## 重い所が床を打つ時刻と場所、土ぼこりの強さ、流れる向き(前が正)。強さ1以上は破片も飛ぶ
## 名前が _R で終わる動作に項が無い時は、_L の項を左右入れ替えて使う
const STEPS := {
    "Back": [[0.36, "Sphere_F_L", 0.6, 0.9], [0.36, "Sphere_F_R", 0.6, 0.9], [0.95, "Sphere_F_L", 0.8, -0.4], [0.97, "Sphere_F_R", 0.8, -0.4],
        [1.08, "Sphere_R_L", 0.6, -0.6], [1.08, "Sphere_R_R", 0.6, -0.6]],
    "MainCannon_Fire": [[0.40, "Sphere_F_L", 0.5, 0.0], [0.56, "Sphere_R_R", 0.5, 0.0], [0.70, "Sphere_F_R", 0.5, 0.0], [0.86, "Sphere_R_L", 0.4, 0.0],
        [1.66, "Sphere_R_L", 0.8, -0.8], [1.66, "Sphere_R_R", 0.8, -0.8], [1.92, "Sphere_F_L", 0.9, 0.0], [1.92, "Sphere_F_R", 0.9, 0.0]],
    "Vulcan_Fire": [[0.34, "Sphere_F_L", 0.5, 0.0], [0.48, "Sphere_F_R", 0.5, 0.0]],
    "Vulcan_Sweep_L": [[0.40, "Sphere_F_R", 0.5, 0.0], [0.56, "Sphere_F_L", 0.5, 0.0]],
    "DoubleSpin_L": [[1.72, "Sphere_F_L", 0.8, 0.0], [1.72, "Sphere_R_L", 0.8, 0.0], [2.88, "Sphere_F_L", 0.9, 0.0], [2.88, "Sphere_R_R", 0.9, 0.0]],
    "Stomp_L": [[1.06, "Sphere_F_L", 1.5, 0.3], [1.99, "Sphere_F_R", 1.7, 0.3], [3.08, "Sphere_F_L", 0.4, 0.0], [3.52, "Sphere_F_R", 0.4, 0.0]],
    "LegSweep_L": [[0.54, "Sphere_F_R", 0.5, 0.0], [1.16, "Sphere_F_L", 0.5, 0.4], [1.56, "Sphere_F_L", 0.9, 0.0], [3.22, "Sphere_F_R", 0.4, 0.0]],
    "Charge_L": [[0.36, "Sphere_F_L", 0.4, 0.0], [0.48, "Sphere_F_R", 0.4, 0.0], [0.60, "Sphere_R_R", 0.3, -0.9], [0.70, "Sphere_F_L", 0.5, 0.0], [0.72, "Sphere_R_L", 0.4, -0.9],
        [0.80, "Sphere_F_L", 0.4, -0.8], [0.84, "Sphere_R_R", 0.5, -0.9], [0.94, "Sphere_R_L", 0.6, -0.9], [1.04, "Sphere_R_L", 0.9, -0.9], [1.04, "Sphere_R_R", 0.9, -0.9],
        [2.60, "Sphere_F_L", 0.9, 0.0], [2.60, "Sphere_R_L", 0.9, 0.0]],
    "Pounce": [[1.01, "Sphere_R_L", 0.9, -0.5], [1.01, "Sphere_R_R", 0.9, -0.5], [1.84, "Sphere_F_L", 1.4, 0.2], [1.85, "Sphere_F_R", 1.4, 0.2],
        [1.94, "Sphere_R_L", 0.8, 0.0], [1.95, "Sphere_R_R", 0.8, 0.0]],
    "BackKick": [[0.34, "Sphere_F_L", 0.5, 0.0], [0.39, "Sphere_F_R", 0.5, 0.0], [1.26, "Sphere_R_L", 0.9, 0.0], [1.28, "Sphere_R_R", 0.9, 0.0]],
    "Hit": [[0.26, "Sphere_R_R", 0.5, -0.4], [0.34, "Sphere_F_L", 0.8, 0.0]],
    "Defeat": [[0.34, "Sphere_R_L", 0.4, 0.0], [0.50, "Sphere_F_L", 0.5, 0.0], [0.74, "Sphere_R_R", 0.5, 0.0], [0.90, "Sphere_F_R", 0.5, 0.0],
        [1.74, "Reactor", 1.3, -0.4], [2.96, "Chassis", 1.7, 0.4], [3.14, "Chassis", 0.7, 0.0], [4.36, "Main_Recoil", 0.4, 0.6]],
    "Intro": [[0.61, "Sphere_F_L", 0.9, 0.0], [0.61, "Sphere_F_R", 0.9, 0.0], [0.61, "Sphere_R_L", 0.9, 0.0], [0.61, "Sphere_R_R", 0.9, 0.0],
        [2.26, "Sphere_F_L", 0.3, 0.0], [2.38, "Sphere_R_R", 0.3, 0.0], [2.50, "Sphere_F_R", 0.3, 0.0], [2.62, "Sphere_R_L", 0.3, 0.0]],
}
## 脚が折れた車体の角が床を打つ時刻と強さ。最後の2つは、起き上がり損ねて落ちた時と、脚を踏み直した時
const DROP := [[0.20, 0.5], [0.45, 1.3], [1.70, 0.8], [3.02, 0.6]]

var phase := "stopped"
var id := ""
var clip := "Intro"
var clip_time := 0.0
var link := 1.0
var dirty := true
## 脚を振り回す間。脚の壁を外し、当たりは車輪とすねで調べる
var passing := false
## 主砲が使えるか。頭を壊されると使えない
var cannon := true
var broken := 0
## 車輪が滑っている、または強く止まろうとしている
var skidding := false
var gun: Node3D
var fx: Node3D

var _root: Node3D
var _actor: Actor
var _drive := Drive.new()
var _impact: Impact
var _m: Dictionary = {}
var _link_time := LINK
var _wait := 0.0
var _glide := 0.0
var _locked := false
## 踏み込みごとに、余分に進む距離。まだ決まっていない間は INF
var _along := PackedFloat32Array()
## 相手が正面にいないまま始めた時、進む向きを相手の方へずらす角度
var _veer := 0.0
var _aside := false
## 突進の勢いのまま、相手の所を滑り抜けている
var _through := false
var _brake := BRAKE
## 直前のコマの、相手の足元
var _foe := Vector3.ZERO
## 直前のコマで、機体が床の上を進んでいた速さ
var _speed := Vector2.ZERO
## 決着の後。始めた技は終わりまで動くが、次の技も当たりも出さない
var _over := false
var _spot := Vector3.ZERO
## 相手の足元の高さ。空中の相手を、遅れて追う
var _rise := 0.0
var _traverse := 0.0
## 連射の1発ごとの時刻と、撃ち終えた数
var _volley := PackedFloat32Array()
var _fired := 0
var _wander := Vector2.ZERO
var _touched := PackedByteArray([0, 0])
var _edges := PackedVector3Array()
var _leg := ""
var _recent: Array[String] = []
var _rng := RandomNumberGenerator.new()


func setup(target: Node3D, actor: Actor) -> void:
    _root = target
    _actor = actor
    # 枠線は機体の下にある物だけの前後を見て描かれる。破片と土ぼこりも機体の下に置く
    _impact = Impact.new()
    actor.model.add_child(_impact)
    for part: MultiMeshInstance3D in _impact.find_children("*", "MultiMeshInstance3D", true, false):
        var mist := ((part.multimesh.mesh as PrimitiveMesh).material as BaseMaterial3D).transparency != 0
        part.set_meta(&"sera_skip_common_id_outline" if mist else &"sera_outline_occluder_only", true)
    _rng.randomize()
    _drive.flank = -1.0 if _rng.randf() < 0.5 else 1.0


func begin() -> void:
    if phase == "stopped":
        phase = "intro"
        _show("Intro", 0.0)


func title() -> String:
    match phase:
        "attack":
            return id
        "hurt":
            return "よろけ"
        "down":
            return "脚部破壊" if clip_time < 0.75 else ("ダウン" if clip_time < 2.5 else "体勢復帰")
    return ""


func stop() -> void:
    phase = "stopped"
    id = ""
    passing = false
    skidding = false


## 相手が倒れた。
func finish() -> void:
    _over = true


static func _floor(p: Vector3) -> Vector3:
    return Vector3(p.x, 0.0, p.z)


static func _flat(p: Vector3) -> Vector2:
    return Vector2(p.x, p.z)


func _forward() -> Vector3:
    return Vector3.BACK.rotated(Vector3.UP, _root.rotation.y)


func _show(next: String, time: float, joined: float = LINK) -> void:
    if next != clip:
        _actor.capture_link()
        link = 0.0
        _link_time = joined
        clip = next
    clip_time = time
    dirty = true


func _idle(pause: float) -> void:
    phase = "idle"
    id = ""
    passing = false
    _wait = pause
    _glide = _rng.randf_range(0.35, 0.75)
    if _rng.randf() < 0.45:
        _drive.flank *= -1.0
    _show(Actor.IDLE, 0.0, 0.4)


# --- choosing -----------------------------------------------------------

func _allowed(key: String, distance: float) -> bool:
    var span: Vector2 = MOVES[key].range
    if key == "バルカン":
        # 脚の技や主砲が使えなくなったら、その間合いも受け持つ
        span = Vector2(3.0 if broken >= 2 else span.x, span.y if cannon else 22.0)
    if distance < span.x or distance > span.y:
        return false
    match key:
        "主砲":
            return cannon
        "二連旋回", "飛びかかり", "後ろ蹴り":
            return broken < 2 and (key != "飛びかかり" or _drive.room(_flat(_root.position), _flat(_forward())) > distance)
        "踏みつけ", "脚なぎ払い":
            return broken < 3
        "突進":
            # 相手を通り過ぎて、向き直るまでの広さが要る
            return broken < 2 and _drive.room(_flat(_root.position), _flat(_forward())) > distance + 7.0
        "後退":
            return cannon and _drive.room(_flat(_root.position), -_flat(_forward())) > 8.0
    return true


## 間合いに合う技から選ぶ。続けて同じ技は出さない。それしか出せないまま動けない時だけ、間を置いてもう一度出す。
func _choose(player_pos: Vector3) -> String:
    var distance := _floor(player_pos - _root.global_position).length()
    var gap := absf(angle_difference(_root.rotation.y, _bearing(player_pos)))
    # 斜めに外れた相手へは、まず車体を向ける。向けきれないままなら、正面でなくても出せる技を使う
    var ahead := gap <= 0.8
    if _over or not ahead and gap <= 2.2 and _wait > -1.2:
        return ""
    var total := 0.0
    var odds := {}
    var last := ""
    for key: String in MOVES if ahead else AWAY:
        if not _allowed(key, distance) or key == "後ろ蹴り" and gap <= 2.2:
            continue
        var ago := _recent.rfind(key)
        var again: float = 1.0 if ago < 0 else [0.0, 0.0, 0.4, 0.8][mini(_recent.size() - ago, 3)]
        var w: float = (float(MOVES[key].weight) if ahead else float(AWAY[key])) * again
        if again == 0.0:
            last = key
        if w > 0.0:
            odds[key] = w
            total += w
    if odds.is_empty():
        # まず間合いを変えようとする。それでも変わらなければ、同じ技をもう一度使う
        return last if _wait < -2.5 else ""
    var roll := _rng.randf() * total
    for key: String in odds:
        roll -= odds[key]
        if roll <= 0.0:
            return key
    return odds.keys().back()


func _begin(key: String) -> void:
    id = key
    _m = MOVES[key]
    _recent.append(key)
    if _recent.size() > 3:
        _recent.pop_front()
    phase = "attack"
    _locked = false
    _veer = 0.0
    _aside = _m.has("around") and absf(_actor.aim) > 0.8
    _along.clear()
    for lunge: Array in _m.get("lunge", []):
        _along.append(INF)
    _volley.clear()
    for i in (_m.get("burst", []) as Array).size():
        var span: Vector2 = _m.burst[i]
        for n: int in _m.rounds[i]:
            # 回る砲身の拍子は、きっちり等間隔にはならない
            _volley.append(lerpf(span.x, span.y, (n + _rng.randf_range(0.0, 0.7)) / _m.rounds[i]))
    _fired = 0
    _wander = Vector2.ZERO
    _touched.fill(0)
    _edges.clear()
    _show(_m.clips[_rng.randi() % (_m.clips as Array).size()], 0.0)


# --- movement -----------------------------------------------------------

func _bearing(goal: Vector3) -> float:
    var away := _floor(goal - _root.global_position)
    return atan2(away.x, away.z)


## 車体の向きを変える。砲塔は、床に対して同じ向きを保つ。
func _turn(by: float) -> void:
    _root.rotation.y += by
    _actor.aim = wrapf(_actor.aim - by, -PI, PI)


func _face(yaw: float, rate: float, dt: float) -> void:
    var gap := angle_difference(_root.rotation.y, yaw)
    _turn(clampf(gap * (1.0 - exp(-dt * 5.0)), -dt * rate, dt * rate))


## 砲塔を goal へ向ける。回り始めと止まり際に重さが出るよう、回る速さを少しずつ変える。
func _track(goal: Vector3, rate: float, dt: float) -> void:
    var gap := angle_difference(_root.rotation.y + _actor.aim, _bearing(goal))
    _traverse = move_toward(_traverse, clampf(gap * 8.0, -rate, rate), 14.0 * dt)
    _actor.aim = wrapf(_actor.aim + _traverse * dt, -PI, PI)


func _put(at: Vector2) -> void:
    _root.position.x = at.x
    _root.position.z = at.y


## 走る、止まる。速さの変わり方が、車体の傾きになる。
func _run(want: Vector2, accel: float, player_pos: Vector3, dt: float) -> void:
    var before := _drive.motion
    _put(_drive.move(_flat(_root.position), _flat(player_pos), want, accel, dt))
    _lean(before, dt)


func _lean(before: Vector2, dt: float) -> void:
    var push := (_drive.motion - before) / dt
    _actor.lean(Vector3(push.x, 0.0, push.y).rotated(Vector3.UP, -_root.rotation.y), dt)
    skidding = _drive.motion.length() > 1.6 and push.dot(_drive.motion) < 0.0 and push.length() > 4.0


## 踏み込む直前に相手までの距離を測り、脚の先がそこへ届くように、余分に進む距離を決める。
func _reach_for(t: float, player_pos: Vector3) -> void:
    for i in _along.size():
        var lunge: Array = _m.lunge[i]
        if is_inf(_along[i]) and t >= float(lunge[0]):
            var path := absf(_actor.travel(clip, lunge[1]).z - _actor.travel(clip, t).z)
            var gap := _floor(player_pos - _root.global_position).length() - float(lunge[2]) - path
            _along[i] = clampf(gap, lunge[4].x, lunge[4].y) * (-1.0 if _m.has("behind") else 1.0)
            if i == 0 and _aside:
                _veer = angle_difference(_root.rotation.y - _actor.travel(clip, t).y, _bearing(player_pos))


## 動作に書かれた道筋に、相手へ届かせる分を足して、機体を進める。
func _follow(t0: float, t: float, player_pos: Vector3) -> void:
    var a := _actor.travel(clip, t0)
    var b := _actor.travel(clip, t)
    var step := Vector3(b.x - a.x, 0.0, b.z - a.z)
    if phase == "attack":
        for i in _along.size():
            if not is_inf(_along[i]):
                var go: Vector2 = _m.lunge[i][3]
                step.z += _along[i] * (smoothstep(go.x, go.y, t) - smoothstep(go.x, go.y, t0))
    if not step.is_zero_approx():
        var way := step.rotated(Vector3.UP, _root.rotation.y - a.y + _veer)
        _put(_drive.step(_flat(_root.position), _flat(player_pos), _flat(way), float(_m.get("keep", 0.0)) if phase == "attack" else 0.0))
    if not is_equal_approx(a.y, b.y):
        # 車体ごと向きを変える動作。砲塔は相手を見たまま残る
        _turn(b.y - a.y)


func _slip(t: float) -> void:
    _actor.grip = 1.0
    for part: Array in SKID.get(clip, []):
        if t > float(part[0]) and t < float(part[1]):
            _actor.grip = part[2]
            skidding = true


## 立ち止まって重さを移しては、相手のまわりを滑って回り込む。
func _prowl(dt: float, player_pos: Vector3) -> void:
    var before := _drive.motion
    var at := _flat(_root.position)
    _glide -= dt
    if _glide <= 0.0 and not _over:
        _put(_drive.maneuver(at, _flat(player_pos), dt))
    else:
        _put(_drive.settle(at, _flat(player_pos), dt))
    _lean(before, dt)
    var gap := angle_difference(_root.rotation.y, _bearing(player_pos))
    if absf(gap) > 0.10:
        _face(_bearing(player_pos), 0.55 + 0.95 * smoothstep(0.3, 1.4, absf(gap)), dt)
    var length := _actor.clip_length(Actor.IDLE)
    _show(Actor.IDLE, fmod((clip_time if clip == Actor.IDLE else 0.0) + dt, length))


# --- attacks ------------------------------------------------------------

func _advance_attack(dt: float, player_pos: Vector3) -> void:
    var t0 := clip_time
    var t := t0 + dt
    var bearing := _bearing(player_pos)
    for span: Vector2 in _m.turn:
        if t >= span.x and t < span.y:
            _face(bearing + PI if _m.has("behind") else bearing, TURN, dt)
    _locked = t >= float(_m.lock) and not (_m.has("again") and t > _m.again.x and t < _m.again.y)
    _reach_for(t, player_pos)
    _rise = move_toward(_rise, maxf(0.0, player_pos.y), FAN_RISE * dt)
    match id:
        "バルカン":
            _aim_burst(t, dt, player_pos)
        "掃射":
            _aim_fan(t, dt, player_pos)
        _:
            if not _locked:
                _spot = _floor(player_pos)
    _track(_spot, TRAVERSE, dt)
    for i: int in _m.get("guns", []):
        _actor.goal[i] = _spot + Vector3.UP * CHEST
        if id == "バルカン":
            # 構えている間から、弾着の始まる手前の床を向いておく
            var short := _walk(t)
            _actor.goal[i] = _spot + _floor(_root.global_position - _spot).normalized() * short + Vector3.UP * (CHEST + _rise) * (1.0 - short / float(WALK[0].y))
        _actor.level[i] = deg_to_rad(float(_m.level))
        _actor.hold[i] = smoothstep(_m.hold.x, _m.hold.y, t) * (1.0 - smoothstep(_m.hold.z, _m.hold.w, t))
    if id == "バルカン" and t < 3.3:
        # 横へ滑りながら撃ち、撃ち終えてから止まる
        var away := (_flat(_root.position) - _flat(player_pos)).normalized()
        _run(Vector2(-away.y, away.x) * _drive.flank * GLIDE, 2.6, player_pos, dt)
    else:
        _run(Vector2.ZERO, Drive.STOP_ACCEL, player_pos, dt)
    _follow(t0, t, player_pos)
    _slip(t)
    _actor.burn = BURN.z * smoothstep(BURN.x, BURN.x + 0.4, t) if id == "突進" and t < BURN.y else 0.0
    passing = _m.has("hit") and t > float(_m.hit[0].x) - 0.06 and t < float(_m.hit[-1].y) + 0.12
    if t < _actor.clip_length(clip):
        _show(clip, t)
    elif id == "後退" and not _over and _allowed("主砲", _floor(player_pos - _root.global_position).length()):
        _begin("主砲")
    else:
        _idle(float(_m.rest))


## 撃つ前はぴたりと追い、撃ち始めてからは、ゆっくりしか追えない。2つの連射の間で狙い直す。
func _aim_burst(t: float, dt: float, player_pos: Vector3) -> void:
    if t < float(_m.burst[0].x):
        _spot = _floor(player_pos)
    elif t < float(_m.burst[1].y):
        var gap: bool = t > float(_m.burst[0].y) and t < float(_m.burst[1].x)
        _spot = _spot.move_toward(_floor(player_pos), FOLLOW * (3.0 if gap else 1.0) * dt)


## 弾着が、相手の何メートル手前にあるか。
static func _walk(t: float) -> float:
    for i in range(1, WALK.size()):
        if t < WALK[i].x:
            return lerpf(WALK[i - 1].y, WALK[i].y, clampf(inverse_lerp(WALK[i - 1].x, WALK[i].x, t), 0.0, 1.0))
    return 0.0


## 横へ払う間、左右は砲塔の動きが決める。上下は、相手の遠さと高さに合わせて銃口を振り続ける。
## 近づけば下を向き、離れれば起き、跳べば追って上がる。折り返しで、左右の真ん中も取り直す。
func _aim_fan(t: float, dt: float, player_pos: Vector3) -> void:
    var far := clampf(_floor(player_pos - _root.global_position).length(), 3.5, 18.0)
    if not _locked:
        _spot = _floor(player_pos)
    if t < float(_m.lock):
        _actor.fan = far
    else:
        _actor.fan = move_toward(_actor.fan, far, FAN_REACH * dt)
    _actor.fan_height = CHEST - 0.05 + _rise
    # 近い相手へは車体ごと伏せ、遠い相手や上の相手へは車体を起こす
    var down := atan2(2.7 - _actor.fan_height, _actor.fan) - 0.20
    var share := smoothstep(0.30, 1.0, t) * (1.0 - smoothstep(4.1, 4.8, t))
    _actor.stoop = clampf(down * 0.55, -0.11, 0.11) * share


# --- contact ------------------------------------------------------------

func _touches(a: Vector3, b: Vector3, foot: Vector3, radius: float) -> bool:
    var ends := Geometry3D.get_closest_points_between_segments(a, b, foot + Vector3.UP * 0.29, foot + Vector3.UP * 1.71)
    return ends[0].distance_squared_to(ends[1]) <= radius * radius


## 4本の脚のすね(ひざから車輪)と、車輪の球。前のコマの位置から今の位置まで動く間に相手へ触れたら、その脚の動く向きを返す。
## 立っているだけの脚は当たらない。
func _swept(foot: Vector3, dt: float) -> Vector3:
    var lines := PackedVector3Array()
    for leg: String in Actor.LEGS:
        lines.append_array([_actor.point("Knee_" + leg), _actor.point("Sphere_" + leg)])
    var before := _edges if _edges.size() == lines.size() else lines
    _edges = lines
    for i in 4:
        var way := lines[i * 2 + 1] - before[i * 2 + 1]
        if way.length() < STRIKE * dt:
            continue
        for s in 8:
            var u := (s + 1) / 8.0
            var knee := before[i * 2].lerp(lines[i * 2], u)
            var ball := before[i * 2 + 1].lerp(lines[i * 2 + 1], u)
            if _touches(ball, ball, foot, Actor.WHEEL + SERA_RADIUS) or _touches(knee, ball, foot, 0.36 + SERA_RADIUS):
                return way.normalized()
    return Vector3.ZERO


## 表示中の姿勢の砲口から弾を出し、車輪とすねの当たりを調べる。姿勢を反映した後に、同じ1コマの中で呼ぶ。
func contact(player_pos: Vector3, dt: float) -> Array[Dictionary]:
    var hits: Array[Dictionary] = []
    _impact.advance(dt)
    if phase != "attack" or _over:
        _edges.clear()
        return hits
    if _m.has("fire") and _fired == 0 and clip_time >= float(_m.fire):
        _fired = 1
        _shoot(0)
    elif _m.has("burst"):
        while _fired < _volley.size() and clip_time >= _volley[_fired]:
            _shoot(1 + _fired % 2)
            _fired += 1
    elif _m.has("hit"):
        var part := -1
        for i in (_m.hit as Array).size():
            if clip_time >= _m.hit[i].x and clip_time <= _m.hit[i].y:
                part = i
        if part < 0:
            _edges.clear()
        else:
            var way := _swept(player_pos, dt)
            if way != Vector3.ZERO and _touched[part] == 0:
                _touched[part] = 1
                # 機体から離れる向きに、脚の動いた向きを足した方へ飛ばす。敵の側へは飛ばさない
                var out := _floor(player_pos - _root.global_position).normalized()
                var push := _floor(way).normalized() + out
                hits.append({"damage": _m.damage, "direction": push.normalized() if push.length() > 0.1 else out})
    return hits


func _shoot(i: int) -> void:
    if gun == null or i == 0 and not cannon:
        return
    var from := _actor.muzzle(i)
    var way := from.basis.z.normalized()
    var pace := 1.0
    if i > 0:
        # 1発ごとに、丸く散る。加えて、狙いそのものもゆっくりさまよう
        _wander = _wander * 0.94 + Vector2(_rng.randfn(), _rng.randfn()) * WANDER * 0.34
        var off := (Vector2(_rng.randfn(), _rng.randfn()) * SPREAD).limit_length(SPREAD_MOST) + _wander
        way = way.rotated(from.basis.x.normalized(), off.y).rotated(from.basis.y.normalized(), off.x)
        pace = _rng.randf_range(PACE.x, PACE.y)
    if gun.shoot(from.origin, way, i == 0, ["main", "left", "right"][i], pace, _fired % 4 in TRACER):
        fx.pulse(["main", "left", "right"][i])
        if i == 0:
            fx.smoke(from.origin, way)
            _impact.dust(from.origin + _floor(way) * 0.6, 1.1, _floor(way))


## 主砲を撃つ直前、砲身の奥が光り始める強さ。
func charge() -> float:
    if phase != "attack" or _over or id != "主砲" or not cannon or _fired > 0:
        return 0.0
    return smoothstep(1.08, float(_m.fire), clip_time)


func strike(at: Vector3, power: float, way: Vector3) -> void:
    if power >= 1.0:
        _impact.strike(at, power, way)
    else:
        _impact.dust(at, power, way)


# --- being hit ----------------------------------------------------------

func _rebase() -> void:
    var turned := _actor.rebase()
    if turned != 0.0:
        _turn(turned)
        # 向きを変えたのと同じコマのうちに、見えている姿勢を置き直す
        _actor.place(0.0)
        _root.reset_physics_interpolation()


## 技を途中で切り上げる。走っていた勢いは残って滑り、宙にいたら、その高さに見合う時間をかけて落ちる。
func _break_off(next: String, joined: float) -> void:
    var high := INF
    for leg: String in Actor.LEGS:
        high = minf(high, _root.to_local(_actor.point("Sphere_" + leg)).y - _actor.model.position.y - Actor.WHEEL)
    _rebase()
    id = ""
    clip = ""
    _drive.motion = _speed.limit_length(COAST)
    _settle_beyond()
    passing = _through
    _actor.dropping = high > 0.12
    _show(next, 0.0, maxf(joined, sqrt(2.0 * high / GRAVITY)) if _actor.dropping else joined)


## 突進の途中なら、相手の真上で止まらないように、止まる強さを決める。近ければ通り過ぎた先で、遠ければ手前で止まる。
func _settle_beyond() -> void:
    _brake = BRAKE
    _through = passing and _drive.motion.length() > 8.0
    if not _through:
        return
    var way := _drive.motion.normalized()
    var gap := _flat(_foe - _root.global_position)
    var ahead := gap.dot(way)
    if absf(gap.cross(way)) > CLEAR or ahead < -CLEAR:
        return
    var needed := _drive.motion.length_squared() / (2.0 * maxf(0.01, ahead - CLEAR))
    _through = needed > HARD_BRAKE
    _brake = minf(BRAKE, _drive.motion.length_squared() / (2.0 * (ahead + CLEAR))) if _through else maxf(BRAKE, needed)


## 残った勢いを、車輪を滑らせて止める。
func _coast(player_pos: Vector3, dt: float) -> void:
    var fast := _drive.motion.length() > 3.0
    var before := _drive.motion
    passing = _through and _drive.motion.length() > 0.5
    if not _through:
        # 相手へ向かって滑る時は、手前から緩めて、脚の届く所で止まる
        var gap := _flat(player_pos - _root.global_position)
        var toward := gap.normalized()
        var most := maxf(0.0, gap.length() - CLEAR) * 7.0
        _drive.motion -= toward * maxf(0.0, _drive.motion.dot(toward) - most)
    _put(_drive.move(_flat(_root.position), _flat(player_pos), Vector2.ZERO, 1.0 if _actor.dropping else (_brake if fast or _through else Drive.STOP_ACCEL), dt, 0.0 if _through else CLEAR))
    _lean(before, dt)
    if fast and not _actor.dropping:
        _actor.grip = 0.15


## よろけ。脚が折れて倒れている間は受け付けない。
func interrupt() -> void:
    if phase in ["idle", "attack", "hurt"]:
        phase = "hurt"
        _break_off("Hit", 0.08)


## 脚が折れた。その角から床へ落ちる。返す値は、起き上がるまでの秒数。
func break_leg(part: String, count: int) -> float:
    if phase in ["stopped", "fall"]:
        return 0.0
    broken = count
    phase = "down"
    _leg = part.trim_prefix("leg_").to_upper()
    _break_off("Down_" + _leg, 0.10)
    return down_left()


## 倒れてから起き上がり終えるまでの、残りの秒数。
func down_left() -> float:
    return _actor.clip_length(clip) - clip_time - (1.48 if broken < 2 and clip_time < 1.02 else 0.0)


## 撃破。
func fall() -> void:
    phase = "fall"
    _break_off("Defeat", 0.18)


func fall_time() -> float:
    return _actor.clip_length("Defeat")


# --- clock --------------------------------------------------------------

func advance(dt: float, player_pos: Vector3, stunned: bool) -> void:
    if phase == "stopped" or dt <= 0.0:
        return
    if link < 1.0:
        link = minf(1.0, link + dt / _link_time)
        if link >= 1.0 and _actor.dropping:
            _actor.dropping = false
            for leg: String in Actor.LEGS:
                strike(_actor.point("Sphere_" + leg), 0.9, Vector3.ZERO)
    skidding = false
    _foe = player_pos
    _actor.grip = 1.0
    for i in 3:
        if phase != "attack" or not i in _m.get("guns", []):
            _actor.hold[i] = move_toward(_actor.hold[i], 0.0, 4.0 * dt)
    if id != "掃射":
        _actor.stoop = move_toward(_actor.stoop, 0.0, 0.5 * dt)
        if _actor.hold[1] <= 0.0:
            _actor.fan = 0.0
    if phase != "attack":
        _rise = 0.0
        _actor.burn = 0.0
    var before := clip
    var from := clip_time
    var at := _flat(_root.position)
    _step(dt, player_pos, stunned)
    _speed = (_flat(_root.position) - at) / dt
    if clip != before or _actor.dropping:
        return
    # 動作を先へ飛ばした時、飛ばした所の音や土ぼこりは出さない
    from = maxf(from, clip_time - dt * 1.5)
    var flipped := clip.ends_with("_R") and not STEPS.has(clip)
    for mark: Array in STEPS.get(clip.trim_suffix("_R") + "_L" if flipped else clip, []):
        if from < float(mark[0]) and clip_time >= float(mark[0]):
            var joint: String = mark[1]
            if flipped:
                joint = joint.trim_suffix(joint.right(1)) + ("R" if joint.ends_with("_L") else "L")
            strike(_actor.point(joint), mark[2], _forward() * float(mark[3]))
    if clip.begins_with("Down_"):
        var corner := "Sphere_%s_%s" % [_leg[0], _leg[1]]
        for mark: Array in DROP:
            if from < float(mark[0]) and clip_time >= float(mark[0]):
                strike(_actor.point(corner).lerp(_actor.point("Hip_%s_%s" % [_leg[0], _leg[1]]), 0.6 if mark[1] >= 1.0 else 0.0), mark[1], Vector3.ZERO)


func _step(dt: float, player_pos: Vector3, stunned: bool) -> void:
    var t := clip_time + dt
    match phase:
        "intro":
            if t > 3.2:
                _track(player_pos, TRAVERSE, dt)
            if t >= _actor.clip_length(clip):
                _idle(0.5)
            else:
                _show(clip, t)
        "fall":
            _coast(player_pos, dt)
            _show(clip, minf(t, _actor.clip_length(clip)))
        "hurt", "down":
            _slip(t)
            _coast(player_pos, dt)
            if phase == "hurt" or t > 2.7:
                _track(player_pos, TRAVERSE * 0.6, dt)
            else:
                _traverse = 0.0
            if phase == "down" and broken < 2 and t >= 1.02 and t < 2.50:
                # 1本だけなら、すぐに脚を引き寄せて起き上がる。1.02秒と2.50秒は、車体と砲塔が同じ姿勢。脚の数cmと小物の違いは、つないで寄せる
                t += 1.48
                _actor.capture_link()
                link = 0.0
                _link_time = 0.3
            if t < _actor.clip_length(clip):
                _show(clip, t)
            elif not passing:
                _idle(0.35)
        "idle":
            _wait -= dt
            _track(player_pos, TRAVERSE, dt)
            _prowl(dt, player_pos)
            if _wait <= 0.0 and not stunned:
                var key := _choose(player_pos)
                if not key.is_empty():
                    _begin(key)
        "attack":
            _advance_attack(dt, player_pos)
