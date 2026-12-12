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
# Measured from the authored closed right fist in the White/ARIA viewer.
const RIGHT_GRIP := Vector3(0.134, -0.10925, 0.040)
# Local bind positions (metres) of the pre-fitted GLBs. Both shells use
# the same neck/head joint and symmetrical arm lengths.
const HEAD_BIND := {"Head": Vector3(0.0, 0.050, 0.0)}
const ARM_BIND := {
    "Forearm_L": Vector3(-0.255, 0.0, 0.0),
    "Hand_L": Vector3(-0.278, 0.0, 0.0),
    "Forearm_R": Vector3(0.255, 0.0, 0.0),
    "Hand_R": Vector3(0.278, 0.0, 0.0),
}
# Chest-local sockets for the White/ARIA torso and arm pairing. Keep the
# articulated shoulder and the upper arm on the same rotational center.
const SHOULDER_BIND := {
    "Shoulder_L": Vector3(-0.284, 0.160, 0.035),
    "Shoulder_R": Vector3(0.284, 0.160, 0.035),
    "UpperArm_L": Vector3.ZERO,
    "UpperArm_R": Vector3.ZERO,
}
# The GLBs store shoulder armor in the Standard clavicle's local frame,
# with the shell center 110 mm outboard of that pivot. Undo that bake
# when moving the pivot to the center of the modular shoulder.
const SHOULDER_MESH_REBASE := {
    "Shoulder_L": Vector3(0.110, 0.0, 0.0),
    "Shoulder_R": Vector3(-0.110, 0.0, 0.0),
}
static var _templates: Dictionary = {}
static var _shield_contacts: Dictionary = {}


static func uses_standard_legs(set_id: String) -> bool:
    return set_id == "A" or SOURCES.has(set_id)


static func is_modular(set_id: String) -> bool:
    return SOURCES.has(set_id)


static func set_shoulder_mesh_centers(available: Dictionary, fitted: bool) -> void:
    for set_id in SOURCES:
        var parts: Dictionary = available.get(set_id, {})
        for piece: MeshInstance3D in parts.get("arms", []):
            var joint := String(piece.get_parent().name)
            if SHOULDER_MESH_REBASE.has(joint):
                piece.position = SHOULDER_MESH_REBASE[joint] if fitted else Vector3.ZERO


static func shield_contacts(set_id: String, joint: String) -> PackedVector3Array:
    if not _shield_contacts.has(set_id):
        var by_joint: Dictionary = {}
        for name in ["Hand_L", "Forearm_L"]:
            var unique: Dictionary = {}
            for part: Dictionary in _templates.get(set_id, []):
                if part["joint"] != name:
                    continue
                var geometry: ArrayMesh = part["geometry"] as ArrayMesh
                if geometry == null:
                    continue
                var surface := geometry.surface_get_arrays(0)
                for vertex: Vector3 in surface[Mesh.ARRAY_VERTEX]:
                    # Limit support to the hand and the distal forearm.
                    if name == "Hand_L" or vertex.x <= -0.18:
                        unique[vertex] = true
            by_joint[name] = PackedVector3Array(unique.keys())
        _shield_contacts[set_id] = by_joint
    return _shield_contacts[set_id].get(joint, PackedVector3Array())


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


# Keep the handheld variants separate from SOURCES (arm/leg fit IDs).
# Distances are in the animated Standard Sword / Shield frames.
# Rear rails touch just beyond the A/B palm. Centre the shorter grip on
# the Standard fist centre (z = 0.2181), relative to the Sword pivot (-14).
const SHIELD_CONTACT := 0.262
const AMBER_GRIP := Vector3(0.0, 4.0, 14.2181) * 0.065
static var _hand_meshes: Dictionary = {}


static func install_hand_parts(sword: Node3D, shield: Node3D, register: Callable) -> void:
    _install_hand_part(sword, "weapon_r", "SERA_Sword_1000T", register)
    _install_hand_part(shield, "weapon_l", "SERA_Shield_1000T", register)


static func _install_hand_part(pivot: Node3D, slot: String, label: String, register: Callable) -> void:
    if pivot == null:
        push_warning("Missing SERA hand mount: " + slot)
        return
    if not _hand_meshes.has(label):
        var scene := _load_scene("res://models/modular/" + label + ".glb")
        if scene == null:
            push_warning("Missing SERA equipment: " + label)
            return
        var nodes := scene.find_children("*", "MeshInstance3D", true, false)
        var source := nodes.front() as MeshInstance3D if not nodes.is_empty() else null
        if source != null and source.mesh != null:
            _hand_meshes[label] = source.mesh
        scene.free()
        if not _hand_meshes.has(label):
            push_warning("Missing SERA equipment mesh: " + label)
            return
    var part := MeshInstance3D.new()
    part.name = label
    part.mesh = _hand_meshes[label]
    # Keep the emissive materials on the imported mesh, including WR04 Edge_Light.
    if slot == "weapon_r":
        # White bevel (+X) leads the three strikes. Keep local -Y pointing toward the tip.
        part.basis = Basis(Vector3.RIGHT, Vector3.BACK, Vector3.DOWN).scaled(Vector3.ONE * 1.62)
        part.position = AMBER_GRIP
    else:
        part.basis = Basis(Vector3.BACK, Vector3.RIGHT, Vector3.UP)
        part.position.y = SHIELD_CONTACT - part.mesh.get_aabb().position.z
    part.set_meta("sera_preserve_imported_mesh", true)
    part.set_meta("sera_equipment_slot", slot)
    part.set_meta("sera_equipment_set", "AMB")
    part.set_meta("sera_graphics_outline_category", "part")
    part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    part.visible = false
    pivot.add_child(part)
    register.call("AMB", slot, part)
