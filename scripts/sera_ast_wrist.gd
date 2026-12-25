extends RefCounted
## アストラ機の脚（L19）専用の補助。ほかの機体には何もしない。
##
## 膝が前へ高く上がり、横の腰板も長いので、片手の武器を下げて走ると刃が膝や腰板へ入る。触れるときだけ、
## 右の手首をわずかに回して刃先を逃がす。攻撃の間は当たりの線が変わらないように、何もしない。
## 姿勢が一気に変わるガードと被弾でも、追いかけるとかえって脚へ入るので、何もしない。
## 槍（LNC）は専用の構え（sera_lance_motion.gd）で離してあるので、対象にしない。
const SET := "AST"
const GRIP := Vector3(0.080850, -0.049000, 0.0)
## 横の腰板の中ほどの線。腰板から見た位置（左側。右はXを反転）。
const PLATE := [Vector3(-0.020, -0.100, -0.010), Vector3(-0.120, -0.340, -0.010), Vector3(-0.170, -0.560, 0.060), Vector3(-0.255, -0.800, 0.170)]
const SIZES := [10.0, 20.0, 30.0, 40.0, 52.0, 66.0]
const WAYS := 8
const SLABS := 6
const GAP := 0.030
const IN_TIME := 0.022
const OUT_TIME := 0.14
const MOST_SPEED := 900.0
const FLOOR_Y := -0.0335

## 刃先を振る向きと大きさ（度）。刃に垂直な2軸で表す。
var lift := Vector2.ZERO
var goal := Vector2.ZERO
var _bars: Array = []
var _shapes: Dictionary = {}


func present(equipment: RefCounted, calm: bool, one_handed: bool, ground: float, delta: float) -> void:
    var nodes: Dictionary = equipment.split_joints._nodes
    var hand := nodes.get("Hand_R") as Node3D
    if hand == null or not one_handed or String(equipment.call("current_for", "legs")) != SET:
        lift = Vector2.ZERO
        return
    var blade := _shape(nodes.get("Sword") as Node3D, hand)
    if blade.is_empty():
        lift = Vector2.ZERO
        return
    var from := hand.to_global(GRIP)
    var arm := hand.to_global(blade[0]) - from
    if calm:
        _find_bars(nodes)
        goal = _needed(from, arm, blade[1], ground + FLOOR_Y)
    else:
        goal = Vector2.ZERO
    if delta <= 0.0:
        lift = goal
    else:
        var next := lift.lerp(goal, 1.0 - exp(-delta / (IN_TIME if goal.length() > lift.length() else (OUT_TIME if calm else 0.03))))
        lift += (next - lift).limit_length(MOST_SPEED * maxf(delta, 1.0 / 120.0))
    if lift.length() > 0.05:
        hand.global_basis = _turn(arm, lift) * hand.global_basis


## 刃に垂直な軸で回す。
static func _turn(arm: Vector3, amount: Vector2) -> Basis:
    if amount.length() < 0.001:
        return Basis.IDENTITY
    var along := arm.normalized()
    var side := along.cross(Vector3.UP if absf(along.y) < 0.95 else Vector3.BACK).normalized()
    var rise := side.cross(along)
    return Basis((side * amount.x + rise * amount.y).normalized(), deg_to_rad(amount.length()))


func _find_bars(nodes: Dictionary) -> void:
    _bars.clear()
    for side: String in ["L", "R"]:
        var hip := (nodes["Thigh_" + side] as Node3D).global_position
        var knee := (nodes["LowerLeg_" + side] as Node3D).global_position
        var foot := (nodes["Foot_" + side] as Node3D)
        _bars.append([hip.lerp(knee, 0.15), knee, 0.085])
        _bars.append([knee, foot.global_position, 0.075])
        _bars.append([foot.global_position, foot.to_global(Vector3(0.0, -0.160, -0.130)), 0.050])
        var bend := knee - Geometry3D.get_closest_point_to_segment(knee, hip, foot.global_position)
        if bend.length() > 0.03:
            _bars.append([knee, knee + bend.normalized() * 0.070, 0.090])
        # 腰板は1コマ前の向きで見る（腰板の計算はこの後）。
        var plate := (nodes["Waist"] as Node3D).get_node_or_null("SPLIT_AST_HipArmor_" + side) as Node3D
        if plate != null:
            var out := Vector3(1.0 if side == "L" else -1.0, 1.0, 1.0)
            for i in PLATE.size() - 1:
                _bars.append([plate.to_global(PLATE[i] * out), plate.to_global(PLATE[i + 1] * out), 0.035])


