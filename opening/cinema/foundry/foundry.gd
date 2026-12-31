## One immutable, locally authored film kit. Reuse the original scene pivots.
extends RefCounted
const KIT:MeshLibrary=preload("res://opening/cinema/foundry/Foundry.res")
const Catalog:=preload("res://scripts/sera_prototype_catalog.gd")
## High-model mode: finer pieces of the same names; the rest stay as they are.
const FINE:="res://opening/cinema/foundry/FoundryHigh.res"
static func piece(name:String)->Mesh:
    if Catalog.high_models_only and ResourceLoader.exists(FINE):
        var fine:=load(FINE) as MeshLibrary
        var at:=fine.find_item_by_name(name)
        if at>=0:return fine.get_item_mesh(at)
    return KIT.get_item_mesh(KIT.find_item_by_name(name))
static func mask(pad:bool=false)->Texture2D:
    return KIT.get_meta("Aggregate" if pad else "Rolled") as Texture2D
static func add_detail(parent:Node3D,name:String,offset:Vector3=Vector3.ZERO)->void:
    if not is_instance_valid(parent) or parent.has_node("Fabrication_"+name):return
    var batch:=MeshInstance3D.new()
    batch.name="Fabrication_"+name
    batch.mesh=piece(name)
    batch.position=offset
    var m:=StandardMaterial3D.new()
    m.vertex_color_use_as_albedo=true
    m.vertex_color_is_srgb=true
    m.metallic=.39
    m.roughness=.64
    batch.material_override=m
    batch.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    batch.set_meta("FX_NO_OUTLINE",true)
    batch.set_meta("sera_outline_occluder_only",true)
    batch.set_meta("sera_cinema_rigid_id",true)
    parent.add_child(batch)
static func dress(art,stage:Node3D)->void:
    var ext:=stage.get_node_or_null("Heaps")
    if ext:
        for key in ["North","East","South","West","Skyline","ApronEdge"]:
            var bank:=ext.get_node_or_null(key) as MeshInstance3D
            if not bank:continue
            add_detail(bank,key)
    # Hatches and gratings let into the slabs belong to the loading yard only.
    add_detail(stage.get_node_or_null("Extractors"),"Apron")
    for key in {"spindle":"Bench","bent":"Race","roof_left_stock":"Coil","roof_right_stock":"Switchboard","rail":"RescueBeam","refuge":"Pod"}:
        var part:=art.get(key) as Node3D
        if part:add_detail(part,{"spindle":"Bench","bent":"Race","roof_left_stock":"Coil","roof_right_stock":"Switchboard","rail":"RescueBeam","refuge":"Pod"}[key])
    for key in {"FreightDoorSlide":"Shutter","RigidUpright":"Spine","RigidDeck":"Deck"}:
        var pivot:=art.pieces.find_child(key,true,false) as Node3D
        if pivot:add_detail(pivot,{"FreightDoorSlide":"Shutter","RigidUpright":"Spine","RigidDeck":"Deck"}[key])
