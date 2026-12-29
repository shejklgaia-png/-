extends Node3D
## 跳び場所の目印。近づくと踏み切りの縁に細い光、跳べる所まで来ると着地点までの弧と輪
const FLAT := "shader_type spatial;\nrender_mode unshaded, cull_disabled, depth_draw_never;\nuniform vec4 tint : source_color = vec4(0.45,0.92,1.0,1.0);\nvoid fragment(){ ALBEDO = tint.rgb; ALPHA = tint.a * COLOR.a; }"
const RING := "shader_type spatial;\nrender_mode unshaded, cull_disabled, depth_draw_never;\nuniform float a = 1.0;\nuniform float k = 0.0;\nvoid fragment(){ float r = length(UV-0.5)*2.0; float e = step(0.80,r)*step(r,0.98); float c = step(abs(r-k*0.8),0.05); float s = step(r,0.98); ALBEDO = vec3(0.45,0.92,1.0); ALPHA = max(max(e, c*0.8), s*0.16)*a; }"
var line := MeshInstance3D.new(); var ring := MeshInstance3D.new(); var dots: MultiMesh; var show_a := 0.0; var ta := Transform3D.IDENTITY; var tb := Transform3D.IDENTITY; var line_a := 0.0; var t := 0.0
func _mat(code: String) -> ShaderMaterial: var m := ShaderMaterial.new(); m.shader = preload("res://mega/mega_kit.gd").paint(code); return m
func _ready() -> void:
    set_meta("sera_no_view_edges", true)
    var b := BoxMesh.new(); b.size = Vector3(1, 0.07, 0.10); line.mesh = b; line.material_override = _mat(FLAT); add_child(line)
    var p := PlaneMesh.new(); p.size = Vector2(1.9, 1.9); ring.mesh = p; ring.material_override = _mat(RING); add_child(ring)
    dots = MultiMesh.new(); dots.transform_format = MultiMesh.TRANSFORM_3D; dots.use_colors = true; var s := SphereMesh.new(); s.radius = 1.0; s.height = 2.0; s.radial_segments = 6; s.rings = 3; dots.mesh = s; dots.instance_count = 9
    var mi := MultiMeshInstance3D.new(); mi.multimesh = dots; mi.material_override = _mat(FLAT); mi.custom_aabb = AABB(Vector3(-100, -20, -100), Vector3(200, 80, 200)); add_child(mi)
    for n in [line, ring, mi]: n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; n.set_meta("sera_no_view_edges", true)
## near: 近い跳び場所(線を出す) / ready_: 今はじけば跳べる
func advance(dt: float, near: Dictionary, ready_: Dictionary, me: Vector3, map: RefCounted, surf: String) -> void:
    t += dt
    line_a = move_toward(line_a, 1.0 if not near.is_empty() else 0.0, dt * 5.0); show_a = move_toward(show_a, 1.0 if not ready_.is_empty() else 0.0, dt * 8.0)
    if not near.is_empty():
        var a: Vector2 = near.spot.a; var b: Vector2 = near.spot.b; var A := ta * Vector3(a.x, map.height(surf, a) + 0.07, a.y); var B := ta * Vector3(b.x, map.height(surf, b) + 0.07, b.y)
        var x := B - A; var z := x.cross(Vector3.UP).normalized(); line.transform = Transform3D(Basis(x, z.cross(x).normalized() * -1.0, z), (A + B) * 0.5)
    (line.material_override as ShaderMaterial).set_shader_parameter("tint", Color(0.45, 0.92, 1.0, line_a * (0.55 + 0.35 * sin(t * 6.0) * show_a + 0.10 * show_a)))
    line.visible = line_a > 0.01; ring.visible = show_a > 0.01
    if not ready_.is_empty():
        var l: Vector3 = tb * (ready_.land as Vector3); var n: Vector3 = tb.basis * (map.S[ready_.spot.to].n as Vector3); me = ta * me; var x := n.cross(Vector3.BACK).normalized(); ring.transform = Transform3D(Basis(x, n, x.cross(n)), l + n * 0.10)
        var q: Dictionary = map.arc(me, l, ready_.spot.h)
        for i in 9:
            var f := fposmod((i + t * 3.0) / 9.0, 1.0); var p: Vector3 = map.on_arc(me + Vector3.UP * 0.35, l + Vector3.UP * 0.15, q.h, f); var r := 0.085 * smoothstep(0.0, 0.2, f) * smoothstep(1.0, 0.85, f) * show_a
            dots.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * maxf(r, 0.0001)), p)); dots.set_instance_color(i, Color(1, 1, 1, 1))
    dots.visible_instance_count = 9 if show_a > 0.05 else 0
    (ring.material_override as ShaderMaterial).set_shader_parameter("a", show_a); (ring.material_override as ShaderMaterial).set_shader_parameter("k", fposmod(t * 1.3, 1.0))
