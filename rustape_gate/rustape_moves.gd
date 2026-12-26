extends RefCounted
## ラストエイプの戦闘の進行。共通の物理の1コマごとに戦闘側から進める。
## 1技は1つの動作で、下の表が、どこにいる相手へ出し、いつ狙いを決め、いつ当たるかを決める。
const Impact = preload("res://boss_motion/impact.gd")
const Shots = preload("res://quartet_gate/quartet_shots.gd")
const Actor = preload("res://rustape_gate/rustape_actor.gd")
const SERA_RADIUS := 0.29
const SERA_EYES := 1.35
const LINK := 0.26
## 宙にいる所や、両手を上げた所から崩れる時は、ゆっくりつなぐ
const DROP_LINK := 0.5
## 歩きと足踏みを回す速さの上限(1で動作のまま)と、歩き出しと止まりにかける時間
const WALK_PACE := 1.3
const TURN_PACE := 1.8
const EASE := 0.80
## 足踏みを始める角度と、止める角度
const TURN_FROM := 0.30
const TURN_TO := 0.09
## ここまで近づいたら詰めない。CLOSE より近いと、押し下がって間合いを作る
const NEAR := 4.6
const CLOSE := 3.2
## 宙で体の向きを変えられる角度
const AIR_TURN := 1.4

