extends Node3D
## 効果はまとめ描き: 煙と炎の玉・破片・弾を、それぞれ1回の描画命令で出す。透明は使わず、縮んで消える。
var rng := RandomNumberGenerator.new()
var scraps: Array = []; var streak: MultiMesh; var sparks: Array = []; var leaks: Array = []; var ground := Callable()      # ground: その点の真下の床の高さ
var puff: MultiMesh; var shot: MultiMesh; var rocket: MultiMesh; const Trace := preload("res://mega/trace.gd"); const Kit := preload("res://mega/mega_kit.gd"); var trace: Node3D
var eye := Vector3.ZERO
var block := Callable()      # (前の位置, 今の位置, 除く部品) → 機体に当たった点。無ければ null
var puffs: Array = []; var chips: Array = []; var shots: Array = []
const CAP := 220
const SH := "shader_type spatial;\nrender_mode unshaded;\nvarying vec3 n;\nvoid vertex(){ n = normalize(mat3(MODEL_MATRIX) * NORMAL); }\nvoid fragment(){ float k = dot(normalize(n), normalize(vec3(-0.45,0.65,0.70))); ALBEDO = COLOR.rgb * mix(1.0, (k > 0.25 ? 1.12 : (k > -0.25 ? 0.82 : 0.56)), COLOR.a); }"

## 煙・土ぼこり・炎。もこもこに膨らんだ塊が、薄い所から穴が空いて、ちぎれて消える(球のまま縮まない)
const PUFF := """shader_type spatial;
render_mode unshaded;
varying vec3 q; varying vec3 nw; varying vec4 cd;
float h(vec3 p) { p = fract(p * 0.3183 + 0.1); p *= 17.0; return fract(p.x * p.y * p.z * (p.x + p.y + p.z)); }
float ns(vec3 x) { vec3 i = floor(x), f = fract(x); f = f * f * (3.0 - 2.0 * f); return mix(mix(mix(h(i), h(i + vec3(1,0,0)), f.x), mix(h(i + vec3(0,1,0)), h(i + vec3(1,1,0)), f.x), f.y), mix(mix(h(i + vec3(0,0,1)), h(i + vec3(1,0,1)), f.x), mix(h(i + vec3(0,1,1)), h(i + vec3(1,1,1)), f.x), f.y), f.z); }
void vertex() {
    cd = INSTANCE_CUSTOM; q = VERTEX * 1.7 + cd.y * 40.0; float a = ns(q); VERTEX *= 0.74 + 0.62 * a;
    nw = normalize(mat3(MODEL_MATRIX) * NORMAL);
}
void fragment() {
    float a = ns(q * 1.5) * 0.62 + ns(q * 3.6) * 0.38; float face = clamp(dot(normalize(NORMAL), VIEW), 0.0, 1.0);
    if (a + 0.42 * smoothstep(0.0, 0.55, face) < 0.36 + 0.95 * smoothstep(0.25, 1.0, cd.x)) discard;
    vec3 n = normalize(nw + (a - 0.5) * vec3(0.9, 1.3, 0.7)); float k = dot(n, normalize(vec3(-0.45, 0.65, 0.70)));
    float lit = k > 0.30 ? 1.10 : (k > -0.15 ? 0.84 : 0.62);
    vec3 c = COLOR.rgb * mix(1.0, lit, COLOR.a); if (cd.z > 0.5 && COLOR.b < 0.9) {      // 炎: 中ほど白く熱く、縁と裂け目ほど赤黒い。熱が段で落ちて、煤になる
        float e = 0.36 + 0.62 * face + 1.25 * (a - 0.5) - 0.95 * cd.x;
        c = e > 0.70 ? vec3(1.0, 0.95, 0.70) : (e > 0.46 ? vec3(1.0, 0.76, 0.24) : (e > 0.24 ? vec3(0.98, 0.43, 0.08) : (e > 0.06 ? vec3(0.60, 0.15, 0.05) : vec3(0.15, 0.10, 0.09))));
    }
    ALBEDO = c;
}"""
func _mm(mesh: Mesh, n: int, code := SH, own := false) -> MultiMesh:
    var m := MultiMesh.new()
    m.transform_format = MultiMesh.TRANSFORM_3D; m.use_colors = true; m.use_custom_data = own; m.mesh = mesh; m.instance_count = n; m.visible_instance_count = 0
    var i := MultiMeshInstance3D.new(); i.multimesh = m; i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    var mat := ShaderMaterial.new(); mat.shader = Kit.paint(code); i.material_override = mat
    i.custom_aabb = AABB(Vector3(-200, -50, -200), Vector3(400, 200, 400))
    i.set_meta("sera_no_view_edges", true)
    i.set_meta("sera_outline_occluder_only", true)      # 煙の裏の物は、輪郭線も隠れる
    add_child(i)
    return m

