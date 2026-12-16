## Camera-local look for the opening only. The existing full-body shaders
## are unshaded. Put a low-key grade after their original cel/wear calculation
## on private material copies; a hot directional light alone cannot reach them.
## No global rendering override, screen texture, second character pass or HUD grade.
extends Node
const S = preload("res://opening/cinema/score.gd")
const Patina=preload("res://opening/cinema/yard_skin.gd")
const NativeCel=preload("res://opening/cinema/film_cel.gdshader")
const INK := {"actor_outside_override_px":1.75, "crate_outside_px":1.75}
const OUTPUT := "ALBEDO = clamp(shaded, vec3(0.0), vec3(1.0));"
const DECL := """
uniform float opening_light_mix : hint_range(0.0,1.0) = 0.0;
uniform float opening_sun : hint_range(0.0,1.0) = 0.0;
uniform bool opening_iron = false;
"""
const GRADE := """
    // Treat optics as sources, not painted metal. Keep dark neck/hand
    // mechanics off the black clip while shaping the larger enamel faces.
    if (opening_light_mix > 0.0001 && kind != 2 && material_hint != 3) {
        float direct = dot(world_normal, normalize(vec3(-0.69, 0.73, 0.41)));
        float side = 0.40 * smoothstep(-0.16, -0.08, direct) + 0.60 * smoothstep(0.27, 0.36, direct);
        float tone = dot(shaded, vec3(0.25, 0.64, 0.11));
        float mark = smoothstep(0.07, 0.34, tone);
        vec3 fill = mix(vec3(0.85,0.88,0.94),vec3(0.61,0.68,0.76),mark);
        vec3 lit = shaded * mix(fill,vec3(1.085,1.034,0.998),side);
        vec3 soft_rim = vec3(0.016,0.020,0.033) *
            (1.0-smoothstep(0.0,0.36,abs(flat_normal.z))) * (1.0-side);
        shaded = mix(shaded, lit+soft_rim, opening_light_mix);
    }
    // A real sun cannot reach unshaded armour. Its lit bands, cool
    // shadows and reflected warm edge are evaluated on this camera only.
    // Do not recolour emergency strips, power lenses or luminous details.
    if (opening_sun > 0.0001 && kind != 2 && material_hint != 3 && !lens_emissive) {
        float sun_dot = dot(world_normal, normalize(vec3(-0.496,0.616,0.612)));
        float light_face = smoothstep(0.02,0.34,sun_dot);
        float rim = 1.0-smoothstep(0.025,0.29,abs(flat_normal.z));
        vec3 lit_sun = shaded * mix(vec3(0.80,0.855,0.94),vec3(1.155,1.10,1.025),light_face);
        if (opening_iron) {
            // Reconstruct world height, not UV/local height per panel or
            // screen Y. One continuous value field spans house and bogies.
            float h = (INV_VIEW_MATRIX * vec4(VERTEX,1.0)).y;
            float shade = smoothstep(0.24,4.16,h);
            vec3 steel = mix(vec3(1.09,1.045,0.985),vec3(0.325,0.387,0.475),shade);
            vec3 cavity = vec3(0.008,0.011,0.019) * shade;
            lit_sun = lit_sun * steel + cavity;
        } else {
            // A narrow glint separates the worn shoulders from the intake.
            lit_sun += vec3(0.062,0.047,0.027) * rim * smoothstep(-0.34,0.15,sun_dot);
        }
        shaded = mix(shaded,lit_sun,opening_sun);
    }
"""
var _shaders:Dictionary={}
var _materials:Dictionary={}
var _native_textures:Dictionary={}
var _native_shaders:Dictionary={}
var _native_materials:Dictionary={}
var _world_shaders:Dictionary={}
var _world_materials:Dictionary={}
var _flat_slots:=0
var _world_slots:=0
var _slots:Array=[]
var _saved_ink:Dictionary={}
var _ink:ShaderMaterial
var _camera:Camera3D
var _mix:float=-1.
var _sun:float=-1.
var _sun_casters:Array[GeometryInstance3D]=[]
var _crate_enamel:Array[ShaderMaterial]=[]
var _crate_relief:float=-1.
var _active:=false
var _inspect_frames:=0

func _ready()->void:
    # The normal compositor creates its quad at priority 10000. Its camera
    # identity is the ownership check even in a viewport reused by the base.
    process_priority=10001
    set_process(false)

