extends RefCounted
## Air, sky and open deck shared by the facility worksites.
## Sky and steel share one grey family and differ in brightness only. Hue
## belongs to light: lamps, floor pools, lit windows and the furnace.
## Two meshes and one sky material; no light, texture file or CPU animation.
const SkyShader = preload("res://shaders/sera_worksite_sky.gdshader")
const GroundShader = preload("res://shaders/sera_worksite_ground.gdshader")

# Positions are stage metres. Pools: x, z, radius, strength.
const SECTIONS := {
    "LABO": {
        "zenith": "#2c3e4b", "middle": "#5f7683", "horizon": "#b8c5c9", "cloud": "#8b9da6",
        "glow": "#dde3e2", "glow_dir": Vector3(-0.80, 0.08, -1.0), "glow_strength": 0.62, "cloud_amount": 0.62,
        "steel": "#2b343b", "steel_alt": "#384249", "seam": "#171d22",
        "pool_a": Vector4(-0.7, 3.0, 24.0, 0.50), "pool_a_tint": "#b9d9e6",
        "pool_b": Vector4(0, 0, 0, 0), "pool_b_tint": "#ffffff",
        "windows": 0.55, "window_tint": "#ffdca8",
        "ambient": "#bfcbd4", "ambient_energy": 0.80, "sun": "#ffffff", "sun_energy": 1.15},
    "SMELTER": {
        "zenith": "#1c242c", "middle": "#38454f", "horizon": "#6d7b84", "cloud": "#4f5d67",
        "glow": "#95a0a5", "glow_dir": Vector3(0.75, 0.05, -1.0), "glow_strength": 0.70, "cloud_amount": 0.66,
        "steel": "#292e33", "steel_alt": "#363c41", "seam": "#16191c",
        "pool_a": Vector4(0.0, 9.0, 17.0, 0.95), "pool_a_tint": "#e8894a",
        "pool_b": Vector4(9.6, 9.0, 10.0, 0.30), "pool_b_tint": "#e2b184",
        "windows": 1.0, "window_tint": "#ffc27a",
        "ambient": "#b1bbc3", "ambient_energy": 0.72, "sun": "#eef0f0", "sun_energy": 1.05},
    "RECYCLER": {
        "zenith": "#232e37", "middle": "#495a65", "horizon": "#8c9aa2", "cloud": "#65757f",
        "glow": "#c3cbcf", "glow_dir": Vector3(-0.9, 0.05, -1.0), "glow_strength": 0.45, "cloud_amount": 0.60,
        "steel": "#293138", "steel_alt": "#353e45", "seam": "#151a1f",
        "pool_a": Vector4(0.0, 1.0, 20.0, 0.55), "pool_a_tint": "#b7cbe6",
        "pool_b": Vector4(0.0, 12.0, 9.0, 0.25), "pool_b_tint": "#ffdca0",
        "windows": 1.0, "window_tint": "#ffd694",
        "ambient": "#b8c4cc", "ambient_energy": 0.82, "sun": "#f0f4f6", "sun_energy": 1.10},
    "STORAGE": {
        "zenith": "#38434b", "middle": "#6d7b83", "horizon": "#adb7ba", "cloud": "#89959b",
        "glow": "#d3d8d7", "glow_dir": Vector3(-0.95, 0.05, -1.0), "glow_strength": 0.55, "cloud_amount": 0.74,
        "steel": "#2d3338", "steel_alt": "#3a4147", "seam": "#181c1f",
        "pool_a": Vector4(-0.4, 4.0, 22.0, 0.55), "pool_a_tint": "#e6c886",
        "pool_b": Vector4(0, 0, 0, 0), "pool_b_tint": "#ffffff",
        "windows": 0.8, "window_tint": "#ffd38a",
        "ambient": "#bac5cb", "ambient_energy": 0.78, "sun": "#f5f6f6", "sun_energy": 1.10},
}
var environment: Environment
var sun: DirectionalLight3D
var sky_material: ShaderMaterial
var ground_material: ShaderMaterial
var hazed: Array[ShaderMaterial] = []
var section: String = ""


