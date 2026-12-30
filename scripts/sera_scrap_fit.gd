extends RefCounted
## 廃材機5体（GAI 碍子機・KAM 釜胴機・BEN 紅甲機・BAN 板バネ機・MAK 巻上機）の骨の位置と、他機と組み合わせた時の合わせ。
## BIND は直接の親から見た位置（m）。混成では部位ごと動かし、腕や脚の長さは変えない。
const SETS := ["GAI", "KAM", "BEN", "BAN", "MAK"]
const BIND := {
    "GAI": {
        "head": {
            "Head": Vector3(0.0, 0.098328, -0.05784),
        },
        "torso": {
            "Torso": Vector3(0.0, 0.147207, -0.018995),
            "Chest": Vector3(0.0, 0.194049, 0.018995),
            "Neck": Vector3(0.0, 0.254496, -0.02892),
        },
        "arms": {
            "Forearm_L": Vector3(-0.343878, 0.0, 0.0),
            "Forearm_R": Vector3(0.343878, 0.0, 0.0),
            "Hand_L": Vector3(-0.351602, 0.0, 0.0),
            "Hand_R": Vector3(0.351602, 0.0, 0.0),
        },
        "legs": {
            "Waist": Vector3(0.0, 1.278553, 0.0),
            "Thigh_L": Vector3(-0.211116, 0.0, -0.005784),
            "Thigh_R": Vector3(0.211116, 0.0, -0.005784),
            "LowerLeg_L": Vector3(0.0, -0.514703, 0.0),
            "LowerLeg_R": Vector3(0.0, -0.514703, 0.0),
            "Foot_L": Vector3(-0.011568, -0.497786, 0.000077),
            "Foot_R": Vector3(0.011568, -0.497786, 0.000077),
        },
        "shoulder": {
            "Shoulder_L": Vector3(-0.208224, 0.190872, -0.01446),
            "Shoulder_R": Vector3(0.208224, 0.190872, -0.01446),
            "UpperArm_L": Vector3(-0.05784, 0.0, 0.0),
            "UpperArm_R": Vector3(0.05784, 0.0, 0.0),
        },
    },
    "KAM": {
        "head": {
            "Head": Vector3(0.0, 0.0562, -0.0281),
        },
        "torso": {
            "Torso": Vector3(0.0, 0.147207, -0.018995),
            "Chest": Vector3(0.0, 0.268673, 0.052714),
            "Neck": Vector3(0.0, 0.40464, -0.05058),
        },
        "arms": {
            "Forearm_L": Vector3(-0.311448, 0.0, 0.0),
            "Forearm_R": Vector3(0.311448, 0.0, 0.0),
            "Hand_L": Vector3(-0.297981, 0.0, 0.0),
            "Hand_R": Vector3(0.297981, 0.0, 0.0),
        },
        "legs": {
            "Waist": Vector3(0.0, 0.821466, 0.0),
            "Thigh_L": Vector3(-0.24166, 0.07306, -0.09835),
            "Thigh_R": Vector3(0.24166, 0.07306, -0.09835),
            "LowerLeg_L": Vector3(0.0, -0.347584, 0.0),
            "LowerLeg_R": Vector3(0.0, -0.347584, 0.0),
            "Foot_L": Vector3(0.006565, -0.324952, 0.003117),
            "Foot_R": Vector3(-0.006565, -0.324952, 0.003117),
        },
        "shoulder": {
            "Shoulder_L": Vector3(-0.4215, 0.25852, 0.02248),
            "Shoulder_R": Vector3(0.4215, 0.25852, 0.02248),
            "UpperArm_L": Vector3(-0.1124, 0.0, 0.0),
            "UpperArm_R": Vector3(0.1124, 0.0, 0.0),
        },
    },
    "BEN": {
        "head": {
            "Head": Vector3(0.0, 0.12512, -0.01632),
        },
        "torso": {
            "Torso": Vector3(0.0, 0.147207, -0.018995),
            "Chest": Vector3(0.0, 0.241753, 0.035314),
            "Neck": Vector3(0.0, 0.22304, -0.05984),
        },
        "arms": {
            "Forearm_L": Vector3(-0.336591, 0.0, 0.0),
            "Forearm_R": Vector3(0.336591, 0.0, 0.0),
            "Hand_L": Vector3(-0.2993, 0.0, 0.0),
            "Hand_R": Vector3(0.2993, 0.0, 0.0),
        },
        "legs": {
            "Waist": Vector3(0.0, 1.313083, 0.0),
            "Thigh_L": Vector3(-0.16864, 0.0, 0.0),
            "Thigh_R": Vector3(0.16864, 0.0, 0.0),
            "LowerLeg_L": Vector3(0.0, -0.456393, 0.0),
            "LowerLeg_R": Vector3(0.0, -0.456393, 0.0),
            "Foot_L": Vector3(-0.021296, -0.63637, 0.000026),
            "Foot_R": Vector3(0.021296, -0.63637, 0.000026),
        },
        "shoulder": {
            "Shoulder_L": Vector3(-0.23936, 0.136, 0.0),
            "Shoulder_R": Vector3(0.23936, 0.136, 0.0),
            "UpperArm_L": Vector3(-0.08704, 0.00544, 0.0),
            "UpperArm_R": Vector3(0.08704, 0.00544, 0.0),
        },
    },
    "BAN": {
        "head": {
            "Head": Vector3(0.0, 0.11004, -0.06812),
        },
        "torso": {
            "Torso": Vector3(0.0, 0.147207, -0.018995),
            "Chest": Vector3(0.0, 0.127893, -0.012446),
            "Neck": Vector3(0.0, 0.2096, -0.0524),
        },
        "arms": {
            "Forearm_L": Vector3(-0.339733, 0.0, 0.0),
            "Forearm_R": Vector3(0.339733, 0.0, 0.0),
            "Hand_L": Vector3(-0.380008, 0.0, 0.0),
            "Hand_R": Vector3(0.380008, 0.0, 0.0),
        },
        "legs": {
            "Waist": Vector3(0.0, 1.37812, 0.0),
            "Thigh_L": Vector3(-0.16506, 0.0, 0.0),
            "Thigh_R": Vector3(0.16506, 0.0, 0.0),
            "LowerLeg_L": Vector3(-0.01572, -0.57902, -0.0524),
            "LowerLeg_R": Vector3(0.01572, -0.57902, -0.0524),
            "Foot_L": Vector3(-0.02358, -0.66024, -0.06026),
            "Foot_R": Vector3(0.02358, -0.66024, -0.06026),
        },
        "shoulder": {
            "Shoulder_L": Vector3(-0.19388, 0.14148, 0.0262),
            "Shoulder_R": Vector3(0.19388, 0.14148, 0.0262),
            "UpperArm_L": Vector3(-0.06812, -0.01572, 0.01048),
            "UpperArm_R": Vector3(0.06812, -0.01572, 0.01048),
        },
    },
    "MAK": {
        "head": {
            "Head": Vector3(0.0, 0.08764, -0.02504),
        },
        "torso": {
            "Torso": Vector3(0.0, 0.147207, -0.018995),
            "Chest": Vector3(0.0, 0.240913, 0.112894),
            "Neck": Vector3(0.0, 0.26292, -0.1252),
        },
        "arms": {
            "Forearm_L": Vector3(-0.289851, 0.0, 0.0),
            "Forearm_R": Vector3(0.289851, 0.0, 0.0),
            "Hand_L": Vector3(-0.410866, 0.0, 0.0),
            "Hand_R": Vector3(0.410866, 0.0, 0.0),
        },
        "legs": {
            "Waist": Vector3(0.0, 1.11901, 0.0),
            "Thigh_L": Vector3(-0.23788, 0.0, -0.0313),
            "Thigh_R": Vector3(0.23788, 0.0, -0.0313),
            "LowerLeg_L": Vector3(0.0, -0.424339, 0.0),
            "LowerLeg_R": Vector3(0.0, -0.424339, 0.0),
            "Foot_L": Vector3(-0.001306, -0.403582, 0.000715),
            "Foot_R": Vector3(0.001306, -0.403582, 0.000715),
        },
        "shoulder": {
            "Shoulder_L": Vector3(-0.4069, 0.21284, 0.03756),
            "Shoulder_R": Vector3(0.4069, 0.21284, 0.03756),
            "UpperArm_L": Vector3(-0.15024, 0.0, 0.0),
            "UpperArm_R": Vector3(0.15024, 0.0, 0.0),
        },
    },
}
## 武器の柄を通す所（手首から）。GAI は顎、KAM は槌の横穴、MAK は鉤の内側、BEN と BAN は握った指の中。
const GRIP := {"GAI": Vector3(0.363, -0.03, -0.05), "KAM": Vector3(0.587, 0.004, 0.0), "BEN": Vector3(0.125, -0.044, 0.0), "BAN": Vector3(0.104, -0.037, 0.0), "MAK": Vector3(0.437, -0.004, -0.01)}
## 両手で持つ武器の、左手の握る所（手首から）。
const LEFT_GRIP := {"GAI": Vector3(-0.1, -0.046, 0.0), "KAM": Vector3(-0.517, 0.0, 0.0), "BEN": Vector3(-0.125, -0.044, 0.0), "BAN": Vector3(-0.104, -0.037, 0.0), "MAK": Vector3(-0.4, -0.005, 0.0)}
## 肩軸と共通位置の差（右）。
const SEAT := {"GAI": Vector3(-0.056116, 0.040499, -0.090438), "KAM": Vector3(0.15716, 0.108147, -0.053498), "BEN": Vector3(-0.02498, -0.014373, -0.075978), "BAN": Vector3(-0.07046, -0.008893, -0.049778), "MAK": Vector3(0.14256, 0.062467, -0.038418)}
## 自機の腕を他機の胴へ付ける時の追加の移動（右。左はxを反転）。
const ARMS_ON := {
    "GAI": {"DME": Vector3(-0.014, 0.0, 0.0), "WHT": Vector3(-0.0565, 0.0, 0.0), "D02": Vector3(-0.0565, 0.0, 0.0), "VSP": Vector3(-0.036, 0.0, 0.0), "NEON": Vector3(-0.151, 0.0, 0.0), "S13": Vector3(-0.0871, 0.0, 0.0), "FIN": Vector3(-0.0448, 0.0, 0.0), "TIN": Vector3(-0.0168, 0.0, 0.0059), "PAK": Vector3(-0.0127, 0.0, 0.0), "KRG": Vector3(-0.0331, -0.0116, -0.0116), "AST": Vector3(-0.0898, 0.0, 0.0), "IVR": Vector3(-0.0138, 0.0, 0.0), "C": Vector3(-0.0565, 0.0, 0.0), "SUI": Vector3(-0.0116, 0.0, 0.0), "RBA": Vector3(-0.0214, 0.0, 0.0075), "RBC": Vector3(-0.0693, 0.0, 0.0), "RBD": Vector3(-0.0911, 0.0, 0.0), "RBG": Vector3(-0.0645, 0.0, 0.0), "RBH": Vector3(-0.0222, 0.0, 0.0), "MAR": Vector3(-0.0424, 0.0, 0.0), "TWN": Vector3(-0.0414, 0.0, 0.0)},
    "KAM": {"WHT": Vector3(-0.0493, 0.0, 0.0), "D02": Vector3(-0.0496, 0.0, 0.0), "VSP": Vector3(-0.0257, 0.0, 0.0), "NEON": Vector3(-0.1276, 0.0, -0.0126), "S13": Vector3(-0.0784, 0.0, 0.0), "FIN": Vector3(-0.0363, 0.0, 0.0), "KRG": Vector3(-0.0224, 0.0, 0.0), "AST": Vector3(-0.0736, 0.0, 0.0), "IVR": Vector3(-0.0103, 0.0, 0.0), "C": Vector3(-0.0496, 0.0, 0.0), "RBA": Vector3(-0.0134, 0.0, 0.0), "RBC": Vector3(-0.0591, 0.0, 0.0), "RBD": Vector3(-0.0799, 0.0, 0.0), "RBG": Vector3(-0.0566, 0.0, 0.0), "RBH": Vector3(-0.0124, 0.0, 0.0044), "MAR": Vector3(-0.0339, 0.0, 0.0), "TWN": Vector3(-0.0286, 0.0, 0.0)},
    "BEN": {"WHT": Vector3(-0.0391, 0.0, 0.0), "D02": Vector3(-0.0391, 0.0, 0.0), "ARIA": Vector3(-0.008, 0.0, 0.0), "VSP": Vector3(-0.0171, 0.0, 0.0), "NEON": Vector3(-0.1341, 0.0, 0.0), "S13": Vector3(-0.0696, 0.0, 0.0), "FIN": Vector3(-0.0286, 0.0, 0.0), "KRG": Vector3(-0.0146, 0.0, 0.0), "AST": Vector3(-0.0653, 0.0, 0.0), "C": Vector3(-0.0391, 0.0, 0.0), "RBC": Vector3(-0.0524, 0.0, 0.0), "RBD": Vector3(-0.0706, 0.0, 0.0), "RBG": Vector3(-0.0484, 0.0, 0.0), "RBH": Vector3(-0.0101, 0.0, 0.0), "MAR": Vector3(-0.0216, 0.0, 0.0076), "TWN": Vector3(-0.0233, 0.0, 0.0)},
    "BAN": {"D02": Vector3(-0.008, 0.0, 0.0), "S13": Vector3(-0.0364, 0.0127, 0.0), "NEON": Vector3(-0.0945, 0.0, 0.0), "AST": Vector3(-0.0325, 0.0, 0.0), "C": Vector3(-0.008, 0.0, 0.0), "RBC": Vector3(-0.0294, 0.0, 0.0), "RBD": Vector3(-0.0503, 0.0, 0.0), "RBG": Vector3(-0.0164, 0.0, 0.0)},
    "MAK": {"NEON": Vector3(-0.0805, 0.0122, -0.0269), "S13": Vector3(-0.0356, 0.0, 0.0), "AST": Vector3(-0.0302, 0.0, 0.0), "RBC": Vector3(-0.0132, 0.0, -0.0046), "RBD": Vector3(-0.0365, 0.0, 0.0)},
}
## 他機の腕を自機の胴へ付ける時の追加の移動。
const ARMS_WITH := {
    "GAI": {"NEON": Vector3(-0.0166, 0.0058, -0.0058)},
    "KAM": {"NEON": Vector3(-0.0235, 0.0, 0.0)},
    "BEN": {},
    "BAN": {"NEON": Vector3(-0.0196, 0.0, 0.0)},
    "MAK": {"FLR": Vector3(0.0, 0.0, -0.012), "SOH": Vector3(-0.008, 0.0, 0.0), "NEON": Vector3(-0.0231, 0.0081, -0.0081), "S04": Vector3(-0.0175, 0.0, 0.0)},
}
## 頭の上下。自機の頭を他機の胴へ / 他機の頭を自機の胴へ。
const HEAD_ON := {
    "GAI": {"S01": -0.0117, "AST": -0.021},
    "KAM": {},
    "BEN": {"VSP": -0.016, "S01": -0.0266, "KRG": -0.0198, "AST": -0.0344, "SUI": -0.0115},
    "BAN": {"VSP": -0.0125, "KRG": -0.0164, "AST": -0.0323, "S01": -0.0245},
    "MAK": {},
}
const HEAD_WITH := {
    "GAI": {"S13": -0.011, "CRW": -0.014},
    "KAM": {},
    "BEN": {},
    "BAN": {"S13": -0.019, "CRW": -0.010},
    "MAK": {"SHR": -0.0285, "CRW": -0.030, "FLR": -0.0285, "S13": -0.025, "PAK": -0.0145, "IVR": -0.0101, "BAN": -0.0161, "BEN": -0.0162, "TIN": -0.0285, "RBA": -0.015, "RBG": -0.0195, "RBH": -0.0144},
}
## 背部。自機の背部を他機の胴へ / 他機の背部を自機の胴へ。"" は書いていない機体の値。
const PACK_ON := {
    "GAI": {"SOH": Vector3(0.0, 0.0, 0.1882), "DME": Vector3(0.0, 0.0, 0.1807), "WHT": Vector3(0.0, 0.0, 0.1548), "D02": Vector3(0.0, 0.0, 0.1539), "ARIA": Vector3(0.0, 0.0, 0.0985), "VSP": Vector3(0.0, 0.0, 0.0932), "R07": Vector3(0.0, 0.0, 0.0431), "S13": Vector3(0.0, 0.0, 0.1797), "S01": Vector3(0.0, 0.0, 0.1204), "FIN": Vector3(0.0, 0.0, 0.1623), "TIN": Vector3(0.0, 0.0, 0.1641), "PAK": Vector3(0.0, 0.0, 0.153), "ORG": Vector3(0.0, 0.0, 0.1684), "KRG": Vector3(0.0, 0.0, 0.0959), "AST": Vector3(0.0, 0.0, 0.0933), "IVR": Vector3(0.0, 0.0, 0.1096), "C": Vector3(0.0, 0.0, 0.1548), "SUI": Vector3(0.0, 0.0, 0.045), "RBA": Vector3(0.036, -0.096, 0.155), "RBC": Vector3(0.0, -0.024, 0.092), "RBD": Vector3(0.0, 0.0, 0.1886), "RBG": Vector3(0.0, 0.0, 0.1773), "RBH": Vector3(0.012, -0.156, 0.107), "MAR": Vector3(0.0, 0.0, 0.2066), "TWN": Vector3(0.0, 0.0, 0.1291)},
    "KAM": {"SOH": Vector3(0.0, -0.18, 0.0853), "DME": Vector3(0.0, -0.18, 0.0735), "WHT": Vector3(0.0, -0.18, 0.0594), "D02": Vector3(0.0, -0.18, 0.0597), "ARIA": Vector3(0.0, -0.18, 0.022), "VSP": Vector3(0.0, -0.18, 0.0), "R07": Vector3(0.0, -0.18, 0.0), "S13": Vector3(0.0, -0.18, 0.1329), "S01": Vector3(0.0, -0.18, 0.0512), "FIN": Vector3(0.0, -0.18, 0.073), "TIN": Vector3(0.0, -0.18, 0.0656), "PAK": Vector3(0.0, -0.18, 0.0482), "ORG": Vector3(0.0, -0.18, 0.1521), "KRG": Vector3(0.0, -0.18, 0.0113), "AST": Vector3(0.0, -0.18, -0.016), "IVR": Vector3(0.0, -0.18, 0.047), "C": Vector3(0.0, -0.18, 0.0594), "SUI": Vector3(0.0, -0.18, -0.0607), "RBA": Vector3(-0.024, -0.228, 0.048), "RBC": Vector3(0.0, -0.18, -0.0192), "RBD": Vector3(0.0, -0.18, 0.2157), "RBG": Vector3(0.0, -0.18, 0.0891), "RBH": Vector3(0.0, -0.288, 0.011), "MAR": Vector3(0.0, -0.18, 0.2099), "TWN": Vector3(0.0, -0.18, 0.1637)},
    "BEN": {"SOH": Vector3(0.0, 0.0, 0.0634), "DME": Vector3(0.0, 0.0, 0.082), "ARIA": Vector3(0.0, 0.0, 0.0187), "R07": Vector3(0.0, 0.0, -0.0733), "S13": Vector3(0.0, 0.0, 0.0755), "S01": Vector3(0.0, 0.0, 0.0235), "FIN": Vector3(0.0, 0.0, 0.0298), "TIN": Vector3(0.0, 0.0, 0.0708), "PAK": Vector3(0.0, 0.0, 0.0751), "ORG": Vector3(0.0, 0.0, 0.0436), "KRG": Vector3(0.0, 0.0, -0.0174), "AST": Vector3(0.0, 0.0, -0.015), "SUI": Vector3(0.0, 0.0, 0.0233), "RBA": Vector3(0.0, 0.0, -0.0163), "RBC": Vector3(0.0, 0.0, 0.0157), "RBD": Vector3(0.0, 0.0, 0.0842), "RBG": Vector3(0.0, 0.0, 0.0527), "RBH": Vector3(0.0, 0.0, -0.0233), "MAR": Vector3(0.0, 0.0, -0.0285), "TWN": Vector3(0.0, 0.0, -0.0357)},
    "MAK": {"SHR": Vector3(-0.144, -0.024, -0.11), "SOH": Vector3(-0.144, -0.024, -0.1684), "DME": Vector3(-0.144, -0.024, -0.1782), "WHT": Vector3(-0.144, -0.024, -0.2056), "D02": Vector3(-0.144, -0.024, -0.2138), "ARIA": Vector3(-0.144, -0.024, -0.2727), "VSP": Vector3(-0.144, -0.024, -0.2192), "R07": Vector3(-0.144, -0.024, -0.2414), "S13": Vector3(-0.144, -0.024, -0.0292), "S01": Vector3(-0.144, -0.024, -0.3127), "FIN": Vector3(-0.144, -0.024, -0.209), "TIN": Vector3(-0.144, -0.024, -0.2026), "PAK": Vector3(-0.144, -0.024, -0.2051), "ORG": Vector3(-0.144, -0.024, -0.1292), "KRG": Vector3(-0.144, -0.024, -0.2584), "IVR": Vector3(-0.144, -0.024, -0.127), "C": Vector3(-0.144, -0.024, -0.2056), "AST": Vector3(-0.144, -0.024, -0.2), "SUI": Vector3(-0.144, -0.024, -0.2655), "RBD": Vector3(-0.144, -0.024, -0.1182), "RBG": Vector3(-0.168, -0.024, -0.179), "RBA": Vector3(-0.264, -0.036, -0.185), "RBC": Vector3(-0.264, -0.024, -0.24), "RBH": Vector3(-0.3, -0.048, -0.228), "MAR": Vector3(-0.144, -0.024, 0.2656), "TWN": Vector3(-0.144, -0.024, 0.2816)},
}
const PACK_WITH := {
    "GAI": {"SOH": Vector3(0.0, 0.0, 0.1171), "KAM": Vector3(0.0, -0.18, 0.1053), "WHT": Vector3(0.0, 0.0, 0.0351), "D02": Vector3(0.0, 0.0, 0.0351), "S13": Vector3(0.0, 0.0, 0.0348), "ORG": Vector3(0.0, 0.0, 0.1966), "ARIA": Vector3(0.0, 0.0, 0.0794), "S01": Vector3(0.0, 0.0, 0.1204), "KRG": Vector3(0.0, 0.0, 0.1611), "BEN": Vector3(0.0, 0.0, 0.1572), "VSP": Vector3(0.0, 0.0, 0.0381), "FIN": Vector3(0.0, 0.0, 0.0855), "AST": Vector3(0.0, 0.0, 0.1195), "MAK": Vector3(-0.144, -0.024, -0.1305), "R07": Vector3(0.0, 0.0, 0.0455), "PAK": Vector3(0.0, 0.0, 0.0405), "C": Vector3(0.0, 0.0, 0.0945), "SUI": Vector3(0.0, 0.0, 0.1033), "RBA": Vector3(0.0, 0.0, 0.0894), "RBC": Vector3(0.0, 0.0, 0.1033), "RBD": Vector3(0.0, -0.17, 0.0265), "RBG": Vector3(0.0, 0.0, 0.0734), "RBH": Vector3(0.0, 0.0, 0.1516)},
    "KAM": {"SOH": Vector3(0.0, 0.0, 0.3313), "WHT": Vector3(0.0, 0.0, 0.2896), "ARIA": Vector3(0.0, 0.0, 0.2901), "S01": Vector3(0.0, 0.0, 0.3559), "KRG": Vector3(0.0, 0.0, 0.3874), "BEN": Vector3(0.0, 0.0, 0.3718), "VSP": Vector3(0.0, 0.0, 0.276), "FIN": Vector3(0.0, 0.0, 0.2915), "AST": Vector3(0.0, 0.0, 0.3162), "MAK": Vector3(0.0, 0.0, -0.0261), "R07": Vector3(0.0, 0.0, 0.2932), "PAK": Vector3(0.0, 0.0, 0.284), "C": Vector3(0.0, 0.0, 0.3318), "D02": Vector3(0.0, 0.0, 0.2896), "S13": Vector3(0.0, 0.0, 0.3104), "ORG": Vector3(0.0, 0.0, 0.4248), "GAI": Vector3(0.0, 0.0, 0.4345), "SUI": Vector3(0.0, 0.0, 0.3312), "RBA": Vector3(0.0, 0.0, 0.3279), "RBC": Vector3(0.0, 0.0, 0.3466), "RBD": Vector3(0.0, -0.17, 0.261), "RBG": Vector3(0.0, 0.0, 0.3179), "RBH": Vector3(0.0, 0.0, 0.3991)},
    "BEN": {"SOH": Vector3(0.0, 0.0, -0.0329), "KAM": Vector3(0.0, -0.18, -0.0195), "WHT": Vector3(0.0, 0.0, -0.0858), "VSP": Vector3(0.0, 0.0, -0.0843), "FIN": Vector3(0.0, 0.0, -0.081), "AST": Vector3(0.0, 0.0, -0.0528), "MAK": Vector3(-0.144, -0.024, -0.2992), "R07": Vector3(0.0, 0.0, -0.0743), "PAK": Vector3(0.0, 0.0, -0.0809), "C": Vector3(0.0, 0.0, -0.0355), "D02": Vector3(0.0, 0.0, -0.0858), "S13": Vector3(0.0, 0.0, -0.0862), "ORG": Vector3(0.0, 0.0, 0.0752), "GAI": Vector3(0.0, 0.0, 0.0473), "ARIA": Vector3(0.0, 0.0, -0.0786), "KRG": Vector3(0.0, 0.0, 0.0575), "SUI": Vector3(0.0, 0.0, -0.0432), "RBA": Vector3(0.0, 0.0, -0.0298), "RBC": Vector3(0.0, 0.0, -0.0181), "RBD": Vector3(0.0, -0.17, -0.0954), "RBG": Vector3(0.0, 0.0, -0.0451), "RBH": Vector3(0.0, 0.0, 0.0119)},
    "BAN": {"SOH": Vector3(0.0, 0.0, -0.0644), "KAM": Vector3(0.0, -0.18, -0.0369), "WHT": Vector3(0.0, 0.0, 0.0166), "R07": Vector3(0.0, 0.0, -0.0166), "PAK": Vector3(0.0, 0.0, 0.0094), "C": Vector3(0.0, 0.0, 0.0348), "MAK": Vector3(-0.144, -0.024, -0.248), "D02": Vector3(0.0, 0.0, 0.0166), "ORG": Vector3(0.0, 0.0, 0.1154), "GAI": Vector3(0.0, 0.0, 0.1061), "ARIA": Vector3(0.0, 0.0, 0.0589), "S01": Vector3(0.0, 0.0, 0.0544), "KRG": Vector3(0.0, 0.0, 0.0684), "VSP": Vector3(0.0, 0.0, -0.0501), "FIN": Vector3(0.0, 0.0, 0.0316), "AST": Vector3(0.0, 0.0, 0.076), "BEN": Vector3(0.0, 0.0, 0.0884), "S13": Vector3(0.0, -0.235, 0.0), "SUI": Vector3(0.0, 0.0, 0.0845), "RBA": Vector3(0.0, 0.0, 0.0235), "RBC": Vector3(0.0, 0.0, 0.0354), "RBD": Vector3(0.0, -0.17, -0.0302), "RBG": Vector3(0.0, 0.0, 0.0122), "RBH": Vector3(0.0, 0.0, 0.0651)},
    "MAK": {"SOH": Vector3(0.0, 0.0, 0.3281), "KAM": Vector3(0.0, -0.18, 0.3149), "WHT": Vector3(0.0, 0.0, 0.2514), "D02": Vector3(0.0, 0.0, 0.2514), "S13": Vector3(0.0, 0.0, 0.3635), "ORG": Vector3(0.0, 0.0, 0.4079), "GAI": Vector3(0.0, 0.0, 0.4053), "ARIA": Vector3(0.0, 0.0, 0.2749), "S01": Vector3(0.0, 0.0, 0.3294), "KRG": Vector3(0.0, 0.0, 0.4185), "VSP": Vector3(0.0, 0.0, 0.2544), "FIN": Vector3(0.0, 0.0, 0.2701), "AST": Vector3(0.0, 0.0, 0.3056), "BEN": Vector3(0.0, 0.0, 0.3384), "R07": Vector3(0.0, 0.0, 0.2616), "PAK": Vector3(0.0, 0.0, 0.2547), "C": Vector3(0.0, 0.0, 0.3015), "SUI": Vector3(0.0, 0.0, 0.3163), "RBA": Vector3(0.0, 0.0, 0.2881), "RBC": Vector3(0.0, 0.0, 0.3149), "RBD": Vector3(0.0, -0.17, 0.2429), "RBG": Vector3(0.0, 0.0, 0.2871), "RBH": Vector3(0.0, 0.0, 0.3422)},
}
## 腰。自機の胴を他機の脚へ / 他機の胴を自機の脚へ載せる時に、胴を動かす量。
const WAIST_ON := {
    "GAI": {},
    "KAM": {},
    "BEN": {},
    "BAN": {},
    "MAK": {},
}
const WAIST_WITH := {
    "GAI": {"WHT": Vector3(0.0, -0.0319, 0.0), "D02": Vector3(0.0, -0.0319, 0.0), "ARIA": Vector3(0.0, -0.0172, 0.0), "NEON": Vector3(0.0, -0.062, 0.0), "FIN": Vector3(0.0, -0.0252, 0.0), "PAK": Vector3(0.0, -0.0228, 0.0), "C": Vector3(0.0, -0.0319, 0.0)},
    "KAM": {"FLR": Vector3(0.0, -0.005, 0.0), "SOH": Vector3(0.0, -0.055, 0.0), "DME": Vector3(0.0, -0.026, 0.0), "WHT": Vector3(0.0, -0.0787, 0.0), "D02": Vector3(0.0, -0.0787, 0.0), "ARIA": Vector3(0.0, -0.0649, 0.0), "NEON": Vector3(0.0, -0.1124, 0.0), "S13": Vector3(0.0, -0.0223, -0.0067), "FIN": Vector3(0.0, -0.0737, 0.0), "PAK": Vector3(0.0, -0.0734, 0.0), "ORG": Vector3(0.0, -0.063, -0.0189), "KRG": Vector3(0.0, -0.0205, 0.0), "AST": Vector3(0.0, -0.0315, 0.0), "IVR": Vector3(0.0, -0.0461, 0.0), "C": Vector3(0.0, -0.0787, 0.0), "SUI": Vector3(0.0, -0.0521, 0.0), "MAR": Vector3(0.0, -0.0247, 0.0), "TWN": Vector3(0.0, -0.0247, 0.0)},
    "BEN": {"SOH": Vector3(0.0, -0.018, 0.0), "WHT": Vector3(0.0, -0.0539, 0.0), "D02": Vector3(0.0, -0.054, 0.0), "ARIA": Vector3(0.0, -0.0403, 0.0), "NEON": Vector3(0.0, -0.0861, 0.0), "FIN": Vector3(0.0, -0.0125, 0.0), "PAK": Vector3(0.0, -0.0267, 0.0), "ORG": Vector3(0.0, -0.0257, 0.0), "IVR": Vector3(0.0, -0.0207, 0.0), "C": Vector3(0.0, -0.054, 0.0), "SUI": Vector3(0.0, -0.027, 0.0)},
    "BAN": {"FLR": Vector3(0.0, -0.033, 0.0), "SOH": Vector3(0.0, -0.07, 0.0), "DME": Vector3(0.0, -0.05, 0.0), "ARIA": Vector3(0.0, -0.0788, 0.0), "NEON": Vector3(0.0, -0.1221, 0.0366), "AST": Vector3(0.0, -0.0585, 0.0), "WHT": Vector3(0.0, -0.0995, 0.0), "R07": Vector3(0.0, -0.0207, 0.0), "ORG": Vector3(0.0, -0.0762, 0.0), "D02": Vector3(0.0, -0.0997, 0.0), "FIN": Vector3(0.0, -0.084, 0.0), "KRG": Vector3(0.0, -0.0497, 0.0), "VSP": Vector3(0.0, -0.0215, 0.0064), "S13": Vector3(0.0, -0.0651, 0.0), "PAK": Vector3(0.0, -0.0973, 0.0), "IVR": Vector3(0.0, -0.0608, 0.0), "C": Vector3(0.0, -0.0997, 0.0), "SUI": Vector3(0.0, -0.072, 0.0), "MAR": Vector3(0.0, -0.0544, 0.0), "TWN": Vector3(0.0, -0.0544, 0.0), "HKG": Vector3(0.0, -0.0173, 0.0)},
    "MAK": {"FLR": Vector3(0.0, -0.0275, 0.0), "VSP": Vector3(0.0, -0.0198, 0.006), "NEON": Vector3(0.0, -0.0725, -0.0217), "ORG": Vector3(0.0, -0.0731, 0.0), "KRG": Vector3(0.0, -0.045, 0.0), "IVR": Vector3(0.0, -0.0162, 0.0), "SUI": Vector3(0.0, -0.0471, 0.0), "MAR": Vector3(0.0, -0.0284, -0.0085), "TWN": Vector3(0.0, -0.0353, -0.0106)},
}

