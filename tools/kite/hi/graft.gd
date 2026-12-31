extends SceneTree
## KITE.glb へ部品を足した後、ハイ版の形(kite_hi.res)の部品の番号を新しい並びへ直し、足した部品の形をロー版から継ぎ足す。
## godot --headless --path . -s res://tools/kite/hi/graft.gd -- 足す前のKITE.glb
## 番号は、ゲームが関節を数える順(kite_look.gd)。装甲は色の A × 255、輪郭線は UV が番号
const HI := "res://kite_gate/kite_hi.res"
const NEW := "res://kite_gate/KITE.glb"


func _initialize() -> void:
	await process_frame
	var old := _names(_scene(OS.get_cmdline_user_args()[0]))
	var body := _scene(ProjectSettings.globalize_path(NEW))
	var now := _names(body)
	var to := PackedInt32Array()
	for joint: String in old:
		assert(now.has(joint), joint)
		to.append(now.find(joint))
	var book: Resource = load(HI)
	if int(book.group_sizes[0]) != old.size():
		print("部品の数が合わない(もう直してある?) ", book.group_sizes[0], " ", old.size())
		quit(1)
		return
	var skin: Array = book.groups[0].surface_get_arrays(0)
	var edge: Array = book.ink.surface_get_arrays(0)
	var paint: PackedColorArray = skin[Mesh.ARRAY_COLOR]
	for i in paint.size():
		paint[i] = Color8(paint[i].r8, paint[i].g8, paint[i].b8, to[paint[i].a8])
	var number: PackedVector2Array = edge[Mesh.ARRAY_TEX_UV]
	for i in number.size():
		number[i] = Vector2.ONE * float(to[int(number[i].x + 0.5)])
	var points: PackedVector3Array = skin[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = skin[Mesh.ARRAY_NORMAL]
	var order: PackedInt32Array = skin[Mesh.ARRAY_INDEX]
	var line: PackedVector3Array = edge[Mesh.ARRAY_VERTEX]
	var path: PackedInt32Array = edge[Mesh.ARRAY_INDEX]
	var added := []
	for joint: String in now:
		if old.has(joint):
			continue
		added.append(joint)
		var k := now.find(joint)
		var mesh: Mesh = (body.find_child(joint, true, false) as MeshInstance3D).mesh
		for s in mesh.get_surface_count():
			var part := mesh.surface_get_arrays(s)
			var own: PackedVector3Array = part[Mesh.ARRAY_VERTEX]
			var mat := mesh.surface_get_material(s) as StandardMaterial3D
			for at: int in part[Mesh.ARRAY_INDEX]:
				path.append(line.size() + at)
			line.append_array(own)
			for v in own.size():
				number.append(Vector2.ONE * float(k))
			if mat.emission_enabled:      # 灯りは、ロー版と同じ1枚が描く
				continue
			for at: int in part[Mesh.ARRAY_INDEX]:
				order.append(points.size() + at)
			points.append_array(own)
			normals.append_array(part[Mesh.ARRAY_NORMAL])
			var c := mat.albedo_color
			for v in own.size():
				paint.append(Color8(c.r8, c.g8, c.b8, k))
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = points
	a[Mesh.ARRAY_NORMAL] = normals
	a[Mesh.ARRAY_COLOR] = paint
	a[Mesh.ARRAY_INDEX] = order
	var b := []
	b.resize(Mesh.ARRAY_MAX)
	b[Mesh.ARRAY_VERTEX] = line
	b[Mesh.ARRAY_TEX_UV] = number
	b[Mesh.ARRAY_INDEX] = path
	var armor := ArrayMesh.new()
	armor.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	var ink := ArrayMesh.new()
	ink.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, b)
	book.groups = [armor] as Array[ArrayMesh]
	book.ink = ink
	book.group_sizes = [now.size()]
	print("足した ", added, " 装甲 ", order.size() / 3, " 輪郭線 ", path.size() / 3, " 保存 ", ResourceSaver.save(book, HI, ResourceSaver.FLAG_COMPRESS))
	body.free()
	quit()


func _scene(file: String) -> Node:
	var state := GLTFState.new()
	var reader := GLTFDocument.new()
	assert(reader.append_from_file(file, state) == OK)
	return reader.generate_scene(state)


func _names(body: Node) -> Array:
	return body.find_children("*", "MeshInstance3D", true, false).map(func(n: Node) -> String: return String(n.name))
