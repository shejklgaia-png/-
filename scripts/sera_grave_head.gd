extends RefCounted
## Real approved GRAVE R13 runtime geometry and Texsta transfer maps.
## Cache rigid mesh resources across combat/NEXUS/LAB/warehouse rigs.
const ROOT: String = "res://assets/grave_h05/"
const SHADER = preload("res://shaders/sera_grave_r13.gdshader")
const FIT_SCALE: float = 0.39 / 0.49732972
# Standard Head joint is at BB y=25, its mesh bottom y=25 and top y=31.
# Preserve uniform proportions; align socket centre horizontally and bottom at joint.
const SOCKET_Y: float = 0.062
const SOCKET_Z: float = 0.035
const SOURCE_PARTS: int = 59
const SOURCE_VERTICES: int = 8970
static var _pieces: Array = []
static var _textures: Dictionary = {}
# Combat always constructs the GRAVE option. Decode its largest imported map
# while the CPU builds Standard geometry/animation; no speculative scene or
# alternate loadout is constructed. Only one worker resource at a time.
static var _detail_requested: bool = false

static func begin_combat_detail_load() -> bool:
    var path := ROOT + "detail.png"
    if _detail_requested or ResourceLoader.has_cached(path) or not ResourceLoader.exists(path, "Texture2D"):
        return false
    _detail_requested = ResourceLoader.load_threaded_request(path, "Texture2D", false) == OK
    return _detail_requested

static func finish_combat_detail_load() -> Texture2D:
    if not _detail_requested:
        return null
    _detail_requested = false
    # This is the same point the old loader synchronously required the map.
    # Consume the request even if import failed; the original raw fallback remains.
    return ResourceLoader.load_threaded_get(ROOT + "detail.png") as Texture2D

static func _map(name: String) -> Texture2D:
    var warmed: Texture2D
    if name == "detail" and _detail_requested:
        warmed = finish_combat_detail_load()
    var cached: Variant = _textures.get(name)
    if cached is WeakRef:
        var tex: Texture2D = cached.get_ref() as Texture2D
        if tex != null:
            return tex
    var path: String = ROOT + name + ".png"
    var result: Texture2D = warmed
    if result == null and ResourceLoader.exists(path):
        result = ResourceLoader.load(path, "Texture2D") as Texture2D
    if result == null and FileAccess.file_exists(path):
        var img := Image.new()
        if img.load_png_from_buffer(FileAccess.get_file_as_bytes(path)) == OK:
            result = ImageTexture.create_from_image(img)
    if result != null and result.get_width() == 2048 and result.get_height() == 2048:
        _textures[name] = weakref(result)
        return result
    return null

static func _source() -> Array:
    if not _pieces.is_empty():
        return _pieces
    var meta: Variant = JSON.parse_string(FileAccess.get_file_as_string(ROOT + "mesh.json"))
    var raw: PackedByteArray = FileAccess.get_file_as_bytes(ROOT + "mesh.bin")
    if not meta is Dictionary or str(meta.get("format", "")) != "SERA_GRAVE_RUNTIME_ARRAY_V1" or (
            int(meta.get("vertex_stride", 0)) != 32 or raw.size() != SOURCE_VERTICES * 32):
        return []
    var rows: Array = meta.get("parts", [])
    var materials: Dictionary = meta.get("materials", {})
    if rows.size() != SOURCE_PARTS:
        return []
    var pieces: Array = []
    var cursor: int = 0
    var names: Dictionary = {}
    for value in rows:
        if not value is Dictionary:
            return []
        var row: Dictionary = value
        var part_name: String = str(row.get("name", ""))
        var material_id: String = str(row.get("material", ""))
        var count: int = int(row.get("vertex_count", 0))
        if part_name.is_empty() or names.has(part_name) or not materials.has(material_id) or (
                int(row.get("byte_offset", -1)) != cursor or count <= 0 or count % 3 != 0 or
                cursor + count * 32 > raw.size()):
            return []
        names[part_name] = true
        var verts := PackedVector3Array()
        var normals := PackedVector3Array()
        var uvs := PackedVector2Array()
        verts.resize(count)
        normals.resize(count)
        uvs.resize(count)
        for i in range(count):
            var b: int = cursor + i * 32
            # Blender x,y,z -> Godot -x,z,y; positive determinant.
            verts[i] = Vector3(-raw.decode_float(b), raw.decode_float(b + 8) - SOCKET_Y,
                raw.decode_float(b + 4) - SOCKET_Z) * FIT_SCALE
            normals[i] = Vector3(-raw.decode_float(b + 12), raw.decode_float(b + 20),
                raw.decode_float(b + 16)).normalized()
            uvs[i] = Vector2(raw.decode_float(b + 24), raw.decode_float(b + 28))
            if not verts[i].is_finite() or not normals[i].is_finite() or not uvs[i].is_finite():
                return []
        cursor += count * 32
        var arrays: Array = []
        arrays.resize(Mesh.ARRAY_MAX)
        arrays[Mesh.ARRAY_VERTEX] = verts
        arrays[Mesh.ARRAY_NORMAL] = normals
        arrays[Mesh.ARRAY_TEX_UV] = uvs
        var mesh := ArrayMesh.new()
        mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
        mesh.resource_name = "GRAVE_R13_" + part_name
        pieces.append({"name": part_name, "material_id": material_id,
            "material": materials[material_id], "mesh": mesh})
    if cursor != raw.size():
        return []
    _pieces = pieces
    return _pieces

