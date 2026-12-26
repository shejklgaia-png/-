extends SceneTree
## 塗装7区分のデータを作る道具（書き出しと梱包）。手順は README_ja.md。
##   godot --path . -s tools/paint_zones/zones.gd -- export=/作業フォルダ
##   python3 tools/paint_zones/bake.py /作業フォルダ [機体セット...]
##   godot --headless --path . -s tools/paint_zones/zones.gd -- pack=/作業フォルダ
## 武器は export-weapons= で書き出し、weapons.py で表を作る。
const OUT := "res://assets/paint_zones/"

func _initialize() -> void:
    for a in OS.get_cmdline_user_args():
        for mode: String in ["export", "export-weapons"]:
            if a.begins_with(mode + "="):
                _export.call_deferred(a.trim_prefix(mode + "="), mode == "export-weapons")
                return
        if a.begins_with("pack="):
            _pack(a.trim_prefix("pack="))
            return
    quit(1)


## 選べる全パーツの、塗装の対象になるメッシュを1つにまとめて書き出す。
func _export(dir: String, weapons: bool) -> void:
    # 実行時に読む。先に読むとオートロードがまだ無く、機体のスクリプトを解析できない。
    var paint: GDScript = load("res://scripts/sera_equipment_paint.gd")
    var catalog: GDScript = load("res://scripts/sera_prototype_catalog.gd")
    var rig: Node3D = load("res://scripts/sera_rig.gd").new()
    for flag in ["sera_static_equipment_display", "sera_nexus_static_pose_only", "sera_nexus_exhibit_selection"]:
        rig.set_meta(flag, true)
    root.add_child(rig)
    for i in 5:
        await process_frame
    var available: Dictionary = rig.equipment_handler.available
    var meshes: Array[Dictionary] = []
    var pictures := {}
    var bytes := FileAccess.open(dir.path_join("geo.bin"), FileAccess.WRITE)
    for id: String in catalog.ORDER:
        var spec: Dictionary = catalog.PROTOTYPES[id]
        var slot: String = spec["slot"]
        if catalog.is_retired(id) or slot.begins_with("weapon") != weapons:
            continue
        var family: String = spec["rig_set"]
        for mesh: MeshInstance3D in available.get(family, {}).get(slot, []):
            if not is_instance_valid(mesh) or mesh.mesh == null:
                continue
            for s in mesh.mesh.get_surface_count():
                var own := mesh.mesh.surface_get_material(s)
                var used: Material = paint.original(mesh)
                if used == null:
                    used = mesh.get_surface_override_material(s)
                if used == null:
                    used = own
                var look := _look(used)
                var picture: Texture2D = look["texture"]
                var key := ""
                if picture != null and picture.get_width() > 1:
                    key = "%s_%d" % [family, picture.get_rid().get_id() % 1000003]
                    if not pictures.has(key):
                        pictures[key] = picture.resource_path
                        var image := picture.get_image()
                        if image.is_compressed():
                            image.decompress()
                        image.convert(Image.FORMAT_RGBA8)
                        image.save_png(dir.path_join(key + ".png"))
                var arrays := mesh.mesh.surface_get_arrays(s)
                var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
                var uvs := PackedVector2Array()
                if arrays[Mesh.ARRAY_TEX_UV] != null:
                    uvs = arrays[Mesh.ARRAY_TEX_UV]
                var order := PackedInt32Array(range(points.size()))
                if arrays[Mesh.ARRAY_INDEX] != null:
                    order = arrays[Mesh.ARRAY_INDEX]
                var xyz := PackedFloat32Array()
                var uv := PackedFloat32Array()
                for i in order:
                    var p := mesh.global_transform * points[i]
                    xyz.append_array([p.x, p.y, p.z])
                    var q: Vector2 = (uvs[i] if not uvs.is_empty() else Vector2.ZERO) * look["scale"] + look["offset"]
                    uv.append_array([q.x, q.y])
                var labels: Array = mesh.get_meta("sera_r24_material_ids", [])
                meshes.append({"id": id, "slot": slot, "set": family, "joint": str(mesh.get_parent().name),
                    "mat": str(labels[s]) if s < labels.size() else (own.resource_name if own != null else ""),
                    "region": str(mesh.get_meta("sera_paint_region_id", "")), "tex": key,
                    "tint": [look["tint"].r, look["tint"].g, look["tint"].b], "glow": look["glow"],
                    "at": bytes.get_position(), "n": order.size()})
                bytes.store_buffer(xyz.to_byte_array())
                bytes.store_buffer(uv.to_byte_array())
    bytes.close()
    var file := FileAccess.open(dir.path_join("geo.json"), FileAccess.WRITE)
    file.store_string(JSON.stringify({"tex": pictures, "mesh": meshes}))
    file.close()
    print("書き出し: ", meshes.size(), " 面 / 画像 ", pictures.size())
    quit()


func _look(used: Material) -> Dictionary:
    var out := {"texture": null, "tint": Color.WHITE, "scale": Vector2.ONE, "offset": Vector2.ZERO, "glow": false}
    if used is ShaderMaterial:
        out["texture"] = used.get_shader_parameter("source_texture")
        for id in ["source_tint", "tint", "base_rgb"]:
            var value: Variant = used.get_shader_parameter(id)
            if value is Color:
                out["tint"] = value
            elif value is Vector3:
                out["tint"] = Color(value.x, value.y, value.z).linear_to_srgb()
        for id in ["scale", "offset"]:
            var value: Variant = used.get_shader_parameter("texture_uv_" + id)
            if value is Vector2:
                out[id] = value
    elif used is StandardMaterial3D:
        out["texture"] = used.albedo_texture
        out["tint"] = used.albedo_color
        out["glow"] = used.emission_enabled
        if used.emission_enabled and used.emission_texture == null:
            out["texture"] = null
            out["tint"] = used.emission
        out["scale"] = Vector2(used.uv1_scale.x, used.uv1_scale.y)
        out["offset"] = Vector2(used.uv1_offset.x, used.uv1_offset.y)
    return out


## bake.py の区分図(PNG)を、取り込み作業のいらないリソースにする。中身は無劣化のWebP。
func _pack(dir: String) -> void:
    DirAccess.make_dir_recursive_absolute(OUT)
    for name in DirAccess.get_files_at(dir.path_join("maps")):
        if name.get_extension() != "png":
            continue
        var image := Image.load_from_file(dir.path_join("maps").path_join(name))
        image.convert(Image.FORMAT_L8)
        var packed := Resource.new()
        packed.set_meta("webp", image.save_webp_to_buffer(false))
        var path := OUT + name.get_basename() + ".res"
        var error := ResourceSaver.save(packed, path)
        print(path, " ", image.get_size(), " ", error_string(error))
    quit()
