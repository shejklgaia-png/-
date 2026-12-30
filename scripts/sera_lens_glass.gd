extends RefCounted
## 平らなガラスの奥で、決まった形の光が灯る目やレンズ。GLB の材質名（「_lens」で終わる）ごとに、形を mm で書く。
## JSON は配信の書き出しから外れるので、数値はここへ置く。使う側は SeraVisorDepth.dress を通す。

const SHADER := preload("res://shaders/sera_lens_glass.gdshader")
const SHAPES := {
    "grn_lens": {"uv_mm": 80.0, "light_depth": 3.2,
        "light_color": Color(1, 0.6, 0.08), "hot_color": Color(1, 0.82, 0.36),
        "light_shape": [Vector2(-35.27, 6.08), Vector2(32.94, 6.08), Vector2(27.71, -5.38), Vector2(13.42, -5.07), Vector2(-10.40, -2.26), Vector2(-28.39, 0.55)],
        "glass_shape": [Vector2(-25.83, 3.94), Vector2(-17.22, 8.36), Vector2(25.83, 8.36), Vector2(32.47, 1.97), Vector2(30.50, -6.40), Vector2(7.38, -8.86), Vector2(-19.68, -5.41)]},
    "lnx_lens": {"uv_mm": 200.0, "light_depth": 5.0, "halo": 1.1, "reflection": 0.4, "hot_reach": 4.2,
        "light_color": Color(0.04, 0.42, 1.0), "hot_color": Color(0.86, 1.0, 1.0),
        "light_shape": [Vector2(-42.59, 6.4), Vector2(-12.62, 9.65), Vector2(17.21, 6.4), Vector2(46.0, -1.56), Vector2(38.84, -10.5), Vector2(10.02, -8.12), Vector2(-17.67, -2.58), Vector2(-39.2, 0.3)],
        "glass_shape": [Vector2(-47.06, 8.0), Vector2(-12.25, 14.31), Vector2(17.95, 10.77), Vector2(49.36, 0.7), Vector2(37.93, -12.71), Vector2(7.12, -10.36), Vector2(-20.71, -4.98), Vector2(-43.19, -1.03)]},
    "dom_lens": {"uv_mm": 100.0, "light_depth": 5.0, "halo": 1.0, "reflection": 0.3,
        "light_color": Color(1, 0.5, 0.05), "hot_color": Color(1, 0.8, 0.33), "tint": Color(0.24, 0.105, 0.03),
        "light_shape": [Vector2(-35.24, -17.1), Vector2(-18.2, -19.18), Vector2(-6.87, -16.99), Vector2(17.57, -5.38), Vector2(28.45, 3.61), Vector2(32.73, 17.29), Vector2(-0.2, 9.59), Vector2(-28.6, -5.17)],
        "glass_shape": [Vector2(-46.98, -17.35), Vector2(-26.13, -24.66), Vector2(0.62, -21.23), Vector2(26.04, -9.03), Vector2(47.34, 6), Vector2(79.43, 33.91), Vector2(-3.11, 18.75), Vector2(-26.12, 8.12)]},
    "ast_visor_lens": {"uv_mm": 100.0, "light_depth": 5.0, "halo": 0.55,
        "light_color": Color(0.26, 0.62, 1.0), "hot_color": Color(0.9, 0.98, 1.0),
        "light_shape": [Vector2(-23.03, -1.47), Vector2(-15.68, 6.86), Vector2(-2.45, 15.19), Vector2(12.74, 21.07), Vector2(12.25, 13.72), Vector2(0.0, 4.9), Vector2(-13.72, -2.45)],
        "glass_shape": [Vector2(-51.45, 24.5), Vector2(-4.9, 36.75), Vector2(36.75, 51.45), Vector2(46.55, 24.5), Vector2(7.35, -9.8), Vector2(-24.5, -36.75), Vector2(-51.45, -58.8)]},
    "mar_lens": {"uv_mm": 210.0, "light_depth": 2.0, "halo": 0.9, "reflection": 0.13,
        "light_color": Color(0.34, 0.17, 0.03), "hot_color": Color(0.16, 0.075, 0.02), "tint": Color(0.032, 0.026, 0.024),
        "light_shape": [Vector2(11.4561, 4.7453), Vector2(4.7453, 11.4561), Vector2(-4.7453, 11.4561), Vector2(-11.4561, 4.7453), Vector2(-11.4561, -4.7453), Vector2(-4.7453, -11.4561), Vector2(4.7453, -11.4561), Vector2(11.4561, -4.7453)],
        "glass_shape": [Vector2(-80, 24), Vector2(-30, 20), Vector2(30, 20), Vector2(80, 24), Vector2(70, -14), Vector2(30, -31), Vector2(-30, -31), Vector2(-70, -14)]},
    "twn_lens": {"uv_mm": 80.0, "light_depth": 3.2, "halo": 0.8, "reflection": 0.45,
        "light_color": Color(1, 0.52, 0.05), "hot_color": Color(1, 0.8, 0.34),
        "light_shape": [Vector2(-22.77, -5.94), Vector2(22.77, -5.94), Vector2(22.77, 7.1775), Vector2(-22.77, 7.1775)],
        "glass_shape": [Vector2(-25.74, -12.87), Vector2(25.74, -12.87), Vector2(25.74, 12.87), Vector2(-25.74, 12.87)]},
    "dme_lens": {"uv_mm": 68.5714, "light_depth": 3.0, "halo": 0.35, "reflection": 0.085,
        "light_color": Color(0.14, 0.143, 0.16), "hot_color": Color(0.4, 0.408, 0.445), "tint": Color(0.125, 0.128, 0.146),
        "light_shape": [Vector2(-18, 16), Vector2(18, 16), Vector2(14.6, 5.6), Vector2(7, 1.6), Vector2(-7, 1.6), Vector2(-14.6, 5.6)],
        "glass_shape": [Vector2(-34, 22), Vector2(-12, 19), Vector2(12, 19), Vector2(34, 22), Vector2(34, -14), Vector2(14, -32), Vector2(-14, -32), Vector2(-34, -14)]},
    "soh_lens": {"uv_mm": 90.0, "light_depth": 2.6, "halo": 0.45,
        "light_color": Color(0.1, 0.62, 0.86), "hot_color": Color(0.72, 0.97, 1),
        "light_shape": [Vector2(-15.641, -8.526), Vector2(-9.573, -10.352), Vector2(9.76, 0.954), Vector2(17.034, 9.551), Vector2(9.355, 9.699), Vector2(-10.935, -1.327)],
        "glass_shape": [Vector2(-31.157, -5.477), Vector2(-10.935, 9.885), Vector2(11.742, 22.467), Vector2(30.41, 29.602), Vector2(26.447, 8.005), Vector2(9.58, -4.119), Vector2(-12.106, -13.668), Vector2(-28.725, -16.584)]},
    # ヘヴィ（R07）の目。外へ細く切れ上がるV字の光。中央で左右の板がつながるので、両側を1つの形で書く
    "heavy_visor_lens": {"uv_mm": 512.0, "light_depth": 7.0, "halo": 0.9, "reflection": 0.4, "hot_reach": 3.6,
        "light_color": Color(1.0, 0.62, 0.05), "hot_color": Color(1.0, 0.84, 0.22),
        "light_shape": [Vector2(-158.0, 6.4), Vector2(158.0, 6.4), Vector2(158.0, 4.1), Vector2(30.0, -6.4), Vector2(-30.0, -6.4), Vector2(-158.0, 4.1)],
        "glass_shape": [Vector2(-204.0, 11.0), Vector2(0.0, 20.0), Vector2(204.0, 11.0), Vector2(204.0, -11.0), Vector2(0.0, -20.0), Vector2(-204.0, -11.0)]},
    "shr_lens": {"uv_mm": 80.0, "light_depth": 2.4,
        "light_color": Color(1, 0.6, 0.08), "hot_color": Color(1, 0.82, 0.36),
        "light_shape": [Vector2(-36.09, 3.65), Vector2(-12.23, 5.67), Vector2(12.13, 5.72), Vector2(32.69, 3.65), Vector2(19.26, -7.31), Vector2(2.47, -8.19), Vector2(-18.22, -3.19)],
        "glass_shape": [Vector2(-39.91, 7.86), Vector2(-12.15, 9.54), Vector2(15.06, 7.59), Vector2(36.34, 3.68), Vector2(14.63, -2.44), Vector2(-1.86, -3.52), Vector2(-21.16, 0.02)]},
    "rba_lens": {"uv_mm": 520.0, "light_depth": 7.0, "halo": 0.6, "reflection": 0.22,
        "light_color": Color(1, 0.133, 0.549), "hot_color": Color(1, 0.769, 0.894), "tint": Color(0.067, 0.055, 0.086),
        "light_shape": [Vector2(-30.68, 44.48), Vector2(-17.94, 19.84), Vector2(2.32, 9.95), Vector2(21.27, -10.12), Vector2(34.48, -36.78), Vector2(17.15, -31.1), Vector2(-4.92, -12.09), Vector2(-21.68, 15.82)],
        "glass_shape": [Vector2(-78.56, 104.58), Vector2(-61.95, 115.11), Vector2(-11.9, 76.6), Vector2(34.62, 36.93), Vector2(85.62, 6.83), Vector2(54.39, -95.33), Vector2(15.55, -54.92), Vector2(-76.22, -3.18)]},
    "rbc_lens": {"uv_mm": 330.0, "light_depth": 7.0, "halo": 1.25, "reflection": 0.2,
        "light_color": Color(0.118, 0.839, 0.471), "hot_color": Color(0.769, 1, 0.871), "tint": Color(0.075, 0.235, 0.255),
        "light_shape": [Vector2(-48.66, 40.49), Vector2(-23.95, 28.4), Vector2(6.04, 10.93), Vector2(31.89, -13.44), Vector2(50.25, -36.6), Vector2(22.67, -29.64), Vector2(-6.32, -12.34), Vector2(-31.92, 12.19)],
        "glass_shape": [Vector2(-116.84, 86.13), Vector2(-7.67, 47.2), Vector2(58.06, 18.18), Vector2(81.68, 15.37), Vector2(104.56, -93.06), Vector2(80.36, -97.21), Vector2(6.04, -48.24), Vector2(-60.29, 14.38)]},
    "rbd_lens": {"uv_mm": 460.0, "light_depth": 3.0, "halo": 0.7, "reflection": 0.3,
        "light_color": Color(1, 0.518, 0.039), "hot_color": Color(1, 0.804, 0.361), "tint": Color(0.102, 0.09, 0.098),
        "light_shape": [Vector2(4.32, 9.64), Vector2(45.12, -12.36), Vector2(78.23, -38.05), Vector2(28.71, -31.56), Vector2(-15.74, -14.37), Vector2(-39.01, 2.63), Vector2(-57.79, 18.7), Vector2(-43.82, 33.37)],
        "glass_shape": [Vector2(3.75, -39.25), Vector2(-91.71, 21.63), Vector2(-89.66, 52.81), Vector2(-26.7, 49.38), Vector2(19.28, 75.28), Vector2(52.45, 84.81), Vector2(36.64, -49.71)]},
    "rbg_lens": {"uv_mm": 290.0, "light_depth": 6.0, "halo": 0.6, "reflection": 0.22,
        "light_color": Color(1, 0.541, 0.055), "hot_color": Color(1, 0.91, 0.627), "tint": Color(0.078, 0.071, 0.094),
        "light_shape": [Vector2(55.03, 8.47), Vector2(-3.31, 20.34), Vector2(-74.91, 44.73), Vector2(-61.65, 31.48), Vector2(-9.91, 9.07), Vector2(29.6, -5.46), Vector2(26.02, -52.57), Vector2(39.13, -56.05)],
        "glass_shape": [Vector2(-142.76, 69.61), Vector2(-132.64, 82.6), Vector2(-53.4, 50.59), Vector2(47.94, 22.7), Vector2(29.82, -77.41), Vector2(-55.02, -49.47), Vector2(-102.72, -5.6), Vector2(-133.73, 39.05)]},
    "rbh_lens": {"uv_mm": 700.0, "light_depth": 3.0, "halo": 0.75, "reflection": 0.12,
        "light_color": Color(0.329, 0.91, 0.729), "hot_color": Color(0.808, 1, 0.941), "tint": Color(0.157, 0.137, 0.165),
        "light_shape": [Vector2(-57.98, 48.74), Vector2(13.54, 2.48), Vector2(50.29, -38.53), Vector2(42.64, -43.59), Vector2(7.89, -5.11), Vector2(-56.38, 36.01)],
        "glass_shape": [Vector2(-900, -900), Vector2(900, -900), Vector2(900, 900), Vector2(-900, 900)]},
    "tin_eye_lens": {"uv_mm": 80.0, "light_depth": 4.0, "halo": 1.0, "reflection": 0.5, "hot_reach": 34.0, "tint": Color(0.4, 0.15, 0.02),
        "light_color": Color(0.95, 0.40, 0.0), "hot_color": Color(1.0, 0.92, 0.42),
        "light_shape": [Vector2(36.59, 15.15), Vector2(15.15, 36.59), Vector2(-15.15, 36.59), Vector2(-36.59, 15.15), Vector2(-36.59, -15.15), Vector2(-15.15, -36.59), Vector2(15.15, -36.59), Vector2(36.59, -15.15)],
        "glass_shape": [Vector2(30.12, 12.48), Vector2(12.48, 30.12), Vector2(-12.48, 30.12), Vector2(-30.12, 12.48), Vector2(-30.12, -12.48), Vector2(-12.48, -30.12), Vector2(12.48, -30.12), Vector2(30.12, -12.48)]},
    "tin_lamp_lens": {"uv_mm": 80.0, "light_depth": 4.0, "halo": 1.0, "reflection": 0.5, "hot_reach": 34.0, "tint": Color(0.4, 0.15, 0.02),
        "light_color": Color(0.95, 0.40, 0.0), "hot_color": Color(1.0, 0.92, 0.42),
        "light_shape": [Vector2(36.96, 15.31), Vector2(15.31, 36.96), Vector2(-15.31, 36.96), Vector2(-36.96, 15.31), Vector2(-36.96, -15.31), Vector2(-15.31, -36.96), Vector2(15.31, -36.96), Vector2(36.96, -15.31)],
        "glass_shape": [Vector2(30.49, 12.63), Vector2(12.63, 30.49), Vector2(-12.63, 30.49), Vector2(-30.49, 12.63), Vector2(-30.49, -12.63), Vector2(-12.63, -30.49), Vector2(12.63, -30.49), Vector2(30.49, -12.63)]},
    "sui_visor_lens": {"uv_mm": 200.0, "light_depth": 9.0, "halo": 0.62, "reflection": 0.2,
        "light_color": Color(0.05, 0.78, 0.8), "hot_color": Color(0.55, 1, 1),
        "light_shape": [Vector2(-19.5, 25.5), Vector2(-1.5, 31.5), Vector2(19.5, 46.5), Vector2(42, 70.5), Vector2(28.5, 64.5), Vector2(7.5, 52.5), Vector2(-10.5, 39)],
        "glass_shape": [Vector2(-49.5, 46.5), Vector2(12, 69), Vector2(64.5, 87), Vector2(55.5, 43.5), Vector2(28.5, 4.5), Vector2(-24, -46.5), Vector2(-49.5, -58.5)]},
    "hwk_lens": {"uv_mm": 120.0, "light_depth": 2.4, "halo": 0.75, "reflection": 0.1, "hot_reach": 7.5,
        "light_color": Color(0.86, 0.62, 0.26), "hot_color": Color(1, 0.96, 0.8), "tint": Color(0.13, 0.085, 0.035),
        "light_shape": [Vector2(-27.74, -9.61), Vector2(-8.36, 3.22), Vector2(5.72, 10.75), Vector2(27.57, 16.97), Vector2(20.11, 1.52), Vector2(10.03, -5.54), Vector2(-2.19, -10.42), Vector2(-15.51, -12.66)],
        "glass_shape": [Vector2(-41.54, -13.21), Vector2(-16.89, 6.72), Vector2(13.51, 19.14), Vector2(37.92, 21.74), Vector2(36.92, 12.5), Vector2(20.1, -5.09), Vector2(8.41, -11.28), Vector2(-18.68, -15.74)]},
    "rin_lens": {"uv_mm": 120.0, "light_depth": 2.0, "halo": 0.8, "hot_reach": 5.5,
        "light_color": Color(0.5, 0.66, 0.16), "hot_color": Color(0.97, 1, 0.84),
        "light_shape": [Vector2(-31.24, -8.34), Vector2(-25.44, -2.18), Vector2(-2.4, 9.66), Vector2(23.07, 14.58), Vector2(29.06, 10.66), Vector2(19.18, -3.05), Vector2(-5.64, -10.14), Vector2(-22.97, -10.37)],
        "glass_shape": [Vector2(-34.87, -8.63), Vector2(-11.34, 9.19), Vector2(7.76, 14.56), Vector2(27.57, 16.31), Vector2(33.03, 10.38), Vector2(21.68, -5.88), Vector2(13.08, -10.79), Vector2(-6.28, -15.12)]},
    "val_lens": {"uv_mm": 120.0, "light_depth": 2.4, "halo": 0.45, "hot_reach": 5.5,
        "light_color": Color(1, 0.68, 0.34), "hot_color": Color(1, 0.99, 0.94), "tint": Color(0.34, 0.19, 0.085),
        "light_shape": [Vector2(-30.87, -11.43), Vector2(-26.42, -4.82), Vector2(-12.05, 2.51), Vector2(18.46, 13.1), Vector2(22.85, 13.03), Vector2(14.14, -0.55), Vector2(1.25, -9.18), Vector2(-14.71, -11.43)],
        "glass_shape": [Vector2(-32.95, -11.86), Vector2(-27.68, -4.34), Vector2(-10.98, 4.41), Vector2(24.77, 16.67), Vector2(28.07, 14.44), Vector2(12.62, -9.08), Vector2(3.89, -11.57), Vector2(-24.31, -13.92)]},
    "obs_lens": {"uv_mm": 120.0, "light_depth": 2.4, "halo": 0.5, "hot_reach": 4.8,
        "light_color": Color(0.88, 0.13, 0.09), "hot_color": Color(1, 0.74, 0.67),
        "light_shape": [Vector2(-38.1, -8.99), Vector2(-23.36, -0.3), Vector2(-5.93, 7.69), Vector2(17.16, 14.98), Vector2(11.99, 5.05), Vector2(2.68, -3.85), Vector2(-8.81, -8.11), Vector2(-23.34, -9.56)],
        "glass_shape": [Vector2(-47.44, -12.05), Vector2(-31.2, -0.15), Vector2(-13.45, 8.99), Vector2(5.74, 16.29), Vector2(34.94, 21.82), Vector2(14.03, -1.97), Vector2(-0.99, -10.26), Vector2(-20.92, -12.27)]},
    "snd_lens": {"uv_mm": 120.0, "light_depth": 2.4, "halo": 0.4, "reflection": 0.2, "hot_reach": 6.5,
        "light_color": Color(0.05, 0.6, 0.78), "hot_color": Color(0.74, 1, 1),
        "light_shape": [Vector2(-27.51, -14.21), Vector2(-13.01, 3.86), Vector2(0.71, 11.4), Vector2(15.95, 15.2), Vector2(23.23, 13.7), Vector2(16.24, 0.96), Vector2(2.88, -7.32), Vector2(-19.73, -13.85)],
        "glass_shape": [Vector2(-36.57, -17.7), Vector2(-23.66, -0.47), Vector2(-5.32, 11.1), Vector2(26.03, 20.42), Vector2(35.95, 17.66), Vector2(32.21, 8.04), Vector2(16, -6.29), Vector2(-4.44, -13.82)]},
    "swf_lens": {"uv_mm": 120.0, "light_depth": 2.4, "halo": 0.9, "hot_reach": 8.5,
        "light_color": Color(0.36, 0.22, 0.9), "hot_color": Color(0.8, 0.7, 1),
        "light_shape": [Vector2(-22.23, -13.87), Vector2(-0.9, -11.03), Vector2(12.2, -4.82), Vector2(22.03, 5.49), Vector2(18.87, 11.53), Vector2(11.74, 11.55), Vector2(-8.85, 4.65), Vector2(-25.69, -8.48)],
        "glass_shape": [Vector2(-29.3, -11.76), Vector2(-10.01, 3.52), Vector2(5.44, 9.59), Vector2(21.66, 13.25), Vector2(28.85, 12.26), Vector2(17.73, 0.43), Vector2(3.2, -7.57), Vector2(-12.82, -11.84)]},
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