## 時刻はすべて動作の中の秒。溜めも余韻も動作の中にあり、ここでは止めない。
##  spot  こぶしが当たる所の中心(動作の始まりの機体から見た x 左, z 前)と、その幅の半分 half
##  weight 選ばれやすさ / rest 次までの間 / lead 相手の何秒先を狙うか
##  ahead 足を止めて打つ技で、相手が何秒先にいる所を見て選ぶか。走り続けると、行き先へ振り下ろされる
##  twist 足を動かさずに腰から上を回して狙える角度 / hub 当たる時の腰の軸の z / turn 回してよい間(両手が床から離れている間) / settle 足を踏み直しながら向きを戻す間
##  air   宙で距離を合わせる間 / spin 宙で体の向きを変える間 / reach 余分に跳べる距離の幅
##  hit   こぶしが触れて当たる間 / arm 当たる腕 / body 胴と頭も当たる
##  gap   突進に入れる向きのずれ(TURN_FROM より広くする。狭いと、向き直りも突進もしない角度ができる) / past 突進で相手を通り過ぎる距離
const MOVES := {
    "正拳": {"clip": "Attack_Punch", "spot": Vector2(-1.4, 4.0), "half": Vector2(0.55, 1.25), "weight": 1.2, "rest": 0.45, "lead": 0.12,
        "twist": 0.26, "hub": -0.6, "turn": Vector2(0.38, 1.02), "settle": Vector2(2.20, 2.96),
        "hit": Vector2(1.12, 1.36), "arm": "R", "damage": 36},
    "なぎ払い": {"clip": "Attack_Sweep", "spot": Vector2(1.0, 3.8), "half": Vector2(1.6, 1.0), "weight": 1.1, "rest": 0.45, "ahead": 1.0,
        "hit": Vector2(0.97, 1.40), "arm": "L", "damage": 28},
    "両拳の叩きつけ": {"clip": "Attack_Slam", "spot": Vector2(0.0, 3.2), "half": Vector2(1.3, 1.1), "weight": 0.9, "rest": 0.6, "lead": 0.12,
        "twist": 0.26, "hub": -1.2, "turn": Vector2(0.42, 1.30), "settle": Vector2(2.60, 3.40),
        "hit": Vector2(1.38, 1.62), "arm": "LR", "damage": 40},
    "左手の叩きつぶし": {"clip": "Attack_SlamL", "spot": Vector2(3.1, 3.2), "half": Vector2(0.75, 1.5), "weight": 1.6, "rest": 0.45, "ahead": 1.2,
        "hit": Vector2(1.18, 1.42), "arm": "L", "damage": 36},
    "右手の叩きつぶし": {"clip": "Attack_SlamR", "spot": Vector2(-3.1, 3.2), "half": Vector2(0.75, 1.5), "weight": 1.6, "rest": 0.45, "ahead": 1.2,
        "hit": Vector2(1.18, 1.42), "arm": "R", "damage": 36},
    "飛びかかり": {"clip": "Attack_Leap", "spot": Vector2(0.0, 6.6), "half": Vector2(1.0, 0.5), "weight": 1.1, "rest": 0.6, "lead": 0.52,
        "air": Vector2(1.03, 1.55), "spin": Vector2(1.03, 1.48), "reach": Vector2(-1.5, 4.0), "hit": Vector2(1.42, 1.72), "arm": "LR", "body": true, "damage": 38},
    "突進": {"clip": "Charge_Ready", "range": Vector2(8.5, 60.0), "weight": 1.0, "rest": 0.6, "lead": 0.30,
        "gap": 0.36, "turn": Vector2(0.17, 0.90), "past": 1.5, "damage": 38},
}
## 突進は1周で5.2m。手足の着く順を崩さないよう、必ず1周の切れ目で止まりに移る
const LAPS_MAX := 5
## 突進の後、手足を床に食い込ませて滑る間
const BRAKE := 0.92
## 突進で相手に重ねる、体の中心からの横の距離
const LINE := 0.42
## 重い所が床を打つ時刻と場所、土ぼこりの強さ、流れる向き(前が正)。強さ1以上は破片も飛ぶ
const STEPS := {
    "Attack_Punch": [[0.83, "Foot_L", 0.5, 0.2], [1.25, "Foot_L", 0.6, 0.4], [1.38, "Hand_L", 0.7, 0.2], [2.55, "Hand_R", 0.5, 0.0]],
    "Attack_Sweep": [[1.24, "Foot_R", 0.5, 0.2], [2.45, "Hand_L", 0.5, 0.0]],
    "Attack_Slam": [[1.59, "Hand_L", 1.6, 0.4], [1.59, "Hand_R", 1.6, 0.4], [1.64, "Foot_L", 0.5, 0.0], [2.80, "Hand_L", 0.4, 0.0], [3.20, "Hand_R", 0.4, 0.0]],
    "Attack_SlamL": [[1.37, "Hand_L", 1.8, 0.3], [1.37, "Foot_L", 0.4, 0.0], [2.92, "Hand_R", 0.4, 0.0]],
    "Attack_SlamR": [[1.37, "Hand_R", 1.8, 0.3], [1.37, "Foot_R", 0.4, 0.0], [2.92, "Hand_L", 0.4, 0.0]],
    "Attack_Leap": [[1.02, "Foot_L", 0.9, -1.0], [1.02, "Foot_R", 0.9, -1.0], [1.60, "Hand_L", 1.5, 0.6], [1.60, "Hand_R", 1.5, 0.6], [1.71, "Foot_L", 0.8, 0.4],
        [1.73, "Foot_R", 0.8, 0.4]],
    "Charge_Ready": [[0.47, "Hand_R", 0.5, 0.0], [0.73, "Hand_L", 0.5, 0.0], [1.20, "Foot_L", 0.8, -1.0], [1.26, "Foot_R", 0.8, -1.0]],
    "Charge": [[0.07, "Foot_L", 0.5, -0.6], [0.12, "Foot_R", 0.5, -0.6], [0.38, "Hand_L", 0.6, -0.2], [0.47, "Hand_R", 0.6, -0.2]],
    "Charge_End": [[0.09, "Foot_L", 0.8, 1.0], [0.17, "Foot_R", 0.8, 1.0], [0.32, "Hand_L", 0.8, 1.0], [0.40, "Hand_R", 0.8, 1.0], [0.60, "Hand_L", 0.7, 0.9],
        [0.72, "Hand_R", 0.6, 0.8], [0.90, "Hand_L", 0.5, 0.6]],
    "Intro": [[1.90, "Hand_R", 0.5, 0.0], [2.35, "Hand_L", 0.5, 0.0], [3.51, "Hand_L", 1.4, 0.3], [3.51, "Hand_R", 1.4, 0.3]],
    "Defeat": [[1.13, "Hand_L", 0.5, 0.0], [2.50, "Chest", 1.8, 0.6]],
}
## こぶしと前腕の実体に沿う線 [関節, 端, 端, 太さ]。左腕の値で、右腕は左右を返す。
## 動作の当たる間で、部品の表面そのものを使った判定と、当たる床の広さ・時刻が合うことを確かめてある
const FIST := [
    ["Hand", Vector3(-0.30, -0.35, 0.15), Vector3(0.40, -0.35, 0.15), 0.42],
    ["Hand", Vector3(-0.28, -0.80, 0.80), Vector3(0.36, -0.80, 0.62), 0.46],
    ["Hand", Vector3(-0.36, -1.02, 1.32), Vector3(0.36, -1.02, 1.06), 0.42],
    ["Hand", Vector3(-0.60, -0.55, 0.45), Vector3(-0.60, -1.15, 0.75), 0.24],
    ["Forearm", Vector3(0.0, -0.10, 0.05), Vector3(-0.03, -1.30, 0.75), 0.50],
]
## 突進と飛びかかりで当たる胴、ボンネット、頭、すねと足
const TRUNK := [
    ["Chest", Vector3(-0.55, 0.35, 0.50), Vector3(0.55, 0.35, 0.50), 1.05],
    ["Chest", Vector3(-0.45, 0.55, 1.90), Vector3(0.45, 0.55, 1.90), 0.80],
    ["Head", Vector3(0.0, -0.25, 0.45), Vector3(0.0, 0.15, 0.40), 0.52],
    ["Shin_L", Vector3.ZERO, Vector3(0.0, -0.75, -0.80), 0.33], ["Shin_R", Vector3.ZERO, Vector3(0.0, -0.75, -0.80), 0.33],
    ["Foot_L", Vector3(0.0, -0.55, 0.20), Vector3(0.05, -0.60, 0.75), 0.35], ["Foot_R", Vector3(0.0, -0.55, 0.20), Vector3(-0.05, -0.60, 0.75), 0.35],
]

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
## 歩き(前が正)と足踏み(左が正)の混ざり具合、手足の運びの進み(1周を1とする)、待機の時刻
var _walk := 0.0
var _turn := 0.0
var _gait := 0.0
var _breath := 0.0
var _turning := false
var _aimed := false
var _spent := false
var _bend := 0.0
var _extra := 0.0
var _laps := 0
var _slide := 0.0
var _edges := PackedVector3Array()
var _recent: Array[String] = []
var _player_last := Vector3.INF
var _player_run := Vector3.ZERO
var _rng := RandomNumberGenerator.new()


