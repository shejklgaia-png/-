shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;
uniform sampler2D bands : repeat_disable, filter_linear_mipmap;
uniform bool amber = false;
void fragment() {
    vec3 mask = texture(bands,UV).rgb;
    vec3 ice = vec3(1.0)*mask.r + vec3(.14,.56,.96)*mask.g + vec3(.23,.22,.99)*mask.b;
    vec3 gold = vec3(1.,.93,.75)*mask.r + vec3(.96,.47,.08)*mask.g + vec3(.93,.113,.024)*mask.b;
    vec3 rgb = amber ? gold : ice;
    if(UV2.y > .5){
      rgb = UV2.y < 1.5 ? vec3(1.,.878,.647) : (UV2.y < 2.5 ? vec3(1.,.498,.169) : vec3(1.,.694,.294));
    }
    ALBEDO = clamp(rgb,0.,1.) * UV2.x;
    ALPHA = 1.0;
}
