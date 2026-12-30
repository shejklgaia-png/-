extends RefCounted
## 二輪の自走砲の見た目の仕上げ。塗り(apply_imported_character_surfaces)の後、輪郭線(ViewEdges)の前に、model へ1回だけ付ける。
## 1. 筒や車輪の丸い所をなめらかに塗る。形には、平らな面は面ごとに1つの向き、丸い面だけ曲面の向きを入れてある。
##    前からの塗りは必ず面ごとの向きへ作り直すので、その1行だけを止めた塗りに替える。色、陰の段、ほかの設定はそのまま。
## 2. 床に打った杭と足の爪の輪郭線が、床の上へ透けないようにする板を足す。
const FLATTEN := "if (face_length_sq > 1e-20)"
const KEEP := "if (false)"
## 杭と爪を隠す床の板の広さ(m)
const FLOOR := Vector2(20.0, 20.0)
static var _smooth: Dictionary = {}


## 機体に付け、替えた面の数を返す。0なら、塗りの元の書き方が変わっていて、丸い所が面ごとの陰のままになっている。
static func attach(model: Node3D) -> int:
	model.add_child(_floor_mask())
	var count := 0
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		if mesh.mesh == null:
			continue
		for i in mesh.mesh.get_surface_count():
			var paint := mesh.get_active_material(i) as ShaderMaterial
			if paint == null or not paint.shader.code.contains(FLATTEN):
				continue
			if not _smooth.has(paint.shader):
				var shader := Shader.new()
				shader.code = paint.shader.code.replace(FLATTEN, KEEP)
				_smooth[paint.shader] = shader
			var round_paint: ShaderMaterial = paint.duplicate()
			round_paint.shader = _smooth[paint.shader]
			mesh.set_surface_override_material(i, round_paint)
			count += 1
	return count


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
