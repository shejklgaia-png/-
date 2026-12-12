extends RefCounted
## Rigid White R9 / ARIA R8 armor, converted into Standard bone-local
## space at authoring time. One surface per material keeps paint and cel
## shading on the same paths as the other swappable equipment.
const SOURCES := {
    "WHT": "res://models/modular/white_r9.glb",
    "ARIA": "res://models/modular/aria_r8.glb",
}
const REQUIRED := {
    "WHT": ["head", "torso", "arms", "legs"],
    "ARIA": ["head", "torso", "arms", "legs", "booster"],
}
static var _templates: Dictionary = {}


static func uses_standard_legs(set_id: String) -> bool:
    return set_id == "A" or SOURCES.has(set_id)


static func _load_scene(path: String) -> Node3D:
    if ResourceLoader.exists(path, "PackedScene"):
        var scene := ResourceLoader.load(path, "PackedScene") as PackedScene
        if scene != null:
            return scene.instantiate() as Node3D
    if not FileAccess.file_exists(path):
        return null
    # Android editor may be synchronizing the project before import.
    var reader := GLTFDocument.new()
    var state := GLTFState.new()
    if reader.append_from_file(path, state) != OK:
        return null
    return reader.generate_scene(state) as Node3D


static func _read_templates(set_id: String) -> Array:
    if _templates.has(set_id):
        return _templates[set_id]
    var model := _load_scene(SOURCES[set_id])
    if model == null:
        return []
    var result: Array = []
    var found: Dictionary = {}
    for node in model.find_children("*", "MeshInstance3D", true, false):
        var mesh_node := node as MeshInstance3D
        var key := String(mesh_node.name).split("__", false)
        if key.size() != 3 or key[0] not in REQUIRED[set_id] or mesh_node.mesh == null:
            model.free()
            return []
        var material := mesh_node.get_active_material(0) as StandardMaterial3D
        if material == null or mesh_node.mesh.get_surface_count() != 1:
            model.free()
            return []
        result.append({"slot": key[0], "joint": key[1], "label": String(mesh_node.name),
            "geometry": mesh_node.mesh, "material": material})
        found[key[0]] = true
    model.free()
    if found.size() != REQUIRED[set_id].size():
        return []
    _templates[set_id] = result
    return result


static func install(rig: Node3D, register: Callable) -> bool:
    var bones: Dictionary = {}
    for candidate in (rig.get("bones") as Dictionary).values():
        if candidate is Node3D:
            bones[String(candidate.name)] = candidate
    var aria_installed := false
    for set_id: String in SOURCES:
        var parts := _read_templates(set_id)
        if parts.is_empty():
            push_warning("SERA armor: unavailable " + set_id)
            continue
        var all_present := true
        for part: Dictionary in parts:
            if not bones.has(part["joint"]):
                all_present = false
                break
        if not all_present:
            push_warning("SERA armor: Standard mount missing for " + set_id)
            continue
        for part: Dictionary in parts:
            var pivot: Node3D = bones[part["joint"]]
            var piece := MeshInstance3D.new()
            piece.name = set_id + "_" + part["label"]
            piece.mesh = part["geometry"]
            piece.material_override = part["material"]
            piece.set_meta("sera_equipment_slot", part["slot"])
            piece.set_meta("sera_equipment_set", set_id)
            piece.set_meta("sera_graphics_outline_category", "part")
            piece.set_meta("sera_paint_region_id", part["label"])
            piece.set_meta("sera_paint_material_id", "native")
            piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
            piece.visible = false
            pivot.add_child(piece)
            register.call(set_id, part["slot"], piece)
        if set_id == "ARIA":
            aria_installed = true
    return aria_installed
