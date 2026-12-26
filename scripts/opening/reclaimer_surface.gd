extends RefCounted
## Reclaimer/repair GLB-only adapter. Reuse the game's exact cel and wear
## functions, replacing only the four per-instance declarations with per-material
## uniforms. No renderer limit change and no mutation of the imported resource.
## Apply before adding the grouped GLB to the scene.
const Styling = preload("res://scripts/sera_fullbody_material_preview.gd")
const Wear = preload("res://scripts/sera_surface_wear.gd")
const WearCode = preload("res://shaders/sera_surface_wear.gdshaderinc")
const TOKEN := '#include "res://shaders/sera_surface_wear.gdshaderinc"'
const LOCAL := &"opening_material_wear"
const AGE := 3
static var _variants: Dictionary = {}


static func _variant(source: Shader) -> Shader:
    if _variants.has(source):
        return _variants[source] as Shader
    if not source.code.contains(TOKEN):
        return null
    var shader := Shader.new()
    var local: String = WearCode.code.replace("instance uniform ", "uniform ")
    # Upper bound on the wear shader's edge and age masks. Outside both,
    # chip, scuff, pit, rust and streak weights are all exactly zero.
    var grain := "float grain = sera_wear_hash(vec3(uv, seed + 3.0));"
    local = local.replace(grain, """
    if (patch < 1.0 - max(0.11001 * severity, 0.11501 * age)) {
        return vec4(base, 1.0);
    }
    """ + grain)
    # One even sprinkle of equal spots reads as polka dots on a six metre hull.
    # Gather the same wear into patches, with most of a plate left clean, and
    # let the size of each fleck vary. This only ever removes from the bound above.
    local = local.replace("float rough = 1.0;", """float rough = 1.0;
    vec2 cell = floor(uv / 91.0 + 0.35 * vec2(sera_wear_hash(vec3(floor(uv.yx / 39.0), seed + 23.0))));
    float ground = smoothstep(0.52, 0.93, sera_wear_hash(vec3(cell, seed + 17.0)));
    float share = 0.10 + 1.05 * ground;
    float swell = mix(0.72, 1.75, sera_wear_hash(vec3(block, seed + 31.0)));""")
    local = local.replace("step(1.0 - (0.045+0.065*edge_bias) * severity, patch)",
        "step(1.0 - min(1.0, share + 0.45*edge_bias) * (0.045+0.065*edge_bias) * severity, patch)")
    local = local.replace("step(1.0 - age*(0.055+0.035*edge_bias+0.025*lower), patch)",
        "step(1.0 - min(1.0, share + 0.30*edge_bias) * age*(0.055+0.035*edge_bias+0.025*lower), patch)")
    local = local.replace("float dist = length((f - center) * vec2(1.0, 1.28));",
        "float dist = length((f - center) * vec2(1.0, 1.28)) * swell;")
    shader.code = source.code.replace(TOKEN, local)
    _variants[source] = shader
    return shader


static func style(actor: Node3D) -> int:
    if not is_instance_valid(actor):
        return 0
    var changed := 0
    for mesh: MeshInstance3D in actor.find_children("*", "MeshInstance3D", true, false):
        if bool(mesh.get_meta(LOCAL, false)):
            changed += 1
            continue
        if mesh.mesh == null or mesh.mesh.get_surface_count() != 1:
            continue
        Styling.apply_imported_character_surfaces(mesh)
        var original := mesh.get_active_material(0) as ShaderMaterial
        if original == null or original.shader == null:
            continue # Leave the beacon and scanner's emissive materials alone.
        var shader := _variant(original.shader)
        if shader == null:
            continue
        var local := original.duplicate() as ShaderMaterial
        local.shader = shader
        # Assign every overridden parameter of the approved palette, not just
        # tint. Keeping texture, cutout flags, culling and next_pass matters.
        for property: Dictionary in original.get_property_list():
            var label := str(property.name)
            if label.begins_with("shader_parameter/"):
                var param := label.trim_prefix("shader_parameter/")
                var value: Variant = original.get_shader_parameter(param)
                if value != null:
                    local.set_shader_parameter(param, value)
        mesh.set_surface_override_material(0, null)
        mesh.material_override = local
        mesh.set_meta(LOCAL, true)
        mesh.set_meta("sera_wear_id", "opening/" + str(mesh.name))
        mesh.set_meta("sera_wear_age", AGE)
        # Initialise even if this mesh previously had the normal instance state.
        mesh.set_meta("opening_wear_tier", -1)
        set_mesh(mesh, 1)
        changed += 1
    return changed


static func set_mesh(mesh: MeshInstance3D, damage_stage: int, age_stage: int = -1) -> void:
    if not is_instance_valid(mesh) or mesh.mesh == null:
        return
    if not bool(mesh.get_meta(LOCAL, false)):
        Wear.set_mesh(mesh, damage_stage, age_stage)
        return
    var mat := mesh.material_override as ShaderMaterial
    if mat == null:
        return
    var tier := clampi(damage_stage, 1, 5)
    var age := clampi(age_stage if age_stage >= 0 else int(mesh.get_meta("sera_wear_age", AGE)), 1, 5)
    var profile := clampi(int(mesh.get_meta("sera_wear_material", 0)), 0, 3)
    var key := tier + age * 10 + profile * 100
    if int(mesh.get_meta("opening_wear_tier", -1)) == key:
        return
    mesh.set_meta("opening_wear_tier", key)
    mesh.set_meta("sera_wear_age", age)
    # Match sera_surface_wear.gd's local-pixel and seed rules. Damage and age
    # remain separate; clearing damage never erases the pre-existing patina.
    var identity := str(mesh.get_meta("sera_wear_id"))
    var seed := float(posmod(identity.hash(), 997)) * 0.137
    var bounds := mesh.mesh.get_aabb()
    # A joined hull is six metres long. Cap the grain so that rust stays a
    # hand-sized fleck in the low film angles instead of a plate-sized blot.
    var pixel := clampf(bounds.size.length() / 160.0, 0.0022, 0.0115)
    mat.set_shader_parameter("sera_wear_state", Vector4(float(tier), float(age), seed, pixel))
    mat.set_shader_parameter("sera_wear_material", profile)
    mat.set_shader_parameter("sera_wear_min", bounds.position)
    mat.set_shader_parameter("sera_wear_max", bounds.end)
    if mesh.has_meta(&"rolling_surface"):
        mesh.get_meta(&"rolling_surface").invalidate_wear()
