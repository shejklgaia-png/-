## Hand-keyed in Blender, including foot plants and gear movement, sampled on the film clock.
extends RefCounted
const TAKE:Animation=preload("res://opening/cinema/clips/Opening_Acting.res")
# Rescue from the doorway through hand-off is already authored as one
# continuous D02 performance. Leave its grip, legs and gaze on the base take.
const SECTIONS:=[
    [0,183,[[70,"Chest",0]]],
    [0,185,[[16,"Waist",2],[17,"Waist",1],[18,"Thigh_L",1],[19,"LowerLeg_L",0],[20,"Foot_L",1],[21,"Thigh_R",1],[22,"LowerLeg_R",0],[23,"Foot_R",1]]],
    [0,190,[[71,"UpperArm_R",0],[72,"Forearm_R",0],[73,"Hand_R",0]]],
    [0,310,[[69,"Head",1]]],
    [190,310,[[74,"UpperArm_R",0],[75,"Forearm_R",0],[76,"Hand_R",0]]],
    [349,451,[[24,"Waist",2],[25,"Waist",1],[26,"Thigh_L",1],[27,"LowerLeg_L",0],[28,"Foot_L",1],[29,"Thigh_R",1],[30,"LowerLeg_R",0],[31,"Foot_R",1]]],
    [349,642,[[78,"Chest",0]]],
    [349,656,[[79,"UpperArm_R",0],[80,"Forearm_R",0],[81,"Hand_R",0]]],
    [349,753,[[77,"Head",1]]],
    [471,650,[[121,"Optic",4]]],
    [754,848,[[181,"ShoulderJointL",3],[182,"WristJointL",3],[191,"ShoulderJointR",3],[192,"WristJointR",3]]],
    [754,927,[[82,"Head",1],[84,"NeckYaw",3],[85,"NeckPitch",3]]],
    [771,914,[[86,"AntennaHingeL",3],[87,"AntennaHingeR",3]]],
    [790,928,[[83,"Chest",0]]],
    [928,1002,[[88,"Head",1],[89,"NeckYaw",3],[90,"NeckPitch",3],[91,"AntennaHingeL",3],[92,"AntennaHingeR",3],[183,"ShoulderJointL",3],[184,"WristJointL",3],[193,"ShoulderJointR",3],[194,"WristJointR",3]]],
    [1003,1402,[[93,"Head",1]]],
    [1403,1447,[[95,"NeckYaw",3],[96,"NeckPitch",3]]],
    [1403,1547,[[185,"ShoulderJointL",3],[186,"WristJointL",3],[195,"ShoulderJointR",3],[196,"WristJointR",3]]],
    [1403,1768,[[94,"Head",1]]],
    [1448,1547,[[97,"NeckYaw",3],[98,"NeckPitch",3],[101,"AntennaHingeL",3],[102,"AntennaHingeR",3]]],
    [1548,1768,[[99,"NeckYaw",3],[100,"NeckPitch",3],[187,"ShoulderJointL",3],[188,"WristJointL",3],[197,"ShoulderJointR",3],[198,"WristJointR",3]]],
    [1883,1923,[[103,"Head",1]]],
    [2418,2465,[[104,"Head",1],[105,"NeckYaw",3],[106,"NeckPitch",3],[107,"AntennaHingeL",3],[108,"AntennaHingeR",3]]],
    [2580,2718,[[109,"Head",1],[110,"UpperArm_R",0],[111,"Forearm_R",0],[112,"Hand_R",0],[113,"NeckYaw",3],[114,"NeckPitch",3]]],
    [2613,2718,[[32,"Thigh_L",1],[33,"LowerLeg_L",0],[34,"Foot_L",1],[35,"Thigh_R",1],[36,"LowerLeg_R",0],[37,"Foot_R",1]]],
    [2719,2989,[[116,"Chest",0],[201,"UpperArm_R",0],[202,"Hand_R",0]]],
    [2719,3017,[[117,"NeckYaw",3],[118,"NeckPitch",3],[119,"AntennaHingeL",3],[120,"AntennaHingeR",3]]],
    [2719,3087,[[115,"Head",1]]],
    [3017,3150.45,[[122,"Optic",4]]],    # to the cut, 07B: from there the lens looks out of it
    [3362,3476,[[123,"WingL",4],[125,"WingR",4]]],
    [3362,3532,[[127,"Optic",4]]],
    [3362,3553,[[134,"NeckYaw",3],[135,"NeckPitch",3]]],
    [3362,3654,[[129,"Head",1]]],
    [3366,3554,[[142,"ShoulderJointL",3],[145,"ShoulderJointR",3]]],
    [3371,3553,[[136,"AntennaHingeL",3],[137,"AntennaHingeR",3]]],
    [3381,3532,[[38,"Waist",2],[39,"Thigh_L",1],[40,"LowerLeg_L",0],[41,"Foot_L",1],[42,"Thigh_R",1],[43,"LowerLeg_R",0],[44,"Foot_R",1]]],
    [3382,3532,[[130,"Chest",0],[131,"UpperArm_R",0],[132,"Forearm_R",0],[133,"Hand_R",0]]],
    [3533,3626,[[128,"Optic",4]]],
    [3553,3640,[[140,"AntennaHingeL",3],[141,"AntennaHingeR",3]]],
    [3554,3654,[[138,"NeckYaw",3],[139,"NeckPitch",3],[143,"ShoulderJointL",3],[144,"ElbowJointL",3],[146,"ShoulderJointR",3],[147,"ElbowJointR",3]]],
    [3655,3782,[[203,"UpperArm_R",0],[204,"Hand_R",0]]],
    [3655,3803,[[148,"Head",1]]],
    [3804,3870,[[149,"Head",1],[150,"NeckYaw",3],[151,"NeckPitch",3],[152,"AntennaHingeL",3],[153,"AntennaHingeR",3],[154,"ElbowJointL",3],[155,"ElbowJointR",3]]],
    [4370,4448,[[124,"WingL",4],[126,"WingR",4]]],
    [4370,4490,[[160,"Optic",4]]],
    [4370,4530,[[158,"AntennaHingeL",3],[159,"AntennaHingeR",3]]],
    [4370,4547,[[156,"NeckYaw",3],[157,"NeckPitch",3]]],
    [4852,5000,[[163,"Platen",4]]],
    [4852,5040,[[162,"Optic",4]]],
    [4852,5053,[[205,"UpperArm_R",0],[206,"Hand_R",0]]],
    [4852,5099,[[161,"Head",1]]],
    [5100,5158,[[45,"Thigh_L",1],[46,"LowerLeg_L",0],[47,"Foot_L",1],[48,"Thigh_R",1],[49,"LowerLeg_R",0],[50,"Foot_R",1]]],
    [5100,5168,[[164,"Head",1],[165,"UpperArm_R",0],[166,"Forearm_R",0],[167,"Hand_R",0]]],
    [5100,5236,[[168,"AntennaHingeL",3],[169,"AntennaHingeR",3]]],
    [5240,5721,[[175,"NeckYaw",3],[176,"NeckPitch",3]]],
    [5293,5480,[[170,"Head",1],[207,"UpperArm_R",0],[208,"Hand_R",0]]],
    [5293,5481,[[51,"Thigh_L",1],[52,"LowerLeg_L",0],[53,"Foot_L",1],[54,"Thigh_R",1],[55,"LowerLeg_R",0],[56,"Foot_R",1]]],
    [5481,5543,[[2,"Waist",2],[3,"Waist",1],[10,"Torso",0],[11,"Chest",0],[13,"UpperArm_R",0],[14,"Forearm_R",0],[15,"Hand_R",0]]],
    [5481,5565,[[12,"Head",1]]],
    [5481,5584,[[4,"Thigh_L",1],[5,"LowerLeg_L",0],[6,"Foot_L",1],[7,"Thigh_R",1],[8,"LowerLeg_R",0],[9,"Foot_R",1]]],
    [5544,5721,[[209,"UpperArm_R",0],[210,"Hand_R",0]]],
    [5566,5721,[[171,"Head",1]]],
    [5584,5696,[[57,"Thigh_L",1],[58,"LowerLeg_L",0],[59,"Foot_L",1],[60,"Thigh_R",1],[61,"LowerLeg_R",0],[62,"Foot_R",1]]],
    [5722,5787,[[172,"Head",1],[211,"UpperArm_R",0],[212,"Hand_R",0]]],
    [5722,6225,[[177,"NeckYaw",3],[178,"NeckPitch",3]]],
    [5746,6225,[[179,"AntennaHingeL",3],[180,"AntennaHingeR",3]]],
    [5747,5910,[[189,"ShoulderJointL",3],[190,"WristJointL",3],[199,"ShoulderJointR",3],[200,"WristJointR",3]]],
    [5788,5959,[[173,"Head",1],[213,"UpperArm_R",0],[214,"Hand_R",0]]],
    [5960,6225,[[174,"Head",1],[215,"UpperArm_R",0],[216,"Hand_R",0]]],
    [6008,6225,[[63,"Thigh_L",1],[64,"LowerLeg_L",0],[65,"Foot_L",1],[66,"Thigh_R",1],[67,"LowerLeg_R",0],[68,"Foot_R",1]]],
]

