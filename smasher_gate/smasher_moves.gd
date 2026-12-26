extends RefCounted
## スマッシャーVの戦闘の進行。共通の物理の1コマごとに戦闘側から進める。
## 1技は1つの動作で、下の表が、どこにいる相手へ出し、いつ狙いを決め、いつ当たるかを決める。
const Impact = preload("res://boss_motion/impact.gd")
const Shots = preload("res://quartet_gate/quartet_shots.gd")
const Actor = preload("res://smasher_gate/smasher_actor.gd")
const SERA_RADIUS := 0.29
const SERA_EYES := 1.35
const LINK := 0.26
## 宙にいる所や、拳を高く上げた所から崩れる時は、ゆっくりつなぐ
const DROP_LINK := 0.5
## 歩きと足踏みを回す速さの上限(1で動作のまま)と、歩き出しと止まりにかける時間
const WALK_PACE := 1.3
const TURN_PACE := 1.8
const EASE := 0.80
## 足踏みを始める角度と、止める角度
const TURN_FROM := 0.30
const TURN_TO := 0.09
## ここまで近づいたら詰めない。CLOSE より近いと、下がって間合いを作る
const NEAR := 4.9
const CLOSE := 2.7
## 宙で体の向きを変えられる角度
const AIR_TURN := 1.4
## 振り向きざまの技で、相手の方へ足せる角度
const WHIRL_TURN := 0.42
## 止まり際に打ち出す両拳が、走り終えた所から届く距離
const CHARGE_REACH := 5.0