func _ready() -> void:
    rng.seed = 7; soft.seed = 11
    set_meta("sera_no_view_edges", true)
    var b := SphereMesh.new(); b.radius = 1.0; b.height = 2.0; b.radial_segments = 8; b.rings = 3
    var pm := SphereMesh.new(); pm.radius = 1.0; pm.height = 2.0; pm.radial_segments = 14; pm.rings = 8; puff = _mm(pm, CAP, PUFF, true)
    for i in 3: scraps.append(_mm([_scrap(0), _scrap(1), _girder()][i], CAP)); (get_child(get_child_count() - 1) as MultiMeshInstance3D).material_override.set_shader_parameter("rim", 1.0)
    streak = _mm(_needle(), 160)
    shot = _mm(Trace.body(0), 90); rocket = _mm(Trace.body(1, 8), 40); trace = Trace.new(); add_child(trace)
    for i in 3: var q: Node3D = load("res://mega/slam.gd").new(); add_child(q); slams.append(q)

## 丸い玉(80面)。面ごとの角張りが出ないよう、法線はなめらかにする
func _flat(_m: Mesh) -> ArrayMesh:
    var g := (1.0 + sqrt(5.0)) / 2.0
    var v := [Vector3(-1, g, 0), Vector3(1, g, 0), Vector3(-1, -g, 0), Vector3(1, -g, 0), Vector3(0, -1, g), Vector3(0, 1, g), Vector3(0, -1, -g), Vector3(0, 1, -g), Vector3(g, 0, -1), Vector3(g, 0, 1), Vector3(-g, 0, -1), Vector3(-g, 0, 1)]
    var f := [0, 11, 5, 0, 5, 1, 0, 1, 7, 0, 7, 10, 0, 10, 11, 1, 5, 9, 5, 11, 4, 11, 10, 2, 10, 7, 6, 7, 1, 8, 3, 9, 4, 3, 4, 2, 3, 2, 6, 3, 6, 8, 3, 8, 9, 4, 9, 5, 2, 4, 11, 6, 2, 10, 8, 6, 7, 9, 8, 1]
    var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
    for i in range(0, 60, 3):
        var a: Vector3 = v[f[i]].normalized(); var b: Vector3 = v[f[i + 1]].normalized(); var c: Vector3 = v[f[i + 2]].normalized()
        var ab := (a + b).normalized(); var bc := (b + c).normalized(); var ca := (c + a).normalized()
        for t in [a, ab, ca, b, bc, ab, c, ca, bc, ab, bc, ca]: st.set_normal(t); st.add_vertex(t)
    return st.commit()

func r3(a: float) -> Vector3: return Vector3(soft.randf_range(-a, a), soft.randf_range(-a, a), soft.randf_range(-a, a))

func add_puff(p: Vector3, v: Vector3, r: float, life: float, col: Color, hot := false, grow := 1.8) -> void:
    if not hot: var c := col.srgb_to_linear(); trace.smoke(p, v, r * 0.75, r * maxf(grow, 1.4) * 1.35, life * 1.15, 0.58, Color(c.r * tint.r, c.g * tint.g, c.b * tint.b)); return      # 炎でない物は、やわらかい煙で描く
    if puffs.size() >= CAP: puffs.pop_front()
    puffs.append({"p": p, "v": v, "r": r, "t": 0.0, "life": life, "c": col, "hot": hot, "g": grow, "b": Basis.from_euler(r3(3.0))})

var smoke_col := Color("6d5f5c"); var tint := Color.WHITE      # tint: 室内では、煙や破片を少し暗くする。色を付けると土色と混ざって濁るので、灰色のまま
var dust_col := Color("a48a72")      # 足元の材質に合わせる。外は土、体の中は鉄の粉
var chip_cs := [Color("c58a28"), Color("75747b"), Color("5b5961"), Color("7a4c30")]      # 破片の色。壊れる物の材質に合わせる
## 爆発。1:白い閃光が一瞬 2:小さく速い炎 3:火花の筋と、裂けた鋼板 4:黒い煙が残って昇る 5:大きい破片は煙を引いて落ち、床で跳ねる
func explode(p: Vector3, s := 1.0) -> void:
    var q := minf(s, 3.0); add_puff(p, Vector3.ZERO, s * 0.75, 0.07, Color.WHITE, true, 1.2)
    for i in int(6 + 4 * q):
        var d := r3(1.0).normalized(); add_puff(p + d * s * 0.25, d * s * soft.randf_range(3.0, 8.0), s * soft.randf_range(0.18, 0.42), soft.randf_range(0.14, 0.38), Color("ffd257"), true, 1.5)
    for i in int(4 + 3 * q):      # 残る煙。やわらかく、ちぎれながら昇る
        var d := r3(1.0).normalized(); d.y = absf(d.y) * 0.6; var g := soft.randf_range(0.11, 0.22); trace.smoke(p + d * s * 0.4, d * s * 2.2 + Vector3.UP * s * soft.randf_range(1.0, 2.4), s * soft.randf_range(0.30, 0.50), s * soft.randf_range(1.1, 1.9), soft.randf_range(1.0, 1.9), 0.62, Color(g * tint.r, g * 0.94 * tint.g, g * 0.88 * tint.b), 0.03 * i)
    spark(p, Vector3.UP * 3.0, int(12 + 10 * q), 9.0 + 3.0 * s); shards(p, int(5 + 5 * q), 0.26 * sqrt(s), 6.5 + 2.2 * s)
