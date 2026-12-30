extends SceneTree
## renso_gate/RENSO.glb から、戦闘で使う形を作る。godot --headless --path . -s res://tools/renso/make_body.gd
## 出す物: renso_gate/renso_body.res。meta = 関節の木(名前、親、置き場所)、部品の名前と関節、箱
const GlbFile := preload("res://boss_motion/glb_file.gd")
const Book := preload("res://works_gate/works_mesh_book.gd")
const SKIP := ["EyeGlass"]

func _initialize() -> void:
	var parser := GLTFDocument.new(); var state := GLTFState.new(); state.create_animations = false
	parser.append_from_buffer(GlbFile.bytes("res://renso_gate/RENSO.glb"), "res://renso_gate", state)
	var model := parser.generate_scene(state) as Node3D
	var bones: Array = []; var parts: Array = []; var eye: Array = []
	_walk(model, "", bones, parts, eye)
	# 動かない部品は、旋回台の部品へまとめる(表の行を減らす。輪郭線の番号は部品ごとのまま)
	var rows: Array = []; var row_of := {}
	for p: Dictionary in parts:
		var joint: String = p.joint; var at: Transform3D = p.at
		if joint in ["Mount_L", "Mount_R"]:
			at = _bone(bones, joint).at * at; joint = "Turret"
		p.joint = joint; p.at = at
		if not row_of.has(joint): row_of[joint] = rows.size(); rows.append(joint)
		p.row = row_of[joint]
	print("PARTS ", parts.size(), " ROWS ", rows.size())
	var points := PackedVector3Array(); var normals := PackedVector3Array(); var colors := PackedColorArray(); var custom := PackedFloat32Array(); var order := PackedInt32Array()
	var ipoints := PackedVector3Array(); var iuv := PackedVector2Array(); var iorder := PackedInt32Array()
	var boxes: Array = []; for r in rows: boxes.append(null)
	for n in parts.size():
		var p: Dictionary = parts[n]; var mesh: Mesh = p.mesh; var at: Transform3D = p.at; var box: AABB = at * mesh.get_aabb()
		boxes[p.row] = box if boxes[p.row] == null else (boxes[p.row] as AABB).merge(box)
		for s in mesh.get_surface_count():
			var a := mesh.surface_get_arrays(s); var skin := mesh.surface_get_material(s) as StandardMaterial3D; var glow := skin.emission_enabled
			var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]; var nn: PackedVector3Array = a[Mesh.ARRAY_NORMAL]; var c: PackedColorArray = a[Mesh.ARRAY_COLOR] if a[Mesh.ARRAY_COLOR] != null else PackedColorArray(); var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV] if a[Mesh.ARRAY_TEX_UV] != null else PackedVector2Array()
			var img: Image = skin.albedo_texture.get_image() if skin.albedo_texture != null else null
			if img != null and img.is_compressed(): img.decompress()
			var first := points.size(); var ifirst := ipoints.size()
			for i in v.size():
				var tone := skin.albedo_color if not glow else Color("#ffb52a")
				if img != null and not glow: tone = img.get_pixel(clampi(int(uv[i].x * img.get_width()), 0, img.get_width() - 1), clampi(int(uv[i].y * img.get_height()), 0, img.get_height() - 1)) * skin.albedo_color
				points.append(at * v[i]); normals.append((at.basis * nn[i]).normalized()); colors.append(c[i] if not c.is_empty() else Color.WHITE)
				custom.append_array([tone.r, tone.g, tone.b, float(p.row * 2 + (1 if glow else 0))])
				ipoints.append(at * v[i]); iuv.append(Vector2(n, p.row))
			for i: int in a[Mesh.ARRAY_INDEX]: order.append(first + i); iorder.append(ifirst + i)
	var book := Book.new()
	var d := []; d.resize(Mesh.ARRAY_MAX); d[Mesh.ARRAY_VERTEX] = points; d[Mesh.ARRAY_NORMAL] = normals; d[Mesh.ARRAY_COLOR] = colors; d[Mesh.ARRAY_CUSTOM0] = custom; d[Mesh.ARRAY_INDEX] = order
	var body := ArrayMesh.new(); body.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, d, [], {}, Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	# 輪郭線の形は、向きも色も持たない。同じ場所の点を1つにして軽くする
	var seen := {}; var q := PackedVector3Array(); var w := PackedVector2Array(); var o := PackedInt32Array()
	for i in iorder:
		var key := [ipoints[i].snapped(Vector3.ONE * 0.0002), iuv[i]]
		if not seen.has(key): seen[key] = q.size(); q.append(ipoints[i]); w.append(iuv[i])
		o.append(seen[key])
	var e := []; e.resize(Mesh.ARRAY_MAX); e[Mesh.ARRAY_VERTEX] = q; e[Mesh.ARRAY_TEX_UV] = w; e[Mesh.ARRAY_INDEX] = o
	var ink := ArrayMesh.new(); ink.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, e)
	book.groups = [body] as Array[ArrayMesh]; book.ink = ink; book.group_names = ["body"]; book.group_sizes = [rows.size()]
	for b in boxes: book.boxes.append(b)
	book.names = PackedStringArray(rows); book.meta = {"bones": bones, "count": parts.size(), "eye": eye[0].mesh, "eye_joint": eye[0].joint, "eye_at": eye[0].at}
	print("BODY ", order.size() / 3, " tris ", points.size(), " verts / INK ", o.size() / 3, " tris ", q.size(), " verts  save ", ResourceSaver.save(book, "res://renso_gate/renso_body.res", ResourceSaver.FLAG_COMPRESS)); quit()

func _bone(bones: Array, key: String) -> Dictionary:
	for b: Dictionary in bones:
		if b.name == key: return b
	return {}

func _walk(node: Node, parent: String, bones: Array, parts: Array, eye: Array) -> void:
	for kid in node.get_children():
		if kid is MeshInstance3D:
			(eye if kid.name in SKIP else parts).append({"mesh": kid.mesh, "joint": parent, "at": kid.transform, "name": String(kid.name)})
			if kid.get_child_count() > 0: print("!! mesh with kids ", kid.name)
		elif kid is Node3D:
			bones.append({"name": String(kid.name), "parent": parent, "at": kid.transform}); _walk(kid, String(kid.name), bones, parts, eye)
