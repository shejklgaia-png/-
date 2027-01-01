shader_type canvas_item;
// Present the exact same Bittaran visible-ID pixels inside native UI
// SubViewports. All ID encoding, ownership, width and sampling run through
// the identical shared include; only the required CanvasItem output differs.
render_mode blend_mix;
#include "res://scrap_yard/shaders/sera_visible_mesh_id_outline_core.gdshaderinc"

// 3棟のどの近傍にも届かない地面と空だけを除外。重なりと隠れは元のIDで解決する。
uniform vec4 yard_regions[3];
bool near_facility(vec2 uv, vec4 area) {
    return all(greaterThanEqual(uv, area.xy)) && all(lessThanEqual(uv, area.zw));
}

void fragment() {
    if (!near_facility(UV, yard_regions[0]) && !near_facility(UV, yard_regions[1]) &&
            !near_facility(UV, yard_regions[2])) {
        discard;
    }
    float alpha = sera_visible_id_ink_alpha(UV);
    if (alpha < 0.001) {
        discard;
    }
    COLOR = vec4(ink_color.rgb, alpha);
}