## 火花: 速い筋。落ちながら赤く冷め、床で跳ねる
func spark(p: Vector3, dir: Vector3, n: int, sp := 9.0) -> void:
    var y := _floor(p)
    for i in n:
        if sparks.size() >= 160: sparks.pop_front()
        sparks.append({"p": p, "v": dir + soft3(1.0).normalized() * sp * soft.randf_range(0.35, 1.0), "t": 0.0, "life": soft.randf_range(0.35, 0.95), "y": y})
func soft3(a: float) -> Vector3: return Vector3(soft.randf_range(-a, a), soft.randf_range(-a, a), soft.randf_range(-a, a))
func _floor(p: Vector3) -> float: return ground.call(p + Vector3.UP * 0.6) if ground.is_valid() else p.y - 60.0
## 切れた油圧の管: 先に霧が噴き、少し後に火が回って、火炎放射のように燃える。勢いはだんだん落ちる
func leak(at: Callable, dir: Callable, sec := 2.6, r := 1.0) -> void: leaks.append({"at": at, "dir": dir, "t": 0.0, "sec": sec, "r": r})
## 裂けた鋼板: 折れ曲がり、縁はぎざぎざ。切り口だけ明るい鋼
func _scrap(k: int) -> ArrayMesh:
    var P := [[Vector2(-0.52, -0.30), Vector2(-0.10, -0.46), Vector2(0.08, -0.22), Vector2(0.02, 0.10), Vector2(0.14, 0.38), Vector2(-0.34, 0.42), Vector2(-0.44, 0.08)], [Vector2(0.08, -0.22), Vector2(0.34, -0.40), Vector2(0.60, -0.06), Vector2(0.40, 0.04), Vector2(0.52, 0.30), Vector2(0.14, 0.38), Vector2(0.02, 0.10)]]
    if k == 1: P = [[Vector2(-0.62, -0.10), Vector2(-0.18, -0.22), Vector2(0.0, -0.16), Vector2(0.06, 0.18), Vector2(-0.22, 0.12), Vector2(-0.40, 0.26)], [Vector2(0.0, -0.16), Vector2(0.44, -0.26), Vector2(0.72, 0.04), Vector2(0.36, 0.10), Vector2(0.06, 0.18)]]
    var bend := [0.75, 1.15][k] as float; var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
    for h in 2:
        var up := []; for q in P[h]: up.append(Vector3(q.x, maxf(0.0, q.x - 0.02) * bend * h, q.y))
        var n := Vector3(-bend * h, 1, 0).normalized(); var th := 0.045
        for sd in [1.0, -1.0]:
            st.set_color(Color(1, 1, 1) if sd > 0 else Color(0.84, 0.83, 0.86))
            for i in range(1, up.size() - 1):
                for v in ([up[0], up[i], up[i + 1]] if sd < 0 else [up[0], up[i + 1], up[i]]): st.set_normal(n * sd); st.add_vertex(v + n * th * sd)
        st.set_color(Color(2.2, 2.1, 2.1))
        for i in up.size():
            var a: Vector3 = up[i]; var b: Vector3 = up[(i + 1) % up.size()]; var m := (b - a).cross(n).normalized(); if m.dot((a + b) * 0.5 - up[0] * 0.5 - up[2] * 0.5) < 0.0: m = -m
            for v in [a + n * th, b + n * th, b - n * th, a + n * th, b - n * th, a - n * th]: st.set_normal(m); st.add_vertex(v)
    return st.commit()
