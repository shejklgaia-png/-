extends RefCounted
const NeonArmor = preload("res://scripts/sera_neon_armor.gd")
## SERA_PAINT_V1: profile-local paint, never mutate shared source materials.
const SLOTS = ["head", "torso", "legs", "arms", "booster", "weapon_r", "weapon_l"]
const CHANNELS = ["all", "armor", "mechanism", "lens"]
const LABELS = ["素材", "装甲", "機構", "レンズ"]
const BASE_META = "sera_paint_original_material"

static func sanitize(value: Variant) -> Dictionary:
    var out: Dictionary = {}
    if not value is Dictionary:
        return out
    for raw in value:
        if out.size() >= 4096:
            break
        var key: String = str(raw)
        var v: Variant = value[raw]
        if key.length() > 512 or key.is_empty() or not v is Dictionary:
            continue
        var c: String = str(v.get("color", ""))
        if not c.is_empty() and (c.length() != 6 or not Color.html_is_valid(c)):
            continue
        var rough: Variant = v.get("roughness", -1.0)
        var metal: Variant = v.get("metallic", -1.0)
        if not (rough is float or rough is int) or not (metal is float or metal is int):
            continue
        if not is_finite(float(rough)) or not is_finite(float(metal)):
            continue
        out[key] = {"color": c, "roughness": clampf(float(rough), -1.0, 1.0),
            "metallic": clampf(float(metal), -1.0, 1.0)}
    return out

static func original(mesh: MeshInstance3D) -> Material:
    if mesh.has_meta(BASE_META):
        return mesh.get_meta(BASE_META) as Material
    return mesh.material_override

static func is_cel(mat: Material) -> bool:
    var shader_mat: ShaderMaterial = mat as ShaderMaterial
    return shader_mat != null and shader_mat.shader != null and (
        shader_mat.shader.resource_path.begins_with("res://shaders/sera_fullbody_material_shading"))

static func channels(mesh: MeshInstance3D, mat: Material) -> Array:
    if bool(mesh.get_meta("sera_grave_r13", false)) and mat is ShaderMaterial:
        return [0]
    if is_cel(mat):
        var shader_mat: ShaderMaterial = mat as ShaderMaterial
        if mesh.has_meta("sera_paint_material_id"):
            return [0]
        if bool(shader_mat.get_shader_parameter("force_armor")):
            return [1]
        var kinds: Array = [1]
        if bool(shader_mat.get_shader_parameter("iris_palette")):
            kinds.append_array([2, 3])
        elif int(shader_mat.get_shader_parameter("material_hint")) == 2:
            kinds.append(2)
        elif int(shader_mat.get_shader_parameter("material_hint")) == 3:
            kinds.append(3)
        return kinds
    # Transparent/animated effects are never inferred from color. Explicitly
    # authored, non-FX native materials can opt in, including emissive lenses.
    if mat is StandardMaterial3D and mesh.has_meta("sera_paint_material_id"):
        return [0]
    return []

static func key_for(rig: Node3D, slot: String, set_id: String,
        mesh: MeshInstance3D, channel: int) -> String:
    var region: String = str(mesh.get_meta("sera_paint_region_id", str(rig.get_path_to(mesh))))
    var material_id: String = str(mesh.get_meta("sera_paint_material_id", CHANNELS[channel]))
    return "%s/%s/%s/%s" % [slot, set_id, region, material_id]

static func groups_for(rig: Node3D, slot: String) -> Array:
    if not is_instance_valid(rig) or not SLOTS.has(slot):
        return []
    var equipment: Variant = rig.get("equipment_handler")
    if equipment == null:
        return []
    var set_id: String = str(equipment.call("current_for", slot))
    var available: Dictionary = equipment.get("available")
    var parts: Dictionary = available.get(set_id, {})
    var groups: Dictionary = {}
    for candidate in parts.get(slot, []):
        var mesh: MeshInstance3D = candidate as MeshInstance3D
        if not is_instance_valid(mesh):
            continue
        if bool(mesh.get_meta("sera_r24_torso", false)):
            var labels: Array = mesh.get_meta("sera_r24_material_ids", [])
            for surface in range(labels.size()):
                var key: String = _r24_surface_key(mesh, surface)
                groups[key] = {"key": key, "label": str(mesh.name) + " / " + str(labels[surface])}
            continue
        for channel in channels(mesh, original(mesh)):
            var key: String = key_for(rig, slot, set_id, mesh, int(channel))
            if not groups.has(key):
                groups[key] = {"key": key, "label": str(mesh.get_meta(
                    "sera_paint_region_id", str(mesh.name))) + " / " + str(mesh.get_meta(
                    "sera_paint_material_id", LABELS[channel]))}
    var result: Array = groups.values()
    result.sort_custom(func(a, b): return str(a["key"]) < str(b["key"]))
    return result

