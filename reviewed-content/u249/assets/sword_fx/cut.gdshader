// RENDER_POLICY: SLASH_SURFACE; depth_test=off
shader_type spatial;
// 片手剣の三日月の絵(assets/v35_cutout_frames)に、武器の色を付けて出すだけ。
// 頂点はここで動かさない。弧の形は、sera_sword_cuts.gd がスクリプトで作る(スマホのGPUで形が崩れないように)。
// ふくらんだ立体(SLASH_VOLUME)は、cull_disabled を cull_front へ替えて使う。
render_mode unshaded, blend_mix, depth_draw_never, depth_test_disabled, cull_disabled, shadows_disabled;
uniform sampler2D ink : source_color, filter_linear, repeat_disable;
uniform vec4 tint : source_color = vec4(1.0);
uniform float opacity = 1.0;

void fragment() {
    vec4 c = texture(ink, UV);
    // 芯は白く残し、縁だけに武器の色を付ける
    ALBEDO = c.rgb * mix(tint.rgb, vec3(1.0), smoothstep(0.22, 0.65, c.r * c.a));
    ALPHA = c.a * opacity * COLOR.a;
}
