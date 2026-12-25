shader_type sky;
// Facility worksite sky: three-stop gradient, quiet stepped cloud bands and
// one low sun glow. No textures, no light sampling, no per-frame CPU work.
uniform vec3 zenith : source_color = vec3(0.17, 0.26, 0.34);
uniform vec3 middle : source_color = vec3(0.39, 0.53, 0.60);
uniform vec3 horizon : source_color = vec3(0.76, 0.82, 0.81);
uniform vec3 cloud : source_color = vec3(0.60, 0.70, 0.74);
uniform vec3 glow : source_color = vec3(0.95, 0.86, 0.70);
uniform vec3 glow_direction = vec3(-0.35, 0.05, -1.0);
uniform float glow_strength : hint_range(0.0, 1.0) = 0.55;
uniform float cloud_amount : hint_range(0.0, 1.0) = 0.5;

void sky() {
    vec3 d = normalize(EYEDIR);
    float h = max(d.y, 0.0);
    vec3 c = mix(horizon, middle, smoothstep(0.0, 0.17, h));
    c = mix(c, zenith, smoothstep(0.13, 0.62, h));
    // Long flat banks. Two stepped tones read as cloud, not as noise.
    float around = atan(d.x, -d.z);
    float drift = TIME * 0.0016;
    float shape = sin(around * 3.1 + drift + sin(h * 31.0) * 0.55)
        + 0.62 * sin(around * 7.3 - drift * 1.7 + h * 43.0)
        + 0.34 * sin(around * 15.1 + h * 71.0 + 1.3);
    float lane = smoothstep(0.035, 0.085, h) * (1.0 - smoothstep(0.26, 0.50, h));
    float bank = smoothstep(0.26, 0.34, shape * 0.5 * lane) * 0.55
        + smoothstep(0.52, 0.60, shape * 0.5 * lane) * 0.45;
    c = mix(c, cloud, bank * cloud_amount);
    float lit = max(dot(d, normalize(glow_direction)), 0.0);
    c = mix(c, glow, clamp(pow(lit, 9.0) * 0.55 + pow(lit, 60.0) * 0.45, 0.0, 1.0)
        * glow_strength * (1.0 - smoothstep(0.10, 0.42, h)));
    COLOR = c;
}
