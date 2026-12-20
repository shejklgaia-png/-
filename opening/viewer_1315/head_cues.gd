## Measured film-only motion takes. Replay uses authored orientation keys;
## no real-time aim, stateful damping or inherited chest roll correction.
## No position tracks; leave the collar/socket spacing, body and tracks alone.
extends RefCounted
const B=preload("res://opening/cinema/story_beats.gd")
const TAKE:Animation=preload("res://opening/cinema/clips/R335_FirmHeadTakes.tres")
const DOOR_RELEASE:Animation=preload("res://opening/cinema/clips/D02_DoorReleaseHead.tres")
const KNOT_SETTLE:Animation=preload("res://opening/cinema/clips/D03_KnotHeadSettle.tres")
const DEPARTURE_SETTLE:Animation=preload("res://opening/cinema/clips/D02_DepartureHeadSettle.tres")
const WALK_TO_REACH_GAZE:Animation=preload("res://opening/cinema/clips/D02_WalkToReachGaze.tres")
const SERA := {
    "02A":Vector2(14.52,15.13),
    "03A":Vector2(26.25,26.76),
    "04E":Vector2(87.09,87.77),
    "07D":Vector2(115.87,116.42),
    "09C":Vector2(122.12,122.76),
    "09D":Vector2(126.125,126.76),
    "10Choice":Vector2(130.18,130.55),
    "10CG":Vector2(131.92,132.35),
    "10C":Vector2(133.12,133.48),
    "10CR":Vector2(134.48,135.17),
    "10CX":Vector2(137.44,138.06),
    "10D":Vector2(140.54,141.07),
    "11A2R":Vector2(144.32,144.85),
    "11A3":Vector2(145.17,145.75),
    "11B":Vector2(149.7,151.1),
    "13Look":Vector2(169.29,171.13),
    "13PullDeck":Vector2(175.08,175.41),
    "13SetDeck":Vector2(179.1,179.8),
    "13BackToPile":Vector2(180.4,181.74),
    "13CarryBack":Vector2(185.63,186.247),
    "13Join":Vector2(186.29,187.36),
    "13Rise":Vector2(197.68,198.42),
    "13Home":Vector2(200.05,204.21),
}
const CRATE := {
    "04AC":Vector2(48.27,48.53),
    "04Pack":Vector2(85.03,85.44),
    "07B":Vector2(108.53,108.97),
    "07D":Vector2(115.89,116.33),
    "09A":Vector2(118.53,118.95),
}

static func apply(cut:String,t:float,cast)->void:
    if cut=="04E" and t>=34.812 and t<=34.900:
        (cast.bones.Head as Node3D).global_basis=Basis(DEPARTURE_SETTLE.rotation_track_interpolate(0,t))
        return
    # 02C ends on the return to the scrap table. Keep the rightward head
    # turn; remove the brief up-before-down rebound in the last step.
    if cut=="02C" and t>=16.199902 and t<=16.453334:
        (cast.bones.Head as Node3D).global_basis=Basis(WALK_TO_REACH_GAZE.rotation_track_interpolate(0,t))
        return
    if cut=="10C" and t>=71.478333346 and t<=71.578333354:
        (cast.bones.Head as Node3D).global_basis=Basis(DOOR_RELEASE.rotation_track_interpolate(0,t))
        return
    # 13Tie: keep the knot pose, eliminating only the helmet reverse flick.
    if cut=="13Tie" and t>=94.700000000 and t<=94.768750000:
        (cast.bones.Head as Node3D).global_basis=Basis(KNOT_SETTLE.rotation_track_interpolate(0,t))
        return
    if cut not in SERA and cut not in CRATE:return
    var seconds:=B.home_take_time(t)
    if SERA.has(cut):
        var bounds:Vector2=SERA[cut]
        if seconds>=bounds.x and seconds<=bounds.y:
            # Rotation was authored in scene coordinates to stabilize the
            # visor above the keyed shoulders. Keep its existing position.
            var head:Node3D=cast.bones.Head
            head.global_basis=Basis(TAKE.rotation_track_interpolate(0,seconds))
    if CRATE.has(cut):
        var bounds:Vector2=CRATE[cut]
        if seconds<bounds.x or seconds>bounds.y:return
        var rig:=cast.partner.get_meta("sera_crate_rig") as Skeleton3D
        if rig==null:return
        var yaw:=rig.find_bone("NeckYaw")
        var pitch:=rig.find_bone("NeckPitch")
        if yaw>=0:rig.set_bone_pose_rotation(yaw,TAKE.rotation_track_interpolate(1,seconds))
        if pitch>=0:rig.set_bone_pose_rotation(pitch,TAKE.rotation_track_interpolate(2,seconds))
