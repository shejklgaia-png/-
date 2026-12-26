extends RefCounted
## 六輪牙獣の戦闘の進行。共通の物理の1コマごとに戦闘側から進める。
## 1技は動作の列で、下の表が、いつ狙いを決め、どこへ届かせ、いつ当たるかを決める。
const Slash = preload("res://quartet_gate/quartet_slash.gd")
const Shots = preload("res://quartet_gate/quartet_shots.gd")
const Actor = preload("res://tusker_gate/tusker_actor.gd")
const SERA_RADIUS := 0.29
const LINK := 0.26
const TURN := 1.4
const CREEP := 2.6
## 這い進む動作は、1周で車輪が1回転する
const CREEP_STRIDE := 6.534
const DRIVE := 10.89
## ここまで近づいたら、それ以上は詰めない
const NEAR := 8.0
## 動作の中の爪先と牙の先(関節から見た位置)
const CLAW_TIP := Vector3(-0.504, -1.462, 0.0)
const TUSK_TIP := Vector3(0.0, -1.013, 0.351)

## 時刻はすべて動作の中の秒。溜めも余韻も動作の中にあり、ここでは止めない。
##  range 使う間合い(機体の中心から) / weight 選ばれやすさ / rest 次までの間 / lead 相手の何秒先を狙うか
##  site  爪や砲口が届く所(動作の始まりの機体から見た x, z)。相手がここへ来る向きに車体を回す / slope 砲身の傾き
##  aim   この時刻で向きと行き先が決まる / go 届く所を相手に合わせて余分に進む間 / step 余分に進める距離の幅
##  hit   爪や牙が触れて当たる間 / grab 開いた爪の口でつかむ間 / throw つかんだ相手を床へ叩きつける時刻
##  past  突進で相手を通り過ぎる距離 / far 突進で走る距離の範囲
##  damage 威力。爪掴みは catch がつかんだ瞬間、damage が叩きつけ
const MOVES := {
    "爪の薙ぎ払い": {"clip": "Claw", "range": Vector2(7.4, 13.2), "weight": 1.2, "rest": 0.2,
        "site": Vector2(0.8, 10.3), "aim": 0.62, "go": Vector2(0.66, 1.18), "step": Vector2(-2.2, 2.0),
        "hit": Vector2(0.94, 1.30), "damage": 30},
    "爪掴み": {"clip": "ClawGrab", "range": Vector2(8.6, 14.4), "weight": 1.0, "rest": 0.3,
        "site": Vector2(3.5, 10.4), "aim": 0.62, "go": Vector2(0.66, 1.16), "step": Vector2(-2.4, 3.2),
        "grab": Vector2(1.03, 1.20), "throw": 2.245, "catch": 8, "damage": 20},
    "牙の突き上げ": {"clip": "Tusk", "range": Vector2(0.0, 9.2), "weight": 1.3, "rest": 0.35,
        "site": Vector2(0.0, 6.2), "aim": 0.62, "go": Vector2(0.66, 1.14), "step": Vector2(-1.5, 3.0),
        "hit": Vector2(1.03, 1.30), "damage": 26},
    "砲撃": {"clip": "Cannon", "range": Vector2(11.0, 27.0), "weight": 1.1, "rest": 0.5, "lead": 0.35,
        "site": Vector2(-3.61, 9.88), "slope": 0.052, "aim": 0.72, "fire": 1.32, "damage": 32},
    "突進": {"clip": "TruckIn", "range": Vector2(9.0, 40.0), "weight": 1.0, "rest": 0.7, "lead": 0.25,
        "site": Vector2.ZERO, "aim": 0.60, "past": 3.0, "far": Vector2(9.0, 30.0), "damage": 36},
}
## 車輪が床に負けて滑る間と、進みのうち車輪が回る割合
const SKID := {"Claw": [0.92, 1.42, 0.3], "Cannon": [0.74, 2.10, 0.0]}
## 重い所が床を打つ時刻と場所、土ぼこりの強さ、流れる向き(前が正)。強さ1以上は破片も飛ぶ
const STEPS := {
    "Claw": [[1.05, "ClawGrip_L", 0.5, 0.3], [1.11, "ClawGrip_L", 0.7, 0.4], [1.17, "ClawGrip_L", 0.7, 0.2], [1.24, "Wheel_FR", 0.8, 0.0]],
    "ClawGrab": [[1.06, "Wheel_RL", 0.6, -0.8], [1.06, "Wheel_RR", 0.6, -0.8], [2.245, "ClawGrip_L", 1.5, 0.3], [2.26, "Wheel_FL", 0.6, 0.0]],
    "ClawGrab_Miss": [[1.78, "Wheel_RL", 0.8, 0.0], [1.78, "Wheel_RR", 0.8, 0.0]],
    "Tusk": [[0.64, "Wheel_FL", 0.6, 0.0], [0.64, "Wheel_FR", 0.6, 0.0], [1.04, "Head", 0.8, 0.8], [1.62, "Wheel_FL", 0.9, 0.0], [1.62, "Wheel_FR", 0.9, 0.0]],
    "Cannon": [[0.72, "ClawGrip_L", 1.0, 0.0], [1.33, "Muzzle_R", 1.0, 0.7], [1.98, "Wheel_FL", 0.7, 0.0], [1.98, "Wheel_FR", 0.7, 0.0]],
    "TruckOut": [[1.12, "Wheel_FL", 0.5, 0.0]],
    "ChargeReady": [[0.48, "Wheel_RL", 0.5, -0.9], [0.62, "Wheel_RR", 0.5, -0.9], [0.76, "Wheel_RL", 0.6, -0.9], [0.90, "Wheel_RR", 0.6, -0.9],
        [1.06, "Wheel_RL", 0.8, -1.0], [1.10, "Wheel_RR", 0.8, -1.0]],
    "Charge": [[0.15, "Wheel_RL", 0.4, 0.3], [0.45, "Wheel_RR", 0.4, 0.3]],
    "ChargeEnd": [[0.10, "Wheel_FL", 0.6, 1.0], [0.20, "Wheel_FR", 0.6, 1.0], [0.34, "Wheel_FL", 0.6, 1.0], [0.48, "Wheel_FR", 0.6, 0.8],
        [0.64, "Wheel_FL", 0.5, 0.6], [1.02, "Wheel_RL", 0.9, 0.0], [1.02, "Wheel_RR", 0.9, 0.0]],
    "Roar": [[2.62, "Wheel_FL", 0.8, 0.0], [2.62, "Wheel_FR", 0.8, 0.0]],
    "Hit": [[0.20, "Wheel_FL", 0.6, 0.0]],
    "Down": [[0.52, "Wheel_FL", 1.0, 0.0], [0.52, "Wheel_FR", 1.0, 0.0], [0.98, "Muzzle_R", 0.8, 0.0], [1.52, "ClawGrip_L", 1.0, 0.0], [3.42, "Head", 1.2, 0.0]],
}

