extends RefCounted
## アストラ機の左腕（A18／L19）専用の補助。ほかの機体には何もしない。
##
## 肩が低く膝が前へ出る機体なので、共通の動きのままでは盾の下へ膝が入る。盾と脚が触れるときだけ、
## 左腕を肩から少し前上げ・外開きにして離す。脚の姿勢が決まった後、割れ関節と背部より前に置く。
const SET := "AST"
## 脚の太いところ。[親の節, 次の節, 途中の割合, 半径 m]
const LEGS := [["Thigh_", "LowerLeg_", 0.62, 0.085], ["Thigh_", "LowerLeg_", 1.0, 0.112],
    ["LowerLeg_", "Foot_", 0.22, 0.092], ["LowerLeg_", "Foot_", 0.48, 0.075]]
const FORWARD := [-9.0, 0.0, 8.0, 17.0, 28.0, 42.0]
## 腕を上げた姿勢では、外へ開くほど盾が頭へ寄る。逆向きも試す。
const ASIDE := [-34.0, -27.0, -20.0, -13.0, -6.0, 0.0, 8.0, 17.0, 27.0, 38.0]
## 頭と胸。[節, 節から見た位置, 半径 m]。
const BODY := [["Head", Vector3(0.0, 0.060, -0.030), 0.115], ["Head", Vector3(0.0, 0.300, -0.020), 0.090],
    ["Head", Vector3(-0.088, 0.120, -0.080), 0.055], ["Head", Vector3(0.088, 0.120, -0.080), 0.055],
    ["Head", Vector3(-0.095, 0.200, -0.045), 0.040], ["Head", Vector3(0.095, 0.200, -0.045), 0.040],
    ["Chest", Vector3(0.0, 0.130, -0.060), 0.130], ["Chest", Vector3(0.0, 0.0, -0.050), 0.105],
    ["Foot_L", Vector3(0.0, -0.020, -0.050), 0.085], ["Foot_L", Vector3(0.0, -0.150, -0.110), 0.060],
    ["Foot_R", Vector3(0.0, -0.020, -0.050), 0.085], ["Foot_R", Vector3(0.0, -0.150, -0.110), 0.060]]
## 左の推進器を吊る腕と軸。背部の座から見た位置。推進器と違い、逃げない。
const HANGER := [[Vector3(-0.190, 0.195, -0.045), 0.035], [Vector3(-0.180, 0.080, -0.045), 0.040],
    [Vector3(-0.250, 0.110, -0.015), 0.055], [Vector3(-0.100, 0.000, -0.055), 0.045]]
const POD_TURNS := [0.0, 18.0, 36.0, 54.0, 72.0, 90.0]
const POD_REACH := 30.0
const GAP := 0.012
const IN_TIME := 0.016
const OUT_TIME := 0.16
## 補助で腕が動く速さの上限（度/秒）。
const MOST_SPEED := 1200.0

var lift := Vector2.ZERO
var goal := Vector2.ZERO
var _points: Array = []
var _pods: Array = []
var _tries: Array[Vector2] = []


func present(equipment: RefCounted, delta: float) -> void:
    var nodes: Dictionary = equipment.split_joints._nodes
    var arm := nodes.get("UpperArm_L") as Node3D
    var chest := nodes.get("Chest") as Node3D
    if arm == null or chest == null or not (String(equipment.call("current_for", "arms")) == SET
            or String(equipment.call("current_for", "legs")) == SET):
        lift = Vector2.ZERO
        return
    var disc: Dictionary = equipment.split_joints.shield_disc()
    if disc.is_empty():
        lift = Vector2.ZERO
        return
    _points.clear()
    for side in ["L", "R"]:
        for thick: Array in LEGS:
            var from := nodes.get(String(thick[0]) + side) as Node3D
            var to := nodes.get(String(thick[1]) + side) as Node3D
            if from == null or to == null:
                return
            _points.append([from.global_position.lerp(to.global_position, float(thick[2])), float(thick[3])])
        # 膝当ての出っぱり。膝が曲がるほど、脚の線から前へ出る。
        var hip := (nodes["Thigh_" + side] as Node3D).global_position
        var knee := (nodes["LowerLeg_" + side] as Node3D).global_position
        var bend := knee - Geometry3D.get_closest_point_to_segment(knee, hip, (nodes["Foot_" + side] as Node3D).global_position)
        if bend.length() > 0.03:
            _points.append([knee + bend.normalized() * 0.055, 0.105])
    for thick: Array in BODY:
        _points.append([(nodes[thick[0]] as Node3D).to_global(thick[1]), float(thick[2])])
    # 左の推進器は自分で後ろへ逃げる。逃げた先（背部の計算と同じ角度）のどれか1つで離れていればよい。
    _pods.clear()
    if equipment.ast_pack.worn():
        for thick: Array in HANGER:
            _points.append([(equipment.ast_pack.rear as Node3D).to_global(thick[0]), float(thick[1])])
        for degrees: float in POD_TURNS:
            _pods.append(equipment.ast_pack.balls_at("L", degrees))
    var pivot := arm.global_position
    var frame := chest.global_basis.orthonormalized()
    goal = _needed(pivot, frame, disc)
    if delta <= 0.0:
        lift = goal
    else:
        var last := lift
        var time := IN_TIME if goal.length() > lift.length() else OUT_TIME
        lift = lift.lerp(goal, 1.0 - exp(-delta / time))
        _keep_clear(pivot, frame, disc)
        lift = last + (lift - last).limit_length(MOST_SPEED * maxf(delta, 1.0 / 120.0))
    if lift.length() > 0.05:
        arm.global_basis = _turn(frame, lift) * arm.global_basis


