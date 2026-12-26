extends RefCounted
## 床に着いたこぶしと足を、その場に留める。
## 動作どうしを混ぜている間や、機体の向きが変わる間は、動作のままだと手足が床の上を滑る。
## 着いている間のずれをここで打ち消し、手足が宙にある間に動作の位置へ戻す。
## 着いたままずれが大きくなった手足は、1本ずつ持ち上げて踏み直す。
const HOSES := 6
## 腕と脚の [付け根, 曲がる所, 先]。先の下に続くつま先は、足と一緒に動く
const CHAINS := [["UpperArm_L", "Forearm_L", "Hand_L"], ["UpperArm_R", "Forearm_R", "Hand_R"],
    ["Thigh_L", "Shin_L", "Foot_L"], ["Thigh_R", "Shin_R", "Foot_R"]]
## こぶしと足の裏の、床に着く点(左の値。右は左右を返す)
const FIST := [Vector3(0.524, -1.470, 1.222), Vector3(-0.524, -1.470, 1.515), Vector3(0.740, -1.470, 0.436), Vector3(-0.730, -1.465, 0.647)]
const SOLE := [Vector3(0.480, -0.815, -0.484), Vector3(-0.340, -0.815, -0.484), Vector3(0.470, -0.815, 0.500), Vector3(-0.330, -0.815, 0.500)]
const TOES := [Vector3(0.576, -0.160, 0.623), Vector3(-0.576, -0.160, 0.643)]
## 動作の中で、着いているとみなす高さと、混ざった姿勢で着く・離れるとみなす高さ
const TOUCH := 0.015
const LAND := 0.025
const LEAVE := 0.035
## 曲げの限り(度)。まっすぐ伸ばしきらず、ひじは部品が当たらない所まで
const BEND := [Vector2(4.0, 73.0), Vector2(4.0, 73.0), Vector2(6.0, 148.0), Vector2(6.0, 148.0)]
## 踏み直しを始めるずれと、それにかける時間、上げる高さ
const DRIFT := 0.10
const DRIFT_WALK := 0.28
const STEP_TIME := 0.24
const STEP_HIGH := 0.10
## 床への沈みと浮きを直す速さ
const LIFT_RATE := 3.0
## 宙で動作の位置へ戻る速さ。止まる時に行き過ぎない
const RETURN := 13.0
## 遠くに着いた手足へ届くように、腰を下げる限り
const SINK := 0.32
const RISE := 0.12
## 1コマにこれより動いたら、機体が置き直されたとみなす
const JUMP := 0.7

var _joint: Array = []
var _toe: Array = []
var _hips: Node3D
var _model: Node3D
var _hinge: Array[Vector3] = []
var _reach: Array[Vector2] = []
var _bones: Array[Vector2] = []
var _soft: Array = []
var _tables: Array = []
var _held := [false, false, false, false]
var _shift: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]
var _turn := [0.0, 0.0, 0.0, 0.0]
var _shift_speed: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]
var _turn_speed := [0.0, 0.0, 0.0, 0.0]
var _lift := [0.0, 0.0, 0.0, 0.0]
## 踏み直しの進み(負なら踏み直していない)、かける時間、始めた時のずれ
var _step := [-1.0, -1.0, -1.0, -1.0]
var _step_time := [0.0, 0.0, 0.0, 0.0]
var _step_shift: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]
var _step_turn := [0.0, 0.0, 0.0, 0.0]
var _late := [false, false, false, false]
var _last: Array = [PackedVector3Array(), PackedVector3Array(), PackedVector3Array(), PackedVector3Array()]
var _from := [1.0, 1.0, 1.0, 1.0]
var _sink := 0.0


## joints は基準の姿勢のまま渡す。
func setup(model: Node3D, joints: Dictionary) -> void:
    _model = model
    _hips = joints["Hips"]
    for names: Array in CHAINS:
        var a: Node3D = joints[names[0]]
        var b: Node3D = joints[names[1]]
        var c: Node3D = joints[names[2]]
        _joint.append([a, b, c])
        _toe.append(joints.get(String(names[2]).replace("Foot", "Toe")) if String(names[2]).begins_with("Foot") else null)
        var upper := b.position
        var lower := b.transform.basis * c.position
        _hinge.append(b.transform.basis.inverse() * upper.cross(lower).normalized())
        _bones.append(Vector2(upper.length(), lower.length()))
        var i := _bones.size() - 1
        _reach.append(Vector2(_length(i, BEND[i].y), _length(i, BEND[i].x)))
    for side: String in ["_L", "_R"]:
        var soft: Array[Node3D] = [joints["CylBarrel" + side], joints["CylMid" + side], joints["CylRod" + side]]
        for h in HOSES:
            soft.append(joints["HoseArm%d%s" % [h, side]])
        _soft.append(soft)
        _tables.append([])