## 時刻はすべて動作の中の秒。溜めも余韻も動作の中にあり、ここでは止めない。
##  spot  拳や足が当たる所の中心(動作の始まりの機体から見た x 左, z 前)と、その幅の半分 half
##  weight 選ばれやすさ / rest 次までの間 / lead 相手の何秒先を狙うか
##  ahead 足を止めて打つ技で、相手が何秒先にいる所を見て選ぶか。走り続けると、行き先へ打たれる
##  twist 足を動かさずに腰から上を回して狙える角度 / hub 当たる時の腰の軸の z / turn 回してよい間 / settle 足を踏み直しながら向きを戻す間
##  steer 振り上げている間に、軸足で体ごと回して狙える角度
##  air   宙で距離を合わせる間 / spin 宙で体の向きを変える間 / reach 余分に跳べる距離の幅
##  back  振り向きざまに打つ技で、回る向き(左が正)と、届く距離の幅 / whirl 回りながら相手の方へ向きを足す間
##  hits  [触れて当たる間, 当たる所(L 左腕, R 右腕, l 左足と腰, F 右足), 威力] の列。1つにつき当たるのは1回
##  gap   突進に入れる向きのずれ(TURN_FROM より広くする。狭いと、向き直りも突進もしない角度ができる) / past 突進で相手を通り過ぎる距離
const MOVES := {
    "杭打ち正拳": {"clip": "Straight", "spot": Vector2(-0.3, 5.0), "half": Vector2(0.75, 1.2), "weight": 1.1, "rest": 0.50, "lead": 0.14,
        "twist": 0.26, "hub": 0.2, "turn": Vector2(0.30, 0.90), "settle": Vector2(1.70, 2.50), "hits": [[Vector2(1.00, 1.28), "R", 38]]},
    "左右の連打": {"clip": "OneTwo", "spot": Vector2(0.1, 4.7), "half": Vector2(0.7, 1.2), "weight": 1.3, "rest": 0.50, "lead": 0.14,
        "twist": 0.26, "hub": 0.2, "turn": Vector2(0.20, 1.24), "settle": Vector2(1.95, 2.70), "hits": [[Vector2(0.72, 0.96), "L", 18], [Vector2(1.42, 1.68), "R", 32]]},
    "両拳の叩きつけ": {"clip": "Slam", "spot": Vector2(0.0, 5.35), "half": Vector2(1.5, 0.6), "weight": 1.0, "rest": 0.60, "lead": 0.16,
        "twist": 0.26, "hub": 0.2, "turn": Vector2(0.40, 1.18), "settle": Vector2(1.90, 2.70), "hits": [[Vector2(1.27, 1.48), "LR", 42]]},
    "低いなぎ払い": {"clip": "Sweep", "spot": Vector2(0.4, 5.0), "half": Vector2(2.6, 0.75), "weight": 1.1, "rest": 0.50, "ahead": 1.0,
        "hits": [[Vector2(0.95, 1.34), "L", 28]]},
    "突き上げ": {"clip": "Upper", "spot": Vector2(-0.6, 3.3), "half": Vector2(0.8, 1.1), "weight": 1.2, "rest": 0.50, "lead": 0.12,
        "twist": 0.26, "hub": 0.1, "turn": Vector2(0.24, 0.82), "settle": Vector2(1.64, 2.40), "hits": [[Vector2(0.92, 1.16), "R", 34]]},
    "踏みつけ": {"clip": "Stamp", "spot": Vector2(-0.5, 2.6), "half": Vector2(0.6, 0.8), "weight": 1.6, "rest": 0.45, "lead": 0.12,
        "steer": 0.34, "turn": Vector2(0.22, 0.80),
        "hits": [[Vector2(0.93, 1.09), "F", 36]]},
    "右の裏拳": {"clip": "BackfistR", "back": -1.0, "range": Vector2(1.8, 4.8), "whirl": Vector2(0.84, 1.50), "weight": 1.6, "rest": 0.50,
        "hits": [[Vector2(0.96, 1.34), "R", 34]]},
    "左の裏拳": {"clip": "BackfistL", "back": 1.0, "range": Vector2(1.8, 4.8), "whirl": Vector2(0.84, 1.50), "weight": 1.6, "rest": 0.50,
        "hits": [[Vector2(0.96, 1.34), "L", 34]]},
    "跳び込み打ち": {"clip": "Leap", "spot": Vector2(0.0, 8.3), "half": Vector2(1.2, 0.5), "weight": 1.1, "rest": 0.60, "lead": 0.55,
        "air": Vector2(0.86, 1.50), "spin": Vector2(0.86, 1.42), "reach": Vector2(-1.8, 4.0), "hits": [[Vector2(1.38, 1.58), "R", 42]]},
    "突進": {"clip": "ChargeReady", "range": Vector2(8.5, 60.0), "weight": 1.0, "rest": 0.60, "lead": 0.38,
        "gap": 0.36, "turn": Vector2(0.10, 0.92), "past": 0.6, "damage": 38},
}
## 突進は1周で3.3m。足の着く順を崩さないよう、必ず1周の切れ目で止まりに移る
const LAPS_MAX := 8
## 突進の後、足を床に食い込ませて滑る間
const BRAKE := 0.64
## 重い所が床を打つ時刻と場所、土ぼこりの強さ、流れる向き(前が正)。強さ1以上は破片も飛ぶ
const STEPS := {
    "Walk": [], "Back": [],
    "Straight": [[1.08, "Foot_L", 0.8, 0.3], [1.18, "Foot_R", 0.5, -0.8]],
    "OneTwo": [[0.82, "Foot_L", 0.5, 0.3], [1.49, "Foot_L", 0.8, 0.3], [1.58, "Foot_R", 0.4, -0.6]],
    "Slam": [[1.32, "Foot_L", 0.6, 0.2], [1.39, "Hand_L", 1.7, 0.4], [1.39, "Hand_R", 1.7, 0.4]],
    "Sweep": [[1.10, "Foot_L", 0.7, 0.3], [1.14, "Hand_L", 0.6, 0.6]],
    "Upper": [[0.96, "Foot_L", 0.6, 0.2]],
    "Stamp": [[1.03, "Foot_R", 1.8, 0.2]],
    "BackfistR": [[1.02, "Foot_L", 0.6, 0.0], [1.38, "Foot_L", 0.5, 0.0]],
    "BackfistL": [[1.00, "Foot_R", 0.6, 0.0], [1.36, "Foot_R", 0.5, 0.0]],
    "Leap": [[0.86, "Foot_L", 0.9, -1.0], [0.86, "Foot_R", 0.9, -1.0], [1.53, "Hand_R", 2.0, 0.6], [1.58, "Foot_L", 0.8, 0.4], [1.63, "Foot_R", 0.8, 0.4]],
    "ChargeReady": [[0.56, "Foot_R", 0.6, -0.6], [1.10, "Foot_R", 0.8, -1.0], [1.29, "Foot_L", 0.7, 0.2]],
    "Charge": [[0.26, "Foot_L", 0.5, -0.7], [0.32, "Foot_R", 0.7, 0.2], [0.57, "Foot_R", 0.5, -0.7], [0.61, "Foot_L", 0.7, 0.2]],
    "ChargeEnd": [[0.16, "Foot_L", 0.8, 1.0], [0.28, "Foot_R", 0.8, 1.0], [0.34, "Foot_L", 0.9, 1.0], [0.48, "Foot_L", 0.7, 0.9]],
    "Intro": [[3.86, "Foot_L", 0.6, 0.0]],
    "Defeat": [[0.78, "Foot_L", 0.6, 0.0], [1.95, "Foot_R", 0.5, 0.0], [3.84, "Chest", 1.8, 0.5]],
}
## 拳と、杭の通る前腕の実体に沿う線 [関節, 端, 端, 太さ]。左腕の値で、右腕は左右を返す。
const FIST := [
    ["Hand", Vector3(-0.42, -0.62, 0.05), Vector3(0.36, -0.62, 0.05), 0.55],
    ["Hand", Vector3(-0.50, -0.95, -0.02), Vector3(0.42, -0.95, -0.02), 0.38],
    ["Ram", Vector3(0.0, -1.25, 0.0), Vector3(0.0, -2.15, 0.0), 0.72],
]
## 踏みつける足とすね(左足の値)
const FOOT := [
    ["Foot", Vector3(0.0, -0.38, -0.75), Vector3(0.0, -0.38, 0.10), 0.55],
    ["Toe", Vector3(0.0, 0.06, -0.05), Vector3(0.0, 0.06, 0.40), 0.42],
    ["Shin", Vector3(0.0, -0.20, 0.0), Vector3(0.0, -1.00, -0.10), 0.60],
]
## 突進と跳び込みで当たる腰。すねと足は FOOT を左右とも使う
const TRUNK := ["Pelvis", Vector3(-0.35, -0.20, 0.0), Vector3(0.35, -0.20, 0.0), 0.62]

