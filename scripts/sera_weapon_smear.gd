extends MeshInstance3D
## 各打点を中心に5コマ。現在の刃と、直前の姿勢を結ぶ白い面を一つにまとめる。
## 武器の軸と移動方向が平行な突きでも、厚みを残す。武器本体や判定には触れない。
const POWER := [0.19, 0.68, 1.0, 0.72, 0.24]
const SPAN := [0.0, 0.36, 0.56, 0.65, 0.72, 0.81, 0.88, 0.94, 0.98, 1.0]
const TAIL := [0.0, 0.17, 0.40, 0.29, 0.68, 0.42, 0.88, 0.61, 1.0, 0.04]
var _geo := ImmediateMesh.new()
var _last := {}
var _clock := -100.0
var _drawing := false

func _init() -> void:
    name = "WeaponSmear"
    set_meta("sera_no_view_edges", true)
    cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    mesh = _geo
    var white := StandardMaterial3D.new()
    white.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    white.cull_mode = BaseMaterial3D.CULL_DISABLED
    white.albedo_color = Color.WHITE
    material_override = white
    visible = false

func reset() -> void:
    if visible:
        visible = false
        _geo.clear_surfaces()
    _last.clear()
    _clock = -100.0

func sample(frame: float, hits: Array, sides: Array, rig: Node3D, mode: String) -> void:
    if is_equal_approx(_clock, frame):
        return
    var dt := frame - _clock
    if dt <= 0.0 or dt > 4.0:
        _last.clear()
    _clock = frame
    if visible:
        visible = false
        _geo.clear_surfaces()
    var slots := {}
    for i in hits.size():
        var d := roundi(frame - float(hits[i]))
        if d < -5 or d > 2:
            continue
        var side := str(sides[i])
        for hand in (["R", "L"] if side == "RL" else ["L"] if side == "L" else ["R"]):
            var power := float(POWER[d+2]) if d >= -2 else 0.0
            if not slots.has(hand) or power > slots[hand].x:
                slots[hand] = Vector2(power, i)
    if slots.is_empty():
        _last.clear()
        return
    if not slots.has("L"): _last.erase("L")
    if not slots.has("R"): _last.erase("R")
    var inv := global_transform.affine_inverse()
    for hand: String in slots:
        var points: PackedVector3Array
        var side := str(sides[int(slots[hand].y)])
        if mode == "arms":
            points = rig.call("get_claw_tip_lines", hand)
        elif mode == "punch":
            var palm: Vector3 = rig.call("vespa_knuckle", hand == "L", true)
            var fist: Vector3 = rig.call("vespa_knuckle", hand == "L")
            if palm.is_finite() and fist.is_finite():
                points = PackedVector3Array([palm, fist])
        elif mode == "bash":
            var arm: Node3D = rig.greatsword.joints.get("Forearm_L")
            var grip: Node3D = rig.greatsword.joints.get("Hand_L")
            if arm != null and grip != null:
                points = PackedVector3Array([arm.global_position, grip.global_position])
        else:
            points = rig.call("get_blade_world_segment")
        if points.size() < 2:
            _last.erase(hand)
            continue
        points = inv * points
        var prev: PackedVector3Array = _last.get(hand, PackedVector3Array())
        _last[hand] = points
        if slots[hand].x == 0.0 or prev.size() != points.size():
            continue
        var first := 2 if side == "S" and points.size() >= 4 else 0
        var stop := points.size() - 1 if side not in ["H", "T", "S", "P"] else first + 1
        for j in range(first, stop, 2):
            var a := points[j]
            var b := points[j+1]
            if side == "P":
                b = a - (b-a).normalized() * 0.16
            _blade(a, b, prev[j], prev[j+1] if side != "P" else prev[j], dt, slots[hand].x)
    if _drawing:
        _geo.surface_end()
        _drawing = false
        visible = true

func _blade(a: Vector3, b: Vector3, old_a: Vector3, old_b: Vector3, dt: float, strength: float) -> void:
    var axis := b - a
    var length := axis.length()
    if length < 0.001:
        return
    var scale := minf(1.7 / maxf(dt, 0.05), 4.0)
    var travel := (old_b - b) * scale
    var cap := clampf(length * 1.35, 0.23, 2.1)
    travel = travel.limit_length(cap)
    var normal := axis.cross(travel).normalized()
    if normal.is_zero_approx():
        normal = axis.normalized().cross(Vector3.UP if absf(axis.normalized().y) < 0.9 else Vector3.RIGHT).normalized()
    var width := clampf(length * 0.055, 0.024, 0.09) * strength
    var lead := axis.normalized() * clampf(length * 0.11, 0.04, 0.17) * strength
    if not _drawing:
        _geo.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
        _drawing = true
    var root := a + axis * 0.15
    var back := ((old_a - a) * scale).limit_length(cap)
    for across in [normal, axis.normalized().cross(normal)]:
        var front := root
        var tail := root
        for i in range(1, SPAN.size()):
            var u := float(SPAN[i])
            var edge := root.lerp(b, u) + lead * u * u
            var half_width: Vector3 = across * width * sin(PI*u)
            var far := edge + back.lerp(travel, u) * float(TAIL[i]) * strength
            _geo.surface_add_vertex(front)
            _geo.surface_add_vertex(tail)
            _geo.surface_add_vertex(edge + half_width)
            _geo.surface_add_vertex(edge + half_width)
            _geo.surface_add_vertex(tail)
            _geo.surface_add_vertex(far - half_width)
            front = edge + half_width
            tail = far - half_width
