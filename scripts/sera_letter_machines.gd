extends RefCounted
## 三面図の原画から起こした機体群（原画の札 B・C・F・G・H・I・J）の表。
## 骨の位置・握り・組み合わせの寄せ・足裏を1か所に置き、各スクリプトは機体名ではなくこの表を引く。
## 単位はm。左が-X、前が-Z。腰の骨は腰の継ぎ目の0.15m下で、ほかの機体と同じ。
const IDS := ["HWK", "DOM", "GRN", "RIN", "VAL", "OBS", "SND", "SWF"]
const PACKS := ["RIN", "SND", "SWF"]

const BIND := {
    # 蒼鷹機（B）
    "HWK": {
        "torso": {"Torso": Vector3(0.0, 0.15, -0.066), "Chest": Vector3(0.0, 0.1848, 0.0), "Neck": Vector3(0.0, 0.22, 0.0484)},
        "arms": {"Forearm_L": Vector3(-0.253, 0.0, 0.0), "Forearm_R": Vector3(0.253, 0.0, 0.0), "Hand_L": Vector3(-0.3058, 0.0, 0.0), "Hand_R": Vector3(0.3058, 0.0, 0.0)},
        "legs": {"Waist": Vector3(0.0, 1.181, 0.0), "Thigh_L": Vector3(-0.1243, 0.0378, 0.0154), "Thigh_R": Vector3(0.1243, 0.0378, 0.0154),
            "LowerLeg_L": Vector3(0.0, -0.4268, -0.0198), "LowerLeg_R": Vector3(0.0, -0.4268, -0.0198), "Foot_L": Vector3(0.0, -0.5566, 0.0198), "Foot_R": Vector3(0.0, -0.5566, 0.0198)},
        "shoulder": {"Shoulder_L": Vector3(-0.2277, 0.154, 0.0924), "Shoulder_R": Vector3(0.2277, 0.154, 0.0924), "UpperArm_L": Vector3(0.0, 0.0, 0.0), "UpperArm_R": Vector3(0.0, 0.0, 0.0)},
    },
    # 白陶機（C）
    "DOM": {
        "torso": {"Torso": Vector3(0.0, 0.15, -0.0436), "Chest": Vector3(0.0, 0.16132, 0.00872), "Neck": Vector3(0.0, 0.24852, 0.03052)},
        "arms": {"Forearm_L": Vector3(-0.25724, 0.0, 0.0), "Forearm_R": Vector3(0.25724, 0.0, 0.0), "Hand_L": Vector3(-0.31174, 0.0, 0.0), "Hand_R": Vector3(0.31174, 0.0, 0.0)},
        "legs": {"Waist": Vector3(0.0, 1.15146, 0.0), "Thigh_L": Vector3(-0.17549, 0.041, 0.0), "Thigh_R": Vector3(0.17549, 0.041, 0.0),
            "LowerLeg_L": Vector3(0.0, -0.44472, -0.00218), "LowerLeg_R": Vector3(0.0, -0.44472, -0.00218), "Foot_L": Vector3(0.0, -0.54718, 0.00218), "Foot_R": Vector3(0.0, -0.54718, 0.00218)},
        "shoulder": {"Shoulder_L": Vector3(-0.33245, 0.13734, 0.06322), "Shoulder_R": Vector3(0.33245, 0.13734, 0.06322), "UpperArm_L": Vector3(0.0, 0.0, 0.0), "UpperArm_R": Vector3(0.0, 0.0, 0.0)},
    },
    "GRN": {
        "torso": {"Torso": Vector3(0.00000, 0.15000, -0.02460), "Chest": Vector3(0.00000, 0.16728, 0.00738), "Neck": Vector3(0.00000, 0.32472, 0.00984)},
        "arms": {"Forearm_L": Vector3(-0.26274, 0.00000, 0.00000), "Forearm_R": Vector3(0.26274, 0.00000, 0.00000), "Hand_L": Vector3(-0.33169, 0.00000, 0.00000), "Hand_R": Vector3(0.33169, 0.00000, 0.00000)},
        "legs": {"Waist": Vector3(0.00000, 1.19070, 0.00000), "Thigh_L": Vector3(-0.19680, -0.01974, 0.03198), "Thigh_R": Vector3(0.19680, -0.01974, 0.03198),
            "LowerLeg_L": Vector3(-0.00000, -0.35890, 0.00000), "LowerLeg_R": Vector3(0.00000, -0.35890, 0.00000), "Foot_L": Vector3(-0.00000, -0.61634, 0.00000), "Foot_R": Vector3(0.00000, -0.61634, 0.00000)},
        "shoulder": {"Shoulder_L": Vector3(-0.32964, 0.18450, 0.05904), "Shoulder_R": Vector3(0.32964, 0.18450, 0.05904), "UpperArm_L": Vector3(0.00000, 0.00000, 0.00000), "UpperArm_R": Vector3(0.00000, 0.00000, 0.00000)},
    },
    # 双輪機（F）
    "RIN": {
        "torso": {"Torso": Vector3(0.0, 0.15, -0.021), "Chest": Vector3(0.0, 0.1554, -0.021), "Neck": Vector3(0.0, 0.2436, 0.0672)},
        "arms": {"Forearm_L": Vector3(-0.2436, 0.0, 0.0), "Forearm_R": Vector3(0.2436, 0.0, 0.0), "Hand_L": Vector3(-0.2877, 0.0, 0.0), "Hand_R": Vector3(0.2877, 0.0, 0.0)},
        "legs": {"Waist": Vector3(0.0, 1.152, 0.0), "Thigh_L": Vector3(-0.126, 0.024, 0.0105), "Thigh_R": Vector3(0.126, 0.024, 0.0105),
            "LowerLeg_L": Vector3(0.0, -0.41475, 0.0168), "LowerLeg_R": Vector3(0.0, -0.41475, 0.0168), "Foot_L": Vector3(0.0, -0.47145, -0.0168), "Foot_R": Vector3(0.0, -0.47145, -0.0168)},
        "shoulder": {"Shoulder_L": Vector3(-0.2541, 0.1701, 0.0777), "Shoulder_R": Vector3(0.2541, 0.1701, 0.0777), "UpperArm_L": Vector3(0.0, 0.0, 0.0), "UpperArm_R": Vector3(0.0, 0.0, 0.0)},
    },
    # 白翼機（G）
    "VAL": {
        "torso": {"Torso": Vector3(0.0, 0.15, -0.0308), "Chest": Vector3(0.0, 0.1716, 0.0044), "Neck": Vector3(0.0, 0.2112, 0.0176)},
        "arms": {"Forearm_L": Vector3(-0.20592, 0.0, 0.0), "Forearm_R": Vector3(0.20592, 0.0, 0.0), "Hand_L": Vector3(-0.32648, 0.0, 0.0), "Hand_R": Vector3(0.32648, 0.0, 0.0)},
        "legs": {"Waist": Vector3(0.0, 1.2184, 0.0), "Thigh_L": Vector3(-0.121, -0.0018, 0.0264), "Thigh_R": Vector3(0.121, -0.0018, 0.0264),
            "LowerLeg_L": Vector3(0.0, -0.3916, -0.0198), "LowerLeg_R": Vector3(0.0, -0.3916, -0.0198), "Foot_L": Vector3(0.0, -0.5434, 0.0198), "Foot_R": Vector3(0.0, -0.5434, 0.0198)},
        "shoulder": {"Shoulder_L": Vector3(-0.2134, 0.1276, 0.0484), "Shoulder_R": Vector3(0.2134, 0.1276, 0.0484), "UpperArm_L": Vector3(0.0, 0.0, 0.0), "UpperArm_R": Vector3(0.0, 0.0, 0.0)},
    },
    # 紫晶機（H）
    "OBS": {
        "torso": {"Torso": Vector3(0.0, 0.15, -0.02925), "Chest": Vector3(0.0, 0.1575, 0.0), "Neck": Vector3(0.0, 0.21375, 0.0135)},
        "arms": {"Forearm_L": Vector3(-0.216, 0.0, 0.0), "Forearm_R": Vector3(0.216, 0.0, 0.0), "Hand_L": Vector3(-0.32175, 0.0, 0.0), "Hand_R": Vector3(0.32175, 0.0, 0.0)},
        "legs": {"Waist": Vector3(0.0, 1.263, 0.0), "Thigh_L": Vector3(-0.136125, -0.039, 0.03375), "Thigh_R": Vector3(0.136125, -0.039, 0.03375),
            "LowerLeg_L": Vector3(0.0, -0.3915, -0.021375), "LowerLeg_R": Vector3(0.0, -0.3915, -0.021375), "Foot_L": Vector3(0.0, -0.495, 0.021375), "Foot_R": Vector3(0.0, -0.495, 0.021375)},
        "shoulder": {"Shoulder_L": Vector3(-0.253125, 0.13275, 0.07875), "Shoulder_R": Vector3(0.253125, 0.13275, 0.07875), "UpperArm_L": Vector3(0.0, 0.0, 0.0), "UpperArm_R": Vector3(0.0, 0.0, 0.0)},
    },
    # 蒼響機（I）
    "SND": {
        "torso": {"Torso": Vector3(0.0, 0.15, -0.0215), "Chest": Vector3(0.0, 0.1634, 0.0086), "Neck": Vector3(0.0, 0.2322, 0.0473)},
        "arms": {"Forearm_L": Vector3(-0.2623, 0.0, 0.0), "Forearm_R": Vector3(0.2623, 0.0, 0.0), "Hand_L": Vector3(-0.3053, 0.0, 0.0), "Hand_R": Vector3(0.3053, 0.0, 0.0)},
        "legs": {"Waist": Vector3(0.0, 1.16795, 0.0), "Thigh_L": Vector3(-0.12685, 0.0253, 0.0), "Thigh_R": Vector3(0.12685, 0.0253, 0.0),
            "LowerLeg_L": Vector3(0.0, -0.3913, 0.0), "LowerLeg_R": Vector3(0.0, -0.3913, 0.0), "Foot_L": Vector3(0.0, -0.60845, 0.0), "Foot_R": Vector3(0.0, -0.60845, 0.0)},
        "shoulder": {"Shoulder_L": Vector3(-0.2064, 0.1677, 0.0602), "Shoulder_R": Vector3(0.2064, 0.1677, 0.0602), "UpperArm_L": Vector3(0.0, 0.0, 0.0), "UpperArm_R": Vector3(0.0, 0.0, 0.0)},
    },
    # 橙翼機（J）
    "SWF": {
        "torso": {"Torso": Vector3(0.0, 0.15, -0.07264), "Chest": Vector3(0.0, 0.18614, -0.00908), "Neck": Vector3(0.0, 0.22246, 0.07491)},
        "arms": {"Forearm_L": Vector3(-0.22927, 0.0, 0.0), "Forearm_R": Vector3(0.22927, 0.0, 0.0), "Hand_L": Vector3(-0.28148, 0.0, 0.0), "Hand_R": Vector3(0.28148, 0.0, 0.0)},
        "legs": {"Waist": Vector3(0.0, 1.22335, 0.0), "Thigh_L": Vector3(-0.110095, 0.00926, 0.0), "Thigh_R": Vector3(0.110095, 0.00926, 0.0),
            "LowerLeg_L": Vector3(0.0, -0.407465, 0.001135), "LowerLeg_R": Vector3(0.0, -0.407465, 0.001135), "Foot_L": Vector3(0.0, -0.555015, -0.001135), "Foot_R": Vector3(0.0, -0.555015, -0.001135)},
        "shoulder": {"Shoulder_L": Vector3(-0.164575, 0.12939, 0.11577), "Shoulder_R": Vector3(0.164575, 0.12939, 0.11577), "UpperArm_L": Vector3(0.0, 0.0, 0.0), "UpperArm_R": Vector3(0.0, 0.0, 0.0)},
    },
}

