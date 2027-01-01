// 天窓の枠は床の座標に固定。画素の幅に応じて縁だけをぼかし、遠景のちらつきを抑える。
uniform vec4 arc_pool = vec4(0.0);  // 中心 xz、高さ、光量（負は打撃、正は砲）
uniform vec4 beam_pool = vec4(0.0); // 発射中に光線と床が交わる位置と、床に沿った向き

vec3 works_roof(vec3 base, vec2 p, vec2 a, float weight) {
    // 工廠の窓は一層。大きな明暗の変化と、ぼかした桟だけを残す。
    vec2 uv = a * vec2(0.185, 0.088) + vec2(0.14, 0.08);
    vec2 cell = abs(fract(uv) - 0.5);
    vec2 feather = max(vec2(0.068, 0.046), fwidth(uv));
    vec2 sash = 1.0 - smoothstep(vec2(0.45,0.47)-feather, vec2(0.45,0.47)+feather, cell);
    float bay = 1.0 - smoothstep(0.14,0.46,abs(fract(a.x * 0.052 + 0.37) - 0.5));
    float sky = (0.20 + 0.80*bay) * (0.34 + 0.66*sash.x*sash.y);
    vec3 tile = base * (vec3(0.76,0.84,0.94) + vec3(0.43,0.40,0.33)*sky);
    tile += vec3(0.050,0.058,0.064)*sky;
    if (arc_pool.w != 0.0) {
        vec2 d = p-arc_pool.xy;
        bool blue = arc_pool.w > 0.0;
        float r = max(1.0-dot(d,d)*(blue ? 0.048 : 0.16),0.0);
        vec3 spill = blue ? vec3(0.052,0.28,0.54) : vec3(0.41,0.385,0.32);
        tile += spill * abs(arc_pool.w) * r*r;
    }
    // 砲の直下でだけ、芯と照射方向に伸びる反射を計算する。
    if (dot(beam_pool.zw,beam_pool.zw)>0.5) {
        vec2 d = p-beam_pool.xy;
        float rr = dot(d,d);
        if (rr < 16.0) {
            float side = dot(d,vec2(beam_pool.w,-beam_pool.z));
            float core = max(1.0 - rr*0.37, 0.0);
            float tail = max(1.0 - rr*0.0625 - side*side*0.30, 0.0);
            vec3 light = vec3(0.36,0.59,0.67)*core*core + vec3(0.014,0.17,0.32)*tail*tail;
            tile += light * max(vec3(0.0),1.0-tile);
        }
    }
    return mix(base,tile,weight);
}
