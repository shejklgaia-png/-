## Intentional early-film performance. Quaternions are editable Animation
## keys. This sampler only chooses a take and blends its boundary; it does
## not compute a target or move the stage, the feet or the grasped objects.
extends RefCounted

const S=preload("res://opening/cinema/score.gd")
const YARD:Animation=preload("res://opening/cinema/clips/D02_YardOrienting.tres")
const RELEASE:Animation=preload("res://opening/cinema/clips/D02_ScrapRelease.tres")
const TABLE_SETTLE:Animation=preload("res://opening/cinema/clips/D02_TableSettle.tres")
const TABLE_SETTLE_IN:=4.42
const TABLE_SETTLE_OUT:=4.80
const STEEL_LOOK:Animation=preload("res://opening/cinema/clips/D02_SteelCoverLook.tres")
const STEEL_LOOK_IN:=8.64
const STEEL_LOOK_OUT:=9.72
const YARD_START:=4.82
const RELEASE_IN:=6.80
const RELEASE_OUT:=8.87

static func chest(t:float,joint:Node3D)->void:
    # Start after the reaching hand has been released. The existing plate
    # approach, elbow branch and release must not change under this acting.
    var keep:=S.hold(t,7.95,8.055,8.66,8.895)
    if keep>0.:
        joint.quaternion=joint.quaternion.slerp(YARD.rotation_track_interpolate(0,t-YARD_START),keep)

static func head(t:float,joint:Node3D)->void:
    # 01A only. Blend the first few frames against the previous shot pose;
    # the far edge of the shot is covered by the authored table look.
    if t>=TABLE_SETTLE_IN and t<TABLE_SETTLE_OUT:
        var local_take:=TABLE_SETTLE.rotation_track_interpolate(0,t-TABLE_SETTLE_IN)
        var enter:=S.edge(t,TABLE_SETTLE_IN,TABLE_SETTLE_IN+.055)
        joint.quaternion=joint.quaternion.slerp(local_take,enter)
        return
    # 02A: From the exact Yard key to the opening Shelter key.
    if t>=STEEL_LOOK_IN and t<STEEL_LOOK_OUT:
        joint.quaternion=STEEL_LOOK.rotation_track_interpolate(0,t-STEEL_LOOK_IN)
        return
    var keep:=S.hold(t,YARD_START,4.95,8.73,9.16)
    if keep>0.:
        joint.quaternion=joint.quaternion.slerp(YARD.rotation_track_interpolate(1,t-YARD_START),keep)

static func retract(t:float,upper:Node3D,fore:Node3D,hand:Node3D)->void:
    if t<RELEASE_IN or t>=RELEASE_OUT:return
    # The release matches the fixed reach on its first key. Hand and elbow
    # then leave the prop in the authored take, not by fading to a straight arm.
    var blend:=1.-S.edge(t,8.72,RELEASE_OUT)
    upper.quaternion=upper.quaternion.slerp(RELEASE.rotation_track_interpolate(0,t-RELEASE_IN),blend)
    fore.quaternion=fore.quaternion.slerp(RELEASE.rotation_track_interpolate(1,t-RELEASE_IN),blend)
    hand.quaternion=hand.quaternion.slerp(RELEASE.rotation_track_interpolate(2,t-RELEASE_IN),blend)
