## Camera-local look for the opening only. The existing full-body shaders
## are unshaded. Preserve their real gameplay cel bands on private material
## copies. An optical exposure after them only matches the lit sets.
## No global rendering override, screen texture, second character pass or HUD grade.
extends Node
const S = preload("res://opening/cinema/score.gd")
const Rescue = preload("res://opening/cinema/rescue.gd")
const Patina=preload("res://opening/cinema/yard_skin.gd")
const Mill=preload("res://opening/cinema/foundry/foundry.gd")
const NativeCel=preload("res://opening/cinema/film_cel.gdshader")
const CRATE_DIRT_PATH:="res://opening/cinema/assets/crate_r3_dirt_mask.png"
const CRATE_DIRT_RAW:="res://assets/opening/crate_r3_dirt_mask.bin"
## The finer body of the high-model mode has its own unwrap, hence its own soil.
const CRATE_DIRT_HIGH:="res://assets/opening/crate_hi_dirt_mask.bin"
const CRATE_PAINT_NODES:=[&"CRATE_Shell",&"FilmBodyRootTorn",&"FilmBodyLampsTorn",&"FilmShoeR00Torn"]
const CRATE_PAINTS:=["CRATE_Enamel","CRATE_Lamp"]
# Modular D02 armor is encoded as role-6 equipment in the shared ID pass.
# Match it to the film's outer character stroke, preserving all inner seams.
const INK := {"actor_outside_override_px":1.75, "crate_outside_px":1.75, "part_outside_px":1.75}
const OUTPUT := "ALBEDO = clamp(shaded, vec3(0.0), vec3(1.0));"
const DECL := """
uniform float opening_light_mix : hint_range(0.0,1.0) = 0.0;
uniform float opening_sun : hint_range(0.0,1.0) = 0.0;
uniform bool opening_iron = false;
uniform vec3 opening_scene_tone = vec3(1.0);
"""
const GRADE := """
    // Game full-body shading already called sera_armor_cel/sera_world_cel.
    // Do not quantize it a second time on a competing world-space axis.
    if (kind != 2 && material_hint != 3 && !lens_emissive) {
        float rain = opening_light_mix * (1.0 - opening_sun);
        vec3 exposure = mix(vec3(1.0), vec3(0.86,0.92,0.995), rain);
        exposure *= mix(vec3(1.0), vec3(1.105,1.055,0.995), opening_sun);
        if (opening_iron) {
            // Retain the sunny return's continuous high-house silhouette.
            // This is a soft exposure field, not another cel-band function.
            float h = (INV_VIEW_MATRIX * vec4(VERTEX,1.0)).y;
            float shade = smoothstep(0.24,4.16,h);
            vec3 steel = mix(vec3(1.05,1.015,0.985),vec3(0.43,0.492,0.56),shade);
            exposure *= mix(vec3(1.0),steel,opening_sun);
        }
        shaded *= exposure * opening_scene_tone;
    }
"""
## Close-ups turn the armour's cut lines away from the key light, where one wall
## of a painted-in groove flashed as a white stick. In the film a groove keeps
## its dark floor but not its tilted walls. Plates without grooves are untouched.
const GROOVE := "flat_normal = groove.xyz;"
var _shaders:Dictionary={}
var _materials:Dictionary={}
var _native_textures:Dictionary={}
var _native_shaders:Dictionary={}
var _native_materials:Dictionary={}
var _opaque_fx:Dictionary={}
var _scene_tone:=Vector3.ONE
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
var _crate_high:=false
var _crate_indicator_power:float=1.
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
        if iron and code.contains("varying flat vec4 panel_lower;"):
            # Each face keeps its own paint loss, dirt box and rubber masking.
            declarations=declarations.replace("uniform vec3 yard_low;","").replace("uniform vec3 yard_high;","")
            declarations=declarations.replace("yard_low","panel_lower.xyz").replace("yard_high","panel_upper.xyz")
            declarations=declarations.replace("yard_body.x*mineral","yard_body.x*panel_tint.w*mineral")
        local.code=code.replace("void fragment() {",declarations+"void fragment() {").replace(OUTPUT,(Patina.BODY if iron else "")+GRADE+OUTPUT).replace(GROOVE,"")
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
    copy.set_shader_parameter("opening_scene_tone",_scene_tone)
    _materials[coat_key]=copy
    return copy

