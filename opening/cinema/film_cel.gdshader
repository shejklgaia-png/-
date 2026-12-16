shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, cull_back, depth_draw_opaque;
uniform sampler2D source_texture : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D source_emission_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 source_tint : source_color = vec4(1.0);
uniform vec3 source_emission : source_color = vec3(0.0);
uniform float source_emission_energy = 1.0;
uniform bool has_emission = false;
uniform bool emission_add = true;
uniform vec2 uv_scale = vec2(1.0);
uniform vec2 uv_offset = vec2(0.0);
uniform bool vertex_color = false;
uniform float source_roughness = 1.0;
uniform float source_metallic = 0.0;
uniform float source_specular = 0.5;
uniform bool face_flat = false;
uniform float opening_light_mix = 0.0;
uniform float opening_sun = 0.0;
uniform bool opening_iron = false;
uniform float opening_crate_oxide = 0.0;
uniform float opening_white_relief = 0.0;
global uniform float sera_cel_strength;

void fragment() {
    vec2 coords = UV * uv_scale + uv_offset;
    vec3 base = texture(source_texture, coords).rgb * source_tint.rgb;
    if (vertex_color) {
        base *= COLOR.rgb;
    }
    if (opening_crate_oxide > 0.001 && !has_emission) {
        // Fixed UV islands; no camera- or time-dependent weather stamps.
        vec2 uv = coords;
        vec2 pc=floor(uv*102.0);
        vec2 f=fract(uv*102.0);
        float n00=fract(sin(dot(pc,vec2(27.11,49.73)))*43758.5453);
        float n10=fract(sin(dot(pc+vec2(1,0),vec2(27.11,49.73)))*43758.5453);
        float n01=fract(sin(dot(pc+vec2(0,1),vec2(27.11,49.73)))*43758.5453);
        float n11=fract(sin(dot(pc+vec2(1,1),vec2(27.11,49.73)))*43758.5453);
        vec2 s=smoothstep(vec2(0),vec2(1),f);
        float crust=mix(mix(n00,n10,s.x),mix(n01,n11,s.x),s.y);
        float broad=.5+.5*sin(65.0*uv.x+4.0*sin(46.0*uv.y)+2.0*cos(70.0*uv.x+23.0*uv.y));
        float oxide=smoothstep(.60,.87,crust*.72+broad*.28);
        float lightness=dot(base,vec3(.2126,.7152,.0722));
        vec3 rust=mix(vec3(.10,.056,.035),vec3(.29,.136,.076),smoothstep(.24,.74,lightness));
        base=mix(base,rust,opening_crate_oxide*oxide*.70);
    }
    float amount = opening_light_mix * sera_cel_strength;
    if (face_flat) {
        vec3 face = cross(dFdx(VERTEX), dFdy(VERTEX));
        float length2 = dot(face, face);
        if (length2 > 1.0e-14) {
            face *= inversesqrt(length2);
            if (dot(face, NORMAL) < 0.0) {
                face = -face;
            }
            NORMAL = normalize(mix(NORMAL, face, opening_light_mix));
        }
    }
    vec3 w = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
    float key = dot(w, normalize(vec3(-0.53, 0.70, 0.46)));
    float fill = smoothstep(-0.19,-0.11,key);
    float top = smoothstep(0.30,0.37,key);
    vec3 three_band = base * mix(vec3(0.60,0.68,0.77),vec3(0.88,0.91,0.95),fill);
    three_band = mix(three_band, base * vec3(1.035,1.01,0.975),top);
    if (face_flat) { three_band *= 1.0 - 0.11 * smoothstep(0.51,0.90,dot(base,vec3(0.2126,0.7152,0.0722))); }
    ALBEDO = mix(base,three_band,amount * (face_flat ? 1.0 : 0.77));
    if (opening_sun > 0.0001 && !has_emission) {
        float sunny = smoothstep(0.02,0.34,dot(w,normalize(vec3(-0.496,0.616,0.612))));
        ALBEDO *= mix(vec3(1.0),mix(vec3(0.77,0.83,0.94),vec3(1.05,1.025,0.99),sunny),opening_sun);
        if (opening_iron) {
            float h = (INV_VIEW_MATRIX * vec4(VERTEX,1.0)).y;
            vec3 steel = mix(vec3(1.09,1.045,0.985),vec3(0.325,0.387,0.475),smoothstep(0.24,4.16,h));
            ALBEDO *= mix(vec3(1.0),steel,opening_sun);
        }
    }
    vec3 own_emission = vec3(0.0);
    if (has_emission) {
        vec3 e = texture(source_emission_tex, coords).rgb;
        own_emission = (emission_add ? source_emission + e : source_emission * e) * source_emission_energy;
        EMISSION = own_emission;
    }
    if (opening_white_relief > 0.0001) {
        // Only the filmed R2 enamel receives this headroom; use the
        // original pigment to leave warning paint and dark trim alone.
        float chroma = max(base.r,max(base.g,base.b)) - min(base.r,min(base.g,base.b));
        float value = dot(base,vec3(0.2126,0.7152,0.0722));
        float enamel = smoothstep(0.56,0.88,value) * (1.0 - smoothstep(0.10,0.25,chroma));
        // The shell atlas includes emissive pixels. Preserve those
        // independently rather than excluding the whole painted shell.
        float optic = smoothstep(0.014,0.11,max(own_emission.r,max(own_emission.g,own_emission.b)));
        ALBEDO *= 1.0 - opening_white_relief * enamel * (1.0-optic);
    }
    ROUGHNESS = mix(source_roughness,1.0,amount);
    METALLIC = mix(source_metallic,0.0,amount);
    SPECULAR = mix(source_specular,0.0,amount * (face_flat ? 1.0 : 0.78));
}