## 膝・肘・腹部・追従装甲（sera_split_joints.gd の PROFILES と同じ形）
const SPLIT := {
    "HWK": {
        "elbow": {"near": Vector3(0.0264, 0.0, 0.0), "far": Vector3(-0.0264, 0.0, 0.0), "share": [0.5, 0.5]},
        "knee": {"near": Vector3(0.0, 0.0374, -0.0022), "far": Vector3(0.0, -0.0374, 0.0022), "share": [0.5, 0.5]},
        "shoulder_armor": {"share": [0.5], "hang": 78.0, "stray": 0.5},
        "knee_armor": {"near": Vector3(0.0, 0.0374, -0.0022), "share": [0.5], "tuck": Vector3(0.0, 0.0, 0.0)},
        "abdomen": {"pivots": [Vector3(0.0, 0.15, -0.066), Vector3(0.0, 0.2314, -0.0682), Vector3(0.0, 0.3348, -0.066)],
            "stages": [[0.3, 0.3], [0.3, 0.3], [0.4, 0.4]]},
    },
    "DOM": {
        "elbow": {"near": Vector3(0.02616, 0.0, 0.0), "far": Vector3(-0.02616, 0.0, 0.0), "share": [0.5, 0.5]},
        "knee": {"near": Vector3(0.0, 0.03924, -0.00654), "far": Vector3(0.0, -0.03924, 0.00654), "share": [0.5, 0.5]},
        "shoulder_armor": {"share": [0.5], "hang": 78.0, "stray": 0.5},
        "knee_armor": {"near": Vector3(0.0, 0.03924, -0.00654), "share": [0.5], "tuck": Vector3(0.0, 0.0, 0.0349)},
        "hip_armor": {"near": Vector3(-0.21473, 0.08024, 0.01744), "share": [0.72], "aside": 0.75, "flare": 0.14},
        "abdomen": {"pivots": [Vector3(0.0, 0.15, -0.0436), Vector3(0.0, 0.22412, -0.04796), Vector3(0.0, 0.31132, -0.03488)],
            "stages": [[0.3, 0.3], [0.3, 0.3], [0.4, 0.4]]},
    },
    "GRN": {
        "elbow": {"near": Vector3(0.024, 0.0, 0.0), "far": Vector3(-0.024, 0.0, 0.0), "share": [0.5, 0.5]},
        "knee": {"near": Vector3(0.0, 0.036, -0.006), "far": Vector3(0.0, -0.036, 0.006), "share": [0.5, 0.5]},
        "shoulder_armor": {"share": [0.5], "hang": 69.7, "stray": 0.5},
        "knee_armor": {"near": Vector3(0.0, 0.036, -0.006), "share": [0.5], "tuck": Vector3(0.0, 0.0, 0.075)},
        "hip_armor": {"near": Vector3(-0.29028, 0.08850, 0.06150), "share": [0.72], "aside": 0.75, "flare": 0.14},
        "abdomen": {"pivots": [Vector3(0.00000, 0.15000, -0.02460), Vector3(0.00000, 0.23118, -0.02706), Vector3(0.00000, 0.31728, -0.01722)],
            "stages": [[0.3, 0.3], [0.3, 0.3], [0.4, 0.4]]},
    },
    "RIN": {
        "elbow": {"near": Vector3(0.0252, 0.0, 0.0), "far": Vector3(-0.0252, 0.0, 0.0), "share": [0.5, 0.5]},
        "knee": {"near": Vector3(0.0, 0.03675, -0.0042), "far": Vector3(0.0, -0.03675, 0.0042), "share": [0.5, 0.5]},
        "shoulder_armor": {"share": [0.5], "hang": 78.0, "stray": 0.5},
        "knee_armor": {"near": Vector3(0.0, 0.03675, -0.0042), "share": [0.5], "tuck": Vector3(0.0, 0.0, 0.0336)},
        "abdomen": {"pivots": [Vector3(0.0, 0.15, -0.021), Vector3(0.0, 0.2214, -0.0525), Vector3(0.0, 0.3054, -0.042)],
            "stages": [[0.3, 0.3], [0.3, 0.3], [0.4, 0.4]]},
    },
    "VAL": {
        "elbow": {"near": Vector3(0.0253, 0.0, 0.0), "far": Vector3(-0.0253, 0.0, 0.0), "share": [0.5, 0.5]},
        "knee": {"near": Vector3(0.0, 0.0418, -0.0066), "far": Vector3(0.0, -0.0418, 0.0066), "share": [0.5, 0.5]},
        "shoulder_armor": {"share": [0.5], "hang": 78.0, "stray": 0.5},
        "knee_armor": {"near": Vector3(0.0, 0.0418, -0.0066), "share": [0.5], "tuck": Vector3(0.0, 0.0, 0.0246)},
        "hip_armor": {"near": Vector3(-0.1254, 0.172, -0.0132), "share": [0.72], "aside": 0.75, "flare": 0.14, "front": Vector3(0.0, 0.0, 0.0), "front_share": 0.8, "front_push": 0.055},
        "abdomen": {"pivots": [Vector3(0.0, 0.15, -0.0308), Vector3(0.0, 0.238, -0.044), Vector3(0.0, 0.3216, -0.0264)],
            "stages": [[0.3, 0.3], [0.3, 0.3], [0.4, 0.4]]},
    },
    "OBS": {
        "elbow": {"near": Vector3(0.027, 0.0, 0.0), "far": Vector3(-0.027, 0.0, 0.0), "share": [0.5, 0.5]},
        "knee": {"near": Vector3(0.0, 0.0405, 0.001125), "far": Vector3(0.0, -0.0405, -0.001125), "share": [0.5, 0.5]},
        "shoulder_armor": {"share": [0.5], "hang": 78.0, "stray": 0.5},
        "knee_armor": {"near": Vector3(0.0, 0.0405, 0.001125), "share": [0.5], "tuck": Vector3(0.0, 0.0, 0.036)},
        "hip_armor": {"near": Vector3(-0.140625, 0.15, 0.00675), "share": [0.72], "aside": 0.75, "flare": 0.14},
        "abdomen": {"pivots": [Vector3(0.0, 0.15, -0.02925), Vector3(0.0, 0.222, -0.03375), Vector3(0.0, 0.3075, -0.02925)],
            "stages": [[0.3, 0.3], [0.3, 0.3], [0.4, 0.4]]},
    },
    "SND": {
        "elbow": {"near": Vector3(0.0215, 0.0, 0.0), "far": Vector3(-0.0215, 0.0, 0.0), "share": [0.5, 0.5]},
        "knee": {"near": Vector3(0.0, 0.04085, -0.02365), "far": Vector3(0.0, -0.04085, 0.02365), "share": [0.5, 0.5]},
        "shoulder_armor": {"share": [0.5], "hang": 78.0, "stray": 0.5},
        "knee_armor": {"near": Vector3(0.0, 0.04085, -0.02365), "share": [0.5], "tuck": Vector3(0.0, 0.0, 0.0176)},
        "abdomen": {"pivots": [Vector3(0.0, 0.15, -0.0215), Vector3(0.0, 0.2274, -0.0258), Vector3(0.0, 0.3134, -0.0129)],
            "stages": [[0.3, 0.3], [0.3, 0.3], [0.4, 0.4]]},
    },
    "SWF": {
        "elbow": {"near": Vector3(0.0227, 0.0, 0.0), "far": Vector3(-0.0227, 0.0, 0.0), "share": [0.5, 0.5]},
        "knee": {"near": Vector3(0.0, 0.039725, -0.007945), "far": Vector3(0.0, -0.039725, 0.007945), "share": [0.5, 0.5]},
        "shoulder_armor": {"share": [0.5], "hang": 78.0, "stray": 0.5},
        "knee_armor": {"near": Vector3(0.0, 0.039725, -0.007945), "share": [0.5], "tuck": Vector3(0.0, 0.0, 0.0075)},
        "abdomen": {"pivots": [Vector3(0.0, 0.15, -0.07264), Vector3(0.0, 0.24534, -0.09534), Vector3(0.0, 0.33614, -0.08172)],
            "stages": [[0.3, 0.3], [0.3, 0.3], [0.4, 0.4]]},
    },
}

