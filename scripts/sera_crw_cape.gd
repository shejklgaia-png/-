extends RefCounted
## 黒い羽マントの機体の背部。羽を片側5つの扇に分け、扇ごとに開閉と後ろへの逃げを計算する。
##
## 待機では閉じ気味に垂らし、走ると後ろへ流し、加速でさらに絞る。攻撃では一度ふわりと開く。
## 脚が後ろへ来た時と、ひじが引かれた時は、当たる扇だけを後ろへ逃がす。骨には書き込まない。
const SET := "CRW"
const ARM := Vector3(0.09, 0.155, 0.17)
const FANS: Array[Vector3] = [Vector3(0.315, -0.024, 0.07), Vector3(0.245, 0.006, 0.06), Vector3(0.166, 0.022, 0.046), Vector3(0.084, 0.014, 0.032), Vector3(0.006, -0.016, 0.02)]
const TAIL := Vector3(0.0, 0.10, 0.11)
## 原画の姿での扇の開き(度、外から内)と、一番長い羽の長さ(m)
const OPEN: Array[float] = [58.0, 40.0, 27.4, 18.0, 7.0]
const LONG: Array[float] = [0.52, 0.86, 1.17, 1.47, 1.30]
const LEAN := 4.5
const ARC := 3.2 # 外の扇ほど後ろへ反る(度)
## [閉じる割合, 後ろへ流す角度] 立つ、走る、加速、攻撃
const REST := [0.42, -2.0]
const RUN := [0.34, 1.0]
const BOOST := [0.50, 21.0]
const STRIKE := [-0.06, 3.0]
const STIFF := 95.0
const DAMP := 12.5
# ほかの胴に付けた時に、背中へ寄せる量(m)
const SEAT_ON := {"RAI": -0.012, "TAR": -0.039, "AST": -0.021, "RBC": -0.012, "SPK": -0.015, "RBH": -0.005, "LNX": -0.045, "FLR": -0.055}
const CLEAR := 0.030 # 脚の芯から羽までの余白


var rig: Node3D
var equipment: RefCounted
var rear: Node3D
var axes: Dictionary = {}
var state := {}
var clock := 0.0
var mode := "rest"
var _chest: Node3D
var _waist: Node3D


func setup(target: Node3D, handler: RefCounted, pieces: Array) -> bool:
    rig = target
    equipment = handler
    rear = rig.get_node_or_null("Waist/Torso/Chest/BOOSTER_" + SET) as Node3D
    _chest = rig.get_node_or_null("Waist/Torso/Chest") as Node3D
    _waist = rig.get_node_or_null("Waist") as Node3D
    if rear == null or pieces.is_empty():
        rear = null
        return false
    for side in ["L", "R"]:
        var turn := Vector3(-1.0 if side == "L" else 1.0, 1.0, 1.0)
        axes["WingArm_" + side] = _axis("WingArm_" + side, ARM * turn, rear)
        for i in FANS.size():
            axes["Fan%d_%s" % [i, side]] = _axis("Fan%d_%s" % [i, side], FANS[i] * turn, axes["WingArm_" + side])
            state["Fan%d_%s" % [i, side]] = [REST[0], 0.0, REST[1], 0.0]
    axes["Tail"] = _axis("Tail", TAIL, rear)
    state["Tail"] = [0.0, 0.0, 0.0, 0.0]
    for piece: MeshInstance3D in pieces:
        var label := String(piece.get_meta("sera_paint_region_id", "")).get_slice("__", 2)
        for key: String in axes:
            if label.begins_with(key + "_"):
                piece.reparent(axes[key], false)
        piece.transform = Transform3D.IDENTITY
    present()
    return true


func _axis(name: String, at: Vector3, parent: Node3D) -> Node3D:
    var axis := Node3D.new()
    axis.name = SET + "_" + name
    axis.position = at
    parent.add_child(axis)
    return axis


func worn() -> bool:
    return rear != null and is_instance_valid(rear) and String(equipment.call("current_for", "booster")) == SET


## kind: rest / run / boost / strike / air
func advance(delta: float, kind: String) -> void:
    if not worn() or delta <= 0.0:
        return
    mode = kind
    clock += delta
    var goal: Array = {"rest": REST, "run": RUN, "boost": BOOST, "strike": STRIKE, "air": [-0.15, 16.0]}.get(kind, REST)
    var wave := {"rest": 0.8, "run": 3.2, "boost": 2.4, "strike": 1.6, "air": 2.6}.get(kind, 1.0) as float
    var pace := {"rest": 1.7, "run": 11.0, "boost": 17.0, "strike": 6.0, "air": 9.0}.get(kind, 2.0) as float
    for side in ["L", "R"]:
        for i in FANS.size():
            var s: Array = state["Fan%d_%s" % [i, side]]
            var lag := 0.55 * i + (0.4 if side == "L" else 0.0)
            var steps := maxi(1, ceili(delta / 0.0085))
            var dt := delta / steps
            for n in steps:
                s[1] += ((goal[0] + 0.012 * wave * sin(clock * pace * 0.7 - lag) - s[0]) * STIFF * (1.0 - 0.09 * i) - s[1] * DAMP) * dt
                s[0] += s[1] * dt
                s[3] += ((goal[1] + wave * sin(clock * pace - lag) - s[2]) * STIFF * (1.0 - 0.09 * i) - s[3] * DAMP) * dt
                s[2] += s[3] * dt
    var t: Array = state["Tail"]
    t[2] = lerpf(t[2], goal[1] * 0.8, 1.0 - exp(-delta * 8.0))


