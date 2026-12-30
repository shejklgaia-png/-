extends RefCounted
## 平らなガラスの奥で、決まった形の光が灯る目やレンズ。GLB の材質名（「_lens」で終わる）ごとに、形を mm で書く。
## JSON は配信の書き出しから外れるので、数値はここへ置く。使う側は SeraVisorDepth.dress を通す。

const SHADER := preload("res://shaders/sera_lens_glass.gdshader")
const SHAPES := {
    "grn_lens": {"uv_mm": 80.0, "light_depth": 3.2,
        "light_color": Color(1, 0.6, 0.08), "hot_color": Color(1, 0.82, 0.36),
        "light_shape": [Vector2(-35.27, 6.08), Vector2(32.94, 6.08), Vector2(27.71, -5.38), Vector2(13.42, -5.07), Vector2(-10.40, -2.26), Vector2(-28.39, 0.55)],
        "glass_shape": [Vector2(-25.83, 3.94), Vector2(-17.22, 8.36), Vector2(25.83, 8.36), Vector2(32.47, 1.97), Vector2(30.50, -6.40), Vector2(7.38, -8.86), Vector2(-19.68, -5.41)]},
    "lnx_lens": {"uv_mm": 200.0, "light_depth": 5.0, "halo": 0.8, "reflection": 0.5,
        "light_color": Color(0.02, 0.3, 1.0), "hot_color": Color(0.8, 0.97, 1.0),
        "light_shape": [Vector2(-52.94, 2.9), Vector2(-19.48, 9.98), Vector2(49.29, 2.9), Vector2(44.11, -4.6), Vector2(9.09, -5.8), Vector2(-30.08, -5.38)],
        "glass_shape": [Vector2(-59.23, 5.83), Vector2(-22.61, 14.9), Vector2(52.1, 6.04), Vector2(43.95, -8.39), Vector2(6.03, -8.55), Vector2(-36.23, -7.43)]},
}
static var _made: Dictionary = {}


static func dress(source: StandardMaterial3D) -> Material:
    if source == null or not SHAPES.has(source.resource_name):
        return source
    var key := source.resource_name
    if not _made.has(key):
        var glass := ShaderMaterial.new()
        glass.shader = SHADER
        glass.resource_name = key
        for item: String in SHAPES[key]:
            var value: Variant = SHAPES[key][item]
            if value is Array:
                var points := PackedVector2Array()
                for i in 8:
                    points.append(value[mini(i, value.size() - 1)])
                glass.set_shader_parameter(item, points)
                glass.set_shader_parameter(item.replace("shape", "count"), value.size())
            else:
                glass.set_shader_parameter(item, value)
        _made[key] = glass
    return _made[key]