var phase := "stopped"
var id := ""
var clip := "Idle"
var clip_time := 0.0
var link := 1.0
var dirty := true
## 跳んでいる間と、突進で走っている間。体の壁を外し、カメラは振り向かない
var passing := false

var _root: Node3D
var _actor: Actor
var _impact := Impact.new()
var _m: Dictionary = {}
var _wait := 0.0
var _seek := 0.0
var _link_time := LINK
var _elapsed := 0.0
## 歩き(前が正)と足踏み(左が正)の混ざり具合、足の運びの進み(1周を1とする)、待機の時刻
var _walk := 0.0
var _turn := 0.0
var _gait := 0.0
var _breath := 0.0
var _turning := false
var _aimed := false
## hits の列のうち、もう当てた物
var _spent: Array[bool] = []
var _window := -1
var _bend := 0.0
var _extra := 0.0
var _laps := 0
var _slide := 0.0
var _shine := 1.0
var _edges := PackedVector3Array()
var _recent: Array[String] = []
var _player_last := Vector3.INF
var _player_run := Vector3.ZERO
var _rng := RandomNumberGenerator.new()


func setup(_world: Node3D, target: Node3D, actor: Actor) -> void:
    _root = target
    _actor = actor
    _impact.name = "SmasherImpact"
    Shots.under(_impact, actor.model)
    _rng.randomize()


func begin() -> void:
    if phase == "stopped":
        phase = "wake"
        _show("Intro", 0.0)


func title() -> String:
    return "起動" if phase == "wake" else id


func stop() -> void:
    phase = "stopped"
    id = ""
    passing = false


## 今の姿勢を機体へ反映する。
func pose() -> void:
    dirty = false
    var mix: Array = []
    if phase == "idle":
        # 待機に、歩きと足踏みを混ざり具合の分だけ重ねる
        mix.append(["Idle", _breath * _actor.clip_length("Idle"), 1.0 - absf(_walk) - absf(_turn)])
        var stride := "Walk" if _walk >= 0.0 else "Back"
        mix.append([stride, _gait * _actor.clip_length(stride), absf(_walk)])
        # 右回りの足踏みは左右が逆なので、半周ずらすと足の着く順がそろう
        if _turn >= 0.0:
            mix.append(["Turn", _gait * _actor.clip_length("Turn"), _turn])
        else:
            mix.append(["TurnR", fposmod(_gait + 0.5, 1.0) * _actor.clip_length("TurnR"), -_turn])
    else:
        mix.append([clip, clip_time, 1.0])
    # 突進の制動と、撃破で投げ出される間は、滑らせる
    _actor.grip = not (clip == "ChargeEnd" and clip_time < BRAKE or phase == "fall" and _slide > 0.0)
    _actor.apply_pose(mix, link, _elapsed)
    _elapsed = 0.0


