extends RefCounted
## Rain-aged broken enamel. R05, in the film only. The input position is
## the part's bind space, not screen/world space. The texture sticks to
## a tread pad while it turns and the rows under fasteners do not swim.
const DECL:="""
uniform vec3 yard_low;
uniform vec3 yard_high;
uniform vec4 yard_body; // oxide, lower splashes, lubricant, group
float dedge_noise(vec2 p) {
    vec2 i=floor(p);
    vec2 q=fract(p);
    q=q*q*(3.-2.*q);
    float a=sera_wear_hash(vec3(i,21.4));
    float b=sera_wear_hash(vec3(i+vec2(1.,0.),21.4));
    float c=sera_wear_hash(vec3(i+vec2(0.,1.),21.4));
    float d=sera_wear_hash(vec3(i+vec2(1.),21.4));
    return mix(mix(a,b,q.x),mix(c,d,q.x),q.y);
}
vec3 yard_patina(vec3 base) {
    vec3 p=sera_wear_position;
    vec3 n=abs(sera_wear_normal);
    vec2 uv=(n.x>n.z)?p.zy:p.xy;
    bool cap=(n.y>max(n.x,n.z));
    if(cap)uv=p.xz;
    vec3 extent=max(yard_high-yard_low,vec3(.001));
    vec3 delta=max(min(p-yard_low,yard_high-p),vec3(0.));
    vec3 projected=delta+step(vec3(.70),n)*24.;
    float edge=min(projected.x,min(projected.y,projected.z));
    float grain=dedge_noise(uv*52.+13.8);
    float breakup=dedge_noise(uv*8.27+36.3);
    float field=dedge_noise(uv*3.65);
    float fleck=sera_wear_hash(vec3(floor(uv*155.),23.));
    float bloom=0.;
    float metal=0.;
    float origin=yard_high.y-.038;
    float barrel=yard_body.w;
    float u=uv.x;
    float side=abs(p.x);
    float stem=fract((u+.048)/.43)-.5;
    float distance_down=origin-p.y;
    // Fastener centres read from the cream head casing and the press rail.
    if(barrel==1. && !cap && n.z>.5) {
        float mount=min(abs(side-.536),abs(side-.905));
        float row=(p.y>.12)?.169:.017;
        float dx=mount-.007;
        float dy=p.y-row;
        float bolts=length(vec2(dx,dy));
        bloom=max(bloom,(1.-smoothstep(.052,.128,bolts))*step(.24,grain)*.75);
        stem=mount/.43;
        distance_down=-dy;
    }
    if(barrel==2. && !cap) {
        float seam=abs(p.y-.224);
        bloom=max(bloom,(1.-smoothstep(.01,.12,seam))*(.22+.61*breakup));
        distance_down=.224-p.y;
        stem=fract((u+.082)/.529)-.50;
    }
    if(barrel==3. && !cap && n.z>.42) {
        float side_bolt=abs(side-1.665);
        float bar=abs(p.y-1.757);
        bloom=max(bloom,(1.-smoothstep(.021,.098,bar))*(.24+breakup*.55));
        if(side_bolt<.18) {
            distance_down=1.81-p.y;
            stem=side_bolt/.43;
        }
    }
    // Localized enamel loss with narrow silver abrasion, corrosion collected
    // below horizontal joints, not a uniform sepia overall colour shift.
    float lip=1.-smoothstep(.009,.068,edge+.016*(grain-.59));
    float rim=1.-smoothstep(.002,.026,edge);
    float crack=lip*smoothstep(.35,.78,.58*breakup+.23*field+.19*grain);
    float waterline=0.;
    if(!cap && barrel<4.) {
        float drip_width=.013+.018*breakup;
        float line=abs(stem*.43+(grain-.5)*.011);
        float drag=1.-smoothstep(.016,.18+.57*field,distance_down);
        waterline=(1.-smoothstep(drip_width*.44,drip_width*1.24,line))*step(-.004,distance_down)*drag;
    }
    float mineral=clamp(max(crack,bloom)*(.59+.40*grain+.12*fleck)+waterline*.73,0.,1.);
    vec3 rust=mix(vec3(.09,.029,.012),vec3(.42,.114,.033),.42*fleck+.58*breakup);
    vec3 col=mix(base,rust,min(.84,yard_body.x*mineral));
    float around=1.-smoothstep(.03,.12,edge);
    float lower=1.-smoothstep(.041,.75,(p.y-yard_low.y)/extent.y);
    float cake=smoothstep(.4,.69,.52*field+.35*breakup+.13*grain+.24*lower);
    float mud=yard_body.y*clamp(.13+(.67+.19*around)*cake,0.,1.)*(.16+.84*lower);
    col=mix(col,mix(vec3(.075,.045,.036),vec3(.215,.111,.044),grain),mud);
    // Axles and moving bands retain a thin dark film at their bearings.
    float rim2=1.-smoothstep(.08,.36,min(delta.x,delta.z));
    float dirty=yard_body.z*(.30+.70*smoothstep(.25,.55,field))*(.19+.81*max(around,rim2));
    col=mix(col,base*vec3(.19,.24,.3)+vec3(.004,.006,.009),clamp(dirty,0.,.72));
    metal=rim*step(.62,breakup)*smoothstep(.28,.61,grain)*step(.285,fleck);
    col=mix(col,vec3(.49,.44,.35),metal*.47);
    return col;
}
"""
const BODY:="""
    if (opening_light_mix > 0.0001 && kind != 2 && material_hint != 3) {
        shaded = mix(shaded,yard_patina(shaded),opening_light_mix);
    }
"""
static func coat(mat:ShaderMaterial,mesh:MeshInstance3D)->void:
    var bounds:=mesh.mesh.get_aabb()
    var label:=str(mesh.get_parent().name)
    var name0:=str(mesh.name)
    var film_mask:=Vector4(.91,0.,.063,0.)
    if label=="Optic":film_mask=Vector4(1.0,.0,.0,1.)
    elif label=="Platen":film_mask=Vector4(1.16,.065,.23,2.)
    elif label=="House":film_mask=Vector4(.95,.085,.16,3.)
    elif label.begins_with("Bogie"):film_mask=Vector4(.94,.89,.32,0.)
    elif label.begins_with("Drive"):film_mask=Vector4(.59,.65,.66,4.)
    elif label.begins_with("Shoe"):film_mask=Vector4(.4,.93,.22,4.)
    elif label.begins_with("Roller"):film_mask=Vector4(.54,.12,.73,4.)
    elif label.begins_with("Elbow") or label.begins_with("Wrist") or label.begins_with("Crane"):film_mask=Vector4(.78,.0,.47,4.)
    if name0.contains("_rubber_") or name0.contains("_black_"):
        film_mask.x*=.32
    mat.set_shader_parameter("yard_low",bounds.position)
    mat.set_shader_parameter("yard_high",bounds.end)
    mat.set_shader_parameter("yard_body",film_mask)
