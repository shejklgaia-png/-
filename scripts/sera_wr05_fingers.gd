extends RefCounted
## One rigid skin per previously fused hand mesh. One bone per existing digit
## segment: palm + 15. Never rebuild vertex arrays during an animation frame.
## Native F1 and NEON articulation stays on its own existing joints.
const Data = preload("res://assets/wr05/hand_profiles.gd")
const BodyShape = preload("res://scripts/sera_body_shape.gd")
const DIGITS := ["Index", "Middle", "Ring", "Little", "Thumb"]
const JOINTS := ["MCP", "PIP", "DIP"]
var active_set := ""
var entries: Array[Dictionary] = []
var _native: RefCounted
var _rig: Node3D
var _last_clock := Vector3(-1,-1,-1)
static var _mesh_cache: Dictionary = {}

func release() -> void:
    for e in entries:
        var node: MeshInstance3D = e.node
        if not is_instance_valid(node):
            continue
        node.mesh = e.base
        node.skin = e.old_skin
        node.skeleton = e.old_path
        node.custom_aabb = e.old_aabb
        node.remove_meta(&"sera_outline_share_skin")
        node.remove_meta(&"sera_outline_skin_pose_stamp")
        if is_instance_valid(e.skeleton):
            e.skeleton.queue_free()
    entries.clear()
    if active_set == "C" and _native != null:
        _native.call("clear_wr05_digits")
    if active_set == "NEON" and is_instance_valid(_rig):
        for side in ["R","L"]:
            var hand := _neon_hand(_rig, side)
            if hand != null:
                hand.remove_meta(&"sera_neon_grip_amount")
    active_set = ""
    _native = null
    _rig = null
    _last_clock = Vector3(-1,-1,-1)

func _skin_arrays(arr: Array, ids: PackedInt32Array, next_ids: PackedInt32Array, mixes: PackedFloat32Array) -> void:
    var bones := PackedInt32Array(); bones.resize(ids.size()*4)
    var weights := PackedFloat32Array(); weights.resize(ids.size()*4)
    for i in ids.size():
        bones[i*4] = ids[i]
        bones[i*4+1] = next_ids[i]
        weights[i*4] = 1.0-mixes[i]
        weights[i*4+1] = mixes[i]
    arr[Mesh.ARRAY_BONES] = bones
    arr[Mesh.ARRAY_WEIGHTS] = weights

func _profile_mesh(base: Mesh, key: String, profile: Dictionary) -> ArrayMesh:
    var cache_key := "%s/%s" % [base.get_instance_id(),key]
    if _mesh_cache.has(cache_key):
        return _mesh_cache[cache_key]
    if base.get_surface_count() != 1 or base.get_blend_shape_count() != 0:
        return null
    var map: Dictionary = {}
    var raw := Marshalls.base64_to_raw(profile.points)
    for i in range(0,raw.size(),9):
        var stamp := Vector3i(raw.decode_s16(i),raw.decode_s16(i+2),raw.decode_s16(i+4))
        map[stamp] = Vector3(raw[i+6],raw[i+7],float(raw[i+8])/255.0)
    var arr := base.surface_get_arrays(0)
    var vertices: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
    var ids := PackedInt32Array(); ids.resize(vertices.size())
    var other := PackedInt32Array(); other.resize(vertices.size())
    var weights := PackedFloat32Array(); weights.resize(vertices.size())
    var units := 20000.0/BodyShape.mesh_hand(base)
    for i in vertices.size():
        var stamp := Vector3i((vertices[i]*units).round())
        if not map.has(stamp):
            # Importers may round a quantized vertex by one 0.05 mm unit.
            # Resolve only a nearby recorded vertex; never extrapolate weights.
            var closest := 4
            var found := stamp
            for x in range(-1,2):
                for y in range(-1,2):
                    for z in range(-1,2):
                        var d := x*x+y*y+z*z
                        var neighbor := stamp+Vector3i(x,y,z)
                        if d<closest and map.has(neighbor):
                            closest=d;found=neighbor
            if closest<4:stamp=found
        if not map.has(stamp):
            push_warning("WR05 hand profile does not match imported geometry: "+key)
            return null # Don't deform a different revision using stale assignments.
        var val: Vector3 = map[stamp]
        ids[i] = int(val.x);other[i] = int(val.y);weights[i] = val.z
    _skin_arrays(arr,ids,other,weights)
    var result := ArrayMesh.new()
    result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arr)
    result.surface_set_material(0,base.surface_get_material(0))
    _mesh_cache[cache_key] = result
    return result

