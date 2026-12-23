extends Node
## Tints whichever arm and leg (held weapons included) is farther from the
## camera, so mirrored silhouettes stay readable when they overlap. Added to the
## playable combat rig only. Seen from the front or back, the tint fades out.

const DARK := 0.33
const HAZE := 0.63
const DEPTH_MIN := 0.05
const DEPTH_FULL := 0.22
const SMOOTH_SECONDS := 0.08
const RESCAN_FRAMES := 15
const AMOUNT_STEP := 0.004
const OWNER_META := &"sera_far_owner"
const LIMB_ROOTS := {
    "Shoulder_L": ["arm", 1.0], "Shoulder_R": ["arm", -1.0],
    "Thigh_L": ["leg", 1.0], "Thigh_R": ["leg", -1.0],
    "Bird_Thigh_L": ["leg", 1.0], "Bird_Thigh_R": ["leg", -1.0],
}
const DEPTH_JOINTS := ["UpperArm", "Forearm", "Hand", "Thigh", "LowerLeg", "Foot"]

var rig: Node3D
var _limbs: Array[Dictionary] = []
var _weights := {"arm": 0.0, "leg": 0.0}
var _supported: Dictionary = {} # Shader -> bool
var _applied: Dictionary = {} # Limb root name -> last amount written
var _frame := 0

func _ready() -> void:
    rig = get_parent() as Node3D
    # After the rig has posed its joints and the game has placed the camera.
    process_priority = 100

func _process(delta: float) -> void:
    var camera := get_viewport().get_camera_3d()
    if rig == null or camera == null:
        return
    if _frame % RESCAN_FRAMES == 0:
        _scan()
    _frame += 1
    var view := camera.global_transform.affine_inverse()
    # Mean depth per limb and side, using only the leg skeleton that is shown.
    var sums := {"arm": [0.0, 0.0], "leg": [0.0, 0.0]}
    var counts := {"arm": [0, 0], "leg": [0, 0]}
    for limb in _limbs:
        if not _is_shown(limb):
            continue
        var side: int = 0 if limb.sign > 0.0 else 1
        for joint in limb.joints:
            if is_instance_valid(joint):
                sums[limb.kind][side] -= (view * joint.global_position).z
                counts[limb.kind][side] += 1
    var blend := 1.0 - exp(-delta / SMOOTH_SECONDS)
    for kind: String in _weights:
        if counts[kind][0] == 0 or counts[kind][1] == 0:
            continue
        # Positive means the left limb is the farther one.
        var gap: float = sums[kind][0] / counts[kind][0] - sums[kind][1] / counts[kind][1]
        var want := signf(gap) * smoothstep(DEPTH_MIN, DEPTH_FULL, absf(gap))
        _weights[kind] = lerpf(_weights[kind], want, blend)
    # Hundreds of meshes hang from the limbs, so write only what changed. The
    # frame after each scan writes again, for meshes shown or repainted since.
    var refresh := _frame % RESCAN_FRAMES == 2
    for limb in _limbs:
        var amount := maxf(0.0, _weights[limb.kind] * limb.sign)
        if amount < AMOUNT_STEP or amount > 1.0 - AMOUNT_STEP:
            amount = roundf(amount)
        if not refresh and absf(amount - float(_applied.get(limb.name, -1.0))) < AMOUNT_STEP:
            continue
        _applied[limb.name] = amount
        for mesh in limb.meshes:
            if is_instance_valid(mesh) and mesh.mesh != null and mesh.is_visible_in_tree():
                _tint(mesh, amount)

func _scan() -> void:
    _limbs.clear()
    for root_name: String in LIMB_ROOTS:
        var root := rig.find_child(root_name, true, false) as Node3D
        if root == null:
            continue
        var joints: Array[Node3D] = [root]
        for node in root.find_children("*", "Node3D", true, false):
            if str(node.name).trim_prefix("Bird_").get_slice("_", 0) in DEPTH_JOINTS \
                    and not node is MeshInstance3D:
                joints.append(node)
        _limbs.append({
            "name": root_name, "kind": LIMB_ROOTS[root_name][0], "sign": LIMB_ROOTS[root_name][1],
            "joints": joints,
            "meshes": root.find_children("*", "MeshInstance3D", true, false),
        })

func _is_shown(limb: Dictionary) -> bool:
    for mesh in limb.meshes:
        if is_instance_valid(mesh) and mesh.is_visible_in_tree():
            return true
    return false

## Equipment swaps and painting replace materials, so this checks on every write and
## gives the mesh its own copy before writing per-limb values into it.
func _tint(mesh: MeshInstance3D, amount: float) -> void:
    if mesh.material_override != null:
        var own := _own_material(mesh, mesh.material_override, amount)
        if own != null:
            if own != mesh.material_override:
                mesh.material_override = own
            _apply(own, amount)
        return
    for surface in range(mesh.mesh.get_surface_count()):
        var current := mesh.get_active_material(surface)
        var own := _own_material(mesh, current, amount)
        if own != null:
            if own != current:
                mesh.set_surface_override_material(surface, own)
            _apply(own, amount)

func _own_material(mesh: MeshInstance3D, material: Material, amount: float) -> Material:
    if material == null:
        return null
    if material.has_meta(OWNER_META) and material.get_meta(OWNER_META) == mesh.get_instance_id():
        return material
    if not _can_tint(material) or amount <= 0.001:
        return null
    var own := material.duplicate() as Material
    own.set_meta(OWNER_META, mesh.get_instance_id())
    var standard := own as StandardMaterial3D
    if standard != null:
        own.set_meta(&"sera_far_albedo", standard.albedo_color)
        own.set_meta(&"sera_far_energy", standard.emission_energy_multiplier)
    return own

func _can_tint(material: Material) -> bool:
    var standard := material as StandardMaterial3D
    if standard != null:
        # Transparent materials are effects, not armor.
        return standard.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED
    var shaded := material as ShaderMaterial
    if shaded == null or shaded.shader == null:
        return false
    if not _supported.has(shaded.shader):
        _supported[shaded.shader] = shaded.shader.get_shader_uniform_list().any(
            func(uniform: Dictionary) -> bool: return uniform.name == "far_amount")
    return _supported[shaded.shader]

func _apply(material: Material, amount: float) -> void:
    var shaded := material as ShaderMaterial
    if shaded != null:
        shaded.set_shader_parameter("far_amount", amount * DARK)
        shaded.set_shader_parameter("far_haze", amount * HAZE)
        return
    var standard := material as StandardMaterial3D
    var base: Color = standard.get_meta(&"sera_far_albedo")
    var dark := base.darkened(0.45).lerp(Color(0.090, 0.129, 0.184), 0.35)
    var color := base.lerp(dark, amount * DARK)
    color = color.lerp(Color(0.090, 0.129, 0.184).lerp(Color(0.439, 0.537, 0.604), 0.44), amount * HAZE * 0.75)
    color.a = base.a
    standard.albedo_color = color
    standard.emission_energy_multiplier = float(standard.get_meta(&"sera_far_energy")) \
        * (1.0 - 0.35 * amount * maxf(DARK, HAZE))
