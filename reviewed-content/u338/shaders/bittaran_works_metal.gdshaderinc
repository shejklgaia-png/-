// 無印の装甲だけで共有。w は命中時の白、正なら砲口の青。橙の反撃合図は別材質。
uniform vec4 works_arc = vec4(0.0);
uniform bool works_active = false;
varying mediump vec3 roof_fill;

#define BT_WORKS_METAL \
    roof_fill = vec3(0.0); \
    if (works_active) { \
        vec3 roof_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL); \
        float roof_north = max(dot(roof_normal, vec3(0.646,0.407,-0.646)),0.0); \
        roof_fill = vec3(0.045,0.133,0.206) * roof_north * roof_north; \
        if (works_arc.w != 0.0) { \
            vec3 arc_gap = works_arc.xyz - (MODEL_MATRIX * vec4(VERTEX,1.0)).xyz; \
            float arc_d2 = dot(arc_gap,arc_gap); \
            float arc_fall = max(1.0 - arc_d2 * 0.04726,0.0); \
            float arc_facing = clamp(0.22 + 0.78 * dot(roof_normal,arc_gap) * inversesqrt(max(arc_d2,0.0001)),0.0,1.0); \
            vec3 arc_tint = works_arc.w > 0.0 ? vec3(0.045,0.36,0.64) : vec3(0.56,0.46,0.33); \
            roof_fill += arc_tint * abs(works_arc.w) * arc_facing * arc_fall * arc_fall / (1.0 + 0.54 * arc_d2); \
        } \
    }
