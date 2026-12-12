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
# Metres in the immediate parent frame, measured from H06/T04/A04/L05
# and H07/T05/A05/L06/B04. These nine masters have identical mating pivots.
# The game merges the authored elbow extension and the knee with the
# adjacent articulated links. The mesh positions use the same roots.
const HEAD_BIND := {
    "Head": Vector3(0.0, 0.03640613, 0.0),
}
const TORSO_BIND := {
    "Torso": Vector3(0.0, 0.14720738, -0.0189945),
    "Chest": Vector3(0.0, 0.13296151, 0.0063315),
    "Neck": Vector3(0.0, 0.24059701, 0.0316575),
}
const ARM_BIND := {
    "Forearm_L": Vector3(-0.2443326, 0.0, 0.0),
    "Hand_L": Vector3(-0.26908876, 0.0, 0.0),
    "Forearm_R": Vector3(0.2443326, 0.0, 0.0),
    "Hand_R": Vector3(0.26908876, 0.0, 0.0),
}
const LEG_BIND := {
    "Waist": Vector3(0.0, 1.05102907, 0.0),
    "Thigh_L": Vector3(-0.17411626, -0.00474863, 0.0),
    "LowerLeg_L": Vector3(0.0, -0.24376277, 0.03482325),
    "Foot_L": Vector3(0.0, -0.56825216, 0.03324038),
    "Thigh_R": Vector3(0.17411626, -0.00474863, 0.0),
    "LowerLeg_R": Vector3(0.0, -0.24376277, 0.03482325),
    "Foot_R": Vector3(0.0, -0.56825216, 0.03324038),
}
const SHOULDER_BIND := {
    "Shoulder_L": Vector3(-0.26434014, 0.15037313, 0.075978),
    "UpperArm_L": Vector3.ZERO,
    "Shoulder_R": Vector3(0.26434014, 0.15037313, 0.075978),
    "UpperArm_R": Vector3.ZERO,
}
const BACK_SOCKET := Vector3(0.0, 0.09180675, 0.20893951)
# A modular arm on a standard torso keeps the standard hanger and clearance.
const LEGACY_SHOULDER_MESH_OFFSET := {
    "Shoulder_L": Vector3(-0.110, 0.0, 0.0),
    "Shoulder_R": Vector3(0.110, 0.0, 0.0),
}
# Front mating faces of the legacy packs and the contact plane of the
# original ARIA mount. A/B share the same authored BoosterBody geometry.
const STOCK_BOOSTER_FIT_SCALE := 0.70
const STOCK_BOOSTER_FACE := Vector3(0.0, 0.00655, 0.2587)
const BST_STANDARD_FACE := Vector3(0.0, 0.156, 0.192)
const BACK_CONTACT := Vector3(0.0, BACK_SOCKET.y, 0.143)

const SLOT_BIND := {"head": HEAD_BIND, "torso": TORSO_BIND, "arms": ARM_BIND, "legs": LEG_BIND}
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
            if LEGACY_SHOULDER_MESH_OFFSET.has(joint):
                piece.position = Vector3.ZERO if fitted else LEGACY_SHOULDER_MESH_OFFSET[joint]
                piece.basis = Basis.IDENTITY


static func fit_shoulder_covers(parts: Array, arms: String, torso: String) -> void:
    # The covers sit over the common pivot, but the inherited legacy yaw
    # swings their rear edges into the backpack. Follow lift and roll only.
    var wide_collar := arms == "WHT" and torso == "ARIA"
    var clearance := 0.036 if wide_collar else 0.020
    var depth := -0.020 if wide_collar else 0.0
    for piece: MeshInstance3D in parts:
        var shoulder := piece.get_parent_node_3d()
        var joint := String(shoulder.name)
        if not LEGACY_SHOULDER_MESH_OFFSET.has(joint):
            continue
        var angles := shoulder.quaternion.get_euler()
        angles.y = 0.0
        var from_chest := shoulder.basis.inverse()
        var side := -1.0 if joint.ends_with("_L") else 1.0
        piece.position = from_chest * Vector3(side * clearance, 0.0, depth)
        piece.basis = from_chest * Basis.from_euler(angles)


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
        var rear: Node3D
        if set_id == "ARIA":
            rear = Node3D.new()
            rear.name = "BOOSTER_ARIA"
            rear.position = BACK_SOCKET
            (bones["Chest"] as Node3D).add_child(rear)
        for part: Dictionary in parts:
            var pivot: Node3D = rear if part["slot"] == "booster" else bones[part["joint"]]
            var piece := MeshInstance3D.new()
            piece.name = set_id + "_" + part["label"]
            piece.mesh = part["geometry"]
            piece.position = LEGACY_SHOULDER_MESH_OFFSET.get(part["joint"], Vector3.ZERO)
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
