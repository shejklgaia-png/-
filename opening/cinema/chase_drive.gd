## R313 / R2. No replacement robot, simulated wheel, or duplicated loose belt.
## The physical right-rear drive and the seven original weighted shoes do
## the entire close-up. The opposite tread can still creep along the slab.
extends RefCounted
const S=preload("res://opening/cinema/score.gd")
const M=preload("res://opening/cinema/chase_motion.gd")
const Beats=preload("res://opening/cinema/story_beats.gd")
const Crate=preload("res://scripts/sera_crate_model.gd")
const TUG_START := 68.815
const TUG: Animation = preload("res://opening/cinema/clips/R2_HoistArms.tres")
const LOOP:=Crate.R2_TREAD_LOOP_METERS*Crate.R2_SCALE*.69
const END_CENTRE:=Vector3(2.352,-.006,.388)
# The last three bind shoes are already angled into the back
# curve. Remove that bind angle only from the contact frame, then put
# it back on the skin so their undersides land flat, not edge-down.
const REST_CANT:=[89.963,54.874,19.786,0.,0.,0.,0.]
var panel:MeshInstance3D
var intact:Mesh
var notched:Mesh
var right_rest:Dictionary={}
var left_rollers:Array[int]=[]
var pad_ids:Array[int]=[]
var link_poses:Array[Transform3D]=[]
var wheel_id:=-1
var changed_vertices:=0

func mount(c)->void:
    var skel:Skeleton3D=c.partner.get_meta("sera_crate_rig")
    panel=c.partner.find_child("CRATE_Shell",true,false) as MeshInstance3D
    wheel_id=skel.find_bone("RearWheelR")
    if panel!=null and panel.skin!=null and wheel_id>=0:
        intact=panel.mesh
        notched=_chipped(skel)
    # Freeze the separation pose once in drive space; every timestamp,
    # including a reverse seek or a homeward reparent, rebuilds from it.
    var drive:AnimationPlayer=c.partner_treads
    drive.seek(M.REAR_PHASE*drive.current_animation_length,true,true)
    for i in skel.get_bone_count():
        var name:=str(skel.get_bone_name(i))
        if name.begins_with("ShoeL") or name in ["RearWheelL","FrontWheelL","UpperRollerL","TrackRoadRollerL0","TrackRoadRollerL1","TrackRoadRollerL2"]:
            left_rollers.append(i)
        if name.begins_with("ShoeR") or name in ["RearWheelR","FrontWheelR","UpperRollerR","TrackRoadRollerR0","TrackRoadRollerR1","TrackRoadRollerR2"]:
            right_rest[i]=Transform3D(Basis(skel.get_bone_pose_rotation(i)),skel.get_bone_pose_position(i))
    var capture:=Transform3D(Basis(Vector3.UP,M.SCRAPE_YAW).scaled_local(Vector3.ONE*1.5525),M.CATCH+Vector3.UP*S.FLOOR)
    for k in 7:
        var id:=skel.find_bone("ShoeR%02d"%((23+k)%26))
        pad_ids.append(id)
        var tangent:Transform3D=(capture*skel.get_bone_global_pose(id)).orthonormalized()
        tangent.basis*=Basis(Vector3.RIGHT,deg_to_rad(REST_CANT[k]))
        link_poses.append(tangent)
    drive.seek(0.,true,true)

func _chipped(skel:Skeleton3D)->Mesh:
    # A permanent recess in the actual 14-sided outer rim, preserving
    # opaque topology, imported UV, exact bone weights and common materials.
    # Only this private MeshInstance switches; do not mutate its GLB.
    var mesh:=ArrayMesh.new()
    var skin:=panel.skin
    var bind:=-1
    for i in skin.get_bind_count():
        if skin.get_bind_bone(i)==wheel_id or skin.get_bind_name(i)==skel.get_bone_name(wheel_id):
            bind=i
            break
    if bind<0:return intact
    var into:=skin.get_bind_pose(bind)
    var back:=into.affine_inverse()
    for surface in intact.get_surface_count():
        var a:=intact.surface_get_arrays(surface)
        var positions:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
        var bindings:PackedInt32Array=a[Mesh.ARRAY_BONES]
        var weights:PackedFloat32Array=a[Mesh.ARRAY_WEIGHTS]
        var step:=int(bindings.size()/positions.size())
        for i in positions.size():
            if bindings[step*i]!=bind or weights[step*i]<.999:continue
            var p:=into*positions[i]
            var theta:=absf(angle_difference(atan2(p.y,p.z),-.824))
            if theta>.565:continue
            var lip:=.55 if theta<.314 else .697
            if p.x<-.036:lip+=.105
            p.y*=lip
            p.z*=lip
            positions[i]=back*p
            changed_vertices+=1
        a[Mesh.ARRAY_VERTEX]=positions
        mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a,[],intact.get_meta(&"opening_lods",[{},{}])[surface])
        mesh.surface_set_material(surface,intact.surface_get_material(surface))
    if intact.has_meta(&"opening_lods"):mesh.set_meta(&"opening_lods",intact.get_meta(&"opening_lods"))
    return mesh