var phase := "stopped"
var id := ""
var clip := "Idle"
var clip_time := 0.0
var link := 1.0
var dirty := true
## 突進で走っている間。車体の壁を外し、カメラは振り向かない
var passing := false
## 爪で相手をつかんでいる間。つかむかどうかは戦闘側が決める
var holding := false

var _root: Node3D
var _actor: Actor
var _slash: Slash
var _shots: Shots
var _m: Dictionary = {}
var _wait := 0.0
var _seek := 0.0
var _along := 0.0
var _aimed := false
var _spent := false
var _goal := Vector3.ZERO
var _run_left := 0.0
var _gait := 0.0
var _speed := 0.0
var _edges := PackedVector3Array()
var _recent: Array[String] = []
var _player_last := Vector3.INF
var _player_run := Vector3.ZERO
var _rng := RandomNumberGenerator.new()


func setup(world: Node3D, target: Node3D, actor: Actor) -> void:
    _root = target
    _actor = actor
    _slash = Slash.new()
    _slash.name = "TuskerSlash"
    world.add_child(_slash)
    _shots = Shots.new()
    _shots.name = "TuskerShots"
    # 枠線は機体の下にある物だけの前後を見て描かれる。光る玉も下に置き、奥の線が玉の上に出ないようにする
    _shots.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
    actor.model.add_child(_shots)
    for part in _shots.find_children("*", "GeometryInstance3D", true, false):
        var mist: bool = part is MultiMeshInstance3D and ((part.multimesh.mesh as PrimitiveMesh).material as BaseMaterial3D).transparency != 0
        part.set_meta(&"sera_skip_common_id_outline" if mist else &"sera_outline_occluder_only", true)
    _rng.randomize()


