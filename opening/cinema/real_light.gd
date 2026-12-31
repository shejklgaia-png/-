## The high-model film is lit, not banded. Every opaque material of the set keeps
## its own instance and parameters; only its shader is exchanged for one that hands
## the pigment to real lights, a painted sky and one shadow map. leave() puts back
## the exact shaders, sky and light the shared game code owns.
extends RefCounted

const INCLUDE:='#include "res://shaders/sera_armor_cel.gdshaderinc"'
const REAL:='#include "res://opening/cinema/film_real.gdshaderinc"'
const KIT:="res://opening/cinema/clips/RealLight.res"
## What stands over a puddle is mirrored as a few soft capsules: no screen copy, no
## second view of the scene. xyz + radius for each end, colour + how much it shines.
const MIRROR:="""uniform sampler2D real_pools : hint_default_black, filter_linear_mipmap, repeat_disable;
uniform int real_count = 0;
uniform vec4 real_from[10];
uniform vec4 real_to[10];
uniform vec4 real_tint[10];
uniform sampler2D real_eater : source_color, hint_default_transparent, filter_linear_mipmap, repeat_disable;
uniform mat4 real_eater_at;
uniform float real_eater_on = 0.;
// The reclaimer is one flat picture standing where its face is.
vec4 real_machine(vec3 o, vec3 d) {
    if (real_eater_on < .5) { return vec4(0.); }
    vec3 a = (real_eater_at*vec4(o,1.)).xyz;
    vec3 b = (real_eater_at*vec4(d,0.)).xyz;
    float t = (-1.7-a.z)/(abs(b.z) < 1e-4 ? 1e-4 : b.z);
    vec3 hit = a+b*t;
    vec2 at = vec2((6.5-hit.x)/13.,1.-hit.y/9.75);
    if (t < 0. || at.x < 0. || at.x > 1. || at.y < 0. || at.y > 1.) { return vec4(0.); }
    // Moving water draws a picture out downwards: four taps, so the lit visor
    // leaves its streak even where the pool only meets the ray above it.
    vec4 sum = vec4(0.);
    float weight = 0.;
    vec3 peak = vec3(0.);
    for (int i = 0; i < 4; i++) {
        float share = 1.-.17*float(i);
        vec4 tap = textureLod(real_eater,at+vec2(0.,.036*float(i)),.8);
        sum += vec4(tap.rgb*tap.a,tap.a)*share;
        weight += share;
        peak = max(peak,tap.rgb*tap.a*share);
    }
    sum /= weight;
    return vec4(mix(sum.rgb/max(sum.a,.001),peak,.65),sum.a);
}
vec4 real_mirror(vec3 o, vec3 d, float blur) {
    vec3 paint = vec3(0.);
    float left = 1.;
    for (int i = 0; i < real_count; i++) {
        vec3 a = real_from[i].xyz-o;
        vec3 u = real_to[i].xyz-real_from[i].xyz;
        float uu = dot(u,u), ud = dot(u,d), ua = dot(u,a), da = dot(d,a);
        float s = clamp((ud*da-ua)/max(uu-ud*ud,1e-4),0.,1.);
        float t = max(dot(a+u*s,d),0.);
        float r = mix(real_from[i].w,real_to[i].w,s);
        float gap = length(a+u*s-d*t)-r;
        float soft = r*.30+blur*t;
        float cover = 1.-smoothstep(-soft,soft,gap);
        if (real_tint[i].a > .5) { paint += real_tint[i].rgb*(cover+.25*exp(-max(gap,0.)*3./max(r,.1))); }
        else { paint += left*pow(cover,.8)*real_tint[i].rgb; left *= 1.-pow(cover,1.3)*.96; }
    }
    return vec4(paint,left);
}
"""
const OUTPUT:="ALBEDO = clamp(shaded, vec3(0.0), vec3(1.0));"

var active:=false
var _art:Node
var _swapped:Dictionary={}
var _made:Dictionary={}
var _rain:Sky
var _dusk:Sky
var _prior:Dictionary={}
var _kit:Dictionary={}
var _mode:=-1
var _place:=&""
var _discs:Dictionary={}
var _stage:Node3D
var _visor:OmniLight3D
var _face:OmniLight3D
## A soft bounce from the lens side that only the wounded machine receives, so she
## stays the brightest thing in frame against the reclaimer and the low sun.
const LOD_PX:=2.
var _ids:SubViewport
const FLOOR:=-.0335
const SOLE:=.234
const HERO:=1<<15
var _hero:OmniLight3D
## Both machines take a rim from behind: low sun at dusk, open sky in the rain.
const RIM:=1<<14
var _rim:OmniLight3D
var _inside:OmniLight3D
var _prints:Array[MeshInstance3D]=[]
var _under:MeshInstance3D # the soft shade that stays under him in the fight
var _lit:=0.
var _home:Node3D
var _thin
var _dry:=-1.
var _dome:MeshInstance3D
var _battle:Node
var _storm:Node
var _yards:Dictionary={}
var _casters:Dictionary={}
var _shade_state:=-1
const INDOORS:=["09C","09D","10Choice","10CG","10C"]
var _worn:Array[GeometryInstance3D]=[]