## 廃材機でない脚へ、他機の胴を載せる時の腰。ここに無い組は動かさない
const WAIST_OTHER := {
    "RAI": {"NEON": Vector3(0.0, -0.022, 0.0), "SUI": Vector3(0.0, -0.016, 0.0)},
    "TAR": {"NEON": Vector3(0.0, -0.077, 0.0), "SUI": Vector3(0.0, -0.01, 0.017)},
    "FUJ": {"NEON": Vector3(0.0, -0.09, 0.0), "SUI": Vector3(0.0, -0.013, -0.016)},
}

static func has(set_id: String) -> bool:
    return set_id in SETS


static func any(sets: Array) -> bool:
    for set_id: String in sets:
        if set_id in SETS:
            return true
    return false


static func pick(table: Dictionary, own: String, other: String) -> Vector3:
    var row: Dictionary = table.get(own, {})
    return row.get(other, row.get("", Vector3.ZERO))


## 組み合わせの、肩の追加の移動（右）。どちらも廃材機でなければ使わない。
static func shoulder(torso: String, arms: String, common_arms: Vector3) -> Vector3:
    if torso == arms:
        return Vector3.ZERO
    if torso == "C":
        # C の胴だけは肩が共通の位置のままなので、肩軸の差を引かない。
        return pick(ARMS_ON, arms, torso)
    var shift := Vector3.ZERO
    if has(torso):
        shift += SEAT[torso] + common_arms + pick(ARMS_WITH, torso, arms)
    if has(arms):
        shift += -SEAT[arms] + (Vector3.ZERO if has(torso) else pick(ARMS_ON, arms, torso))
    return shift


