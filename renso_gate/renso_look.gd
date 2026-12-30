extends RefCounted
## 連装砲の見た目の仕上げ。塗り(apply_imported_character_surfaces)と輪郭線(ViewEdges)の前に、model へ1回だけ付ける。
## 目は、測距儀のガラス(EyeGlass)を、奥の反射鏡と投光の芯を見る向きから計算する面に替える。
## 中心と大きさはガラスの面そのものから読む。明るさは power(0で消灯)と heat で変える。
const EYE = preload("res://renso_gate/renso_eye.gdshader")
const GLASS := "EyeGlass"
const CORNERS := 32
## 床に刺した後脚の輪郭線が、床の上へ透けないようにする板の広さ(m)
const FLOOR := Vector2(18.0, 18.0)


## 機体に付け、目の明るさを変えるための材質を返す。ガラスが無ければ null。
static func attach(model: Node3D) -> ShaderMaterial:
	model.add_child(_floor_mask())
	var glass := model.find_child(GLASS, true, false) as MeshInstance3D
	if glass == null:
		return null
	var box := glass.mesh.get_aabb()
	var middle := box.get_center()
	var radius := box.size.y * 0.5
	var pane := SurfaceTool.new()
	pane.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in CORNERS:
		for q: Vector2 in [Vector2.ZERO, Vector2.from_angle(TAU * (i + 1) / CORNERS), Vector2.from_angle(TAU * i / CORNERS)]:
			pane.set_normal(Vector3.BACK)
			pane.set_tangent(Plane(1, 0, 0, 1))
			pane.set_uv(q)
			pane.add_vertex(Vector3(middle.x + q.x * radius, middle.y + q.y * radius, box.end.z))
	glass.mesh = pane.commit()
	var paint := ShaderMaterial.new()
	paint.shader = EYE
	glass.material_override = paint
	# 輪郭線の仕組みに、目の面を拾わせない
	glass.set_meta("sera_no_view_edges", true)
	return paint


## 画面には描かず、輪郭線の計算にだけ床として入る板。機体の床(Y=0)に置く。
static func _floor_mask() -> MeshInstance3D:
	var plane := PlaneMesh.new()
	plane.size = FLOOR
	plane.material = StandardMaterial3D.new()
	var mask := MeshInstance3D.new()
	mask.name = "FloorInkMask"
	mask.mesh = plane
	mask.layers = 0
	mask.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mask.set_meta("sera_outline_occluder_only", true)
	return mask
