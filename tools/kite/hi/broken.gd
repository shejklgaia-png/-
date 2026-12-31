extends SceneTree
## ハイ版の形(kite_hi.res)を、壊れても形が残る部品(tools/kite/broken.py)に合わせて割り直す。3手で使う。
##  godot --headless --path . -s res://tools/kite/hi/broken.gd -- out 作業場所 足す前のKITE.glb      形と部品の並びを書き出す
##  python3 tools/kite/broken.py hi 作業場所 足す前のKITE.glb                                                 装甲を割り、割れた後の中身を継ぎ足す
##  godot --headless --path . -s res://tools/kite/hi/broken.gd -- in 作業場所                       kite_hi.res へ戻す
## 番号は、ゲームが関節を数える順(kite_look.gd)。装甲は色の A × 255、輪郭線は UV の X が線の番号、Y が置き場所の行
const HI := "res://kite_gate/kite_hi.res"
const NEW := "res://kite_gate/KITE.glb"


func _initialize() -> void:
	await process_frame
	var args := OS.get_cmdline_user_args()
	var book: Resource = load(HI)
	if args[0] == "out":
		var old := _names(args[2])
		assert(int(book.group_sizes[0]) == old.size(), "部品の数が合わない(もう直してある?)")
		_write(args[1] + "/hi0.bin", book.groups[0].surface_get_arrays(0), false)
		_write(args[1] + "/hi1.bin", book.ink.surface_get_arrays(0), true)
		FileAccess.open(args[1] + "/names.json", FileAccess.WRITE).store_string(JSON.stringify([old, _names(ProjectSettings.globalize_path(NEW)), ProjectSettings.globalize_path(NEW)]))
	else:
		book.groups = [_read(args[1] + "/new0.bin", false)] as Array[ArrayMesh]
		book.ink = _read(args[1] + "/new1.bin", true)
		book.group_sizes = [_names(ProjectSettings.globalize_path(NEW)).size()]
		print("保存 ", ResourceSaver.save(book, HI, ResourceSaver.FLAG_COMPRESS))
	quit()


func _names(file: String) -> Array:
	var state := GLTFState.new()
	var reader := GLTFDocument.new()
	assert(reader.append_from_file(file, state) == OK)
	var body := reader.generate_scene(state)
	var out := body.find_children("*", "MeshInstance3D", true, false).map(func(n: Node) -> String: return String(n.name))
	body.free()
	return out


func _write(path: String, a: Array, ink: bool) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	var points: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var order: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	f.store_32(points.size())
	f.store_32(order.size())
	f.store_buffer(points.to_byte_array())
	if ink:
		f.store_buffer((a[Mesh.ARRAY_TEX_UV] as PackedVector2Array).to_byte_array())
	else:
		f.store_buffer((a[Mesh.ARRAY_NORMAL] as PackedVector3Array).to_byte_array())
		var paint := PackedByteArray()
		for c: Color in a[Mesh.ARRAY_COLOR]:
			paint.append_array([c.r8, c.g8, c.b8, c.a8])
		f.store_buffer(paint)
	f.store_buffer(order.to_byte_array())


func _read(path: String, ink: bool) -> ArrayMesh:
	var f := FileAccess.open(path, FileAccess.READ)
	var many := f.get_32()
	var corners := f.get_32()
	var three := func() -> PackedVector3Array: return _vectors(f.get_buffer(many * 12).to_float32_array())
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = three.call()
	if ink:
		var flat := f.get_buffer(many * 8).to_float32_array()
		var number := PackedVector2Array()
		for i in many:
			number.append(Vector2(flat[i * 2], flat[i * 2 + 1]))
		a[Mesh.ARRAY_TEX_UV] = number
	else:
		a[Mesh.ARRAY_NORMAL] = three.call()
		var raw := f.get_buffer(many * 4)
		var paint := PackedColorArray()
		for i in many:
			paint.append(Color8(raw[i * 4], raw[i * 4 + 1], raw[i * 4 + 2], raw[i * 4 + 3]))
		a[Mesh.ARRAY_COLOR] = paint
	a[Mesh.ARRAY_INDEX] = f.get_buffer(corners * 4).to_int32_array()
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return mesh


func _vectors(flat: PackedFloat32Array) -> PackedVector3Array:
	var out := PackedVector3Array()
	for i in flat.size() / 3:
		out.append(Vector3(flat[i * 3], flat[i * 3 + 1], flat[i * 3 + 2]))
	return out
