shader_type spatial;
// Same RGB12/role encoding as the stock shared visible-ID outline.
// The buildings contain both open roof sheets and closed castings.
render_mode unshaded,cull_disabled,depth_draw_opaque;
uniform vec3 encoded_id=vec3(0.031746,0.25,0.0);
// The store is placed 0.25 m into the mud. The ground is not in this pass, so
// buried parts are cut here or their contour shows on top of it.
uniform float ground_y=-0.034;
varying float world_y;
void vertex() { world_y=(MODEL_MATRIX*vec4(VERTEX,1.0)).y; }
void fragment() {
    if (world_y<ground_y) { discard; }
    ALBEDO=encoded_id;
}
