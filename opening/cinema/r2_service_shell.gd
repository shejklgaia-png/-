## Opening-only shell retrofit. Replace rigid islands in both existing drive
## states; preserve every other skinned vertex, including the later wheel chip.
extends RefCounted

const OptionalImport=preload("res://opening/cinema/optional_scene_import.gd")
const SOURCE:="res://opening/cinema/assets/crate_r3_service_body.glb"
const RAW_SOURCE:="res://assets/opening/crate_r3_service_body.bin"
const HIGH_SOURCE:="res://assets/opening/crate_hi_service_body.bin"
const ISLANDS:={ &"BodyRoot": &"FilmBodyRootTorn", &"ShoeR00": &"FilmShoeR00Torn" }
var donor_shell:MeshInstance3D
var liner:BoneAttachment3D
var old_cap:Node3D
var open_cap:MeshInstance3D
var attachments:Array[BoneAttachment3D]=[]
var drive
var source_states:Array[Mesh]=[]
var film_states:Array[Mesh]=[]
var engaged:=false

func mount(crate:Node3D,drive_owner,legacy_cap:Node3D)->bool:
    donor_shell=crate.find_child("CRATE_Shell",true,false) as MeshInstance3D
    var rig:=crate.get_meta("sera_crate_rig") as Skeleton3D
    if not donor_shell or not rig or not donor_shell.skin or not donor_shell.mesh or drive_owner==null:return false
    if not drive_owner.intact or not drive_owner.notched:return false
    var bit:=_instance(crate.get_meta("sera_crate_model_version","")=="HI")
    if not bit:return false
    var cap:=bit.find_child("FilmBearingCrackedCap",true,false) as MeshInstance3D
    if not legacy_cap or not cap or not cap.mesh or cap.mesh.get_surface_count()==0:
        bit.free()
        return false
    var bones:Dictionary={}
    var skin:=donor_shell.skin
    var whole:Dictionary={}
    for key in ISLANDS:
        var id:=rig.find_bone(key)
        var visual:=bit.find_child(ISLANDS[key],true,false) as MeshInstance3D
        if id<0 or not visual or not visual.mesh or visual.mesh.get_surface_count()==0:
            bit.free()
            return false
        whole[key]=[id,visual]
        for bind in skin.get_bind_count():
            if skin.get_bind_bone(bind)==id or skin.get_bind_name(bind)==key:
                bones[bind]=key
    var base:=_strip(drive_owner.intact,bones)
    var damaged:=_strip(drive_owner.notched,bones)
    if not base or not damaged:
        bit.free()
        return false
    old_cap=legacy_cap
    open_cap=cap
    open_cap.owner=null
    open_cap.reparent(old_cap.get_parent(),false)
    drive=drive_owner
    source_states=[drive.intact,drive.notched]
    film_states=[base,damaged]
    for key in whole:
        var id:int=whole[key][0]
        var visual:MeshInstance3D=whole[key][1]
        var joint:=BoneAttachment3D.new()
        joint.name="R2_Film_"+str(key)
        joint.bone_name=key
        rig.add_child(joint)
        attachments.append(joint)
        visual.material_override=donor_shell.get_active_material(0)
        visual.set_meta("opening_crate_oxide",true)
        if key==&"BodyRoot":
            # The lamps on the hull go out with the rest of it.
            var lamps:=bit.find_child("FilmBodyLampsTorn",true,false) as MeshInstance3D
            if lamps and donor_shell.mesh.get_surface_count()>1:lamps.material_override=donor_shell.get_active_material(1)
            joint.add_child(bit)
            bit.transform=rig.get_bone_global_rest(id).affine_inverse()
            liner=joint
        else:
            var bind_pose:=visual.transform
            visual.reparent(joint,false)
            visual.transform=rig.get_bone_global_rest(id).affine_inverse()*bind_pose
    donor_shell.set_meta("opening_crate_oxide",true)
    apply(true)
    return true

func _instance(high:bool)->Node3D:
    # A clean or partially imported project can lack the cached scene.
    # Load identical movie-only geometry from the exported GLB bytes before
    # resorting to the unmodified shared shell.
    if not high and OptionalImport.has_scene(SOURCE):
        var edited:=ResourceLoader.load(SOURCE,"PackedScene") as PackedScene
        if edited!=null:
            var scene:=edited.instantiate() as Node3D
            if scene!=null:return scene
    var raw:=HIGH_SOURCE if high else RAW_SOURCE
    if not FileAccess.file_exists(raw):return null
    var doc:=GLTFDocument.new()
    var state:=GLTFState.new()
    var data:=FileAccess.get_file_as_bytes(raw)
    if data.is_empty() or doc.append_from_buffer(data,raw.get_base_dir()+"/",state)!=OK:
        return null
    return doc.generate_scene(state) as Node3D

func _strip(from:Mesh,binds:Dictionary)->ArrayMesh:
    var result:=ArrayMesh.new()
    var removed:Dictionary={}
    for surface in from.get_surface_count():
        var a:Array=from.surface_get_arrays(surface)
        var indices:PackedInt32Array=a[Mesh.ARRAY_INDEX]
        var vertices:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
        var owners:PackedInt32Array=a[Mesh.ARRAY_BONES]
        var weights:PackedFloat32Array=a[Mesh.ARRAY_WEIGHTS]
        if vertices.is_empty() or owners.is_empty():return null
        var stride:int=owners.size()/vertices.size()
        if stride<=0 or stride*vertices.size()!=owners.size():return null
        var sift:=func(all:PackedInt32Array)->PackedInt32Array:
            var kept:=PackedInt32Array()
            for j in range(0,all.size(),3):
                var ii:int=all[j]*stride
                var key=binds.get(owners[ii])
                var rigid:bool=key!=null
                for c in 3:
                    var ofs:int=all[j+c]*stride
                    rigid=rigid and binds.get(owners[ofs])==key and weights[ofs]>.999
                if rigid:
                    removed[key]=int(removed.get(key,0))+1
                else:
                    for c in 3:kept.append(all[j+c])
            return kept
        var kept:PackedInt32Array=sift.call(indices)
        if kept.is_empty():return null
        a[Mesh.ARRAY_INDEX]=kept
        # The high model's distance meshes lose the same islands.
        var far:Dictionary=(from.get_meta(&"opening_lods",[{},{}])[surface] as Dictionary).duplicate()
        for error:float in far:far[error]=sift.call(far[error])
        result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a,[],far)
        result.surface_set_material(surface,from.surface_get_material(surface))
    return result if removed.size()==ISLANDS.size() else null

func apply(v:bool)->void:
    if v==engaged or drive==null or not is_instance_valid(donor_shell):return
    var broken:bool=donor_shell.mesh==drive.notched
    engaged=v
    var states:Array[Mesh]=film_states if v else source_states
    drive.intact=states[0]
    drive.notched=states[1]
    donor_shell.mesh=states[1 if broken else 0]
    for attachment in attachments:
        if is_instance_valid(attachment):attachment.visible=v
    if is_instance_valid(old_cap):old_cap.visible=not v
    if is_instance_valid(open_cap):open_cap.visible=v

func restore()->void:
    apply(false)
    for attachment in attachments:
        if is_instance_valid(attachment):attachment.queue_free()
    if is_instance_valid(donor_shell):donor_shell.remove_meta("opening_crate_oxide")
    if is_instance_valid(open_cap):open_cap.queue_free()
    attachments.clear()
