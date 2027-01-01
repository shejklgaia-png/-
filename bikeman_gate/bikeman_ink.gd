extends RefCounted
## 輪郭線の番号の絵だけに使う軽い形を渡す。無い時や骨の数が合わない時は、描く形のまま線を引く。
const GlbFile = preload("res://boss_motion/glb_file.gd")
const MODEL := "res://bikeman_gate/BIKEMAN_INK.glb"


static func attach(meshes: Array[MeshInstance3D]) -> void:
    var from: Node = null
    if FileAccess.file_exists(MODEL):
        var parser := GLTFDocument.new()
        var state := GLTFState.new()
        if parser.append_from_buffer(GlbFile.bytes(MODEL), MODEL.get_base_dir(), state) == OK:
            from = parser.generate_scene(state)
    if from == null and ResourceLoader.exists(MODEL, "PackedScene"):
        from = (ResourceLoader.load(MODEL, "PackedScene") as PackedScene).instantiate()
    if from == null:
        return
    for mesh in meshes:
        var light := from.find_child(mesh.name, true, false) as MeshInstance3D
        if light != null and light.skin != null and mesh.skin != null \
                and light.skin.get_bind_count() == mesh.skin.get_bind_count():
            mesh.mesh.set_meta(&"sera_id_mesh", light.mesh)
    from.free()
