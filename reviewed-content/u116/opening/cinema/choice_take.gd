## D02/R2 independently keyed gaze, door stop and recovery. All poses
## and the two sole plants are Blender samples. Only the two global neck
## pivots must be converted back into R2 skeleton space during playback.
extends RefCounted
const B=preload("res://opening/cinema/story_beats.gd")
const TAKE:Animation=preload("res://opening/cinema/clips/D02_Leaving.res")
static func play(a,t:float)->void:
    var seconds:=B.clip_time(t)
    var frame:=seconds*30.
    if frame>=3138.0 and t<50.63:
        # Hold the last keyed sight line through the 07B cut.
        seconds=minf(seconds,3359./30.)
        (a.bones.Head as Node3D).global_basis=Basis(TAKE.rotation_track_interpolate(0,seconds))
        if frame>=3150.0:
            _track_hull(a,TAKE.rotation_track_interpolate(1,seconds))
        return
    # The hesitation ends with its own shot, not a frame into the exit.
    if frame>=3909.0 and frame<=4064.0 and t<71.374:
        (a.bones.Head as Node3D).global_basis=Basis(TAKE.rotation_track_interpolate(2,seconds))
        if frame>=3918.0 and frame<=4062.0:
            (a.bones.UpperArm_R as Node3D).global_basis=Basis(TAKE.rotation_track_interpolate(3,seconds))
        if frame>=3918.0 and frame<=4062.0:
            (a.bones.Forearm_R as Node3D).global_basis=Basis(TAKE.rotation_track_interpolate(4,seconds))
        if frame>=3918.0 and frame<=4062.0:
            (a.bones.Hand_R as Node3D).global_basis=Basis(TAKE.rotation_track_interpolate(5,seconds))
        return
    if frame>=5180.0 and frame<=5298.0:
        (a.bones.Waist as Node3D).global_position=TAKE.position_track_interpolate(6,seconds)
        (a.bones.Waist as Node3D).global_basis=Basis(TAKE.rotation_track_interpolate(7,seconds))
        (a.bones.Torso as Node3D).quaternion=TAKE.rotation_track_interpolate(8,seconds)
        (a.bones.Chest as Node3D).quaternion=TAKE.rotation_track_interpolate(9,seconds)
        (a.bones.Head as Node3D).global_basis=Basis(TAKE.rotation_track_interpolate(10,seconds))
        (a.bones.UpperArm_L as Node3D).quaternion=TAKE.rotation_track_interpolate(11,seconds)
        (a.bones.Thigh_R as Node3D).global_basis=Basis(TAKE.rotation_track_interpolate(12,seconds))
        (a.bones.LowerLeg_R as Node3D).quaternion=TAKE.rotation_track_interpolate(13,seconds)
        (a.bones.Foot_R as Node3D).global_basis=Basis(TAKE.rotation_track_interpolate(14,seconds))
        (a.bones.Thigh_L as Node3D).global_basis=Basis(TAKE.rotation_track_interpolate(15,seconds))
        (a.bones.LowerLeg_L as Node3D).quaternion=TAKE.rotation_track_interpolate(16,seconds)
        (a.bones.Foot_L as Node3D).global_basis=Basis(TAKE.rotation_track_interpolate(17,seconds))
        (a.bones.UpperArm_R as Node3D).global_basis=Basis(TAKE.rotation_track_interpolate(18,seconds))
        (a.bones.Forearm_R as Node3D).global_basis=Basis(TAKE.rotation_track_interpolate(19,seconds))
        (a.bones.Hand_R as Node3D).global_basis=Basis(TAKE.rotation_track_interpolate(20,seconds))
        return

static func _track_hull(a,look:Quaternion)->void:
    var skel:=a.partner.get_meta("sera_crate_rig") as Skeleton3D
    if skel==null:return
    var turn:=skel.find_bone("NeckYaw")
    var nod:=skel.find_bone("NeckPitch")
    if turn<0 or nod<0:return
    var carrier:=skel.global_transform*skel.get_bone_global_pose(skel.get_bone_parent(turn))
    var local:Basis=carrier.basis.orthonormalized().inverse()*Basis(look)
    var heading:=Basis(Vector3.UP,local.get_euler().y)
    skel.set_bone_pose_rotation(turn,heading.get_rotation_quaternion())
    skel.set_bone_pose_rotation(nod,(heading.inverse()*local).get_rotation_quaternion())
