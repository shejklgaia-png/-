extends MeshInstance3D
## 杭から跳ぶ自機の光。体の通った道に、先が太く尻が細い青白い尾を1本(0.34秒で消える)と、踏み切った所の短い火花。1回の描画にまとめる
## 奥行きは比べる(ボスの体の後ろへ回れば隠れる)。描く順は render_order_policy.gd の DEPTH_TESTED_EMISSIVE
const ORDER := preload("res://scripts/render_order_policy.gd")
const LIFE := 0.34; const WIDE := 0.36; const SPARK := 0.30
const CODE := "shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix, shadows_disabled;
void fragment() {
	float c = 1.0 - abs(UV.y * 2.0 - 1.0); float k = smoothstep(0.0, 0.45, c); float hot = smoothstep(0.35, 0.75, c);
	vec3 tail = mix(vec3(0.36, 0.72, 1.0), vec3(0.94, 0.99, 1.0), hot); vec3 bit = mix(vec3(1.0, 0.86, 0.52), vec3(1.0, 0.99, 0.92), hot);
	ALBEDO = COLOR.r > 0.5 ? bit : tail; ALPHA = k * UV.x * 0.95;
}"
var im := ImmediateMesh.new(); var pts: Array = []; var bits: Array = []
func _ready() -> void:
	name = "EffectGlint"; mesh = im; set_meta("sera_no_view_edges", true); cast_shadow = SHADOW_CASTING_SETTING_OFF
	var s := Shader.new(); s.code = CODE; var m := ShaderMaterial.new(); m.shader = s; m.render_priority = ORDER.DEPTH_TESTED_EMISSIVE; material_override = m
## 踏み切りの火花: p から、杭と反対の向き d のまわりへ散る
func burst(p: Vector3, d: Vector3, n := 12) -> void:
	for i in n: var a := i * 2.399; var r := 0.35 + 0.65 * fposmod(i * 0.618, 1.0); bits.append([p, (d.normalized() * 2.2 + Vector3(cos(a), 0.55 + 0.6 * r, sin(a)) * 3.4 * r) * (0.8 + r), 0.0])
func feed(p: Vector3, on: bool, dt: float, eye: Vector3) -> void:
	for q in pts: q[1] += dt
	for q in bits: q[2] += dt; q[1] += Vector3.DOWN * 12.0 * dt; q[0] += q[1] * dt
	pts = pts.filter(func(q): return q[1] < LIFE); bits = bits.filter(func(q): return q[2] < SPARK)
	if on: pts.append([p, 0.0])
	im.clear_surfaces(); visible = pts.size() > 1 or not bits.is_empty()
	if not visible: return
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in pts.size() - 1:
		var o := []
		for e in [i, i + 1]:
			var a: Vector3 = pts[maxi(e - 1, 0)][0]; var b: Vector3 = pts[mini(e + 1, pts.size() - 1)][0]; var k: float = 1.0 - pts[e][1] / LIFE; o.append([pts[e][0], across(b - a, eye - pts[e][0]) * WIDE * (0.25 + 0.75 * k), k])
		quad(o[0], o[1], Color(0, 0, 0))
	for q in bits: var k: float = 1.0 - q[2] / SPARK; var w := across(q[1], eye - q[0]) * 0.055; quad([q[0] - q[1] * 0.045, w * 0.3, k], [q[0], w, minf(1.0, k * 1.6)], Color(1, 0, 0))
	im.surface_end()
static func across(a: Vector3, b: Vector3) -> Vector3: return a.cross(b).normalized()
func quad(a: Array, b: Array, c: Color) -> void:
	for q in [[a, -1.0], [a, 1.0], [b, 1.0], [a, -1.0], [b, 1.0], [b, -1.0]]: im.surface_set_color(c); im.surface_set_uv(Vector2(q[0][2], q[1] * 0.5 + 0.5)); im.surface_add_vertex(q[0][0] + q[0][1] * q[1])
