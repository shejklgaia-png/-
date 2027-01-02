extends Node3D
## 飛ぶ弾の光と煙。曳光弾の筋・砲口の炎・弾尾の炎・やわらかい煙を、1回の描画命令でまとめて出す。
## 毎コマ line / glow を呼び、fx.advance の最後に flush で描く。煙と砲口の炎は、置けば自分で消える
const CAP := 460
const FIRE := Color(1.0, 0.105, 0.028); const PALE := Color(0.46, 0.445, 0.42); const AMBER := Color(1.0, 0.33, 0.055)      # 曳光剤の赤、火薬の橙。機体の黄に紛れないよう、弾は赤寄り
var mm: MultiMesh; var node: MultiMeshInstance3D; var n := 0; var wisps: Array = []; var rng := RandomNumberGenerator.new()
const SH := """shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, skip_vertex_transform, shadows_disabled;
varying vec2 p; varying flat vec4 cd; varying float near_; varying flat vec2 up;
uniform sampler2D smoke_grid : filter_linear, repeat_disable;
float ns(vec2 q) {
    vec2 f = fract(q);
    // q は -4.1〜95.1。4点の重みだけを決め、補間はテクスチャフィルタで行う。
    return texture(smoke_grid, (floor(q) + vec2(6.5) + f*f*(3.0-2.0*f)) / 104.0).r;
}
void vertex() {
    cd = INSTANCE_CUSTOM; p = UV * 2.0 - 1.0; vec3 o = (VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0)).xyz; vec3 v; near_ = 1.0;
    if (cd.y < 0.5) {      // 筋: 進む向きに寝かせ、カメラへ面を向ける。遠くても細りすぎない
        vec3 ax = (VIEW_MATRIX * vec4(MODEL_MATRIX[2].xyz, 0.0)).xyz; float d = max(0.1, -o.z); float w = max(cd.x, d * 0.0017); vec3 s = cross(ax, o); s = length(s) > 0.0001 ? normalize(s) : vec3(1.0, 0.0, 0.0);
        vec3 al = length(ax) > 0.0001 ? normalize(ax) : vec3(0.0); v = o + ax * p.x + al * p.x * w + s * p.y * w; near_ = smoothstep(0.6, 2.2, d);
    } else {      // 煙・光・砲口の炎: カメラへ正対
        float a = cd.w * 6.283; mat2 r = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))); v = o + vec3(r * p * cd.x, 0.0); up = vec2(sin(a) * 0.85 - cos(a) * 0.5, cos(a) * 0.85 + sin(a) * 0.5); near_ = smoothstep(1.0, 4.5, -o.z);
    }
    // カメラに近すぎて完全に消えている煙・光は面積をゼロにする。
    VERTEX = near_ > 0.0 ? v : o; NORMAL = vec3(0.0, 0.0, 1.0);
}
void fragment() {
    vec3 c = COLOR.rgb; float k = COLOR.a * near_;
    if (cd.y < 0.5) {      // x=-1 が尾、1 が先。先ほど太く白熱し、尾へ赤く細る
        float u = p.x * 0.5 + 0.5; float hw = mix(0.10, 1.0, pow(max(0.0, u), 1.6)) * (1.0 - smoothstep(0.90, 1.0, u)); float d = abs(p.y) / max(hw, 0.001); float g = pow(max(0.0, 1.0 - d), 1.5); float core = (1.0 - smoothstep(0.12, 0.52, d)) * smoothstep(0.30, 0.85, u); float e = smoothstep(0.0, 0.7, u);
        ALBEDO = (c * g * e * 1.35 + vec3(1.0, 0.80, 0.56) * core) * k; ALPHA = min(1.0, g * e * 0.85 + core) * k;
    } else if (dot(p, p) >= 1.0) {
        ALBEDO = vec3(0.0); ALPHA = 0.0;
    } else if (cd.y < 1.5) {      // 煙。縁がちぎれ、上から光を受ける
        float q = ns(p * 1.7 + cd.w * 37.0) * 0.62 + ns(p * 4.1 + cd.w * 91.0) * 0.38; float r = length(p); float a = (1.0 - smoothstep(0.30, 1.0, r + (q - 0.42) * 0.95)) * (1.0 - smoothstep(0.86, 1.0, r)) * k; float lit = clamp(0.5 + 0.55 * dot(p, up) + (q - 0.5) * 0.7, 0.0, 1.0);
        ALBEDO = c * mix(0.50, 1.18, lit) * a; ALPHA = a;
    } else if (cd.y < 2.5) {      // 光: 弾尾の炎、焼けた先
        float r = length(p); float g = pow(max(0.0, 1.0 - r), 2.4); float core = (1.0 - smoothstep(0.06, 0.30, r)); ALBEDO = (c * g * 1.3 + vec3(1.0, 0.82, 0.58) * core) * k; ALPHA = min(1.0, g * 0.5 + core) * k;
    } else {      // 砲口の炎: 不ぞろいな星形
        float r = length(p); float a = atan(p.y, p.x); float s = 0.26 + 0.74 * pow(abs(cos(a * 2.5 + cd.w * 9.0)), 5.0) * (0.55 + 0.45 * sin(a * 3.0 + cd.w * 21.0)); float g = (1.0 - smoothstep(s * 0.25, s, r)); float core = (1.0 - smoothstep(s * 0.12, s * 0.55, r));
        ALBEDO = (mix(c, vec3(1.0, 0.62, 0.20), g) * g + vec3(0.6, 0.5, 0.36) * core) * k; ALPHA = g * k;
    }
}"""
# 従来の格子値 sin(dot(...)) を1度だけ作る。煙の回転・位置・乱数はこれまでと同じ。
static var smoke_grid: ImageTexture
static func _grid() -> ImageTexture:
    if smoke_grid != null: return smoke_grid
    var values := PackedByteArray()
    values.resize(104 * 104)
    var step_ := Vector2(41.3, 289.1)
    for y in 104:
        for x in 104:
            var v := sin(Vector2(x - 6, y - 6).dot(step_)) * 43758.5
            values[y * 104 + x] = roundi((v - floor(v)) * 255.0)
    smoke_grid = ImageTexture.create_from_image(Image.create_from_data(104, 104, false, Image.FORMAT_R8, values))
    return smoke_grid