func _crate_dirt_texture()->Texture2D:
    if _native_textures.has("crate_dirt"):return _native_textures["crate_dirt"]
    # A project that has been freshly synced can contain the source PNG and
    # a stale/absent editor import. Prefer the packed/standard imported
    # texture, but do not report an error or skip the real map in that case.
    var texture:Texture2D
    var fresh:=not _crate_high
    var metadata:=CRATE_DIRT_PATH+".import"
    if fresh and FileAccess.file_exists(metadata):
        var rec:=ConfigFile.new()
        if rec.load(metadata)==OK:
            var imported:=str(rec.get_value("remap","path",""))
            fresh=not imported.begins_with("res://.godot/imported/") or FileAccess.file_exists(imported)
    if fresh and ResourceLoader.exists(CRATE_DIRT_PATH,"Texture2D"):
        texture=load(CRATE_DIRT_PATH) as Texture2D
    if texture==null:
        var raw:=CRATE_DIRT_HIGH if _crate_high else CRATE_DIRT_RAW if FileAccess.file_exists(CRATE_DIRT_RAW) else CRATE_DIRT_PATH
        var image:=Image.new()
        if FileAccess.file_exists(raw) and image.load_png_from_buffer(FileAccess.get_file_as_bytes(raw))==OK:
            image.generate_mipmaps()
            texture=ImageTexture.create_from_image(image)
    _native_textures["crate_dirt"]=texture
    return texture

func _native(original:StandardMaterial3D,flat_faces:bool,machine:bool,crate_dirt:bool=false,worn:bool=false)->ShaderMaterial:
    if original.transparency!=BaseMaterial3D.TRANSPARENCY_DISABLED or original.albedo_color.a<.999:
        return null
    if original.no_depth_test or original.normal_enabled or original.refraction_enabled or original.billboard_mode!=BaseMaterial3D.BILLBOARD_DISABLED:
        return null
    var key:Vector3i=Vector3i(original.get_instance_id(),int(flat_faces)+2*int(crate_dirt)+4*int(worn),int(machine))
    if _native_materials.has(key):return _native_materials[key]
    if not _native_textures.has("white"):
        var white:=Image.create(1,1,false,Image.FORMAT_RGB8)
        white.fill(Color.WHITE)
        _native_textures["white"]=ImageTexture.create_from_image(white)
        var black:=Image.create(1,1,false,Image.FORMAT_RGB8)
        black.fill(Color.BLACK)
        _native_textures["black"]=ImageTexture.create_from_image(black)
    var preserve_unlit:=original.shading_mode==BaseMaterial3D.SHADING_MODE_UNSHADED
    var style:=Vector3i(original.cull_mode,int(original.texture_repeat),int(preserve_unlit))
    if not _native_shaders.has(style):
        var cull:Array[String]=["cull_back","cull_front","cull_disabled"]
        var sh:=Shader.new()
        sh.code=NativeCel.code.replace("cull_back",cull[style.x]).replace("repeat_enable","repeat_enable" if style.y else "repeat_disable")
        if preserve_unlit:sh.code=sh.code.replace("diffuse_burley, specular_schlick_ggx,","unshaded,")
        _native_shaders[style]=sh
    var out:=ShaderMaterial.new()
    out.shader=_native_shaders[style]
    if worn:
        out.set_shader_parameter("mill_patina",Mill.mask())
        out.set_shader_parameter("mill_detail",true)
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
    if crate_dirt:
        var dirt:=_crate_dirt_texture()
        if dirt:
            out.set_shader_parameter("crate_dirt_mask",dirt)
            out.set_shader_parameter("opening_crate_dirt",true)
    if original.emission_enabled:
        var add:bool=original.emission_operator==BaseMaterial3D.EMISSION_OP_ADD
        out.set_shader_parameter("emission_add",add)
        out.set_shader_parameter("source_emission",Vector3(original.emission.r,original.emission.g,original.emission.b))
        out.set_shader_parameter("source_emission_energy",original.emission_energy_multiplier)
        out.set_shader_parameter("source_emission_tex",original.emission_texture if original.emission_texture else _native_textures["black" if add else "white"])
    _native_materials[key]=out
    return out