# A/B's real source is a 12-triangle box, with no finger surfaces. Subdivide
# the source box into 16 block links for the WR05 grip only, reusing its UV,
# material and original cuboid topology. No source armor gets overwritten.
func _legacy_offset(side: String) -> Vector3:
    return Vector3(0.01969,0.061,0) if side == "R" else Vector3(-0.020,0.061,0)

func _legacy_mesh(base: Mesh, side: String) -> ArrayMesh:
    var cache_key := "%s/legacy/%s" % [base.get_instance_id(),side]
    if _mesh_cache.has(cache_key):return _mesh_cache[cache_key]
    if base.get_surface_count() != 1:return null
    var orig := base.surface_get_arrays(0)
    var vertices: PackedVector3Array = orig[Mesh.ARRAY_VERTEX]
    var normals: PackedVector3Array = orig[Mesh.ARRAY_NORMAL]
    var uv: PackedVector2Array = orig[Mesh.ARRAY_TEX_UV]
    if vertices.size()!=36 or normals.size()!=36:return null
    var bounds := base.get_aabb()
    var box_center := bounds.get_center()
    var half := bounds.size*0.5
    var vv := PackedVector3Array();var nn := PackedVector3Array();var uu := PackedVector2Array()
    var ids := PackedInt32Array();var rest_ids := PackedInt32Array();var weights := PackedFloat32Array()
    for part in range(16):
        var shape: Array = Data.LEGACY_BOXES[side][part]
        var center: Vector3 = shape[0] + _legacy_offset(side)
        var size: Vector3 = shape[1]
        var basis := Basis(shape[2] as Quaternion)
        for i in vertices.size():
            vv.append(center+basis*((vertices[i]-box_center)/half*size))
            nn.append((basis*normals[i]).normalized())
            if uv.size()==vertices.size():uu.append(uv[i])
            ids.append(part);rest_ids.append(0);weights.append(0.)
    var arr := [];arr.resize(Mesh.ARRAY_MAX)
    arr[Mesh.ARRAY_VERTEX]=vv;arr[Mesh.ARRAY_NORMAL]=nn
    if not uu.is_empty():arr[Mesh.ARRAY_TEX_UV]=uu
    _skin_arrays(arr,ids,rest_ids,weights)
    var result := ArrayMesh.new();result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arr)
    result.surface_set_material(0,base.surface_get_material(0));_mesh_cache[cache_key]=result
    return result

func begin(rig: Node3D, set_id: String, pieces: Array, adapter: RefCounted) -> void:
    if active_set == set_id:return
    release()
    active_set=set_id;_rig=rig;_native=adapter
    if set_id in ["C","NEON"]:return
    for node: MeshInstance3D in pieces:
        if node.mesh==null or node.has_meta(&"sera_high_model"):continue
        var side := String(node.get_parent().name).right(1)
        if not String(node.get_parent().name) in ["Hand_R","Hand_L"]:continue
        var key := String(node.name)
        var profile: Dictionary = Data.PROFILES.get(key,{})
        var legacy := set_id in ["A","B"]
        if not legacy and profile.is_empty():continue
        var geometry := _legacy_mesh(node.mesh,side) if legacy else _profile_mesh(node.mesh,key,profile)
        if geometry==null:continue
        var skeleton := Skeleton3D.new();skeleton.name="WR05FingerRig"
        var skin := Skin.new()
        for i in range(16):
            var label := "Palm" if i==0 else "%s_%s" % [DIGITS[floori(float(i-1)/3)],JOINTS[(i-1)%3]]
            skeleton.add_bone(label)
            skeleton.set_bone_rest(i,Transform3D.IDENTITY)
            skin.add_bind(i,Transform3D.IDENTITY)
        node.add_child(skeleton)
        entries.append({"node":node,"base":node.mesh,"old_skin":node.skin,"old_path":node.skeleton,
            "old_aabb":node.custom_aabb,"skeleton":skeleton,"side":side,"scale":BodyShape.mesh_hand(node.mesh),"profile":profile,"legacy":legacy})
        node.mesh=geometry;node.skin=skin;node.skeleton=node.get_path_to(skeleton)
        node.custom_aabb=geometry.get_aabb().grow(.15)
        node.set_meta(&"sera_outline_share_skin",true)

