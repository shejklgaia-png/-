extends RefCounted
## 色ガラスのバイザー。GLB の材質名が「_visor_glass」で終わる部品だけに使う。目の位置は機体ごとに部品の座標で書く。

const EquipmentAtlas = preload("res://scripts/sera_equipment_atlas.gd")
const SHADER := preload("res://shaders/sera_visor_depth.gdshader")
const EYES := {
    "VSP": {"eye_a": Vector3(0.0676, 0.0372, -0.2580), "eye_b": Vector3(0.0569, 0.0016, -0.2700), "eye_radius": 0.0078, "eye_soft": 1.0, "front_map": 1.0, "shine_unit": Vector3(0.002355, 9.0, 0.0),
        "haze_at": Vector3(0.0, -0.052, -0.325), "haze_size": 0.060, "haze_power": 0.62, "core_center": Vector3(0.0, 0.055, -0.100), "core_size": Vector3(0.100, 0.075, 0.130)},
    "ORG": {"eye_a": Vector3(0.0141, 0.0345, -0.2000), "eye_b": Vector3(0.0490, 0.0560, -0.1580),
        "haze_at": Vector3(0.0, 0.0215, -0.225), "core_center": Vector3(0.0, 0.0615, -0.066), "core_size": Vector3(0.060, 0.060, 0.115)},
}
## 奥で光る小さな窓。部品の名前(スロット__関節__材質)ごとに、左側の窓の中心、外向き、大きさを書く。
const FlatGlass := preload("res://scripts/sera_lens_glass.gd")
const InnerGlass := preload("res://scripts/sera_inner_glass.gd")
const LENS_SHADER := preload("res://shaders/sera_lens_depth.gdshader")
const LENSES := {
    # ミリタリーの目。V字のガラスの奥、中央寄りに光る芯
    "FIN": {"head__Head__GlowYellow": {"lens_center": Vector3(-0.0480, 0.0895, -0.1510), "lens_normal": Vector3(-0.616, 0.0, -0.788), "lens_half": Vector2(0.102, 0.100), "lens_depth": 0.030,
        "hot_color": Color(1.0, 0.95, 0.58), "glow_color": Color(1.0, 0.74, 0.10), "deep_color": Color(0.92, 0.47, 0.03)}},
    "ORG": {"torso__Chest__GlowOrange": {"lens_center": Vector3(-0.0981, 0.0807, -0.1834), "lens_normal": Vector3(-0.8032, -0.0804, -0.5902), "lens_half": Vector2(0.036, 0.026)}},
}
## ヤタの目と、装甲の光る窓。材質名ごとに塗りを替える。目の位置と向きは頭の関節から見た値。
const CRW_EYE := {"at": Vector3(0.06271, 0.11193, -0.07913), "along": Vector3(0.69405, 0.51503, 0.50302), "up": Vector3(-0.39897, 0.85677, -0.32674), "face": Vector3(0.59926, -0.02609, -0.80013)}
const CRW_GLASS := {"crw_lens": preload("res://shaders/sera_crw_lens.gdshader"), "crw_window": preload("res://shaders/sera_crw_window.gdshader"),
    "white_hi_visor": preload("res://shaders/sera_white_visor.gdshader"), "white_d02_hi_visor": preload("res://shaders/sera_white_visor.gdshader")}
static var _made: Dictionary = {}


static func dress(set_id: String, source: Material, label: String = "") -> Material:
    if LENSES.has(set_id) and LENSES[set_id].has(label):
        if not _made.has(set_id + label):
            var lens := ShaderMaterial.new()
            lens.shader = LENS_SHADER
            for key: String in LENSES[set_id][label]:
                lens.set_shader_parameter(key, LENSES[set_id][label][key])
            _made[set_id + label] = lens
        return _made[set_id + label]
    var plain := source as StandardMaterial3D
    if plain != null and CRW_GLASS.has(plain.resource_name):
        if not _made.has(plain.resource_name):
            var crow := ShaderMaterial.new()
            crow.shader = CRW_GLASS[plain.resource_name]
            crow.resource_name = plain.resource_name
            if plain.resource_name == "crw_lens":
                for key: String in CRW_EYE:
                    crow.set_shader_parameter(key, CRW_EYE[key])
            crow.set_shader_parameter("broken", 1.0 if plain.resource_name == "white_d02_hi_visor" else 0.0)
            _made[plain.resource_name] = crow
        return _made[plain.resource_name]
    if plain != null and FlatGlass.SHAPES.has(plain.resource_name):
        return FlatGlass.dress(plain)
    if plain == null or not plain.resource_name.ends_with("_visor_glass") or not EYES.has(set_id):
        return InnerGlass.dress(source)
    if not _made.has(plain):
        var glass := ShaderMaterial.new()
        glass.shader = SHADER
        glass.resource_name = plain.resource_name
        glass.set_shader_parameter("source_texture", plain.albedo_texture)
        if plain.has_meta(EquipmentAtlas.TAG):
            EquipmentAtlas.bind(glass, plain.get_meta(EquipmentAtlas.TAG))
        for key: String in EYES[set_id]:
            glass.set_shader_parameter(key, EYES[set_id][key])
        _made[plain] = glass
    return _made[plain]


## 塗装画面では、ガラスと窓を1つの区分「アクセント」として塗る。
static func is_glass(mat: Material) -> bool:
    var made := mat as ShaderMaterial
    return made != null and (made.shader == SHADER or made.shader == LENS_SHADER or made.shader == FlatGlass.SHADER
        or CRW_GLASS.values().has(made.shader) or InnerGlass.is_glass(made.shader))


## ガラスを塗る区分の名前。
static func zone(mat: Material) -> String:
    if (mat as ShaderMaterial).shader == CRW_GLASS["crw_window"]:
        return "key" # ヤタの胸や脚の光る窓
    return InnerGlass.zone((mat as ShaderMaterial).shader)
