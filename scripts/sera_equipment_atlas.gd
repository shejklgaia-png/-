extends RefCounted
## 装甲は元のGLBと同じ階層のまま、基本色の代わりに atlas_key を持つ。
## 武装はインストール時に対象面だけを複製し、元の共有Meshは変更しない。
const TAG := &"atlas_key"
const BOUND := &"atlas_full"
const ROOT := "res://textures/sera_equipment_atlas/"
const SCENES := {
    "res://models/modular/ast_r03.glb": "res://models/modular/atlas/AST.scn",
    "res://models/modular/b09_white_hi.glb": "res://models/modular/atlas/B09_H.scn",
    "res://models/modular/hwk_r02.glb": "res://models/modular/atlas/HWK.scn",
    "res://models/modular/ivr_r02.glb": "res://models/modular/atlas/IVR.scn",
    "res://models/modular/obs_r02.glb": "res://models/modular/atlas/OBS.scn",
    "res://models/modular/orange_r06.glb": "res://models/modular/atlas/ORG.scn",
    "res://models/modular/rin_r02.glb": "res://models/modular/atlas/RIN.scn",
    "res://models/modular/s04_r5.glb": "res://models/modular/atlas/S04.scn",
    "res://models/modular/s13_heavy_r06.glb": "res://models/modular/atlas/S13.scn",
    "res://models/modular/snd_r02.glb": "res://models/modular/atlas/SND.scn",
    "res://models/modular/sui_r02.glb": "res://models/modular/atlas/SUI.scn",
    "res://models/modular/swf_r02.glb": "res://models/modular/atlas/SWF.scn",
    "res://models/modular/tin_r02.glb": "res://models/modular/atlas/TIN.scn",
    "res://models/modular/val_r02.glb": "res://models/modular/atlas/VAL.scn",
    "res://models/modular/white_hi.glb": "res://models/modular/atlas/WHT_H.scn",
}

## Source path and dimensions -> page, height, first row, page height,
## bytes per index, palette offset, extra offset for the lower half (ORG).
const PAGES := {
    "res://models/modular/s04_r5_S04_2k.png@2048x2048": ["S04", 2048, 0, 2048, 2, 0, 0],
    "res://models/modular/s13_heavy_r06_s13_heavy_detail.png@2048x2048": ["S13", 2048, 0, 2048, 2, 0, 0],
    "res://models/modular/tin_r02_tin_atlas.png@2048x2048": ["TIN", 2048, 0, 2048, 2, 0, 0],
    "res://models/modular/orange_r06_atlas.jpg@2048x2048": ["ORG", 2048, 0, 2048, 2, 0, 56609],
    "res://models/modular/ast_r03_surface.png@2048x2048": ["AST", 2048, 0, 2048, 2, 0, 0],
    "res://models/modular/ivr_r02_ivr_detail.png@2048x2048": ["IVR", 2048, 0, 2048, 2, 0, 0],
    "res://models/modular/sui_r02_surface.png@2048x2048": ["SUI", 2048, 0, 2048, 2, 0, 0],
    "res://models/modular/RBG_Shield_surface.png@1024x1024": ["RBG_Shield", 1024, 0, 1024, 2, 0, 0],
    "res://models/modular/hwk_r02_hwk_detail.png@1536x1536": ["HWK", 1536, 0, 1536, 1, 0, 0],
    "res://models/modular/rin_r02_rin_detail.png@1536x1536": ["RIN", 1536, 0, 1536, 1, 0, 0],
    "res://models/modular/val_r02_val_detail.png@1536x1536": ["VAL", 1536, 0, 1536, 1, 0, 0],
    "res://models/modular/obs_r02_obs_detail.png@1536x1536": ["OBS", 1536, 0, 1536, 1, 0, 0],
    "res://models/modular/snd_r02_snd_detail.png@1536x1536": ["SND", 1536, 0, 1536, 1, 0, 0],
    "res://models/modular/swf_r02_swf_detail.png@1536x1536": ["SWF", 1536, 0, 1536, 1, 0, 0],
    "res://models/modular/WR03_K_WR03_Color.png@768x256": ["WR03", 256, 0, 256, 2, 0, 0],
    "res://models/modular/WR05.glb@1024x512": ["WR05", 512, 0, 512, 1, 0, 0],
    "res://models/modular/CLA_Claw.glb@64x32": ["Claws", 32, 0, 320, 1, 0, 0],
    "res://models/modular/CLB_Claw.glb@64x32": ["Claws", 32, 32, 320, 1, 22, 0],
    "res://models/modular/CLC_Claw.glb@64x32": ["Claws", 32, 64, 320, 1, 46, 0],
    "res://models/modular/CLD_Claw.glb@64x32": ["Claws", 32, 96, 320, 1, 68, 0],
    "res://models/modular/CLE_Claw.glb@64x32": ["Claws", 32, 128, 320, 1, 90, 0],
    "res://models/modular/CLF_Claw.glb@64x32": ["Claws", 32, 160, 320, 1, 116, 0],
    "res://models/modular/CLG_Claw.glb@64x32": ["Claws", 32, 192, 320, 1, 140, 0],
    "res://models/modular/CLH_Claw.glb@64x32": ["Claws", 32, 224, 320, 1, 164, 0],
    "res://models/modular/CLI_Claw.glb@64x32": ["Claws", 32, 256, 320, 1, 191, 0],
    "res://models/modular/CLJ_Claw.glb@64x32": ["Claws", 32, 288, 320, 1, 219, 0],
    "res://models/modular/white_hi_white_hi_albedo.png@512x512": ["WHT_H", 512, 0, 512, 2, 0, 0],
    "res://models/modular/b09_white_hi_white_hi_albedo.png@512x512": ["B09_H", 512, 0, 512, 2, 0, 0],
}
static var _pages := {}


