extends RefCounted
## Shared R24 fit and articulation controller for gameplay and authoring.
## Only position corrections are reversible; source animation rotations remain authoritative.
const R24_SCENE = preload("res://tools/equipment_intake/r24_model.scn")
const AttachmentFit = preload("res://scripts/sera_attachment_fit.gd")
const FlatArmor = preload("res://scripts/sera_flat_armor_shader.gd")
const Solver = preload("res://tools/modeling_studio/native_preview/torso_articulation.gd")
const CommonConnector = preload("res://scripts/sera_common_connector_runtime.gd")
var common_connector := CommonConnector.new()
var alignment: Basis = Basis(Vector3.UP, PI)
const BASE_FIT: float = 0.8125
const STANDARD_DEPTH: float = 0.065
var rig_space: Node3D
var model: Node3D
var solver
var nodes: Dictionary = {}
var rest: Dictionary = {}
var collar: Node3D
var sockets: Array[Node3D] = []
var socket_bind_bases: Array[Basis] = []
var rim: float = 0.0
var original_bone_positions: Dictionary = {}
var meshes: Array = []
var valid: bool = false

func setup(rig: Node3D) -> bool:
    rig_space = rig
    var bones: Dictionary = rig.get("bones")
    var bind: Dictionary = rig.get("bind_rotations")
    for uid in bones:
        var bone: Node3D = bones[uid]
        var key: String = String(bone.name)
        if key in ["Waist","Torso","Chest","Neck","Shoulder_L","Shoulder_R","UpperArm_L","UpperArm_R"]:
            nodes[key] = bone
            rest[key] = bind[uid]
    if nodes.size() != 8:
        return false
    model = R24_SCENE.instantiate() as Node3D
    if model == null:
        return false
    nodes["Waist"].add_child(model)
    model.name = "R24_M2"
    model.set_meta("sera_graphics_outline_category","part")
    model.hide()
    solver = Solver.new()
    if not solver.setup(model):
        return false
    # R25-C replacement keeps the named physical frame, and original animation.
    # A source-frame mismatch falls back atomically to all four original rings.
    if not common_connector.setup_torso(model,BASE_FIT * 1.05):
        push_warning("T03 R02: original rings retained")
    collar = model.find_child("Neck_Collar",true,false) as Node3D
    for label in ["Shoulder_Socket_R","Shoulder_Socket_L"]:
        var socket := model.find_child(label,true,false) as Node3D
        if socket == null:
            return false
        sockets.append(socket)
        socket_bind_bases.append((model.global_basis.inverse() * socket.global_basis).orthonormalized())
    if collar == null:
        return false
    var candidates: Array[Node] = collar.find_children("*","MeshInstance3D",true,false)
    if collar is MeshInstance3D:
        candidates.append(collar)
    rim = -INF
    for raw in candidates:
        var mesh := raw as MeshInstance3D
        if mesh != null and mesh.mesh != null:
            var box: AABB = collar.global_transform.affine_inverse() * mesh.global_transform * mesh.get_aabb()
            rim = maxf(rim,box.end.y)
    if is_inf(rim):
        return false
    meshes = model.find_children("*","MeshInstance3D",true,false)
    if not FlatArmor.new().apply_opaque_armor(model):
        return false
    for raw in meshes:
        var piece := raw as MeshInstance3D
        if piece == null or piece.mesh == null:
            continue
        # FlatArmor has captured the effective materials per surface.
        # Remove any node-level override that could mask these surfaces.
        piece.material_override = null
        var base_materials: Array[Material] = []
        var material_ids: Array[String] = []
        for surface in range(piece.mesh.get_surface_count()):
            base_materials.append(piece.get_surface_override_material(surface))
            var original: Material = piece.mesh.surface_get_material(surface)
            var label: String = original.resource_name if original != null else ""
            material_ids.append(("surface" if label.is_empty() else label) + "_" + str(surface))
        piece.set_meta("sera_r24_base_surfaces", base_materials)
        piece.set_meta("sera_r24_material_ids", material_ids)
    valid = true
    return true

func restore() -> void:
    restore_pose_offsets()
    if is_instance_valid(model):
        model.hide()

func restore_pose_offsets() -> void:
    for name in original_bone_positions:
        var node: Node3D = nodes[name]
        if is_instance_valid(node):
            node.position = original_bone_positions[name]
    original_bone_positions.clear()

# Transitions must capture the underlying animated pose, not the previous
# equipment-fit translation, or repeated clip switches accumulate offsets.
func source_position(node: Node3D) -> Vector3:
    var key: String = String(node.name)
    if nodes.get(key) == node and original_bone_positions.has(key):
        return original_bone_positions[key]
    return node.position

func relative(name: String) -> Basis:
    var node: Node3D = nodes[name]
    return Basis(rest[name]).inverse() * Basis(node.quaternion)

