// 天窓の枠は床の座標に固定。画素の幅に応じて縁だけをぼかし、遠景のちらつきを抑える。
uniform vec4 arc_pool = vec4(0.0);  // 中心 xz、高さ、光量（負は打撃、正は砲）
uniform vec4 beam_pool = vec4(0.0); // 発射中に光線と床が交わる位置と、床に沿った向き

uniform sampler2D grit : filter_linear_mipmap, repeat_enable;
uniform vec2 works_body;
vec3 works_roof(vec3 base, vec2 p, vec2 a, float weight, vec2 view_at) {
    // 工廠の天窓。桟は光源の広さに合わせてぼかし、床に曇った金属のむらを残す。
    vec2 uv = a * vec2(0.208,0.084)+vec2(0.43,0.22);
    vec2 cell = abs(fract(uv)-0.5);
    vec2 feather = max(vec2(0.091,0.068), fwidth(uv));
    vec2 inside = 1.0-smoothstep(vec2(0.408,0.449)-feather,vec2(0.408,0.449)+feather,cell);
    float bay = 1.0 - smoothstep(0.09,0.39,abs(fract(a.x*0.052+0.37)-0.5));
    float film = texture(grit, p*vec2(0.12,0.23)).r;
    float sky = bay * (0.36 + 0.64*inside.x*inside.y);
    vec3 tile = base * (vec3(0.376,0.49,0.61) + vec3(0.90,0.835,0.65)*sky);
    tile += vec3(0.152,0.119,0.075)*sky;
    tile *= 0.84 + film*0.32;
    vec2 relative = p - works_body;
    float shelter = max(0.0,1.0-dot(relative,relative)*0.043);
    tile *= 1.0 - 0.36*shelter*shelter;
    tile = mix(tile,vec3(0.42,0.439,0.41), smoothstep(13.0,35.0,length(p-view_at))*0.76);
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
