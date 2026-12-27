extends RefCounted
## 黒鋼機の背部（B14）専用の動き。ほかの背部には何もしない。
##
## 背部は胸ではなく腰に追従し、腰がどう傾いても水平を保つ（向きは腰に合わせる）。
## 待機・ガード・NEXUSでは左右の翼台を下へ垂らし、動き出すと起こす。
## 肘が後ろへ来たときと走行中は、左右の翼台を内側へ寄せて腕との重なりを避ける。
## この背部を付けて走る間だけ、腕を振らずに構えを保つ（両手持ちの大剣と武器腕は元の動き）。
##
## 姿勢の計算がすべて終わった後に present() で置き直す。骨には書き込まない。
const Rabbit = preload("res://scripts/sera_rabbit_sets.gd")
const SET := "KRG"
const HandRules = preload("res://scripts/sera_hand_equipment_rules.gd")
## 腰（Waist）から見た背部の軸と、背部から見た翼台・翼の軸（m、右側。左はXを反転）。
const MOUNT := Vector3(0.0, 0.14517, 0.09734)
const PIVOTS := {
    "Binder_": Vector3(0.07, -0.01, 0.0),
    "WingU_": Vector3(0.322, 0.07, 0.196),
    "WingD_": Vector3(0.322, 0.054, 0.196),
}
const NOZZLE := Vector3(0.198, -0.028, 0.385)
const HANG_DEG := 70.0
const HANG_BLADE_DEG := 8.0
const RUN_YAW_DEG := 26.0
const FOLD_YAW_DEG := 40.0
## 両手のハンマーは右の腰から肩の横で運ぶ。大きな頭が当たらないよう、右の翼台を背中の側へ畳んでおく。
const HAMMER_YAW_DEG := 60.0
## 肘が腰からこの距離だけ後ろへ来ると、翼台が内側へ寄り始める（m）。
const FOLD_START := 0.212
const FOLD_RANGE := 0.09
## 宙返りや転倒では水平に保たず、腰と一緒に回す（腰の傾き、ラジアン）。
const LEVEL_FULL := 1.1
const LEVEL_END := 2.2
const SWAY_DEG := 1.5
## 走行中の腕。胸の傾きを除いた向きで [上腕, 肘の角度, 手]。前・右・後・左の順。
const HELD := {
    "SW": [
        # front
        {"L": [Quaternion(-0.222211, -0.058231, 0.552031, 0.801557), 112.176, Quaternion(0.086161, -0.000000, 0.178982, 0.980072)],
         "R": [Quaternion(0.098087, -0.011538, -0.474075, 0.874928), 15.145, Quaternion(0.119338, -0.138007, 0.013938, 0.983117)]},
        # right
        {"L": [Quaternion(-0.236071, -0.203398, 0.348641, 0.883939), 95.860, Quaternion(0.230260, 0.008385, 0.102940, 0.967633)],
         "R": [Quaternion(0.245915, 0.064220, -0.414349, 0.873909), 15.000, Quaternion(-0.021247, -0.227235, 0.190607, 0.954768)]},
        # back
        {"L": [Quaternion(-0.297814, 0.012507, 0.537554, 0.788788), 115.000, Quaternion(0.039729, 0.000000, 0.174392, 0.983875)],
         "R": [Quaternion(0.210988, 0.007832, -0.409275, 0.887647), 15.000, Quaternion(-0.008943, -0.202754, 0.080203, 0.975899)]},
        # left
        {"L": [Quaternion(-0.048038, -0.276420, 0.443715, 0.851118), 72.056, Quaternion(0.179908, 0.000004, 0.225821, 0.957412)],
         "R": [Quaternion(0.234714, -0.024863, -0.413549, 0.879357), 15.000, Quaternion(0.040293, -0.189594, -0.022642, 0.980774)]},
    ],
    "K": [
        # front
        {"L": [Quaternion(-0.073508, 0.150932, 0.431322, 0.886441), 97.797, Quaternion(0.000000, 0.000000, 0.000000, 1.000000)],
         "R": [Quaternion(-0.174378, 0.381781, -0.327150, 0.846646), 72.724, Quaternion(0.125780, -0.000000, 0.043050, 0.991124)]},
        # right
        {"L": [Quaternion(-0.018898, -0.140611, 0.406594, 0.902526), 68.992, Quaternion(0.000000, 0.000000, 0.000000, 1.000000)],
         "R": [Quaternion(-0.158247, 0.295792, -0.311704, 0.888992), 75.340, Quaternion(0.131451, 0.000002, 0.002263, 0.991320)]},
        # back
        {"L": [Quaternion(-0.097368, 0.208698, 0.452738, 0.861390), 107.663, Quaternion(0.000000, 0.000000, 0.000000, 1.000000)],
         "R": [Quaternion(-0.069317, 0.279543, -0.353776, 0.889884), 75.367, Quaternion(0.113341, -0.000358, -0.037672, 0.992842)]},
        # left
        {"L": [Quaternion(0.024673, -0.045466, 0.451184, 0.890931), 72.468, Quaternion(0.000000, 0.000000, 0.000000, 1.000000)],
         "R": [Quaternion(-0.270738, 0.271999, -0.479863, 0.788955), 86.841, Quaternion(0.009877, -0.000211, 0.067158, 0.997693)]},
    ],
}