static func neck(head: String, torso: String) -> Variant:
    if head == torso or not (has(head) or has(torso)):
        return null
    if has(torso) and (HEAD_WITH[torso] as Dictionary).has(head):
        return HEAD_WITH[torso][head]
    if has(head):
        return (HEAD_ON[head] as Dictionary).get(torso, (HEAD_ON[head] as Dictionary).get("", 0.0))
    return (HEAD_WITH[torso] as Dictionary).get("", 0.0)


static func waist(torso: String, legs: String) -> Vector3:
    if torso == legs:
        return Vector3.ZERO
    if WAIST_OTHER.has(legs) and not has(torso):
        return pick(WAIST_OTHER, legs, torso)
    if has(torso) and (WAIST_ON[torso] as Dictionary).has(legs):
        return WAIST_ON[torso][legs]
    if has(legs):
        return pick(WAIST_WITH, legs, torso)
    return pick(WAIST_ON, torso, legs) if has(torso) else Vector3.ZERO


static func pack(torso: String, booster: String) -> Vector3:
    if torso == booster:
        return Vector3.ZERO
    if has(torso) and (PACK_WITH[torso] as Dictionary).has(booster):
        return PACK_WITH[torso][booster]
    if has(booster):
        return pick(PACK_ON, booster, torso)
    return pick(PACK_WITH, torso, booster) if has(torso) else Vector3.ZERO
