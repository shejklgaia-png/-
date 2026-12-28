shader_type spatial;
// 輪郭線用の番号。絵(mega.gdshader)と同じ向きの面だけを、同じ抜き方で描く。網目が半分より薄い所は、無い物として扱う
render_mode unshaded, cull_back, depth_draw_opaque;
global uniform vec4 mega_me;
global uniform vec4 mega_face;
uniform vec3 encoded_id = vec3(0.0);
uniform int mesh_id_base = 1;
uniform bool use_instance_ids = true;
uniform float player_tag = 0.0;
uniform int role_code = 1;
uniform bool multi = false;
uniform float solid = 0.0;
varying flat vec3 code;
varying float floor_y;
void vertex() {
    code = encoded_id; floor_y = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y;
    if (multi) { int q = ((mesh_id_base + (use_instance_ids ? INSTANCE_ID : 0)) * 1733) % 4096; code = vec3(float(q % 64) / 63.0, float(role_code) / 8.0 + player_tag, float((q / 64) % 64) / 63.0); }
}
void fragment() {
    if (mega_me.w > 0.5 && floor_y > 0.3) {
        float t = clamp(dot(VERTEX, mega_me.xyz) / dot(mega_me.xyz, mega_me.xyz), 0.0, 1.0);
        float r = mix(1.0, 1.75, t);
        float a = t < 0.88 ? smoothstep(r, r * 1.5, length(VERTEX - mega_me.xyz * t)) : 1.0;
        a = min(a, smoothstep(1.2, 3.4, length(VERTEX)));
        if (mega_face.w > 0.5 && solid < 0.5) {
            float u = clamp(dot(VERTEX, mega_face.xyz) / dot(mega_face.xyz, mega_face.xyz), 0.0, 1.0); float q = mix(1.6, 4.4, u);
            a = min(a, u < 0.92 ? smoothstep(q, q * 1.3, length(VERTEX - mega_face.xyz * u)) : 1.0);
        }
        if (a < 0.5) discard;
    }
    ALBEDO = code;
}
