## Opening only. Local D02 FK animation authored in Blender (30 fps master).
## The interval list skips untouched bones. Endpoints equal the neighbouring
## performance so seeking a single cut never depends on the previous frame.
extends RefCounted
const ACT:Animation=preload("res://opening/cinema/clips/D02_OpeningActs.tres")
const SECTIONS := [
    [226,278,[
        [0,&"Forearm_R",226,274,true],
        [1,&"Hand_R",228,278,true],
    ]],
    [318,401,[
        [2,&"Head",318,401,true],
    ]],
    [1769,1882,[
        [3,&"Head",1769,1882,true],
    ]],
    [1925,1997,[
        [4,&"Head",1925,1997,true],
    ]],
    [2151,2262,[
        [5,&"Head",2151,2262,true],
    ]],
    [2419,2464,[
        [6,&"Head",2419,2464,true],
    ]],
    [3686,3775,[
        [7,&"Head",3686,3775,true],
    ]],
    [3784,3803,[
        [8,&"Head",3784,3803,true],
        [9,&"Main",3787,3798,false],
        [10,&"Waist",3787,3798,true],
        [11,&"Torso",3787,3798,true],
        [12,&"Chest",3787,3798,true],
        [53,&"Waist",3787,3797,false],
    ]],
    [3874,3912,[
        [33,&"Head",3874,3912,true],
        [29,&"Shoulder_R",3894,3904,true],
        [13,&"Waist",3895,3903,true],
        [14,&"Torso",3895,3903,true],
        [15,&"Chest",3895,3903,true],
        [16,&"Neck",3895,3903,true],
        [17,&"Thigh_L",3895,3903,true],
        [18,&"Thigh_R",3895,3903,true],
        [19,&"LowerLeg_L",3895,3903,true],
        [20,&"LowerLeg_R",3895,3903,true],
        [21,&"Foot_L",3895,3903,true],
        [22,&"Foot_R",3895,3903,true],
        [23,&"Shoulder_L",3895,3903,true],
        [24,&"UpperArm_L",3895,3903,true],
        [25,&"Forearm_L",3895,3903,true],
        [26,&"Hand_L",3895,3903,true],
        [27,&"Waist",3895,3903,false],
        [28,&"Rig",3895,3903,false],
        [30,&"UpperArm_R",3895,3905,true],
        [31,&"Forearm_R",3896,3906,true],
        [32,&"Hand_R",3896,3906,true],
    ]],
    [3936,4003,[
        [34,&"Head",3936,4003,true],
    ]],
    [4039,4167,[
        [36,&"UpperArm_L",4039,4059,true],
        [37,&"Forearm_L",4039,4059,true],
        [38,&"Hand_L",4039,4058,true],
        [35,&"Shoulder_L",4040,4058,true],
        [39,&"Hand_R",4057,4167,true],
    ]],
    [4375,4486,[
        [40,&"UpperArm_L",4375,4486,true],
        [41,&"Forearm_L",4376,4476,true],
        [43,&"Head",4376,4479,true],
        [42,&"Hand_L",4395,4472,true],
        [44,&"Shoulder_L",4420,4480,true],
    ]],
    [4901,5007,[
        [45,&"Shoulder_R",4901,4989,true],
        [47,&"Head",4910,5007,true],
        [46,&"Forearm_R",4922,4998,true],
    ]],
    [5079,5134,[
        [48,&"Head",5079,5134,true],
        [49,&"Foot_L",5103,5118,true],
    ]],
    [5602,5619,[
        [50,&"Foot_R",5602,5619,true],
        [51,&"Foot_L",5603,5618,true],
    ]],
    [5926,5986,[
        [52,&"Head",5926,5986,true],
    ]],
]
static func play(cast,seconds:float,screening_take:bool)->void:
    var frame:=seconds*30.0
    for section:Array in SECTIONS:
        if frame<section[0]:return
        if frame>section[1]:continue
        # Only the alternate running take uses the long release from pickup.
        if not screening_take and frame>=4039.0 and frame<=4167.0:return
        for track:Array in section[2]:
            if frame<track[2] or frame>track[3]:continue
            var name:StringName=track[1]
            var part:Node3D
            if name==&"Main":part=cast.player
            elif name==&"Rig":part=cast.rig
            else:part=cast.bones[name]
            if track[4]:
                part.quaternion=ACT.rotation_track_interpolate(track[0],seconds)
            else:
                part.position=ACT.position_track_interpolate(track[0],seconds)
        return