func _variant(original:ShaderMaterial,clad:MeshInstance3D=null,rolling:MultiMeshInstance3D=null)->ShaderMaterial:
    var coat_key:Variant=original
    if clad!=null:coat_key=clad
    if rolling!=null:coat_key=rolling
    if _materials.has(coat_key):return _materials[coat_key]
    var source:=original.shader
    if source==null:return null
    var iron:bool=clad!=null and source.code.contains("varying vec3 sera_wear_position")
    var program:=Vector2i(source.get_instance_id(),int(iron))
    if not _shaders.has(program):
        var code:=source.code
        if not code.contains(OUTPUT) or not code.contains("vec3 world_normal") or not code.contains("int kind"):
            _shaders[program]=null
            return null
        var local:=Shader.new()
        var declarations:=DECL+(Patina.DECL if iron else "")
        local.code=code.replace("void fragment() {",declarations+"void fragment() {").replace(OUTPUT,(Patina.BODY if iron else "")+GRADE+OUTPUT)
        _shaders[program]=local
    var derived:Shader=_shaders[program]
    if not derived:return null
    var copy:=original.duplicate() as ShaderMaterial
    copy.shader=derived
    for prop:Dictionary in original.get_property_list():
        var name_key:=str(prop.name)
        if not name_key.begins_with("shader_parameter/"):continue
        var key:=name_key.trim_prefix("shader_parameter/")
        var value:Variant=original.get_shader_parameter(key)
        if value!=null:copy.set_shader_parameter(key,value)
    if iron:Patina.coat(copy,clad)
    copy.set_shader_parameter("opening_iron",clad!=null or rolling!=null)
    _materials[coat_key]=copy
    return copy

func _native(original:StandardMaterial3D,flat_faces:bool,machine:bool)->ShaderMaterial:
    if original.shading_mode==BaseMaterial3D.SHADING_MODE_UNSHADED or original.transparency!=BaseMaterial3D.TRANSPARENCY_DISABLED or original.albedo_color.a<.999:
        return null
    if original.no_depth_test or original.normal_enabled or original.refraction_enabled or original.billboard_mode!=BaseMaterial3D.BILLBOARD_DISABLED:
        return null
    var key:Vector3i=Vector3i(original.get_instance_id(),int(flat_faces),int(machine))
    if _native_materials.has(key):return _native_materials[key]
    if not _native_textures.has("white"):
        var white:=Image.create(1,1,false,Image.FORMAT_RGB8)
        white.fill(Color.WHITE)
        _native_textures["white"]=ImageTexture.create_from_image(white)
        var black:=Image.create(1,1,false,Image.FORMAT_RGB8)
        black.fill(Color.BLACK)
        _native_textures["black"]=ImageTexture.create_from_image(black)
    var style:=Vector2i(original.cull_mode,int(original.texture_repeat))
    if not _native_shaders.has(style):
        var cull:Array[String]=["cull_back","cull_front","cull_disabled"]
        var sh:=Shader.new()
        sh.code=NativeCel.code.replace("cull_back",cull[style.x]).replace("repeat_enable","repeat_enable" if style.y else "repeat_disable")
        _native_shaders[style]=sh
    var out:=ShaderMaterial.new()
    out.shader=_native_shaders[style]
    out.render_priority=original.render_priority
    out.next_pass=original.next_pass
    out.set_shader_parameter("source_texture",original.albedo_texture if original.albedo_texture else _native_textures["white"])
    out.set_shader_parameter("source_tint",original.albedo_color)
    out.set_shader_parameter("uv_scale",Vector2(original.uv1_scale.x,original.uv1_scale.y))
    out.set_shader_parameter("uv_offset",Vector2(original.uv1_offset.x,original.uv1_offset.y))
    out.set_shader_parameter("source_roughness",original.roughness)
    out.set_shader_parameter("source_metallic",original.metallic)
    out.set_shader_parameter("source_specular",original.metallic_specular)
    out.set_shader_parameter("vertex_color",original.vertex_color_use_as_albedo)
    out.set_shader_parameter("face_flat",flat_faces)
    out.set_shader_parameter("opening_iron",machine)
    out.set_shader_parameter("has_emission",original.emission_enabled)
    if original.emission_enabled:
        var add:bool=original.emission_operator==BaseMaterial3D.EMISSION_OP_ADD
        out.set_shader_parameter("emission_add",add)
        out.set_shader_parameter("source_emission",Vector3(original.emission.r,original.emission.g,original.emission.b))
        out.set_shader_parameter("source_emission_energy",original.emission_energy_multiplier)
        out.set_shader_parameter("source_emission_tex",original.emission_texture if original.emission_texture else _native_textures["black" if add else "white"])
    _native_materials[key]=out
    return out

