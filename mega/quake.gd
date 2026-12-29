extends Node3D
## 頭を真上から振り下ろす技の、床に落ちる影と、床を走る衝撃波。床の子に置く(原点=落ちる所、+y=床の上、+z=首の来る側)
## 影は頭そのものの形。遠いうちは小さく薄くぼけていて、近づくほど大きく、濃く、縁がはっきりする
const SHADE := """shader_type spatial;
render_mode unshaded, depth_draw_never, cull_disabled, shadows_disabled;
uniform float s = 1.0; uniform float blur = 1.0; uniform float a = 0.0; uniform vec4 room; uniform mat4 to_floor;
varying vec2 f; varying vec2 w;
float box(vec2 p, vec2 h, float r){ vec2 q = abs(p) - h + r; return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r; }
void vertex(){ f = VERTEX.xz; w = (to_floor * vec4(VERTEX, 1.0)).xz; }
void fragment(){
    if (w.x < room.x || w.x > room.y || w.y < room.z || w.y > room.w) discard;
    vec2 p = f / s; p.x = abs(p.x);
    float d = min(box(p - vec2(0.0, 2.6), vec2(3.2, 3.6), 0.9), box(p - vec2(0.0, -1.5), vec2(3.05, 1.7), 0.5));
    d = min(d, box(p - vec2(3.5, 3.0), vec2(0.75, 1.25), 0.4)); d = min(d, box(p - vec2(0.0, 13.0), vec2(1.35, 9.0), 0.3));
    ALBEDO = vec3(0.030, 0.027, 0.038); ALPHA = a * (1.0 - smoothstep(-blur, blur, d * s));
}"""
## 白い縁。床の板を押し上げながら外へ走り、当たる範囲の端で止まって消える
const CREST := """shader_type spatial;
render_mode unshaded, cull_disabled;
uniform float r = 1.0; uniform float up = 0.0; uniform float gone = 0.0; uniform vec4 room; uniform mat4 to_floor; uniform vec3 lit : source_color; uniform vec3 mid : source_color;
varying vec2 w; varying vec2 u;
float roll(float p){ return fract(sin(p * 91.7) * 4375.5); }
float wave(float p, float m){ float i = floor(p); float f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(roll(mod(i, m)), roll(mod(i + 1.0, m)), f); }
void vertex(){
    u = UV; float n = wave(UV.x * 23.0 + 3.0, 23.0); float k = r - UV2.x * 0.75 - UV.y * 0.30 * up + (n - 0.5) * 0.22;
    VERTEX = vec3(VERTEX.x * k, 0.03 + UV.y * up * mix(1.0, 0.6, UV2.x), VERTEX.z * k); w = (to_floor * vec4(VERTEX, 1.0)).xz;
}
void fragment(){
    if (w.x < room.x || w.x > room.y || w.y < room.z || w.y > room.w) discard;
    float n = wave(u.x * 34.0, 34.0) * 0.6 + wave(u.x * 83.0 + 7.0, 83.0) * 0.4;
    if (u.y > mix(0.16, 1.0, n * n) * (1.0 - gone)) discard;
    ALBEDO = u.y < 0.30 ? lit : mix(mid, lit, 0.40);
}"""
const R0 := 1.6; const R1 := 5.7; const SEC := 0.52      # 波の始まりと端(m)、走る時間
const ROOM := Vector4(-12.2, 12.2, -1.0, 29.0)      # 荷台の壁の内側(荷台の座標)
var fx: Node3D; var front := 0.0; var running := false
var _sh: MeshInstance3D; var _sm: ShaderMaterial; var _cr: MeshInstance3D; var _cm: ShaderMaterial; var _pl: MultiMeshInstance3D; var _p := []; var _t := 9.0; var _rg := RandomNumberGenerator.new()

func _ready() -> void:
    _rg.seed = 41; set_meta("sera_no_view_edges", true)
    var q := PlaneMesh.new(); q.size = Vector2(18, 34); q.center_offset = Vector3(0, 0, 8); _sm = _paint(SHADE); _sm.render_priority = -1; _sh = _node(q, _sm)
    var v := PackedVector3Array(); var a := PackedVector2Array(); var b := PackedVector2Array()
    for k in 2:
        for i in 72:
            var x := float(i) / 72.0; var y := float(i + 1) / 72.0
            for z in [[x, 0.0], [y, 0.0], [y, 1.0], [x, 0.0], [y, 1.0], [x, 1.0]]: v.append(Vector3(cos(z[0] * TAU), 0, sin(z[0] * TAU))); a.append(Vector2(z[0], z[1])); b.append(Vector2(k, 0))
    var arr := []; arr.resize(Mesh.ARRAY_MAX); arr[Mesh.ARRAY_VERTEX] = v; arr[Mesh.ARRAY_TEX_UV] = a; arr[Mesh.ARRAY_TEX_UV2] = b; var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
    _cm = _paint(CREST); _cm.set_shader_parameter("lit", Color("fbf8f0")); _cm.set_shader_parameter("mid", Color("b9b1a6")); _cr = _node(m, _cm)
    for r in [2.8, 3.6, 4.4, 5.2]:
        var n := int(TAU * r / 1.02)
        for i in n: _p.append({"a": TAU * (i + _rg.randf() * 0.4) / n, "r": r + _rg.randf_range(-0.16, 0.16), "w": _rg.randf_range(0.62, 0.98), "l": _rg.randf_range(0.46, 0.80), "k": _rg.randf_range(0.65, 1.2), "s": _rg.randf_range(-1, 1)})
    var bx := BoxMesh.new(); bx.size = Vector3.ONE; var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = true; mm.mesh = bx; mm.instance_count = _p.size(); mm.visible_instance_count = 0
    for i in _p.size(): mm.set_instance_color(i, [Color(0.41, 0.39, 0.38), Color(0.34, 0.33, 0.33), Color(0.46, 0.43, 0.40), Color(0.30, 0.27, 0.26)][i % 4])
    _pl = MultiMeshInstance3D.new(); _pl.multimesh = mm; _pl.material_override = _paint(fx.SH); _pl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; _pl.custom_aabb = AABB(Vector3(-9, -2, -9), Vector3(18, 6, 18)); _pl.set_meta("sera_no_view_edges", true); add_child(_pl); clear()
