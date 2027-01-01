extends Node
## Reuses the exact shared shader and BASE width table, scoped to the static facility geometry.
const CanvasInk = preload("res://scrap_yard/shaders/sera_scene_visible_ink_canvas.gdshader")
const IdMat = preload("res://scrap_yard/world/scrap_facility_id.gdshader")
const OutlineStandard = preload("res://scrap_yard/scripts/sera_outline_standard.gd")
const Cel = preload("res://scrap_yard/shaders/sera_environment_native_cel.gdshader")
var id_viewport:SubViewport
var _mask_cam:Camera3D
var _src_camera:Camera3D
var _src_geometry:Node3D
var _material:ShaderMaterial
var _white:ImageTexture
var _id_geom:Node3D
var _layer:CanvasLayer
var _pairs:Dictionary={}
var _facility_index:Dictionary={}
var _processed:int=0
var _source_triangles:int=0

func install(src_camera:Camera3D, original_glb:Node3D)->void:
    _src_camera=src_camera;_src_geometry=original_glb
    var px:=Image.create(1,1,false,Image.FORMAT_RGBA8);px.fill(Color.WHITE);_white=ImageTexture.create_from_image(px)
    id_viewport=SubViewport.new()
    id_viewport.name="FacilityVisibleID"
    id_viewport.world_3d=World3D.new()
    id_viewport.render_target_update_mode=SubViewport.UPDATE_DISABLED
    id_viewport.transparent_bg=false
    add_child(id_viewport)
    var world_env:=WorldEnvironment.new()
    var env:=Environment.new();env.background_mode=Environment.BG_COLOR;env.background_color=Color.BLACK
    world_env.environment=env;id_viewport.add_child(world_env)
    _mask_cam=Camera3D.new()
    id_viewport.add_child(_mask_cam);_mask_cam.current=true
    _id_geom=Node3D.new();id_viewport.add_child(_id_geom)
    var cel_cache:Dictionary={}
    var physical_assemblies:Dictionary={}
    var facilities:Array[Node]=[]
    for n in original_glb.find_children("*","MeshInstance3D",true,false):
        var source:=n as MeshInstance3D
        if source.mesh==null or not source.is_visible_in_tree():continue
        var label:=str(source.name).to_lower()
        # These imported meshes are material batches, not physical parts.
        # Reserve BASE's contact stroke for genuine adjoining assemblies.
        var key_assembly:=str(source.get_parent().get_path())
        if label.contains("tarp") or label.contains("hem web"):key_assembly+=":roof_cloth"
        var is_lamp:=label.contains("warm diffuser") or label.contains("signal lens")
        if is_lamp:key_assembly+=":emitter"
        if not physical_assemblies.has(key_assembly):physical_assemblies[key_assembly]=physical_assemblies.size()+2
        var id:int=physical_assemblies[key_assembly]
        var role:=.875 if is_lamp else .25
        var mask:=MeshInstance3D.new()
        mask.mesh=source.mesh
        _id_geom.add_child(mask)
        mask.global_transform=source.global_transform
        _pairs[source]=mask
        # 整備棟、作業台、倉庫を別々に囲む。4棟目以降も3枠目に含める。
        var facility:Node=source
        while facility.get_parent()!=original_glb:
            facility=facility.get_parent()
        if not facilities.has(facility):facilities.append(facility)
        if not source.has_meta("yard_no_contour"):
            _facility_index[mask]=mini(2,facilities.find(facility))
        mask.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        var mat:=ShaderMaterial.new()
        mat.shader=IdMat
        mat.set_shader_parameter("encoded_id",Vector3(float(id&63)/63.0,role,float((id>>6)&63)/63.0))
        # Salvage leaning on a wall covers the building's line but has none itself.
        if source.has_meta("yard_no_contour"):mat.set_shader_parameter("encoded_id",Vector3.ZERO)
        mask.material_override=mat
        for s in source.mesh.get_surface_count():
            var catalog:=source.get_active_material(s) as StandardMaterial3D
            if catalog!=null and not catalog.emission_enabled and catalog.transparency==BaseMaterial3D.TRANSPARENCY_DISABLED:
                var key:=catalog.get_instance_id()
                if not cel_cache.has(key):cel_cache[key]=_native_cel(catalog)
                source.set_surface_override_material(s,cel_cache[key])
            # 面数を数えるためだけに、全頂点・法線・UVを読み戻さない。
            var mesh:=source.mesh as ArrayMesh
            if mesh!=null:
                var count:=mesh.surface_get_array_index_len(s)
                _source_triangles+=int(float(count if count>0 else mesh.surface_get_array_len(s))/3.0)
            else:
                var arr:=source.mesh.surface_get_arrays(s)
                _source_triangles+=int(float(arr[Mesh.ARRAY_INDEX].size() if arr[Mesh.ARRAY_INDEX]!=null and not arr[Mesh.ARRAY_INDEX].is_empty() else arr[Mesh.ARRAY_VERTEX].size())/3.0)
        _processed+=1
    _layer=CanvasLayer.new();_layer.name="ExistingBlackFacilityInk";_layer.layer=1
    add_child(_layer)
    var rect:=ColorRect.new();rect.mouse_filter=Control.MOUSE_FILTER_IGNORE
    _layer.add_child(rect);rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    _material=ShaderMaterial.new();_material.shader=CanvasInk
    rect.material=_material
    OutlineStandard.apply_id_widths(_material)
    _material.set_shader_parameter("mesh_id_texture",id_viewport.get_texture())
    _material.set_shader_parameter("ink_color",Color.BLACK)
    _material.set_shader_parameter("emissive_contact_alpha",0.2)
    _src_camera.get_viewport().size_changed.connect(_reframe)
    _reframe()