static func apply_to_rig(rig: Node3D, only_slot: String = "") -> void:
    if not is_instance_valid(rig) or bool(rig.get_meta("sera_screening_only", false)):
        return
    var equipment: Variant = rig.get("equipment_handler")
    var save: Node = rig.get_node_or_null("/root/SeraSave")
    if equipment == null or save == null:
        return
    var settings: Dictionary = save.call("get_equipment_paint")
    var available: Dictionary = equipment.get("available")
    var seen: Dictionary = {}
    for raw_set in available:
        var set_id: String = str(raw_set)
        var parts: Dictionary = available[raw_set]
        for slot in SLOTS:
            if (not only_slot.is_empty() and slot != only_slot) or (
                    set_id != str(equipment.call("current_for", slot))):
                continue
            for candidate in parts.get(slot, []):
                var mesh: MeshInstance3D = candidate as MeshInstance3D
                if not is_instance_valid(mesh) or seen.has(mesh.get_instance_id()):
                    continue
                seen[mesh.get_instance_id()] = true
                _apply_mesh(rig, slot, set_id, mesh, settings)
                if set_id == NeonArmor.SET:
                    NeonArmor.refresh_coat(mesh)

static func _apply_mesh(rig: Node3D, slot: String, set_id: String,
        mesh: MeshInstance3D, settings: Dictionary) -> void:
    if bool(mesh.get_meta("sera_r24_torso", false)):
        _apply_r24_surfaces(mesh, settings)
        return
    var base: Material = original(mesh)
    var allowed: Array = channels(mesh, base)
    if allowed.is_empty():
        return
    var edits: Dictionary = {}
    for channel in allowed:
        var key: String = key_for(rig, slot, set_id, mesh, int(channel))
        if settings.has(key):
            edits[channel] = settings[key]
    if edits.is_empty():
        if mesh.has_meta(BASE_META):
            mesh.material_override = base
            mesh.remove_meta(BASE_META)
        return
    if not mesh.has_meta(BASE_META):
        mesh.set_meta(BASE_META, base)
        mesh.material_override = base.duplicate() as Material
    var local: Material = mesh.material_override
    if bool(mesh.get_meta("sera_grave_r13", false)) and local is ShaderMaterial:
        var grave: ShaderMaterial = local as ShaderMaterial
        var edit: Dictionary = edits.get(0, {})
        var color_text: String = str(edit.get("color", ""))
        grave.set_shader_parameter("paint_all", Color(0, 0, 0, 0) if color_text.is_empty() else Color.html(color_text))
        grave.set_shader_parameter("finish_all", Vector2(float(edit.get("roughness", -1.0)), float(edit.get("metallic", -1.0))))
    elif is_cel(base) and local is ShaderMaterial:
        var shaded: ShaderMaterial = local as ShaderMaterial
        for channel in range(CHANNELS.size()):
            var edit: Dictionary = edits.get(channel, {})
            var c: String = str(edit.get("color", ""))
            var tint: Color = Color(0, 0, 0, 0) if c.is_empty() else Color.html(c)
            shaded.set_shader_parameter("paint_" + CHANNELS[channel], tint)
            shaded.set_shader_parameter("finish_" + CHANNELS[channel], Vector2(
                float(edit.get("roughness", -1.0)), float(edit.get("metallic", -1.0))))
        var mask: Variant = mesh.get_meta("sera_paint_mask", false)
        shaded.set_shader_parameter("paint_use_mask", mask is Texture2D)
        if mask is Texture2D:
            shaded.set_shader_parameter("paint_mask", mask)
    elif local is StandardMaterial3D and base is StandardMaterial3D:
        var native: StandardMaterial3D = local as StandardMaterial3D
        var source: StandardMaterial3D = base as StandardMaterial3D
        var edit: Dictionary = edits.get(0, {})
        if bool(mesh.get_meta("sera_textured_emission_housing", false)):
            _apply_enamel_atlas(native, source, edit)
            return
        var c: String = str(edit.get("color", ""))
        var tint: Color = source.albedo_color if c.is_empty() else Color.html(c)
        tint.a = source.albedo_color.a
        native.albedo_color = tint
        native.roughness = source.roughness if float(edit.get("roughness", -1.0)) < 0.0 else float(edit["roughness"])
        native.metallic = source.metallic if float(edit.get("metallic", -1.0)) < 0.0 else float(edit["metallic"])
        if source.emission_enabled:
            native.emission = source.emission if c.is_empty() else Color.html(c)


