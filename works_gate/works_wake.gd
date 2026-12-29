extends MeshInstance3D
## 噴射が残す帯。元の帯(back_thruster_fx.gd の WorldRibbonTrail)の代わり。残る長さ、間隔、切れる条件は元と同じ。
## 幅方向の座標を持たせ、左右の噴射口の分を1回で描く。
const Fx := preload("res://scripts/back_thruster_fx.gd")
const SHADER := preload("res://works_gate/works_wake.gdshader")
const RENDER_ORDER := preload("res://scripts/render_order_policy.gd")
const NARROW := 0.045
const WIDE := 0.130

var _lines: Array[Dictionary] = []
var _clock := 0.0
var _shape := ImmediateMesh.new()


static func run(jets: Array) -> void:
    var wake: MeshInstance3D = load("res://works_gate/works_wake.gd").new()
    wake.name = "WorksWake"
    wake.top_level = true
    wake.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    wake.set_meta(&"sera_no_view_edges", true)
    var paint := ShaderMaterial.new()
    paint.shader = SHADER
    paint.render_priority = RENDER_ORDER.DEPTH_TESTED_EMISSIVE
    wake.material_override = paint
    wake.set_meta(&"works_warm", QuadMesh.new())
    for jet: Node3D in jets:
        var old := jet.get("ribbon_mesh") as MeshInstance3D
        jet.set("ribbon_mesh", null)      # 元の帯は作らない
        if old != null:
            old.queue_free()
        wake._lines.append({"jet": jet, "spots": PackedVector3Array(), "born": PackedFloat32Array(), "cut": PackedByteArray(), "power": 0.0, "on": false})
    (jets[0] as Node3D).get_parent().add_child(wake)


func _ready() -> void:
    process_priority = 95
    physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
    global_transform = Transform3D.IDENTITY
    mesh = _shape
    custom_aabb = AABB(Vector3.ONE * -400.0, Vector3.ONE * 800.0)


func _process(delta: float) -> void:
    _clock += delta
    var camera := get_viewport().get_camera_3d()
    if camera == null:
        return
    var eye := camera.global_position
    _shape.clear_surfaces()
    var drawn := false
    for line in _lines:
        var spots: PackedVector3Array = line.spots
        var born: PackedFloat32Array = line.born
        var cut: PackedByteArray = line.cut
        while not born.is_empty() and _clock - born[0] > Fx.RIBBON_LIFETIME_SECONDS:
            spots.remove_at(0)
            born.remove_at(0)
            cut.remove_at(0)
        var jet: Node3D = line.jet
        var power: float = jet.get("current_strength")
        var on: bool = jet.visible and power > 0.05 and power >= line.power - 0.0001
        line.power = power
        if on:
            var tip := jet.global_position + (jet.global_transform.basis * Vector3.BACK).normalized() * Fx.RIBBON_START_OFFSET
            var fresh: bool = born.is_empty() or not line.on
            var gap := 0.0 if born.is_empty() else tip.distance_to(spots[-1])
            var jump: bool = not line.on or gap > Fx.RIBBON_MAX_SEGMENT_DISTANCE
            if fresh or jump or gap >= Fx.RIBBON_MIN_SAMPLE_DISTANCE or _clock - born[-1] >= Fx.RIBBON_SAMPLE_INTERVAL_SECONDS:
                spots.append(tip)
                born.append(_clock)
                cut.append(1 if jump else 0)
                if born.size() > Fx.RIBBON_MAX_SAMPLES:
                    spots.remove_at(0)
                    born.remove_at(0)
                    cut.remove_at(0)
        line.on = on
        line.spots = spots
        line.born = born
        line.cut = cut
        var side := Vector3.ZERO
        for i in range(1, spots.size()):
            if cut[i] == 1:
                side = Vector3.ZERO
                continue
            var way := spots[i] - spots[i - 1]
            if way.length_squared() < 0.000009:
                continue
            var to_eye := eye - spots[i]
            var turn := way.cross(to_eye)
            if turn.length_squared() < 0.000001:
                continue
            turn = turn.normalized()
            if side != Vector3.ZERO and turn.dot(side) < 0.0:
                turn = -turn
            if side == Vector3.ZERO:
                side = turn
            if not drawn:
                _shape.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
                drawn = true
            var old_a := clampf((_clock - born[i - 1]) / Fx.RIBBON_LIFETIME_SECONDS, 0.0, 1.0)
            var old_b := clampf((_clock - born[i]) / Fx.RIBBON_LIFETIME_SECONDS, 0.0, 1.0)
            var a := side * lerpf(NARROW, WIDE, old_a)
            var b := turn * lerpf(NARROW, WIDE, old_b)
            for corner: Array in [[spots[i - 1] - a, 0.0, old_a], [spots[i - 1] + a, 1.0, old_a], [spots[i] + b, 1.0, old_b], [spots[i - 1] - a, 0.0, old_a], [spots[i] + b, 1.0, old_b], [spots[i] - b, 0.0, old_b]]:
                _shape.surface_set_uv(Vector2(corner[1], corner[2]))
                _shape.surface_add_vertex(corner[0])
            side = turn
    if drawn:
        _shape.surface_end()
    visible = drawn