## よろけない間。宙や走りの途中で止めると、その場で固まって見える。
func steady() -> bool:
    return phase == "wake" or clip == "Charge" or clip == "ChargeReady" and clip_time > 0.9 or clip == "ChargeEnd" and clip_time < 0.6 \
        or clip == "Leap" and clip_time > 0.75 and clip_time < 1.75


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


func _idle(pause: float) -> void:
    phase = "idle"
    id = ""
    passing = false
    _wait = pause
    _seek = 0.0
    _walk = 0.0
    _turn = 0.0
    _gait = 0.0
    _breath = 0.0
    _turning = false
    _edges.clear()
    _show("Idle", 0.0)


# --- choosing -----------------------------------------------------------

func _bearing(goal: Vector3) -> float:
    var away := _floor(goal - _root.global_position)
    return atan2(away.x, away.z)


## 機体から見た相手の位置(x 左, y 前)。
func _local(goal: Vector3) -> Vector2:
    var p := _floor(goal - _root.global_position).rotated(Vector3.UP, -_root.rotation.y)
    return Vector2(p.x, p.z)


## 拳の当たる所が相手に重なる、腰から上のひねり。p は動作の始まりの機体から見た位置。
func _aim_twist(m: Dictionary, p: Vector2) -> float:
    if not m.has("twist"):
        return 0.0
    var hub := Vector2(0.0, m.hub)
    var to: Vector2 = p - hub
    var spot: Vector2 = m.spot - hub
    return clampf(angle_difference(atan2(spot.x, spot.y), atan2(to.x, to.y)), -float(m.twist), float(m.twist))


## 当たる所を相手に重ねるのに要る、体の回り。
func _off(m: Dictionary, p: Vector2) -> float:
    return angle_difference(atan2(m.spot.x, m.spot.y), atan2(p.x, p.y))


## 今の立ち位置のまま、その技が相手に届くか。
func _fits(m: Dictionary, p: Vector2) -> bool:
    if m.has("back"):
        # 真後ろの左右どちらにいても、近い側から回って届く
        var round := _behind(m, p)
        return p.length() >= m.range.x and p.length() <= m.range.y and round > 1.85 and round < 3.75
    if m.has("range"):
        return p.length() >= m.range.x and p.length() <= m.range.y and absf(atan2(p.x, p.y)) < m.gap
    if m.has("twist"):
        var hub := Vector2(0.0, m.hub)
        # Vector2 の x, y は床の x, z。左回りが正になるよう、逆に回す
        p = hub + (p - hub).rotated(_aim_twist(m, p))
    elif m.has("steer"):
        var gap := _off(m, p)
        p = p.rotated(clampf(gap, -float(m.steer), float(m.steer)))
    elif m.has("air"):
        if absf(atan2(p.x, p.y)) > 0.6:
            return false
        p = Vector2(0.0, p.length() - clampf(p.length() - m.spot.y, m.reach.x, m.reach.y))
    return absf(p.x - m.spot.x) <= m.half.x and absf(p.y - m.spot.y) <= m.half.y


## 振り向く向きへ測った、相手までの角度(0〜1周)。
func _behind(m: Dictionary, p: Vector2) -> float:
    return fposmod(atan2(p.x, p.y) * float(m.back), TAU)


## 届く技から選ぶ。続けて同じ技は出さない。
func _choose(player_pos: Vector3) -> String:
    var p := _local(player_pos)
    var total := 0.0
    var odds := {}
    for key: String in MOVES:
        var m: Dictionary = MOVES[key]
        if not _fits(m, _local(player_pos + _player_run * float(m.get("ahead", 0.0)))):
            continue
        var ago := _recent.rfind(key)
        var again: float = 1.0 if ago < 0 else [0.0, 0.0, 0.45, 0.8][mini(_recent.size() - ago, 3)]
        var w := float(m.weight) * again
        if w > 0.0:
            odds[key] = w
            total += w
    var roll := _rng.randf() * total
    for key: String in odds:
        roll -= odds[key]
        if roll <= 0.0:
            return key
    if _seek < 1.8:
        return ""
    # 遠くを逃げ続ける相手には、同じ技でも突進で追う。後ろや横へ回り込まれ続けたら、跳んで間合いを取り直す
    if p.length() < MOVES["突進"].range.x:
        return "跳び込み打ち"
    return "突進" if _fits(MOVES["突進"], p) else ""


