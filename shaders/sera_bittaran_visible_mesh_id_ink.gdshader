shader_type spatial;
// The *same* visible-ID outline algorithm as Bittaran is shared by BASE,
// NEXUS architecture/full-body, CRATE, part previews and ordinary combat.
// Only the numeric, per-element width profile differs.
render_mode unshaded, fog_disabled, blend_mix, cull_disabled, depth_test_disabled, depth_draw_never;
#include "res://shaders/sera_visible_mesh_id_outline_core.gdshaderinc"

void vertex() {
    // Exactly the established Bittaran clip-space fullscreen quad.
    POSITION = vec4(VERTEX.xy * 2.0, 1.0, 1.0);
}

// BASE-only overlay. Role 2 is visible facility geometry, not a bounding
// shape; mesh IDs within one role are intentionally ignored for selection.
uniform bool facility_selection_enabled = false;
uniform vec4 facility_selection_color : source_color = vec4(1.0);
uniform float facility_selection_width = 4.5;
// NEXUS profile 4 only: existing visible ID already distinguishes scenery
// from the interactive equipment, actors and protected emissive cores.
// Composite a low-contrast blue-grey veil over the actual background pixels,
// INCLUDING its mesh seams. No new screen texture or viewport is required.
uniform vec4 nexus_scenery_tint : source_color = vec4(0.345, 0.335, 0.320, 1.0);
uniform float nexus_scenery_filter = 0.28;
// Same ID pass, exact tagged exhibit silhouette on room pixels as well as
// empty/depth-only pixels. No new texture, draw pass or proxy geometry.
uniform vec4 nexus_exhibit_bounds = vec4(0.0);
uniform vec4 nexus_exhibit_selection_color : source_color = vec4(0.0);
uniform float nexus_exhibit_selection_width = 4.5;

vec2 nexus_exhibit_outer_ink(vec2 uv, float existing_black) {
    if (scene_profile != 4 ||
            nexus_exhibit_bounds.z <= nexus_exhibit_bounds.x ||
            nexus_exhibit_bounds.w <= nexus_exhibit_bounds.y ||
            uv.x < nexus_exhibit_bounds.x || uv.x > nexus_exhibit_bounds.z ||
            uv.y < nexus_exhibit_bounds.y || uv.y > nexus_exhibit_bounds.w) {
        return vec2(0.0);
    }
    float black_width = nexus_exhibit_ink_enabled && existing_black < 0.999 ?
        sera_outer_width(1) : 0.0;
    float selected_width = nexus_exhibit_selection_color.a > 0.001 ?
        nexus_exhibit_selection_width : 0.0;
    float width = max(black_width, selected_width);
    if (width < 0.001) { return vec2(0.0); }
    vec3 center = sera_sample_visible_id(uv);
    // The outer contour never eats into the actor or paints emission cores.
    // The scan hoop and other opaque geometry resolve in the existing depth
    // pass, so only the visible edge (not the hidden body) can seed the ink.
    if (sera_is_nexus_exhibit(center) || sera_role_of(center) == 7) {
        return vec2(0.0);
    }
    vec2 result = vec2(0.0);
    int radius = sera_search_radius(width);
    for (int dy = -radius; dy <= radius; dy++) {
        for (int dx = -radius; dx <= radius; dx++) {
            if ((dx == 0 && dy == 0) || !sera_in_disk(dx, dy, width)) {
                continue;
            }
            vec2 offset = vec2(float(dx), float(dy)) * mesh_id_texel;
            if (!sera_is_nexus_exhibit(sera_sample_visible_id(uv + offset))) {
                continue;
            }
            if (sera_in_disk(dx, dy, black_width)) { result.x = 1.0; }
            if (sera_in_disk(dx, dy, selected_width)) { result.y = 1.0; }
            if ((black_width < 0.001 || result.x > 0.5) &&
                    (selected_width < 0.001 || result.y > 0.5)) {
                return result;
            }
        }
    }
    return result;
}

float facility_selection_coverage(vec2 uv, float black_alpha) {
    int role = sera_role_of(sera_sample_visible_id(uv));
    bool inside = role == 2;
    // Do not paint on foreground props, CRATE or protected emissive cores.
    // Outside pixels can only receive the line in the existing ink halo.
    if (!inside && (role != 0 || black_alpha < 0.001)) {
        return 0.0;
    }
    // Center the 4.5 display-pixel stroke on the actual visible boundary.
    float half_width = facility_selection_width * 0.5;
    int radius = sera_search_radius(half_width + 0.5);
    float nearest = half_width + 1.0;
    for (int dy = -radius; dy <= radius; dy++) {
        for (int dx = -radius; dx <= radius; dx++) {
            if (dx == 0 && dy == 0) { continue; }
            vec2 offset = vec2(float(dx), float(dy));
            float distance_px = length(offset * output_px_per_id_pixel);
            if (distance_px >= nearest) { continue; }
            int other = sera_role_of(sera_sample_visible_id(
                uv + offset * mesh_id_texel));
            // Protected emission is not a hole in the facility surface.
            if (other == 7) { continue; }
            if ((other == 2) != inside) {
                nearest = distance_px;
            }
        }
    }
    return clamp(half_width + 1.0 - nearest, 0.0, 1.0);
}

void fragment() {
    float alpha = sera_visible_id_ink_alpha(SCREEN_UV);
    vec2 exhibit_ink = nexus_exhibit_outer_ink(SCREEN_UV, alpha);
    alpha = max(alpha, exhibit_ink.x * ink_color.a);
    float selection = 0.0;
    vec3 selection_rgb = facility_selection_color.rgb;
    if (facility_selection_enabled) {
        selection = facility_selection_coverage(SCREEN_UV, alpha) *
            facility_selection_color.a;
    }
    if (scene_profile == 4 && exhibit_ink.y > 0.0) {
        selection = exhibit_ink.y * nexus_exhibit_selection_color.a;
        selection_rgb = nexus_exhibit_selection_color.rgb;
    }
    // Premultiplied intermediate, then ordinary alpha blending at output.
    // Scenery tint sits OVER its black seams rather than behind them. Roles
    // 1/2 (SERA and interactive equipment), 7 (emission), and other profiles
    // are unchanged. The existing selection line remains on top.
    float veil = 0.0;
    if (scene_profile == 4 &&
            sera_role_of(sera_sample_visible_id(SCREEN_UV)) == 4) {
        veil = clamp(nexus_scenery_filter, 0.0, 1.0);
    }
    float base_alpha = veil + alpha * (1.0 - veil);
    vec3 base_rgb = nexus_scenery_tint.rgb * veil +
        ink_color.rgb * alpha * (1.0 - veil);
    float combined = selection + base_alpha * (1.0 - selection);
    if (combined < 0.001) {
        discard;
    }
    ALBEDO = (selection_rgb * selection +
        base_rgb * (1.0 - selection)) / combined;
    ALPHA = combined;
}
