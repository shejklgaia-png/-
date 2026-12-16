## Intentional early-film performance. Quaternions are editable Animation
## keys. This sampler only chooses a take and blends its boundary; it does
## not compute a target or move the stage, the feet or the grasped objects.
extends RefCounted

const S=preload("res://opening/cinema/score.gd")
const YARD:Animation=preload("res://opening/cinema/clips/D02_YardOrienting.tres")
const RELEASE:Animation=preload("res://opening/cinema/clips/D02_ScrapRelease.tres")
const HEAP:Animation=preload("res://opening/cinema/clips/R2_DigAndSelect.tres")
const YARD_START:=4.82
const HEAP_START:=23.04
const RELEASE_IN:=6.80
const RELEASE_OUT:=8.87

static func chest(t:float,joint:Node3D)->void:
    # Start after the reaching hand has been released. The existing plate
    # approach, elbow branch and release must not change under this acting.
    var keep:=S.hold(t,7.95,8.055,8.66,8.895)
    if keep>0.:
        joint.quaternion=joint.quaternion.slerp(YARD.rotation_track_interpolate(0,t-YARD_START),keep)

static func head(t:float,joint:Node3D)->void:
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

static func heap(t:float,rig:Skeleton3D)->void:
    for track in HEAP.get_track_count():
        if not HEAP.track_is_enabled(track):continue
        var bone:=rig.find_bone(str(HEAP.track_get_path(track)))
        if bone<0:continue
        # The keyed offsets use the model's actual rest hinge. R2's left
        # object-hand and every tread track are deliberately not in this take.
        var bind:=rig.get_bone_rest(bone).basis.get_rotation_quaternion()
        rig.set_bone_pose_rotation(bone,bind*HEAP.rotation_track_interpolate(track,t-HEAP_START))