func begin() -> void:
    if phase == "stopped":
        phase = "roar"
        _show("Roar", 0.0)


func title() -> String:
    return id


func stop() -> void:
    phase = "stopped"
    id = ""
    passing = false
    holding = false
    if _slash != null:
        _slash.clear()
        _shots.clear()


func in_truck() -> bool:
    return clip in ["TruckIn", "ChargeReady", "Charge", "ChargeEnd", "TruckOut"]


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


func _idle(pause: float) -> void:
    phase = "idle"
    id = ""
    passing = false
    holding = false
    _wait = pause
    _seek = 0.0
    _speed = 0.0
    _slash.clear()
    _show("Idle", 0.0)


# --- choosing -----------------------------------------------------------

## 打点が相手に重なる車体の向き。
func _heading(m: Dictionary, goal: Vector3, from: Vector3) -> float:
    var away := _floor(goal - from)
    var far := maxf(0.5, away.length())
    var side: float = m.site.x + float(m.get("slope", 0.0)) * (far - m.site.y)
    return atan2(away.x, away.z) - asin(clampf(side / far, -0.6, 0.6))


## 間合いに合い、向きも足りている技から選ぶ。続けて同じ技は出さない。
func _choose(player_pos: Vector3) -> String:
    var distance := _floor(player_pos - _root.global_position).length()
    var total := 0.0
    var odds := {}
    for key: String in MOVES:
        var m: Dictionary = MOVES[key]
        if distance < m.range.x or distance > m.range.y:
            continue
        if key != "突進" and absf(angle_difference(_root.rotation.y, _heading(m, player_pos, _root.global_position))) > 0.55:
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
    # 後ろや横へ回り込まれ続けたら、走って間合いを取り直す
    return "突進" if _seek > 3.0 else ""


func _begin(key: String) -> void:
    id = key
    _m = MOVES[key]
    _recent.append(key)
    if _recent.size() > 3:
        _recent.pop_front()
    phase = "attack"
    _aimed = false
    _spent = false
    _along = 0.0
    _edges.clear()
    _show(_m.clip, 0.0)


# --- movement -----------------------------------------------------------

## その場で向きを変える。返す値は回る速さ。
func _face(yaw: float, rate: float, dt: float) -> float:
    var gap := angle_difference(_root.rotation.y, yaw)
    var turn := clampf(gap * (1.0 - exp(-dt * 7.0)), -dt * rate, dt * rate)
    _root.rotation.y += turn
    _actor.roll_wheels(0.0, turn)
    return turn / dt


func _bearing(goal: Vector3) -> float:
    var away := _floor(goal - _root.global_position)
    return atan2(away.x, away.z)


func _move(step: Vector3) -> void:
    _root.position.x += step.x
    _root.position.z += step.z


func _drive(step: float, roll: bool = true) -> void:
    _move(_forward() * step)
    if roll:
        _actor.roll_wheels(step, 0.0)


## 止まり切るまで、残った勢いで重く流れる。
func _coast(dt: float, brake: float) -> void:
    _speed = move_toward(_speed, 0.0, brake * dt)
    _drive(_speed * dt)


## 動作に書かれた道筋(動作の始まりの向きが基準)に、相手へ届かせる分を足して、車体を進める。
func _follow(t0: float, t: float, dt: float) -> void:
    var a := _actor.travel(clip, t0)
    var b := _actor.travel(clip, t)
    var step := Vector3(b.x - a.x, 0.0, b.z - a.z)
    if _m.has("go"):
        step.z += _along * (smoothstep(_m.go.x, _m.go.y, t) - smoothstep(_m.go.x, _m.go.y, t0))
    _move(step.rotated(Vector3.UP, _root.rotation.y - a.y))
    _root.rotation.y += b.y - a.y
    _speed = step.z / dt
    if clip in Actor.ROLLING:
        return
    var skid: Array = SKID.get(clip, [9.0, 9.0, 1.0])
    var grip: float = skid[2] if t > skid[0] and t < skid[1] else 1.0
    _actor.roll_wheels(step.z * grip, (b.y - a.y) * grip)


