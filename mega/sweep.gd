extends MeshInstance3D
## 盾の振りの動線。盾の外の縁が通った道だけを、細い光の筋と薄い帯で残す。速く振っている間だけ出る
const LIFE := 0.30
var sub := 5; var fast := Vector2(11.0, 24.0)      # sub: 1コマの間を何本に刻むか  fast: 光り始める速さと、いちばん明るい速さ
var S: Array = []; var T := 0.0; var loc := {}; var im := ImmediateMesh.new()
const SH := """shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;
void fragment() {
    float v = UV.y; float a = COLOR.a;      // v: 0=内側 1=盾の外の縁
    float rim = smoothstep(0.80, 0.92, v) * (1.0 - smoothstep(0.985, 1.0, v)); float veil = pow(v, 2.2) * 0.55; float line = smoothstep(0.60, 0.64, v) * (1.0 - smoothstep(0.66, 0.70, v)) * 0.34;
    ALBEDO = (vec3(1.0, 0.62, 0.22) * (veil + line) + vec3(1.0, 0.86, 0.58) * rim * 1.7) * a;
}"""
func _ready() -> void:
    mesh = im; var m := ShaderMaterial.new(); m.shader = preload("res://mega/mega_kit.gd").paint(SH); m.render_priority = 6; material_override = m; cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; custom_aabb = AABB(Vector3(-40, -40, -40), Vector3(80, 80, 80))
func clear() -> void: S.clear(); im.clear_surfaces()
## key: 盾の部品, from: 握った手, x: 盾の今の置き方。盾の一番外の点を、一度だけ形から拾う
func feed(key: String, part: MeshInstance3D, x: Transform3D, hand: Vector3, shoulder: Vector3) -> void:
    if not loc.has(key):
        var far := Vector3.ZERO; var best := -1.0
        for k in part.mesh.get_surface_count(): for v in part.mesh.surface_get_arrays(k)[Mesh.ARRAY_VERTEX]: var l: float = (x * (v as Vector3)).distance_to(shoulder); if l > best: best = l; far = v
        loc[key] = [far, x.affine_inverse() * hand]
    var o: Vector3 = x * (loc[key][0] as Vector3); var i: Vector3 = o.lerp(x * (loc[key][1] as Vector3), 0.62); var a := 0.0
    for q in range(S.size() - 1, -1, -1): if S[q].k == key: a = smoothstep(fast.x, fast.y, (S[q].o as Vector3).distance_to(o) / maxf(T - S[q].t, 0.001)); break
    S.append({"k": key, "o": o, "i": i, "t": T, "a": a})
func step(dt: float) -> void:
    T += dt; S = S.filter(func(q): return T - q.t < LIFE); im.clear_surfaces()
    for key in loc:
        var L: Array = S.filter(func(q): return q.k == key); if L.size() < 3: continue
        im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
        for n in L.size() - 1:
            var p: Array = [L[maxi(n - 1, 0)], L[n], L[n + 1], L[mini(n + 2, L.size() - 1)]]
            for j in sub + (1 if n == L.size() - 2 else 0):
                var f := float(j) / sub; var o: Vector3 = p[1].o.cubic_interpolate(p[2].o, p[0].o, p[3].o, f); var i: Vector3 = p[1].i.cubic_interpolate(p[2].i, p[0].i, p[3].i, f)
                var age := clampf((T - lerpf(p[1].t, p[2].t, f)) / LIFE, 0.0, 1.0); var a: float = lerpf(p[1].a, p[2].a, f) * pow(1.0 - age, 1.4); i = i.lerp(o, 0.75 * age)      # 尾へ行くほど細くなる
                im.surface_set_color(Color(1, 1, 1, a)); im.surface_set_uv(Vector2(age, 0)); im.surface_add_vertex(i); im.surface_set_color(Color(1, 1, 1, a)); im.surface_set_uv(Vector2(age, 1)); im.surface_add_vertex(o)
        im.surface_end()
