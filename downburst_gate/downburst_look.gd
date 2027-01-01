extends Node
## ダウンバーストの見た目。GLBから作った model へ1回だけ attach() する。輪郭線(ViewEdges)はその後に足す。
## 機体は1枚にまとめてあり、部品の置き場所を毎コマの表で塗りと輪郭線へ渡す(works_gate/works_ink.gd と同じ考え)。
## 塗りはここで付くので、apply_imported_character_surfaces は掛けない(まとめた形の塗りが外れる)。
const DemoLight = preload("res://scripts/sera_demo_light.gd")
static var PAINT := DemoLight.surface(preload("res://downburst_gate/downburst_paint.gdshader"))
const EYE = preload("res://downburst_gate/downburst_eye.gdshader")
const HALO = preload("res://downburst_gate/downburst_halo.gdshader")
const INK = preload("res://works_gate/works_ink.gdshader")
const ROWS := 288
const TONES := 32
const GLASS := 0.085
const EYE_COLORS := {
	"hot": Vector3(1.0, 0.95, 0.80),
	"lamp": Vector3(1.0, 0.62, 0.20),
	"deep": Vector3(0.90, 0.40, 0.03),
	"pale": Vector3(1.0, 0.76, 0.20),
}
const HALO_COLOR := Vector3(1.0, 0.46, 0.09)

## 目の材質。power(0で消灯)、heat、burn、flash で変える
var eyes: Array[ShaderMaterial] = []
## 機体の塗りの材質
var paint := ShaderMaterial.new()

var _draw: MeshInstance3D
var _ink: MeshInstance3D
var _joints: Array[Node3D] = []
var _boxes: Array[AABB] = []
var _rows := PackedVector4Array()
var _line := ShaderMaterial.new()
## 組ごとの x 灯り、y 斬られた時の赤み、z 焦げ。組は 0 胴、1 左の送風機、2 右の送風機、3 巨大送風機
var _now := PackedVector4Array([Vector4(1, 0, 0, 0), Vector4(1, 0, 0, 0), Vector4(1, 0, 0, 0), Vector4(1, 0, 0, 0)])
var _gone := {}
var _loose := {}                    # 外れて飛んでいる部品。関節の番号 → 置き場所と速さ
var blades: Array[String] = []      # 巨大送風機の前の羽根。撃破の時に1枚ずつ折れる
const BLADES := 8
const BLADE_FROM := 25.0            # 1枚目の羽根の端の向き(度)。羽根1枚は37度の幅
var _names: Array[String] = []
const NACELLE := ["Nac_", "Fan_", "Shield_", "Vec_", "Petal"]
const FAN := ["Big", "BigFan", "BigFan2", "Yoke", "Fin_L", "Fin_R"]


## 機体に付ける。形の決まりは、GLBの Joined の extras に入っている。読めなければ null。
static func attach(model: Node3D) -> Node:
	var whole := model.find_child("Joined", true, false) as MeshInstance3D
	var ink := model.find_child("Ink", true, false) as MeshInstance3D
	if whole == null or ink == null or not whole.has_meta("extras"):
		return null
	var info: Dictionary = JSON.parse_string(whole.get_meta("extras").join)
	var look: Node = load("res://downburst_gate/downburst_look.gd").new()
	look.name = "ViewLook"
	look._build(model, whole, ink, info)
	model.add_child(look)
	return look


func _init() -> void:
	process_priority = 990      # 関節が決まった後、輪郭線の処理の前


func _build(model: Node3D, whole: MeshInstance3D, ink: MeshInstance3D, info: Dictionary) -> void:
	_draw = whole
	_ink = ink
	var kin := PackedFloat32Array()
	for joint: String in info.joints:
		_joints.append(model.find_child(joint, true, false))
		_names.append(joint)
		var group := 3.0 if joint in FAN else 0.0
		for key: String in NACELLE:
			if joint.begins_with(key):
				group = 1.0 if joint.ends_with("_L") else 2.0
		kin.append(group)
	kin.resize(96)
	for box: Array in info.boxes:
		var low := Vector3(box[0][0], box[0][1], box[0][2])
		_boxes.append(AABB(low, Vector3(box[1][0], box[1][1], box[1][2]) - low))
	for n in BLADES:
		var blade := Node3D.new()
		blade.name = "Blade%d" % (n + 1)
		(model.find_child("BigFan", true, false) as Node3D).add_child(blade)
		blades.append(String(blade.name))
		_joints.append(blade)
		_names.append(String(blade.name))
		kin[_names.size() - 1] = 3.0
		_boxes.append(AABB())
	_split_blades(whole, false)
	_split_blades(ink, true)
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
	paint.set_shader_parameter("kin", kin)
	paint.set_shader_parameter("now", _now)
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
	for side: float in [1.0, -1.0]:
		var glass := model.find_child("EyeGlass_L" if side > 0.0 else "EyeGlass_R", true, false) as MeshInstance3D
		if glass != null:
			_eye(glass, info.eye, side)


