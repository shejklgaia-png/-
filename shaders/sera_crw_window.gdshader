shader_type spatial;
// 装甲の光る窓。不透明の1枚のまま、くぼんだ奥で光る面を見る向きから計算する。
// UV.x は縁(0)から中央(1)へ向かう値。0.5 より上は、手前に細い桟が並ぶ窓。
render_mode unshaded, cull_back, depth_draw_opaque;
#include "res://shaders/sera_crw_window.gdshaderinc"
#include "res://shaders/sera_far_side.gdshaderinc"
uniform vec4 paint_all : source_color = vec4(0.0); // 塗装の色。a が 0 なら元の色のまま

// 白い光の分は残し、色の分だけを選んだ色へ替える
vec3 repaint(vec3 c) {
    if (paint_all.a <= 0.0) { return c; }
    float white = min(c.r, min(c.g, c.b));
    return vec3(white) * 0.9 + paint_all.rgb * (max(c.r, max(c.g, c.b)) - white) * 1.12;
}
uniform float pitch = 0.0165;
varying vec3 spot;
varying vec3 ray;
varying vec3 bend;

void vertex() {
    vec3 seen = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
    ray = transpose(mat3(MODELVIEW_MATRIX)) * (PROJECTION_MATRIX[3][3] > 0.5 ? vec3(0.0, 0.0, -1.0) : seen);
    spot = VERTEX;
    bend = NORMAL;
}

void fragment() {
    ALBEDO = sera_far_side(clamp(repaint(crw_window(spot, normalize(bend), normalize(ray), UV.x, pitch)), vec3(0.0), vec3(1.0)));
}