## 油圧とホースの向きは、ひじの曲がりだけで決まる。今の姿勢から、曲がりとその向きを写しておく。
func learn() -> void:
    for arm in 2:
        var row: Array[Transform3D] = []
        for part: Node3D in _soft[arm]:
            row.append(part.transform)
        _tables[arm].append([_bend(arm), row])


func sort() -> void:
    for arm in 2:
        _tables[arm].sort_custom(func(p: Array, q: Array) -> bool: return p[0] < q[0])
        var thin: Array = []
        for one: Array in _tables[arm]:
            if thin.is_empty() or one[0] - thin[-1][0] > 0.4:
                thin.append(one)
        _tables[arm] = thin


func _length(i: int, bend: float) -> float:
    var l := _bones[i]
    return sqrt(l.x * l.x + l.y * l.y + 2.0 * l.x * l.y * cos(deg_to_rad(bend)))


func _bend(i: int) -> float:
    var b: Node3D = _joint[i][1]
    var c: Node3D = _joint[i][2]
    return rad_to_deg(b.position.angle_to(b.transform.basis * c.position))


## 今の姿勢の、床に着く点の並び(床からの高さが y)。
func _points(i: int) -> PackedVector3Array:
    var out := PackedVector3Array()
    var flip := Vector3(1.0 if i % 2 == 0 else -1.0, 1.0, 1.0)
    var floor_y := _model.global_position.y
    var at := (_joint[i][2] as Node3D).global_transform
    for p: Vector3 in (FIST if i < 2 else SOLE):
        out.append(at * (p * flip))
    if i >= 2:
        at = (_toe[i] as Node3D).global_transform
        for p: Vector3 in TOES:
            out.append(at * (p * flip))
    for k in out.size():
        out[k].y -= floor_y
    return out


static func _lowest(points: PackedVector3Array) -> float:
    var low := INF
    for p in points:
        low = minf(low, p.y)
    return low


## 今の姿勢で、4本のうちどれが床に着いているか。
func touching() -> Array:
    var out := []
    for i in 4:
        out.append(1.0 if _lowest(_points(i)) < TOUCH else 0.0)
    return out


## 見えている姿勢を控えた時に呼ぶ。直した分は姿勢に入ったので、ここから数え直す。
func rebase() -> void:
    for i in 4:
        _from[i] = 1.0 if _held[i] else 0.0
        _clear(i)
        _lift[i] = 0.0
        _step[i] = -1.0
    _sink = 0.0


func _clear(i: int) -> void:
    _shift[i] = Vector3.ZERO
    _turn[i] = 0.0
    _shift_speed[i] = Vector3.ZERO
    _turn_speed[i] = 0.0


static func _drift(shift: Vector3, turn: float) -> float:
    return shift.length() + absf(turn) * 0.6


## 混ぜ終えた姿勢を直す。share は動作の中で着いている割合、link はつなぎの進み、grip が偽なら留めない(制動で滑る間など)。
func apply(share: Array, link: float, grip: bool, walking: bool, dt: float) -> void:
    var raw: Array = []
    var fixes: Array[Transform3D] = []
    for i in 4:
        raw.append(_points(i))
        fixes.append(Transform3D.IDENTITY)
    if grip:
        _choose_step(DRIFT_WALK if walking else DRIFT)
    for i in 4:
        fixes[i] = _hold(i, raw[i], lerpf(_from[i], share[i], clampf(link, 0.0, 1.0)), grip, dt)
    var goals: Array[Transform3D] = []
    for i in 4:
        goals.append(fixes[i] * (_joint[i][2] as Node3D).global_transform)
    _lower(goals, dt)
    for i in 4:
        var node: Node3D = _joint[i][2]
        if not goals[i].is_equal_approx(node.global_transform):
            var short := _solve(i, goals[i])
            # 届かなかった分は、ずれとして持ち越し、早めに踏み直す
            _shift[i] += Vector3(short.x, 0.0, short.z)
            _late[i] = short.length() > 0.02
        _last[i] = _points(i)
    for arm in 2:
        _dress(arm)


