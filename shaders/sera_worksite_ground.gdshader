shader_type spatial;
// One quad replaces about 97,000 triangles of deck planks. Plates, seams,
// painted lanes and light pools are evaluated in world metres and fade out
// before they alias, so the far deck stays calm at 648x384.
render_mode unshaded, cull_back, shadows_disabled;
uniform vec3 steel : source_color = vec3(0.150, 0.184, 0.216);
uniform vec3 steel_alt : source_color = vec3(0.196, 0.232, 0.262);
uniform vec3 seam : source_color = vec3(0.070, 0.090, 0.112);
uniform vec3 paint : source_color = vec3(0.60, 0.55, 0.42);
uniform vec3 haze : source_color = vec3(0.60, 0.70, 0.72);
uniform vec2 haze_range = vec2(58.0, 175.0);
// xz centre, radius, strength
uniform vec4 pool_a = vec4(0.0);
uniform vec3 pool_a_tint : source_color = vec3(1.0);
uniform vec4 pool_b = vec4(0.0);
uniform vec3 pool_b_tint : source_color = vec3(1.0);
// x centre, z start, z end, half width. Zero width disables a lane.
uniform vec4 lane_a = vec4(0.0);
uniform vec4 lane_b = vec4(0.0);
varying vec3 at;

float hash(vec2 p) {
    return fract(sin(dot(p, vec2(41.7, 289.1))) * 9173.13);
}

float stripe(float distance_m, float half_width, float px) {
    // Coverage stays proportional once the line is thinner than a pixel.
    float shown = max(half_width, px * 0.5);
    return (1.0 - smoothstep(shown - px * 0.35, shown + px * 0.65, abs(distance_m)))
        * clamp(half_width / max(px * 0.5, 0.0001), 0.0, 1.0);
}

float lane_paint(vec4 lane, vec2 p, vec2 px) {
    if (lane.w <= 0.0) { return 0.0; }
    float along = step(lane.y, p.y) * step(p.y, lane.z);
    float sides = max(stripe(p.x - lane.x - lane.w, 0.09, px.x),
        stripe(p.x - lane.x + lane.w, 0.09, px.x));
    float dash = step(fract((p.y - lane.y) / 5.6), 0.42);
    float middle = stripe(p.x - lane.x, 0.10, px.x) * dash;
    return max(sides * 0.62, middle) * along;
}

vec3 lit_pool(vec3 base, vec4 pool, vec3 tint, vec2 p) {
    if (pool.z <= 0.0) { return base; }
    float r = length(p - pool.xy) / pool.z;
    // Three soft steps: a painted pool of light, not a blurry disc.
    float f = 0.40 * (1.0 - smoothstep(0.93, 1.0, r))
        + 0.33 * (1.0 - smoothstep(0.62, 0.70, r))
        + 0.27 * (1.0 - smoothstep(0.34, 0.42, r));
    return base + (base * 1.9 + vec3(0.012)) * tint * f * pool.w;
}

void vertex() {
    at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
    vec2 p = at.xz;
    vec2 px = max(fwidth(p), vec2(0.0001));
    // 12m bays are whole, halved or quartered. No running bond: staggered
    // narrow boards made the previous deck read as timber.
    vec2 bay = floor(p / 12.0);
    float pick = hash(bay);
    vec2 local = p - bay * 12.0;
    vec2 cut = vec2(pick < 0.62 ? 6.0 : 12.0, fract(pick * 7.31) < 0.62 ? 6.0 : 12.0);
    vec2 cell = floor(local / cut);
    vec2 q = local - cell * cut;
    vec2 edge = min(q, cut - q);
    float tone = hash(bay * 3.0 + cell + 0.5);
    float far_mix = clamp(max(px.x, px.y) / 1.6, 0.0, 1.0);
    vec3 c = mix(steel, steel_alt, mix(floor(tone * 4.0) / 3.0, 0.45, far_mix));
    float line = max(stripe(edge.x, 0.075, px.x), stripe(edge.y, 0.075, px.y));
    c = mix(c, seam, line * 0.85);
    // Lit plate lip on the sun side of each seam.
    vec2 lip = abs(q - vec2(0.24));
    c += steel_alt * 0.34 * max(stripe(lip.x, 0.05, px.x), stripe(lip.y, 0.05, px.y))
        * (1.0 - line);
    // Lifting-eye marks at bay corners, as on the BASE field deck.
    vec2 corner = min(local, 12.0 - local);
    float mark = (step(corner.x, 1.25) * stripe(corner.y - 0.55, 0.07, px.y)
        + step(corner.y, 1.25) * stripe(corner.x - 0.55, 0.07, px.x));
    c = mix(c, vec3(0.42, 0.47, 0.50), clamp(mark, 0.0, 1.0) * 0.40);
    c = mix(c, paint, clamp(lane_paint(lane_a, p, px) + lane_paint(lane_b, p, px), 0.0, 1.0) * 0.72);
    c = lit_pool(c, pool_a, pool_a_tint, p);
    c = lit_pool(c, pool_b, pool_b_tint, p);
    float d = length(VERTEX);
    ALBEDO = mix(c, haze, smoothstep(haze_range.x, haze_range.y, d) * 0.90);
}
