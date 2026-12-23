extends RefCounted
## Shared cosmetic-only wear state. No combat stats, timers or shared material mutation.
## The values live on a copy of the material that belongs to the one mesh. An
## undamaged mesh needs no copy: the shader's defaults already mean "no wear".
const GRAVE_HEAD = preload("res://scripts/sera_grave_head.gd")
const SLOTS = ["head", "torso", "arms", "legs", "booster", "weapon_r", "weapon_l"]
const SHADER_PREFIX = "res://shaders/sera_fullbody_material_shading"
## Marks a material as one mesh's own copy (also read by sera_far_side.gd).
const OWNER_META := &"sera_far_owner"
const APPLIED_META := &"sera_wear_applied"

static func stage_from_hp(hp: float, maximum: float) -> int:
    var ratio: float = clampf(hp / maxf(maximum, 0.001), 0.0, 1.0)
    if ratio > 0.8:
        return 1
    if ratio > 0.6:
        return 2
    if ratio > 0.4:
        return 3
    if ratio > 0.2:
        return 4
    return 5

static func set_mesh(mesh: MeshInstance3D, damage_stage: int, age_stage: int = -1) -> void:
    if not is_instance_valid(mesh) or mesh.mesh == null:
        return
    if bool(mesh.get_meta("sera_grave_r13", false)):
        GRAVE_HEAD.apply_wear(mesh, damage_stage, age_stage)
        # Its corrosion is an authored texture, so only damage reaches the shader.
        _write(mesh, clampi(damage_stage, 1, 5), 1,
            int(mesh.get_meta("sera_wear_material", 0)), 0.0022)
        return
    if age_stage >= 0:
        mesh.set_meta("sera_wear_age", clampi(age_stage, 1, 5))
    var mat: ShaderMaterial = mesh.material_override as ShaderMaterial
    if mat == null or mat.shader == null or not mat.shader.resource_path.begins_with(SHADER_PREFIX):
        return
    var age: int = clampi(int(mesh.get_meta("sera_wear_age", 1)) if age_stage < 0 else age_stage, 1, 5)
    var profile: int = clampi(int(mesh.get_meta("sera_wear_material", 0)), 0, 3)
    _write(mesh, clampi(damage_stage, 1, 5), age, profile,
        clampf(mesh.mesh.get_aabb().size.length() / 160.0, 0.0022, 0.025))

static func _write(mesh: MeshInstance3D, stage: int, age: int, profile: int, pixel: float) -> void:
    var mat := mesh.material_override as ShaderMaterial
    if mat == null or (stage <= 1 and age <= 1 and not mat.has_meta(APPLIED_META)):
        return
    var identity: String = str(mesh.get_meta("sera_wear_id", str(mesh.get_path()) if mesh.is_inside_tree() else str(mesh.name)))
    var seed: float = float(posmod(identity.hash(), 997)) * 0.137
    var applied := [Vector4(float(stage), float(age), seed, pixel), profile]
    if mat.get_meta(APPLIED_META, []) == applied:
        return
    if mat.get_meta(OWNER_META, 0) != mesh.get_instance_id():
        mat = mat.duplicate() as ShaderMaterial
        mat.set_meta(OWNER_META, mesh.get_instance_id())
        mesh.material_override = mat
    var bounds: AABB = mesh.mesh.get_aabb()
    mat.set_shader_parameter("sera_wear_state", applied[0])
    mat.set_shader_parameter("sera_wear_material", profile)
    mat.set_shader_parameter("sera_wear_min", bounds.position)
    mat.set_shader_parameter("sera_wear_max", bounds.end)
    mat.set_meta(APPLIED_META, applied)

static func apply_player(rig: Node3D, hp: float, maximum: float) -> void:
    if not is_instance_valid(rig):
        return
    var stage: int = stage_from_hp(hp, maximum)
    for slot in SLOTS:
        for candidate in rig.call("get_equipment_visible_meshes", slot):
            var mesh: MeshInstance3D = candidate as MeshInstance3D
            set_mesh(mesh, stage)

# Explicit opt-in for authored environmental objects using the shared shader.
# Native lit materials retain lighting until their own wear adapter is authored.
static func apply_environment(root: Node, age_stage: int) -> void:
    if not is_instance_valid(root):
        return
    if root is MeshInstance3D:
        set_mesh(root as MeshInstance3D, 1, age_stage)
    for child in root.get_children():
        apply_environment(child, age_stage)
