extends MultiMeshInstance3D
## 風の向きを見せる吹き流し。床に立つ柱に付き、吸う時は送風機へ、吹く時は外へなびく。当たりは無い。
const PAINT := preload("res://downburst_gate/downburst_flags.gdshader")
const TILE := 20.0
const SPOTS := [Vector2(2.9, 3.3), Vector2(8.4, 3.9), Vector2(13.3, 3.9), Vector2(16.0, 2.4), Vector2(3.9, 8.0), Vector2(8.8, 6.3), Vector2(12.4, 6.7), Vector2(17.6, 7.7), Vector2(0.9, 11.6), Vector2(6.8, 13.8), Vector2(13.4, 11.4), Vector2(18.5, 11.3), Vector2(2.9, 16.3), Vector2(5.9, 18.7), Vector2(11.6, 16.6), Vector2(19.0, 18.7)]      # 20m四方に16本。始めから終わりまで、どこを向いても数本は見える
const CLOTH := [Color(0.90, 0.91, 0.88), Color(0.20, 0.37, 0.44)]      # 送風機の橙と離した、白と青緑
var _paint := ShaderMaterial.new()
var _clock := 0.0


func _init() -> void:
	name = "DownburstFlags"
	top_level = true
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	set_meta(&"sera_no_view_edges", true)
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	multimesh.use_colors = true
	multimesh.mesh = _shape()
	multimesh.instance_count = SPOTS.size()
	for i in SPOTS.size():
		multimesh.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(SPOTS[i].x, 0.0, SPOTS[i].y)))
		multimesh.set_instance_color(i, Color.WHITE)
		multimesh.set_instance_custom_data(i, Color(fposmod(i * 0.381966, 1.0), 0, 0, 0))
	_paint.shader = PAINT
	_paint.set_shader_parameter("tile", TILE)
	material_override = _paint


static func _shape() -> ArrayMesh:
	var t := SurfaceTool.new()
	t.begin(Mesh.PRIMITIVE_TRIANGLES)
	var quad := func(a: Vector3, b: Vector3, c: Vector3, d: Vector3, u0: float, u1: float, tint: Color) -> void:
		for v: Array in [[a, u0], [b, u0], [c, u1], [a, u0], [c, u1], [d, u1]]:
			t.set_color(tint)
			t.set_uv(Vector2(v[1], 0.0))
			t.add_vertex(v[0])
	for k in 4:                                 # 柱
		var a := TAU * k / 4.0
		var b := TAU * (k + 1) / 4.0
		var p := Vector3(cos(a), 0, sin(a)) * 0.075
		var q := Vector3(cos(b), 0, sin(b)) * 0.075
		quad.call(p, q, q + Vector3.UP * 3.75, p + Vector3.UP * 3.75, -1.0, -1.0, Color(0.30, 0.34, 0.38).lightened(0.10 * k))
	var rows := 10
	for i in rows:                              # 先が細い筒。4つの面で作る
		var u0 := float(i) / rows
		var u1 := float(i + 1) / rows
		var r0 := lerpf(0.35, 0.17, u0)
		var r1 := lerpf(0.35, 0.17, u1)
		for k in 4:
			var a := TAU * (k + 0.5) / 4.0
			var b := TAU * (k + 1.5) / 4.0
			quad.call(Vector3(cos(a) * r0, 3.6 + sin(a) * r0, 0), Vector3(cos(b) * r0, 3.6 + sin(b) * r0, 0),
				Vector3(cos(b) * r1, 3.6 + sin(b) * r1, 0), Vector3(cos(a) * r1, 3.6 + sin(a) * r1, 0), u0, u1, CLOTH[(i / 2) % 2])
	return t.commit()


## focus 風の集まる所、force は正で吸う・負で吹く、reach 届く半径、wash 機体の噴流の強さ
func draw(dt: float, centre: Vector3, focus: Vector3, force: float, reach: float, under: Vector3, wash: float) -> void:
	_clock = fposmod(_clock + dt, 600.0)
	custom_aabb = AABB(Vector3(centre.x - TILE, -1.0, centre.z - TILE), Vector3(TILE * 2.0, 8.0, TILE * 2.0))
	_paint.set_shader_parameter("centre", Vector3(centre.x, 0.0, centre.z))
	_paint.set_shader_parameter("mouth", Vector4(focus.x, focus.z, force, reach))
	_paint.set_shader_parameter("body", Vector3(under.x, under.z, wash))
	_paint.set_shader_parameter("clock", _clock)