func _begin(key: String) -> void:
    id = key
    _m = MOVES[key]
    _recent.append(key)
    if _recent.size() > 3:
        _recent.pop_front()
    _show(_m.clip, 0.0, LINK if absf(_walk) + absf(_turn) < 0.25 else 0.38)
    phase = "attack"
    _aimed = false
    _spent.clear()
    _spent.resize(maxi(1, _m.get("hits", []).size()))
    _window = -1
    _bend = 0.0
    _extra = 0.0
    _laps = 0
    _edges.clear()


# --- movement -----------------------------------------------------------

func _move(step: Vector3) -> void:
    _root.position.x += step.x
    _root.position.z += step.z


## 動作に書かれた道筋(動作の始まりの向きが基準)のとおりに機体を進める。
func _follow(t0: float, t: float) -> void:
    var a := _actor.travel(clip, t0)
    var b := _actor.travel(clip, t)
    _move(Vector3(b.x - a.x, 0.0, b.z - a.z).rotated(Vector3.UP, _root.rotation.y - a.y))
    _root.rotation.y += b.y - a.y


## 歩いて寄る、下がる、足踏みで向き直る。混ざり具合はゆっくり変え、その分だけ機体を進めるので、着いた足は滑らない。
func _prowl(dt: float, player_pos: Vector3, chase: bool) -> void:
    var gap := angle_difference(_root.rotation.y, _bearing(player_pos))
    var far := _floor(player_pos - _root.global_position).length()
    _turning = absf(gap) > (TURN_TO if _turning else TURN_FROM)
    var turn := signf(gap) if _turning else 0.0
    var walk := 0.0
    if chase and far > NEAR and absf(gap) < 1.1:
        # 歩きながら曲がる時は、歩きと足踏みを混ぜる
        walk = 1.0 - (clampf(absf(gap) * 1.6, 0.0, 0.7) if _turning else 0.0)
        turn *= 1.0 - walk
    elif chase and far < CLOSE and absf(gap) < 0.5:
        walk = -1.0
        turn = 0.0
    # 逆の運びへは、一度止まってから移る
    if walk * _walk < 0.0 or turn * _turn < 0.0:
        walk = 0.0
        turn = 0.0
    var ease := dt / EASE
    _walk = move_toward(_walk, walk, ease)
    _turn = move_toward(_turn, turn, ease)
    var busy := absf(_walk) + absf(_turn)
    if busy > 1.0:
        _walk /= busy
        _turn /= busy
        busy = 1.0
    var pace := clampf(absf(gap) * 2.6, 0.8, TURN_PACE) if absf(_turn) > absf(_walk) else (WALK_PACE if far > NEAR + 1.5 else 1.0)
    var stride := "Walk" if _walk >= 0.0 else "Back"
    var length := lerpf(_actor.clip_length("Turn"), _actor.clip_length(stride), absf(_walk) / maxf(0.001, busy))
    if busy <= 0.001:
        _gait = 0.0
    else:
        var turns := dt * pace / length
        _gait = fposmod(_gait + turns, 1.0)
        var ahead := _actor.travel(stride, _actor.clip_length(stride)).z * absf(_walk) * turns
        var swing := _actor.travel("Turn", _actor.clip_length("Turn")).y * _turn * turns
        _root.rotation.y += swing * 0.5
        _move(_forward() * ahead)
        _root.rotation.y += swing * 0.5
    _breath = fposmod(_breath + dt / _actor.clip_length("Idle"), 1.0)
    dirty = true


## 腰から上のひねりを、足の向きへ移す。腰の軸を動かさないので、上体と拳はその場に残る。
func _settle(amount: float) -> void:
    var pivot := _floor(_actor.point("Waist"))
    var from := _floor(_root.global_position) - pivot
    _move(from.rotated(Vector3.UP, amount) - from)
    _root.rotation.y += amount
    _actor.twist -= amount


