shader_type spatial;
// RENDER_POLICY: ENERGY_OUT_WAVE; depth_test=on
// A short box encloses one piece of the kerf. Shade the opaque surface
// INSIDE it, never the box itself or a quad floating above the armour.
render_mode unshaded, blend_mix, cull_back, depth_draw_never, shadows_disabled, fog_disabled;
uniform sampler2D surface_depth : hint_depth_texture, repeat_disable, filter_nearest;
uniform sampler2D visible_ids : filter_nearest, repeat_disable;
uniform bool mask_actors = false;
uniform float elapsed = 0.0;
uniform float stroke_length = 0.0;
uniform bool fast_pass = false;
uniform float lifetime = 2.4;
varying vec3 center;
varying vec4 along;
varying vec4 across;
varying vec4 inward;
varying vec4 times;

void vertex() {
    center = MODELVIEW_MATRIX[3].xyz;
    vec3 x = MODELVIEW_MATRIX[0].xyz;
    vec3 y = MODELVIEW_MATRIX[1].xyz;
    vec3 z = MODELVIEW_MATRIX[2].xyz;
    along = vec4(normalize(x), length(x));
    across = vec4(normalize(y), length(y));
    inward = vec4(normalize(z), length(z));
    times = INSTANCE_CUSTOM; // birth at each end, distance from entry, unpadded length
}

void fragment() {
    // Existing outline IDs encode an enemy in G=1/8, player in G=1/8+1/32.
    // Keep the player's weapon and scenery clean even inside the projection.
    if (mask_actors) {
        float role = textureLod(visible_ids, SCREEN_UV, 0.0).g;
        if (role < 0.06 || role > 0.14) { discard; }
    }
    float depth = textureLod(surface_depth, SCREEN_UV, 0.0).r;
    #if CURRENT_RENDERER == RENDERER_COMPATIBILITY
        vec3 ndc = vec3(SCREEN_UV, depth) * 2.0 - 1.0;
    #else
        vec3 ndc = vec3(SCREEN_UV * 2.0 - 1.0, depth);
    #endif
    vec4 h = INV_PROJECTION_MATRIX * vec4(ndc, 1.0);
    if (abs(h.w) < 0.000001) { discard; }
    vec3 surface = h.xyz / h.w;
    if ((INV_VIEW_MATRIX * vec4(surface, 1.0)).y < 0.025) { discard; }
    vec3 v = surface - center;
    if (abs(dot(v, inward.xyz)) > 0.5 * inward.w) { discard; }
    float x = dot(v, along.xyz) + 0.5 * times.w;
    float y = dot(v, across.xyz);
    float u = clamp(x, 0.0, times.w);
    float s = times.z + u;
    float tip = stroke_length;
    float birth = mix(times.x, times.y, u / max(times.w, 0.0001));
    if (fast_pass) {
        tip *= min(1.0, elapsed / 0.037);
        birth = 0.037 * s / max(0.001, stroke_length);
        if (s > tip + 0.015) { discard; }
    }
    float t = max(0.0, elapsed - birth);
    float melt = 1.0 - smoothstep(0.05, 0.90, t);
    float end_dist = max(0.0, min(s, stroke_length - s));
    float taper = 0.63 + 0.37 * smoothstep(0.0, 0.13, end_dist);
    float grain = sin(83.0 * s) * 0.075 + sin(211.0 * s + 1.8) * 0.055;
    float radius = across.w * 0.40 * taper * (1.0 + grain) * (0.63 + 0.37 * melt);
    float d = length(vec2(x - u, y)) / radius;
    float edge = clamp(fwidth(d), 0.04, 0.38);
    float mask = 1.0 - smoothstep(0.90 - edge, 0.90 + edge, d);
    if (mask < 0.001) { discard; }

    // White-hot bead, liquid yellow, orange scale, red-hot edges, then char.
    float heat = clamp(melt * (1.0 - 0.76 * d) + 0.05 * grain, 0.0, 1.0);
    vec3 rgb = mix(vec3(0.073, 0.035, 0.029), vec3(0.75, 0.065, 0.012), smoothstep(0.0, 0.38, heat));
    rgb = mix(rgb, vec3(1.0, 0.32, 0.015), smoothstep(0.34, 0.68, heat));
    rgb = mix(rgb, vec3(1.0, 0.82, 0.24), smoothstep(0.65, 0.92, heat));
    float bead = (1.0 - smoothstep(0.02, 0.17, t)) * (1.0 - smoothstep(0.0, 0.24, tip - s));
    rgb = mix(rgb, vec3(1.0, 0.995, 0.88), bead * (1.0 - smoothstep(0.08, 0.45, d)));
    ALBEDO = OUTPUT_IS_SRGB ? rgb : pow(rgb, vec3(2.2));
    ALPHA = mask * (0.83 + 0.17 * melt) * (1.0 - smoothstep(1.30, lifetime, t));
}