## ちぎれた桁: 途中で折れたL形の鋼
func _girder() -> ArrayMesh:
    var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); var ax := [Vector3(-0.9, 0, 0), Vector3(0.12, 0.05, 0), Vector3(0.78, 0.42, 0.10)]
    for i in 2:
        for w in [Vector3(0, 0.02, 0.17), Vector3(0, 0.17, 0.02)]:
            var o: Vector3 = Vector3(0, 0.15, 0) if w.y > w.z else Vector3.ZERO; st.set_color(Color.WHITE)
            var c := []; for e in [ax[i], ax[i + 1]]: for s in [Vector3(0, -1, -1), Vector3(0, 1, -1), Vector3(0, 1, 1), Vector3(0, -1, 1)]: c.append(e + o + s * w)
            for f in [[0, 1, 5, 4], [1, 2, 6, 5], [2, 3, 7, 6], [3, 0, 4, 7], [3, 2, 1, 0], [4, 5, 6, 7]]:
                var n: Vector3 = (c[f[1]] - c[f[0]]).cross(c[f[2]] - c[f[0]]).normalized(); var ce := Vector3.ZERO; for v in c: ce += v / 8.0
                var g: Array = f if n.dot(c[f[0]] - ce) > 0 else [f[0], f[3], f[2], f[1]]; n = n if n.dot(c[f[0]] - ce) > 0 else -n
                for v in [g[0], g[2], g[1], g[0], g[3], g[2]]: st.set_normal(n); st.add_vertex(c[v])
    return st.commit()
func _needle() -> ArrayMesh:
    var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); var r := [Vector3(1, 0, 0), Vector3(-0.5, 0.87, 0), Vector3(-0.5, -0.87, 0)]
    for i in 3:
        var a: Vector3 = r[i]; var b: Vector3 = r[(i + 1) % 3]
        for v in [a, b, Vector3(0, 0, 1), b, a, Vector3(0, 0, -1)]: st.set_normal(a + b); st.add_vertex(v); 
    return st.commit()

## 床を打つ技の材質。戦いの読み込み中に、一度描いておくための物 [材質, まとめ描きか]
func floor_paints() -> Array:
    var q: Node3D = slams[0]; return [[q._dust_paint, true], [q._chips.multimesh.mesh.material, true], [q._wave_paint, false], [q._crack_paint, false]]
## 床を打つ技: 白い衝撃と割れる床(ビットタラン戦と同じ見た目)。at は床の上の点、または傾いた床の向きごと
var slams: Array = []; var jolt := 0.0; var jolt_t := 0.0; var me := Callable()
func slam(at: Variant, r: float, edge := true) -> void:
    var z: Transform3D = at if at is Transform3D else Transform3D(Basis(), at); z.origin = get_parent().global_transform * z.origin if get_parent() is Node3D else z.origin
    if slams.is_empty(): return
    var q: Node3D = slams.pop_front(); slams.append(q); q.paint(dust_col, [Color("8a898d"), Color("6f6e75"), Color("5a5960")] if dust_col.s < 0.1 else [Color("5c5853"), Color("6f6a64"), Color("474441"), Color("6d5a50")]); q.slam(z, r, edge)
    var d: float = (me.call() - (at.origin if at is Transform3D else at)).length() if me.is_valid() else 0.0
    jolt = 0.036 * lerpf(1.0, 0.5, smoothstep(2.0, 12.0, d)) * clampf(r / 2.4, 0.45, 1.0); jolt_t = 0.0
## 縦揺れ。画面の高さに対する割合で返す。一度沈み、約0.4秒で止まる
func jolting(dt: float) -> float:
    if jolt <= 0.0: return 0.0
    var f := jolt * exp(-9.0 * jolt_t); jolt_t += dt
    if f < 0.0004: jolt = 0.0
    return f * cos(TAU * 7.5 * jolt_t)
## p が、カメラから見てセラの手前(画面でセラに重なる所)にどれだけ入っているか(0〜1)
func veil(p: Vector3) -> float:
    if not me.is_valid(): return 0.0
    var w: Vector3 = me.call() + Vector3.UP * 1.0; var d := w - eye; var l := d.length()
    if l < 0.5 or l > 22.0: return 0.0
    var t := clampf((p - eye).dot(d) / (l * l), 0.0, 1.0); return (1.0 - smoothstep(0.8, 2.2, p.distance_to(eye + d * t))) * (1.0 - smoothstep(0.92, 1.0, t))
func dust(p: Vector3, r: float, n := 12) -> void:      # 低く、外へ流す。上へは昇らせない
    for i in n:
        var a := TAU * i / n + soft.randf() * 0.4
        var d := Vector3(cos(a), 0, sin(a))
        if i % 3 == 2: continue
        var c := dust_col.srgb_to_linear().darkened(soft.randf_range(0.0, 0.25)); var q := veil(p + d * r * 1.3 + Vector3.UP * 0.3); trace.smoke(p + d * r * 0.6 + Vector3.UP * r * 0.10 * (1.0 - q), d * r * soft.randf_range(1.8, 3.6) + Vector3.UP * soft.randf_range(0.05, 0.30) * (1.0 - q), r * soft.randf_range(0.16, 0.28) * (1.0 - 0.4 * q), r * soft.randf_range(0.45, 0.80) * (1.0 - 0.55 * q), soft.randf_range(0.6, 1.2) * (1.0 - 0.35 * q), 0.50 * (1.0 - 0.65 * q), Color(c.r * tint.r, c.g * tint.g, c.b * tint.b))

