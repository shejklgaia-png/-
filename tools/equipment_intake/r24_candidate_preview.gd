extends RefCounted
## Authoring only; actual R24 imported scene from accepted M2 pack.
const SCENE_PATH: String = "res://tools/equipment_intake/r24_model.scn"
const FlatArmor = preload("res://scripts/sera_flat_armor_shader.gd")
const Solver = preload("res://tools/modeling_studio/native_preview/torso_articulation.gd")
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
var rim: float = 0.0
var original_bone_transforms: Dictionary = {}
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
    var packed := ResourceLoader.load(SCENE_PATH,"PackedScene") as PackedScene
    if packed == null:
        return false
    model = packed.instantiate() as Node3D
    if model == null:
        return false
    nodes["Waist"].add_child(model)
    model.name = "R24IntakeCandidate"
    model.set_meta("sera_graphics_outline_category","part")
    model.hide()
    solver = Solver.new()
    if not solver.setup(model):
        return false
    collar = model.find_child("Neck_Collar",true,false) as Node3D
    for label in ["Shoulder_Socket_R","Shoulder_Socket_L"]:
        var socket := model.find_child(label,true,false) as Node3D
        if socket == null:
            return false
        sockets.append(socket)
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
    valid = true
    return true

func restore() -> void:
    if model != null:
        model.hide()
    for name in original_bone_transforms:
        var node: Node3D = nodes[name]
        node.transform = original_bone_transforms[name]
    original_bone_transforms.clear()

func relative(name: String) -> Basis:
    var node: Node3D = nodes[name]
    return Basis(rest[name]).inverse() * Basis(node.quaternion)

func apply_fit(size_pct: float, depth_pct: float, move_bones: bool, shoulder_mm: Vector3 = Vector3.ZERO, waist_mm: Vector3 = Vector3.ZERO) -> void:
    if not valid:
        return
    # Offsets are in unscaled rig-space mm; camera zoom and torso size must not amplify them.
    var waist_node: Node3D = nodes["Waist"]
    var waist_shift: Vector3 = rig_space.global_basis * Vector3(waist_mm.x,waist_mm.y,-waist_mm.z) / 1000.0 if move_bones else Vector3.ZERO
    var waist_local: Vector3 = waist_node.global_basis.inverse() * waist_shift
    model.transform = Transform3D(alignment.scaled(Vector3.ONE * BASE_FIT * clampf(size_pct,100.0,200.0)/100.0),waist_local)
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
            original_bone_transforms["Shoulder_"+suffix] = group.transform
            var anchor := Vector3(0.249*sign_x,-0.020,-0.010)
            # Positive width moves each arm outward; positive Y up, positive depth forward (-Z).
            var offset: Vector3 = rig_space.global_basis * Vector3(-sign_x*shoulder_mm.x,shoulder_mm.y,-shoulder_mm.z) / 1000.0
            group.global_position += sockets[i].to_global(anchor)-arm.global_position+offset
    if move_bones:
        var neck: Node3D = nodes["Neck"]
        original_bone_transforms["Neck"] = neck.transform
        neck.global_position = collar.to_global(Vector3(0,rim,0)) - collar.global_basis.y.normalized() * (STANDARD_DEPTH * rig_space.global_basis.y.length()) * clampf(depth_pct,-100.0,300.0)/100.0
    model.show()