## 目の灯の強さ。打つ前の溜めで強く、当てた後と撃破では弱い。
func _warning() -> float:
    if phase == "fall":
        return 0.0 if clip_time > 3.3 else 0.6
    if phase == "wake":
        return clampf((clip_time - 0.5) * 2.0, 0.05, 1.0)
    if phase != "attack":
        return 1.0
    if id == "突進":
        return 1.0 if clip == "ChargeEnd" and clip_time > 0.45 else 2.6
    var first: float = _m.hits[0][0].x
    var last: float = _m.hits[-1][0].y
    return 2.6 if clip_time > first - 0.55 and clip_time < last else 1.0


func _watch(dt: float, player_pos: Vector3) -> void:
    _elapsed += dt
    _actor.gaze = player_pos + Vector3.UP * SERA_EYES
    # 構えの間も相手を見る。打ち始めたら、動作の中の頭の動きに任せる
    var see := phase == "idle" or phase == "attack" and not _aimed
    _actor.gaze_weight = move_toward(_actor.gaze_weight, 1.0 if see else 0.0, dt * 3.0)
    _shine = move_toward(_shine, _warning(), dt * 9.0)
    _actor.shine(_shine)
    if phase != "attack":
        _actor.twist = move_toward(_actor.twist, 0.0, dt * 0.9)


# --- attacks ------------------------------------------------------------

static func _within(t: float, span: Vector2) -> float:
    return smoothstep(span.x, span.y, t)


func _advance_attack(dt: float, player_pos: Vector3) -> void:
    var t0 := clip_time
    var t := t0 + dt
    var goal := player_pos + _player_run * float(_m.get("lead", 0.0))
    if _m.has("twist"):
        if t < _m.turn.y:
            if t > _m.turn.x:
                # 動作の始まりの機体から見た位置に直して、ひねりを決める
                var bend := _aim_twist(_m, _local(goal) + Vector2(0.0, _actor.travel(clip, t0).z))
                _actor.twist += clampf((bend - _actor.twist) * (1.0 - exp(-dt * 7.0)), -dt * 0.8, dt * 0.8)
        else:
            _aimed = true
        if t0 < _m.settle.x and t >= _m.settle.x:
            _bend = _actor.twist
        if t > _m.settle.x:
            _settle(_bend * (_within(t, _m.settle) - _within(t0, _m.settle)))
    elif _m.has("steer"):
        if t > _m.turn.x and t < _m.turn.y:
            var most: float = _m.steer
            var bend := clampf(_off(_m, _local(goal) + Vector2(0.0, _actor.travel(clip, t0).z)), -most - _bend, most - _bend)
            bend = clampf(bend * (1.0 - exp(-dt * 7.0)), -dt * 0.8, dt * 0.8)
            _bend += bend
            _root.rotation.y += bend
        elif t >= _m.turn.y:
            _aimed = true
    elif _m.has("back"):
        if not _aimed and t >= _m.whirl.x:
            # 回り終えた時に相手を正面に見るよう、足す角度を決める
            _aimed = true
            _bend = clampf(_behind(_m, _local(goal)) - deg_to_rad(165.0), -WHIRL_TURN, WHIRL_TURN) * float(_m.back)
        _root.rotation.y += _bend * (_within(t, _m.whirl) - _within(t0, _m.whirl))
    elif _m.has("air"):
        if not _aimed and t >= _m.air.x:
            # 足が離れる瞬間に、向きと跳ぶ距離が決まる
            _aimed = true
            var p := _local(goal)
            var gap := atan2(p.x, p.y)
            _bend = gap if absf(gap) < AIR_TURN else 0.0
            _extra = clampf(p.length() + _actor.travel(clip, t0).z - float(_m.spot.y), _m.reach.x, _m.reach.y) if absf(gap) < AIR_TURN else 1.5
        if _aimed:
            # 狙った先へまっすぐ跳びながら、着くまでに体をそちらへ回す
            var left := _bend * (1.0 - _within(t0, _m.spin))
            var way := _forward().rotated(Vector3.UP, left)
            _move(way * (_extra * (_even(t, _m.air) - _even(t0, _m.air)) + _actor.travel(clip, t).z - _actor.travel(clip, t0).z))
            _root.rotation.y += _bend * (_within(t, _m.spin) - _within(t0, _m.spin))
        passing = t > 0.90 and t < 1.52
    elif t >= _m.hits[0][0].x - 0.25:
        _aimed = true
    if not (_aimed and _m.has("air")):
        _follow(t0, t)
    if t >= _actor.clip_length(clip):
        _idle(float(_m.rest))
    else:
        _show(clip, t)


