extends RefCounted
## Opening-only patina on existing opaque landscape batches. Never on a
## cast rig, machine, held prop, shared material or legacy alpha pass.
const METAL := preload("res://opening/environment/exposed_metal.gdshader")
enum Surface { POD = 1, DOOR = 2, ROOF = 3, POST = 4, SCRAP = 5, HEAP_SHEET = 6 }

var _material_cache: Dictionary = {}
var _sectors: Array[ShaderMaterial] = []
var _wet: float = -1.
var _light: float = -1.
var _sun: float = -1.

func setup(art: Node, stage: Node3D) -> void:
    var roof := art.get("canopy") as Node3D
    if is_instance_valid(roof):
        for root: Node3D in roof.get_children():
            if root.name.begins_with("Roof_"):
                var roof_index := str(root.name).trim_prefix("Roof_").to_int()
                # One metre map per original sheet, not one per torn strip.
                _coat(root, Surface.ROOF, .94, 1.73+1.37*roof_index)
            elif root.name.begins_with("Stanchion_") or root.name.begins_with("Gusset_"):
                var leg := str(root.name).split("_")
                _coat(root, Surface.POST, 1., 6.43+1.33*int(leg[1]))
            elif root.name.begins_with("Sheared_"):
                _coat(root, Surface.ROOF, .9, 4.73+.09*str(root.name).trim_prefix("Sheared_").to_int())
    _coat(art.get("refuge") as Node3D, Surface.POD, 1.1, 2.17)
    var stage_props := art.get("pieces") as Node3D
    if is_instance_valid(stage_props):
        _coat(stage_props.get_node_or_null("FreightDoorSlide") as Node3D, Surface.DOOR, 1.22, 5.37)
    for prop in ["verge","slate","wreck","shard","scan_bin","roof_seat","roof_left_stock","roof_right_stock"]:
        _coat(art.get(prop) as Node3D, Surface.SCRAP, .89, 2.41+float(posmod(str(prop).hash(),43))*.071)
    _coat_heap(art.get("waste_bank") as Node3D)
    var yard := stage.get_node_or_null("Extractors")
    if is_instance_valid(yard):
        for piece in yard.get_children():
            if not piece is MeshInstance3D or piece.name==&"Apron":continue
            var mat := piece.material_override as ShaderMaterial
            if is_instance_valid(mat) and mat.shader.code.contains("uniform float yard_metal_wet") and not _sectors.has(mat):
                _sectors.append(mat)

func _coat_heap(heap: Node3D) -> void:
    if not is_instance_valid(heap):return
    # 03EA is built separately from the verge. Follow the actual two
    # sliding overburden pivots; leave picked tools/materials untouched.
    for root: Node3D in heap.get_children():
        var label := str(root.name)
        if label.begins_with("HeapOverburden_"):
            _coat(root, Surface.HEAP_SHEET, 1.23, 8.17+1.72*label.get_slice("_",1).to_int(),true)
        elif label in ["Collapsed_Junk_Bank","DiscardedCastings","Bent_scrap"]:
            _coat(root, Surface.SCRAP, 1.12, 3.18 + .14*float(posmod(label.hash(),17)),true)
        elif root is MeshInstance3D:
            var piece := root as MeshInstance3D
            # Exclude tiny loose tape/wire details; these are the fixed
            # piled bars and plates placed directly under the same heap.
            if (piece.mesh.get_aabb().size*piece.scale).length()>.119:
                _apply(piece,Surface.SCRAP,.95,4.51,heap.global_transform.affine_inverse()*piece.global_transform)


func _coat(root: Node3D, family: int, amount: float, seed: float, exact_opaque_root := false) -> void:
    if not is_instance_valid(root):return
    for piece: MeshInstance3D in root.find_children("*","MeshInstance3D",true,false):
        if not piece.mesh:continue
        if not exact_opaque_root and not piece.get_meta("sera_outline_occluder_only",false):
            continue
        _apply(piece,family,amount,seed,root.global_transform.affine_inverse()*piece.global_transform)


func _apply(piece: MeshInstance3D, family: int, amount: float, seed: float, map: Transform3D) -> void:
    var native := piece.material_override as ShaderMaterial
    if not is_instance_valid(native) or native.next_pass != null:
        return
    # These practicals are originally opaque solid colour. Never replace
    # the actor materials, imported surfaces, emitters or alpha passes.
    var tint: Variant = native.get_shader_parameter("source_tint")
    if not tint is Color or tint.a < .999 or bool(native.get_shader_parameter("has_emission")):
        return
    var key := [family, native, map, seed]
    var paint := _material_cache.get(key) as ShaderMaterial
    if not is_instance_valid(paint):
        paint = ShaderMaterial.new()
        paint.shader=METAL
        paint.set_shader_parameter("surface_paint",tint)
        paint.set_shader_parameter("surface_roughness",native.get_shader_parameter("source_roughness"))
        paint.set_shader_parameter("surface_metallic",native.get_shader_parameter("source_metallic"))
        paint.set_shader_parameter("surface_specular",native.get_shader_parameter("source_specular"))
        paint.set_shader_parameter("paint_from_vertices",native.get_shader_parameter("vertex_color"))
        paint.set_shader_parameter("structure",family)
        paint.set_shader_parameter("stencil",amount)
        paint.set_shader_parameter("seed",seed)
        paint.set_shader_parameter("paint_space",map)
        _material_cache[key]=paint
    piece.material_override=paint


func state(clearance: float, detail: float, after: bool) -> void:
    # Pigment masks do not depend on weather. Only the water film recedes.
    var next_wet := lerpf(1.,.21,clearance)
    var next_light := clampf(detail,0.,1.)
    var next_sun := 1. if after else 0.
    var update_wet := not is_equal_approx(next_wet,_wet)
    var update_light := not is_equal_approx(next_light,_light)
    var update_sun := not is_equal_approx(next_sun,_sun)
    if not update_wet and not update_light and not update_sun:return
    for mat: ShaderMaterial in _material_cache.values():
        if update_wet:mat.set_shader_parameter("rain_wet",next_wet)
        if update_light:mat.set_shader_parameter("opening_light_mix",next_light)
        if update_sun:mat.set_shader_parameter("opening_sun",next_sun)
    if update_wet:
        for mat in _sectors:mat.set_shader_parameter("yard_metal_wet",next_wet)
    _wet=next_wet
    _light=next_light
    _sun=next_sun