func _neon_hand(rig: Node3D, side: String) -> Node3D:
    return rig.get_node_or_null("Waist/Torso/Chest/Shoulder_%s/UpperArm_%s/Forearm_%s/Hand_%s" % [side,side,side,side]) as Node3D

func _neon_pose(heavy: RefCounted) -> void:
    for side in ["R","L"]:
        var hand := _neon_hand(_rig,side)
        if hand==null:continue
        var sign_x := 1.0 if side=="R" else -1.0
        for d in range(4):
            var first := hand.get_node_or_null("NEON_Digit_%s_%d" % [side,d+1]) as Node3D
            if first==null:continue
            var a: float = heavy.call("finger_delta_angle",side,d*3)
            var b: float = heavy.call("finger_delta_angle",side,d*3+2)
            first.rotation.z = deg_to_rad(-sign_x*(51.0+4.0*d))+a
            var tip := first.get_node_or_null("NEON_Digit_%s_%d_tip" % [side,d+1]) as Node3D
            if tip!=null:tip.rotation.z=deg_to_rad(-sign_x*(63.0+3.0*d))+clampf(b-a,-.65,.65)
        var thumb := hand.get_node_or_null("NEON_Thumb_"+side) as Node3D
        if thumb!=null:
            thumb.rotation=Vector3(0.,deg_to_rad(-sign_x*27.),deg_to_rad(-sign_x*10.)+float(heavy.call("finger_delta_angle",side,12)))
            var tip := thumb.get_node_or_null("NEON_ThumbTip_"+side) as Node3D
            if tip!=null:tip.rotation.z=deg_to_rad(-sign_x*38.)+float(heavy.call("finger_delta_angle",side,14))-float(heavy.call("finger_delta_angle",side,12))
        hand.remove_meta(&"sera_neon_grip_amount") # Force normal pose on exit.

func present(heavy: RefCounted) -> void:
    if active_set.is_empty() or heavy==null:return
    var clock := Vector3(float(heavy.get("a")),float(heavy.get("b")),float(heavy.get("weight")))
    if clock==_last_clock:return
    _last_clock=clock
    if active_set=="C":
        if _native!=null:_native.call("pose_wr05_digits",heavy)
        return
    if active_set=="NEON":
        _neon_pose(heavy);return
    for e in entries:
        var sk: Skeleton3D=e.skeleton
        var side: String=e.side
        var profile: Dictionary=e.profile
        var direct: bool=e.legacy or profile.get("mode", "") == "direct"
        var parent := Transform3D.IDENTITY
        var prev_angle := 0.0
        for j in range(15):
            var pose: Transform3D
            if direct:
                pose=heavy.call("finger_pose",side,j)
                if e.legacy:
                    var delta := _legacy_offset(side)
                    pose.origin+=delta-pose.basis*delta
            else:
                if j%3==0:parent=Transform3D.IDENTITY;prev_angle=0.
                var angle: float=heavy.call("finger_delta_angle",side,j)
                var hinge: Vector3=profile.pivots[j]
                var turn:=Basis(profile.axis,clampf(wrapf(angle-prev_angle,-PI,PI),-.7,.7))
                pose=parent*Transform3D(turn,hinge-turn*hinge)
                parent=pose;prev_angle=angle
            sk.set_bone_pose_position(j+1,pose.origin*float(e.scale))
            sk.set_bone_pose_rotation(j+1,pose.basis.get_rotation_quaternion())
        var node: MeshInstance3D=e.node
        node.set_meta(&"sera_outline_skin_pose_stamp",int(node.get_meta(&"sera_outline_skin_pose_stamp",0))+1)
