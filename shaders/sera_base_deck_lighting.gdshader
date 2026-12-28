shader_type spatial;
// Dedicated BASE floor pass. Matches the existing 8-band unshaded armor
// treatment; only the deck gets low-frequency world-fixed illumination.
render_mode unshaded, cull_disabled, depth_draw_opaque;
uniform sampler2D source_texture : source_color, filter_nearest, repeat_disable;
uniform sampler2D relief_sheet : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D baked_sheet : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool use_baked_sheet = false;
uniform bool panel_top = false;
// BASEの広い床だけに使う明るさ。暗い所ほど持ち上げ、鋲や白線など明るい所は変えない。
// 施設の下の敷板と、作業場の床は1のまま。
uniform float deck_gain = 1.0;
uniform vec4 source_tint : source_color = vec4(1.0);
uniform vec2 texture_uv_scale = vec2(1.0);
uniform vec2 texture_uv_offset = vec2(0.0);
// Stronger floor-only framing. These are screen-position effects, not a
// fullscreen overlay: buildings, cables, VFX and UI never receive the tint.
uniform float top_edge_darkness : hint_range(0.0, 0.50, 0.01) = 0.40;
uniform float lower_corner_darkness : hint_range(0.0, 0.50, 0.01) = 0.40;
varying vec2 floor_world_xz;
#include "res://shaders/sera_armor_cel.gdshaderinc"

void vertex() {
    // MODEL_MATRIX includes each MultiMesh instance transform, so pools
    // remain anchored to world space through camera moves and GRID zoom.
    floor_world_xz = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
    vec3 authored;
    if (use_baked_sheet) {
        authored = texture(baked_sheet, UV).rgb;
    } else {
        authored = texture(source_texture,
            UV * texture_uv_scale + texture_uv_offset).rgb *
            source_tint.rgb * COLOR.rgb;
        if (panel_top) {
            vec4 detail = texture(relief_sheet, UV2);
            authored = mix(authored, detail.rgb, detail.a);
        }
    }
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
    vec3 world_normal = normalize((INV_VIEW_MATRIX *
        vec4(flat_normal, 0.0)).xyz);
    float illumination = clamp(dot(world_normal,
        normalize(vec3(-0.45, 0.65, 0.70))) * 0.5 + 0.5, 0.0, 1.0);
    float level = floor(clamp(illumination + 0.5 - 0.65,
        0.0, 0.99999) * 8.0);
    float directional_band = mix(0.55, 1.05, level / 7.0);
    float continuous = mix(0.55, 1.05, clamp(illumination + 0.5 - 0.65, 0.0, 1.0));
    directional_band = mix(continuous, directional_band, clamp(sera_cel_strength, 0.0, 1.0));

    // Broad, overlapping illumination pockets. No textures, random updates,
    // real-time shadow maps or extra viewport are used for this variation.
    vec2 p = floor_world_xz;
    float field_a = sin(p.x * 0.082 + p.y * 0.034 +
        0.54 * sin(p.y * 0.052));
    float field_b = cos(p.y * 0.096 - p.x * 0.046 +
        0.36 * sin(p.x * 0.044));
    float field_c = sin((p.x + p.y * 0.63) * 0.047 + 1.6);
    float light_variation = clamp(
        0.955 + 0.083 * field_a * field_b +
        0.063 * field_c, 0.82, 1.095);
    float coolness = clamp(0.5 + 0.5 * field_b, 0.0, 1.0);
    vec3 temperature = mix(vec3(1.016, 1.0, 0.973),
        vec3(0.978, 1.0, 1.022), coolness);
    // Restrict the vignette to the deck material. Top-edge darkness spreads
    // across the width; bottom darkening is concentrated in the two corners.
    // SCREEN_UV makes the fade stay at the displayed screen edges when the
    // camera moves, while the broad floor lighting stays world-anchored.
    float top_fade = 1.0 - smoothstep(0.0, 0.34, SCREEN_UV.y);
    vec2 left_pos = (SCREEN_UV - vec2(-0.08, 1.10)) /
        vec2(0.56, 0.56);
    vec2 right_pos = (SCREEN_UV - vec2(1.08, 1.10)) /
        vec2(0.56, 0.56);
    float left_corner = 1.0 - smoothstep(0.05, 1.0,
        dot(left_pos, left_pos));
    float right_corner = 1.0 - smoothstep(0.05, 1.0,
        dot(right_pos, right_pos));
    float corner_fade = max(left_corner, right_corner);
    float screen_vignette = clamp(top_edge_darkness * top_fade +
        lower_corner_darkness * corner_fade, 0.0, 0.50);
    vec3 deck_color = sera_world_cel(authored * directional_band, world_normal, 0.20, 0.0);
    float deck_luma = dot(deck_color, vec3(0.2126, 0.7152, 0.0722));
    deck_color *= max(1.0, deck_gain / (1.0 + (deck_gain - 1.0) * deck_luma * 1.2));
    ALBEDO = clamp(deck_color *
        light_variation * temperature * (1.0 - screen_vignette),
        vec3(0.0), vec3(1.0));
}