## 剣の柄が手のひらに触れる位置（手の骨から）
const GRIP := {
    "HWK": Vector3(0.0882, -0.0381, -0.0528),
    "DOM": Vector3(0.1147, -0.0376, -0.0392),
    "GRN": Vector3(0.1147, -0.0376, -0.0392),
    "RIN": Vector3(0.1386, 0.0012, 0.0063),
    "VAL": Vector3(0.0904, -0.0711, -0.0352),
    "OBS": Vector3(0.097, -0.0469, -0.0382),
    "SND": Vector3(0.0989, -0.0407, -0.0408),
    "SWF": Vector3(0.0975, -0.0558, -0.0454),
}

## 前腕に寄せた盾の高さ（既定は 0.262）
const SHIELD := {
    "HWK": Vector2(0.0, 0.118),
    "DOM": Vector2(0.0, 0.173),
    "GRN": Vector2(0.0, 0.2),
    "RIN": Vector2(0.0, 0.187),
    "VAL": Vector2(0.0, 0.102),
    "OBS": Vector2(0.0, 0.187),
    "SND": Vector2(0.0, 0.151),
    "SWF": Vector2(0.0, 0.099),
}

## 脚の長さと足裏。sera_rig.gd の LONG_LEGS と同じ形（箱は幅の半分・底・つま先・かかと。輪郭は左足、右足はxを反転）
const LEGS := {
    "HWK": {"bind": BIND["HWK"]["legs"], "boot": [0.1084, -0.2365, -0.2694, 0.0695],
        "tips": [Vector3(-0.0625, -0.2186, -0.2694), Vector3(-0.0232, -0.2185, -0.2694), Vector3(-0.0914, -0.236, -0.2476), Vector3(0.008, -0.236, -0.2473), Vector3(-0.1084, -0.235, -0.2044), Vector3(0.0314, -0.235, -0.2039), Vector3(-0.1017, -0.2323, -0.1082), Vector3(0.0466, -0.2323, -0.0859), Vector3(0.0121, -0.2323, 0.0695), Vector3(-0.0198, -0.2323, 0.0695)]},
    "DOM": {"bind": BIND["DOM"]["legs"], "boot": [0.1774, -0.2006, -0.3801, 0.2462],
        "tips": [Vector3(0.1254, -0.1865, -0.378), Vector3(-0.0943, -0.194, 0.2462), Vector3(-0.1739, -0.2006, -0.3151), Vector3(0.1469, -0.194, 0.1873), Vector3(0.1132, -0.194, 0.2462), Vector3(-0.1552, -0.1953, -0.3536), Vector3(-0.1711, -0.2006, 0.0422), Vector3(0.1355, -0.2006, -0.3488), Vector3(0.0024, -0.1858, -0.3801), Vector3(-0.0911, -0.2006, 0.2403), Vector3(0.11, -0.2006, 0.2403), Vector3(-0.1539, -0.2, -0.3504)]},
    "GRN": {"bind": BIND["GRN"]["legs"], "boot": [0.2766, -0.2067, -0.3509, 0.2652],
        "tips": [Vector3(-0.27239, -0.18275, -0.01237), Vector3(-0.27665, -0.18700, -0.14845), Vector3(-0.24463, -0.19826, -0.26147), Vector3(-0.21438, -0.19826, -0.33811), Vector3(-0.20207, -0.19829, -0.34732), Vector3(-0.16092, -0.19829, -0.35090), Vector3(-0.13435, -0.19828, -0.35067), Vector3(-0.09538, -0.19828, -0.34710), Vector3(-0.08253, -0.19779, -0.33743), Vector3(0.14268, -0.20664, 0.00492), Vector3(0.18741, -0.17867, 0.20020), Vector3(0.17712, -0.20418, 0.25338), Vector3(0.15669, -0.17804, 0.26247), Vector3(0.02460, -0.18819, 0.26519), Vector3(-0.02706, -0.18819, 0.26519), Vector3(-0.20589, -0.18173, 0.26247), Vector3(-0.23418, -0.17936, 0.26030), Vector3(-0.23556, -0.17779, 0.25858)]},
    "RIN": {"bind": BIND["RIN"]["legs"], "boot": [0.1163, -0.2898, -0.2791, 0.1233],
        "tips": [Vector3(-0.0092, -0.2688, -0.2791), Vector3(-0.0908, -0.2688, -0.2588), Vector3(0.0325, -0.2688, -0.2333), Vector3(-0.1163, -0.2688, -0.1962), Vector3(0.0175, -0.2898, 0.1233), Vector3(0.0705, -0.2898, 0.1101), Vector3(0.0686, -0.2898, -0.0886), Vector3(-0.0802, -0.2898, -0.0515)]},
    "VAL": {"bind": BIND["VAL"]["legs"], "boot": [0.0924, -0.2825, -0.3, 0.083],
        "tips": [Vector3(-0.0122, -0.2631, -0.3), Vector3(-0.063, -0.2634, -0.2933), Vector3(0.033, -0.2611, -0.2451), Vector3(-0.0924, -0.261, -0.2289), Vector3(0.0548, -0.2631, -0.1262), Vector3(-0.0829, -0.2632, -0.1079), Vector3(0.0124, -0.2816, 0.083), Vector3(0.0508, -0.2816, 0.0634)]},
    "OBS": {"bind": BIND["OBS"]["legs"], "boot": [0.1593, -0.3378, -0.2948, 0.1395],
        "tips": [Vector3(-0.0378, -0.3261, -0.2948), Vector3(-0.0713, -0.3252, -0.2945), Vector3(-0.1593, -0.3374, -0.2653), Vector3(0.0, -0.3378, -0.218), Vector3(-0.0577, -0.3375, 0.1395), Vector3(0.0245, -0.3375, 0.1395), Vector3(0.087, -0.3373, 0.1219), Vector3(-0.086, -0.3375, 0.1032), Vector3(0.102, -0.3374, 0.0955), Vector3(0.0915, -0.3376, 0.0434)]},
    "SND": {"bind": BIND["SND"]["legs"], "boot": [0.0946, -0.1935, -0.2989, 0.1806],
        "tips": [Vector3(0.0946, -0.1699, -0.2989), Vector3(0.0279, -0.1699, -0.2989), Vector3(-0.0279, -0.1699, -0.2859), Vector3(-0.0925, -0.1699, -0.2494), Vector3(0.0903, -0.1935, 0.1806), Vector3(-0.0473, -0.1935, 0.1806), Vector3(-0.0925, -0.1935, -0.0387), Vector3(0.0946, -0.1935, -0.0387)]},
    "SWF": {"bind": BIND["SWF"]["legs"], "boot": [0.0985, -0.2704, -0.2279, 0.0636],
        "tips": [Vector3(-0.0295, -0.2613, -0.2279), Vector3(-0.0597, -0.2576, -0.1809), Vector3(0.0014, -0.2578, -0.1807), Vector3(0.0409, -0.2535, -0.1205), Vector3(-0.0985, -0.253, -0.1204), Vector3(-0.0032, -0.2452, 0.0636), Vector3(0.028, -0.2452, 0.0636), Vector3(-0.0972, -0.2549, -0.0582), Vector3(0.0395, -0.2548, -0.0581)]},
}