static func wanted()->bool:
    return preload("res://scripts/sera_modular_armor.gd").is_high("D02")

func enter(art:Node,roots:Array)->void:
    if active or not wanted() or not art._owned_env or not art._owned_key:return
    active=true
    _art=art
    _load()
    _home=Node3D.new()
    _home.name="RealLight"
    art.add_child(_home)
    for root:Node in roots:
        if is_instance_valid(root):_walk(root)
    _thin=preload("res://opening/cinema/thin.gd").new()
    _thin.dress([art.cast.player,art.cast.partner,art])
    var env:Environment=art.env
    var key:DirectionalLight3D=art.key
    _prior={"sky":env.sky,"ambient":env.ambient_light_source,"reflect":env.reflected_light_source,"tonemap":env.tonemap_mode,
        "exposure":env.tonemap_exposure,"white":env.tonemap_white,"contribution":env.ambient_light_sky_contribution,"sky_energy":env.background_energy_multiplier,
        "aerial":env.fog_aerial_perspective,"scatter":env.fog_sun_scatter,"height":env.fog_height,"height_density":env.fog_height_density,"fog_energy":env.fog_light_energy,
        "basis":key.basis,"blur":key.shadow_blur}
    _mode=-1
    _dry=-1.
    _place=&""
    var view:=art.get_viewport()
    _prior["lod"]=view.mesh_lod_threshold
    view.mesh_lod_threshold=LOD_PX
    _soften(true)
    _visor=_omni(Color("ff7a2c"),2.6,11.,1.2)
    _face=_omni(Color("63dcff"),.42,1.5,1.4)
    _hero=_omni(Color("d3e2ee"),1.,7.,.6)
    _hero.light_cull_mask=HERO
    for piece:GeometryInstance3D in art.cast.player.find_children("*","GeometryInstance3D",true,false):
        if piece.layers&1:
            piece.layers|=HERO|RIM
            _worn.append(piece)
            if piece.material_override is ShaderMaterial:piece.material_override.set_shader_parameter("real_white",.86)
    for piece:GeometryInstance3D in art.cast.partner.find_children("*","GeometryInstance3D",true,false):
        if piece.layers&1:
            piece.layers|=RIM
            _worn.append(piece)
    _rim=_omni(Color("ffae68"),2.,5.5,.7)
    _rim.light_cull_mask=RIM
    _rim.light_specular=.2
    _inside=_omni(Color("8fb2cc"),.7,5.5,.8)
    for i in 4:_prints.append(_print())

func _omni(tint:Color,energy:float,reach:float,fall:float)->OmniLight3D:
    var light:=OmniLight3D.new()
    light.light_color=tint
    light.light_energy=energy
    light.omni_range=reach
    light.omni_attenuation=fall
    light.light_specular=0.
    _home.add_child(light)
    return light

func _print()->MeshInstance3D:
    var flat:=PlaneMesh.new()
    var ink:=StandardMaterial3D.new()
    ink.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
    ink.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
    ink.albedo_texture=_kit.soft
    ink.render_priority=-31
    flat.size=Vector2.ONE
    var piece:=MeshInstance3D.new()
    piece.mesh=flat
    piece.material_override=ink
    piece.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    _home.add_child(piece)
    return piece

