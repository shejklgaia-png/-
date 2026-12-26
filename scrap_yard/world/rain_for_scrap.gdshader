// RENDER_POLICY: FACILITY_VFX_FOREGROUND; depth_test=on
shader_type spatial;
render_mode skip_vertex_transform, unshaded, fog_disabled, cull_disabled, depth_draw_never, blend_mix;

// Yard adaptation uses explicit local clock. No TIME, screen capture, random emission
// state or simulated catch-up when the editor seeks backwards.
uniform float weather_time = 0.;
uniform vec2 weather_position = vec2(4., 1.);
uniform float rain = 1.;
uniform float yard_roof = 0.;
uniform float refuge = 0.;
uniform vec4 dry_box = vec4(-1.05,4.84,1.95,8.99);
uniform mat4 shelter_inverse;
uniform float roof_y = 2.71;
varying float lightness;
varying float impact;

vec3 seed3(float n) {
    vec3 p = fract((n + 1.34)*vec3(.1031,.1030,.0973));
    p += dot(p,p.yzx+33.33);
    return fract((p.xxy+p.yzz)*p.zyx);
}

float covered(vec3 p, vec4 box, float height) {
    vec2 q = min(p.xz - box.xy,box.zw - p.xz);
    return smoothstep(-.12,.0,min(q.x,q.y))*(1.-smoothstep(height,height+.16,p.y));
}

void vertex(){
    float k = float(INSTANCE_ID);
    vec3 r = seed3(k);
    vec3 s = seed3(k+2251.);
    vec3 eye = INV_VIEW_MATRIX[3].xyz;
    float from_cover = refuge*covered((shelter_inverse*vec4(eye,1.)).xyz,dry_box,roof_y);
    // One world-aligned patch. Recycle only beyond the view falloff.
    // Droplet angle and fall speed do not follow the camera.
    vec2 corner = UV - vec2(.5);
    vec3 centre;
    float is_ring = step(607.5,k);
    float phase = fract(s.z + weather_time*mix(.78,1.08,s.x));
    vec2 drift = vec2(1.31,-.49);
    centre.xz = r.xy*30. + drift*phase;
    centre.y = mix(10.65,-.025,phase);
    if (is_ring>.5) {
        float epoch = floor(weather_time*1.51+s.x);
        phase = fract(weather_time*1.51+s.x);
        vec2 offset = seed3(k+epoch).xy;
        centre.xz = (r.xy+offset*.45)*21.;
        centre.y = -.025;
    }
    float period = mix(30.,21.,is_ring);
    centre.xz = weather_position + mod(centre.xz-weather_position+.5*period,vec2(period))-.5*period;
    vec3 view = (VIEW_MATRIX * vec4(centre,1.)).xyz;
    float d = length(centre.xz-weather_position);
    float fade = 1.-smoothstep(period*.375,period*.499,d);
    fade *= smoothstep(.66,1.7,-view.z);
    fade *= 1.-refuge*covered((shelter_inverse*vec4(centre,1.)).xyz,dry_box,roof_y);
    fade *= 1.-yard_roof*covered(centre, vec4(-3.,-11.92,1.71,-9.37),2.74);
    // Fade individual drops as the cloud thins, not an all-at-once switch.
    fade *= smoothstep(0.,.17,1.16*rain-r.z);
    float opacity;
    if (is_ring>.5) {
        float span = mix(.018,.202,phase)*(.61+s.y*.68);
        view += mat3(VIEW_MATRIX)*vec3(corner.x*span,0.,corner.y*span);
        opacity = (1.-phase)*.33;
    } else {
        float width = clamp(-view.z*.00275,.009,.058)*(1.+.20*from_cover);
        float span = mix(.085,.263,s.y);
        view += mat3(VIEW_MATRIX)*vec3(drift.x/10.65,-1.,drift.y/10.65)*span*corner.y;
        view.x += width*corner.x;
        opacity = (.17+s.y*.24)*smoothstep(.0,.055,phase)*smoothstep(-.015,.16,centre.y);
    }
    VERTEX = view;
    impact = is_ring;
    // Let exterior rain catch the cold light when framed by a dark door.
    lightness = fade*opacity*(1.+.48*from_cover);
}
void fragment() {
    vec2 q=UV*2.-1.;
    float shape = (1.-abs(q.x))*(.86-.46*q.y)*(1.-q.y*q.y);
    if(impact>.5){
        shape = (1.-smoothstep(.11,.32,abs(length(q)-.63)))*.79;
    }
    ALBEDO=vec3(.75,.856,.934);
    ALPHA=lightness*shape;
}