func _init() -> void:
    rng.seed = 13; mm = MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = true; mm.use_custom_data = true; var q := QuadMesh.new(); q.size = Vector2(2, 2); mm.mesh = q; mm.instance_count = CAP; mm.visible_instance_count = 0
    node = MultiMeshInstance3D.new(); node.multimesh = mm; node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; node.custom_aabb = AABB(Vector3(-200, -50, -200), Vector3(400, 200, 400)); node.set_meta("sera_no_view_edges", true)
    var m := ShaderMaterial.new(); m.shader = preload("res://mega/mega_kit.gd").paint(SH); m.set_shader_parameter("smoke_grid", _grid()); m.render_priority = 1; node.material_override = m; add_child(node); set_meta("sera_no_view_edges", true)
func _put(x: Transform3D, w: float, kind: float, sd: float, c: Color, k: float) -> void:
    if n >= CAP: return
    mm.set_instance_transform(n, x); mm.set_instance_custom_data(n, Color(w, kind, 0.0, sd)); mm.set_instance_color(n, Color(c.r, c.g, c.b, clampf(k, 0.0, 1.0))); n += 1
## 光の筋。a=尾、b=先、w=太さの半分
func line(a: Vector3, b: Vector3, w: float, k := 1.0, c := FIRE) -> void: _put(Transform3D(Basis(Vector3.RIGHT, Vector3.UP, (b - a) * 0.5), (a + b) * 0.5), w, 0.0, 0.0, c, k)
func glow(p: Vector3, r: float, k := 1.0, c := FIRE) -> void: _put(Transform3D(Basis.IDENTITY, p), r, 2.0, 0.0, c, k)
## やわらかい煙。r0→r1 へ広がりながら薄れる
func smoke(p: Vector3, v: Vector3, r0: float, r1: float, life: float, a := 0.5, c := Color(0.30, 0.285, 0.27), lag := 0.0) -> void:
    if wisps.size() > 300: wisps.pop_front()
    wisps.append([p, v, r0, r1, life, a, c, -lag, 1.0, rng.randf()])