## The dark line where a sole or a track actually meets the ground. It fades as
## the part leaves the floor, so a lifted foot never drags a shadow along.
func _tread_marks()->void:
    var cast=_art.cast
    var near:Array=[cast.bones.get("Foot_L"),cast.bones.get("Foot_R")]
    var crate:Transform3D=cast.partner.global_transform.orthonormalized()
    for i in 4:
        var piece:=_prints[i]
        var at:Vector3
        var ahead:Vector3
        var size:Vector2
        var high:float
        if i<2:
            var foot:Node3D=near[i]
            piece.visible=cast.player.visible and foot!=null
            if not piece.visible:continue
            at=foot.global_transform.orthonormalized()*Vector3(0.,0.,-.106)
            ahead=foot.global_basis.z
            size=Vector2(.70,.92)
            high=foot.global_position.y-FLOOR-SOLE
        else:
            piece.visible=cast.partner.visible
            if not piece.visible:continue
            at=crate*Vector3(-.235 if i==2 else .235,0.,0.)
            ahead=crate.basis.z
            size=Vector2(.40,.92)
            high=at.y-FLOOR
        ahead.y=0.
        ahead=ahead.normalized() if ahead.length()>.01 else Vector3.BACK
        var dark:=1.-smoothstep(.02,.30,high)
        piece.visible=dark>.01
        (piece.material_override as StandardMaterial3D).albedo_color=Color(.012,.015,.02,.92*dark)
        piece.global_transform=Transform3D(Basis(Vector3.UP.cross(ahead)*size.x,Vector3.UP,ahead*size.y),Vector3(at.x,FLOOR+.0105,at.z))

## Who throws a shadow. The two machines and what they handle always do. A grey sky
## throws none from the far yard, and nothing beyond the fence ever needs one.
const HANDLED:=["CarrierBox","Shelter","ScrapRigidLBoard","ScreeningSalvageMound","ReelPowerFeed","SalvagedWelder","R2_FieldService_R"]
## Once the box rides on his back it stands inside his own shadow.
const CARRIED:=["CarrierBox","ReelPowerFeed","SalvagedWelder","R2_FieldService_R"]
var stage_time:=0.
func _cast_shadows(after:bool,cut:String,stage:Node3D)->void:
    var walls:=after or cut in INDOORS
    var bench:=not after and stage_time<35.05
    var state:=int(after)*4+int(walls)*2+int(bench)
    if state==_shade_state:return
    _shade_state=state
    if _casters.is_empty():
        for name in HANDLED:
            var group:Node=_art.pieces.get_node_or_null(name)
            if group==null:continue
            for piece:MeshInstance3D in group.find_children("*","MeshInstance3D",true,false):
                if _swapped.has(piece.material_override):_casters[piece]=[piece.cast_shadow,3 if name in CARRIED else 0]
        for piece in _worn:
            if _art.cast.player.is_ancestor_of(piece) and piece is MeshInstance3D and not str(piece.get_path()).contains("ViewEdges"):_casters[piece]=[piece.cast_shadow,0]
        for piece:GeometryInstance3D in _art.cast.partner.find_children("*","GeometryInstance3D",true,false):
            if piece.cast_shadow!=0:_casters[piece]=[piece.cast_shadow,0]
        for place in ["Extractors","Heaps"]:
            for piece:GeometryInstance3D in stage.get_node(place).find_children("*","GeometryInstance3D",true,false):
                if piece.cast_shadow!=0:_casters[piece]=[piece.cast_shadow,2 if piece.name in [&"Skyline",&"ApronEdge"] else 1]
    for piece in _casters:
        if not is_instance_valid(piece):continue
        var kind:int=_casters[piece][1]
        var on:=kind==0 or (kind==1 and walls) or (kind==3 and (bench or after))
        var stand:MeshInstance3D=_thin.shade_of(piece) if piece is MeshInstance3D else null
        if stand:stand.visible=on
        piece.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON if on and stand==null else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _load()->void:
    if not _kit.is_empty():return
    var kit:=load(KIT)
    for name in ["metal","stone","rain","dusk","soft","eater"]:_kit[name]=ImageTexture.create_from_image((kit.get_meta(name) as Texture2D).get_image()) # the packed kind loses its mip chain here
    _rain=_sky(_kit.rain)
    _dusk=_sky(_kit.dusk)

func _sky(picture:Texture2D)->Sky:
    var paint:=PanoramaSkyMaterial.new()
    paint.panorama=picture
    var sky:=Sky.new()
    sky.sky_material=paint
    sky.radiance_size=Sky.RADIANCE_SIZE_128
    sky.process_mode=Sky.PROCESS_MODE_QUALITY
    return sky

func _walk(root:Node)->void:
    var all:Array=root.find_children("*","GeometryInstance3D",true,false)
    if root is GeometryInstance3D:all.append(root)
    for piece:GeometryInstance3D in all:
        _take(piece.material_override)
        if piece is MeshInstance3D and piece.mesh:
            for i in piece.mesh.get_surface_count():
                _take(piece.get_surface_override_material(i))