func build_sky(target: Environment, key_light: DirectionalLight3D) -> void:
    environment = target
    sun = key_light
    sky_material = ShaderMaterial.new()
    sky_material.shader = SkyShader
    var sky := Sky.new()
    sky.sky_material = sky_material
    # The sky is a backdrop only. Ambient stays a flat colour, therefore the
    # smallest radiance map is enough and it is not refreshed per frame.
    sky.radiance_size = Sky.RADIANCE_SIZE_32
    sky.process_mode = Sky.PROCESS_MODE_QUALITY
    environment.background_mode = Environment.BG_SKY
    environment.sky = sky
    environment.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED


func build_ground(parent: Node3D) -> Node3D:
    var ground := Node3D.new()
    # Established node path: the outline pass treats it as a pure occluder.
    ground.name = "OutdoorPatchworkSteelDeck"
    ground.set_meta("sera_id_static_group", true)
    parent.add_child(ground)
    ground_material = ShaderMaterial.new()
    ground_material.shader = GroundShader
    var plane := PlaneMesh.new()
    plane.size = Vector2(430.0, 430.0)
    var multi := MultiMesh.new()
    multi.transform_format = MultiMesh.TRANSFORM_3D
    multi.mesh = plane
    multi.instance_count = 1
    multi.set_instance_transform(0, Transform3D(Basis.IDENTITY, Vector3(0.0, -0.03, 0.0)))
    var draw := MultiMeshInstance3D.new()
    draw.name = "OutdoorDeckBatch_0"
    draw.multimesh = multi
    draw.material_override = ground_material
    draw.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    draw.set_meta("sera_outline_occluder_only", true)
    draw.set_meta("sera_preserve_authored_material", true)
    ground.add_child(draw)
    return ground


func follow_haze(material: ShaderMaterial) -> void:
    if not hazed.has(material):
        hazed.append(material)
        if not section.is_empty():
            _apply_haze(material, SECTIONS[section])


func select(key: String) -> void:
    if not SECTIONS.has(key) or key == section:
        return
    section = key
    var look: Dictionary = SECTIONS[key]
    if sky_material != null:
        for label in ["zenith", "middle", "horizon", "cloud", "glow"]:
            sky_material.set_shader_parameter(label, Color(look[label]))
        sky_material.set_shader_parameter("glow_direction", look["glow_dir"])
        sky_material.set_shader_parameter("glow_strength", look["glow_strength"])
        sky_material.set_shader_parameter("cloud_amount", look["cloud_amount"])
    if environment != null:
        environment.ambient_light_color = Color(look["ambient"])
        environment.ambient_light_energy = look["ambient_energy"]
    if sun != null:
        sun.light_color = Color(look["sun"])
        sun.light_energy = look["sun_energy"]
    if ground_material != null:
        for label in ["steel", "steel_alt", "seam", "pool_a_tint", "pool_b_tint"]:
            ground_material.set_shader_parameter(label, Color(look[label]))
        ground_material.set_shader_parameter("pool_a", look["pool_a"])
        ground_material.set_shader_parameter("pool_b", look["pool_b"])
        ground_material.set_shader_parameter("haze", Color(look["horizon"]).lerp(Color(look["middle"]), 0.35))
    for material in hazed:
        _apply_haze(material, look)


func set_lanes(first: Vector4, second: Vector4) -> void:
    if ground_material != null:
        ground_material.set_shader_parameter("lane_a", first)
        ground_material.set_shader_parameter("lane_b", second)


func _apply_haze(material: ShaderMaterial, look: Dictionary) -> void:
    material.set_shader_parameter("haze_low", Color(look["horizon"]).lerp(Color(look["middle"]), 0.18))
    material.set_shader_parameter("haze_high", Color(look["middle"]).lerp(Color(look["horizon"]), 0.30))
    material.set_shader_parameter("haze", Color(look["horizon"]).lerp(Color(look["middle"]), 0.35))
    material.set_shader_parameter("window_tint", Color(look["window_tint"]))
    material.set_shader_parameter("window_amount", look["windows"])
