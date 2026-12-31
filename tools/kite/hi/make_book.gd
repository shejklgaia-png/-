extends SceneTree
## kpack.py の並び(kite_hi.bin)を、ゲームが読む1つのファイル(kite_gate/kite_hi.res)にする。
## godot --headless --path . -s res://tools/kite/hi/make_book.gd -- /tmp/hi/kite_hi.bin
const Book := preload("res://works_gate/works_mesh_book.gd")


func _initialize() -> void:
    await process_frame
    var raw := FileAccess.get_file_as_bytes(OS.get_cmdline_user_args()[0])
    var long := raw.decode_u32(0)
    var head: Dictionary = JSON.parse_string(raw.slice(4, 4 + long).get_string_from_utf8())
    var at := [4 + long]
    var take := func(bytes: int) -> PackedByteArray:
        at[0] += bytes
        return raw.slice(at[0] - bytes, at[0])
    var state := GLTFState.new()
    var reader := GLTFDocument.new()
    if reader.append_from_file("res://kite_gate/KITE.glb", state) != OK:
        quit(1)
        return
    var body := reader.generate_scene(state)
    var order := {}      # 部品の番号は、ゲームが関節を数える順
    for node in body.find_children("*", "MeshInstance3D", true, false):
        order[String(node.name)] = order.size()
    var where := PackedInt32Array()
    for joint: String in head.names:
        assert(order.has(joint), joint)
        where.append(order[joint])
    body.free()
    var nv := int(head.nv)
    var points: PackedVector3Array = _vec3(take.call(nv * 12))
    var normals: PackedVector3Array = _vec3(take.call(nv * 12))
    var tint: PackedByteArray = take.call(nv * 4)
    var paint := PackedColorArray()      # 色と、部品の番号(A × 255)
    paint.resize(nv)
    for i in nv:
        paint[i] = Color8(tint[i * 4], tint[i * 4 + 1], tint[i * 4 + 2], where[tint[i * 4 + 3]])
    var index: PackedInt32Array = (take.call(int(head.ni) * 4) as PackedByteArray).to_int32_array()
    var data := []
    data.resize(Mesh.ARRAY_MAX)
    data[Mesh.ARRAY_VERTEX] = points
    data[Mesh.ARRAY_NORMAL] = normals
    data[Mesh.ARRAY_COLOR] = paint
    data[Mesh.ARRAY_INDEX] = index
    var armor := ArrayMesh.new()
    armor.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data)
    var nw := int(head.nw)
    var edge := []
    edge.resize(Mesh.ARRAY_MAX)
    edge[Mesh.ARRAY_VERTEX] = _vec3(take.call(nw * 12))
    var number := PackedVector2Array()
    for joint: float in (take.call(nw * 4) as PackedByteArray).to_float32_array():
        number.append(Vector2.ONE * float(where[int(joint)]))
    edge[Mesh.ARRAY_TEX_UV] = number
    edge[Mesh.ARRAY_INDEX] = (take.call(int(head.nk) * 4) as PackedByteArray).to_int32_array()
    var ink := ArrayMesh.new()
    ink.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, edge)
    var book := Book.new()
    book.groups = [armor] as Array[ArrayMesh]
    book.ink = ink
    book.group_names = ["armor"]
    book.group_sizes = [order.size()]
    print("書いた ", ResourceSaver.save(book, "res://kite_gate/kite_hi.res", ResourceSaver.FLAG_COMPRESS), " ", FileAccess.get_file_as_bytes("res://kite_gate/kite_hi.res").size() / 1024, "KB")
    quit()


static func _vec3(bytes: PackedByteArray) -> PackedVector3Array:
    var out := PackedVector3Array()
    var flat := bytes.to_float32_array()
    out.resize(flat.size() / 3)
    for i in out.size():
        out[i] = Vector3(flat[i * 3], flat[i * 3 + 1], flat[i * 3 + 2])
    return out