func _take(material:Material)->void:
    var paint:=material as ShaderMaterial
    if paint==null or paint.shader==null or _swapped.has(paint):return
    var source:=paint.shader
    if not _made.has(source):_made[source]=_translate(source.code)
    var made:Shader=_made[source]
    if made==null:return
    _swapped[paint]=source
    paint.shader=made
    if source.code.contains("yard_metal_wet"):_yards[paint]=true
    var yard:=source.code.contains("yard_metal_wet")
    paint.set_shader_parameter("real_grain",_kit.stone if source.code.contains("yard_contact") else _kit.metal)
    paint.set_shader_parameter("real_grain_scale",.46 if yard else 1.35)
    paint.set_shader_parameter("real_grain_depth",.30 if yard else .34)

func _translate(code:String)->Shader:
    if not code.contains(INCLUDE):return null
    var out:=code.replace(INCLUDE,REAL)
    var tail:=""
    if code.contains(OUTPUT):
        # The shared full-body shader: actors and the reclaimer.
        out=out.replace("render_mode unshaded,","render_mode diffuse_burley, specular_schlick_ggx,")
        out=out.replace("vec3 shaded = original * multiplier;","vec3 shaded = original;")
        out=out.replace("shaded *= exposure * opening_scene_tone;","")
        tail="""
    if (kind != 2 && material_hint != 3 && !lens_emissive) {
        vec3 real_n = flat_normal;
        vec3 real_base = ALBEDO;
        float real_up = smoothstep(.2,.8,world_normal.y);
        real_metal(real_base,real_n,ROUGHNESS,METALLIC,SPECULAR,VERTEX,real_wrap(sera_wear_position,sera_wear_normal),real_up,1.);
        ALBEDO = real_base;
        NORMAL = real_n;
    } else {
        EMISSION += ALBEDO;
        ALBEDO = vec3(0.0);
        ROUGHNESS = .25;
    }
"""
    elif code.contains("opening_crate_dirt"):
        tail="""
    bool real_crate = opening_crate_dirt;
    bool real_glass = real_crate && UV2.x > .5 && UV2.y > .5;
    if (source_emission_energy > 0. && max(own_emission.r,max(own_emission.g,own_emission.b)) > .25 && !real_glass) {
        ALBEDO = vec3(0.);
    } else if (real_glass) {
        ALBEDO = original_pigment*.22;
        ROUGHNESS = .07;
        SPECULAR = .6;
        METALLIC = 0.;
    } else {
        vec3 real_n = normalize(NORMAL);
        vec3 real_base = ALBEDO;
        vec3 real_w = normalize((INV_VIEW_MATRIX*vec4(real_n,0.)).xyz);
        vec2 real_uv = real_crate ? UV*4.3 : real_wrap(mill_coord,mill_axis);
        real_metal(real_base,real_n,ROUGHNESS,METALLIC,SPECULAR,VERTEX,real_uv,smoothstep(.2,.8,real_w.y),real_crate ? .42 : 1.);
        ALBEDO = real_base;
        NORMAL = real_n;
        if (!real_crate && UV2.x > .5) { AO = mix(.25,1.,UV2.y); AO_LIGHT_AFFECT = .45; }
    }
"""
    elif code.contains("yard_contact"):
        tail="""
    vec3 real_n = normalize(NORMAL);
    vec4 stone = texture(real_grain,p*.62);
    vec4 broad = texture(real_grain,p.yx*.171+vec2(.31,.77));
    float damp0 = pool;
    float depth = texture(real_pools,p/64.+.5).r;
    float scatter = dust(p*vec2(.55,.71)+vec2(3.1,8.7))*.62+dust(p*1.63+1.9)*.30;
    float real_pool = smoothstep(.40,.54,max(depth,.95*scatter*scatter+.10*damp0)+.14*(broad.b-.70)+.08*(stone.b-.7)+.12*seam)*yard_wetness;
    float damp = clamp(water*1.15,0.,1.);
    vec2 slope = (stone.xy*2.-1.)*.75+(broad.xy*2.-1.)*.35;
    real_n = real_tilt(real_n,VERTEX,p,slope*(1.-real_pool));
    ALBEDO *= (1.-.20*(1.-stone.a))*mix(1.,.40,damp)*mix(1.,.72,yard_wetness);
    ALBEDO = mix(ALBEDO,ALBEDO*vec3(.30,.34,.36),real_pool);
    ROUGHNESS = mix(mix(.88,.42,damp)+.16*(stone.b-.7),.05,real_pool);
    SPECULAR = mix(.35,.55,damp);
    METALLIC = .75*real_pool;
    if (real_pool > .02) {
        vec3 toward = normalize((INV_VIEW_MATRIX*vec4(reflect(-VIEW,real_tilt(NORMAL,VERTEX,p,(texture(real_grain,p*.33+vec2(.2,.6)).xy*2.-1.)*.07)),0.)).xyz);
        toward.y = abs(toward.y);
        vec4 seen = real_mirror((INV_VIEW_MATRIX*vec4(VERTEX,1.)).xyz,toward,.018);
        float bright = mix(.27,.44,pow(1.-abs(toward.y),2.));
        vec4 rig = real_machine((INV_VIEW_MATRIX*vec4(VERTEX,1.)).xyz,toward);
        ALBEDO = mix(ALBEDO,vec3(bright)*seen.a*(1.-rig.a),real_pool);
        EMISSION = (seen.rgb+rig.rgb*rig.a*seen.a*2.3)*bright*real_pool;
    }
    AO = contact;
    AO_LIGHT_AFFECT = .3;
    NORMAL = real_n;
"""
    else:
        if not code.contains("paint_position") and not code.contains("built_normal") and not code.contains("sera_surface_wear.gdshaderinc") and not code.contains("sera_wear_position"):
            return null
        var place:="sera_wear_position"
        var axis:="n"
        var shade:="COLOR.a"
        if code.contains("paint_position"):
            place="paint_position"
            shade="(UV2.x > .5 ? UV2.y : 1.)"
        elif code.contains("built_normal"):
            place="built"
            shade="1."
        tail="""
    vec3 real_n = normalize(NORMAL);
    vec3 real_w = normalize((INV_VIEW_MATRIX*vec4(real_n,0.)).xyz);
    vec3 real_base = ALBEDO;
    real_metal(real_base,real_n,ROUGHNESS,METALLIC,SPECULAR,VERTEX,real_wrap(%s,%s),smoothstep(.2,.8,real_w.y),1.);
    ALBEDO = real_base;
    NORMAL = real_n;
    AO = mix(.25,1.,%s);
    AO_LIGHT_AFFECT = .45;
"""%[place,axis,shade]
    if code.contains("yard_contact"):out=out.replace("void fragment() {",MIRROR+"void fragment() {")
    var end:=out.rfind("}")
    out=out.substr(0,end)+tail+"}\n"
    var shader:=Shader.new()
    shader.code=out
    return shader

