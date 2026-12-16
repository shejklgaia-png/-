## Film-only character takes. The .tres animations own acting; this
## dispatcher owns only source clock selection and editorial hand-offs.
## It does not own blocking, damage, planted contacts, lighting or sound.
extends RefCounted
const S=preload("res://opening/cinema/score.gd")
const Pursuit=preload("res://opening/cinema/chase_motion.gd")
const CANOPY=preload("res://opening/cinema/clips/D02_CanopyAttention.tres")
const RETREAT=preload("res://opening/cinema/clips/D02_AlarmRetreat.tres")
const TURN=preload("res://opening/cinema/clips/D02_TurnToRun.tres")
const REFUGE=preload("res://opening/cinema/clips/D02_RefugeAttention.tres")
const LISTEN=preload("res://opening/cinema/clips/R2_ListenScan.tres")
const BROKEN_LINK=preload("res://opening/cinema/clips/R2_BrokenLink.tres")

static func sera(cast,d:float)->void:
    if 35.<=d and d<=43.33:
        cast._play_keys(CANOPY,d-35.,S.edge(d,35.,35.14))
    if 43.08<d and d<50.64:
        cast._play_keys(RETREAT,d-43.08,S.hold(d,43.08,43.325,50.595,50.64))
    if 50.55<d and d<50.97:
        cast._play_keys(TURN,d-50.55,S.hold(d,50.55,50.618,50.817,50.97))
    if 63.02<d and d<64.36:
        cast._play_keys(REFUGE,d-63.02,S.hold(d,63.02,63.18,64.16,64.36))

static func _rig_take(skel:Skeleton3D,take:Animation,secs:float,weight:float)->void:
    for i:int in take.get_track_count():
        if not take.track_is_enabled(i):continue
        var joint:=skel.find_bone(take.track_get_path(i).get_subname(0))
        if joint<0:continue
        var pose:=take.rotation_track_interpolate(i,secs)
        skel.set_bone_pose_rotation(joint,skel.get_bone_pose_rotation(joint).slerp(pose,weight))

static func crate(skel:Skeleton3D,d:float)->void:
    if 38.87<d and d<50.83:
        _rig_take(skel,LISTEN,d-38.87,S.hold(d,38.87,39.065,50.761,50.83))
    # Look at the same ruined part until the shot cuts to Sera. Release
    # out of frame and lift before crossing the shoulder, just as on entry.
    var release:=Pursuit.EGRESS+.31
    if 60.57<d and d<release:
        var weight:=1.-S.edge(d,Pursuit.EGRESS+.274,release)
        _rig_take(skel,BROKEN_LINK,minf(d-60.57,BROKEN_LINK.length),weight)
