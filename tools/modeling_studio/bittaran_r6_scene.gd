extends SceneTree
## ビットタランR6のGLBと動作の表から、ゲームが読む場面を作る。動作はR5の値をそのまま写し、砲の基部の動きだけ足してある。
## godot --headless --path . -s res://tools/modeling_studio/bittaran_r6_scene.gd -- <bittaran_r6.glb> <r6_clips.json> <telescope_r02.glb>
const OUT := "res://models/bosses/bittaran_r6_runtime.scn"
const TUBES := "res://models/bosses/bittaran_r6_telescope.scn"


func _load(path: String) -> Node:
    var file := GLTFDocument.new()
    var state := GLTFState.new()
    return file.generate_scene(state) if file.append_from_file(path, state) == OK else null


func _init() -> void:
    var a := OS.get_cmdline_user_args()
    var root := _load(a[0])
    var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(a[1]))
    root.name = "BittaranR6"
    var player: AnimationPlayer = root.find_child("AnimationPlayer", true, false)
    var shapes := AnimationLibrary.new()
    for clip: String in data:
        var motion := Animation.new()
        motion.length = maxf(float(data[clip].len), 0.001)
        motion.step = 1.0 / 60.0
        for row: Array in data[clip].tracks:
            if root.get_node_or_null(NodePath(row[0])) == null:
                push_error("missing " + str(row[0]))
            var turn: bool = row[1] == "rotation"
            var i := motion.add_track(Animation.TYPE_ROTATION_3D if turn else Animation.TYPE_POSITION_3D)
            motion.track_set_path(i, NodePath(row[0]))
            var v: Array = row[3]
            for k in (row[2] as Array).size():
                if turn:
                    motion.rotation_track_insert_key(i, row[2][k], Quaternion(v[4 * k], v[4 * k + 1], v[4 * k + 2], v[4 * k + 3]).normalized())
                else:
                    motion.position_track_insert_key(i, row[2][k], Vector3(v[3 * k], v[3 * k + 1], v[3 * k + 2]))
        shapes.add_animation(clip, motion)
    for library in player.get_animation_library_list():
        player.remove_animation_library(library)
    player.add_animation_library(&"", shapes)
    _save(root, OUT)
    _tubes(a[2])
    root.free()
    quit()


func _tubes(path: String) -> void:
    var source := _load(path)
    var root := Node3D.new()
    root.name = "BittaranTelescope"
    for joint: String in ["Shin", "Hock"]:
        for stage: String in ["Gland", "StageA", "StageB"]:
            var mesh := ArrayMesh.new()
            for part: MeshInstance3D in source.find_children("%s__%s_*" % [joint, stage], "MeshInstance3D", true, false):
                mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, part.mesh.surface_get_arrays(0))
                mesh.surface_set_name(mesh.get_surface_count() - 1, str(part.name).get_slice("_", 3))
            var node := MeshInstance3D.new()
            node.name = joint + "_" + stage
            node.mesh = mesh
            root.add_child(node)
            node.owner = root
            print(node.name, " ", mesh.get_surface_count(), " ", mesh.surface_get_name(0), " ", mesh.get_aabb())
    _save(root, TUBES)
    root.free()
    source.free()


func _save(root: Node, path: String) -> void:
    var scene := PackedScene.new()
    scene.pack(root)
    print(path, " ", ResourceSaver.save(scene, path, ResourceSaver.FLAG_COMPRESS))