## Round contact shade under each actor: soft now that real shadows fall as well.
func _soften(on:bool)->void:
    for piece:MeshInstance3D in _art.shadows+[_art.rig_shade]:
        var paint:=piece.material_override as StandardMaterial3D
        if on:
            if not _discs.has(piece):_discs[piece]=piece.mesh
            var flat:=PlaneMesh.new()
            flat.size=Vector2(1.45,1.45)
            piece.mesh=flat
            paint.albedo_texture=_kit.soft
        elif _discs.has(piece):
            piece.mesh=_discs[piece]
            paint.albedo_texture=null
    if not on:_discs.clear()

## Where his lit sensor is and which way it looks, neck and all.
func _pane(cast)->Transform3D:
    var body:Transform3D=cast.partner.global_transform.orthonormalized()
    var ahead:=Basis(-body.basis.x,body.basis.y,-body.basis.z)
    var rig:=cast.partner.get_meta("sera_crate_rig") as Skeleton3D
    var bone:int=cast.sensor_joint
    if rig==null or bone<0:return Transform3D(ahead,body*Vector3(0.,.877,-.264))
    var pose:=rig.get_bone_global_pose(bone)
    var turn:Basis=(rig.global_basis*pose.basis*rig.get_bone_global_rest(bone).basis.inverse()*rig.global_basis.inverse()).orthonormalized()
    return Transform3D(turn*ahead,rig.to_global(pose*cast.sensor_local))