var rig: Node3D
var equipment: RefCounted
var rear: Node3D
var axes: Dictionary = {}
var emitters: Array[Node3D] = []
var hang := 1.0
var running := 0.0
var fold := {"L": 0.0, "R": 0.0}
var _waist: Node3D


func setup(target: Node3D, handler: RefCounted, pieces: Array) -> bool:
    rig = target
    equipment = handler
    rear = rig.get_node_or_null("Waist/Torso/Chest/BOOSTER_" + SET) as Node3D
    _waist = rig.get_node_or_null("Waist") as Node3D
    if rear == null or _waist == null or pieces.is_empty():
        rear = null
        return false
    for side in ["L", "R"]:
        for key: String in ["Binder_", "WingU_", "WingD_"]:
            var axis := Node3D.new()
            axis.name = SET + "_" + key + side
            axis.position = PIVOTS[key] * _mirror(side)
            (rear if key == "Binder_" else axes["Binder_" + side] as Node3D).add_child(axis)
            axes[key + side] = axis
        var nozzle := Node3D.new()
        nozzle.name = SET + "_Nozzle_" + side
        nozzle.position = NOZZLE * _mirror(side)
        (axes["Binder_" + side] as Node3D).add_child(nozzle)
        emitters.append(nozzle)
    for piece: MeshInstance3D in pieces:
        # booster__Chest__Binder_L_armorMain のように、軸の名前で始まる。
        var label := String(piece.get_meta("sera_paint_region_id", "")).get_slice("__", 2)
        for key: String in axes:
            if label.begins_with(key + "_"):
                piece.reparent(axes[key], false)
        piece.transform = Transform3D.IDENTITY
    present()
    return true


static func _mirror(side: String) -> Vector3:
    return Vector3(-1.0 if side == "L" else 1.0, 1.0, 1.0)


func worn() -> bool:
    return rear != null and is_instance_valid(rear) and String(equipment.call("current_for", "booster")) == SET


## 動きの段階を時間で進める。姿勢の書き込みは present() が行う。
func advance(delta: float, resting: bool, run: bool) -> void:
    if not worn():
        hang = 1.0
        running = 0.0
        return
    hang = move_toward(hang, 1.0 if resting else 0.0, delta / 0.28)
    running = move_toward(running, 1.0 if run else 0.0, delta / 0.20)
    for side in ["L", "R"]:
        var goal := _elbow_fold(side)
        fold[side] = lerpf(fold[side], goal, 1.0 - exp(-maxf(delta, 0.0) / (0.022 if goal > fold[side] else 0.12)))


## 肘が腰の後ろへ入った量（0〜1）。
func _elbow_fold(side: String) -> float:
    var elbow := rig.get_node_or_null("Waist/Torso/Chest/Shoulder_%s/UpperArm_%s/Forearm_%s" % [side, side, side]) as Node3D
    if elbow == null:
        return 0.0
    return clampf((_waist.to_local(elbow.global_position).z - FOLD_START) / FOLD_RANGE, 0.0, 1.0)


