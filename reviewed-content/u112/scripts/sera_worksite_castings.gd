extends RefCounted
## Registry of the merged castings used by the LABO, refinery and storage
## worksites. One functional body is one mesh: panels, steps and paint are
## inside it, so the shared 3px ID outline only draws real machine contours.
const StaticBake = preload("res://scripts/sera_static_bake.gd")
const Sculpt = preload("res://scripts/sera_worksite_sculpt.gd")
const Labo = preload("res://scripts/sera_worksite_labo.gd")
const Smelter = preload("res://scripts/sera_worksite_smelter.gd")
const Storage = preload("res://scripts/sera_worksite_storage.gd")
const Recycler = preload("res://scripts/sera_worksite_recycler.gd")
const Freight = preload("res://scripts/sera_worksite_freight.gd")
const PaintShader = preload("res://shaders/sera_worksite_paint.gdshader")
const SURFACE := "res://assets/base/industrial_deck_wear.svg"
const SOURCES: Array = ["res://scripts/sera_base_sculpt.gd", "res://scripts/sera_worksite_sculpt.gd",
    "res://scripts/sera_worksite_castings.gd", "res://scripts/sera_worksite_labo.gd",
    "res://scripts/sera_worksite_smelter.gd", "res://scripts/sera_worksite_storage.gd",
    "res://scripts/sera_worksite_recycler.gd", "res://scripts/sera_worksite_freight.gd"]
# Analytic reflected light per site: position + reach, colour, strength.
const BOUNCE := {
    "LABO": [Vector4(1.43, 7.6, 1.8, 11.0), "#cfefff", 0.55],
    "SMELTER": [Vector4(0.0, 3.6, 7.2, 13.5), "#ff8a3d", 1.45],
    "RECYCLER": [Vector4(3.5, 11.0, 7.0, 15.0), "#dbeaff", 0.45],
    "STORAGE": [Vector4(0.0, 8.5, 6.0, 19.0), "#ffd596", 0.42],
}
static var _cache: Dictionary = {}
static var _materials: Dictionary = {}


static func make(kind: String, parameters: Variant = null) -> ArrayMesh:
    var id: String = kind if parameters == null else kind + str(parameters)
    if _cache.has(id):
        return _cache[id] as ArrayMesh
    var path := StaticBake.cache_path("worksite" + id.sha256_text().substr(0, 20), SOURCES, id, ".res")
    var baked := StaticBake.load_mesh(path)
    if baked != null:
        _cache[id] = baked
        return baked
    var b := Sculpt.new()
    if not (Labo.build(b, kind) or Smelter.build(b, kind) or Storage.build(b, kind)
            or Recycler.build(b, kind) or Freight.build(b, kind, parameters)):
        push_error("Unknown worksite casting: " + kind)
        return null
    var mesh: ArrayMesh = b.finish()
    _cache[id] = mesh
    StaticBake.save_mesh(path, mesh)
    return mesh


static func material(section: String, distant: bool = false) -> ShaderMaterial:
    var id: String = section + ("/yard" if distant else "")
    if _materials.has(id):
        return _materials[id] as ShaderMaterial
    var mat := ShaderMaterial.new()
    mat.shader = PaintShader
    if ResourceLoader.exists(SURFACE):
        mat.set_shader_parameter("surface_map", load(SURFACE))
    if BOUNCE.has(section) and not distant:
        mat.set_shader_parameter("bounce_at", BOUNCE[section][0])
        mat.set_shader_parameter("bounce_tint", Color(str(BOUNCE[section][1])))
        mat.set_shader_parameter("bounce_strength", BOUNCE[section][2])
    if distant:
        mat.set_shader_parameter("haze_range", Vector2(38.0, 118.0))
    _materials[id] = mat
    return mat


# metres = true: the casting is authored in final metres although its parent
# model carries the 1.30 equipment scale.
static func attach(parent: Node3D, kind: String, section: String, scale_out: float = 1.0,
        parameters: Variant = null, distant: bool = false) -> MultiMeshInstance3D:
    var multi := MultiMesh.new()
    multi.transform_format = MultiMesh.TRANSFORM_3D
    multi.mesh = make(kind, parameters)
    multi.instance_count = 1
    multi.set_instance_transform(0, Transform3D.IDENTITY)
    var draw := MultiMeshInstance3D.new()
    draw.name = "Casting_" + kind
    draw.multimesh = multi
    draw.material_override = material(section, distant)
    draw.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    draw.set_meta("sera_preserve_authored_material", true)
    draw.scale = Vector3.ONE / scale_out
    parent.add_child(draw)
    return draw