func setup(_world: Node3D, target: Node3D, actor: Actor) -> void:
    _root = target
    _actor = actor
    _impact.name = "RustApeImpact"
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
        # 右回りの足踏みは左右が逆なので、半周ずらすと手足の着く順がそろう
        if _turn >= 0.0:
            mix.append(["Turn", _gait * _actor.clip_length("Turn"), _turn])
        else:
            mix.append(["TurnR", fposmod(_gait + 0.5, 1.0) * _actor.clip_length("TurnR"), -_turn])
    else:
        mix.append([clip, clip_time, 1.0])
    # 突進の制動と、撃破で投げ出される間は、滑らせる
    _actor.grip = not (clip == "Charge_End" and clip_time < BRAKE or phase == "fall" and _slide > 0.0)
    _actor.apply_pose(mix, link, _elapsed)
    _elapsed = 0.0


## よろけない間。宙や走りの途中で止めると、その場で固まって見える。
func steady() -> bool:
    return phase == "wake" or clip == "Charge" or clip == "Charge_Ready" and clip_time > 0.9 or clip == "Charge_End" and clip_time < 0.6 \
        or clip == "Attack_Leap" and clip_time > 0.85 and clip_time < 1.75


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


## こぶしの落ちる所が相手に重なる、腰から上のひねり。p は動作の始まりの機体から見た位置。
func _aim_twist(m: Dictionary, p: Vector2) -> float:
    if not m.has("twist"):
        return 0.0
    var hub := Vector2(0.0, m.hub)
    var to: Vector2 = p - hub
    var spot: Vector2 = m.spot - hub
    return clampf(angle_difference(atan2(spot.x, spot.y), atan2(to.x, to.y)), -float(m.twist), float(m.twist))