func set_damage(t:float)->void:
    if not panel or not notched:return
    var state:=notched if t>=M.HIT+.012 else intact
    if panel.mesh!=state:panel.mesh=state

func phase_for(c,t:float,baseline:float)->float:
    if t<35.:return baseline
    if t>=M.HIT:
        return fposmod(M.REAR_PHASE+M.CATCH.distance_to(M.creep(t))/LOOP,1.)
    if t>=S.remap(50.77):
        # Use remaining distance along the single escape lane, backwards
        # from the exact R00 catch. No phase jump at a camera or path seam.
        var p:Vector3=c.partner.global_position
        return fposmod(M.REAR_PHASE-p.distance_to(M.CATCH)/LOOP,1.)
    var d:=S.remap(t,true)
    var idle:=.71056657536
    var launch:=M.drive_origin().distance_to(M.CATCH)
    var final:=fposmod(M.REAR_PHASE-launch/LOOP,1.)
    var advance:float=launch-c.partner.global_position.distance_to(M.CATCH) if d>M.DRIVE_CUE else 0.
    var reverse:=M.before_dash(d).z+11.12
    var turn:=(M.seen_heading(d)-M.WAIT_HEADING)*M.TRACK_ARM
    var finish:=idle+(-2.701+M.TRACK_ARM*(M.drive_yaw()-M.WAIT_HEADING))/LOOP
    # Distribute the indexing trim over the moving reverse; avoid a
    # discontinuous adjustment as the repaired pin nears the snag.
    var trim:=wrapf(final-finish,-.5,.5)*S.edge(M.scan_clock(d),3.73,6.775)
    return fposmod(idle+(advance-reverse+turn)/LOOP+trim,1.)

func seek_before_launch(c,d:float,right:float)->bool:
    if d<41.892 or d>=50.770:return false
    # A tracked pivot needs opposing shoe motion. Keep the very small
    # closing phase offset within the final turn's unavoidable scrub.
    var radians:=M.seen_heading(d)-M.WAIT_HEADING-(M.drive_yaw()-M.WAIT_HEADING)*S.edge(d,50.650,50.770)
    var left:=fposmod(right-2.*M.TRACK_ARM*radians/LOOP,1.)
    if is_equal_approx(left,right):return false
    var player:AnimationPlayer=c.partner_treads
    var skel:Skeleton3D=c.partner.get_meta("sera_crate_rig")
    player.seek(left*player.current_animation_length,true,true)
    var poses:Array[Transform3D]=[]
    for id:int in left_rollers:poses.append(skel.get_bone_pose(id))
    player.seek(right*player.current_animation_length,true,true)
    for i:int in left_rollers.size():skel.set_bone_pose(left_rollers[i],poses[i])
    return true

func _rest_link(k:int,t:float)->Basis:
    var initial:Basis=link_poses[k].basis
    var tail:=absf(float(k)-3.)
    var a:=t-M.HIT
    var peel:=S.edge(a,.032*tail,.329+.060*tail)
    var yaw:=M.SCRAPE_YAW+(.056-M.SCRAPE_YAW)*S.edge(a,.014,.52)
    var angle:=atan2(-initial.z.y,initial.z.dot(Basis(Vector3.UP,M.SCRAPE_YAW).z))
    angle=lerpf(angle,0.,peel)
    angle-=.402*sin(PI*peel)*S.edge(a,.023,.26)
    angle+=.041*sin(float(k)*1.11)*S.edge(a,.45,.709)
    return Basis(Vector3.UP,yaw)*Basis(Vector3.RIGHT,angle)