## 相手へ向き直りながら、這い進む・その場で回るを選ぶ。
func _prowl(dt: float, player_pos: Vector3, chase: bool) -> void:
    var yaw := _bearing(player_pos)
    var turning := _face(yaw, TURN if chase else TURN * 0.7, dt)
    var ahead := absf(angle_difference(_root.rotation.y, yaw)) < 0.6 and _floor(player_pos - _root.global_position).length() > NEAR
    _gait = move_toward(_gait, CREEP if chase and ahead else 0.0, 4.0 * dt)
    _drive(_gait * dt)
    if _gait > 0.3:
        _loop("Creep", _gait * dt / CREEP_STRIDE)
    elif absf(turning) > 0.22 or clip in ["TurnL", "TurnR"] and absf(turning) > 0.06:
        _loop("TurnL" if turning > 0.0 else "TurnR", dt / _actor.clip_length("TurnL") * clampf(absf(turning), 0.45, 1.1))
    else:
        _loop("Idle", dt / _actor.clip_length("Idle"))


## 繰り返す動作を、1周を1とした量だけ進める。
func _loop(next: String, turns: float) -> void:
    var length := _actor.clip_length(next)
    _show(next, fposmod((clip_time if next == clip else 0.0) + turns * length, length))


# --- attacks ------------------------------------------------------------

func _advance_attack(dt: float, player_pos: Vector3) -> void:
    var t0 := clip_time
    var t := t0 + dt
    _spent = _spent or holding
    var goal := _floor(player_pos + _player_run * float(_m.get("lead", 0.0)))
    if not _aimed:
        var moved := _actor.travel(clip, t0)
        var base := _root.rotation.y - moved.y
        var start := _floor(_root.global_position) - Vector3(moved.x, 0.0, moved.z).rotated(Vector3.UP, base)
        if t < float(_m.aim):
            _face(_heading(_m, goal, start) + moved.y, TURN, dt)
        else:
            _aimed = true
            _goal = goal
            if _m.has("step"):
                _along = clampf((goal - start).rotated(Vector3.UP, -base).z - _m.site.y, _m.step.x, _m.step.y)
    _follow(t0, t, dt)
    if _m.has("fire") and t0 < float(_m.fire) and t >= float(_m.fire):
        _shoot()
    if t >= _actor.clip_length(clip):
        _idle(float(_m.rest))
    elif clip == "ClawGrab" and not _spent and t > _m.grab.y:
        # 爪が空を噛んだ。前へのめって、大きな隙をさらす
        _show("ClawGrab_Miss", t)
    else:
        _show(clip, t)


## 変形 → 空転 → 走る → 止まる → 戻る。向きは空転の途中で決まる。
func _advance_charge(dt: float, player_pos: Vector3) -> void:
    var t0 := clip_time
    var t := t0 + dt
    var length := _actor.clip_length(clip)
    if clip == "Charge":
        var step := minf(_run_left, DRIVE * dt)
        _drive(step, false)
        _run_left -= step
        if _run_left <= 0.0:
            _show("ChargeEnd", 0.0)
        else:
            _show(clip, fmod(t, length))
        return
    if clip == "TruckIn" or clip == "ChargeReady" and t < float(_m.aim):
        _face(_bearing(player_pos + _player_run * float(_m.lead)), 1.8, dt)
    elif clip == "TruckOut":
        _face(_bearing(player_pos), 0.7, dt)
    elif not _aimed:
        _aimed = true
        _run_left = clampf(_floor(player_pos - _root.global_position).dot(_forward()) + float(_m.past), _m.far.x, _m.far.y) \
            - (_actor.travel(clip, length).z - _actor.travel(clip, t0).z)
    _follow(t0, minf(t, length), dt)
    passing = clip == "ChargeEnd" or clip == "ChargeReady" and t > 1.05
    if t < length:
        _show(clip, t)
        return
    match clip:
        "TruckIn":
            _show("ChargeReady", t - length)
        "ChargeReady":
            _show("Charge", t - length)
        "ChargeEnd":
            _show("TruckOut", 0.0)
        "TruckOut":
            _idle(float(_m.rest))