## 巨大送風機の前の羽根8枚を、1枚ずつ別の関節に分ける。関節の番号は、塗りでは UV.x、輪郭線では UV.y に入っている
func _split_blades(node: MeshInstance3D, line: bool) -> void:
	var mesh := node.mesh as ArrayMesh
	var arrays := mesh.surface_get_arrays(0)
	var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var at: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var fan := float(_names.find("BigFan"))
	var whose := {}                          # 頂点 → 羽根(0〜7)。軸の頂点は -1
	for i in uv.size():
		if absf((uv[i].y if line else uv[i].x) - fan) < 0.5:
			whose[i] = -1
	var faces: Array[Vector3i] = []
	for i in range(0, index.size(), 3):
		if whose.has(index[i]):
			faces.append(Vector3i(index[i], index[i + 1], index[i + 2]))
	for i: int in whose:
		if Vector2(at[i].x, at[i].z).length() > 0.62:      # 軸は半径 0.56 まで
			whose[i] = int(fposmod(rad_to_deg(atan2(at[i].x, at[i].z)) - BLADE_FROM + 4.0, 360.0) / 45.0) % BLADES
	# 根元は軸の中へ埋まっているので、面のつながりをたどって決める
	var spread := true
	while spread:
		spread = false
		for f in faces:
			var n := maxi(whose[f.x], maxi(whose[f.y], whose[f.z]))
			if n >= 0 and (whose[f.x] != n or whose[f.y] != n or whose[f.z] != n):
				whose[f.x] = n
				whose[f.y] = n
				whose[f.z] = n
				spread = true
	var first := _names.find("Blade1")
	for i: int in whose:
		if whose[i] < 0:
			continue
		var joint: int = first + whose[i]
		if line:
			uv[i].y = joint
		else:
			uv[i].x = joint
			_boxes[joint] = AABB(at[i], Vector3.ZERO) if _boxes[joint].size == Vector3.ZERO and _boxes[joint].position == Vector3.ZERO else _boxes[joint].expand(at[i])
	arrays[Mesh.ARRAY_TEX_UV] = uv
	var paint_was := mesh.surface_get_material(0)
	var split := ArrayMesh.new()
	split.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	split.surface_set_material(0, paint_was)
	node.mesh = split


## 羽根 k の真ん中(世界の場所)
func blade_at(k: int) -> Vector3:
	var i := _names.find(blades[k])
	return _joints[i].global_transform * _boxes[i].get_center()


## 部品が外れて飛ぶ。床で跳ね、薄い面を下にして止まる。stay 秒の後、床へ沈んで消える(0 なら残る)
func fling(joint: String, speed: Vector3, spin: Vector3, stay := 0.0) -> void:
	var i := _names.find(joint)
	if i < 0 or _gone.has(i) or _loose.has(i):
		return
	_loose[i] = {"at": _joints[i].global_transform, "speed": speed, "spin": spin, "age": 0.0, "stay": stay, "still": false}


func _fall_apart(i: int, dt: float) -> void:
	var l: Dictionary = _loose[i]
	l.age = float(l.age) + dt
	var at: Transform3D = l.at
	var box := _boxes[i]
	var middle := at * box.get_center()
	if not l.still:
		var speed: Vector3 = l.speed
		var spin: Vector3 = l.spin
		speed.y -= 15.0 * dt
		middle += speed * dt
		if spin.length() > 0.01:
			at.basis = Basis(spin.normalized(), spin.length() * dt) * at.basis
		at.origin = middle - at.basis * box.get_center()
		var low := (at * box).position.y
		if low < 0.0:
			at.origin.y -= low
			# 薄い面を下へ向ける
			var thin := box.get_shortest_axis_index()
			var up := at.basis[thin].normalized()
			if up.y < 0.0:
				up = -up
			var lean := up.cross(Vector3.UP)
			if lean.length() > 0.02:
				at.basis = Basis(lean.normalized(), minf(up.angle_to(Vector3.UP), dt * 7.0)) * at.basis
			if speed.y < 0.0:
				speed.y = -speed.y * 0.30 if speed.y < -1.4 else 0.0
				spin *= 0.55
			speed.x *= exp(-dt * 5.0)
			speed.z *= exp(-dt * 5.0)
			spin *= exp(-dt * 9.0)
			l.still = Vector2(speed.x, speed.z).length() < 0.08 and speed.y <= 0.0 and lean.length() < 0.03
		l.speed = speed
		l.spin = spin
	elif float(l.stay) > 0.0 and float(l.age) > float(l.stay):
		at.origin.y -= dt * 0.35
		if (at * box).end.y < -0.02:
			_gone[i] = true
	l.at = at