## 砲口の炎。0.05秒だけ光る
func flash(p: Vector3, r: float, c := AMBER) -> void: wisps.append([p, Vector3.ZERO, r, r * 1.15, 0.055, 1.0, c, 0.0, 3.0, rng.randf()])
func flush(dt: float) -> void:
    var keep: Array = []
    var drag := exp(-2.4 * dt)
    var slots := CAP - n
    for q in wisps:
        q[7] += dt; if q[7] >= q[4]: continue
        keep.append(q); if q[7] < 0.0: continue
        q[0] += q[1] * dt; q[1] *= drag; var f: float = q[7] / q[4]
        if slots <= 0: continue
        slots -= 1
        var alpha: float = q[5] if q[8] > 2.0 else q[5] * smoothstep(0.0, 0.06, f) * pow(1.0 - f, 1.3)
        if alpha < 0.00392: continue
        _put(Transform3D(Basis.IDENTITY, q[0]), lerpf(q[2], q[3], 1.0 - (1.0 - f) * (1.0 - f)), q[8], q[9], q[6], alpha)
    wisps = keep; mm.visible_instance_count = n; node.visible = n > 0; n = 0
## 弾の形。z が先。kind=0 砲弾(黒い鋼、銅の帯、焼けた底) 1 ミサイル(灰の胴、羽根4枚)
static func body(kind: int, seg := 9) -> ArrayMesh:
    var R: Array = [[-1.0, 0.0, 0], [-1.0, 0.80, 0], [-0.86, 0.88, 0], [-0.72, 1.0, 1], [-0.52, 1.0, 1], [-0.50, 0.93, 2], [0.15, 0.93, 2], [0.62, 0.62, 3], [0.88, 0.26, 3], [1.0, 0.0, 4]] if kind == 0 else [[-1.0, 0.0, 0], [-1.0, 0.52, 0], [-0.88, 0.66, 5], [0.42, 0.66, 5], [0.42, 0.72, 4], [0.52, 0.72, 4], [0.52, 0.64, 2], [0.82, 0.40, 2], [1.0, 0.0, 2]]
    var C := [Color(0.10, 0.085, 0.08), Color(0.62, 0.30, 0.13), Color(0.13, 0.13, 0.145), Color(0.21, 0.21, 0.23), Color(0.46, 0.33, 0.10), Color(0.36, 0.365, 0.38)]; var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
    for i in R.size() - 1:
        for j in seg:
            var v := []; for q in [[i, j], [i, j + 1], [i + 1, j + 1], [i + 1, j]]: var a: float = TAU * q[1] / seg; v.append(Vector3(cos(a) * R[q[0]][1], sin(a) * R[q[0]][1], R[q[0]][0]))
            var a2: float = TAU * (j + 0.5) / seg; var nn := Vector3(cos(a2) * (R[i + 1][0] - R[i][0]), sin(a2) * (R[i + 1][0] - R[i][0]), R[i][1] - R[i + 1][1]).normalized(); st.set_normal(nn); st.set_color(C[R[i + 1][2]])
            for t in ([0, 2, 1, 0, 3, 2] if R[i][1] > 0.0 and R[i + 1][1] > 0.0 else ([0, 2, 1] if R[i][1] > 0.0 else [0, 3, 2])): st.add_vertex(v[t])
    if kind == 1:
        for j in 4:
            var a := TAU * j / 4.0 + 0.785; var d := Vector3(cos(a), sin(a), 0); var s := Vector3(-d.y, d.x, 0)
            for sd in [1.0, -1.0]:
                st.set_normal(s * sd); st.set_color(C[2]); var q := [d * 0.6 + Vector3(0, 0, -0.96), d * 1.55 + Vector3(0, 0, -1.02), d * 1.55 + Vector3(0, 0, -0.80), d * 0.6 + Vector3(0, 0, -0.52)]
                for t in ([0, 1, 2, 0, 2, 3] if sd > 0.0 else [0, 2, 1, 0, 3, 2]): st.add_vertex(q[t] + s * 0.02 * sd)
    return st.commit()
