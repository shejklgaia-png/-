## Sampled return to CRATE. Real victory coordinates, real terminal pose and
## the actual combat camera are the first frame; direct seeks stay deterministic.
extends RefCounted
const S=preload("res://opening/cinema/score.gd")
const HOME:=S.REUNION
const FINAL_YAW:=-1.69
const RADIUS:=3.68
var actor:=Transform3D.IDENTITY
var camera:=Transform3D.IDENTITY
var fov:=61.
var stopped:=S.MACHINE
var clearance:=RADIUS
var path:=PackedVector3Array()
var lengths:=PackedFloat32Array()
var distance:=0.
var dropped:=Vector3.ZERO
var original_pose:Dictionary={}
var original_rig:=Transform3D.IDENTITY

static func rigid(source:Transform3D)->Transform3D:
    if not source.is_finite() or absf(source.basis.determinant())<.0001:return Transform3D.IDENTITY
    return Transform3D(source.basis.orthonormalized(),source.origin)

static func _detour(a:Vector3,b:Vector3,center:Vector3,radius:float)->PackedVector3Array:
    var open:=PackedVector3Array([a,b])
    if a.distance_squared_to(b)<.0001:return open
    var nearest:=Geometry3D.get_closest_point_to_segment(center,a,b)
    var da:=(a-center).length()
    var db:=(b-center).length()
    if nearest.distance_to(center)>=radius or db<radius or da<.001:return open
    if da<radius and (a-center).dot(b-a)>0.:return open
    # Tangent, short circular arc, tangent. The model never shortcuts through
    # the idle processing enclosure just because the last hit was behind it.
    var a0:=atan2(a.z-center.z,a.x-center.x)
    var a1:=atan2(b.z-center.z,b.x-center.x)
    var delta0:=acos(clampf(radius/da,0.,1.))
    var delta1:=acos(clampf(radius/db,0.,1.))
    var shortest:=INF
    var result:=open
    for side:float in [-1.,1.]:
        var entry:=a0+side*delta0
        var leave:=a1-side*delta1
        var arc:=fposmod(side*(leave-entry),TAU)
        if arc>=shortest:continue
        shortest=arc
        result=PackedVector3Array([a])
        var count:=maxi(1,ceili(arc/.12))
        for i in count+1:
            var theta:=entry+side*arc*float(i)/count
            result.append(center+Vector3(cos(theta),0.,sin(theta))*radius)
        result.append(b)
    return result

func configure(actual:Dictionary,cast)->void:
    actor=rigid(actual.sera)
    camera=rigid(actual.camera)
    fov=float(actual.camera_fov)
    stopped=cast.salvage.global_position
    stopped.y=0.
    var start:=actor.origin
    start.y=0.
    clearance=6.1 if cast.new_collector else RADIUS
    var first:=_detour(start,HOME,stopped,clearance)
    path=PackedVector3Array([start])
    for i in range(1,first.size()):
        var segment:=_detour(first[i-1],first[i],S.HOME,.94)
        for j in range(1,segment.size()):
            if segment[j].distance_squared_to(path[-1])>.00001:path.append(segment[j])
    lengths=PackedFloat32Array([0.])
    for i in range(1,path.size()):
        distance+=path[i].distance_to(path[i-1])
        lengths.append(distance)
    original_rig=cast.rig.transform
    for uid in cast.rig.bones:original_pose[uid]=cast.rig.bones[uid].transform
    # Store beside the original pose, not the moving hand or global zero.
    dropped=actor*Vector3(.7,0.,-.25)
    dropped.y=S.FLOOR+.089

func _along(meters:float)->Vector3:
    if meters<=0. or path.size()==1:return path[0]
    for i in range(1,path.size()):
        if lengths[i]>=meters:return path[i-1].lerp(path[i],inverse_lerp(lengths[i-1],lengths[i],meters))
    return HOME

func movement(t:float)->Vector2:
    var pace:=S.stride(t,89.69,93.38,.34)
    return Vector2(distance*pace,S.hold(t,89.69,90.02,93.03,93.38)*clampf(distance/.52,0.,1.))

func transform_at(t:float,metres:float)->Transform3D:
    if t<=S.END:return actor
    var p:=_along(metres)
    p.y=actor.origin.y*(1.-S.edge(t,89.,89.58))
    var direction:=_along(metres+.18)-_along(metres-.18)
    var travel:=Basis.looking_at(direction.normalized()) if direction.length_squared()>.00001 else Basis(Vector3.UP,FINAL_YAW)
    var start:=actor.basis.orthonormalized().slerp(travel.orthonormalized(),S.edge(t,89.05,89.76))
    var face:=start.orthonormalized().slerp(Basis(Vector3.UP,FINAL_YAW),S.edge(t,92.92,93.5))
    return Transform3D(face.orthonormalized(),p)

func apply_pose(cast,t:float)->void:
    if t>=89.59:return
    var u:=S.edge(t,89.,89.59)
    for uid in original_pose:
        var node:=cast.rig.bones[uid] as Node3D
        var saved:Transform3D=original_pose[uid]
        node.transform=saved if t<=S.END else saved.interpolate_with(node.transform,u)
    cast.rig.transform=original_rig if t<=S.END else original_rig.interpolate_with(cast.rig.transform,u)
    cast.grip_world=cast.bones.Hand_R.to_global(Vector3(.134,-.10925,.04))

func frame(t:float,point:Vector3,shot:Dictionary)->Dictionary:
    if t>=93.5:return shot
    if t<=S.END:return {"transform":camera,"fov":fov}
    var from:=camera.origin-actor.origin
    var target:Transform3D=shot.transform
    var to:=target.origin-HOME
    var mix:=S.edge(t,89.,93.34)
    var rise:=S.hold(t,89.,90.3,91.35,92.75)
    var azimuth:=lerp_angle(atan2(from.x,from.z),atan2(to.x,to.z),mix)
    var radius:=lerpf(Vector2(from.x,from.z).length(),Vector2(to.x,to.z).length(),mix)
    var eye:=point+Vector3(sin(azimuth)*radius,lerpf(from.y,to.y,mix)+.88*rise,cos(azimuth)*radius)
    var look:=point+Vector3(0.,.91,0.)
    # Lift a return where the stopped machine would fall across the sight line.
    var closest:=Geometry3D.get_closest_point_to_segment(stopped,Vector3(eye.x,0.,eye.z),Vector3(point.x,0.,point.z))
    var obstruction:=1.-smoothstep(clearance-.88,clearance+.82,closest.distance_to(stopped))
    eye.y+=rise*obstruction*4.7
    var ray:=look-eye
    var desired:=Basis.looking_at(ray.normalized()) if Vector2(ray.x,ray.z).length()>.03 else target.basis
    var turn:=camera.basis.slerp(desired.orthonormalized(),S.edge(t,89.,90.13))
    turn=turn.orthonormalized().slerp(target.basis.orthonormalized(),S.edge(t,91.96,93.4))
    return {"transform":Transform3D(turn.orthonormalized(),eye),"fov":lerpf(fov,float(shot.fov),mix)}