func _capsules(day:float)->void:
    var cast=_art.cast
    _lit=0.
    if cast.partner.visible and is_instance_valid(cast.sensor):
        _lit=1. if cast.sensor.material_override!=cast.sensor_off else clampf(cast.sensor_off.emission.get_luminance()*cast.sensor_off.emission_energy_multiplier/.31,0.,1.)
    var from:=PackedVector4Array()
    var to:=PackedVector4Array()
    var tint:=PackedVector4Array()
    var add:=func(a:Vector3,ra:float,b:Vector3,rb:float,c:Vector3,shine:=0.)->void:
        from.append(Vector4(a.x,a.y,a.z,ra));to.append(Vector4(b.x,b.y,b.z,rb));tint.append(Vector4(c.x*day,c.y*day,c.z*day,0.) if shine<=0. else Vector4(c.x*shine,c.y*shine,c.z*shine,1.))
    if cast.partner.visible:
        var p:Transform3D=cast.partner.global_transform.orthonormalized()
        var pane:=_pane(cast)
        var brow:Vector3=pane.origin-pane.basis.z*.17
        add.call(brow-pane.basis.x*.15,.13,brow+pane.basis.x*.15,.13,Vector3(1.3,1.26,1.2))
        add.call(pane.origin-pane.basis.x*.11,.024,pane.origin+pane.basis.x*.11,.024,Vector3(.15,.62,.72),1.2*_lit)
        for side in [-.24,.24]:add.call(p*Vector3(side,.13,-.30),.13,p*Vector3(side,.13,.30),.13,Vector3(.30,.30,.31))
        add.call(p*Vector3(0.,.36,0.),.20,p*Vector3(0.,.62,0.),.17,Vector3(.95,.92,.85))
    if cast.player.visible:
        var b:Dictionary=cast.bones
        var head:Vector3=b.Head.global_position
        var hips:Vector3=b.Waist.global_position
        add.call(head,.17,head.lerp(hips,.55),.27,Vector3(1.15,1.40,1.56))
        for side in ["L","R"]:
            var foot:Node3D=b.get("Foot_"+side)
            if foot==null:continue
            # The shoe reaches a hand further down and out than its ankle.
            var shoe:Transform3D=foot.global_transform.orthonormalized()
            add.call(shoe*Vector3(0.,-.13,-.215),.11,shoe*Vector3(0.,-.13,.005),.11,Vector3(1.02,1.24,1.40))
            add.call(hips,.13,foot.global_position,.10,Vector3(1.02,1.24,1.40))
    var floor_paint:ShaderMaterial=_stage._floor
    while from.size()<10:
        from.append(Vector4.ZERO);to.append(Vector4.ZERO);tint.append(Vector4.ZERO)
    floor_paint.set_shader_parameter("real_from",from)
    floor_paint.set_shader_parameter("real_to",to)
    floor_paint.set_shader_parameter("real_tint",tint)
    floor_paint.set_shader_parameter("real_count",10)
    floor_paint.set_shader_parameter("real_eater",_kit.eater)
    floor_paint.set_shader_parameter("real_eater_at",Projection(cast.salvage.global_transform.affine_inverse()))
    floor_paint.set_shader_parameter("real_eater_on",1. if cast.salvage.visible else 0.)

# The outline pass draws the actors again; both passes must pick one shape.
func _find_ids()->void:
    if is_instance_valid(_ids):return
    _ids=_art.get_tree().root.find_child("SeraVisibleIDs",true,false) as SubViewport
    if _ids:_ids.mesh_lod_threshold=LOD_PX

func _pools()->void:
    if _stage.place==_place:return
    _place=_stage.place
    var ground:Node=_stage.get_node("Extractors" if _place==&"loading" else "Heaps")
    _stage._floor.set_shader_parameter("real_pools",ground.get_meta("yard_water",null))

## Both painted skies on one far dome while the weather breaks. The sky resource
## itself changes once, half way, so its reflections are baked once.
func _veil(c:float)->void:
    var between:=c>.001 and c<.999
    if _dome==null:
        if not between:return
        var ball:=SphereMesh.new()
        ball.radius=1.
        ball.height=2.
        ball.radial_segments=24
        ball.rings=12
        _dome=MeshInstance3D.new()
        _dome.mesh=ball
        _dome.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        _dome.extra_cull_margin=1000.
        _dome.set_meta("FX_NO_OUTLINE",true)
        _dome.set_meta("sera_skip_common_id_outline",true)
        var paint:=ShaderMaterial.new()
        paint.shader=Shader.new()
        paint.shader.code=DOME
        paint.set_shader_parameter("rain",_kit.rain)
        paint.set_shader_parameter("dusk",_kit.dusk)
        _dome.material_override=paint
        _home.add_child(_dome)
    _dome.visible=between
    if between:(_dome.material_override as ShaderMaterial).set_shader_parameter("turn",c)

const DOME:="""shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled, shadows_disabled;
uniform sampler2D rain : source_color, filter_linear, repeat_enable;
uniform sampler2D dusk : source_color, filter_linear, repeat_enable;
uniform float turn = 0.;
varying vec3 way;
void vertex() {
    way = VERTEX;
    POSITION = PROJECTION_MATRIX * vec4((VIEW_MATRIX * vec4(VERTEX, 0.)).xyz, 1.);
    POSITION.z = -POSITION.w * .99999;
}
void fragment() {
    vec3 d = normalize(way);
    vec2 at = vec2(atan(d.x, -d.z) / TAU + .5, acos(d.y) / PI);
    ALBEDO = mix(textureLod(rain, at, 0.).rgb, textureLod(dusk, at, 0.).rgb, turn);
}
"""