func present() -> void:
    if not worn() or not rear.is_inside_tree():
        return
    var shown := not bool(equipment.get("grounding_enabled")) # NEXUSなどの展示
    var rest := 1.0 if shown else smoothstep(0.0, 1.0, hang)
    var frame := _waist.global_transform
    var basis := frame.basis.orthonormalized()
    var up := basis.y
    var tilt := up.angle_to(Vector3.UP)
    if tilt > 0.0001 and tilt < LEVEL_END:
        var keep := 1.0 - smoothstep(LEVEL_FULL, LEVEL_END, tilt)
        basis = Basis(up.cross(Vector3.UP).normalized(), tilt * keep) * basis
    rear.global_transform = Transform3D(basis.scaled_local(rear_scale()), frame * mount())
    for side in ["L", "R"]:
        var turn := 1.0 if side == "L" else -1.0
        var bent: float = _elbow_fold(side) if shown else fold[side]
        var yaw := maxf(bent * FOLD_YAW_DEG, RUN_YAW_DEG * smoothstep(0.0, 1.0, running))
        if side == "R" and String(equipment.call("current_for", "weapon_r")) in HandRules.HAMMERS:
            yaw = maxf(yaw, HAMMER_YAW_DEG)
        yaw *= turn
        (axes["Binder_" + side] as Node3D).quaternion = Quaternion(Vector3.UP, deg_to_rad(yaw * (1.0 - rest))) \
            * Quaternion(Vector3.RIGHT, deg_to_rad(HANG_DEG * rest))
        (axes["WingU_" + side] as Node3D).quaternion = Quaternion(Vector3.RIGHT, deg_to_rad(HANG_BLADE_DEG * rest))
        (axes["WingD_" + side] as Node3D).quaternion = Quaternion(Vector3.RIGHT, deg_to_rad(-HANG_BLADE_DEG * rest))


func rear_scale() -> Vector3:
    return rig.global_basis.get_scale()


func mount() -> Vector3:
    var torso := String(equipment.call("current_for", "torso"))
    return MOUNT + (Rabbit.SETS[torso]["krg_pack"] if Rabbit.SETS.has(torso) else Vector3.ZERO)


## 腕を振らない走り。胸のひねりと傾きを打ち消し、武器ごとの構えを進む向きで混ぜる。
func hold_arms(joints: Dictionary, weapon: String, heading: float, phase: float) -> void:
    var weight := smoothstep(0.0, 1.0, running)
    if weight <= 0.0:
        return
    var poses: Array = HELD["K" if HandRules.is_katana(weapon) else "SW"]
    var turn := fposmod(heading / (PI * 0.5), 4.0)
    var from: Dictionary = poses[floori(turn) % 4]
    var to: Dictionary = poses[(floori(turn) + 1) % 4]
    var mix := smoothstep(0.0, 1.0, turn - floorf(turn))
    var chest: Node3D = (joints["Shoulder_L"] as Node3D).get_parent_node_3d()
    var level := (rig.global_basis.orthonormalized().inverse() * chest.global_basis.orthonormalized()).inverse().get_rotation_quaternion()
    var sway := Quaternion(Vector3.RIGHT, deg_to_rad(-SWAY_DEG * sin(phase * TAU * 2.0)))
    for side: String in ["L", "R"]:
        var a: Array = from[side]
        var b: Array = to[side]
        var bend := deg_to_rad(lerpf(a[1], b[1], mix)) * (-1.0 if side == "L" else 1.0)
        _turn(joints["Shoulder_" + side], Quaternion.IDENTITY, weight)
        _turn(joints["UpperArm_" + side], level * sway * (a[0] as Quaternion).slerp(b[0], mix), weight)
        _turn(joints["Forearm_" + side], Quaternion(Vector3.UP, bend), weight)
        _turn(joints["Hand_" + side], (a[2] as Quaternion).slerp(b[2], mix), weight)


static func _turn(joint: Node3D, goal: Quaternion, weight: float) -> void:
    joint.quaternion = joint.quaternion.slerp(goal.normalized(), weight).normalized()