## 目標へ移る途中の角度で触れるなら、触れない所まで目標へ進める。
func _keep_clear(pivot: Vector3, frame: Basis, disc: Dictionary) -> void:
    var pods := not _pods.is_empty() and _pod_room(pivot, frame, disc, goal) >= 0.0
    var from := lift
    for i in 5:
        lift = from.lerp(goal, i * 0.25)
        if _room(pivot, frame, disc, lift) >= 0.0 and (not pods or _pod_room(pivot, frame, disc, lift) >= 0.0):
            return


## x: 前上げ、y: 外開き（度）。胸から見た向き。
static func _turn(frame: Basis, amount: Vector2) -> Basis:
    return Basis(frame.z, deg_to_rad(-amount.y)) * Basis(frame.x, deg_to_rad(amount.x))


func _needed(pivot: Vector3, frame: Basis, disc: Dictionary) -> Vector2:
    if _tries.is_empty():
        for forward: float in FORWARD:
            for aside: float in ASIDE:
                _tries.append(Vector2(forward, aside))
        _tries.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.length_squared() < b.length_squared())
    # 脚・胸・頭は必ず離す。推進器は小さい動きで済むときだけ離す（大きく動かすと右手の武器へ近づく）。
    var body := _least_turn(pivot, frame, disc, false, INF)
    if _pods.is_empty() or _pod_room(pivot, frame, disc, body) >= 0.0:
        return body
    var both := _least_turn(pivot, frame, disc, true, POD_REACH)
    return both if both.length() >= body.length() else body


func _least_turn(pivot: Vector3, frame: Basis, disc: Dictionary, pods: bool, limit: float) -> Vector2:
    var most := -INF
    var open := Vector2.ZERO
    var best := Vector2.INF
    # 小さい動きから順に試し、最初に離れたものを使う。
    for amount in _tries:
        if amount.length() > limit:
            break
        var room := _room(pivot, frame, disc, amount)
        if pods and room >= 0.0:
            room = minf(room, _pod_room(pivot, frame, disc, amount))
        if room >= 0.0:
            best = amount
            break
        if room > most:
            most = room
            open = amount
    if not best.is_finite():
        return open
    if best == Vector2.ZERO:
        return best
    # 前のコマの逃げ方で足りるなら続け、向きが飛ばないようにする。
    if not pods and goal.length() > 0.5 and goal.length() < best.length() * 1.35 and _room(pivot, frame, disc, goal) >= 0.0:
        best = goal
    var low := 0.0
    var high := 1.0
    for i in 4:
        var half := (low + high) * 0.5
        if _room(pivot, frame, disc, best * half) >= 0.0 and (not pods or _pod_room(pivot, frame, disc, best * half) >= 0.0):
            high = half
        else:
            low = half
    return best * high


func _pod_room(pivot: Vector3, frame: Basis, disc: Dictionary, amount: Vector2) -> float:
    var turn := _turn(frame, amount)
    var center := pivot + turn * ((disc.center as Vector3) - pivot)
    var out := turn * (disc.out as Vector3)
    var widest := -INF
    for pod: Array in _pods:
        var least := INF
        for point: Array in pod:
            least = minf(least, _gap(point, center, out, disc))
        widest = maxf(widest, least)
    return widest


func _room(pivot: Vector3, frame: Basis, disc: Dictionary, amount: Vector2) -> float:
    var turn := _turn(frame, amount)
    var center := pivot + turn * ((disc.center as Vector3) - pivot)
    var out := turn * (disc.out as Vector3)
    var least := INF
    for point: Array in _points:
        least = minf(least, _gap(point, center, out, disc))
        if least < -0.2:
            return least
    return least


static func _gap(point: Array, center: Vector3, out: Vector3, disc: Dictionary) -> float:
    var away: Vector3 = (point[0] as Vector3) - center
    var depth := away.dot(out)
    var beside := (away - out * depth).length()
    return Vector2(maxf(maxf(float(disc.rim_back) - depth, depth - float(disc.front)), 0.0),
        maxf(beside - float(disc.radius), 0.0)).length() - float(point[1]) - GAP