static func key(source: StandardMaterial3D) -> String:
    if source.cull_mode == BaseMaterial3D.CULL_FRONT:
        return ""
    if source.has_meta(TAG):
        return source.get_meta(TAG)
    var image := source.albedo_texture
    if image == null or source.emission_enabled or source.albedo_color.a < 0.999 or (
            source.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED):
        return ""
    var path := "%s@%dx%d" % [image.resource_path.get_slice("::", 0),
        image.get_width(), image.get_height()]
    return path if PAGES.has(path) else ""


static func mesh(source: Mesh) -> Mesh:
    var result := source
    for i in source.get_surface_count():
        var mat := source.surface_get_material(i) as StandardMaterial3D
        if mat == null or mat.has_meta(TAG):
            continue
        var path := key(mat)
        if path.is_empty():
            continue
        if result == source:
            result = source.duplicate(false) as Mesh
        var copy := mat.duplicate(false) as StandardMaterial3D
        copy.resource_name = mat.resource_name
        copy.albedo_texture = null
        copy.set_meta(TAG, path)
        result.surface_set_material(i, copy)
    return result


static func bind(mat: ShaderMaterial, path: String) -> void:
    var region: Array = PAGES[path]
    var page: String = region[0]
    if not _pages.has(page):
        _pages[page] = [load(ROOT + page + "_index.res"), load(ROOT + page + "_palette.res")]
    mat.set_meta(BOUND, path)
    mat.set_shader_parameter("af_data", _pages[page][0])
    mat.set_shader_parameter("af_palette", _pages[page][1])
    mat.set_shader_parameter("af_region", Vector4(region[1], region[2], region[3], region[4]))
    mat.set_shader_parameter("af_base", region[5])
    mat.set_shader_parameter("af_split", region[6])


## CPU-side paint and lamp sampling can request the source without keeping it resident.
static func original(path: String) -> Texture2D:
    var src := path.get_slice("@", 0)
    if not src.ends_with(".glb"):
        return load(src) as Texture2D
    var packed := load(src) as PackedScene
    if packed == null:
        return null
    var scene := packed.instantiate()
    var result: Texture2D
    for node in scene.find_children("*", "MeshInstance3D", true, false):
        var geometry := (node as MeshInstance3D).mesh
        if geometry == null:
            continue
        for j in geometry.get_surface_count():
            var mat := geometry.surface_get_material(j) as StandardMaterial3D
            if mat != null and key(mat) == path:
                result = mat.albedo_texture
                break
        if result != null:
            break
    scene.free()
    return result
