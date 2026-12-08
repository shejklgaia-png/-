extends SceneTree
## Native Texsta production entry, isolated from game scenes.
const UV = preload("res://sera_texture_uv.gd")

func _initialize() -> void:
    var args := OS.get_cmdline_user_args()
    if args.size() != 2:
        push_error("Expected job.json and result.json")
        quit(2)
        return
    var parsed = JSON.parse_string(FileAccess.get_file_as_string(args[0]))
    if not parsed is Dictionary or parsed.get("format") != "SERA_TEXSTA_BBMODEL_JOB_V1":
        quit(2)
        return
    var job: Dictionary = parsed
    var mesh := ArrayMesh.new()
    var authored := {}
    var expected: Array = []
    var mat := StandardMaterial3D.new()
    mat.vertex_color_use_as_albedo = true
    mat.cull_mode = BaseMaterial3D.CULL_DISABLED
    for surface in job["surfaces"]:
        var verts := PackedVector3Array()
        var normals := PackedVector3Array()
        var colors := PackedColorArray()
        var ids := PackedInt32Array()
        for row in surface["triangles"]:
            var points := PackedVector3Array()
            for p in row["p"]:
                points.append(Vector3(float(p[0]), float(p[1]), float(p[2])))
            var n := -(points[1]-points[0]).cross(points[2]-points[0]).normalized()
            var rgb: Array = row["rgb"]
            var color := Color(float(rgb[0])/255.0, float(rgb[1])/255.0, float(rgb[2])/255.0, 1.0)
            for p in points:
                verts.append(p)
                normals.append(n)
                colors.append(color)
            ids.append(int(row["face"]))
            expected.append(row)
        if verts.is_empty():
            continue
        var arrays: Array = []
        arrays.resize(Mesh.ARRAY_MAX)
        arrays[Mesh.ARRAY_VERTEX] = verts
        arrays[Mesh.ARRAY_NORMAL] = normals
        arrays[Mesh.ARRAY_COLOR] = colors
        var s := mesh.get_surface_count()
        mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
        mesh.surface_set_material(s, mat)
        authored[s] = ids
    var source := MeshInstance3D.new()
    source.mesh = mesh
    source.set_meta("texture_studio_authored_by_surface", authored)
    var result: Dictionary = {}
    # V24 face paint: actual original-face metric UV + native pack/bake;
    # no expensive global grid refinement or geometry transformation.
    var density := int(job["density"])
    while density >= 1:
        result = UV.build(source, density, true, false, false, true, false, false, false, false, false, false)
        if not result.has("error"):
            break
        if not str(result["error"]).contains("1024px"):
            break
        density = int(density / 2)
    source.free()
    if result.has("error") or not result.has("triangles") or result["triangles"].size() != expected.size():
        push_error("Native UV failed or triangle count mismatch: " + str(result.get("error", "")))
        quit(3)
        return
    var rows: Array = []
    for i in range(expected.size()):
        var t: Dictionary = result["triangles"][i]
        var original: Dictionary = expected[i]
        if int(t["authored_face"]) != int(original["face"]):
            push_error("Original face mapping mismatch")
            quit(4)
            return
        var out_uv: Array = []
        for k in range(3):
            var a: Array = original["p"][k]
            var p: Vector3 = t["p"][k]
            if p.distance_to(Vector3(float(a[0]),float(a[1]),float(a[2]))) > 0.0001:
                push_error("Original corner mapping mismatch")
                quit(4)
                return
            var uv: Vector2 = t["uv"][k]
            out_uv.append([uv.x, uv.y])
        rows.append({"face":original["face"],"keys":original["keys"],"uv":out_uv,"chart":int(t["chart"])})
    var image: Image = result["image"]
    var image_path := args[1].get_basename() + ".png"
    if image.save_png(image_path) != OK:
        quit(5)
        return
    var out := FileAccess.open(args[1], FileAccess.WRITE)
    if out == null:
        quit(5)
        return
    out.store_string(JSON.stringify({"format":"SERA_TEXSTA_NATIVE_RESULT_V1","source_sha256":job["source_sha256"],"batch":job["batch"],"engine":Engine.get_version_info(),"density":density,"side":image.get_width(),"charts":result["charts"],"mode":result["unwrap_version"],"rows":rows}))
    out.close()
    print("TEXSTA_NATIVE_OK batch=", job["batch"], " faces=", rows.size(), " side=", image.get_width(), " mode=", result["unwrap_version"])
    quit(0)