func _remember_opaque_fx()->void:
    _opaque_fx.clear()
    # Several sparks are box meshes with opaque materials. Their light,
    # masks, and shared materials are effects, not solid painted metal.
    var art:=get_parent()
    for key in ["sparks","spatters","flares","bad_air","haze","live_diode"]:
        for fx:Node3D in art.get(key):
            if is_instance_valid(fx):_opaque_fx[fx.get_instance_id()]=true
    for key in ["sorter_strip","sweep","strip","arc_pin","flash_mark"]:
        var fx:=art.get(key) as Node3D
        if is_instance_valid(fx):_opaque_fx[fx.get_instance_id()]=true

func set_scene_tone(tone:Vector3)->void:
    if _scene_tone.is_equal_approx(tone):return
    _scene_tone=tone
    for mat:ShaderMaterial in _materials.values():
        mat.set_shader_parameter("opening_scene_tone",tone)

func _cover(root:Node3D,flat_faces:bool=false,machine:bool=false,practical:bool=false)->void:
    if not is_instance_valid(root):return
    for p:GeometryInstance3D in root.find_children("*","GeometryInstance3D",true,false):
        if not (p is MeshInstance3D or p is MultiMeshInstance3D):continue
        if _opaque_fx.has(p.get_instance_id()) or p.name.begins_with("R313_Spark_") or p.name==&"LightBar" or str(p.name).ends_with("_Amber_Core"):continue
        if p is MeshInstance3D and (not p.mesh or p.mesh is QuadMesh or p.mesh is ImmediateMesh):continue
        var overridden:bool=p.material_override!=null or p is MultiMeshInstance3D
        for i:int in (1 if overridden else p.mesh.get_surface_count()):
            var material:Material=p.material_override if overridden else p.get_active_material(i)
            var replacement:ShaderMaterial
            if material is StandardMaterial3D:
                var crate_dirt:bool=flat_faces and p.name in CRATE_PAINT_NODES and material.resource_name in CRATE_PAINTS
                var worn:=practical or p.name.begins_with("Fabrication_") or p.get_parent().name==&"FilmSalvagedGirder"
                replacement=_native(material,flat_faces,machine,crate_dirt,worn and not material.emission_enabled)
            if not replacement:continue
            var prior:Material=p.material_override if overridden else p.get_surface_override_material(i)
            if overridden:p.material_override=replacement
            else:p.set_surface_override_material(i,replacement)
            _slots.append([p,-1 if overridden else i,prior,replacement])
            if flat_faces:
                _flat_slots+=1
                if material is StandardMaterial3D and p.name in CRATE_PAINT_NODES and replacement not in _crate_enamel:
                    _crate_enamel.append(replacement)
            else:_world_slots+=1

func enter(cast,film_camera:Camera3D,stage:Node3D=null,props:Node3D=null)->void:
    if _active:return
    _camera=film_camera
    _active=true
    _mix=-1.
    _sun=-1.
    _crate_relief=-1.
    _crate_indicator_power=1.
    _flat_slots=0
    _world_slots=0
    _crate_high=cast.partner.get_meta("sera_crate_model_version","")=="HI"
    _remember_opaque_fx()
    _cover(cast.rig)
    _cover(cast.partner,true)
    _cover(cast.salvage,false,true)
    _cover(stage)
    _cover(props,false,false,true)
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
            if mesh.layers==0 or not mesh.is_visible_in_tree() or mesh.mesh==null:continue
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
    # The shell atlas carries the two cyan status lamps; share the shutdown cue.
    var indicator:=Rescue.shutdown_level(S.remap(t,true))
    if not is_equal_approx(_crate_indicator_power,indicator):
        _crate_indicator_power=indicator
        for local:ShaderMaterial in _crate_enamel:
            local.set_shader_parameter("opening_crate_indicator_power",indicator)
    if not is_equal_approx(next,_mix):
        _mix=next
        for bank:Dictionary in [_materials,_native_materials]:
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
    _opaque_fx.clear()
    _scene_tone=Vector3.ONE
    _camera=null

func _exit_tree()->void:
    leave()
    _shaders.clear()