func sample(after:bool,cut:String,stage:Node3D,seconds:float)->void:
    stage_time=seconds
    if not active:return
    _find_ids()
    _stage=stage
    var was:float=_art.key.light_energy
    _capsules(.62 if after else .66)
    _cast_shadows(after,cut,stage)
    _pools()
    var mood:=pow(clampf(was/1.06,.25,1.1),.8)
    _weather(1. if after else 0.,mood,(1.02 if cut.begins_with("03") or cut.begins_with("04") else 1.28)*mood)
    _place_lights(1. if after else 0.,cut)
    _art.lamp.light_energy*=.55

## The two skies as one dial: 0 is the rain, 1 the low sun. The film only ever
## stands at an end; the fight turns it as the machine fails.
const RAIN:={"pitch":-46.,"sun":"c9dcea","shade":.66,"blur":2.5,"reach":22.,"exposure":.96,"tint":"000000","sky":1.,"fog":"6b7f8e","thick":.0085,
    "aerial":.5,"scatter":0.,"veil":.15,"contrast":1.12,"colour":1.}
const DUSK:={"pitch":-24.,"sun":"ffc48c","shade":.96,"blur":1.,"reach":26.,"exposure":1.,"tint":"7fa2dc","sky":.35,"fog":"bd9a92","thick":.0020,
    "aerial":.40,"scatter":.12,"veil":0.,"contrast":1.04,"colour":1.05}
func _weather(c:float,mood:float,sun:float)->void:
    var env:Environment=_art.env
    var key:DirectionalLight3D=_art.key
    var mode:=int(c>=.5)
    if mode!=_mode:
        _mode=mode
        env.sky=_dusk if mode else _rain
        env.ambient_light_source=Environment.AMBIENT_SOURCE_SKY
        env.reflected_light_source=Environment.REFLECTION_SOURCE_SKY
        env.tonemap_mode=Environment.TONE_MAPPER_FILMIC
        env.tonemap_white=6.
        env.background_energy_multiplier=1.
        key.directional_shadow_mode=DirectionalLight3D.SHADOW_ORTHOGONAL
        key.shadow_bias=.05
        key.shadow_normal_bias=.9
    if absf(c-_dry)>.02 or (c!=_dry and (c==0. or c==1.)):
        _dry=c
        for paint:ShaderMaterial in _swapped:paint.set_shader_parameter("real_wet",(1.-c)*(.5 if _yards.has(paint) else 1.))
    var at:=func(k:String)->float:return lerpf(RAIN[k],DUSK[k],c)
    var hue:=func(k:String)->Color:return Color(RAIN[k]).lerp(Color(DUSK[k]),c)
    env.adjustment_enabled=true
    key.shadow_enabled=true
    key.rotation_degrees=Vector3(at.call("pitch"),-39.,0.)
    key.light_color=hue.call("sun")
    key.light_energy=lerpf(sun,2.7,c)
    key.shadow_opacity=at.call("shade")
    key.shadow_blur=at.call("blur")
    key.directional_shadow_max_distance=at.call("reach")
    env.tonemap_exposure=at.call("exposure")
    env.ambient_light_energy=lerpf(.52*mood,.80,c)
    env.ambient_light_color=Color(DUSK.tint)
    env.ambient_light_sky_contribution=at.call("sky")
    env.fog_light_color=hue.call("fog")
    env.fog_density=at.call("thick")
    env.fog_aerial_perspective=at.call("aerial")
    env.fog_sun_scatter=at.call("scatter")
    env.fog_sky_affect=at.call("veil")
    env.adjustment_brightness=1.
    env.adjustment_contrast=at.call("contrast")
    env.adjustment_saturation=at.call("colour")

