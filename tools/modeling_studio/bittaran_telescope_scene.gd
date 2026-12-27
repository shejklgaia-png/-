extends SceneTree
## モデスタの model.glb を、ゲームが読む models/bosses/bittaran_r5_telescope.scn に変える。
## godot --headless --path . -s res://tools/modeling_studio/bittaran_telescope_scene.gd -- <model.glb>
## 頂点は動かさない。同じ素材の面を1つにまとめ、UVは本体の色表のうち、その素材の平らな1点に合わせる。
const OUT := "res://models/bosses/bittaran_r5_telescope.scn"


func _init() -> void:
    var spots := _spots()
    var file := GLTFDocument.new()
    var state := GLTFState.new()
    if file.append_from_file(OS.get_cmdline_user_args()[0], state) != OK:
        push_error("model.glb が読めない")
        quit(1)
        return
    var source := file.generate_scene(state)
    var root := Node3D.new()
    root.name = "BittaranTelescope"
    var total := 0
    for joint in ["Shin", "Hock"]:
        for stage in ["Gland", "StageA", "StageB"]:
            var mesh := ArrayMesh.new()
            for part: MeshInstance3D in source.find_children("%s_%s__*" % [joint, stage], "MeshInstance3D", true, false):
                var arrays := part.mesh.surface_get_arrays(0)
                var skin := str(part.name).get_slice("__", 1)
                var uv := PackedVector2Array()
                uv.resize((arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size())
                uv.fill(spots[skin])
                var out := []
                out.resize(Mesh.ARRAY_MAX)
                out[Mesh.ARRAY_VERTEX] = arrays[Mesh.ARRAY_VERTEX]
                out[Mesh.ARRAY_NORMAL] = arrays[Mesh.ARRAY_NORMAL]
                out[Mesh.ARRAY_TEX_UV] = uv
                out[Mesh.ARRAY_INDEX] = arrays[Mesh.ARRAY_INDEX]
                mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, out)
                mesh.surface_set_name(mesh.get_surface_count() - 1, skin)
                total += (arrays[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
            var node := MeshInstance3D.new()
            node.name = joint + "_" + stage
            node.mesh = mesh
            root.add_child(node)
            node.owner = root
            print(node.name, " ", mesh.get_surface_count(), "面群 ", mesh.get_aabb())
    var scene := PackedScene.new()
    scene.pack(root)
    print("三角 ", total, " 保存 ", ResourceSaver.save(scene, OUT, ResourceSaver.FLAG_COMPRESS))
    quit()


## 素材ごとに、脚の面でいちばん広く使っている色の場所。
func _spots() -> Dictionary:
    var best := {}
    var model: Node = (load("res://models/bosses/bittaran_r5_runtime.scn") as PackedScene).instantiate()
    for part: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
        for surface in part.mesh.get_surface_count():
            var skin := part.mesh.surface_get_material(surface) as StandardMaterial3D
            var arrays := part.mesh.surface_get_arrays(surface)
            var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
            var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
            var picture := skin.albedo_texture.get_image()
            if picture.is_compressed():
                picture.decompress()
            for i in range(0, index.size(), 3):
                var a := uv[index[i]]
                var b := uv[index[i + 1]]
                var c := uv[index[i + 2]]
                var area := absf((b - a).cross(c - a)) + (10.0 if str(part.name).contains("Leg") or str(part.name).contains("Hock") else 0.0)
                if area > float(best.get(skin.resource_name, [0.0])[0]):
                    var at := (a + b + c) / 3.0
                    best[skin.resource_name] = [area, at, picture.get_pixelv(Vector2i(at.posmod(1.0) * Vector2(picture.get_size())))]
    var spots := {}
    for skin in best:
        spots[skin] = best[skin][1]
        if skin in ["Graphite", "Titanium", "Silver", "Pewter", "Amber"]:
            print(skin, " ", best[skin])
    model.free()
    return spots
