extends Node
## パイルドライバーの見た目。GLBから作った model へ1回だけ attach() する。輪郭線(ViewEdges)はその後に足す。
## 機体は1枚にまとめてあり、部品の置き場所を毎コマの表で塗りと輪郭線へ渡す(downburst_gate/downburst_look.gd と同じ作り)。
## 塗りはここで付くので、apply_imported_character_surfaces は掛けない(まとめた形の塗りが外れる)。
const PAINT = preload("res://piledriver_gate/piledriver_paint.gdshader")
const EYE = preload("res://piledriver_gate/piledriver_eye.gdshader")
const INK = preload("res://works_gate/works_ink.gdshader")
const GROOVE := "res://textures/sera_groove_normal.png"      # 全機共通の溝の絵。入るまでは、分割線を平らに描く
const ROWS := 288
const TONES := 32
const SMALL := 0.0001

## 機体の塗りの材質
var paint := ShaderMaterial.new()
## 履帯の板1枚ぶんの長さ(m)
var pitch := 0.23

var _draw: MeshInstance3D
var _ink: MeshInstance3D
var _joints: Array[Node3D] = []
var _boxes: Array[AABB] = []
var _belts: Array[Node3D] = []
var _rows := PackedVector4Array()
var _line := ShaderMaterial.new()


## 機体に付ける。形の決まりは、GLBの Joined の extras に入っている。読めなければ null。
static func attach(model: Node3D) -> Node:
	var whole := model.find_child("Joined", true, false) as MeshInstance3D
	var ink := model.find_child("Ink", true, false) as MeshInstance3D
	if whole == null or ink == null or not whole.has_meta("extras"):
		return null
	var info: Dictionary = JSON.parse_string(whole.get_meta("extras").join)
	var look: Node = load("res://piledriver_gate/piledriver_look.gd").new()
	look.name = "ViewLook"
	look._build(model, whole, ink, info)
	model.add_child(look)
	return look


func _init() -> void:
	process_priority = 990      # 関節が決まった後、輪郭線の処理の前


func _build(model: Node3D, whole: MeshInstance3D, ink: MeshInstance3D, info: Dictionary) -> void:
	_draw = whole
	_ink = ink
	pitch = info.pitch
	for joint: String in info.joints:
		_joints.append(model.find_child(joint, true, false))
	for side: String in ["L", "R"]:
		for k in 4:
			_belts.append(model.find_child("Blt%s%d" % [side, k], true, false))
	for box: Array in info.boxes:
		var low := Vector3(box[0][0], box[0][1], box[0][2])
		_boxes.append(AABB(low, Vector3(box[1][0], box[1][1], box[1][2]) - low))
	_rows.resize(ROWS)
	var tones := PackedVector3Array()
	for tone: Array in info.tones:
		tones.append(Vector3(tone[0], tone[1], tone[2]))
	tones.resize(TONES)
	var lamps := PackedFloat32Array(info.lamps)
	lamps.resize(TONES)
	paint.shader = PAINT
	paint.set_shader_parameter("tones", tones)
	paint.set_shader_parameter("lamps", lamps)
	if ResourceLoader.exists(GROOVE):
		paint.set_shader_parameter("groove_map", load(GROOVE))
		paint.set_shader_parameter("groove_on", true)
	_line.shader = INK
	_draw.name = "ViewJoined"
	_draw.material_override = paint
	_draw.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_draw.set_meta(&"sera_welded", true)      # 輪郭線の写しは作らせない
	_ink.name = "ViewInk"
	_ink.layers = 0      # 画面には描かない
	_ink.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ink.set_meta(&"sera_id_parts", info.ids.size())
	_ink.set_meta(&"sera_id_paint", _line)
	_ink.set_meta(&"sera_id_live_box", true)
	var glass := ShaderMaterial.new()
	glass.shader = EYE
	for joint: String in ["Head", "Ant"]:      # 目のガラスは、奥の光を見る向きから計算する別の塗り。関節の下へ移す
		var pane := model.find_child("Lens_" + joint, true, false) as MeshInstance3D
		pane.get_parent().remove_child(pane)
		pane.owner = null
		model.find_child(joint, true, false).add_child(pane)
		pane.material_override = glass
		pane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pane.set_meta("sera_no_view_edges", true)


## 履帯を、左右それぞれ進んだ距離(m)まで送る。板の送り4こまのうち、1つだけを出す
func roll(left: float, right: float) -> void:
	for i in 8:
		var at := left if i < 4 else right
		_belts[i].scale = Vector3.ONE * (1.0 if int(floorf(fposmod(at, pitch) / pitch * 4.0)) % 4 == i % 4 else SMALL)


func _process(_delta: float) -> void:
	settle()


## 今の関節の置き場所を、塗りと輪郭線へ渡す
func settle() -> void:
	var back := _draw.global_transform.affine_inverse()
	var whole := AABB()
	for i in _joints.size():
		var at := back * _joints[i].global_transform
		var x := at.basis.x
		var y := at.basis.y
		var z := at.basis.z
		var o := at.origin
		_rows[i * 3] = Vector4(x.x, y.x, z.x, o.x)
		_rows[i * 3 + 1] = Vector4(x.y, y.y, z.y, o.y)
		_rows[i * 3 + 2] = Vector4(x.z, y.z, z.z, o.z)
		var box := at * _boxes[i]
		whole = box if i == 0 else whole.merge(box)
	_draw.custom_aabb = whole
	_ink.custom_aabb = whole
	# 戦闘以外の場面の輪郭線は、置き場所が変わった物だけを描き直す。関節だけが動いた時も描き直させる
	_ink.position.x = 0.00002 if _ink.position.x == 0.0 else 0.0
	paint.set_shader_parameter("joint_rows", _rows)
	_line.set_shader_parameter("joint_rows", _rows)
