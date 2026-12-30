extends RefCounted
## 二段の工事床の見た目。STAGE_TWO_DECK.glb から作った節へ1回だけ dress() する。歩ける形は piledriver_map.gd の式で決まり、この絵とは別に持つ。
const PAINT = preload("res://piledriver_gate/piledriver_stage.gdshader")
const TONES := 64


static func dress(stage: Node3D) -> bool:
	var near := stage.find_child("Stage", true, false) as MeshInstance3D
	var far := stage.find_child("Far", true, false) as MeshInstance3D
	if near == null or far == null or not near.has_meta("extras"):
		return false
	var info: Dictionary = JSON.parse_string(near.get_meta("extras").paint)
	var tones := PackedVector3Array()
	for tone: Array in info.tones:
		tones.append(Vector3(tone[0], tone[1], tone[2]))
	tones.resize(TONES)
	var lamps := PackedFloat32Array(info.lamps)
	lamps.resize(TONES)
	var paint := ShaderMaterial.new()
	paint.shader = PAINT
	paint.set_shader_parameter("tones", tones)
	paint.set_shader_parameter("lamps", lamps)
	for part: MeshInstance3D in [near, far]:
		part.material_override = paint
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	near.name = "M_Stage"
	far.name = "M_far_ground"      # 名前に ground が入る物は、輪郭線の処理が床として扱う
	return true
