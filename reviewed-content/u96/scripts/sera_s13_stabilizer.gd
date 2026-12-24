extends RefCounted
## セラ13 重装型 R04 の背部（B08）専用の動き。ほかの背部には何もしない。
##
## 部品は背中の座（BOOSTER_S13）の座標で作ってあり、変換なしで閉じた形になる。
## ブースト時に、肩上の立ち板・垂れた長い板（2段）・左右の噴射口を各自の軸で開く。
## 低い姿勢で垂れた板が床へ届く時は、床に触れない角度まで板だけを後ろへ逃がす。
const PARTS := {
    # 軸（左、右はXを反転）、開いた時の角度（度。x は後ろへ、y は外へ）、親
    "Fin": {"at": Vector3(-0.232877, 0.305310, -0.046111), "open": Vector2(14.0, 0.0)},
    "Strap": {"at": Vector3(-0.272099, 0.040566, 0.096067), "open": Vector2(32.0, 0.0)},
    "Strap2": {"at": Vector3(-0.289258, -0.341843, 0.110775), "open": Vector2(18.0, 0.0), "parent": "Strap"},
    "Thruster": {"at": Vector3(-0.240231, 0.003795, -0.080430), "open": Vector2(0.0, 6.0)},
}
const FLOOR_ROOM := 0.02
const LIFT_LIMIT := 110.0
var pieces := {}
var _tips := {}
var _lift := {"L": 0.0, "R": 0.0}
var deployment := 0.0
var target := 0.0


func advance(active: bool, delta: float) -> void:
    target = 1.0 if active else 0.0
    var next := move_toward(deployment, target, maxf(delta, 0.0) / 0.24)
    if not is_equal_approx(next, deployment):
        deployment = next
        set_open(deployment)


func reset() -> void:
    target = 0.0
    deployment = 0.0
    _lift = {"L": 0.0, "R": 0.0}
    set_open(0.0)


func bind(booster_pieces: Array) -> bool:
    pieces.clear()
    for part in booster_pieces:
        if not part is MeshInstance3D:
            continue
        # booster__Chest__Strap2_L_Armor のように、部品名と左右で始まる。
        var label := str(part.get_meta("sera_paint_region_id", "")).get_slice("__", 2)
        var key := label.get_slice("_", 0) + "_" + label.get_slice("_", 1)
        if PARTS.has(label.get_slice("_", 0)):
            if not pieces.has(key):
                pieces[key] = []
            (pieces[key] as Array).append(part)
    for name: String in PARTS:
        for side in ["L", "R"]:
            if not pieces.has(name + "_" + side):
                pieces.clear()
                return false
    _tips = {"L": _low_points("L"), "R": _low_points("R")}
    set_open(0.0)
    return true


## 垂れた板の下端の頂点（背中の座の座標）。
func _low_points(side: String) -> PackedVector3Array:
    var points := PackedVector3Array()
    for part: MeshInstance3D in pieces["Strap2_" + side]:
        for surface in part.mesh.get_surface_count():
            for point: Vector3 in part.mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]:
                if not points.has(point):
                    points.append(point)
    var low := INF
    for point in points:
        low = minf(low, point.y)
    var ends := PackedVector3Array()
    for point in points:
        if point.y < low + 0.12:
            ends.append(point)
    return ends


## 姿勢がすべて決まった後に呼ぶ。前の状態を覚えず、今の姿勢だけから決まる。
func present(rear: Node3D, floor_y: float, grounded: bool) -> void:
    if pieces.is_empty() or rear == null or not rear.is_inside_tree():
        return
    var frame := rear.global_transform
    for side in ["L", "R"]:
        var lift := 0.0
        if grounded and _depth(frame, side, 0.0, floor_y) > 0.0:
            lift = LIFT_LIMIT
            for step in 11:
                var tried := LIFT_LIMIT * (step + 1) / 11.0
                if _depth(frame, side, tried, floor_y) <= 0.0:
                    var under := LIFT_LIMIT * step / 11.0
                    for halve in 6:
                        var middle := (under + tried) * 0.5
                        if _depth(frame, side, middle, floor_y) > 0.0:
                            under = middle
                        else:
                            tried = middle
                    lift = tried
                    break
        if not is_equal_approx(lift, float(_lift[side])):
            _lift[side] = lift
            set_open(deployment)


func _depth(frame: Transform3D, side: String, lift: float, floor_y: float) -> float:
    var pose := frame * _swing("Strap2", side, clampf(deployment, 0.0, 1.0), lift)
    var low := INF
    for point: Vector3 in _tips[side]:
        low = minf(low, (pose * point).y)
    return floor_y + FLOOR_ROOM - low


func set_open(weight: float) -> void:
    var amount := clampf(weight, 0.0, 1.0)
    for side in ["L", "R"]:
        for name: String in PARTS:
            var pose := _swing(name, side, amount, float(_lift[side]))
            for part: MeshInstance3D in pieces.get(name + "_" + side, []):
                if is_instance_valid(part):
                    part.transform = pose


static func _swing(name: String, side: String, amount: float, lift := 0.0) -> Transform3D:
    var spec: Dictionary = PARTS[name]
    var out := 1.0 if side == "L" else -1.0
    var at: Vector3 = spec["at"] * Vector3(out, 1.0, 1.0)
    var open: Vector2 = spec["open"] * amount
    if name == "Strap":
        open.x += lift
    var turn := Basis(Vector3.UP, deg_to_rad(-open.y * out)) * Basis(Vector3.RIGHT, deg_to_rad(-open.x))
    var pose := Transform3D(turn, at - turn * at)
    return _swing(spec["parent"], side, amount, lift) * pose if spec.has("parent") else pose
