// RENDER_POLICY: SLASH_SURFACE; depth_test=off
shader_type spatial;
// 片手剣の三日月の絵(assets/v35_cutout_frames)を、武器の刃が通る道に沿って曲げる。
// 頂点は、絵の中の場所(u, v)と、立体のふくらみ。絵の中心線に沿った長さ s と、外向きの距離 d へ開き、道の上へ置き直す。
// ふくらんだ立体(SLASH_VOLUME)は、cull_disabled を cull_front へ替えて使う(sera_sword_cuts.gd)。
render_mode unshaded, blend_mix, depth_draw_never, depth_test_disabled, cull_disabled, shadows_disabled;
uniform sampler2D ink : source_color, filter_linear, repeat_disable;
uniform vec4 tint : source_color = vec4(1.0);
uniform float opacity = 1.0;
uniform vec3 path[13]; // 刃の芯が通る道(胸から, m)。0=振り始め 12=振り終わり
uniform vec3 edge[13]; // 道の上での、刃先の向き
uniform vec4 form; // 幅(m) ふくらみ(倍) 尾の太さ 先の太さ
uniform float peak = 0.55; // いちばん太い所(0=尾 1=先)
uniform float face = 0.0; // 帯をカメラへ向ける割合
uniform float over = 1.0; // カメラが、弧の面のどちら側にあるか(1 か -1)
uniform mat4 to_box; // 標的の箱から見た座標へ
uniform float veil = 1.0; // 標的に重なる所の濃さ。1で薄めない
const vec2 MID[33] = {
    vec2(0.1221, 0.7338), vec2(0.1398, 0.7047), vec2(0.1562, 0.6749), vec2(0.1720, 0.6447), vec2(0.1880, 0.6145), vec2(0.2045, 0.5848),
    vec2(0.2222, 0.5556), vec2(0.2413, 0.5274), vec2(0.2619, 0.5002), vec2(0.2843, 0.4745), vec2(0.3084, 0.4505), vec2(0.3344, 0.4284),
    vec2(0.3620, 0.4085), vec2(0.3913, 0.3911), vec2(0.4221, 0.3764), vec2(0.4541, 0.3649), vec2(0.4872, 0.3568), vec2(0.5210, 0.3524),
    vec2(0.5551, 0.3521), vec2(0.5889, 0.3559), vec2(0.6220, 0.3640), vec2(0.6538, 0.3762), vec2(0.6839, 0.3922), vec2(0.7120, 0.4115),
    vec2(0.7378, 0.4337), vec2(0.7615, 0.4582), vec2(0.7831, 0.4845), vec2(0.8028, 0.5123), vec2(0.8210, 0.5411), vec2(0.8380, 0.5707),
    vec2(0.8544, 0.6006), vec2(0.8709, 0.6304), vec2(0.8888, 0.6594)};
varying float shade;

vec3 on_curve(vec3 list[13], float s) {
    float x = clamp(s, 0.0, 1.0) * 12.0;
    int i = min(int(x), 11);
    float t = x - float(i);
    vec3 a = list[max(i - 1, 0)];
    vec3 b = list[i];
    vec3 c = list[i + 1];
    vec3 d = list[min(i + 2, 12)];
    return b + 0.5 * t * (c - a + t * (2.0 * a - 5.0 * b + 4.0 * c - d + t * (3.0 * (b - c) + d - a)));
}

bool crosses(vec3 from, vec3 way, float side) {
    vec3 inv = 1.0 / (way + vec3(0.0000001));
    vec3 a = (vec3(-side) - from) * inv;
    vec3 b = (vec3(side) - from) * inv;
    vec3 lo = min(a, b);
    vec3 hi = max(a, b);
    float first = max(max(lo.x, lo.y), max(lo.z, 0.0));
    return first <= min(min(hi.x, hi.y), min(hi.z, 1.0));
}

void vertex() {
    vec2 p = VERTEX.xy;
    float best = 1000.0;
    float s = 0.0;
    float d = 0.0;
    for (int i = 0; i < 32; i++) {
        vec2 ab = MID[i + 1] - MID[i];
        float k = dot(p - MID[i], ab) / dot(ab, ab);
        k = clamp(k, i == 0 ? -1.0 : 0.0, i == 31 ? 2.0 : 1.0);
        vec2 off = p - MID[i] - ab * k;
        float far = dot(off, off);
        if (far < best) {
            best = far;
            s = (float(i) + k) / 32.0;
            d = dot(off, vec2(ab.y, -ab.x)) / length(ab);
        }
    }
    vec3 at = on_curve(path, s);
    vec3 along = on_curve(path, min(s + 0.02, 1.0)) - on_curve(path, max(s - 0.02, 0.0));
    vec3 across = normalize(on_curve(edge, s));
    along = normalize(along);
    across = normalize(across - along * dot(across, along));
    // 低いカメラから横薙ぎを見ても、三日月の幅が見えるように起こす。起こす側(over)は弧ごとに1つ決め、途中で裏返さない。
    vec3 eye = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz - at;
    vec3 flat_on = cross(eye, along) * over;
    across = normalize(mix(across, flat_on / max(length(flat_on), 0.0001), face));
    float wide = form.x * mix(form.z, 1.0, smoothstep(0.0, peak, s)) * mix(1.0, form.w, smoothstep(peak, 1.0, s));
    VERTEX = at + across * d * wide + cross(along, across) * VERTEX.z * form.y;
    shade = 1.0;
    if (veil < 1.0) {
        vec3 from = (to_box * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
        vec3 way = (to_box * MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz - from;
        if (crosses(from, way, 1.06)) {
            shade = crosses(from, way, 0.94) ? veil : mix(veil, 1.0, 0.65);
        }
    }
}

void fragment() {
    vec4 c = texture(ink, UV);
    // 芯は白く残し、縁だけに武器の色を付ける
    ALBEDO = c.rgb * mix(tint.rgb, vec3(1.0), smoothstep(0.22, 0.65, c.r * c.a));
    ALPHA = c.a * opacity * shade;
}