func present() -> void:
    if not worn() or not rear.is_inside_tree():
        return
    var shown := not bool(equipment.get("grounding_enabled"))
    rear.transform = Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, SEAT_ON.get(String(equipment.call("current_for", "torso")), 0.0)))
    var solid: Array[Vector3] = _solids()
    for side in ["L", "R"]:
        var turn := -1.0 if side == "L" else 1.0
        var hold: Node3D = axes["WingArm_" + side]
        hold.quaternion = Quaternion(Vector3.UP, -turn * _yield_to_arm(side, turn))
        for i in FANS.size():
            var s: Array = state["Fan%d_%s" % [i, side]]
            var fold: float = 0.0 if shown else s[0]
            var back: float = 0.0 if shown else s[2] + ARC * float(4 - i)
            var axis: Node3D = axes["Fan%d_%s" % [i, side]]
            var close := deg_to_rad(-fold * OPEN[i] * turn)
            var roll := Quaternion(Vector3.BACK, close)
            back = maxf(back, _clear(hold, axis, roll, i, turn, fold, solid))
            axis.quaternion = roll * Quaternion(_across(i, turn), deg_to_rad(-back))
    var tail: Node3D = axes["Tail"]
    tail.global_transform = _waist.global_transform * Transform3D(Basis(Vector3.RIGHT, deg_to_rad(-(0.0 if shown else float(state["Tail"][2])))), TAIL)
    var need := 0.0
    var place := (_waist.global_transform * Transform3D(Basis.IDENTITY, TAIL)).affine_inverse()
    for p in solid:
        var q: Vector3 = place * p
        if q.y < -0.05 and q.length() < 1.08 and absf(q.x) < 0.26:
            need = maxf(need, rad_to_deg(atan2(q.z + CLEAR, -q.y)))
    if need > float(state["Tail"][2]) or shown:
        tail.global_transform = _waist.global_transform * Transform3D(Basis(Vector3.RIGHT, deg_to_rad(-maxf(need, 0.0 if shown else float(state["Tail"][2])))), TAIL)


## 羽の向きに直交する軸。この軸で回すと、羽は面の後ろへ倒れる。
static func _across(i: int, turn: float) -> Vector3:
    var a := deg_to_rad(OPEN[i] * turn)
    return Vector3(cos(a), sin(a), 0.0)


