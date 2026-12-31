extends RefCounted
## Existing rigid thumb shells, posed on the physical hinge. Never alters an
## equipment base Mesh resource, sources, weapon mounts, skeleton or timing.
const Data=preload("res://scripts/sera_hand_thumb_profiles.gd")
const PalmFit=preload("res://scripts/sera_palm_grip_pose.gd")
const ModularArmor=preload("res://scripts/sera_modular_armor.gd")
const HandRules=preload("res://scripts/sera_hand_equipment_rules.gd")
const STEPS:=8
var _parts:Dictionary={}
var _sources:Dictionary={}
var _shapes:Dictionary={}
static var _coordinates:Dictionary={}
static var _variants:Dictionary={}

func update(rig:Node3D,set_id:String,pieces:Array,weapon_r:String,weapon_l:String,drawn:bool,empty_hands:bool=false)->void:
    # The opening owns a distinct hand and hands over its own fitted sword.
    if rig.get_script().resource_path!="res://scripts/sera_rig.gd" or bool(rig.get_meta("sera_screening_only",false)):
        return
    if set_id not in ["D02","WHT","ARIA","S04"] or ModularArmor.is_high(set_id):
        return
    if not _parts.has(set_id):
        var hands:Dictionary={}
        for m:MeshInstance3D in pieces:
            var label:=String(m.name)
            if "Porcelain" in label or m.mesh==null:continue
            for side in ["R","L"]:
                if not label.contains("__Hand_"+side+"__"):continue
                var key:String=set_id+side
                var data:Dictionary=Data.PROFILES.get(key,{})
                if data.is_empty():continue
                var found:=_identify(key,m.mesh,data)
                if found.is_empty():continue
                hands[side]=m
                _sources[key]=m.mesh
                _shapes[key]=found
        _parts[set_id]=hands
    for side in _parts[set_id]:
        var node:MeshInstance3D=_parts[set_id][side]
        if not is_instance_valid(node):continue
        var play_key:String=set_id+side
        var role:=["open",STEPS] if empty_hands else _role(rig,side,weapon_r,weapon_l,drawn)
        var profile:Dictionary=Data.PROFILES[play_key]
        var base:Mesh=_sources[play_key]
        var select:=base
        var sides:Dictionary=profile.poses
        var motion:String=role[0]
        var step:int=role[1]
        if step>0 and sides.has(motion):
            var variant_key:="%d/%s/%s/%d"%[base.get_instance_id(),play_key,motion,step]
            if not _variants.has(variant_key):
                var fit:=PalmFit.prepare(play_key,motion,base)
                var amount:=float(step)/STEPS
                var angles:Vector4=fit.get("thumb",sides[motion])
                var built:=_pose(base,_shapes[play_key],profile.pins,
                    angles*amount,-1. if side=="L" else 1.,fit,amount)
                _variants[variant_key]=built
            select=_variants[variant_key]
        if node.mesh!=select:node.mesh=select

func _role(rig:Node3D,side:String,r:String,l:String,drawn:bool)->Array:
    if HandRules.is_katana(r):
        if side=="R" and not drawn:
            var clip:=String(rig.get("current_clip"))
            if clip=="Melee_katana":
                return ["open",roundi(STEPS*(1.-smoothstep(0.,.07,float(rig.get("clip_time")))))]
            if clip=="Wait_motion" or clip.begins_with("NEXUS"):return ["open",STEPS]
        return ["",0] # Drawn katana / sheath: keep source until grip clearance is established.
    if HandRules.swings_greatsword(r):
        return ["",0] # WR05's authored mount and offhand release stay intact.
    if HandRules.ARM_COMBOS.has(r):
        return ["",0] # 腕の武器で戦う時は、手に何も握らない
    if side=="L":return ["shield_amb" if l=="AMB" else "shield",STEPS]
    if r in ModularArmor.AMBER_SOCKET:return ["amber",STEPS]
    if r=="A" or r=="B":return ["ar",STEPS]
    return ["",0]

static func _identify(key:String,mesh:Mesh,data:Dictionary)->Array:
    if mesh.get_surface_count()!=1 or mesh.get_blend_shape_count()!=0:return []
    var dat:Array=mesh.surface_get_arrays(0)
    var xyz:PackedVector3Array=dat[Mesh.ARRAY_VERTEX]
    if xyz.size() not in data.vertices:return []
    if not _coordinates.has(key):
        var path:Dictionary={}
        var points:Array=data.points
        for i in range(0,points.size(),4):
            path[Vector3i(points[i],points[i+1],points[i+2])]=points[i+3]
        _coordinates[key]=path
    var groups:Array=[]
    var coords:Dictionary=_coordinates[key]
    var units:=20000./ModularArmor.BodyShape.mesh_hand(mesh)
    for i in data.pins.size():groups.append(PackedInt32Array())
    for j in xyz.size():
        var at:=Vector3i((xyz[j]*units).round())
        var k:int=coords.get(at,-1)
        if k>=0:groups[k].append(j)
    var widths:Array=[]
    for region:PackedInt32Array in groups:widths.append(region.size())
    return groups if widths in data.groups else []

static func _around(v:Vector3,theta:float,pin:Vector3)->Transform3D:
    var rot:=Basis(v,deg_to_rad(theta))
    return Transform3D(rot,pin-rot*pin)

static func _pose(base:Mesh,parts:Array,pins:Array,angles:Vector4,mirror:float,
        fit:Dictionary={},weight:float=1.)->Mesh:
    var dat:Array=base.surface_get_arrays(0)
    var xyz:PackedVector3Array=dat[Mesh.ARRAY_VERTEX]
    var normals:PackedVector3Array=dat[Mesh.ARRAY_NORMAL]
    var tangents:PackedFloat32Array=dat[Mesh.ARRAY_TANGENT] if dat[Mesh.ARRAY_TANGENT]!=null else PackedFloat32Array()
    # Pins and palm fits are measured on the original hand size.
    var size:=ModularArmor.BodyShape.mesh_hand(base)
    if size!=1.:
        for j in xyz.size():xyz[j]/=size
    # Set the palm aperture and carry every connected finger base before
    # rotating the thumb on the displaced mechanical hinge.
    var move:=PalmFit.apply(xyz,normals,tangents,fit,pins[0],weight) if not fit.is_empty() else Vector3.ZERO
    var hinge:=_around(Vector3.BACK,angles.y*mirror,pins[0]+move)*_around(Vector3.RIGHT,angles.x,pins[0]+move)
    for i in parts.size():
        if i==1:hinge=hinge*_around(Vector3.BACK,angles.z*mirror,pins[i]+move)
        if i==2:hinge=hinge*_around(Vector3.BACK,angles.w*mirror,pins[i]+move)
        for j:int in parts[i]:
            xyz[j]=hinge*xyz[j]
            if normals.size()==xyz.size():normals[j]=(hinge.basis*normals[j]).normalized()
            if tangents.size()==4*xyz.size():
                var v:=hinge.basis*Vector3(tangents[4*j],tangents[4*j+1],tangents[4*j+2])
                tangents[4*j]=v.x
                tangents[4*j+1]=v.y
                tangents[4*j+2]=v.z
    if size!=1.:
        for j in xyz.size():xyz[j]*=size
    dat[Mesh.ARRAY_VERTEX]=xyz
    if normals.size()==xyz.size():dat[Mesh.ARRAY_NORMAL]=normals
    if tangents.size()==4*xyz.size():dat[Mesh.ARRAY_TANGENT]=tangents
    var output:=ArrayMesh.new()
    output.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,dat)
    output.surface_set_material(0,base.surface_get_material(0))
    return output
