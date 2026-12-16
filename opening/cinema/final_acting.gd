## Chapter 13 performances. Only filmed body keys; the loading and ground
## constraints remain in Homeward, and live battle snapshots remain untouched.
extends RefCounted
const S=preload("res://opening/cinema/score.gd")
const Stops=preload("res://opening/cinema/joint_limits.gd")
const RETURN_BODY:Animation=preload("res://opening/cinema/clips/D02_ReunionPerformance.tres")
const ATTENTION:Animation=preload("res://opening/cinema/clips/D02_ReleaseAttention.tres")
const BALANCE:Animation=preload("res://opening/cinema/clips/D02_LoadedBalance.tres")
const NOTICE_AT:=92.035
const WALK_AT:=95.73

static func _focus(a,mark:Vector3,key:Vector3,neck_limit:float,safe_pitch:float,throat:float)->void:
    if key.x<=0. and key.y<=0. and throat<=0.:return
    var head:Node3D=a.bones.Head
    var neck:Node3D=a.bones.Neck
    var old:=head.global_basis.orthonormalized()
    var toward:=mark-head.global_position
    if toward.length_squared()<=.025:return
    var sight:=Basis.looking_at(toward,Vector3.UP)
    var neck_euler:=neck.rotation
    var parent:=neck.get_parent() as Node3D
    var local_yaw:float=(parent.global_basis.orthonormalized().inverse()*sight).get_euler().y
    # Retarget the authored focus to the actual victorious pose/ground mark.
    # Only the azimuth comes from the world; lead, pause, dip and weight are
    # keyed. The target cannot drive a wrist, a planted foot or the root.
    neck_euler.y=lerp_angle(neck_euler.y,clampf(local_yaw,-neck_limit,neck_limit),key.y)
    neck_euler.x=lerpf(neck_euler.x,maxf(neck_euler.x,safe_pitch),throat)
    neck.rotation=neck_euler
    toward=mark-head.global_position
    if toward.length_squared()<=.025:return
    var found:=Basis.looking_at(toward,Vector3.UP)
    found=found*Basis(Vector3.RIGHT,-deg_to_rad(key.z))
    head.global_basis=old.slerp(found,key.x)
    Stops.euler(head,Stops.HEAD_MIN,Stops.HEAD_MAX)

static func watch_then_notice(t:float,a)->void:
    var clock:=t-NOTICE_AT
    var focus:=ATTENTION.position_track_interpolate(0,clock)
    var collar:=ATTENTION.position_track_interpolate(1,clock)
    _focus(a,a.partner.global_transform*Vector3(0.,.945,-.07),focus,deg_to_rad(43.),deg_to_rad(collar.y),collar.x)

static func carry_balance(t:float,a)->void:
    a._play_keys(BALANCE,t-WALK_AT,S.edge(t,WALK_AT,WALK_AT+.055))
