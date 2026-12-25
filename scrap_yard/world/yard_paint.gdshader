shader_type spatial;
// Salvage of the starter base. UV2.x picks a layer of the yard's own paints
// (enamel, zinc, iron, rust, timber, concrete), each with its worn patches;
// UV2.y = 1 marks planar mapping in metres. Vertex colour is brightness, and
// alpha 0 a self-lit lamp. The two "glow" lights are stored in model space,
// so they stay in the building when it is moved with the placement tool. No
// extra light node, shadow or pass.
render_mode diffuse_burley, specular_disabled;
uniform sampler2DArray paints : filter_linear_mipmap, repeat_enable;
uniform float gain = 1.5;
uniform float environment_cel_strength : hint_range(0.0, 1.0) = 0.60;
uniform vec4 glow_a = vec4(0.0);
uniform vec3 glow_a_tint : source_color = vec3(1.0, 0.78, 0.50);
uniform vec4 glow_b = vec4(0.0);
uniform vec3 glow_b_tint : source_color = vec3(0.56, 0.90, 1.0);
uniform float glow_strength = 1.0;
uniform float exposure = 1.0;
uniform vec3 haze : source_color = vec3(0.150, 0.196, 0.235);
// Signed distance along the view direction of the yard overview.
uniform vec2 haze_range = vec2(400.0, 500.0);
varying vec3 model_at;
varying flat vec3 model_n;
varying flat float layer;
#include "res://shaders/sera_armor_cel.gdshaderinc"

void vertex() {
    model_at = VERTEX;
    model_n = NORMAL;
    layer = UV2.x;
    UV *= 1.0 + UV2.y;
}

// Three flat steps, in the same painted language as the castings. The wrap
// keeps sides facing across the lamp out of black.
float lamp_step(vec4 lamp, vec3 at, vec3 n) {
    vec3 toward = lamp.xyz - at;
    float span = length(toward);
    float level = max(dot(n, toward / max(span, 0.001)) * 0.72 + 0.28, 0.0) * clamp(1.0 - span / max(lamp.w, 0.001), 0.0, 1.0);
    return 0.30 * smoothstep(0.03, 0.05, level) + 0.32 * smoothstep(0.16, 0.19, level)
        + 0.38 * smoothstep(0.36, 0.40, level);
}

void fragment() {
    float lamp = 1.0 - COLOR.a;
    vec3 pigment = COLOR.rgb * mix(gain * texture(paints, vec3(UV, layer)).rgb, vec3(1.0), lamp);
    vec3 n = normalize((INV_VIEW_MATRIX * vec4(normalize(NORMAL), 0.0)).xyz);
    // Wet metal: upper faces carry a cold sky sheen in the rain.
    vec3 sky = vec3(0.030, 0.038, 0.046) * smoothstep(0.55, 0.95, n.y);
    vec3 shaded = sera_world_cel(pigment, n, environment_cel_strength, 0.24) * exposure + sky;
    vec3 mn = normalize(model_n);
    vec3 warm = glow_a_tint * lamp_step(glow_a, model_at, mn) + glow_b_tint * lamp_step(glow_b, model_at, mn);
    float fog = smoothstep(haze_range.x, haze_range.y, -VERTEX.z);
    // Paint and light are both display values here, as in the worksites: the
    // Compatibility lit path writes them out without an sRGB curve.
    ALBEDO = shaded * (1.0 - lamp) * (1.0 - fog);
    EMISSION = mix(mix((pigment + vec3(0.02)) * warm * glow_strength, pigment, lamp), haze, fog);
    ROUGHNESS = 0.9;
}