## 走行で、自分の脚の高さからさらに沈む量（負は持ち上げ）。sera_r176_run.gd の OWN_HEIGHT と同じ形
const SINK := {
    "HWK": -0.03,
    "DOM": -0.03,
    "GRN": -0.03,
    "RIN": -0.03,
    "VAL": -0.03,
    "OBS": -0.03,
    "SND": -0.03,
    "SWF": -0.03,
}

## 組み合わせの寄せ。肩は「相手の胴に自分の腕」「自分の胴に相手の腕」、背中は「自分の胴に相手の装備」「相手の胴に自分の装備」
const ARMS_ON := {
    "HWK": {"NEON": Vector3(-0.0222, 0.0, 0.0)},
    "DOM": {},
    "GRN": {},
    "RIN": {"NEON": Vector3(-0.0355, 0.0, 0.0)},
    "VAL": {"NEON": Vector3(-0.0235, 0.0, 0.0)},
    "OBS": {"NEON": Vector3(-0.0232, 0.0, 0.0)},
    "SND": {"NEON": Vector3(-0.1375, 0.0, 0.0)},
    "SWF": {"NEON": Vector3(-0.0831, 0.0, 0.0), "S13": Vector3(-0.0218, 0.0, 0.0), "AST": Vector3(-0.0223, 0.0, 0.0), "RBD": Vector3(-0.0304, 0.0, 0.0)},
}
const ARMS_FROM := {
    "HWK": {"WHT": Vector3(-0.0391, 0.0, 0.0), "D02": Vector3(-0.0391, 0.0, 0.0), "ARIA": Vector3(-0.0393, 0.0, 0.0), "VSP": Vector3(-0.0439, 0.0, 0.0), "R07": Vector3(-0.0707, 0.0, 0.0), "S04": Vector3(-0.0705, 0.0, 0.0), "NEON": Vector3(-0.0822, 0.0, 0.0), "S01": Vector3(-0.0258, 0.0, 0.0), "TIN": Vector3(-0.0466, 0.0, 0.0), "SUI": Vector3(-0.0389, 0.0, 0.0), "GAI": Vector3(-0.0791, 0.0, 0.0), "KAM": Vector3(-0.0621, 0.0, 0.0), "BEN": Vector3(-0.0601, 0.0, 0.0), "HKG": Vector3(-0.0512, 0.0, 0.0), "BAN": Vector3(-0.0095, 0.0, 0.0)},
    "DOM": {"WHT": Vector3(-0.081, 0.0, 0.0), "D02": Vector3(-0.081, 0.0, 0.0), "ARIA": Vector3(-0.0804, 0.0, 0.0), "VSP": Vector3(-0.0896, 0.0, 0.0), "R07": Vector3(-0.1022, 0.0, 0.0), "S04": Vector3(-0.107, 0.0, 0.0), "NEON": Vector3(-0.1208, 0.0, 0.0), "S13": Vector3(-0.0272, 0.0, 0.0), "S01": Vector3(-0.0702, 0.0, 0.0), "FIN": Vector3(-0.0802, 0.0, 0.0), "TIN": Vector3(-0.0927, 0.0, 0.0), "ORG": Vector3(-0.0257, 0.0, 0.0), "KRG": Vector3(-0.0716, 0.0, 0.0), "AST": Vector3(-0.0451, 0.0, 0.0), "SND": Vector3(-0.104, 0.0, 0.0), "SWF": Vector3(-0.0527, 0.0, 0.0), "PAK": Vector3(-0.0155, 0.0, 0.0), "SUI": Vector3(-0.0808, 0.0, 0.0), "RBA": Vector3(-0.0346, 0.0, 0.0), "RBC": Vector3(-0.037, 0.0, 0.0), "RBG": Vector3(-0.0317, 0.0, 0.0), "RBH": Vector3(-0.0319, 0.0, 0.0), "MAR": Vector3(-0.0455, 0.0, 0.0), "TWN": Vector3(-0.0541, 0.0, 0.0), "GAI": Vector3(-0.1222, 0.0, 0.0), "KAM": Vector3(-0.1021, 0.0, 0.0), "BEN": Vector3(-0.1079, 0.0, 0.0), "BAN": Vector3(-0.0727, 0.0, 0.0), "MAK": Vector3(-0.0778, 0.0, 0.0), "HKG": Vector3(-0.0987, 0.0, 0.0)},
    "GRN": {"WHT": Vector3(-0.081, 0.0, 0.0), "D02": Vector3(-0.081, 0.0, 0.0), "ARIA": Vector3(-0.0804, 0.0, 0.0), "VSP": Vector3(-0.0896, 0.0, 0.0), "R07": Vector3(-0.1022, 0.0, 0.0), "S04": Vector3(-0.107, 0.0, 0.0), "NEON": Vector3(-0.1208, 0.0, 0.0), "S13": Vector3(-0.0272, 0.0, 0.0), "S01": Vector3(-0.0702, 0.0, 0.0), "FIN": Vector3(-0.0802, 0.0, 0.0), "TIN": Vector3(-0.0927, 0.0, 0.0), "ORG": Vector3(-0.0257, 0.0, 0.0), "KRG": Vector3(-0.0716, 0.0, 0.0), "AST": Vector3(-0.0451, 0.0, 0.0), "SND": Vector3(-0.104, 0.0, 0.0), "SWF": Vector3(-0.0527, 0.0, 0.0), "PAK": Vector3(-0.0155, 0.0, 0.0), "SUI": Vector3(-0.0808, 0.0, 0.0), "RBA": Vector3(-0.0346, 0.0, 0.0), "RBC": Vector3(-0.037, 0.0, 0.0), "RBG": Vector3(-0.0317, 0.0, 0.0), "RBH": Vector3(-0.0319, 0.0, 0.0), "MAR": Vector3(-0.0455, 0.0, 0.0), "TWN": Vector3(-0.0541, 0.0, 0.0), "GAI": Vector3(-0.1222, 0.0, 0.0), "KAM": Vector3(-0.1021, 0.0, 0.0), "BEN": Vector3(-0.1079, 0.0, 0.0), "BAN": Vector3(-0.0727, 0.0, 0.0), "MAK": Vector3(-0.0778, 0.0, 0.0), "HKG": Vector3(-0.0987, 0.0, 0.0)},
    "RIN": {"WHT": Vector3(-0.0391, 0.0, 0.0), "D02": Vector3(-0.0391, 0.0, 0.0), "ARIA": Vector3(-0.0421, 0.0, 0.0), "VSP": Vector3(-0.0385, 0.0, 0.0), "R07": Vector3(-0.0762, 0.0, 0.0), "S04": Vector3(-0.0721, 0.0, 0.0), "NEON": Vector3(-0.0815, 0.0, 0.0), "S01": Vector3(-0.0279, 0.0, 0.0), "FIN": Vector3(-0.0392, 0.0, 0.0), "TIN": Vector3(-0.0489, 0.0, 0.0), "KRG": Vector3(-0.0303, 0.0, 0.0), "SUI": Vector3(-0.0204, 0.0, 0.0), "GAI": Vector3(-0.0669, 0.0, 0.0), "KAM": Vector3(-0.0585, 0.0, 0.0), "BEN": Vector3(-0.0499, 0.0, 0.0), "BAN": Vector3(-0.0209, 0.0, 0.0), "HKG": Vector3(-0.0391, 0.0, 0.0), "MAK": Vector3(-0.0085, 0.0, 0.0)},
    "VAL": {"WHT": Vector3(-0.0113, 0.0, 0.0), "D02": Vector3(-0.0113, 0.0, 0.0), "ARIA": Vector3(-0.0148, 0.0, 0.0), "VSP": Vector3(-0.0273, 0.0, 0.0), "R07": Vector3(-0.0495, 0.0, 0.0), "S04": Vector3(-0.0565, 0.0, 0.0), "NEON": Vector3(-0.0525, 0.0, 0.0), "FIN": Vector3(-0.0183, 0.0, 0.0), "TIN": Vector3(-0.0295, 0.0, 0.0), "SUI": Vector3(-0.0095, 0.0, 0.0), "GAI": Vector3(-0.0515, 0.0, 0.0), "KAM": Vector3(-0.0422, 0.0, 0.0), "BEN": Vector3(-0.0452, 0.0, 0.0), "HKG": Vector3(-0.0367, 0.0, 0.0)},
    "OBS": {"WHT": Vector3(-0.0338, 0.0, 0.0), "D02": Vector3(-0.0338, 0.0, 0.0), "ARIA": Vector3(-0.0346, 0.0, 0.0), "VSP": Vector3(-0.0438, 0.0, 0.0), "R07": Vector3(-0.0833, 0.0, 0.0), "S04": Vector3(-0.0825, 0.0, 0.0), "NEON": Vector3(-0.0781, 0.0, 0.0), "S01": Vector3(-0.0216, 0.0, 0.0), "TIN": Vector3(-0.0419, 0.0, 0.0), "SUI": Vector3(-0.0267, 0.0, 0.0), "GAI": Vector3(-0.0725, 0.0, 0.0), "KAM": Vector3(-0.0657, 0.0, 0.0), "BEN": Vector3(-0.0529, 0.0, 0.0), "BAN": Vector3(-0.0314, 0.0, 0.0), "MAK": Vector3(-0.0176, 0.0, 0.0), "HKG": Vector3(-0.0455, 0.0, 0.0)},
    "SND": {"VSP": Vector3(-0.0104, 0.0, 0.0), "R07": Vector3(-0.0428, 0.0, 0.0), "S04": Vector3(-0.0378, 0.0, 0.0), "NEON": Vector3(-0.0436, 0.0, 0.0), "GAI": Vector3(-0.0405, 0.0, 0.0), "KAM": Vector3(-0.0291, 0.0, 0.0), "BEN": Vector3(-0.0234, 0.0, 0.0)},
    "SWF": {"R07": Vector3(-0.033, 0.0, 0.0), "S04": Vector3(-0.0259, 0.0, 0.0), "NEON": Vector3(-0.0262, 0.0, 0.0), "GAI": Vector3(-0.0218, 0.0, 0.0)},
}
const BACK_FROM := {
    "HWK": {"WHT": Vector3(0.0, 0.0, -0.0166), "D02": Vector3(0.0, 0.0, -0.0166), "ARIA": Vector3(0.0, 0.0, 0.0172), "VSP": Vector3(0.0, 0.0, -0.0202), "R07": Vector3(0.0, 0.0, 0.0455), "S13": Vector3(0.0, -0.16, 0.0), "S01": Vector3(0.0, 0.0, -0.0007), "FIN": Vector3(0.0, 0.0, -0.0312), "PAK": Vector3(0.0, 0.0, -0.0179), "ORG": Vector3(0.0, 0.0, -0.0262), "KRG": Vector3(0.0, 0.0, -0.0046), "AST": Vector3(0.0, 0.0, 0.0343), "C": Vector3(0.0, 0.0, 0.0445), "RIN": Vector3(0.0, 0.0, -0.0494), "SND": Vector3(0.0, 0.0, -0.0115), "SWF": Vector3(0.0, 0.0, -0.0486), "SUI": Vector3(0.0, 0.0, 0.0479), "RBA": Vector3(0.0, 0.0, 0.0023), "RBC": Vector3(0.0, 0.0, 0.0603), "RBD": Vector3(0.0, 0.0, -0.0375), "RBG": Vector3(0.0, 0.0, -0.0448), "RBH": Vector3(0.0, 0.0, 0.0529), "GAI": Vector3(0.0, 0.0, -0.0438), "KAM": Vector3(0.0, -0.18, 0.072), "BEN": Vector3(0.0, 0.0, 0.0775), "MAK": Vector3(-0.17, -0.024, -0.168)},
    "DOM": {"WHT": Vector3(0.0, 0.0, 0.0773), "D02": Vector3(0.0, 0.0, 0.0773), "ARIA": Vector3(0.0, 0.0, 0.111), "VSP": Vector3(0.0, 0.0, 0.0737), "R07": Vector3(0.0, 0.0, 0.129), "S13": Vector3(0.0, 0.0, 0.0), "S01": Vector3(0.0, 0.0, 0.0931), "FIN": Vector3(0.0, 0.0, 0.0626), "PAK": Vector3(0.0, 0.0, 0.076), "ORG": Vector3(0.0, 0.0, 0.0677), "KRG": Vector3(0.0, 0.0, 0.1204), "AST": Vector3(0.0, 0.0, 0.1454), "C": Vector3(0.0, 0.0, 0.1311), "RIN": Vector3(0.0, 0.0, 0.0169), "SND": Vector3(0.0, 0.0, 0.0824), "SWF": Vector3(0.0, 0.0, 0.0452), "SUI": Vector3(0.0, 0.0, 0.1395), "RBA": Vector3(0.0, 0.0, 0.0803), "RBC": Vector3(0.0, 0.0, 0.1383), "RBD": Vector3(0.0, 0.0, 0.0079), "RBG": Vector3(0.0, 0.0, 0.0332), "RBH": Vector3(0.0, 0.0, 0.131), "GAI": Vector3(0.0, 0.0, 0.0342), "KAM": Vector3(0.0, -0.18, 0.108), "BEN": Vector3(0.0, 0.0, 0.1505), "MAK": Vector3(-0.144, -0.024, -0.084)},
    "GRN": {"WHT": Vector3(0.0, 0.0, 0.0773), "D02": Vector3(0.0, 0.0, 0.0773), "ARIA": Vector3(0.0, 0.0, 0.111), "VSP": Vector3(0.0, 0.0, 0.0737), "R07": Vector3(0.0, 0.0, 0.129), "S13": Vector3(0.0, 0.0, 0.0), "S01": Vector3(0.0, 0.0, 0.0931), "FIN": Vector3(0.0, 0.0, 0.0626), "PAK": Vector3(0.0, 0.0, 0.076), "ORG": Vector3(0.0, 0.0, 0.0677), "KRG": Vector3(0.0, 0.0, 0.1204), "AST": Vector3(0.0, 0.0, 0.1454), "C": Vector3(0.0, 0.0, 0.1311), "RIN": Vector3(0.0, 0.0, 0.0169), "SND": Vector3(0.0, 0.0, 0.0824), "SWF": Vector3(0.0, 0.0, 0.0452), "SUI": Vector3(0.0, 0.0, 0.1395), "RBA": Vector3(0.0, 0.0, 0.0803), "RBC": Vector3(0.0, 0.0, 0.1383), "RBD": Vector3(0.0, 0.0, 0.0079), "RBG": Vector3(0.0, 0.0, 0.0332), "RBH": Vector3(0.0, 0.0, 0.131), "GAI": Vector3(0.0, 0.0, 0.0342), "KAM": Vector3(0.0, -0.18, 0.108), "BEN": Vector3(0.0, 0.0, 0.1505), "MAK": Vector3(-0.144, -0.024, -0.084)},
    "RIN": {"WHT": Vector3(0.0, 0.0, 0.0328), "D02": Vector3(0.0, 0.0, 0.0328), "ARIA": Vector3(0.0, 0.0, 0.0665), "VSP": Vector3(0.0, 0.0, 0.0292), "R07": Vector3(0.0, 0.0, 0.0818), "S13": Vector3(0.0, -0.1, 0.0), "S01": Vector3(0.0, 0.0, 0.0486), "FIN": Vector3(0.0, 0.0, 0.0181), "PAK": Vector3(0.0, 0.0, 0.0315), "ORG": Vector3(0.0, 0.0, 0.0232), "KRG": Vector3(0.0, 0.0, 0.0687), "AST": Vector3(0.0, 0.0, 0.0922), "C": Vector3(0.0, 0.0, 0.0835), "SND": Vector3(0.0, 0.0, 0.0379), "SWF": Vector3(0.0, 0.0, 0.0007), "SUI": Vector3(0.0, 0.0, 0.0955), "RBA": Vector3(0.0, 0.0, 0.0361), "RBC": Vector3(0.0, 0.0, 0.0941), "RBD": Vector3(0.0, 0.0, 0.0214), "RBG": Vector3(0.0, 0.0, -0.0109), "RBH": Vector3(0.0, 0.0, 0.0868), "GAI": Vector3(0.0, 0.0, -0.0099), "KAM": Vector3(0.0, -0.18, 0.136), "BEN": Vector3(0.0, 0.0, 0.088), "MAK": Vector3(-0.144, -0.024, -0.196)},
    "VAL": {"WHT": Vector3(0.0, 0.0, -0.0126), "D02": Vector3(0.0, 0.0, -0.0126), "ARIA": Vector3(0.0, 0.0, 0.0212), "VSP": Vector3(0.0, 0.0, -0.0161), "R07": Vector3(0.0, 0.0, 0.037), "S13": Vector3(0.0, -0.12, 0.01), "S01": Vector3(0.0, 0.0, 0.0033), "FIN": Vector3(0.0, 0.0, -0.0272), "PAK": Vector3(0.0, 0.0, -0.0138), "ORG": Vector3(0.0, 0.0, -0.0222), "KRG": Vector3(0.0, 0.0, 0.039), "AST": Vector3(0.0, 0.0, 0.0468), "C": Vector3(0.0, 0.0, 0.0357), "RIN": Vector3(0.0, 0.0, -0.0553), "SND": Vector3(0.0, 0.0, -0.0074), "SWF": Vector3(0.0, 0.0, -0.0446), "SUI": Vector3(0.0, 0.0, 0.0481), "RBA": Vector3(0.0, 0.0, -0.0091), "RBC": Vector3(0.0, 0.0, 0.049), "RBD": Vector3(0.0, 0.0, -0.0238), "RBG": Vector3(0.0, 0.0, -0.0561), "RBH": Vector3(0.0, 0.0, 0.0416), "GAI": Vector3(0.0, 0.0, -0.0551), "KAM": Vector3(0.0, -0.18, 0.064), "BEN": Vector3(0.0, 0.0, 0.0662), "MAK": Vector3(-0.144, -0.024, -0.296)},
    "OBS": {"WHT": Vector3(0.0, 0.0, -0.0443), "D02": Vector3(0.0, 0.0, -0.0443), "ARIA": Vector3(0.0, 0.0, -0.0105), "VSP": Vector3(0.0, 0.0, -0.0479), "R07": Vector3(0.0, 0.0, 0.0086), "S13": Vector3(0.0, -0.1, 0.0), "S01": Vector3(0.0, 0.0, -0.0284), "FIN": Vector3(0.0, 0.0, -0.0589), "PAK": Vector3(0.0, 0.0, -0.0456), "ORG": Vector3(0.0, 0.0, -0.0539), "KRG": Vector3(0.0, 0.0, 0.0045), "AST": Vector3(0.0, 0.0, 0.0032), "C": Vector3(0.0, 0.0, 0.0082), "RIN": Vector3(0.0, 0.0, -0.077), "SND": Vector3(0.0, 0.0, -0.0391), "SWF": Vector3(0.0, 0.0, -0.0763), "SUI": Vector3(0.0, 0.0, 0.0192), "RBA": Vector3(0.0, 0.0, -0.0396), "RBC": Vector3(0.0, 0.0, 0.0185), "RBD": Vector3(0.0, 0.0, -0.0543), "RBG": Vector3(0.0, 0.0, -0.0866), "RBH": Vector3(0.0, 0.0, 0.0111), "GAI": Vector3(0.0, 0.0, -0.0856), "KAM": Vector3(0.0, -0.18, 0.036), "BEN": Vector3(0.0, 0.0, 0.0357), "MAK": Vector3(-0.144, -0.024, -0.24)},
    "SND": {"WHT": Vector3(0.0, 0.0, -0.0052), "D02": Vector3(0.0, 0.0, -0.0052), "ARIA": Vector3(0.0, 0.0, 0.0143), "VSP": Vector3(0.0, 0.0, -0.0087), "R07": Vector3(0.0, 0.0, 0.0486), "S13": Vector3(0.0, -0.22, 0.0), "S01": Vector3(0.0, 0.0, 0.0107), "FIN": Vector3(0.0, 0.0, -0.0198), "PAK": Vector3(0.0, 0.0, -0.0064), "ORG": Vector3(0.0, 0.0, -0.0148), "KRG": Vector3(0.0, 0.0, 0.0599), "AST": Vector3(0.0, 0.0, 0.0395), "C": Vector3(0.0, 0.0, 0.0501), "RIN": Vector3(0.0, 0.0, -0.0379), "SWF": Vector3(0.0, 0.0, -0.0372), "SUI": Vector3(0.0, 0.0, 0.0345), "RBA": Vector3(0.0, 0.0, -0.0057), "RBC": Vector3(0.0, 0.0, 0.0523), "RBD": Vector3(0.0, 0.0, -0.0205), "RBG": Vector3(0.0, 0.0, -0.0528), "RBH": Vector3(0.0, 0.0, 0.0449), "GAI": Vector3(0.0, 0.0, -0.0518), "KAM": Vector3(0.0, -0.18, 0.092), "BEN": Vector3(0.0, 0.0, 0.0695), "MAK": Vector3(-0.144, -0.024, -0.232)},
    "SWF": {"WHT": Vector3(0.0, 0.0, 0.032), "D02": Vector3(0.0, 0.0, 0.032), "ARIA": Vector3(0.0, 0.0, 0.0658), "VSP": Vector3(0.0, 0.0, 0.0284), "R07": Vector3(0.0, 0.0, 0.0842), "S13": Vector3(0.0, -0.31, 0.0), "S01": Vector3(0.0, 0.0, 0.0464), "FIN": Vector3(0.0, 0.0, 0.0174), "PAK": Vector3(0.0, 0.0, 0.0308), "ORG": Vector3(0.0, 0.0, 0.0153), "KRG": Vector3(0.0, 0.0, 0.0205), "AST": Vector3(0.0, 0.0, 0.0834), "C": Vector3(0.0, 0.0, 0.0859), "RIN": Vector3(0.0, -0.0055, -0.0166), "SND": Vector3(0.0, 0.0, 0.0372), "SUI": Vector3(0.0, 0.0, 0.0855), "RBA": Vector3(0.0, 0.0, 0.0368), "RBC": Vector3(0.0, 0.0, 0.0949), "RBD": Vector3(0.0, 0.0, -0.0217), "RBG": Vector3(0.0, 0.0, -0.0102), "RBH": Vector3(0.0, 0.0, 0.0875), "GAI": Vector3(0.0, 0.0, -0.0092), "KAM": Vector3(0.0, -0.18, 0.1), "BEN": Vector3(0.0, 0.0, 0.0845), "MAK": Vector3(-0.144, -0.024, -0.28)},
}
const PACK_ON := {
    "HWK": {},
    "DOM": {},
    "GRN": {},
    "RIN": {"WHT": Vector3(0.0, 0.0, -0.0328), "D02": Vector3(0.0, 0.0, -0.0328), "ARIA": Vector3(0.0, 0.0, -0.0665), "VSP": Vector3(0.0, 0.0, -0.047), "R07": Vector3(0.0, 0.0, -0.0726), "S13": Vector3(0.0, 0.0, -0.0134), "S01": Vector3(0.0, 0.0, -0.0486), "FIN": Vector3(0.0, 0.0, -0.0181), "TIN": Vector3(0.0, 0.0, -0.0135), "PAK": Vector3(0.0, 0.0, -0.0315), "ORG": Vector3(0.0, 0.0, -0.0232), "KRG": Vector3(0.0, 0.0, -0.0981), "AST": Vector3(0.0, 0.0, -0.0973), "IVR": Vector3(0.0, 0.0, -0.1156), "SUI": Vector3(0.0, 0.0, -0.1275), "RBA": Vector3(0.0, 0.0, -0.0733), "RBC": Vector3(0.0, 0.0, -0.0982), "RBD": Vector3(0.0, 0.0, -0.0214), "RBG": Vector3(0.0, 0.0, -0.0011), "RBH": Vector3(0.0, -0.04, -0.12), "MAR": Vector3(0.0, 0.0, 0.0041), "TWN": Vector3(0.0, 0.0, -0.0597), "GAI": Vector3(0.0, 0.0, 0.0099), "KAM": Vector3(0.0, 0.0, 0.242), "BEN": Vector3(0.0, 0.0, -0.1114), "BAN": Vector3(0.0, 0.0, -0.0753), "MAK": Vector3(0.0, 0.0, 0.2261), "HKG": Vector3(0.0, 0.0, -0.004)},
    "VAL": {},
    "OBS": {},
    "SND": {"WHT": Vector3(0.0, 0.0, 0.0052), "D02": Vector3(0.0, 0.0, 0.0052), "ARIA": Vector3(0.0, 0.0, -0.0286), "VSP": Vector3(0.0, 0.0, 0.0087), "R07": Vector3(0.0, 0.0, -0.0346), "S13": Vector3(0.0, 0.0, 0.0245), "S01": Vector3(0.0, 0.0, -0.0107), "FIN": Vector3(0.0, 0.0, 0.0198), "TIN": Vector3(0.0, 0.0, 0.0245), "PAK": Vector3(0.0, 0.0, 0.0064), "ORG": Vector3(0.0, 0.0, 0.0148), "KRG": Vector3(0.0, 0.0, -0.0602), "AST": Vector3(0.0, 0.0, -0.0594), "IVR": Vector3(0.0, 0.0, -0.0777), "SUI": Vector3(0.0, 0.0, -0.0532), "RBA": Vector3(0.0, 0.0, 0.0057), "RBC": Vector3(0.0, 0.0, -0.0523), "RBD": Vector3(0.0, 0.0, 0.0205), "RBG": Vector3(0.0, 0.0, 0.0408), "RBH": Vector3(0.0, 0.0, -0.0449), "MAR": Vector3(0.0, 0.0, 0.0459), "TWN": Vector3(0.0, 0.0, -0.0179), "GAI": Vector3(0.0, 0.0, 0.0518), "KAM": Vector3(0.0, 0.0, 0.2957), "BEN": Vector3(0.0, 0.0, -0.0695), "BAN": Vector3(0.0, 0.0, -0.0334), "MAK": Vector3(0.0, 0.0, 0.268)},
    "SWF": {"WHT": Vector3(0.0, 0.0, -0.032), "D02": Vector3(0.0, 0.0, -0.032), "ARIA": Vector3(0.0, 0.0, -0.0658), "VSP": Vector3(0.0, 0.0, -0.0284), "R07": Vector3(0.0, 0.0, -0.098), "S13": Vector3(0.0, 0.0, -0.0127), "S01": Vector3(0.0, 0.0, -0.0479), "FIN": Vector3(0.0, 0.0, -0.0174), "TIN": Vector3(0.0, 0.0, -0.0127), "PAK": Vector3(0.0, 0.0, -0.0308), "ORG": Vector3(0.0, 0.0, -0.0224), "KRG": Vector3(0.0, 0.0, -0.0973), "AST": Vector3(0.0, 0.0, -0.0965), "IVR": Vector3(0.0, 0.0, -0.1149), "SUI": Vector3(0.0, 0.0, -0.0959), "RBA": Vector3(0.0, 0.0, -0.0368), "RBC": Vector3(0.0, 0.0, -0.0949), "RBD": Vector3(0.0, 0.0, -0.0221), "RBG": Vector3(0.0, 0.0, -0.0018), "RBH": Vector3(0.0, 0.0, -0.0875), "MAR": Vector3(0.0, 0.0, 0.0033), "TWN": Vector3(0.0, 0.0, -0.0604), "GAI": Vector3(0.0, 0.0, 0.0092), "KAM": Vector3(0.0, 0.0, 0.2531), "BEN": Vector3(0.0, 0.0, -0.1121), "BAN": Vector3(0.0, 0.0, -0.076), "MAK": Vector3(0.0, 0.0, 0.2254)},
}
## 自分の胴を、腰の高さが違う他機の脚に載せる時に、胴を下げる量
const WAIST := {
    "HWK": {"KAM": Vector3(0.0, -0.032, 0.0), "BEN": Vector3(0.0, -0.008, 0.0), "BAN": Vector3(0.0, -0.06, 0.0)},
    "DOM": {"KAM": Vector3(0.0, -0.02, 0.0), "BAN": Vector3(0.0, -0.03, 0.0)},
    "GRN": {"GAI": Vector3(0.0, -0.016, 0.0), "KAM": Vector3(0.0, -0.062, 0.0), "BAN": Vector3(0.0, -0.072, 0.0)},
    "RIN": {"GAI": Vector3(0.0, -0.03, 0.0), "KAM": Vector3(0.0, -0.076, 0.0), "BAN": Vector3(0.0, -0.09, 0.0)},
    "VAL": {"KAM": Vector3(0.0, -0.054, 0.0), "BEN": Vector3(0.0, -0.014, 0.0), "BAN": Vector3(0.0, -0.066, 0.0)},
    "OBS": {"GAI": Vector3(0.0, -0.01, 0.0), "KAM": Vector3(0.0, -0.058, 0.0), "BEN": Vector3(0.0, -0.024, 0.0), "BAN": Vector3(0.0, -0.068, 0.0)},
    "SND": {"GAI": Vector3(0.0, -0.016, 0.0), "KAM": Vector3(0.0, -0.064, 0.0), "BAN": Vector3(0.0, -0.074, 0.0)},
    "SWF": {"KAM": Vector3(0.0, -0.034, 0.0), "BAN": Vector3(0.0, -0.052, 0.0)},
}
const HEAD_ON := {
    "HWK": {"VSP": -0.0173, "S01": -0.0256, "KRG": -0.019, "AST": -0.0301, "MAK": -0.0174},
    "DOM": {},
    "GRN": {},
    "RIN": {"VSP": -0.0307, "S01": -0.0394, "KRG": -0.0324, "SUI": -0.0284, "GAI": -0.0116, "MAK": -0.0308},
    "VAL": {"VSP": -0.0217, "S01": -0.0302, "KRG": -0.0234, "AST": -0.0359, "MAK": -0.0218},
    "OBS": {"VSP": -0.0191, "S01": -0.0278, "KRG": -0.0208, "MAK": -0.0192},
    "SND": {"VSP": -0.0155, "S01": -0.0246, "KRG": -0.0172, "AST": -0.0348, "MAK": -0.0156},
    "SWF": {"VSP": -0.0167, "S01": -0.025, "KRG": -0.0184, "AST": -0.0295, "SUI": -0.0144, "MAK": -0.0168},
}
const HEAD_FROM := {
    "HWK": {},
    "DOM": {},
    "GRN": {"CRW": -0.028, "RBH": -0.013, "RBA": -0.013, "RNG": -0.012, "VAL": -0.0105, "PAK": -0.0105, "SWF": -0.0095, "KRG": -0.009, "RIN": -0.008},
    "RIN": {},
    "VAL": {},
    "OBS": {"RBH": -0.0198, "CRW": -0.010},
    "SND": {},
    "SWF": {},
}