func steam(p: Vector3, v: Vector3, r := 0.35) -> void:
    add_puff(p, v + r3(0.6), r * 0.62, 0.42, Color("a8a39d"), false, 2.5)

func smoke(p: Vector3, r := 0.5) -> void:
    add_puff(p + r3(r * 0.4), Vector3(0.4, 2.0, -0.3) + r3(0.4), r, 1.5, smoke_col.darkened(0.04), false, 1.8)

func shards(p: Vector3, n: int, size := 0.25, sp := 8.0) -> void:
    var cs := chip_cs; var y := _floor(p)
    for i in n:
        if chips.size() >= CAP: chips.pop_front()
        var big := i % 6 == 0; var k := size * soft.randf_range(0.7, 1.5) * (2.3 if big else 1.25); var v := r3(1.0).normalized() * sp * soft.randf_range(0.4, 1.0) * (0.72 if big else 1.0) + Vector3.UP * sp * 0.6
        var to := eye - p; var near_ := 1.0 - smoothstep(9.0, 18.0, to.length()); var u := to.normalized(); var out_ := v.dot(u)      # 画面をふさがないよう、カメラの方へは飛ばさず、近い時は小さく割る
        if near_ > 0.0 and out_ > 0.0: v -= u * out_ * 1.5 * near_
        k = minf(k, lerpf(9.0, 0.55, near_)); chips.append({"p": p + r3(0.4), "v": v, "w": r3(5.0 if big else 9.0), "t": 0.0, "life": soft.randf_range(1.3, 2.6) + (0.8 if big else 0.0),
            "s": Vector3.ONE * k, "c": cs[soft.randi() % 4], "y": y, "k": [0, 1, 0, 2, 1][soft.randi() % 5], "smoke": big and size > 0.2})

func bullet(a: Vector3, b: Vector3, sp: float, r: float, col: Color, done := Callable(), trail := false, arc := 0.0, own := [], impact_sound := Callable(), solid_end := false) -> bool:
    if shots.size() >= 90: return false
    shots.append({"a": a, "b": b, "t": 0.0, "len": maxf(a.distance_to(b), 0.1), "sp": sp, "r": r, "c": col, "done": done, "trail": trail, "arc": arc, "n": 0, "last": a, "own": own})
    if impact_sound.is_valid():
        shots[-1]["impact_sound"] = impact_sound
        shots[-1]["solid_end"] = solid_end
    return true

## 曲がった道を飛ぶ弾(ミサイル)。向きは必ず道の向き。出だしはゆっくり、だんだん速く
func fly_path(pts: PackedVector3Array, sec: float, r: float, col: Color, done: Callable, own := []) -> void:
    if shots.size() >= 90 or pts.size() < 2: return
    var l := PackedFloat32Array([0.0]); for i in range(1, pts.size()): l.append(l[i - 1] + pts[i].distance_to(pts[i - 1]))
    shots.append({"a": pts[0], "b": pts[pts.size() - 1], "t": 0.0, "len": l[l.size() - 1], "sp": l[l.size() - 1] / sec, "r": r, "c": col, "done": done, "trail": true, "arc": 0.0, "n": 0, "last": pts[0], "path": pts, "l": l, "own": own})
func _along(d: Dictionary, f: float) -> Vector3:
    var s: float = d.len * f * (0.55 + 0.45 * f); var l: PackedFloat32Array = d.l; var i := clampi(l.bsearch(s), 1, l.size() - 1); return d.path[i - 1].lerp(d.path[i], (s - l[i - 1]) / maxf(l[i] - l[i - 1], 0.001))

## 攻撃が来る場所の控え。画面には何も描かない(床の印は使わない)。自動操作と台本が避ける場所を知るためだけの物。
## shake=true なら、重い物が動き出す振動で、その場の小石と砂が跳ねる
var soft := RandomNumberGenerator.new()      # 見た目だけの乱れ。戦いの乱数とは分ける
func warn(p: Vector3, r: float, sec: float, shake := false, follow := Callable()) -> void:      # follow: 傾く床に合わせて動かす時の置き場所
    var q := Node3D.new(); add_child(q); q.position = p
    for e in [["t", 0.0], ["sec", sec], ["r", r], ["shake", shake]]: q.set_meta(e[0], e[1])
    q.add_to_group("mega_warn")
    if follow.is_valid(): q.set_meta("follow", follow); q.transform = follow.call()
