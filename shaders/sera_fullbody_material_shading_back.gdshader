shader_type spatial;
// Shared opaque model shading across SERA (combat, previews), BITTARAN,
// BASE, NEXUS and LAB/Warehouse rooms. Preserve authored UV, vertex paint,
// special effects and outlines. No additional surface draw pass.
render_mode unshaded, cull_back, depth_draw_opaque;

uniform sampler2D source_texture : source_color, filter_nearest, repeat_disable;
uniform vec4 source_tint : source_color = vec4(1.0);
uniform bool character_cel = false;
uniform int raven_surface = 0;
uniform float environment_cel_strength : hint_range(0.0, 1.0) = 0.0;
uniform float environment_cel_gloss : hint_range(0.0, 1.0) = 0.0;
uniform int material_hint = 0; // 1 external shell, 2 joint/mechanism
uniform bool iris_palette = false; // HEAD D's authored 16x16 multicolor atlas
uniform bool force_armor = false; // any single-color source is armor ONLY
uniform bool baked_palette = false; // dampen secondary shade on baked 96x32
uniform int armor_levels : hint_range(0, 8) = 8;
uniform float armor_threshold : hint_range(0.0, 1.0) = 0.65;
uniform int dark_levels : hint_range(0, 8) = 2;
uniform float dark_threshold : hint_range(0.0, 1.0) = 0.70;
uniform int lens_levels : hint_range(0, 8) = 3;
uniform float lens_threshold : hint_range(0.0, 1.0) = 0.10;
uniform bool lens_emissive = false;
uniform vec3 fx_emission : source_color = vec3(0.0);
uniform vec2 texture_uv_scale = vec2(1.0);
uniform vec2 texture_uv_offset = vec2(0.0);
uniform bool use_vertex_color = false;
// Only BASE NEXUS uses a raised face-brightness minimum; all other scenes
// retain the existing physical/look grading without an added draw pass.
uniform float scene_min_brightness : hint_range(0.0, 1.0) = 0.0;
// Alpha zero = preserve original color; negative finish = original finish.
uniform vec4 paint_all : source_color = vec4(0.0);
uniform vec4 paint_armor : source_color = vec4(0.0);
uniform vec4 paint_mechanism : source_color = vec4(0.0);
uniform vec4 paint_lens : source_color = vec4(0.0);
uniform vec2 finish_all = vec2(-1.0);
uniform vec2 finish_armor = vec2(-1.0);
uniform vec2 finish_mechanism = vec2(-1.0);
uniform vec2 finish_lens = vec2(-1.0);
uniform bool paint_use_mask = false;
uniform sampler2D paint_mask : hint_default_white, filter_nearest, repeat_disable;
// Seven-zone paint (scripts/sera_paint_zones.gd). The map holds one zone number per texel.
// zone_finish = roughness, metallic (negative keeps the original), authored brightness of the zone (negative = restored).
uniform bool zone_use_map = false;
uniform sampler2D zone_map : hint_default_black, filter_nearest, repeat_disable;
uniform vec4 zone_color[8] : source_color;
uniform vec3 zone_finish[8];
// Authored brightness for paint_all. Zero keeps the former darker mixing of old saves.
uniform float paint_bright = 0.0;

float sera_band_brightness(int levels, float threshold, float lighting) {
    if (levels < 2) {
        return 1.0;
    }
    // This is the IRIS material shader's step/threshold quantizer.
    float shifted = clamp(lighting + 0.5 - threshold, 0.0, 0.99999);
    float band = floor(shifted * float(levels));
    return mix(0.55, 1.05, band / float(levels - 1));
}

#include "res://shaders/sera_surface_wear.gdshaderinc"
#include "res://shaders/sera_armor_cel.gdshaderinc"

#include "res://shaders/sera_far_side.gdshaderinc"
#include "res://shaders/sera_groove.gdshaderinc"

// Each palette occupies one row. Four index bytes per RGBA texel.
// Treat indices as raw bytes even on mobile. The compatibility renderer uses sRGB output.
uniform highp sampler2D player_atlas : filter_nearest, repeat_disable;
uniform highp vec4 player_rect = vec4(0.0);

vec3 player_color(highp vec2 coord) {
    highp ivec2 xy = clamp(ivec2(floor(coord * player_rect.xy)), ivec2(0), ivec2(player_rect.xy) - ivec2(1));
    highp int loc = (xy.y * int(player_rect.x) + xy.x) * int(player_rect.z);
    highp int row = int(player_rect.w);
    highp ivec4 codes = ivec4(round(texelFetch(player_atlas,
        ivec2((loc >> 2) & 1023, row + 1 + (loc >> 12)), 0) * 255.0));
    highp int k = codes[loc & 3];
    if (player_rect.z > 1.5) {
        k += 256 * codes[(loc & 3) + 1];
    }
    vec3 rgb = texelFetch(player_atlas, ivec2(k, row), 0).rgb;
    return rgb;
}

