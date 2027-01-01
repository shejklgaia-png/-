extends RefCounted
const EquipmentAtlas = preload("res://scripts/sera_equipment_atlas.gd")
## Width, height, bytes per index, palette row. Labels alone never select a texture.
const SHIELD := "res://models/modular/SERA_Shield_1000T_SERA_Shield_1000T_BaseColor.png"
const SWORD := "res://models/modular/SERA_Sword_1000T_SERA_Sword_1000T_BaseColor.png"
const WHITE := "res://models/modular/white_r9_white_r9_albedo.png"
const BOOSTER := "res://models/modular/b09_white.glb::"
const TAG := &"sera_atlas_source"
const REGIONS := {
    SHIELD: Vector4(1024, 1024, 1, 0),
    SWORD: Vector4(512, 512, 2, 257),
    WHITE: Vector4(64, 64, 1, 386),
    BOOSTER: Vector4(64, 32, 1, 388),
}
static var _atlas: Texture2D


static func atlas() -> Texture2D:
    if _atlas == null:
        _atlas = load("res://textures/sera_player_atlas.res") as Texture2D
    return _atlas


static func region(source: StandardMaterial3D) -> Vector4:
    if source.cull_mode != BaseMaterial3D.CULL_BACK:
        return Vector4.ZERO
    var t := source.albedo_texture
    if t == null:
        return REGIONS.get(source.get_meta(TAG, ""), Vector4.ZERO)
    var path := t.resource_path
    var rect: Vector4 = REGIONS.get(BOOSTER if path.begins_with(BOOSTER) else path, Vector4.ZERO)
    return rect if rect.x == t.get_width() and rect.y == t.get_height() else Vector4.ZERO


## Drop the large albedos only in the player's private hand mesh cache.
## Keep the imported GLB, separate emission passes and paint source intact.
static func hand_mesh(label: String, mesh: Mesh) -> Mesh:
    if label != "SERA_Sword_1000T" and label != "SERA_Shield_1000T":
        return mesh
    var result := mesh
    for i in mesh.get_surface_count():
        var m := mesh.surface_get_material(i) as StandardMaterial3D
        if m == null or m.emission_enabled or m.albedo_color.a < 0.999 or (
                m.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED):
            continue
        if region(m).x < 512 or atlas() == null:
            continue
        if result == mesh:
            result = mesh.duplicate(false) as Mesh
        var copy := m.duplicate(false) as StandardMaterial3D
        copy.resource_name = m.resource_name
        copy.set_meta(TAG, m.albedo_texture.resource_path)
        copy.albedo_texture = null
        result.surface_set_material(i, copy)
    return result


## CPU consumers (editing and lamp extraction) require the authored color image.
static func original(mat: ShaderMaterial) -> Texture2D:
    if mat.has_meta(EquipmentAtlas.BOUND):
        return EquipmentAtlas.original(mat.get_meta(EquipmentAtlas.BOUND))
    var rect: Variant = mat.get_shader_parameter("player_rect")
    if rect is Vector4:
        if rect == REGIONS[SHIELD]:
            return load(SHIELD) as Texture2D
        if rect == REGIONS[SWORD]:
            return load(SWORD) as Texture2D
    return mat.get_shader_parameter("source_texture") as Texture2D
