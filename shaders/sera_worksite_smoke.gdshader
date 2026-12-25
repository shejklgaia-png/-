shader_type spatial;
// Flat-faced rising puffs. INSTANCE_CUSTOM: phase, sway, size, speed.
render_mode unshaded, cull_back, shadows_disabled, depth_draw_never;
uniform vec3 near_tint : source_color = vec3(0.55, 0.59, 0.62);
uniform vec3 far_tint : source_color = vec3(0.42, 0.48, 0.52);
uniform float rise = 12.0;
uniform vec2 wind = vec2(11.0, -3.0);
varying float life;
varying float lit;

void vertex() {
    life = fract(INSTANCE_CUSTOM.x + TIME * 0.045 * INSTANCE_CUSTOM.w);
    float size = INSTANCE_CUSTOM.z * mix(0.80, 3.0, life);
    VERTEX *= size;
    VERTEX.y += life * rise;
    VERTEX.xz += wind * life * life + vec2(sin(life * 7.0 + INSTANCE_CUSTOM.y), 0.0) * 0.8 * life;
    lit = 0.80 + 0.20 * clamp(dot(normalize(NORMAL), normalize(vec3(-0.45, 0.75, 0.45))), -1.0, 1.0);
}

void fragment() {
    ALBEDO = mix(near_tint, far_tint, life) * lit;
    ALPHA = 0.72 * smoothstep(0.0, 0.08, life) * (1.0 - smoothstep(0.55, 1.0, life));
}