## 砲弾は、狙いを決めた時に相手がいた所へ飛ぶ。
func _shoot() -> void:
    var from: Array[Vector3] = [_actor.point("Muzzle_R")]
    var ways: Array[Vector3] = [(from[0] - _actor.point("Barrel_R")).normalized()]
    _shots.fire(from, ways, _goal, {"size": 0.34, "speed": 46.0, "arc": 0.10, "blast": 1.4, "damage": _m.damage})
    _shots.burst(from[0], 1.3)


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
    for s in 8:
        var u := (s + 1) / 8.0
        for i in wide.size():
            if _touches(before[i * 2].lerp(lines[i * 2], u), before[i * 2 + 1].lerp(lines[i * 2 + 1], u), foot, wide[i] + SERA_RADIUS):
                return true
    return false


func _claw_lines() -> PackedVector3Array:
    var lines := PackedVector3Array([_actor.point("Forearm_L"), _actor.point("Wrist_L"), _actor.point("Wrist_L"), _actor.point("ClawGrip_L")])
    for key in ["A", "B", "C"]:
        var knuckle := _actor.point("Claw%s2_L" % key)
        lines.append_array([_actor.point("Claw%s1_L" % key), knuckle, knuckle, _actor.point("Claw%s2_L" % key, CLAW_TIP)])
    return lines


func _tusk_lines() -> PackedVector3Array:
    return PackedVector3Array([_actor.point("Tusk_L"), _actor.point("Tusk_L", TUSK_TIP), _actor.point("Tusk_R"), _actor.point("Tusk_R", TUSK_TIP),
        _actor.point("Head", Vector3(0.0, 0.5, 0.0)), _actor.point("Head", Vector3(0.0, 0.4, 0.9))])


## 突進で当たるもの。牙、頭、前の鉄枠、畳んだ両腕、車輪と車台。
func _ram_lines() -> PackedVector3Array:
    var lines := _tusk_lines()
    lines.append_array([_actor.point("Bumper", Vector3(2.0, 0.0, 0.3)), _actor.point("Bumper", Vector3(-2.0, 0.0, 0.3)),
        _actor.point("Forearm_L"), _actor.point("ClawGrip_L"), _actor.point("Forearm_R"), _actor.point("Muzzle_R")])
    for axle in ["F", "M", "R"]:
        lines.append_array([_actor.point("Wheel_%sL" % axle), _actor.point("Wheel_%sR" % axle)])
    return lines


func _result(player_pos: Vector3, along: Vector3) -> Dictionary:
    _spent = true
    # 機体から離れる向きに、当たった物が動いた向きを足した方へ飛ばす
    var push := (_floor(player_pos - _root.global_position).normalized() + _floor(along).normalized()).normalized()
    return {"damage": _m.damage, "direction": push if not push.is_zero_approx() else _forward()}


## 表示中の姿勢の爪・牙・車体で当たりを調べる。姿勢を反映した後に、同じ1コマの中で呼ぶ。
func contact(player_pos: Vector3, dt: float) -> Array[Dictionary]:
    var hits: Array[Dictionary] = []
    for s in _shots.advance(dt, player_pos):
        hits.append({"damage": s.damage, "direction": s.push})
    if phase != "attack" or id == "爪掴み":
        return hits
    if id == "突進":
        if clip == "Charge" or clip == "ChargeReady" and clip_time > 1.08 or clip == "ChargeEnd" and clip_time < 0.72:
            if _swept(_ram_lines(), [0.14, 0.14, 0.6, 0.55, 0.5, 0.42, 1.0, 1.0, 1.0], player_pos) and not _spent:
                hits.append(_result(player_pos, _forward()))
        return hits
    if not _m.has("hit") or clip_time < _m.hit.x or clip_time > _m.hit.y:
        _slash.fade()
        _edges.clear()
        return hits
    var last := _edges
    var claw := id == "爪の薙ぎ払い"
    var lines := _claw_lines() if claw else _tusk_lines()
    var tips: Array[Vector3] = []
    for i in ([6, 10, 14] if claw else [0, 2]):
        tips.append_array([lines[i].lerp(lines[i + 1], 0.55), lines[i + 1]])
    _slash.add(tips)
    var wide: PackedFloat32Array = [0.5, 0.6, 0.24, 0.2, 0.24, 0.2, 0.24, 0.2] if claw else [0.14, 0.14, 0.6]
    if _swept(lines, wide, player_pos) and not _spent:
        hits.append(_result(player_pos, lines[3] - last[3] if claw and last.size() > 3 else _forward()))
    return hits