## 着いている手足のうち、ずれがいちばん大きい1本を持ち上げる。左右の手どうし、足どうしは同時に上げない。
func _choose_step(limit: float) -> void:
    var air := 0
    for i in 4:
        if not _held[i]:
            air += 1
    if air > 1:
        return
    var best := -1
    var most := 0.0
    for i in 4:
        var other := i + 1 if i % 2 == 0 else i - 1
        var drift := _drift(_shift[i], _turn[i])
        if _held[i] and _held[other] and drift > (limit * 0.5 if _late[i] else limit) and drift > most:
            best = i
            most = drift
    if best < 0:
        return
    _held[best] = false
    _late[best] = false
    _step[best] = 0.0
    _step_time[best] = STEP_TIME + 0.12 * minf(1.0, most)
    _step_shift[best] = _shift[best]
    _step_turn[best] = _turn[best]


## 1本の直し方を決める。返すのは、混ぜ終えた姿勢の手足に掛ける動き。
func _hold(i: int, raw: PackedVector3Array, share: float, grip: bool, dt: float) -> Transform3D:
    var low := _lowest(raw)
    var middle := Vector3.ZERO
    for p in raw:
        middle += p / raw.size()
    var stepping: bool = _step[i] >= 0.0
    var down := share > 0.95 or low < (LEAVE if _held[i] else LAND)
    if stepping:
        _step[i] += dt / _step_time[i]
        var u := clampf(_step[i], 0.0, 1.0)
        var left := 1.0 - smoothstep(0.08, 0.96, u)
        _shift[i] = _step_shift[i] * left
        _turn[i] = _step_turn[i] * left
        var high := (STEP_HIGH + 0.10 * minf(1.0, _step_shift[i].length())) * sin(PI * u)
        _lift[i] = maxf(high, 0.0) - (low if down else 0.0)
        if u < 1.0:
            return _fix(i, middle)
        _step[i] = -1.0
        _clear(i)
    if down and grip:
        _lift[i] = move_toward(_lift[i], -low, dt * LIFT_RATE)
        # 降りてきた最後のコマも、床に触れていたら止める
        if _last[i].size() == raw.size() and (_held[i] or _lowest(_last[i]) < LAND):
            _cancel(i, raw, middle)
        _held[i] = true
        _shift_speed[i] = Vector3.ZERO
        _turn_speed[i] = 0.0
        return _fix(i, middle)
    # 宙にある間、または滑らせてよい間
    _held[i] = down
    _lift[i] = move_toward(_lift[i], maxf(0.0, -low), dt * LIFT_RATE)
    _shift_speed[i] += (-_shift[i] * RETURN * RETURN - _shift_speed[i] * 2.0 * RETURN) * dt
    _shift[i] += _shift_speed[i] * dt
    _turn_speed[i] += (-_turn[i] * RETURN * RETURN - _turn_speed[i] * 2.0 * RETURN) * dt
    _turn[i] += _turn_speed[i] * dt
    return _fix(i, middle)


func _fix(i: int, middle: Vector3) -> Transform3D:
    var pivot := middle
    pivot.y = 0.0
    var turned := Basis(Vector3.UP, _turn[i])
    return Transform3D(turned, pivot - turned * pivot + _shift[i] + Vector3.UP * _lift[i])