## 宙を等しい速さで進む割合。
static func _even(t: float, span: Vector2) -> float:
    return clampf((t - span.x) / (span.y - span.x), 0.0, 1.0)


## 両拳を顔の前で合わせて向きを決める → 走る → 杭を打ち出しながら止まる。
func _advance_charge(dt: float, player_pos: Vector3) -> void:
    var t0 := clip_time
    var t := t0 + dt
    var length := _actor.clip_length(clip)
    if clip == "ChargeReady":
        if t > _m.turn.x and t < _m.turn.y:
            var gap := angle_difference(_root.rotation.y, _bearing(player_pos + _player_run * float(_m.lead)))
            _root.rotation.y += clampf(gap * (1.0 - exp(-dt * 7.0)), -dt * 0.7, dt * 0.7)
        elif t >= _m.turn.y and not _aimed:
            _aimed = true
            var rest: float = _actor.travel(clip, length).z - _actor.travel(clip, t0).z
            var lap := _actor.travel("Charge", _actor.clip_length("Charge")).z
            _laps = clampi(ceili((_local(player_pos).y + float(_m.past) - rest - CHARGE_REACH) / lap), 1, LAPS_MAX)
    _follow(t0, minf(t, length))
    passing = clip == "Charge" or clip == "ChargeReady" and t > 1.10 or clip == "ChargeEnd" and t < 0.75
    if t < length:
        _show(clip, t)
        return
    t -= length
    match clip:
        "ChargeReady":
            _next("Charge", t)
        "Charge":
            _laps -= 1
            _next("Charge" if _laps > 0 else "ChargeEnd", t)
        _:
            _idle(float(_m.rest))


## 切れ目の姿勢が同じ動作へ、混ぜずに移る。
func _next(next: String, time: float) -> void:
    clip = next
    clip_time = 0.0
    link = 1.0
    _follow(0.0, time)
    clip_time = time
    dirty = true


# --- contact ------------------------------------------------------------

func _touches(a: Vector3, b: Vector3, foot: Vector3, radius: float) -> bool:
    var low := foot + Vector3.UP * 0.29
    var high := foot + Vector3.UP * 1.71
    var ends := Geometry3D.get_closest_points_between_segments(a, b, low, high)
    return ends[0].distance_squared_to(ends[1]) <= radius * radius


## 太さを持った線の列(2点で1本)が、前のコマの位置から今の位置まで動く間に相手へ触れたか。
## 速い振りがすり抜けないよう、間を細かく刻む。
func _swept(lines: PackedVector3Array, wide: PackedFloat32Array, foot: Vector3) -> bool:
    var before := _edges if _edges.size() == lines.size() else lines
    _edges = lines
    for s in 6:
        var u := (s + 1) / 6.0
        for i in wide.size():
            if _touches(before[i * 2].lerp(lines[i * 2], u), before[i * 2 + 1].lerp(lines[i * 2 + 1], u), foot, wide[i] + SERA_RADIUS):
                return true
    return false


func _limbs(who: String) -> Array:
    var lines := PackedVector3Array()
    var wide := PackedFloat32Array()
    for part in who:
        var side := "L" if part in ["L", "l"] else "R"
        var flip := Vector3(1.0 if side == "L" else -1.0, 1.0, 1.0)
        for one: Array in (FIST if part in ["L", "R"] else FOOT):
            lines.append_array([_actor.point(one[0] + "_" + side, one[1] * flip), _actor.point(one[0] + "_" + side, one[2] * flip)])
            wide.append(one[3])
    if "l" in who:
        lines.append_array([_actor.point(TRUNK[0], TRUNK[1]), _actor.point(TRUNK[0], TRUNK[2])])
        wide.append(TRUNK[3])
    return [lines, wide]


## 今開いている当たり。[列の番号, 当たる所, 威力] を返し、なければ空。
func _open() -> Array:
    if phase != "attack":
        return []
    if id == "突進":
        # 走る間は両拳と体、止まり際は打ち出す両拳
        if clip == "Charge" or clip == "ChargeReady" and clip_time > 1.10:
            return [0, "LRlF", _m.damage]
        return [0, "LR", _m.damage] if clip == "ChargeEnd" and clip_time < 0.42 else []
    for i in _m.hits.size():
        var one: Array = _m.hits[i]
        if clip_time >= one[0].x and clip_time <= one[0].y:
            return [i, one[1], one[2]]
    return []