func _world_npr(original:ShaderMaterial)->ShaderMaterial:
    if _world_materials.has(original):return _world_materials[original]
    var sh:=original.shader
    if not sh or not sh.code.contains("sera_world_cel(pigment, world_n,"):return null
    if not _world_shaders.has(sh):
        var out:=Shader.new()
        out.code=sh.code.replace("void fragment() {",DECL+"void fragment() {").replace(
            "ROUGHNESS = source_roughness;", """
    float key = dot(world_n, normalize(vec3(-0.53,0.70,0.46)));
    vec3 bands = mix(vec3(0.69,0.75,0.81), vec3(0.92,0.96,1.00), smoothstep(-0.18,-0.10,key));
    bands = mix(bands, vec3(1.12,1.08,1.025), smoothstep(0.30,0.39,key));
    ALBEDO *= mix(vec3(1.0), bands, 0.83 * opening_light_mix * sera_cel_strength);
    ROUGHNESS = mix(source_roughness, 0.94, opening_light_mix * 0.8);""")
        _world_shaders[sh]=out
    var mat:=original.duplicate() as ShaderMaterial
    mat.shader=_world_shaders[sh]
    for prop:Dictionary in original.get_property_list():
        var n:=str(prop.name)
        if not n.begins_with("shader_parameter/"):continue
        var param:=n.trim_prefix("shader_parameter/")
        var value:Variant=original.get_shader_parameter(param)
        if value!=null:mat.set_shader_parameter(param,value)
    _world_materials[original]=mat
    return mat

func _cover(root:Node3D,flat_faces:bool=false,machine:bool=false)->void:
    if not is_instance_valid(root):return
    for p:GeometryInstance3D in root.find_children("*","GeometryInstance3D",true,false):
        if not (p is MeshInstance3D or p is MultiMeshInstance3D):continue
        if p is MeshInstance3D and (not p.mesh or p.mesh is QuadMesh or p.mesh is ImmediateMesh):continue
        var overridden:bool=p.material_override!=null or p is MultiMeshInstance3D
        for i:int in (1 if overridden else p.mesh.get_surface_count()):
            var material:Material=p.material_override if overridden else p.get_active_material(i)
            var replacement:ShaderMaterial
            if material is StandardMaterial3D:replacement=_native(material,flat_faces,machine)
            elif material is ShaderMaterial:replacement=_world_npr(material)
            if not replacement:continue
            var prior:Material=p.material_override if overridden else p.get_surface_override_material(i)
            if overridden:p.material_override=replacement
            else:p.set_surface_override_material(i,replacement)
            _slots.append([p,-1 if overridden else i,prior,replacement])
            if flat_faces and p.get_meta("opening_crate_oxide",false):
                replacement.set_shader_parameter("opening_crate_oxide",1.)
            if flat_faces:
                _flat_slots+=1
                if material is StandardMaterial3D and p.name=="CRATE_Shell" and replacement not in _crate_enamel:
                    _crate_enamel.append(replacement)
            else:_world_slots+=1

func enter(cast,film_camera:Camera3D,stage:Node3D=null,props:Node3D=null)->void:
    if _active:return
    _camera=film_camera
    _active=true
    _mix=-1.
    _sun=-1.
    _crate_relief=-1.
    _flat_slots=0
    _world_slots=0
    _cover(cast.partner,true)
    _cover(cast.salvage,false,true)
    _cover(stage)
    _cover(props)
    # The film rig has its native shadow flags off. Keep only silhouettes
    # for the sunny return; never use ID overlays, dust or helper meshes.
    if props:
        for path in ["Scrap_Litter","D02_LitterBackReceiver"]:
            var group:=props.get_node_or_null(path)
            if not group:continue
            for p:MeshInstance3D in group.find_children("*","MeshInstance3D",true,false):
                if p.mesh and p.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
                    _sun_casters.append(p)
    for actor:Node3D in [cast.rig,cast.salvage]:
        for mesh:MeshInstance3D in actor.find_children("*","MeshInstance3D",true,false):
            if not mesh.is_visible_in_tree() or mesh.mesh==null:continue
            if actor==cast.rig and mesh.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF and not str(actor.get_path_to(mesh)).contains("ViewEdges"):
                _sun_casters.append(mesh)
            var override_only:=mesh.material_override!=null
            for face in (1 if override_only else mesh.mesh.get_surface_count()):
                var before:=mesh.get_active_material(face) as ShaderMaterial
                if before==null:continue
                var local:=_variant(before,mesh if actor==cast.salvage else null)
                if local==null:continue
                var former:Material=mesh.material_override if override_only else mesh.get_surface_override_material(face)
                if override_only:mesh.material_override=local
                else:mesh.set_surface_override_material(face,local)
                _slots.append([mesh,-1 if override_only else face,former,local])
    # R04 carries the colour of repeated plates in separate batches. Keep
    # the same camera-only grade; original pieces still supply the ID pass.
    for batch:MultiMeshInstance3D in cast.salvage.find_children("*","MultiMeshInstance3D",true,false):
        if not batch.is_visible_in_tree() or not batch.get_meta("opening_rolling_colour",false):continue
        var before:=batch.material_override as ShaderMaterial
        if not before:continue
        var local:=_variant(before,null,batch)
        if not local:continue
        batch.material_override=local
        _slots.append([batch,-1,before,local])
    set_process(true)
    sync_ink()

