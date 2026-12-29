extends RefCounted
## スティングレイの目。目のガラス(EyeGlass_L/R)に、奥の反射板と投光レンズを計算する描き方を付け、まわりに弱いにじみを足す。
const EYE = preload("res://stingray_gate/stingray_eye.gdshader")
const HALO = preload("res://stingray_gate/stingray_halo.gdshader")
## ガラスの面(頭の中の位置)。中心、外、上、面の向き、縁の点(外, 上)
const AT := Vector3(0.61028, -0.05451, 0.90707)
const OUT := Vector3(0.80739, 0.00000, -0.59002)
const UP := Vector3(0.14781, 0.96811, 0.20227)
const FACE := Vector3(0.57120, -0.25053, 0.78164)
const EDGE := [Vector2(-0.14488, -0.11652), Vector2(-0.14059, -0.08577), Vector2(0.12625, 0.10416), Vector2(0.16988, 0.09340), Vector2(0.18120, 0.05046), Vector2(0.13948, -0.02821), Vector2(0.09363, -0.06507), Vector2(-0.08265, -0.13105)]
const UNIT := 0.07
const SIZE := 0.46
const TINT := Vector3(1.0, 0.46, 0.09)
const SIDES := {"EyeGlass_L": 1.0, "EyeGlass_R": -1.0}


## 機体に付け、明るさを変えるための材質の列を返す。
static func attach(model: Node) -> Array[ShaderMaterial]:
    var paints: Array[ShaderMaterial] = []
    var middle := Vector2.ZERO
    for p: Vector2 in EDGE:
        middle += p / UNIT / EDGE.size()
    var lines := PackedVector3Array()
    for i in EDGE.size():
        var a: Vector2 = EDGE[i] / UNIT
        var along: Vector2 = EDGE[(i + 1) % EDGE.size()] / UNIT - a
        var out := Vector2(along.y, -along.x).normalized()
        out *= signf(out.dot(a - middle))
        lines.append(Vector3(out.x, out.y, out.dot(a)))
    for title: String in SIDES:
        var glass := model.find_child(title, true, false) as MeshInstance3D
        if glass == null:
            continue
        var side := Vector3(SIDES[title], 1.0, 1.0)
        var pane := SurfaceTool.new()
        pane.begin(Mesh.PRIMITIVE_TRIANGLES)
        for i in range(1, EDGE.size() - 1):
            for k: int in [0, i, i + 1]:
                var p: Vector2 = EDGE[k]
                pane.set_normal(FACE * side)
                pane.set_tangent(Plane(OUT * side, side.x))
                pane.set_uv(p / UNIT)
                pane.add_vertex((AT + OUT * p.x + UP * p.y) * side)
        glass.mesh = pane.commit()
        var paint := ShaderMaterial.new()
        paint.shader = EYE
        paint.set_shader_parameter("edge", lines)
        glass.material_override = paint
        # 輪郭線の仕組みに、目の面とにじみを拾わせない
        glass.set_meta("sera_no_view_edges", true)
        paints.append(paint)
        var card := SurfaceTool.new()
        card.begin(Mesh.PRIMITIVE_TRIANGLES)
        for q: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]:
            card.set_normal(FACE * side)
            card.set_uv(q)
            card.add_vertex((AT - UP * 0.025) * side)
        var halo := MeshInstance3D.new()
        halo.name = "EyeHalo"
        halo.mesh = card.commit()
        var glow := ShaderMaterial.new()
        glow.shader = HALO
        glow.render_priority = 5
        glow.set_shader_parameter("tint", TINT)
        glow.set_shader_parameter("size", SIZE)
        halo.material_override = glow
        halo.custom_aabb = AABB(Vector3(-1.4, -1.0, -0.4), Vector3(2.8, 2.0, 2.4))
        halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        halo.set_meta("sera_no_view_edges", true)
        glass.add_child(halo)
        paints.append(glow)
    return paints
