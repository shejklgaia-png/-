extends RefCounted
## Shared cosmetic-only wear state. No combat stats, timers or shared material mutation.
const SLOTS = ["head", "torso", "arms", "legs", "booster", "weapon_r", "weapon_l"]
const SHADER_PREFIX = "res://shaders/sera_fullbody_material_shading"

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
    var mat: ShaderMaterial = mesh.material_override as ShaderMaterial
    if mat == null or mat.shader == null or not mat.shader.resource_path.begins_with(SHADER_PREFIX):
        return
    var age: int = clampi(int(mesh.get_meta("sera_wear_age", 1)) if age_stage < 0 else age_stage, 1, 5)
    var profile: int = clampi(int(mesh.get_meta("sera_wear_material", 0)), 0, 3)
    var seed: float = float(posmod(str(mesh.get_path()).hash(), 997)) * 0.137
    var pixel: float = clampf(mesh.mesh.get_aabb().size.length() / 160.0, 0.0022, 0.025)
    var state := Vector4(float(clampi(damage_stage, 1, 5)), float(age), seed, pixel)
    if mesh.get_meta("sera_wear_applied_state", Vector4.ZERO) != state or int(mesh.get_meta("sera_wear_applied_profile", -1)) != profile:
        mesh.set_instance_shader_parameter("sera_wear_state", state)
        mesh.set_instance_shader_parameter("sera_wear_material", profile)
        mesh.set_meta("sera_wear_applied_state", state)
        mesh.set_meta("sera_wear_applied_profile", profile)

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