# The physical socket is the authoritative moving frame. Calibrate against
# the neutral rig once mathematically, not against the current upper-arm pose.
# V4 offsets retain their neutral axes and millimetres across all motions.
func _socket_pose_delta(i: int) -> Basis:
    var neutral: Basis = Basis(rest["Waist"]) * alignment * socket_bind_bases[i]
    var current: Basis = (rig_space.global_basis.inverse() * sockets[i].global_basis).orthonormalized()
    return (current * neutral.inverse()).orthonormalized()

func shoulder_frame(key: String, shoulder_mm: Vector3) -> Transform3D:
    var suffix: String = "L" if key == "arms_l" else "R"
    var i: int = 0 if suffix == "L" else 1
    var sign_x: float = 1.0 if i == 0 else -1.0
    var anchor := Vector3(0.249 * sign_x, -0.020, -0.010)
    var delta: Basis = _socket_pose_delta(i)
    # The legacy fit displacement is calibrated in neutral rig axes. Rotate
    # it with the actual girdle, without scaling its fitted millimetres.
    var legacy := Vector3(-sign_x * shoulder_mm.x, shoulder_mm.y, -shoulder_mm.z) / 1000.0
    var origin: Vector3 = sockets[i].to_global(anchor) + rig_space.global_basis * (delta * legacy)
    var neutral_axes: Basis = Basis(rest["Waist"]) * Basis(rest["Torso"]) * Basis(rest["Chest"]) * Basis(rest["Shoulder_" + suffix]) * Basis(rest["UpperArm_" + suffix])
    return Transform3D((delta * neutral_axes).orthonormalized(), rig_space.to_local(origin))

# A03's stationary mating ring uses the same physical socket pose delta.
func shoulder_rotation(key: String) -> Basis:
    var i: int = 0 if key == "arms_l" else 1
    if not valid or socket_bind_bases.size() != 2:
        return Basis.IDENTITY
    return (_socket_pose_delta(i) * Basis(rest["Waist"])).orthonormalized()

func apply_fit(size_pct: float, depth_pct: float, move_bones: bool, shoulder_mm: Vector3 = Vector3.ZERO, waist_mm: Vector3 = Vector3.ZERO, attachment_offsets: Dictionary = {}) -> void:
    if not valid:
        return
    restore_pose_offsets()
    # Offsets are in unscaled rig-space mm; camera zoom and torso size must not amplify them.
    var waist_node: Node3D = nodes["Waist"]
    var waist_shift: Vector3 = rig_space.global_basis * Vector3(waist_mm.x,waist_mm.y,-waist_mm.z) / 1000.0 if move_bones else Vector3.ZERO
    var waist_local: Vector3 = waist_node.global_basis.inverse() * waist_shift
    var fitted_scale: float = BASE_FIT * clampf(size_pct,100.0,200.0)/100.0
    common_connector.update_fit(fitted_scale)
    model.transform = Transform3D(alignment.scaled(Vector3.ONE * fitted_scale),waist_local)
    if move_bones:
        # Translate the upper-body assembly, including the back booster.
        # The Waist and all lower-body joints remain where animation put them.
        var torso_node: Node3D = nodes["Torso"]
        original_bone_positions["Torso"] = torso_node.position
        torso_node.global_position += waist_shift
    var ab := (alignment.inverse()*relative("Torso")*alignment).get_euler(EULER_ORDER_ZYX)
    var ch := (alignment.inverse()*relative("Chest")*alignment).get_euler(EULER_ORDER_ZYX)
    solver.set_retarget_pose(ab,ch)
    for i in range(2):
        var suffix: String = "L" if i == 0 else "R"
        var sign_x: float = 1.0 if i == 0 else -1.0
        var shoulder := (alignment.inverse()*relative("Shoulder_"+suffix)*alignment).get_euler(EULER_ORDER_YXZ)
        solver.set_shoulder(i,rad_to_deg(shoulder.z)*sign_x,-rad_to_deg(shoulder.y)*sign_x)
        if move_bones:
            var arm: Node3D = nodes["UpperArm_"+suffix]
            var group: Node3D = nodes["Shoulder_"+suffix]
            original_bone_positions["Shoulder_"+suffix] = group.position
            var key: String = "arms_" + suffix.to_lower()
            var frame: Transform3D = shoulder_frame(key, shoulder_mm)
            var local_offset: Vector3 = attachment_offsets.get(key, Vector3.ZERO)
            var socket_point: Vector3 = AttachmentFit.point(frame, local_offset)
            var plug_point: Vector3 = rig_space.to_local(arm.global_position)
            # Move the actual shoulder hierarchy: hand, weapon and its bone-driven
            # hit/FX consumers follow. Restoring the animation pose prevents drift.
            group.global_position += rig_space.global_basis * AttachmentFit.translation(socket_point, plug_point)
    if move_bones:
        var neck: Node3D = nodes["Neck"]
        original_bone_positions["Neck"] = neck.position
        neck.global_position = collar.to_global(Vector3(0,rim,0)) - collar.global_basis.y.normalized() * (STANDARD_DEPTH * rig_space.global_basis.y.length()) * clampf(depth_pct,-100.0,300.0)/100.0
    model.show()