func sample(t:float,after:bool)->float:
    var next:=S.edge(t,89.,89.63) if after else 1.-S.edge(t,86.96,88.95)
    if not _active:return next
    # Both sides of the encounter share a timestamp. Weather and material
    # state must reset even when a backwards seek keeps the same ink mix.
    var sunny:=1. if after else 0.
    if not is_equal_approx(_sun,sunny):
        _sun=sunny
        for bank:Dictionary in [_materials,_native_materials]:
            for local:ShaderMaterial in bank.values():local.set_shader_parameter("opening_sun",_sun)
        _set_casting(after)
    # Hold one front-side enamel grade across the deck insert and its
    # binding detail. Switch at the hard cuts, never dim a live shot.
    var relief:=.28 if after and t>=94.44 and t<94.848 else 0.
    if not is_equal_approx(_crate_relief,relief):
        _crate_relief=relief
        for local:ShaderMaterial in _crate_enamel:
            local.set_shader_parameter("opening_white_relief",_crate_relief)
    if not is_equal_approx(next,_mix):
        _mix=next
        for bank:Dictionary in [_materials,_native_materials,_world_materials]:
            for local:ShaderMaterial in bank.values():local.set_shader_parameter("opening_light_mix",_mix)
        _write_ink()
    return next

func _set_casting(enabled:bool)->void:
    for caster:GeometryInstance3D in _sun_casters:
        if is_instance_valid(caster):
            caster.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON if enabled else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _write_ink()->void:
    if not _ink or _mix<0.:return
    for param in INK:
        var old:=float(_saved_ink[param])
        var usual:=old if old>=0. else float(_ink.get_shader_parameter("main_outside_px"))
        var value:=lerpf(usual,float(INK[param]),_mix) if _mix>.0001 else old
        _ink.set_shader_parameter(param,value)

func _restore_ink()->void:
    if is_instance_valid(_ink):
        for param in _saved_ink:_ink.set_shader_parameter(param,_saved_ink[param])
    _saved_ink.clear()
    _ink=null

func sync_ink()->void:
    if not _active or not is_instance_valid(_camera) or not _camera.is_inside_tree():return
    var quad:=_camera.get_node_or_null("SeraVisibleInkBeforeVFX") as MeshInstance3D
    var active:=quad.material_override as ShaderMaterial if quad and _camera.current else null
    if _ink==active:return
    _restore_ink()
    if active==null:return
    for prop in INK:
        var width:Variant=active.get_shader_parameter(prop)
        if width==null:_saved_ink.clear();return
        _saved_ink[prop]=width
    _ink=active
    _write_ink()

func _process(_delta:float)->void:
    sync_ink()

func metrics()->Dictionary:
    var info:={"slots":_slots.size(),"materials":_materials.size(),"mix":_mix,"flat_slots":_flat_slots,"world_slots":_world_slots}
    if is_instance_valid(_ink):
        for param in INK:info[param]=_ink.get_shader_parameter(param)
    return info

func leave()->void:
    if not _active:return
    _active=false
    _set_casting(false)
    _sun_casters.clear()
    set_process(false)
    _restore_ink()
    for slot in _slots:
        var mesh:=slot[0] as GeometryInstance3D
        if not is_instance_valid(mesh):continue
        if slot[1]<0:
            if mesh.material_override==slot[3]:mesh.material_override=slot[2]
        elif mesh is MeshInstance3D and mesh.get_surface_override_material(slot[1])==slot[3]:
            mesh.set_surface_override_material(slot[1],slot[2])
    _slots.clear()
    _materials.clear()
    _native_materials.clear()
    _crate_enamel.clear()
    _world_materials.clear()
    _camera=null

func _exit_tree()->void:
    leave()
    _shaders.clear()