static func instantiate(head: Node3D) -> Array[MeshInstance3D]:
    var result: Array[MeshInstance3D] = []
    var parts: Array = _source()
    if parts.size() != SOURCE_PARTS:
        push_warning("SERA GRAVE H05: runtime source unavailable")
        return result
    var detail: Texture2D = _map("detail")
    var bolts: Texture2D = _map("fastener")
    var age: Texture2D = _map("wear_0")
    if detail == null or bolts == null or age == null:
        push_warning("SERA GRAVE H05: required R13 maps unavailable")
        return result
    var pivot := Node3D.new()
    pivot.name = "GraveHeadE"
    for row in parts:
        var piece := MeshInstance3D.new()
        var material_id: String = str(row["material_id"])
        var spec: Dictionary = row["material"]
        var color: Array = spec["rgb"]
        var lens: bool = float(spec.get("emission", 0.0)) > 0.0
        var mat := ShaderMaterial.new()
        mat.shader = SHADER
        mat.set_shader_parameter("detail_tex", detail)
        mat.set_shader_parameter("fastener_tex", bolts)
        mat.set_shader_parameter("age_tex", age)
        mat.set_shader_parameter("base_rgb", Vector3(float(color[0]), float(color[1]), float(color[2])))
        mat.set_shader_parameter("lens_emission", float(spec.get("emission", 0.0)))
        mat.set_shader_parameter("material_kind", 0 if material_id in ["ivory", "chin_alloy", "bridge_alloy", "temple_alloy"] else 1)
        piece.name = "E_GRAVE_" + str(row["name"])
        piece.mesh = row["mesh"] as Mesh
        piece.material_override = mat
        piece.set_meta("sera_equipment_set", "E")
        piece.set_meta("sera_paint_region_id", str(row["name"]))
        piece.set_meta("sera_paint_material_id", material_id)
        piece.set_meta("sera_wear_id", "H05/" + str(row["name"]))
        piece.set_meta("sera_wear_material", 3 if lens else 0)
        piece.set_meta("sera_grave_r13", true)
        piece.set_meta("sera_grave_age", 0)
        piece.set_meta("sera_single_sided", true)
        piece.visible = false
        pivot.add_child(piece)
        result.append(piece)
    head.add_child(pivot)
    for piece in result:
        apply_wear(piece, 1)
    return result

static func apply_wear(piece: MeshInstance3D, damage_stage: int, age_stage: int = -1) -> void:
    if not is_instance_valid(piece) or piece.mesh == null:
        return
    var age: int = clampi(int(piece.get_meta("sera_grave_age", 0)), 0, 5)
    if age_stage >= 0:
        age = clampi(age_stage, 0, 5)
        if age != int(piece.get_meta("sera_grave_age", 0)):
            var texture: Texture2D = _map("wear_" + str(age))
            if texture != null:
                var candidates: Array = [piece.material_override]
                if piece.has_meta("sera_paint_original_material"):
                    candidates.append(piece.get_meta("sera_paint_original_material"))
                for candidate in candidates:
                    if candidate is ShaderMaterial:
                        (candidate as ShaderMaterial).set_shader_parameter("age_tex", texture)
                piece.set_meta("sera_grave_age", age)
    var stage: int = clampi(damage_stage, 1, 5)
    if int(piece.get_meta("sera_grave_damage_stage", 0)) == stage:
        return
    var bounds: AABB = piece.mesh.get_aabb()
    var identity: String = str(piece.get_meta("sera_wear_id", piece.name))
    var seed: float = float(posmod(identity.hash(), 997)) * 0.137
    piece.set_instance_shader_parameter("sera_wear_state", Vector4(float(stage), 1.0, seed, 0.0022))
    piece.set_instance_shader_parameter("sera_wear_material", int(piece.get_meta("sera_wear_material", 0)))
    piece.set_instance_shader_parameter("sera_wear_min", bounds.position)
    piece.set_instance_shader_parameter("sera_wear_max", bounds.end)
    piece.set_meta("sera_grave_damage_stage", stage)