# B09's authored PBR atlas has two uniform enamel cells in row zero.
# Keep the source alpha, remaining six cells and emission texture unchanged.
# Rebuild only the edited profile material (no shared asset mutation).
static func _apply_enamel_atlas(native: StandardMaterial3D, source: StandardMaterial3D,
        edit: Dictionary) -> void:
    native.albedo_texture = source.albedo_texture
    native.roughness_texture = source.roughness_texture
    native.metallic_texture = source.metallic_texture
    var color_text: String = str(edit.get("color", ""))
    if not color_text.is_empty() and source.albedo_texture != null:
        var image := source.albedo_texture.get_image()
        if image != null:
            if image.is_compressed():
                image.decompress()
            var cell := Vector2i(image.get_width() / 4, image.get_height() / 2)
            var tint := Color.html(color_text)
            for x in range(2):
                var origin := Vector2i(x * cell.x, 0)
                var base_color := image.get_pixelv(origin + cell / 2)
                image.fill_rect(Rect2i(origin, cell), Color(
                    base_color.r * tint.r, base_color.g * tint.g,
                    base_color.b * tint.b, base_color.a))
            image.generate_mipmaps()
            native.albedo_texture = ImageTexture.create_from_image(image)
    var rough := float(edit.get("roughness", -1.0))
    var metal := float(edit.get("metallic", -1.0))
    # The original glTF MR image uses G=roughness, B=metallic.
    # Preserve the original shader channel selectors and scalar multipliers.
    if (rough >= 0.0 or metal >= 0.0) and source.roughness_texture != null:
        var mr := source.roughness_texture.get_image()
        if mr != null:
            if mr.is_compressed():
                mr.decompress()
            var cell := Vector2i(mr.get_width() / 4, mr.get_height() / 2)
            for x in range(2):
                var origin := Vector2i(x * cell.x, 0)
                var value := mr.get_pixelv(origin + cell / 2)
                if rough >= 0.0:
                    value.g = clampf(rough / maxf(source.roughness, 0.001), 0.0, 1.0)
                if metal >= 0.0:
                    value.b = clampf(metal / maxf(source.metallic, 0.001), 0.0, 1.0)
                mr.fill_rect(Rect2i(origin, cell), value)
            mr.generate_mipmaps()
            var tex := ImageTexture.create_from_image(mr)
            native.roughness_texture = tex
            native.metallic_texture = tex


# R24 uses per-surface flat armor shaders rather than the palette shader.
# Preserve the original shared shader material; duplicate only painted surfaces.
static func _r24_surface_key(mesh: MeshInstance3D, surface: int) -> String:
    var labels: Array = mesh.get_meta("sera_r24_material_ids", [])
    return "torso/C/%s/%s" % [str(mesh.get_meta("sera_paint_region_id", mesh.name)), str(labels[surface])]

static func _apply_r24_surfaces(mesh: MeshInstance3D, settings: Dictionary) -> void:
    var bases: Array = mesh.get_meta("sera_r24_base_surfaces", [])
    var labels: Array = mesh.get_meta("sera_r24_material_ids", [])
    for surface in range(mini(bases.size(), labels.size())):
        var base := bases[surface] as ShaderMaterial
        if base == null:
            continue
        var edit: Dictionary = settings.get(_r24_surface_key(mesh, surface), {})
        if edit.is_empty():
            mesh.set_surface_override_material(surface, base)
            continue
        var local := base.duplicate() as ShaderMaterial
        var c: String = str(edit.get("color", ""))
        var tint: Color = base.get_shader_parameter("tint")
        if not c.is_empty():
            var alpha: float = tint.a
            tint = Color.html(c)
            tint.a = alpha
        local.set_shader_parameter("tint", tint)
        var rough: float = float(edit.get("roughness", -1.0))
        var metal: float = float(edit.get("metallic", -1.0))
        local.set_shader_parameter("rough", base.get_shader_parameter("rough") if rough < 0.0 else rough)
        local.set_shader_parameter("metal", base.get_shader_parameter("metal") if metal < 0.0 else metal)
        mesh.set_surface_override_material(surface, local)