## 組の明るさ、赤み、焦げ
func mood(group: int, axis: int, level: float) -> void:
	if absf(_now[group][axis] - level) > 0.004:
		_now[group][axis] = level
		paint.set_shader_parameter("now", _now)


func eye(key: String, level: float) -> void:
	for lens in eyes:
		lens.set_shader_parameter(key, level)


## 吹き飛んだ部品を描かない(塗りも輪郭線も)
func lose(joints: Array) -> void:
	for joint: String in joints:
		_gone[_names.find(joint)] = true


func _process(delta: float) -> void:
	var back := _draw.global_transform.affine_inverse()
	var whole := AABB()
	for i in _joints.size():
		if _gone.has(i):
			_rows[i * 3] = Vector4.ZERO
			_rows[i * 3 + 1] = Vector4.ZERO
			_rows[i * 3 + 2] = Vector4.ZERO
			continue
		if _loose.has(i):
			_fall_apart(i, delta)
		var at := back * (_joints[i].global_transform if not _loose.has(i) else _loose[i].at as Transform3D)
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


## 目のガラスを、奥の反射鏡と投光の芯を見る向きから計算する面に替え、まわりの弱いにじみを足す。
func _eye(glass: MeshInstance3D, shape: Dictionary, side: float) -> void:
	var flip := Vector3(side, 1, 1)
	var at := Vector3(shape.o[0], shape.o[1], shape.o[2])
	var u := Vector3(shape.u[0], shape.u[1], shape.u[2])
	var v := Vector3(shape.v[0], shape.v[1], shape.v[2])
	var n := Vector3(shape.n[0], shape.n[1], shape.n[2])
	var rim := PackedVector2Array()
	var middle := Vector2.ZERO
	for q: Array in shape.poly:
		rim.append(Vector2(q[0], q[1]) / GLASS)
		middle += rim[-1] / shape.poly.size()
	var edge := PackedVector3Array()
	var pane := SurfaceTool.new()
	pane.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in rim.size():
		var a := rim[i]
		var along := rim[(i + 1) % rim.size()] - a
		var out := Vector2(along.y, -along.x).normalized()
		out *= signf(out.dot(a - middle))
		edge.append(Vector3(out.x, out.y, out.dot(a)))
		if i == 0 or i == rim.size() - 1:
			continue
		for k: int in [0, i, i + 1]:
			pane.set_normal(n * flip)
			pane.set_tangent(Plane(u * flip, side))
			pane.set_uv(rim[k])
			pane.add_vertex((at + (u * rim[k].x + v * rim[k].y) * GLASS) * flip)
	glass.mesh = pane.commit()
	glass.set_meta("sera_no_view_edges", true)
	var lens := ShaderMaterial.new()
	lens.shader = EYE
	lens.set_shader_parameter("edge", edge)
	for key: String in EYE_COLORS:
		lens.set_shader_parameter(key, EYE_COLORS[key])
	glass.material_override = lens
	eyes.append(lens)
	var card := SurfaceTool.new()
	card.begin(Mesh.PRIMITIVE_TRIANGLES)
	for q: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]:
		card.set_normal(n * flip)
		card.set_uv(q)
		card.add_vertex((at - v * 0.025) * flip)
	var glow := MeshInstance3D.new()
	glow.name = "EyeHalo"
	glow.mesh = card.commit()
	glow.custom_aabb = AABB(Vector3(-1.4, -1, -0.4), Vector3(2.8, 2, 2.4))
	glow.set_meta("sera_no_view_edges", true)
	var haze := ShaderMaterial.new()
	haze.shader = HALO
	haze.render_priority = 5
	haze.set_shader_parameter("tint", HALO_COLOR)
	haze.set_shader_parameter("size", 0.46)
	glow.material_override = haze
	glass.add_child(glow)
	eyes.append(haze)
