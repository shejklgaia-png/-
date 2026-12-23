extends RefCounted
## Shared opaque, untextured armor flat-lighting path. No geometry or UV changes.
## Textured/effect materials need their own material-preserving face-normal path.
const CODE = """shader_type spatial;
render_mode unshaded, cull_back, depth_draw_opaque;
#include "res://shaders/sera_armor_cel.gdshaderinc"
uniform vec4 tint : source_color = vec4(1.0);
uniform float metal = 0.0;
uniform float rough = 0.5;
uniform float specular_strength = 0.5;
#include "res://shaders/sera_far_side.gdshaderinc"
void fragment() {
    vec3 face = cross(dFdx(VERTEX), dFdy(VERTEX));
    float n2 = dot(face, face);
    if (n2 > 1e-20) {
        vec3 n = face * inversesqrt(n2);
        NORMAL = dot(n, NORMAL) < 0.0 ? -n : n;
    }
    float gloss = (1.0 - rough) * (1.0 + specular_strength);
    ALBEDO = clamp(sera_armor_cel(tint.rgb, normalize(NORMAL), metal, gloss, 1.0, false),
        vec3(0.0), vec3(1.0));
    ALBEDO = sera_far_side(ALBEDO);
}
"""
var shaders: Dictionary = {}
var cache: Dictionary = {}

func flat_material(source: Material) -> Material:
    if not source is StandardMaterial3D:
        return null
    var original := source as StandardMaterial3D
    if original.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED or original.albedo_texture != null or original.normal_enabled or original.emission_enabled or original.metallic_texture != null or original.roughness_texture != null or original.vertex_color_use_as_albedo:
        return null
    if cache.has(original):
        return cache[original]
    var cull: int = original.cull_mode
    if not shaders.has(cull):
        var shader := Shader.new()
        shader.code = CODE
        if cull == BaseMaterial3D.CULL_DISABLED:
            shader.code = CODE.replace("cull_back","cull_disabled")
        elif cull == BaseMaterial3D.CULL_FRONT:
            shader.code = CODE.replace("cull_back","cull_front")
        shaders[cull] = shader
    var mat := ShaderMaterial.new()
    mat.shader = shaders[cull]
    mat.set_shader_parameter("tint",original.albedo_color)
    mat.set_shader_parameter("metal",original.metallic)
    mat.set_shader_parameter("rough",original.roughness)
    mat.set_shader_parameter("specular_strength",original.metallic_specular)
    cache[original] = mat
    return mat

func apply_opaque_armor(root: Node3D) -> bool:
    var pending: Array = []
    for raw in root.find_children("*","MeshInstance3D",true,false):
        var mesh := raw as MeshInstance3D
        if mesh.mesh == null:
            continue
        for surface in range(mesh.mesh.get_surface_count()):
            var flat := flat_material(mesh.get_active_material(surface))
            if flat == null:
                push_error("Flat armor shader needs a material-preserving adapter: "+str(mesh.name))
                return false
            pending.append([mesh,surface,flat])
    if pending.is_empty():
        return false
    for entry in pending:
        entry[0].set_surface_override_material(entry[1],entry[2])
    return true