## いちばん小さい逃がし方。どこでも触れるときは、いちばん離れるもの。
func _needed(from: Vector3, arm: Vector3, sizes: Array, floor_y: float) -> Vector2:
    var most := _room(from, arm, sizes, floor_y)
    if most >= 0.0:
        return Vector2.ZERO
    var best := Vector2.ZERO
    # 前のコマの向きで足りるなら続け、向きが飛ばないようにする。
    if goal.length() > 1.0 and _room(from, _turn(arm, goal * 1.3) * arm, sizes, floor_y) >= 0.0:
        return _least(goal * 1.3, from, arm, sizes, floor_y)
    for size: float in SIZES:
        var found := false
        for i in WAYS:
            var amount := Vector2.from_angle(TAU * i / WAYS) * size
            var room := _room(from, _turn(arm, amount) * arm, sizes, floor_y)
            if room > most:
                most = room
                best = amount
            found = found or room >= 0.0
        if found:
            return _least(best, from, arm, sizes, floor_y)
    return best


## その向きで、触れないいちばん小さい角度。
func _least(amount: Vector2, from: Vector3, arm: Vector3, sizes: Array, floor_y: float) -> Vector2:
    var low := 0.0
    var high := 1.0
    for i in 5:
        var half := (low + high) * 0.5
        if _room(from, _turn(arm, amount * half) * arm, sizes, floor_y) >= 0.0:
            high = half
        else:
            low = half
    return amount * high


func _room(from: Vector3, arm: Vector3, sizes: Array, floor_y: float) -> float:
    var tip := from + arm
    var least := minf(tip.y - floor_y, 0.02)
    for bar: Array in _bars:
        var near := Geometry3D.get_closest_points_between_segments(from, tip, bar[0], bar[1])
        var thick: float = sizes[mini(int((near[0] - from).length() / arm.length() * SLABS), SLABS - 1)]
        least = minf(least, near[0].distance_to(near[1]) - thick - float(bar[2]) - GAP)
    return least


## 着けている武器の刃先（右手から見た位置）と、握りから刃先までを等分した太さ（m）。
func _shape(socket: Node3D, hand: Node3D) -> Array:
    if socket == null:
        return []
    for part: Node in socket.get_children():
        var weapon := part as MeshInstance3D
        if weapon == null or weapon.mesh == null or not weapon.visible:
            continue
        if not _shapes.has(weapon.mesh):
            var to_hand := hand.global_transform.affine_inverse() * weapon.global_transform
            var points := weapon.mesh.get_faces()
            var tip := GRIP
            for i in points.size():
                points[i] = to_hand * points[i]
                if points[i].distance_squared_to(GRIP) > tip.distance_squared_to(GRIP):
                    tip = points[i]
            var along := (tip - GRIP).normalized()
            var sizes: Array = []
            sizes.resize(SLABS)
            sizes.fill(0.0)
            for i in points.size():
                var next := points[i + 1 if i % 3 < 2 else i - 2]
                for step in 4:
                    var point := points[i].lerp(next, step * 0.25)
                    var way := (point - GRIP).dot(along)
                    if way >= 0.0:
                        var slab := mini(int(way / tip.distance_to(GRIP) * SLABS), SLABS - 1)
                        sizes[slab] = maxf(sizes[slab], ((point - GRIP) - along * way).length())
            # 刃は平たい。幅の半分をそのまま太さにすると、離しすぎる。
            for i in SLABS:
                sizes[i] = float(sizes[i]) * 0.8
            _shapes[weapon.mesh] = [tip, sizes]
        return _shapes[weapon.mesh]
    return []
