// RENDER_POLICY: SLASH_SURFACE; depth_test=off
shader_type spatial;
// 片手剣の三日月の絵(assets/v35_cutout_frames)を、弧の上へ曲げて置き、武器の色を付ける。
// 頂点は [中心線に沿った長さ s, 中心線からの距離, ふくらみ]。弧は sera_sword_cuts.gd が8つの係数の式にまとめて、行列2つずつで渡す。
// スマホのGPUで形が崩れたことがある(v724〜v731)。vertex() では、配列・ループ・逆行列・自作の関数を使わず、行列のかけ算だけで置く。
// ふくらんだ立体(SLASH_VOLUME)は、cull_disabled を cull_front へ替えて使う。
render_mode unshaded, blend_mix, depth_draw_never, depth_test_disabled, cull_disabled, shadows_disabled;
uniform sampler2D ink : source_color, filter_linear, repeat_disable;
uniform vec4 tint : source_color = vec4(1.0);
uniform float opacity = 1.0;
uniform vec4 form; // 帯の幅(m) 尾の太さ 先の太さ いちばん太い所
uniform mat4 line0; // 中心線の場所
uniform mat4 line1;
uniform mat4 side0; // 帯の外向き
uniform mat4 side1;
uniform mat4 rise0; // ふくらみの向き
uniform mat4 rise1;
uniform mat4 to_box; // 弧から、標的の箱の座標へ
uniform vec3 eye; // 標的の箱から見たカメラ
uniform float veil = 1.0; // 標的に重なる所の濃さ。1で薄めない
varying float shade;

void vertex() {
    float s = VERTEX.x;
    float x = s * 2.0 - 1.0;
    float t2 = 2.0 * x * x - 1.0;
    float t3 = 2.0 * x * t2 - x;
    float t4 = 2.0 * x * t3 - t2;
    float t5 = 2.0 * x * t4 - t3;
    float t6 = 2.0 * x * t5 - t4;
    float t7 = 2.0 * x * t6 - t5;
    vec4 low = vec4(1.0, x, t2, t3);
    vec4 high = vec4(t4, t5, t6, t7);
    float wide = form.x * mix(form.y, 1.0, smoothstep(0.0, form.w, s)) * mix(1.0, form.z, smoothstep(form.w, 1.0, s));
    vec4 spot = line0 * low + line1 * high;
    spot += (side0 * low + side1 * high) * (VERTEX.y * wide);
    spot += (rise0 * low + rise1 * high) * VERTEX.z;
    VERTEX = spot.xyz;
    // カメラから見て標的の箱(半分の大きさ1.06と0.94)に重なる所を薄くする
    vec3 way = (to_box * vec4(spot.xyz, 1.0)).xyz - eye;
    way += (vec3(1.0) - step(vec3(0.00001), abs(way))) * 0.00002;
    vec3 middle = -eye / way;
    vec3 outer = abs(vec3(1.06) / way);
    vec3 inner = abs(vec3(0.94) / way);
    vec3 a = middle - outer;
    vec3 b = middle + outer;
    vec3 c = middle - inner;
    vec3 d = middle + inner;
    float hit_outer = step(max(max(a.x, a.y), max(a.z, 0.0)), min(min(b.x, b.y), b.z));
    float hit_inner = step(max(max(c.x, c.y), max(c.z, 0.0)), min(min(d.x, d.y), d.z));
    shade = mix(1.0, mix(mix(veil, 1.0, 0.65), veil, hit_inner), hit_outer);
}

void fragment() {
    vec4 c = texture(ink, UV);
    // 芯は白く残し、縁だけに武器の色を付ける
    ALBEDO = c.rgb * mix(tint.rgb, vec3(1.0), smoothstep(0.22, 0.65, c.r * c.a));
    ALPHA = c.a * opacity * shade;
}