## 今の立ち位置のまま、その技が相手に届くか。
func _fits(m: Dictionary, p: Vector2) -> bool:
    if m.has("range"):
        return p.length() >= m.range.x and p.length() <= m.range.y and absf(atan2(p.x, p.y)) < m.gap
    if m.has("twist"):
        var hub := Vector2(0.0, m.hub)
        # Vector2 の x, y は床の x, z。左回りが正になるよう、逆に回す
        p = hub + (p - hub).rotated(_aim_twist(m, p))
    elif m.has("air"):
        if absf(atan2(p.x, p.y)) > 0.6:
            return false
        p = Vector2(0.0, p.length() - clampf(p.length() - m.spot.y, m.reach.x, m.reach.y))
    return absf(p.x - m.spot.x) <= m.half.x and absf(p.y - m.spot.y) <= m.half.y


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
    if _seek < 2.8:
        return ""
    # 遠くを逃げ続ける相手には、同じ技でも突進で追う。後ろや横へ回り込まれ続けたら、跳んで間合いを取り直す
    if p.length() < MOVES["突進"].range.x:
        return "飛びかかり"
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
    _spent = false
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


## 歩いて寄る、押し下がる、足踏みで向き直る。混ざり具合はゆっくり変え、その分だけ機体を進めるので、着いた手足は滑らない。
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


## 腰から上のひねりを、足の向きへ移す。腰の軸を動かさないので、上体と手はその場に残る。
func _settle(amount: float) -> void:
    var pivot := _floor(_actor.point("Waist"))
    var from := _floor(_root.global_position) - pivot
    _move(from.rotated(Vector3.UP, amount) - from)
    _root.rotation.y += amount
    _actor.twist -= amount


func _watch(dt: float, player_pos: Vector3) -> void:
    _elapsed += dt
    _actor.gaze = player_pos + Vector3.UP * SERA_EYES
    # 構えの間も相手を見る。打ち始めたら、動作の中の頭の動きに任せる
    var see := phase == "idle" or phase == "attack" and not _aimed
    _actor.gaze_weight = move_toward(_actor.gaze_weight, 1.0 if see else 0.0, dt * 3.0)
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
            _move(way * (_extra * (_within(t, _m.air) - _within(t0, _m.air)) + _actor.travel(clip, t).z - _actor.travel(clip, t0).z))
            _root.rotation.y += _bend * (_within(t, _m.spin) - _within(t0, _m.spin))
        passing = t > 1.05 and t < 1.58
    elif t >= _m.hit.x - 0.25:
        _aimed = true
    if not (_aimed and _m.has("air")):
        _follow(t0, t)
    if t >= _actor.clip_length(clip):
        _idle(float(_m.rest))
    else:
        _show(clip, t)