#include "res://shaders/sera_equipment_atlas.gdshaderinc"

void fragment() {
    vec2 color_uv = UV * texture_uv_scale + texture_uv_offset;
    vec3 pixel_color = af_region.x > 0.0 ? af_read(color_uv) :
        (player_rect.x > 0.0 ? player_color(color_uv) : texture(source_texture, color_uv).rgb);
    vec3 original = pixel_color * source_tint.rgb;
    if (use_vertex_color) {
        original *= COLOR.rgb;
    }
    // Provisional visual material selection from authored palette plus part
    // location/name hint. Compare BEFORE red-tint, preserving authored B paint.
    vec3 classify_color = iris_palette ? pixel_color : original;
    float high = max(classify_color.r,
        max(classify_color.g, classify_color.b));
    float low = min(classify_color.r,
        min(classify_color.g, classify_color.b));
    float grayness = high - low;
    bool iris_cyan = iris_palette && distance(pixel_color,
        vec3(43.0, 141.0, 173.0) / 255.0) < 0.075;
    // Do not call blue/grey SOLID armor a lens based on its hue. The lens
    // preset applies only to the authored multi-color iris or tagged optics.
    bool cyan = iris_cyan || (material_hint == 3 &&
        classify_color.b > classify_color.r * 1.38 &&
        classify_color.g > classify_color.r * 1.26 &&
        classify_color.g > 0.18 && classify_color.b > 0.23);
    // UV colors are baked directional tones; mid/dark atlas pixels may be
    // shadow-facing ARMOR, not separate mechanism. Prefer authored position
    // or mesh naming for standard 96x32 equipment. On IRIS' standalone
    // 16x16 atlas, light-grey shell vs two dark-grey frame tones are distinct.
    // This works with both sRGB and linear GL color sampling.
    bool dark_pixel = iris_palette ? (high < 0.45 && !cyan) :
        (material_hint == 2 && high < 0.70 && grayness < 0.24);
    int kind = force_armor ? 0 : (cyan ? 2 : (dark_pixel ? 1 : 0));
    int levels = kind == 2 ? lens_levels : (
        kind == 1 ? dark_levels : armor_levels);
    float threshold = kind == 2 ? lens_threshold : (
        kind == 1 ? dark_threshold : armor_threshold);
    // In fragment(), NORMAL is in VIEW space. Convert to WORLD space before
    // comparing against the fixed world light, so orbiting the preview
    // camera cannot change which authored side is in shadow.
    // Derive one geometric normal per rasterized triangle, rather than
    // interpolating vertex normals. Orient it to the authored facing side.
    // VERTEX is view-space here; this also handles nonuniform instance scale.
    vec3 face = cross(dFdx(VERTEX), dFdy(VERTEX));
    vec3 authored_normal = normalize(NORMAL);
    float face_length_sq = dot(face, face);
    vec3 flat_normal = authored_normal;
    if (face_length_sq > 1e-20) {
        flat_normal = face * inversesqrt(face_length_sq);
        if (dot(flat_normal, authored_normal) < 0.0) {
            flat_normal = -flat_normal;
        }
    }
    // 丸い所の印(UV2.x = 1)がある頂点だけ、入れてある向きでなめらかに描く。印の無い形は今までどおり平ら。
    if (UV2.x > 0.5) {
        flat_normal = authored_normal;
    }
    // 分割線の溝。UV2.y が 1〜2 の細い帯だけ、板の色に影と縁の光を付ける。
    vec2 groove = vec2(0.0);
    if (UV2.y > 0.9) {
        groove = sera_groove_cut(flat_normal, dFdx(VERTEX), dFdy(VERTEX), dFdx(UV2.y), dFdy(UV2.y), UV2.y,
            (VIEW_MATRIX * vec4(normalize(vec3(-0.45, 0.65, 0.70)), 0.0)).xyz);
    }
    vec3 world_normal = normalize((INV_VIEW_MATRIX *
        vec4(flat_normal, 0.0)).xyz);
    float illumination = clamp(
        dot(world_normal, normalize(vec3(-0.45, 0.65, 0.70)))
        * 0.5 + 0.5, 0.0, 1.0);
    float multiplier = sera_band_brightness(levels, threshold, illumination);
    // Keep optics unchanged; remove quantization, not geometry lighting.
    if (kind != 2 && levels >= 2) {
        float continuous = mix(0.55, 1.05, clamp(illumination + 0.5 - threshold, 0.0, 1.0));
        multiplier = mix(continuous, multiplier, clamp(sera_cel_strength, 0.0, 1.0));
    }
    // The 96x32 atlas already has a direction-based three-tone paint job;
    // apply only half the additional shadow difference to avoid double
    // darkening while keeping the requested 8/2/3-step threshold positions.
    if (baked_palette) {
        multiplier = mix(1.0, multiplier, 0.50);
    }
    multiplier = max(multiplier, scene_min_brightness);
    vec4 paint = kind == 2 ? paint_lens : (kind == 1 ? paint_mechanism : paint_armor);
    vec2 finish = kind == 2 ? finish_lens : (kind == 1 ? finish_mechanism : finish_armor);
    if (paint_all.a > 0.0) { paint = paint_all; }
    if (finish_all.x >= 0.0) { finish.x = finish_all.x; }
    if (finish_all.y >= 0.0) { finish.y = finish_all.y; }
    float bright = paint_bright;
    bool zoned = false;
    if (zone_use_map) {
        int zone = clamp(int(texture(zone_map, UV * texture_uv_scale + texture_uv_offset).r * 255.0 + 0.5), 0, 7);
        zoned = zone_color[zone].a > 0.0 || zone_finish[zone].x >= 0.0 || zone_finish[zone].y >= 0.0;
        if (zone_finish[zone].z < 0.0) { // put back to the authored look, above any older paint
            paint = vec4(0.0);
            finish = vec2(-1.0);
        }
        if (zone_color[zone].a > 0.0) {
            paint = zone_color[zone];
            bright = zone_finish[zone].z;
        }
        if (zone_finish[zone].x >= 0.0) { finish.x = zone_finish[zone].x; }
        if (zone_finish[zone].y >= 0.0) { finish.y = zone_finish[zone].y; }
    }
    float mask = 1.0;
    float detail = 1.0;
    if (paint.a > 0.0 || finish.x >= 0.0 || finish.y >= 0.0) {
        mask = paint_use_mask && !zoned ? texture(paint_mask, UV * texture_uv_scale + texture_uv_offset).r : 1.0;
        detail = pow(clamp(max(original.r, max(original.g, original.b)), 0.0, 1.0), 0.55);
        if (bright > 0.0 && paint.a > 0.0) {
            // The chosen colour is shown as chosen; panel lines, wear and grime stay as tone around it.
            vec3 authored = use_vertex_color ? pixel_color * COLOR.rgb : pixel_color;
            detail = min(pow(max(authored.r, max(authored.g, authored.b)) / bright, 0.55), 1.12);
        }
        original = mix(original, paint.rgb * detail, paint.a * mask);
    }
    // Preserve authored black details and relative tonal variation. Classify
    // above using ORIGINAL color; user paint cannot turn armor into a lens.
    vec4 wear_result = (kind == 2 || lens_emissive || material_hint == 3) ? vec4(original, 1.0) : sera_surface_wear(original);
    original = wear_result.rgb;
    vec3 shaded = original * multiplier;
    if (character_cel && kind != 2 && levels >= 2) {
        float alloy = mix(0.32, max(finish.y, 0.0), finish.y >= 0.0 ? mask : 0.0);
        float gloss = mix(1.0, 1.65 * (1.0 - finish.x), finish.x >= 0.0 ? mask : 0.0);
        shaded = sera_armor_cel(original, flat_normal, alloy, gloss, wear_result.a, baked_palette);
        if (raven_surface != 0 && sera_cel_strength > 0.0) {
            shaded = sera_raven_finish(shaded, original, flat_normal, raven_surface,
                gloss, wear_result.a, paint.a > 0.0 ? mask : 0.0);
        }
    } else if (!character_cel && kind != 2 && environment_cel_strength > 0.0) {
        shaded = sera_world_cel(shaded, world_normal, environment_cel_strength, environment_cel_gloss);
        shaded = max(shaded, original * scene_min_brightness);
    }
    // Existing renderer is unshaded: explicit stylized highlight, not PBR.
    if (finish.x >= 0.0 || finish.y >= 0.0) {
        float roughness = finish.x < 0.0 ? 0.65 : finish.x;
        float metal = max(finish.y, 0.0);
        vec3 light_view = normalize((VIEW_MATRIX * vec4(normalize(vec3(-0.45, 0.65, 0.70)), 0.0)).xyz);
        vec3 half_vector = normalize(light_view + normalize(VIEW));
        float highlight = pow(max(dot(flat_normal, half_vector), 0.0), mix(64.0, 4.0, roughness));
        shaded += mix(vec3(1.0), original, metal) * highlight * (1.0 - roughness) * (0.22 + metal * 0.25) * mask * detail * wear_result.a;
    }
    if (groove.x + groove.y > 0.0) {
        shaded = sera_groove_color(clamp(shaded, vec3(0.0), vec3(1.0)), groove);
    }
    EMISSION = fx_emission;
    if (kind == 2 && lens_emissive) {
        // Not active for the user-supplied preset (lens_lit=false).
        shaded = mix(original, vec3(0.30, 0.82, 1.0), 0.67);
        EMISSION += vec3(0.09, 0.29, 0.43);
    }
    ALBEDO = clamp(shaded, vec3(0.0), vec3(1.0));
    ALBEDO = sera_far_side(ALBEDO);
    EMISSION *= sera_far_glow();
}
