// ハイの白色工廠。設備にも空にも同じ光路を使う。遮蔽は既存の深度のまま。
uniform bool furnace_air = false;
uniform sampler2D grit : filter_linear_mipmap, repeat_enable;

vec3 works_air(vec3 source, vec3 eye, vec3 path, float clock) {
    float depth = max(length(path),0.001);
    vec3 ray = path/depth;
    vec3 sample_at = eye + ray * 26.0;
    vec2 deck = vec2(sample_at.x + sample_at.z*0.42, sample_at.z - sample_at.x*0.42);
    vec2 coord = vec2(deck.x + deck.y*0.16, sample_at.y);
    float dirty = texture(grit,coord*vec2(0.028,0.07)+vec2(clock*0.004,-clock*0.0016)).r;
    float wisps = texture(grit,coord*vec2(0.083,0.22)-vec2(clock*0.006,clock*0.003)).r;
    float smog = clamp((dirty*0.73 + wisps*0.27 - 0.48)*1.63+0.5,0.0,1.0);
    float up = smoothstep(-0.055,0.32,ray.y);
    float low = 1.0-smoothstep(0.0,0.135,abs(ray.y+0.057+0.051*(dirty-0.5)));
    float veil = smoothstep(10.0,47.0,depth);
    float matte = clamp(0.19 + 0.23*smog + 0.21*low + 0.14*up,0.0,0.92);
    vec3 mist = mix(vec3(0.37,0.378,0.356),vec3(0.066,0.105,0.137),up);
    mist += vec3(0.16,0.139,0.10)*low + vec3(0.17,0.152,0.12)*(smog-0.5);
    // 斜めの光の中でだけ、粉塵がきらめく。
    float window = (deck.x + sample_at.y*0.68)*0.052 + 0.37;
    float pane = abs(fract(window*4.0+0.18)-0.5);
    float center = abs(fract(window)-0.5);
    float shaft = (1.0-smoothstep(0.105,0.275,center)) * (0.22 + 0.78*(1.0-smoothstep(0.293,0.486,pane)));
    float spread = 1.0-smoothstep(0.08,0.46,center);
    float density = (0.57+0.55*smog)*(0.32+0.68*up);
    vec3 glow = vec3(0.39,0.337,0.249)*(shaft + 0.32*spread)*density;
    vec3 steel = source*vec3(0.51,0.61,0.67);
    vec3 room = mix(steel,mist,matte*veil);
    vec2 zone = vec2(deck.x-0.27*deck.y, sample_at.y)*1.16+vec2(0.13,-0.078)*clock;
    vec2 id = floor(zone);
    vec3 hash = fract(id.xyx*vec3(0.1031,0.11369,0.13787));
    hash += dot(hash,hash.yzx+19.19);
    hash = fract((hash.xxy+hash.yzz)*hash.zyx);
    vec2 fleck = (fract(zone)-0.12-hash.xy*0.76);
    float dust = max(0.0,1.0-dot(fleck,fleck)*470.0);
    glow += vec3(0.83,0.735,0.56)*(0.15+0.85*spread)*dust*dust*hash.z;
#ifdef FOUNDRY_ROOF
    // 高い天井を透かして見せる。奥の水平線で梁を消す。
    vec2 ceiling = (eye.xz + ray.xz*(18.0-eye.y)/max(0.085,ray.y));
    vec2 along = vec2(ceiling.x+0.42*ceiling.y, ceiling.y-0.42*ceiling.x) * vec2(0.052,0.070);
    vec2 bay = abs(fract(along+vec2(0.37,0.1)) - 0.5);
    vec2 px = clamp(fwidth(along),vec2(0.004),vec2(0.09));
    vec2 bar = 1.0-smoothstep(vec2(0.44)-px,vec2(0.44)+px,bay);
    vec2 grid = abs(fract(along*vec2(5.,3.))-0.5);
    float grate = smoothstep(0.43,0.48,max(grid.x,grid.y));
    float glass = bar.x*bar.y * (1.0-smoothstep(0.12,0.19,bay.x));
    float roof = (1.0-smoothstep(0.43,0.5,bay.y))*bar.x;
    float roof_mask = smoothstep(0.148,0.319,ray.y)*smoothstep(34.0,62.0,depth);
    room = mix(room, (vec3(0.048,0.071,0.088) + roof*vec3(0.072,0.093,0.116) + glass*vec3(0.30,0.283,0.235)*(1.0-0.65*grate))*(0.82+0.32*smog), roof_mask*0.85);
#endif
    return room + glow*veil;
}