func _paint(code: String) -> ShaderMaterial: var m := ShaderMaterial.new(); m.shader = preload("res://mega/mega_kit.gd").paint(code); return m
func _node(mesh: Mesh, m: ShaderMaterial) -> MeshInstance3D:
    var n := MeshInstance3D.new(); n.mesh = mesh; n.material_override = m; n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; n.custom_aabb = AABB(Vector3(-10, -1, -10), Vector3(20, 3, 38)); n.set_meta("sera_no_view_edges", true); m.set_shader_parameter("room", ROOM); add_child(n); return n
func clear() -> void: running = false; _t = 9.0; _sh.visible = false; _cr.visible = false; _pl.visible = false
func put(at: Vector3, yaw: float) -> void:
    transform = Transform3D(Basis(Vector3.UP, yaw), at)
    for m in [_sm, _cm]: m.set_shader_parameter("to_floor", transform)
## u=0 遠い → 1 目の前
func shade(u: float) -> void:
    _sh.visible = u >= 0.0; _sh.position.y = 0.07
    if u >= 0.0: _sm.set_shader_parameter("s", lerpf(0.34, 1.0, pow(u, 1.5))); _sm.set_shader_parameter("blur", lerpf(1.7, 0.16, u)); _sm.set_shader_parameter("a", lerpf(0.0, 0.80, 1.0 - pow(1.0 - u, 1.7)))
func burst() -> void: _t = 0.0; front = R0; running = true; _sh.visible = false; _cr.visible = true; _pl.visible = true; advance(0.0)
func advance(dt: float) -> void:
    if _t > 2.6: return
    _t += dt; var u := clampf(_t / SEC, 0.0, 1.0); front = lerpf(R0, R1, 1.0 - pow(1.0 - u, 1.35)); running = u < 1.0; var gone := smoothstep(SEC * 0.86, SEC + 0.20, _t)
    _cm.set_shader_parameter("r", front); _cm.set_shader_parameter("up", lerpf(1.25, 0.70, u) * smoothstep(0.0, 0.06, _t)); _cm.set_shader_parameter("gone", gone); _cr.visible = gone < 1.0
    var n := 0; var mm := _pl.multimesh
    if running and fx != null and int(_t * 60.0) % 3 == 0:
        for i in 5: var a := _rg.randf() * TAU; var o := Vector3(cos(a), 0, sin(a)); if _in(o * front): fx.add_puff(global_transform * (o * (front - 0.5) + Vector3.UP * 0.12), global_basis * (o * 3.4 + Vector3.UP * 0.25), _rg.randf_range(0.26, 0.46), _rg.randf_range(0.45, 0.8), fx.dust_col.darkened(_rg.randf_range(0.0, 0.16)), false, 2.0)
    for q in _p:      # 床の板。波が通る時に跳ね上がり、少しずれて落ち着き、最後に床へ戻る
        var o := Vector3(cos(q.a), 0, sin(q.a)); var h: float = (front - q.r) / 1.25 + maxf(0.0, _t - SEC) * 7.0; var end := smoothstep(1.7, 2.5, _t + q.s * 0.08)
        if h <= 0.0 or end >= 1.0 or not _in(o * q.r): continue
        var k: float = q.k * lerpf(1.0, 0.55, (q.r - 2.8) / 2.4); var up := sin(PI * minf(h, 1.0)) + (0.16 * absf(sin(PI * h)) * exp(-1.6 * (h - 1.0)) if h > 1.0 else 0.0)
        var tilt: float = 0.85 * k * sin(PI * minf(h * 1.15, 1.0)) * (1.0 if h < 0.87 else 0.0) + 0.07 * q.s * minf(h, 1.0)
        var bs := Basis(Vector3.UP, PI * 0.5 - q.a) * Basis(Vector3.BACK, 0.10 * q.s) * Basis(Vector3.RIGHT, -tilt)
        mm.set_instance_transform(n, Transform3D(bs * Basis.from_scale(Vector3(q.w, 0.10, q.l)), o * q.r + Vector3.UP * (0.62 * k * up + 0.045 - 0.14 * end))); n += 1
    mm.visible_instance_count = n; _pl.visible = n > 0
func _in(p: Vector3) -> bool: var w := transform * p; return w.x > ROOM.x + 0.3 and w.x < ROOM.y - 0.3 and w.z > ROOM.z + 0.3 and w.z < ROOM.w - 0.3