## 共通の肩の位置から見た、各機の肩軸（右肩の向き）
const SEAT := {
    "HWK": Vector3(-0.03664, 0.003627, 0.016422),
    "DOM": Vector3(0.06811, -0.013033, -0.012758),
    "GRN": Vector3(0.06530, 0.03413, -0.01694),
    "RIN": Vector3(-0.01024, 0.019727, 0.001722),
    "VAL": Vector3(-0.05094, -0.022773, -0.027578),
    "OBS": Vector3(-0.011215, -0.017623, 0.002772),
    "SND": Vector3(-0.05794, 0.017327, -0.015778),
    "SWF": Vector3(-0.099765, -0.020983, 0.039792),
}


static func any(a: String, b: String) -> bool:
    return a in IDS or b in IDS


static func shoulder_shift(torso: String, arms: String) -> Vector3:
    var shift := Vector3.ZERO
    if torso == arms:
        return shift
    if arms in IDS:
        shift += -SEAT[arms] + (ARMS_ON[arms] as Dictionary).get(torso, Vector3.ZERO)
    if torso in IDS:
        shift += SEAT[torso] + (ARMS_FROM[torso] as Dictionary).get(arms, Vector3.ZERO)
    return shift


static func pack_shift(torso: String, pack: String) -> Vector3:
    if torso == pack:
        return Vector3.ZERO
    if torso in IDS:
        return (BACK_FROM[torso] as Dictionary).get(pack, Vector3.ZERO)
    return (PACK_ON[pack] as Dictionary).get(torso, Vector3.ZERO) if pack in PACKS else Vector3.ZERO


static func waist_shift(torso: String, legs: String) -> Vector3:
    return (WAIST[torso] as Dictionary).get(legs, Vector3.ZERO) if torso in IDS else Vector3.ZERO


static func neck_seat(head: String, torso: String) -> float:
    if head == torso:
        return 0.0
    if torso in IDS:
        return float((HEAD_FROM[torso] as Dictionary).get(head, 0.0))
    return float((HEAD_ON[head] as Dictionary).get(torso, INF)) if head in IDS else INF
