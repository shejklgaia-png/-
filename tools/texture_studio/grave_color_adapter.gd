extends RefCounted
## GRAVE V64A color handoff. Call after neutral albedo textures and surfaces are bound.
## This adapter does not import the model, generate textures or create UI.
static func color_for(part_name: String, material_id: String, defaults: Dictionary, palette: Dictionary) -> Color:
    var fallback: Array = defaults.get(material_id, {}).get("rgb", [1.0, 1.0, 1.0])
    var value: Variant = palette.get("part_materials", {}).get(part_name + "/" + material_id, palette.get("materials", {}).get(material_id, fallback))
    if not value is Array or value.size() != 3:
        value = fallback
    for component in value:
        if not (component is float or component is int) or not is_finite(float(component)) or float(component) < 0.0 or float(component) > 1.0:
            value = fallback
            break
    return Color(float(value[0]), float(value[1]), float(value[2]), 1.0)

## Use per-surface override; never mutate shared resources. StandardMaterial3D expects
## a neutral albedo map; the project's shared shading shader uses source_tint.
static func apply_surface(mesh: MeshInstance3D, surface: int, part_name: String, material_id: String, defaults: Dictionary, palette: Dictionary) -> bool:
    if mesh.mesh == null or surface < 0 or surface >= mesh.mesh.get_surface_count():
        return false
    if mesh.material_override != null or not defaults.has(material_id):
        return false
    if palette.get("format", "") != "SERA_PART_COLOR_V1" or palette.get("asset", "") != "GRAVE/V64A":
        return false
    var src: Material = mesh.get_active_material(surface)
    if src == null:
        return false
    var c: Color = color_for(part_name, material_id, defaults, palette)
    if src is StandardMaterial3D:
        var mat := src.duplicate() as StandardMaterial3D
        mat.albedo_color = c
        if mat.emission_enabled:
            mat.emission = c
        mesh.set_surface_override_material(surface, mat)
        return true
    if src is ShaderMaterial:
        var sm := src as ShaderMaterial
        if sm.shader == null:
            return false
        var names: Array[String] = []
        for info in sm.shader.get_shader_uniform_list():
            names.append(String(info.name))
        if not names.has("source_tint"):
            return false
        var mat := sm.duplicate() as ShaderMaterial
        mat.set_shader_parameter("source_tint", c)
        if names.has("fx_emission") and float(defaults[material_id].get("emission", 0.0)) > 0.0:
            var previous: Variant = sm.get_shader_parameter("fx_emission")
            if previous is Vector3:
                var magnitude: float = maxf(previous.x, maxf(previous.y, previous.z))
                mat.set_shader_parameter("fx_emission", Vector3(c.r, c.g, c.b) * magnitude / maxf(0.00001, maxf(c.r, maxf(c.g, c.b))))
        mesh.set_surface_override_material(surface, mat)
        return true
    return false