# --- holding ------------------------------------------------------------

## 開いた爪の口に、今のコマで相手が入ったか。
func can_grab(player_pos: Vector3) -> bool:
    if phase != "attack" or clip != "ClawGrab" or holding:
        return false
    if clip_time < _m.grab.x or clip_time > _m.grab.y:
        _edges.clear()
        return false
    return _swept([_actor.point("Wrist_L"), grip()], [0.55], player_pos)


## 3本の爪が合わさる所。つかんだ相手の胸がここへ来る。
func grip() -> Vector3:
    return _actor.point("ClawGrip_L")


## 叩きつけるまでの残り秒。0以下なら、もう床を打った。
func throw_left() -> float:
    return float(_m.throw) - clip_time


func catch_damage() -> int:
    return _m.catch


func throw_damage() -> int:
    return _m.damage


# --- being hit ----------------------------------------------------------

## よろけ。変形中と突進中は受け付けない。
func interrupt() -> void:
    if phase == "stopped" or phase == "fall" or in_truck():
        return
    phase = "hurt"
    id = ""
    passing = false
    holding = false
    _gait = 0.0
    _speed = clampf(_speed, -3.0, 5.0)
    _slash.clear()
    clip = ""
    _show("Hit", 0.0)


## 撃破。トラック形態なら、急いで戻ってから崩れ落ちる。
func fall() -> void:
    phase = "fall"
    id = ""
    passing = true
    holding = false
    _slash.clear()
    _shots.clear()
    _speed = DRIVE if clip == "Charge" else clampf(_speed, -3.0, DRIVE)
    if clip == "TruckIn":
        _show("TruckOut", (1.0 - clip_time / _actor.clip_length("TruckIn")) * _actor.clip_length("TruckOut"))
    elif clip in ["ChargeReady", "Charge", "ChargeEnd"]:
        _show("TruckOut", 0.0)
    elif clip != "TruckOut":
        _show("Down", 0.0)


## 撃破の動作が終わるまでの秒数の目安。
func fall_time() -> float:
    return _actor.clip_length("Down") + (_actor.clip_length("TruckOut") / 2.4 if in_truck() else 0.0)


func _advance_fall(dt: float) -> void:
    _coast(dt, 16.0)
    if clip == "TruckOut":
        var t := clip_time + dt * 2.4
        if t >= _actor.clip_length(clip):
            _show("Down", 0.0)
        else:
            _show(clip, t)
    else:
        _show("Down", minf(clip_time + dt, _actor.clip_length("Down")))


# --- clock --------------------------------------------------------------

func advance(dt: float, player_pos: Vector3, stunned: bool) -> void:
    if phase == "stopped" or dt <= 0.0:
        return
    if link < 1.0:
        link = minf(1.0, link + dt / LINK)
    var before := clip
    var from := clip_time
    _step(dt, player_pos, stunned)
    if clip != before:
        return
    for mark: Array in STEPS.get(clip, []):
        if from < float(mark[0]) and clip_time >= float(mark[0]):
            var way := _forward() * float(mark[3])
            if float(mark[2]) >= 1.0:
                _shots.strike(_actor.point(mark[1]), mark[2], way)
            else:
                _shots.dust(_actor.point(mark[1]), mark[2], way)


func _step(dt: float, player_pos: Vector3, stunned: bool) -> void:
    if phase == "fall":
        _advance_fall(dt)
        return
    if _player_last.is_finite():
        _player_run = _player_run.lerp((_floor(player_pos - _player_last) / dt).limit_length(4.5), 1.0 - exp(-dt * 9.0))
    _player_last = player_pos
    if stunned and phase != "hurt" and not in_truck():
        if phase == "idle":
            _loop("Idle", dt / _actor.clip_length("Idle"))
        return
    match phase:
        "roar", "hurt":
            _coast(dt, 14.0)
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
            # 這い進んでいた勢いは、構える間に消える
            _gait = move_toward(_gait, 0.0, 9.0 * dt)
            _drive(_gait * dt)
            if id == "突進":
                _advance_charge(dt, player_pos)
            else:
                _advance_attack(dt, player_pos)