func _place_lights(c:float,cut:String)->void:
    var cast=_art.cast
    _visor.visible=cast.salvage.visible and c<.5
    if _visor.visible:
        var m:Transform3D=cast.salvage.global_transform
        _visor.global_position=m*Vector3(0.,3.35,-3.4)
    _face.visible=_lit>.02 and c<.5
    if _face.visible:
        var pane:=_pane(cast)
        _face.global_position=pane.origin+pane.basis.z*.22
        _face.light_energy=.10*_lit

    _hero.visible=cast.player.visible
    if _hero.visible:
        var lens:Camera3D=_art.get_viewport().get_camera_3d()
        var chest:Vector3=cast.bones.Head.global_position.lerp(cast.bones.Waist.global_position,.6)
        var side:Vector3=(lens.global_position-chest).normalized() if lens else Vector3.BACK
        _hero.global_position=chest+side*2.6+Vector3.UP*.9
        _hero.light_color=Color("d3e2ee").lerp(Color("b9c9ea"),c)
        _hero.light_energy=lerpf(1.45,.60,c)
    _rim.visible=cast.player.visible or cast.partner.visible
    if _rim.visible:
        var eye:Camera3D=_art.get_viewport().get_camera_3d()
        var both:Vector3=cast.partner.global_position+Vector3.UP*.7
        if cast.player.visible:
            var body:Vector3=cast.bones.Waist.global_position
            both=body if not cast.partner.visible or body.distance_to(both)>3.5 else body.lerp(both,.5)
        var away:Vector3=(both-eye.global_position).slide(Vector3.UP).normalized() if eye else Vector3.FORWARD
        var sun:Vector3=_art.key.global_basis.z.slide(Vector3.UP).normalized()
        _rim.global_position=both+(away+sun*.7).normalized()*2.1+Vector3.UP*1.1
        _rim.light_color=Color("a9c8e0").lerp(Color("ffae68"),c)
        _rim.light_energy=lerpf(.9,2.4,c)
    _inside.visible=cut in INDOORS
    _inside.global_position=Vector3(.15,1.75,8.6)
    _tread_marks()

## The first fight happens in the last frame of the film. It keeps that light, that
## sky and that machine; only the clothes it wears in play come back underneath.
func fight(art:Node,roots:Array,battle:Node,weather:Node,stage:Node3D)->void:
    if not wanted() or not art._owned_env or not art._owned_key:return
    enter(art,roots)
    if not active:return
    _battle=battle
    _storm=weather
    _stage=stage
    _place=&""
    for mark:Node in [battle.player_floor_mark,battle.target_floor_mark]:
        if mark is VisualInstance3D:mark.layers=0
    _cast_shadows(false,"",stage)
    _under=(_art.shadows[0] as MeshInstance3D).duplicate() as MeshInstance3D
    _under.visible=true
    _home.add_child(_under)
    var beat:=Ticker.new()
    beat.owner_light=self
    beat.process_priority=900
    _home.add_child(beat)
    fight_frame()

class Ticker extends Node:
    var owner_light
    func _process(_delta:float)->void:owner_light.fight_frame()

func fight_frame()->void:
    if not active or not is_instance_valid(_battle):return
    var c:float=smoothstep(0.,1.,_storm.clearance)
    _art.cast.scrap_eater.follow()
    _find_ids()
    _pools()
    _capsules(.66)
    _tread_marks()
    var hips:Vector3=_art.cast.bones.Waist.global_position
    _under.global_transform=Transform3D(Basis.from_scale(_art.MARK_IN[0]),Vector3(hips.x,FLOOR+.008,hips.z))
    _weather(c,.854,1.28*.854)
    _place_lights(c,"")
    _veil(c)


func leave()->void:
    if not active:return
    active=false
    for piece in _worn:
        if is_instance_valid(piece):piece.layers&=~(HERO|RIM)
    _worn.clear()
    for piece in _casters:
        if is_instance_valid(piece):piece.cast_shadow=_casters[piece][0]
    _casters.clear()
    _thin.undress()
    _shade_state=-1
    _soften(false)
    _prints.clear()
    _under=null
    _dome=null
    _battle=null
    _storm=null
    if is_instance_valid(_home):_home.queue_free()
    _home=null
    for paint:ShaderMaterial in _swapped:
        if is_instance_valid(paint):paint.shader=_swapped[paint]
    _swapped.clear()
    _yards.clear()
    var env:Environment=_art.env
    if _art.is_inside_tree():_art.get_viewport().mesh_lod_threshold=_prior.lod
    if is_instance_valid(_ids):_ids.mesh_lod_threshold=1.
    _ids=null
    env.sky=_prior.sky
    env.ambient_light_source=_prior.ambient
    env.reflected_light_source=_prior.reflect
    env.ambient_light_sky_contribution=_prior.contribution
    env.tonemap_mode=_prior.tonemap
    env.tonemap_exposure=_prior.exposure
    env.tonemap_white=_prior.white
    env.background_energy_multiplier=_prior.sky_energy
    env.fog_aerial_perspective=_prior.aerial
    env.fog_sun_scatter=_prior.scatter
    _art.key.basis=_prior.basis
    _art.key.shadow_blur=_prior.blur
    _mode=-1