const RELEASE_FRAME:=3557
const CARRIER_TRACK:=217

static func scatter(art,at:float)->void:
    var index:=CARRIER_TRACK
    for node:Node3D in [art.supply,art.case_b,art.welder,art.slivers[0],art.slivers[1]]:
        var orientation:=TAKE.rotation_track_interpolate(index+1,at)
        node.global_transform=Transform3D(Basis(orientation),TAKE.position_track_interpolate(index,at))
        index+=2

static func tray(at:float)->Vector3:
    return TAKE.position_track_interpolate(0,at)

static func clamp_gap(at:float)->float:
    return TAKE.position_track_interpolate(1,at).x

## machine_only: the two of them are played by a take, the collector is not.
static func play(cast,at:float,machine_only:=false)->void:
    var frame:=at*30.
    var has_look:=false
    var look:=Quaternion.IDENTITY
    var rig:Skeleton3D=cast.partner.get_meta("sera_crate_rig")
    for section in SECTIONS:
        if frame<section[0]-.02:break
        if frame>=section[1]+.98:continue
        for channel in section[2]:
            var index:int=channel[0]
            var key:StringName=channel[1]
            var mode:int=channel[2]
            if machine_only and mode!=4:continue
            if mode==2:
                (cast.bones[key] as Node3D).global_position=TAKE.position_track_interpolate(index,at)
                continue
            var q:=TAKE.rotation_track_interpolate(index,at)
            if key==&"Head":
                has_look=true
                look=q
                continue
            match mode:
                0:(cast.bones[key] as Node3D).quaternion=q
                1:(cast.bones[key] as Node3D).global_basis=Basis(q)
                3:rig.set_bone_pose_rotation(rig.find_bone(key),q)
                4:(cast.joints[key] as Node3D).quaternion=q
    if has_look:(cast.bones.Head as Node3D).global_basis=Basis(look)