## 羽が避ける点。ひじ、前腕、ひざ、すね、かかと(世界)
func _solids() -> Array[Vector3]:
    var out: Array[Vector3] = []
    for side in ["L", "R"]:
        var turn := -1.0 if side == "L" else 1.0
        for at: Vector3 in [Vector3(0.20, 0.10, 0.07), Vector3(0.24, 0.0, 0.10), Vector3(0.31, -0.10, 0.08), Vector3(0.10, -0.06, 0.11)]:
            out.append(_waist.global_transform * (at * Vector3(turn, 1.0, 1.0)))
        var plate := _waist.get_node_or_null("SPLIT_%s_HipArmor_%s" % [SET, side]) as Node3D
        if plate != null:
            for at: Vector3 in [Vector3(0.084, 0.01, 0.13), Vector3(0.146, -0.10, 0.13), Vector3(0.20, -0.25, 0.09)]:
                out.append(plate.global_transform * (at * Vector3(turn, 1.0, 1.0)))
        var thigh := _waist.get_node_or_null("Thigh_" + side) as Node3D
        if thigh != null:
            var shin := thigh.get_node_or_null("LowerLeg_" + side) as Node3D
            out.append(thigh.global_transform * Vector3(0.02 * turn, -0.12, 0.12))
            out.append(thigh.global_transform * Vector3(0.10 * turn, -0.22, 0.08))
            out.append(thigh.global_transform * Vector3(0.0, -0.34, 0.12))
            if shin != null:
                out.append(shin.global_transform * Vector3(0.0, 0.0, 0.08))
                out.append(shin.global_transform * Vector3(0.0, -0.15, 0.12))
                out.append(shin.global_transform * Vector3(0.0, -0.33, 0.10))
                var foot := shin.get_node_or_null("Foot_" + side) as Node3D
                if foot != null:
                    out.append(foot.global_transform * Vector3(0.0, -0.05, 0.16))
                    out.append(foot.global_transform * Vector3(0.0, -0.17, 0.20))
                    for wide: float in [-0.10, 0.10]:
                        out.append(foot.global_transform * Vector3(wide, -0.10, 0.19))
                        out.append(foot.global_transform * Vector3(wide, -0.21, 0.08))
                        out.append(foot.global_transform * Vector3(wide, -0.21, -0.18))
                    for out_z in [-0.30, -0.18, -0.05, 0.08]:
                        out.append(foot.global_transform * Vector3(0.0, -0.22, out_z))
                    for out_x in [-0.11, 0.11]:
                        out.append(shin.global_transform * Vector3(out_x, -0.44, 0.16))
                    out.append(foot.global_transform * Vector3(0.0, 0.16, 0.14))
        var upper := _chest.get_node_or_null("Shoulder_%s/UpperArm_%s" % [side, side]) as Node3D
        if upper != null:
            var fore := upper.get_node_or_null("Forearm_" + side) as Node3D
            out.append(upper.global_transform * Vector3(0.16 * turn, 0.0, 0.08))
            if fore != null:
                out.append(fore.global_transform * Vector3(0.0, 0.0, 0.07))
                out.append(fore.global_transform * Vector3(0.12 * turn, 0.0, 0.10))
                out.append(fore.global_transform * Vector3(0.24 * turn, 0.0, 0.07))
                out.append(fore.global_transform * Vector3(0.02 * turn, 0.14, 0.07))
                out.append(fore.global_transform * Vector3(0.18 * turn, 0.10, 0.07))
                out.append(fore.global_transform * Vector3(0.40 * turn, 0.02, 0.04))
                out.append(fore.global_transform * Vector3(0.44 * turn, -0.05, 0.0))
    return out


## ひじや前腕が翼の腕の高さで後ろへ来たら、翼の腕ごと外側を後ろへ引く(ラジアン)
func _yield_to_arm(side: String, turn: float) -> float:
    var fore := _chest.get_node_or_null("Shoulder_%s/UpperArm_%s/Forearm_%s" % [side, side, side]) as Node3D
    if fore == null:
        return 0.0
    var place := (rear.global_transform * Transform3D(Basis.IDENTITY, ARM * Vector3(turn, 1.0, 1.0))).affine_inverse()
    var need := 0.0
    for at: Vector3 in [Vector3(-0.12, 0.0, 0.07), Vector3(0.0, 0.0, 0.10), Vector3(0.02, 0.15, 0.06), Vector3(0.13, 0.12, 0.08), Vector3(0.13, 0.0, 0.11), Vector3(0.26, 0.0, 0.08), Vector3(0.36, 0.0, 0.06), Vector3(0.46, 0.0, 0.03)]:
        var q: Vector3 = place * (fore.global_transform * (at * Vector3(turn, 1.0, 1.0)))
        var out := q.x * turn
        var share := smoothstep(0.02, 0.14, out) * (1.0 - smoothstep(0.16, 0.34, q.y)) * smoothstep(-0.62, -0.40, q.y) * (1.0 - smoothstep(0.55, 0.75, out))
        need = maxf(need, atan2(q.z + 0.03, maxf(out, 0.12)) * share)
    return minf(need, 1.1)


## 扇の面より後ろへ出た点から、逃げる角度を求める(度)
func _clear(hold: Node3D, axis: Node3D, roll: Quaternion, i: int, turn: float, fold: float, solid: Array[Vector3]) -> float:
    var a := deg_to_rad(OPEN[i] * turn)
    var along := roll * Vector3(sin(a), -cos(a), 0.0)
    var side := roll * Vector3(cos(a), sin(a), 0.0)
    var base := (hold.global_transform * Transform3D(Basis.IDENTITY, axis.position)).affine_inverse()
    var need := -90.0
    for p in solid:
        var q: Vector3 = base * p
        var far := q.dot(along)
        if far < 0.10 or far > LONG[i] + 0.06:
            continue
        var wide := absf(q.dot(side))
        var room := 0.13 + far * 0.13 + 0.20 * smoothstep(0.80, 1.02, far)
        var near := 1.0 - smoothstep(room, room + 0.14, wide)
        if near <= 0.0:
            continue
        var want := rad_to_deg(atan2(q.z + CLEAR + 0.05 - 0.03 * LONG[i] * pow(minf(far / LONG[i], 1.0), 2.2), far)) - LEAN
        need = maxf(need, lerpf(-20.0, want, near))
    return need if need < 60.0 else 60.0 + 45.0 * tanh((need - 60.0) / 45.0)
