shader_type spatial;
// Open lamp cone. Brightest near the fitting and towards the silhouette
// centre; UV.y runs from the lamp (0) to the work surface (1).
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
uniform vec3 tint : source_color = vec3(0.70, 0.88, 0.95);
uniform float strength = 0.22;

void fragment() {
    float face = abs(dot(normalize(NORMAL), normalize(VIEW)));
    float fade = (1.0 - smoothstep(0.55, 1.0, UV.y)) * smoothstep(0.0, 0.04, UV.y);
    ALBEDO = tint;
    ALPHA = clamp(smoothstep(0.12, 0.85, face) * mix(0.55, 1.0, fade) * fade * strength, 0.0, 1.0);
}