## こぶしを片方ずつ置いて向きを決める → 走る → 食い込ませて止まる。
func _advance_charge(dt: float, player_pos: Vector3) -> void:
    var t0 := clip_time
    var t := t0 + dt
    var length := _actor.clip_length(clip)
    if clip == "Charge_Ready":
        if t > _m.turn.x and t < _m.turn.y:
            var goal := player_pos + _player_run * float(_m.lead)
            # 真ん中で狙うと、走る体の下をくぐれてしまう。あごと足の通る線を相手に重ねる
            var off := asin(clampf(LINE / maxf(1.0, _floor(goal - _root.global_position).length()), 0.0, 0.3))
            var gap := angle_difference(_root.rotation.y, _bearing(goal))
            gap += off if gap < 0.0 else -off
            _root.rotation.y += clampf(gap * (1.0 - exp(-dt * 7.0)), -dt * 0.7, dt * 0.7)
        elif t >= _m.turn.y and not _aimed:
            _aimed = true
            var rest: float = _actor.travel(clip, length).z - _actor.travel(clip, t0).z
            var lap := _actor.travel("Charge", _actor.clip_length("Charge")).z
            _laps = clampi(ceili((_local(player_pos).y + float(_m.past) - rest) / lap), 1, LAPS_MAX)
    _follow(t0, minf(t, length))
    passing = clip == "Charge" or clip == "Charge_Ready" and t > 1.25 or clip == "Charge_End" and t < 1.0
    if t < length:
        _show(clip, t)
        return
    t -= length
    match clip:
        "Charge_Ready":
            _next("Charge", t)
        "Charge":
            _laps -= 1
            _next("Charge" if _laps > 0 else "Charge_End", t)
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


func _limbs(arms: String, trunk: bool) -> Array:
    var lines := PackedVector3Array()
    var wide := PackedFloat32Array()
    for side in arms:
        var flip := Vector3(1.0 if side == "L" else -1.0, 1.0, 1.0)
        for one: Array in FIST:
            lines.append_array([_actor.point(one[0] + "_" + side, one[1] * flip), _actor.point(one[0] + "_" + side, one[2] * flip)])
            wide.append(one[3])
    if trunk:
        for one: Array in TRUNK:
            lines.append_array([_actor.point(one[0], one[1]), _actor.point(one[0], one[2])])
            wide.append(one[3])
    return [lines, wide]


## 表示中の姿勢のこぶしと体で当たりを調べる。姿勢を反映した後に、同じ1コマの中で呼ぶ。
func contact(player_pos: Vector3, dt: float) -> Array[Dictionary]:
    _impact.advance(dt)
    var open := false
    if phase == "attack":
        if id == "突進":
            open = clip == "Charge" or clip == "Charge_Ready" and clip_time > 1.22 or clip == "Charge_End" and clip_time < 0.75
        else:
            open = clip_time >= _m.hit.x and clip_time <= _m.hit.y
    if not open:
        _edges.clear()
        return []
    var last := _edges
    var limbs := _limbs(_m.get("arm", "LR"), id == "突進" or _m.has("body"))
    if not _swept(limbs[0], limbs[1], player_pos) or _spent:
        return []
    _spent = true
    # 機体から離れる向きに、当たった腕が動いた向きを足した方へ飛ばす
    var along: Vector3 = _forward() if id == "突進" or last.size() < 4 else limbs[0][2] - last[2]
    var push := (_floor(player_pos - _root.global_position).normalized() + _floor(along).normalized()).normalized()
    return [{"damage": _m.damage, "direction": push if not push.is_zero_approx() else _forward()}]


# --- being hit ----------------------------------------------------------

## よろけ。起動中、宙にいる間、突進の間は受け付けない。
func interrupt() -> void:
    if phase in ["stopped", "fall"] or steady():
        return
    # 両手を上げて立っている所からは、少し長くかけて降ろす
    var high := _actor.point("Hand_L").y > 2.6 or _actor.point("Hand_R").y > 2.6
    phase = "hurt"
    id = ""
    passing = false
    _edges.clear()
    clip = ""
    _show("Hit", 0.0, 0.42 if high else 0.16)


## 撃破。走っていた勢いで滑りながら崩れる。
func fall() -> void:
    var high := clip == "Attack_Leap" and passing or _actor.point("Hand_L").y > 2.6 or _actor.point("Hand_R").y > 2.6
    _slide = 7.0 if clip == "Charge" or clip == "Attack_Leap" and passing else 0.0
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