## 砲口が赤く焼け、煙が漏れる。撃つ直前ほど強い
var glows: Array = []
func glow(at: Callable, sec: float, r := 0.34) -> void: glows.append({"at": at, "t": 0.0, "sec": sec, "r": r})
## 真上から落ちてくる物の、床に映る影。近いほど濃く小さい
var falls: Array = []; var dark: MultiMesh
func falling(at: Callable, floor_y: float, r: float, sec: float) -> void: falls.append({"at": at, "y": floor_y, "r": r, "t": 0.0, "sec": sec})
const DARK := "shader_type spatial;\nrender_mode unshaded, depth_draw_never;\nvoid fragment(){ ALBEDO = vec3(0.03,0.025,0.03); ALPHA = COLOR.a * 0.62; }"
func _dark() -> void:
    var c := CylinderMesh.new(); c.top_radius = 1.0; c.bottom_radius = 1.0; c.height = 0.01; c.radial_segments = 14; c.rings = 0; dark = _mm(c, 40)
    var m := ShaderMaterial.new(); m.shader = Kit.paint(DARK); m.render_priority = -1; (get_child(get_child_count() - 1) as GeometryInstance3D).material_override = m; get_child(get_child_count() - 1).remove_meta("sera_outline_occluder_only")

func advance(dt: float) -> void:
    if dark == null: _dark()
    for q in get_tree().get_nodes_in_group("mega_warn"):
        var t: float = q.get_meta("t") + dt; var f := clampf(t / float(q.get_meta("sec")), 0.0, 1.0)
        q.set_meta("t", t)
        if q.has_meta("follow"): q.transform = q.get_meta("follow").call()
        if q.get_meta("shake") and soft.randf() < dt * (14.0 + 34.0 * f):
            var a := soft.randf() * TAU; var r: float = float(q.get_meta("r")) * sqrt(soft.randf()); var p: Vector3 = q.position + Vector3(cos(a) * r, 0.06, sin(a) * r)
            if chips.size() < CAP: chips.append({"p": p, "v": Vector3(soft.randf_range(-0.5, 0.5), soft.randf_range(1.4, 2.6) * (0.6 + 0.8 * f), soft.randf_range(-0.5, 0.5)), "w": Vector3(9, 7, 5) * soft.randf(), "t": 0.0, "life": 0.42, "s": Vector3.ONE * soft.randf_range(0.07, 0.16), "c": Color("5c4a3c"), "y": p.y - 0.05, "k": 1})
            if soft.randf() < 0.35: add_puff(p, Vector3(0, 0.7, 0), 0.07 + 0.06 * f, 0.4, Color("9a8470"), false, 2.0)
        if t > float(q.get_meta("sec")): q.free()
    for d in glows.duplicate():
        d.t += dt; var f: float = d.t / d.sec
        if f >= 1.0: glows.erase(d); continue
        if soft.randf() < dt * (18.0 + 30.0 * f): add_puff(d.at.call(), Vector3(0, 0.5, 0), d.r * lerpf(0.45, 1.0, f), 0.13, Color.WHITE, true, 1.1)
        if soft.randf() < dt * 14.0: add_puff(d.at.call() + Vector3.UP * d.r * 0.6, Vector3(0.2, 1.8, 0), d.r * 0.55, 0.7, Color("4a4342"), false, 2.0)
    var nd := 0
    for d in falls.duplicate():
        d.t += dt
        if d.t >= d.sec: falls.erase(d); continue
        nd = _shade(nd, d.at.call(), d.y, d.r)
    var k := 0
    var keep: Array = []
    for d in puffs:
        d.t += dt
        if d.t >= d.life: continue
        d.p += d.v * dt; d.v *= exp(-2.6 * dt)
        var f: float = d.t / d.life
        var r: float = d.r * lerpf(0.55, d.g, 1.0 - pow(1.0 - f, 2.0)) * smoothstep(2.0, 6.5, eye.distance_to(d.p))
        puff.set_instance_transform(k, Transform3D(d.b.scaled(Vector3.ONE * maxf(r, 0.001)), d.p))
        var c: Color = d.c
        if d.hot: c = Color("fff2b0").lerp(Color("ff9a2a"), smoothstep(0.0, 0.35, f)).lerp(Color("7a2f1e"), smoothstep(0.45, 0.95, f))
        c.a = 0.15 if d.hot and f < 0.4 else 1.0
        if not d.hot: c = Color(c.r * tint.r, c.g * tint.g, c.b * tint.b, c.a)
        puff.set_instance_color(k, c); puff.set_instance_custom_data(k, Color(f, d.b.x.x * 0.5 + 0.5, 1.0 if d.hot else 0.0, 0)); k += 1; keep.append(d)
    puffs = keep; puff.visible_instance_count = k
    keep = []; var num := [0, 0, 0]
    for d in chips:
        d.t += dt
        if d.t >= d.life: continue
        var rest_: bool = d.get("still", false)
        if not rest_:
            d.v.y -= 19.0 * dt; d.p += d.v * dt
            if d.p.y < d.get("y", -99.0) + d.s.x * 0.16 and d.v.y < 0.0:      # 床で跳ね、滑って止まる。重い物ほど跳ねない
                d.p.y = d.y + d.s.x * 0.16
                if d.v.y < -4.0: spark(d.p, Vector3.UP * 1.5, 2, 3.0)
                d.v = Vector3(d.v.x * 0.55, -d.v.y * 0.24, d.v.z * 0.55); d.w *= 0.45
                if d.v.length() < 1.3: d.still = true
            if d.get("smoke", false) and d.t < 0.9 and soft.randf() < dt * 26.0: add_puff(d.p, Vector3.UP * 0.4, d.s.x * 0.30, 0.7, smoke_col.darkened(0.4), false, 2.2)
        var e: float = d.t / d.life; var i: int = d.get("k", 0); var c: Color = d.c * tint; c.a = 1.0
        d.th = d.get("th", Vector3.ZERO) + (d.w * dt if not rest_ else Vector3.ZERO)
        scraps[i].set_instance_transform(num[i], Transform3D(Basis.from_euler(d.th).scaled(d.s * (1.0 - smoothstep(0.88, 1.0, e)) * smoothstep(1.4, 3.6, (d.p as Vector3).distance_to(eye))), d.p)); scraps[i].set_instance_color(num[i], c); num[i] += 1; keep.append(d)
    chips = keep; for i in 3: scraps[i].visible_instance_count = num[i]
    k = 0; keep = []
    for d in sparks:
        d.t += dt
        if d.t >= d.life: continue
        d.v.y -= 15.0 * dt; d.v *= exp(-0.9 * dt); d.p += d.v * dt
        if d.p.y < d.y + 0.03 and d.v.y < 0.0: d.p.y = d.y + 0.03; d.v = Vector3(d.v.x * 0.6, -d.v.y * 0.35, d.v.z * 0.6)
        var z: Vector3 = d.v.normalized() if d.v.length() > 0.1 else Vector3.UP; var x := z.cross(Vector3.UP if absf(z.y) < 0.95 else Vector3.RIGHT).normalized(); var e: float = d.t / d.life; var w := 0.030 * (1.0 - e * 0.6)
        streak.set_instance_transform(k, Transform3D(Basis(x * w, z.cross(x) * w, z * clampf(d.v.length() * 0.035, 0.06, 0.55)), d.p)); var c := Color("fff0b8").lerp(Color("ff9326"), smoothstep(0.0, 0.4, e)).lerp(Color("8e2a10"), smoothstep(0.5, 1.0, e)); c.a = 0.0; streak.set_instance_color(k, c); k += 1; keep.append(d)
    sparks = keep; streak.visible_instance_count = k
    for d in leaks.duplicate():
        d.t += dt; var f: float = d.t / d.sec
        if f >= 1.0: leaks.erase(d); continue
        var p: Vector3 = d.at.call(); var v: Vector3 = (d.dir.call() as Vector3).normalized(); var pw: float = (1.0 - f * f) * (0.8 + 0.2 * sin(d.t * 31.0))
        if soft.randf() < dt * 42.0: add_puff(p + v * 0.1, v * 10.0 * pw * d.r + soft3(0.7), 0.13 * d.r, 0.30 + 0.16 * pw, Color("8d8478") if d.t < 0.42 else Color.WHITE, d.t >= 0.42, 3.2)
        if d.t >= 0.42 and soft.randf() < dt * 14.0: add_puff(p + v * 2.4 * pw * d.r, v * 2.0 + Vector3.UP * 2.4, 0.26 * d.r, 1.1, Color("2f2a2a"), false, 2.4)
    k = 0; keep = []; var rk := 0
    var ended: Array = []
    for d in shots:
        d.t += dt
        var f: float = d.t * d.sp / d.len
        if f >= 1.0:
            # 射程の端まで飛んで消えただけの弾には着弾音を付けない。
            if d.get("solid_end", false) and d.impact_sound.is_valid(): ended.append(d.impact_sound)
            if d.done.is_valid(): ended.append(d.done)
            continue
        var p: Vector3 = d.a.lerp(d.b, f) + Vector3.UP * d.arc * 4.0 * f * (1.0 - f) if not d.has("path") else _along(d, f)
        var dir: Vector3 = p - d.last
        if dir.length() < 0.001: dir = d.b - d.a
        if block.is_valid() and not d.own.is_empty():      # 飛んでいる間に動いてきた物に当たれば、そこで爆ぜる
            var h = block.call(d.last, p, d.own)
            if h != null:
                if d.has("impact_sound") and d.impact_sound.is_valid(): ended.append(d.impact_sound)
                if h.distance_to(d.b) < 0.9: ended.append(d.done)
                elif d.r > 0.2: explode(h, d.r * 2.6)
                else: strike(h, -dir)
                continue
        d.last = p; d.n += 1
        if (d.arc > 0.5 or d.has("path")) and Vector2(p.x - d.b.x, p.z - d.b.z).length() < 9.0 and p.y > d.b.y: nd = _shade(nd, p, d.b.y - (0.0 if d.arc > 0.5 else 0.35), d.r * 2.6)
        dir = dir.normalized()
        var x := dir.cross(Vector3.UP if absf(dir.y) < 0.95 else Vector3.RIGHT).normalized()
        var v_: float = (p - (d.get("was", p) as Vector3)).length(); d["was"] = p      # 1コマに進んだ長さ
        if d.has("path"):      # ミサイル: 羽根つきの胴。尾の炎と、つながった煙
            var s: float = d.r * 0.78; if rk < 40: rocket.set_instance_transform(rk, Transform3D(Basis(x * s, x.cross(dir) * -s, dir * s * 3.4), p)); rocket.set_instance_color(rk, Color(tint.r, tint.g, tint.b, 1.0)); rk += 1
            var e := p - dir * s * 3.3; trace.line(e - dir * s * soft.randf_range(3.6, 5.6), e + dir * s * 0.6, s * 0.85, 1.0, Trace.AMBER); trace.glow(e, s * 2.8, 0.8, Trace.AMBER)
            if d.n % 2 == 0: for i in clampi(int(v_ / 0.45), 1, 2): trace.smoke(e - dir * (s * 3.0 + v_ * i), dir * 1.2 + r3(0.30), s * 0.9, s * 4.2, soft.randf_range(0.75, 1.15), 0.60)
        elif d.trail:      # 砲弾: 黒い鋼の弾体。焼けた底が光り、薄い煙を引く
            var s: float = d.r * 0.62; shot.set_instance_transform(k, Transform3D(Basis(x * s, x.cross(dir) * -s, dir * s * 2.5), p)); shot.set_instance_color(k, Color(tint.r, tint.g, tint.b, 1.0)); k += 1
            var e := p - dir * s * 2.5; trace.line(e - dir * s * 9.0, e + dir * s * 0.8, s * 0.95, 0.95); trace.glow(e, s * 2.6, 0.9)
            if d.n % 2 == 0: trace.smoke(e, r3(0.25), s * 0.9, s * 3.2, 0.8, 0.42, Color(0.22, 0.21, 0.20))
        else: trace.line(p - dir * minf(1.9, d.sp * 0.055) * minf(1.0, 0.3 + d.t * 9.0), p + dir * 0.12, d.r * 0.62)      # 機関砲の曳光弾
        keep.append(d)
    shots = keep; shot.visible_instance_count = k; rocket.visible_instance_count = rk
    dark.visible_instance_count = nd
    for c in ended: c.call()
    trace.flush(dt)