## 表示中の姿勢の拳と足で当たりを調べる。姿勢を反映した後に、同じ1コマの中で呼ぶ。
func contact(player_pos: Vector3, dt: float) -> Array[Dictionary]:
    _impact.advance(dt)
    var now := _open()
    if now.is_empty():
        _edges.clear()
        _window = -1
        return []
    if _window != now[0]:
        _edges.clear()
        _window = now[0]
    var last := _edges
    var limbs := _limbs(now[1])
    if not _swept(limbs[0], limbs[1], player_pos) or _spent[now[0]]:
        return []
    _spent[now[0]] = true
    # 機体から離れる向きに、当たった所が動いた向きを足した方へ飛ばす
    var along: Vector3 = _forward() if id == "突進" or last.size() < 4 else limbs[0][2] - last[2]
    var push := (_floor(player_pos - _root.global_position).normalized() + _floor(along).normalized()).normalized()
    return [{"damage": now[2], "direction": push if not push.is_zero_approx() else _forward()}]


# --- being hit ----------------------------------------------------------

## どちらかの拳が、待機よりずっと高い所にあるか。
func _raised() -> bool:
    return _actor.point("Hand_L").y > 3.2 or _actor.point("Hand_R").y > 3.2


## よろけ。起動中、宙にいる間、突進の間は受け付けない。
func interrupt() -> void:
    if phase in ["stopped", "fall"] or steady():
        return
    # 拳を高く上げている所からは、少し長くかけて降ろす
    var high := _raised()
    phase = "hurt"
    id = ""
    passing = false
    _edges.clear()
    clip = ""
    _show("Hit", 0.0, 0.42 if high else 0.16)


## 撃破。走っていた勢いで滑りながら崩れる。
func fall() -> void:
    var high := clip == "Leap" and passing or _raised()
    _slide = 4.6 if clip == "Charge" or clip == "Leap" and passing else 0.0
    phase = "fall"
    id = ""
    passing = true
    _edges.clear()
    _show("Defeat", 0.0, DROP_LINK if high or _slide > 0.0 else LINK)


## 撃破の動作が終わるまでの秒数。
func fall_time() -> float:
    return _actor.clip_length("Defeat")


# --- clock --------------------------------------------------------------

func advance(dt: float, player_pos: Vector3, stunned: bool) -> void:
    if phase == "stopped" or dt <= 0.0:
        return
    if link < 1.0:
        link = minf(1.0, link + dt / _link_time)
    var before := clip
    var from := clip_time
    _step(dt, player_pos, stunned)
    _watch(dt, player_pos)
    if phase == "fall":
        _impact.advance(dt)
    var until := clip_time if clip == before and clip_time >= from else INF
    for mark: Array in STEPS.get(before, []):
        if from < float(mark[0]) and until >= float(mark[0]) and float(mark[0]) <= _actor.clip_length(before):
            var at := _actor.point(mark[1])
            var way := _forward() * float(mark[3])
            if float(mark[2]) >= 1.0:
                _impact.strike(at, mark[2], way)
            else:
                _impact.dust(at, mark[2], way)


func _step(dt: float, player_pos: Vector3, stunned: bool) -> void:
    if phase == "fall":
        _slide = move_toward(_slide, 0.0, 14.0 * dt)
        _move(_forward() * _slide * dt)
        _show("Defeat", minf(clip_time + dt, _actor.clip_length("Defeat")))
        return
    if _player_last.is_finite():
        _player_run = _player_run.lerp((_floor(player_pos - _player_last) / dt).limit_length(4.5), 1.0 - exp(-dt * 9.0))
    _player_last = player_pos
    if stunned and phase not in ["hurt", "wake"] and not steady():
        return
    match phase:
        "wake", "hurt":
            _show(clip, clip_time + dt)
            if clip_time >= _actor.clip_length(clip):
                _idle(0.4)
        "idle":
            _wait -= dt
            _prowl(dt, player_pos, _wait <= 0.0)
            if _wait <= 0.0:
                _seek += dt
                var next := _choose(player_pos)
                if not next.is_empty():
                    _begin(next)
        "attack":
            if id == "突進":
                _advance_charge(dt, player_pos)
            else:
                _advance_attack(dt, player_pos)