## 前のコマと今のコマの両方で床に着いている点が動かないように、ずれを足す。かかとから転がる動きは止めない。
func _cancel(i: int, raw: PackedVector3Array, middle: Vector3) -> void:
    var fix := _fix(i, middle)
    var was: PackedVector3Array = _last[i]
    var from := PackedVector3Array()
    var to := PackedVector3Array()
    var low_a := _lowest(was) + 0.012
    var low_b := _lowest(raw) + 0.012
    for k in raw.size():
        if was[k].y < low_a and raw[k].y < low_b:
            var now := fix * raw[k]
            from.append(Vector3(now.x, 0.0, now.z))
            to.append(Vector3(was[k].x, 0.0, was[k].z))
    if from.is_empty():
        return
    var a := Vector3.ZERO
    var b := Vector3.ZERO
    for k in from.size():
        a += from[k] / from.size()
        b += to[k] / from.size()
    if (b - a).length() > JUMP:
        _clear(i)
        return
    # 着いているのが角の1点でも向きが回らないよう、回りは全部の点で比べる
    var mid := Vector3.ZERO
    for p in was:
        mid += p / was.size()
    var hub := fix * middle
    var cross := 0.0
    var dot := 0.0
    for k in raw.size():
        var p := fix * raw[k] - hub
        var q := was[k] - mid
        cross += p.z * q.x - p.x * q.z
        dot += p.x * q.x + p.z * q.z
    var turn := atan2(cross, dot) if dot > 0.001 else 0.0
    var center := fix * middle
    center.y = 0.0
    var moved := b + (center - a).rotated(Vector3.UP, turn)
    _shift[i] += moved - center
    _turn[i] += turn


## 着いた手足に届かない時は、腰を下げる。近すぎて曲がりきる時は、少し上げる。
func _lower(goals: Array[Transform3D], dt: float) -> void:
    var need := 0.0
    var rise := 0.0
    for i in 4:
        if not _held[i]:
            continue
        var root := (_joint[i][0] as Node3D).global_position
        var way := goals[i].origin - root
        var far: float = _reach[i].y
        var flat := Vector2(way.x, way.z).length()
        var near: float = _reach[i].x
        if way.length() > far and way.y < 0.0:
            need = maxf(need, -way.y - sqrt(maxf(0.04, far * far - flat * flat)))
        elif way.length() < near and way.y < 0.0:
            rise = maxf(rise, sqrt(maxf(0.0, near * near - flat * flat)) + way.y)
    if need <= 0.0:
        need = -minf(rise, RISE)
    _sink += (minf(need, SINK) - _sink) * (1.0 - exp(-dt * (16.0 if absf(need) > absf(_sink) else 5.0)))
    if absf(_sink) > 0.0005:
        _hips.position.y -= _sink


## 付け根と曲がる所の2か所を回して、手足の先を goal に置く。届かない時は、いちばん近い所に置いて残りを返す。
func _solve(i: int, goal: Transform3D) -> Vector3:
    var upper: Node3D = _joint[i][0]
    var lower: Node3D = _joint[i][1]
    var tip: Node3D = _joint[i][2]
    var a := upper.global_position
    var b := lower.global_position
    var c := tip.global_position
    var way := goal.origin - a
    var far := clampf(way.length(), _reach[i].x, _reach[i].y)
    var aim := a + way.normalized() * far
    var l := _bones[i]
    var bend := acos(clampf((far * far - l.x * l.x - l.y * l.y) / (2.0 * l.x * l.y), -1.0, 1.0))
    var axis := (lower.global_basis * _hinge[i]).normalized()
    var fold := Basis(axis, bend - (b - a).signed_angle_to(c - b, axis))
    var end := b + fold * (c - b)
    var swing := Basis(Quaternion((end - a).normalized(), (aim - a).normalized()))
    var upper_basis := (swing * upper.global_basis).orthonormalized()
    var lower_basis := (swing * fold * lower.global_basis).orthonormalized()
    upper.basis = (upper.get_parent() as Node3D).global_basis.inverse() * upper_basis
    lower.basis = upper_basis.inverse() * lower_basis
    tip.basis = lower_basis.inverse() * goal.basis.orthonormalized()
    return aim - goal.origin


## 油圧とホースを、ひじの曲がりに合わせる。
func _dress(arm: int) -> void:
    var table: Array = _tables[arm]
    if table.size() < 2:
        return
    var bend := clampf(_bend(arm), table[0][0], table[-1][0])
    var lo := 0
    var hi := table.size() - 1
    while hi - lo > 1:
        var half := (lo + hi) >> 1
        if table[half][0] <= bend:
            lo = half
        else:
            hi = half
    var u: float = (bend - table[lo][0]) / (table[hi][0] - table[lo][0])
    var soft: Array = _soft[arm]
    for k in soft.size():
        (soft[k] as Node3D).transform = (table[lo][1][k] as Transform3D).interpolate_with(table[hi][1][k], u)