func shed(skel:Skeleton3D,t:float,detached_only:bool=false)->void:
    if not detached_only:
        for i in right_rest:
            var seat:Transform3D=right_rest[i]
            skel.set_bone_pose_position(i,seat.origin)
            skel.set_bone_pose_rotation(i,seat.basis.get_rotation_quaternion())
        # The actual damaged hub keeps turning, but loses angular speed.
        # Cubic distance has a quadratic speed which reaches zero, not a
        # stopped wheel followed by an unrelated second spin.
        var x:=clampf((t-M.HIT)/1.313,0.,1.)
        var angle:=TAU*2.716*(1.-pow(1.-x,3.))
        skel.set_bone_pose_rotation(wheel_id,skel.get_bone_pose_rotation(wheel_id)*Quaternion(Vector3.RIGHT,angle))
        var front:=skel.find_bone("FrontWheelR")
        skel.set_bone_pose_rotation(front,skel.get_bone_pose_rotation(front)*Quaternion(Vector3.RIGHT,angle*.235))
    var parent:=skel.find_bone("TrackPadsR")
    var inv:=(skel.global_transform*skel.get_bone_global_pose(parent)).affine_inverse()
    var at:=t-M.HIT
    var u:=S.edge(at,.0,.537)
    var c:Vector3=link_poses[3].origin.lerp(END_CENTRE,u)
    # Let the running end clear the exposed hub before its first lift.
    c.y+=.122*sin(PI*clampf((at-.082)/.378,0.,1.))+.023*absf(sin(PI*clampf((at-.46)/.13,0.,1.)))
    var poses:Array[Basis]=[]
    var pivots:Array[Vector3]=[]
    var height:=0.
    for k in 7:
        poses.append(_rest_link(k,t))
        pivots.append(Vector3.ZERO)
    # Integrate from the broken cotter out to both ends. The bar chord
    # comes from the two adjacent shoe frames, not separate trajectories.
    for step:int in [-1,1]:
        for i in 3:
            var j:=3+step*i
            var k:=j+step
            var seam:Vector3=(poses[j].z+poses[k].z).normalized()
            var chord:=link_poses[k].origin.distance_to(link_poses[j].origin)
            pivots[k]=pivots[j]+seam*chord*step
    for k in 7:
        var arm:=pivots[k]
        var support:=.0217*absf(poses[k].y.y)+.0377*absf(poses[k].z.y)
        height=maxf(height,S.FLOOR+support-c.y-arm.y)
    for k in 7:
        var pose:=Transform3D(poses[k],c+pivots[k]+Vector3.UP*height)
        pose=link_poses[k].interpolate_with(pose,S.edge(at,0.,.093))
        # The cut end is caught by the bank for the first two frames,
        # withdrawing off the hub before the free chain straightens.
        pose.origin.z-=.025*S.hold(at,.012,.032,.039,.093)
        pose.basis*=Basis(Vector3.RIGHT,deg_to_rad(-REST_CANT[k]))
        var local:=inv*pose
        var id:=pad_ids[k]
        skel.set_bone_pose_position(id,local.origin)
        skel.set_bone_pose_rotation(id,local.basis.orthonormalized().get_rotation_quaternion())

func _angle(r:Skeleton3D,tag:String,angles:Vector3,w:float)->void:
    var i:=r.find_bone(tag)
    var p:=r.get_bone_rest(i).basis.get_rotation_quaternion()*Quaternion.from_euler(angles*(PI/180.))
    r.set_bone_pose_rotation(i,r.get_bone_pose_rotation(i).slerp(p,w))

func struggle(r:Skeleton3D,d:float)->void:
    var hold:=S.hold(d,66.02,66.82,77.179,77.398)
    # The radio paddles tuck beneath the crosshead BEFORE it arrives,
    # rather than passing through its plate as in the old take.
    for tag:String in ["L","R"]:
        _angle(r,"AntennaHinge"+tag,Vector3(74.,0.,0.),hold)
    var lean:=S.hold(d,66.16,67.1,77.17,77.398)
    _angle(r,"NeckPitch",Vector3(8.,0.,0.),lean)
    _angle(r,"NeckYaw",Vector3(0.,-3.8,-.72),lean)
    # During the visible 10A/10B hoist these ten local rotations own the
    # two arms. Keep the seated shoulder pivots, neck/elbow take, tracks,
    # crane and actual lift timeline untouched, including on direct seeks.
    if d >= TUG_START and d <= TUG_START + TUG.length:
        for channel in TUG.get_track_count():
            var id := r.find_bone(TUG.track_get_path(channel).get_subname(0))
            if id >= 0:
                var bind := r.get_bone_rest(id).basis.get_rotation_quaternion()
                r.set_bone_pose_rotation(id,bind*TUG.rotation_track_interpolate(channel,d-TUG_START))
        return
    var right:=S.hold(d,68.829,68.972,69.015,69.224)+.44*S.hold(d,69.318,69.43,69.52,69.739)
    var left:=S.hold(d,69.008,69.156,69.237,69.439)+.63*S.hold(d,69.55,69.68,69.742,70.161)
    for tag:String in ["L","R"]:
        var struggling:=right if tag=="R" else left
        var hand:=1. if tag=="L" else -1.
        _angle(r,"ShoulderJoint"+tag,Vector3(.4-hand*.53,-hand*7.,0.),lean)
        _angle(r,"ElbowJoint"+tag,Vector3(35.-22.*struggling,0.,0.),lean)
        _angle(r,"WristJoint"+tag,Vector3(14.-7.*struggling,0.,hand*(5.+9.*struggling)),lean)
        _angle(r,"ClawLower"+tag,Vector3(-3.48+12.*struggling,0.,0.),lean)
        for finger:String in ["ClawUpperA","ClawUpperB"]:
            _angle(r,finger+tag,Vector3(3.-9.*struggling,0.,0.),lean)