## 砲口。炎が一瞬、煙は前と左右へ吹き、すぐ薄れる。d=砲身の向き, r=弾の太さ
func muzzle(p: Vector3, d: Vector3, r: float) -> void:
    trace.flash(p + d * r * 1.6, r * (5.5 if r > 0.2 else 4.2)); var x := d.cross(Vector3.UP if absf(d.y) < 0.95 else Vector3.RIGHT).normalized()
    if r <= 0.2: trace.smoke(p + d * 0.2, d * 2.0 + Vector3.UP * 0.4, 0.09, 0.45, 0.6, 0.42); return
    for sx in [1.0, -1.0]: trace.flash(p + x * sx * r * 2.6 + d * r * 0.6, r * 3.0); for i in 3: trace.smoke(p + x * sx * r * 1.5, x * sx * (5.0 + 4.0 * i) + d * 2.0 + r3(0.7), r * 0.9, r * 4.6, 1.0 + 0.2 * i, 0.5, Color(0.25, 0.235, 0.215))
    for i in 5: trace.smoke(p + d * r * 1.5, d * (4.0 + 5.0 * i) + r3(0.9), r * 1.0, r * 5.5, 1.1 + 0.16 * i, 0.55, Color(0.25, 0.235, 0.215))
    spark(p, d * 9.0, 8, 6.0)
## 小さい弾が物に当たった所。白い火花と、削れた粉。n=当たった面からはね返る向き
func strike(p: Vector3, n: Vector3) -> void: trace.flash(p + n * 0.1, 0.34); spark(p, n * 3.5 + Vector3.UP * 1.2, 3, 5.0); trace.smoke(p + n * 0.1, n * 1.6 + Vector3.UP * 0.5, 0.10, 0.42, 0.45, 0.5, Color(0.25, 0.235, 0.215))

func _shade(n: int, p: Vector3, y: float, r: float) -> int:
    if n >= 40: return n
    var h := clampf((p.y - y) / 11.0, 0.0, 1.0); var s := r * lerpf(1.0, 1.9, h); dark.set_instance_transform(n, Transform3D(Basis.from_scale(Vector3(s, 1.0, s)), Vector3(p.x, y + 0.07, p.z))); dark.set_instance_color(n, Color(0, 0, 0, lerpf(1.0, 0.16, h))); return n + 1
