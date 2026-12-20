## Hand-keyed in Blender, including foot plants and gear movement, sampled on the film clock.
extends RefCounted
const TAKE:Animation=preload("res://opening/cinema/clips/Opening_Acting.res")
const SECTIONS:=[
    [0,183,[[72,"Chest",0]]],
    [0,185,[[18,"Waist",2],[19,"Waist",1],[20,"Thigh_L",1],[21,"LowerLeg_L",0],[22,"Foot_L",1],[23,"Thigh_R",1],[24,"LowerLeg_R",0],[25,"Foot_R",1]]],
    [0,190,[[73,"UpperArm_R",0],[74,"Forearm_R",0],[75,"Hand_R",0]]],
    [0,310,[[71,"Head",1]]],
    [190,310,[[76,"UpperArm_R",0],[77,"Forearm_R",0],[78,"Hand_R",0]]],
    [349,451,[[26,"Waist",2],[27,"Waist",1],[28,"Thigh_L",1],[29,"LowerLeg_L",0],[30,"Foot_L",1],[31,"Thigh_R",1],[32,"LowerLeg_R",0],[33,"Foot_R",1]]],
    [349,642,[[80,"Chest",0]]],
    [349,656,[[81,"UpperArm_R",0],[82,"Forearm_R",0],[83,"Hand_R",0]]],
    [349,753,[[79,"Head",1]]],
    [471,650,[[123,"Optic",4]]],
    [754,848,[[199,"ShoulderJointL",3],[200,"WristJointL",3],[209,"ShoulderJointR",3],[210,"WristJointR",3]]],
    [754,927,[[84,"Head",1],[86,"NeckYaw",3],[87,"NeckPitch",3]]],
    [771,914,[[88,"AntennaHingeL",3],[89,"AntennaHingeR",3]]],
    [790,928,[[85,"Chest",0]]],
    [928,1002,[[90,"Head",1],[91,"NeckYaw",3],[92,"NeckPitch",3],[93,"AntennaHingeL",3],[94,"AntennaHingeR",3],[201,"ShoulderJointL",3],[202,"WristJointL",3],[211,"ShoulderJointR",3],[212,"WristJointR",3]]],
    [1003,1402,[[95,"Head",1]]],
    [1403,1447,[[97,"NeckYaw",3],[98,"NeckPitch",3]]],
    [1403,1547,[[203,"ShoulderJointL",3],[204,"WristJointL",3],[213,"ShoulderJointR",3],[214,"WristJointR",3]]],
    [1403,1768,[[96,"Head",1]]],
    [1448,1547,[[99,"NeckYaw",3],[100,"NeckPitch",3],[103,"AntennaHingeL",3],[104,"AntennaHingeR",3]]],
    [1548,1768,[[101,"NeckYaw",3],[102,"NeckPitch",3],[205,"ShoulderJointL",3],[206,"WristJointL",3],[215,"ShoulderJointR",3],[216,"WristJointR",3]]],
    [1883,1923,[[105,"Head",1]]],
    [2418,2465,[[106,"Head",1],[107,"NeckYaw",3],[108,"NeckPitch",3],[109,"AntennaHingeL",3],[110,"AntennaHingeR",3]]],
    [2580,2718,[[111,"Head",1],[112,"UpperArm_R",0],[113,"Forearm_R",0],[114,"Hand_R",0],[115,"NeckYaw",3],[116,"NeckPitch",3]]],
    [2613,2718,[[34,"Thigh_L",1],[35,"LowerLeg_L",0],[36,"Foot_L",1],[37,"Thigh_R",1],[38,"LowerLeg_R",0],[39,"Foot_R",1]]],
    [2719,2989,[[118,"Chest",0],[219,"UpperArm_R",0],[220,"Hand_R",0]]],
    [2719,3017,[[119,"NeckYaw",3],[120,"NeckPitch",3],[121,"AntennaHingeL",3],[122,"AntennaHingeR",3]]],
    [2719,3087,[[117,"Head",1]]],
    [3017,3151,[[124,"Optic",4]]],
    [3362,3476,[[125,"WingL",4],[127,"WingR",4]]],
    [3362,3532,[[129,"Optic",4]]],
    [3362,3553,[[136,"NeckYaw",3],[137,"NeckPitch",3]]],
    [3362,3654,[[131,"Head",1]]],
    [3366,3554,[[144,"ShoulderJointL",3],[147,"ShoulderJointR",3]]],
    [3371,3553,[[138,"AntennaHingeL",3],[139,"AntennaHingeR",3]]],
    [3381,3532,[[40,"Waist",2],[41,"Thigh_L",1],[42,"LowerLeg_L",0],[43,"Foot_L",1],[44,"Thigh_R",1],[45,"LowerLeg_R",0],[46,"Foot_R",1]]],
    [3382,3532,[[132,"Chest",0],[133,"UpperArm_R",0],[134,"Forearm_R",0],[135,"Hand_R",0]]],
    [3533,3626,[[130,"Optic",4]]],
    [3553,3640,[[142,"AntennaHingeL",3],[143,"AntennaHingeR",3]]],
    [3554,3654,[[140,"NeckYaw",3],[141,"NeckPitch",3],[145,"ShoulderJointL",3],[146,"ElbowJointL",3],[148,"ShoulderJointR",3],[149,"ElbowJointR",3]]],
    [3655,3782,[[221,"UpperArm_R",0],[222,"Hand_R",0]]],
    [3655,3803,[[150,"Head",1]]],
    [3804,3870,[[151,"Head",1],[152,"NeckYaw",3],[153,"NeckPitch",3],[154,"AntennaHingeL",3],[155,"AntennaHingeR",3],[156,"ElbowJointL",3],[157,"ElbowJointR",3]]],
    [4062,4143,[[158,"Head",1]]],
    [4093,4143,[[223,"UpperArm_R",0],[224,"Hand_R",0]]],
    [4144,4280,[[159,"Head",1],[160,"Shoulder_L",0]]],
    [4144,4324,[[225,"UpperArm_R",0],[226,"Hand_R",0]]],
    [4281,4381,[[161,"Head",1]]],
    [4307,4381,[[162,"Thigh_L",0],[163,"LowerLeg_L",0]]],
    [4312,4379,[[164,"Thigh_R",0],[165,"LowerLeg_R",0]]],
    [4370,4448,[[126,"WingL",4],[128,"WingR",4]]],
    [4370,4490,[[170,"Optic",4]]],
    [4370,4530,[[168,"AntennaHingeL",3],[169,"AntennaHingeR",3]]],
    [4370,4547,[[166,"NeckYaw",3],[167,"NeckPitch",3]]],
    [4382,4417,[[227,"UpperArm_R",0],[228,"Hand_R",0]]],
    [4382,4655,[[171,"Head",1]]],
    [4418,4655,[[172,"UpperArm_R",0],[173,"Forearm_R",0],[174,"Hand_R",0]]],
    [4420,4655,[[175,"Chest",0]]],
    [4656,4851,[[176,"Head",1],[177,"Chest",0],[178,"Forearm_R",0]]],
    [4852,5000,[[181,"Platen",4]]],
    [4852,5040,[[180,"Optic",4]]],
    [4852,5053,[[229,"UpperArm_R",0],[230,"Hand_R",0]]],
    [4852,5099,[[179,"Head",1]]],
    [5100,5158,[[47,"Thigh_L",1],[48,"LowerLeg_L",0],[49,"Foot_L",1],[50,"Thigh_R",1],[51,"LowerLeg_R",0],[52,"Foot_R",1]]],
    [5100,5168,[[182,"Head",1],[183,"UpperArm_R",0],[184,"Forearm_R",0],[185,"Hand_R",0]]],
    [5100,5236,[[186,"AntennaHingeL",3],[187,"AntennaHingeR",3]]],
    [5240,5721,[[193,"NeckYaw",3],[194,"NeckPitch",3]]],
    [5293,5480,[[188,"Head",1],[231,"UpperArm_R",0],[232,"Hand_R",0]]],
    [5293,5481,[[53,"Thigh_L",1],[54,"LowerLeg_L",0],[55,"Foot_L",1],[56,"Thigh_R",1],[57,"LowerLeg_R",0],[58,"Foot_R",1]]],
    [5481,5543,[[4,"Waist",2],[5,"Waist",1],[12,"Torso",0],[13,"Chest",0],[15,"UpperArm_R",0],[16,"Forearm_R",0],[17,"Hand_R",0]]],
    [5481,5565,[[14,"Head",1]]],
    [5481,5584,[[6,"Thigh_L",1],[7,"LowerLeg_L",0],[8,"Foot_L",1],[9,"Thigh_R",1],[10,"LowerLeg_R",0],[11,"Foot_R",1]]],
    [5544,5721,[[233,"UpperArm_R",0],[234,"Hand_R",0]]],
    [5566,5721,[[189,"Head",1]]],
    [5584,5696,[[59,"Thigh_L",1],[60,"LowerLeg_L",0],[61,"Foot_L",1],[62,"Thigh_R",1],[63,"LowerLeg_R",0],[64,"Foot_R",1]]],
    [5722,5787,[[190,"Head",1],[235,"UpperArm_R",0],[236,"Hand_R",0]]],
    [5722,6225,[[195,"NeckYaw",3],[196,"NeckPitch",3]]],
    [5746,6225,[[197,"AntennaHingeL",3],[198,"AntennaHingeR",3]]],
    [5747,5910,[[207,"ShoulderJointL",3],[208,"WristJointL",3],[217,"ShoulderJointR",3],[218,"WristJointR",3]]],
    [5788,5959,[[191,"Head",1],[237,"UpperArm_R",0],[238,"Hand_R",0]]],
    [5960,6225,[[192,"Head",1],[239,"UpperArm_R",0],[240,"Hand_R",0]]],
    [6008,6225,[[65,"Thigh_L",1],[66,"LowerLeg_L",0],[67,"Foot_L",1],[68,"Thigh_R",1],[69,"LowerLeg_R",0],[70,"Foot_R",1]]],
]

static func carrier(at:float)->Transform3D:
    return Transform3D(Basis(TAKE.rotation_track_interpolate(0,at)),TAKE.position_track_interpolate(1,at))

static func tray(at:float)->Vector3:
    return TAKE.position_track_interpolate(2,at)

static func clamp_gap(at:float)->float:
    return TAKE.position_track_interpolate(3,at).x

static func play(cast,at:float)->void:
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
