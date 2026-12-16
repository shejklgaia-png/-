## Victory snapshot only. The later Crate shot is a separate authored take.
## Keep the battle root and terminal rig on the wide side of the cut.
extends RefCounted
const S=preload("res://opening/cinema/score.gd")
var actor:=Transform3D.IDENTITY
var camera:=Transform3D.IDENTITY
var fov:=61.
var turn:=0.
var dropped:=Vector3.ZERO
var original_pose:Dictionary={}
var original_rig:=Transform3D.IDENTITY

static func rigid(source:Transform3D)->Transform3D:
    if not source.is_finite() or absf(source.basis.determinant())<.0001:return Transform3D.IDENTITY
    return Transform3D(source.basis.orthonormalized(),source.origin)

func configure(actual:Dictionary,cast)->void:
    actor=rigid(actual.sera)
    camera=rigid(actual.camera)
    fov=float(actual.camera_fov)
    var toward:=S.HOME-actor.origin
    toward.y=0.
    if toward.length_squared()>.07:
        var want:=Basis.looking_at(toward).get_euler().y
        turn=clampf(angle_difference(actor.basis.get_euler().y,want),-2.78,2.78)
    original_rig=cast.rig.transform
    for uid in cast.rig.bones:original_pose[uid]=cast.rig.bones[uid].transform
    # Store beside the original pose, not the moving hand or global zero.
    dropped=actor*Vector3(.7,0.,-.25)
    dropped.y=S.FLOOR+.089

func transform_at(t:float)->Transform3D:
    if t<=S.END:return actor
    var center:=actor.origin
    center.y*=1.-S.edge(t,89.,89.58)
    var yaw:=turn*S.edge(t,89.11,90.01)
    return Transform3D(Basis(Vector3.UP,yaw)*actor.basis,center)

func apply_pose(cast,t:float)->void:
    if t>=89.59:return
    var u:=S.edge(t,89.,89.59)
    for uid in original_pose:
        var node:=cast.rig.bones[uid] as Node3D
        var saved:Transform3D=original_pose[uid]
        node.transform=saved if t<=S.END else saved.interpolate_with(node.transform,u)
    cast.rig.transform=original_rig if t<=S.END else original_rig.interpolate_with(cast.rig.transform,u)
    cast.grip_world=cast.bones.Hand_R.to_global(Vector3(.134,-.10925,.04))