func _native_cel(orig:StandardMaterial3D)->ShaderMaterial:
    var mat:=ShaderMaterial.new();mat.shader=Cel
    mat.set_shader_parameter("source_texture",orig.albedo_texture if orig.albedo_texture!=null else _white)
    mat.set_shader_parameter("source_tint",orig.albedo_color)
    mat.set_shader_parameter("source_roughness",orig.roughness)
    mat.set_shader_parameter("source_metallic",orig.metallic)
    mat.set_shader_parameter("source_specular",orig.metallic_specular)
    mat.set_shader_parameter("texture_uv_scale",Vector2(orig.uv1_scale.x,orig.uv1_scale.y))
    mat.set_shader_parameter("texture_uv_offset",Vector2(orig.uv1_offset.x,orig.uv1_offset.y))
    return mat

func _reframe()->void:
    var logical:=_src_camera.get_viewport().get_visible_rect().size
    var display:=Vector2(get_window().size)
    var factor:=minf(display.x/logical.x,display.y/logical.y)
    if factor<=0.:factor=1.
    id_viewport.size=Vector2i((logical*factor).round()).max(Vector2i(64,64))
    _mask_cam.projection=_src_camera.projection
    _mask_cam.keep_aspect=_src_camera.keep_aspect
    _mask_cam.size=_src_camera.size
    _mask_cam.near=_src_camera.near;_mask_cam.far=_src_camera.far
    _mask_cam.global_transform=_src_camera.global_transform
    var min_p:=Vector2(INF,INF);var max_p:=Vector2(-INF,-INF)
    var scale:=Vector2(id_viewport.size)
    var pixels:=logical*factor/scale
    var radius:=ceilf(OutlineStandard.BASE_FACILITY_OUTSIDE_PX/maxf(0.125,minf(pixels.x,pixels.y)))+2.0
    var pad:=Vector2.ONE*radius/scale
    var areas:=PackedVector4Array([Vector4(2,2,-1,-1),Vector4(2,2,-1,-1),Vector4(2,2,-1,-1)])
    for x in _id_geom.get_children():
        var m:=x as MeshInstance3D
        var b:=m.get_aabb()
        var index:int=_facility_index.get(m,-1)
        for i in 8:
            var world:=m.to_global(b.get_endpoint(i))
            var p:=_src_camera.unproject_position(world)/logical
            min_p=min_p.min(p);max_p=max_p.max(p)
            if index>=0:
                # 番号の絵の実寸で囲う。幅の端数や画面の縦横比が異なる時も外周2画素を残す。
                var uv:=_mask_cam.unproject_position(world)/scale
                var a:=areas[index]
                areas[index]=Vector4(minf(a.x,uv.x-pad.x),minf(a.y,uv.y-pad.y),
                    maxf(a.z,uv.x+pad.x),maxf(a.w,uv.y+pad.y))
    if _mask_cam.projection!=Camera3D.PROJECTION_ORTHOGONAL:
        areas[0]=Vector4(0,0,1,1)
    _material.set_shader_parameter("yard_regions",areas)
    _material.set_shader_parameter("ink_screen_bounds",Vector4(min_p.x-.035,min_p.y-.035,max_p.x+.035,max_p.y+.035))
    _material.set_shader_parameter("mesh_id_texel",Vector2.ONE/scale)
    _material.set_shader_parameter("output_px_per_id_pixel",pixels)
    id_viewport.render_target_update_mode=SubViewport.UPDATE_ONCE

func gate_mask_visibility(v:bool)->void:
    _layer.visible=v

func geometry_metrics()->Dictionary:
    return {"meshes":_processed,"triangles":_source_triangles,"reused_BASE_outside_px":OutlineStandard.BASE_FACILITY_OUTSIDE_PX,
        "reused_BASE_contact_px":OutlineStandard.BASE_FACILITY_SEAM_PX,"mask_render_target":str(id_viewport.size),
        "static_mask_update":"once at startup or resize only"}

# Refresh the ID pass only when a model is edited; avoid a stale outline or a per-frame redraw.
func moved() -> void:
    for src:MeshInstance3D in _pairs:
        var target:MeshInstance3D=_pairs[src]
        target.global_transform=src.global_transform
        target.visible=src.is_visible_in_tree()
    _reframe()
