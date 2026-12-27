extends RefCounted
## アストラ機の背部（B15）専用の動き。ほかの背部には何もしない。
##
## 左右の推進器は、上の節と横の太軸を結ぶほぼ縦の軸で後ろへ回る。盾や腕が近づいたときだけ、
## 触れない角度まで逃げる。姿勢の計算がすべて終わった後に置き直し、骨には書き込まない。
const SET := "AST"
## 背部の座から見た値（m、右側。左はXを反転）。
const HINGE := Vector3(0.2058, 0.1019, -0.0444)
const HINGE_TOP := Vector3(0.1886, 0.1999, -0.0444)
const NOZZLE := Vector3(0.4116, 0.0200, 0.0860)
const BALLS := [[Vector3(0.3675, 0.1093, 0.0512), 0.135], [Vector3(0.4136, 0.0159, 0.0874), 0.112],
    [Vector3(0.250, 0.300, 0.020), 0.030], [Vector3(0.265, 0.450, 0.080), 0.020]]
## 槍（LNC）の太いところ。右手から見た位置と太さ。
const LANCE := [[Vector3(0.081, -0.049, -0.24), 0.180], [Vector3(0.081, -0.049, -0.45), 0.115],
    [Vector3(0.081, -0.049, -0.70), 0.105], [Vector3(0.081, -0.049, 0.16), 0.035]]
const LIMIT_DEG := 90.0
const STEP_DEG := 7.0
const ARM_RADIUS := 0.055
const GAP := 0.012

var rig: Node3D
var equipment: RefCounted
var rear: Node3D
var pods: Dictionary = {}
var emitters: Array[Node3D] = []
var held: Array = []
var _arm: Array[Vector3] = []
var turn := {"L": 0.0, "R": 0.0}


func setup(target: Node3D, handler: RefCounted, pieces: Array) -> bool:
    rig = target
    equipment = handler
    rear = rig.get_node_or_null("Waist/Torso/Chest/BOOSTER_" + SET) as Node3D
    if rear == null or pieces.is_empty():
        rear = null
        return false
    for side in ["L", "R"]:
        var pod := Node3D.new()
        pod.name = SET + "_Pod_" + side
        pod.position = HINGE * _mirror(side)
        rear.add_child(pod)
        pods[side] = pod
        var nozzle := Node3D.new()
        nozzle.name = SET + "_Nozzle_" + side
        nozzle.position = (NOZZLE - HINGE) * _mirror(side)
        pod.add_child(nozzle)
        emitters.append(nozzle)
    for piece: MeshInstance3D in pieces:
        # booster__Chest__Pod_L_Armor のように、軸の名前で始まる。部品の座標は背部の座のまま。
        for side: String in pods:
            if ("__Pod_%s_" % side) in String(piece.get_meta("sera_paint_region_id", piece.name)) \
                    or ("__Pod_%s_" % side) in String(piece.name):
                piece.reparent(pods[side], false)
                piece.transform = Transform3D(Basis.IDENTITY, -(HINGE * _mirror(side)))
    return true


static func _mirror(side: String) -> Vector3:
    return Vector3(-1.0 if side == "L" else 1.0, 1.0, 1.0)


func worn() -> bool:
    return rear != null and is_instance_valid(rear) and String(equipment.call("current_for", "booster")) == SET


## delta が 0 のとき（展示など）は、その姿勢に必要な角度へすぐに置く。
func present(delta: float = 0.0) -> void:
    if not worn() or not rear.is_inside_tree():
        return
    var disc: Dictionary = equipment.split_joints.shield_disc()
    for side: String in ["L", "R"]:
        var goal := _needed(side, disc if side == "L" else {})
        if delta <= 0.0:
            turn[side] = goal
        else:
            turn[side] = lerpf(turn[side], goal, 1.0 - exp(-delta / (0.022 if goal > turn[side] else 0.14)))
            # 目標へ移る途中の角度で触れるなら、触れない所まで目標へ進める。
            var from: float = turn[side]
            for i in 5:
                turn[side] = lerpf(from, goal, i * 0.25)
                if _room(side, turn[side], _arm, disc if side == "L" else {}) >= 0.0:
                    break
        (pods[side] as Node3D).quaternion = _swing(side, turn[side])


func _swing(side: String, degrees: float) -> Quaternion:
    var axis := ((HINGE_TOP - HINGE) * _mirror(side)).normalized()
    return Quaternion(axis, deg_to_rad(degrees) * (1.0 if side == "L" else -1.0))


## 盾と腕に触れない、いちばん小さい角度。どこでも触れるときは、いちばん離れる角度。
func _needed(side: String, disc: Dictionary) -> float:
    var arm: Array[Vector3] = []
    _arm = arm
    for joint in ["UpperArm_", "Forearm_", "Hand_"]:
        var bone := equipment.split_joints._nodes.get(joint + side) as Node3D
        if bone == null:
            return 0.0
        arm.append(bone.global_position)
    held.clear()
    if side == "R" and String(equipment.call("current_for", "weapon_r")) in preload("res://scripts/sera_hand_equipment_rules.gd").LANCES:
        for thick: Array in LANCE:
            held.append([(equipment.split_joints._nodes["Hand_R"] as Node3D).to_global(thick[0]), thick[1]])
    var before := _room(side, 0.0, arm, disc)
    if before >= 0.0:
        return 0.0
    var best := 0.0
    var most := before
    var angle := STEP_DEG
    while angle <= LIMIT_DEG:
        var room := _room(side, angle, arm, disc)
        if room >= 0.0:
            return angle - STEP_DEG * room / maxf(room - before, 0.0001)
        if room > most:
            most = room
            best = angle
        before = room
        angle += STEP_DEG
    return best


## その角度まで逃げたときの、推進器の太いところ [位置, 半径]。左腕の補助（sera_ast_reach.gd）が使う。
func balls_at(side: String, degrees: float) -> Array:
    var pose := rear.global_transform * Transform3D(Basis(_swing(side, degrees)), HINGE * _mirror(side))
    var out: Array = []
    for ball: Array in BALLS:
        out.append([pose * (((ball[0] as Vector3) - HINGE) * _mirror(side)), float(ball[1])])
    return out


func _room(side: String, degrees: float, arm: Array[Vector3], disc: Dictionary) -> float:
    var pose := rear.global_transform * Transform3D(Basis(_swing(side, degrees)), HINGE * _mirror(side))
    var least := INF
    for ball: Array in BALLS:
        var at := pose * (((ball[0] as Vector3) - HINGE) * _mirror(side))
        for i in 2:
            var near := Geometry3D.get_closest_point_to_segment(at, arm[i], arm[i + 1])
            least = minf(least, at.distance_to(near) - ARM_RADIUS - float(ball[1]) - GAP)
        for thick: Array in held:
            least = minf(least, at.distance_to(thick[0]) - float(thick[1]) - float(ball[1]) - GAP)
        if not disc.is_empty():
            var away: Vector3 = at - disc.center
            var depth := away.dot(disc.out)
            var beside := (away - (disc.out as Vector3) * depth).length()
            var gap := Vector2(maxf(maxf(float(disc.rim_back) - depth, depth - float(disc.front)), 0.0),
                maxf(beside - float(disc.radius), 0.0)).length()
            least = minf(least, gap - float(ball[1]) - GAP)
    return least
