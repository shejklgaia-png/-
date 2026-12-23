// SERA_WEAR_V1: part-local, deterministic, opaque single pass.
// x = combat damage stage, y = age stage, z = stable seed, w = pixel size.
// Plain uniforms on purpose. Per-instance ones come from one bank of 256 slots
// that every loaded equipment set fills, hidden parts included. A mesh left
// without a slot reads outside the bank and flashes as bare metal on phones.
uniform vec4 sera_wear_state = vec4(1.0, 1.0, 0.0, 0.0022);
uniform int sera_wear_material = 0; // steel, nonferrous, composite, protected
uniform vec3 sera_wear_min = vec3(0.0);
uniform vec3 sera_wear_max = vec3(0.0);
varying vec3 sera_wear_position;
varying vec3 sera_wear_normal;

void vertex() {
    sera_wear_position = VERTEX;
    sera_wear_normal = NORMAL;
}

float sera_wear_hash(vec3 p) {
    p = fract(p * vec3(0.1031, 0.1030, 0.0973));
    p += dot(p, p.yxz + 33.33);
    return fract((p.x + p.y) * p.z);
}

// rgb = material colour after wear; a = remaining authored highlight.
vec4 sera_surface_wear(vec3 base) {
    float damage = clamp(sera_wear_state.x - 1.0, 0.0, 4.0);
    float age = clamp(sera_wear_state.y - 1.0, 0.0, 4.0);
    float severity = max(damage, age);
    if (severity <= 0.0 || sera_wear_material == 3) {
        return vec4(base, 1.0);
    }
    vec3 p = floor(sera_wear_position / max(sera_wear_state.w, 0.001));
    vec3 n = abs(sera_wear_normal);
    float seed = sera_wear_state.z;
    // Dominant local plane: the damage travels with the rigid part, not the camera.
    vec2 uv = n.x >= n.y && n.x >= n.z ? p.zy :
        (n.y >= n.z ? p.xz : p.xy);
    vec2 block = floor(uv / 13.0);
    vec2 f = mod(uv, 13.0);
    float patch = sera_wear_hash(vec3(block, seed));
    float grain = sera_wear_hash(vec3(uv, seed + 3.0));
    float rough = 1.0;
    vec3 col = base;
    // Second-nearest AABB plane approximates exposed corners/edges, not curvature.
    vec3 gap = max(min(sera_wear_position-sera_wear_min,sera_wear_max-sera_wear_position),vec3(0.0)) /
        max(sera_wear_state.w,0.001);
    float edge_distance = max(min(gap.x,gap.y),min(max(gap.x,gap.y),gap.z));
    float edge_bias = 1.0-smoothstep(1.0,6.0,edge_distance);
    float active = step(1.0 - (0.045+0.065*edge_bias) * severity, patch);
    vec2 center = vec2(3.0 + floor(sera_wear_hash(vec3(block, seed + 7.0)) * 7.0),
        3.0 + floor(sera_wear_hash(vec3(block, seed + 11.0)) * 7.0));
    float radius = 0.9 + severity * 0.85;
    float dist = length((f - center) * vec2(1.0, 1.28));
    float chip = active * step(dist, radius + (grain - 0.5) * 2.1);
    float scratch_line = abs(f.y - center.y - floor((f.x - center.x) * 0.35));
    float scratch = active * step(scratch_line, 0.1) * step(abs(f.x-center.x), 1.0+severity*1.2);
    float scratch_edge = active * step(abs(scratch_line-1.0), 0.1) *
        step(abs(f.x-center.x), severity*1.1);
    vec3 substrate = sera_wear_material == 2 ? vec3(0.14,0.15,0.16) : vec3(0.28,0.30,0.32);
    col = mix(col, substrate, chip * 0.88);
    col = mix(col, vec3(0.09,0.10,0.11), scratch * 0.80);
    col = mix(col, vec3(0.48,0.50,0.51), scratch_edge * 0.50);
    // Impact craters are dry, dark depressions. Rust requires age, not HP loss.
    float pit = active * step(2.0, severity) * step(dist, radius * (0.24 + severity*0.10));
    col = mix(col, vec3(0.035,0.041,0.047), pit * 0.92);
    float lip = active * step(2.0,severity) * step(abs(dist-radius*0.66),0.65);
    col = mix(col, substrate * 1.35, lip * 0.48 * step(center.y,f.y));
    rough *= 1.0 - 0.64 * max(chip,pit);
    if (age >= 2.0 && sera_wear_material != 2) {
        float lower = 1.0-clamp((sera_wear_position.y-sera_wear_min.y)/max(sera_wear_max.y-sera_wear_min.y,0.001),0.0,1.0);
        float corrosion = step(1.0 - age*(0.055+0.035*edge_bias+0.025*lower), patch);
        float age_radius = 0.9+age*0.85;
        float bloom = corrosion * step(dist, age_radius * 1.48 + grain);
        vec3 oxide = sera_wear_material == 0 ? vec3(0.28,0.105,0.036) : vec3(0.53,0.55,0.52);
        vec3 old_oxide = sera_wear_material == 0 ? vec3(0.105,0.043,0.021) : vec3(0.28,0.30,0.29);
        // On Godot Y-up meshes the X/Y and Z/Y projections are vertical.
        float streak = corrosion * step(abs(f.x-center.x),0.75) * step(f.y,center.y) *
            step(center.y-f.y,age*2.2) * step(0.17,grain) * (1.0-step(max(n.x,n.z),n.y));
        col = mix(col, mix(old_oxide,oxide,grain), max(bloom*0.85,streak*0.32));
        rough *= 1.0-0.82*bloom;
        col = mix(col, vec3(0.025,0.029,0.033), pit*0.9);
    }
    return vec4(col, rough);
}
