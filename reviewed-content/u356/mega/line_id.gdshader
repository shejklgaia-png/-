shader_type spatial;
// 輪郭線用の番号。絵(mega.gdshader)と同じ向きの面だけを、同じ抜き方で描く。網目が半分より薄い所は、無い物として扱う
render_mode unshaded, cull_back, depth_draw_opaque;
#ifndef FULL
global uniform highp vec4 mega_me;
global uniform highp vec4 mega_face;
varying highp float floor_y;
#endif
uniform vec3 encoded_id = vec3(0.0);
uniform int mesh_id_base = 1;
uniform bool use_instance_ids = true;
uniform float player_tag = 0.0;
uniform int role_code = 1;
uniform bool multi = false;
uniform float solid = 0.0;
varying flat vec3 code;
void vertex() {
    code = encoded_id;
#ifndef FULL
    floor_y = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y;
#endif
    if (multi) { int q = ((mesh_id_base + (use_instance_ids ? INSTANCE_ID : 0)) * 1733) % 4096; code = vec3(float(q % 64) / 63.0, float(role_code) / 8.0 + player_tag, float((q / 64) % 64) / 63.0); }
}
void fragment() {
#ifndef FULL
    // 網目をそのまま線にすると穴の一つずつに縁が付く。smoothstep が半分になる距離で切る。
    if (mega_me.w > 0.5 && solid < 1.5 && floor_y > 0.3) {
        highp float t = clamp(dot(VERTEX, mega_me.xyz) / max(dot(mega_me.xyz, mega_me.xyz), 0.000001), 0.0, 1.0);
        highp vec3 delta_me = VERTEX - mega_me.xyz * t;
        highp float r_me = 1.25 * (1.0 + 0.75 * t);
        if (dot(VERTEX, VERTEX) < 2.3 * 2.3 || (t < 0.88 && dot(delta_me, delta_me) < r_me * r_me)) discard;
        if (mega_face.w > 0.5 && solid < 0.5) {
            highp float u = clamp(dot(VERTEX, mega_face.xyz) / max(dot(mega_face.xyz, mega_face.xyz), 0.000001), 0.0, 1.0);
            highp vec3 delta_face = VERTEX - mega_face.xyz * u;
            highp float r_face = 1.15 * (1.6 + 2.8 * u);
            if (u < 0.92 && dot(delta_face, delta_face) < r_face * r_face) discard;
        }
    }
    if (solid > 1.5 && dot(VERTEX, VERTEX) < 3.7 * 3.7) discard;
#endif
    ALBEDO = code;
}
