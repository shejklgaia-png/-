extends RefCounted
## 三面図から起こした新しい機体の位置合わせの表。骨の位置、握り、混成の座りをここへまとめる。
## seat は共通の肩軸からの差(右肩。左は鏡)。bind は枠ごとの骨の位置。
## arms_on/on_arms: 肩の寄せ(自分の腕を他機の胴へ / 自分の胴へ他機の腕)、back/pack_on: 背部(自分の胴へ他機 / 自分の背部を他機へ)
## r24_reach: T03の胴の肩の輪の中心から、この腕の肩軸までの外向きの距離
## head_on/on_head: 首の高さ(自分の頭を他機へ / 自分の胴へ他機の頭)、over/under: 腰(自分の胴を他機の脚へ / 自分の脚へ他機の胴)
const SETS := {
    # 環翼機
    "RNG": {
        "bind": {
            "head": {"Head": Vector3(0.0, 0.123968, 0.014304)},
            "torso": {"Torso": Vector3(0.0, 0.147207, -0.018995), "Chest": Vector3(0.0, 0.132962, 0.006332), "Neck": Vector3(0.0, 0.224638, -0.0111)},
            "arms": {"Forearm_L": Vector3(-0.266689, 0.0, 0.0), "Forearm_R": Vector3(0.266689, 0.0, 0.0), "Hand_L": Vector3(-0.321725, 0.0, 0.0), "Hand_R": Vector3(0.321725, 0.0, 0.0)},
            "legs": {"Waist": Vector3(0.0, 1.189944, 0.0), "Thigh_L": Vector3(-0.162112, 0.028007, -0.028531), "Thigh_R": Vector3(0.162112, 0.028007, -0.028531), "LowerLeg_L": Vector3(0.0, -0.427507, -0.000646), "LowerLeg_R": Vector3(0.0, -0.427507, -0.000646), "Foot_L": Vector3(0.0, -0.5735, 0.000646), "Foot_R": Vector3(0.0, -0.5735, 0.000646)},
        },
        "shoulder": {"Shoulder_L": Vector3(-0.2384, 0.176958, 0.050884), "Shoulder_R": Vector3(0.2384, 0.176958, 0.050884), "UpperArm_L": Vector3(0.0, 0.0, 0.0), "UpperArm_R": Vector3(0.0, 0.0, 0.0)},
        "seat": Vector3(-0.02594, 0.026585, -0.025094),
        "grip": Vector3(0.094311, -0.035073, 0.0),
        "shield_lift": -0.0465,
        "r24_reach": 0.105,
        "arms_on": {"NEON": Vector3(-0.0126, 0.0, 0.0)},
        "on_arms": {"C": Vector3(-0.157, 0.0, 0.0), "WHT": Vector3(-0.0574, 0.0, 0.0), "D02": Vector3(-0.0578, 0.0, 0.0), "ARIA": Vector3(-0.0582, 0.0, 0.0), "VSP": Vector3(-0.0774, 0.0, 0.0), "R07": Vector3(-0.0897, 0.0, 0.0), "S04": Vector3(-0.096, 0.0, 0.0), "NEON": Vector3(-0.1007, 0.0, 0.0), "S01": Vector3(-0.0438, 0.0, 0.0), "FIN": Vector3(-0.0461, 0.0, 0.0), "TIN": Vector3(-0.059, 0.0, 0.0), "KRG": Vector3(-0.0324, 0.0, 0.0), "AST": Vector3(-0.009, 0.0, 0.0), "SUI": Vector3(-0.0556, 0.0, 0.0), "RBA": Vector3(-0.0107, 0.0, 0.0), "RBC": Vector3(-0.0202, 0.0, 0.0), "MAR": Vector3(-0.0166, 0.0, 0.0), "TWN": Vector3(-0.0212, 0.0, 0.0), "GAI": Vector3(-0.0912, 0.0, 0.0), "KAM": Vector3(-0.0834, 0.0, 0.0), "BEN": Vector3(-0.0747, 0.0, 0.0), "BAN": Vector3(-0.0457, 0.0, 0.0), "MAK": Vector3(-0.0364, 0.0, 0.0), "HKG": Vector3(-0.0646, 0.0, 0.0), "SWF": Vector3(-0.0198, 0.0, 0.0)},
        "back": {"WHT": Vector3(0.0, 0.0, -0.0422), "D02": Vector3(0.0, 0.0, -0.0422), "VSP": Vector3(0.0, 0.0, -0.0192), "PAK": Vector3(0.0, 0.0, -0.0068), "S13": Vector3(0.0, -0.13, -0.099), "RBA": Vector3(0.0, 0.0, -0.0112), "RBD": Vector3(0.0, 0.0, -0.0553), "KAM": Vector3(0.0, -0.18, -0.0074), "MAK": Vector3(-0.21, -0.024, -0.2), "GAI": Vector3(0.0, 0.0, 0.1021), "BEN": Vector3(0.0, 0.0, -0.0001), "RIN": Vector3(0.0, 0.0, -0.0884), "SWF": Vector3(0.0, 0.0, -0.0189)},
        "pack_on": {"VSP": Vector3(0.0, 0.0, 0.0488), "S01": Vector3(0.0, 0.0, 0.0223), "BLD": Vector3(0.0, -0.03, -0.003), "WHT": Vector3(0.0, 0.0, 0.0466), "ARIA": Vector3(0.0, 0.0, 0.022), "TIN": Vector3(0.0, 0.0, 0.0712), "ORG": Vector3(0.0, 0.0, 0.0605), "RBG": Vector3(0.0, 0.0, 0.0907), "MAR": Vector3(0.0, 0.0, 0.1095), "GAI": Vector3(0.0, 0.0, 0.0883), "MAK": Vector3(0.0, 0.0, 0.3042), "D02": Vector3(0.0, 0.0, 0.0466), "S13": Vector3(0.0, 0.0, 0.0929), "FIN": Vector3(0.0, 0.0, 0.076), "PAK": Vector3(0.0, 0.0, 0.0509), "RBA": Vector3(0.0, 0.0, 0.0341), "RBD": Vector3(0.0, 0.0, 0.1284), "TWN": Vector3(0.0, 0.0, 0.0505), "KAM": Vector3(0.0, 0.0, 0.3401), "HKG": Vector3(0.0, 0.0, 0.0384), "HWK": Vector3(0.0, 0.0, 0.0255), "DOM": Vector3(0.0, 0.0, 0.1005), "GRN": Vector3(0.0, 0.0, 0.1005), "RIN": Vector3(0.0, 0.0, 0.0837), "VAL": Vector3(0.0, 0.0, 0.0519), "OBS": Vector3(0.0, 0.0, -0.0088), "SND": Vector3(0.0, 0.0, 0.0485), "SWF": Vector3(0.0, 0.0, 0.0714)},
        "head_on": {"S01": -0.0183, "AST": -0.0213, "VSP": -0.0105, "KRG": -0.0123, "SUI": -0.0078, "MAK": -0.0111},
        "on_head": {},
        "over": {"BAN": Vector3(0.0, -0.0199, 0.0)},
        "under": {},
    },
    # 単眼機
    "MNO": {
        "bind": {
            "head": {"Head": Vector3(0.0, 0.052448, -0.038144)},
            "torso": {"Torso": Vector3(0.0, 0.147207, -0.018995), "Chest": Vector3(0.0, 0.132962, 0.006332), "Neck": Vector3(0.0, 0.238942, -0.139836)},
            "arms": {"Forearm_L": Vector3(-0.360315, 0.0, 0.0), "Forearm_R": Vector3(0.360315, 0.0, 0.0), "Hand_L": Vector3(-0.425195, 0.0, 0.0), "Hand_R": Vector3(0.425195, 0.0, 0.0)},
            "legs": {"Waist": Vector3(0.0, 1.15251, 0.0), "Thigh_L": Vector3(-0.27416, -0.000601, -0.009459), "Thigh_R": Vector3(0.27416, -0.000601, -0.009459), "LowerLeg_L": Vector3(0.0, -0.457864, -0.000918), "LowerLeg_R": Vector3(0.0, -0.457864, -0.000918), "Foot_L": Vector3(0.0, -0.489021, 0.000918), "Foot_R": Vector3(0.0, -0.489021, 0.000918)},
        },
        "shoulder": {"Shoulder_L": Vector3(-0.228864, 0.262782, 0.003204), "Shoulder_R": Vector3(0.228864, 0.262782, 0.003204), "UpperArm_L": Vector3(0.0, 0.0, 0.0), "UpperArm_R": Vector3(0.0, 0.0, 0.0)},
        "seat": Vector3(-0.035476, 0.112409, -0.072774),
        "grip": Vector3(0.090211, -0.036885, 0.0),
        "shield_lift": -0.0115,
        "r24_reach": 0.108,
        "arms_on": {"NEON": Vector3(-0.0104, 0.0, 0.0)},
        "on_arms": {"C": Vector3(-0.176, 0.0, 0.0), "WHT": Vector3(-0.0571, 0.0, 0.0), "D02": Vector3(-0.0579, 0.0, 0.0), "ARIA": Vector3(-0.0722, 0.0, 0.0), "VSP": Vector3(-0.0769, 0.0, 0.0), "R07": Vector3(-0.0824, 0.0, 0.0), "S04": Vector3(-0.1063, 0.0, 0.0), "NEON": Vector3(-0.1073, 0.0, 0.0), "S01": Vector3(-0.0497, 0.0, 0.0), "FIN": Vector3(-0.05, 0.0, 0.0), "TIN": Vector3(-0.0732, 0.0, 0.0), "KRG": Vector3(-0.0323, 0.0, 0.0), "AST": Vector3(-0.0146, 0.0, 0.0), "SUI": Vector3(-0.0646, 0.0, 0.0), "RBA": Vector3(-0.0072, 0.0, 0.0), "RBC": Vector3(-0.0068, 0.0, 0.0), "MAR": Vector3(-0.0309, 0.0, 0.0), "TWN": Vector3(-0.0328, 0.0, 0.0), "GAI": Vector3(-0.1011, 0.0, 0.0), "KAM": Vector3(-0.0718, -0.015, 0.0), "BEN": Vector3(-0.0586, -0.03, 0.0), "BAN": Vector3(-0.0627, 0.0, 0.0), "MAK": Vector3(-0.0518, 0.0, 0.0), "HKG": Vector3(-0.0473, -0.03, 0.0), "SND": Vector3(-0.016, 0.0, 0.0), "SWF": Vector3(-0.0336, 0.0, 0.0)},
        "back": {"WHT": Vector3(0.0, 0.0, -0.0172), "D02": Vector3(0.0, 0.0, -0.0172), "ARIA": Vector3(0.0, 0.015, -0.0379), "S13": Vector3(0.0, -0.13, -0.062), "KAM": Vector3(0.0, -0.18, 0.0504), "MAK": Vector3(-0.144, -0.024, -0.2986), "GAI": Vector3(0.0, 0.0, 0.1015), "BEN": Vector3(0.0, 0.0, 0.0531), "RIN": Vector3(0.0, 0.0, -0.0313)},
        "pack_on": {},
        "head_on": {},
        "on_head": {},
        "over": {"GAI": Vector3(0.0, -0.0147, 0.0), "KAM": Vector3(0.0, -0.0664, 0.0), "BEN": Vector3(0.0, -0.03, 0.0), "BAN": Vector3(0.0, -0.0789, 0.0)},
        "under": {},
    },
    # 棘冠機
    "SPK": {
        "bind": {
            "head": {"Head": Vector3(0.0, 0.104896, -0.02384)},
            "torso": {"Torso": Vector3(0.0, 0.147207, -0.018995), "Chest": Vector3(0.0, 0.132962, 0.006332), "Neck": Vector3(0.0, 0.227022, -0.101691)},
            "arms": {"Forearm_L": Vector3(-0.319865, 0.0, 0.0), "Forearm_R": Vector3(0.319865, 0.0, 0.0), "Hand_L": Vector3(-0.352969, 0.0, 0.0), "Hand_R": Vector3(0.352969, 0.0, 0.0)},
            "legs": {"Waist": Vector3(0.0, 1.22399, 0.0), "Thigh_L": Vector3(-0.221712, 0.016087, 0.028685), "Thigh_R": Vector3(0.221712, 0.016087, 0.028685), "LowerLeg_L": Vector3(0.0, -0.470235, -0.019637), "LowerLeg_R": Vector3(0.0, -0.470235, -0.019637), "Foot_L": Vector3(0.0, -0.505218, 0.019637), "Foot_R": Vector3(0.0, -0.505218, 0.019637)},
        },
        "shoulder": {"Shoulder_L": Vector3(-0.324224, 0.212718, 0.017508), "Shoulder_R": Vector3(0.324224, 0.212718, 0.017508), "UpperArm_L": Vector3(0.0, 0.0, 0.0), "UpperArm_R": Vector3(0.0, 0.0, 0.0)},
        "seat": Vector3(0.059884, 0.062345, -0.05847),
        "grip": Vector3(0.102512, -0.035073, 0.0),
        "shield_lift": -0.0484,
        "r24_reach": 0.186,
        "arms_on": {},
        "on_arms": {"C": Vector3(-0.2, 0.0, 0.0), "WHT": Vector3(-0.1215, 0.0, 0.0), "D02": Vector3(-0.121, 0.0, 0.0), "ARIA": Vector3(-0.1328, 0.0, 0.0), "VSP": Vector3(-0.1347, 0.0, 0.0), "R07": Vector3(-0.1613, 0.0, 0.0), "S04": Vector3(-0.1757, 0.0, 0.0), "NEON": Vector3(-0.1737, 0.0, 0.0), "S13": Vector3(-0.0588, 0.0, 0.0), "S01": Vector3(-0.1072, 0.0, 0.0), "FIN": Vector3(-0.126, 0.0, 0.0), "TIN": Vector3(-0.1329, 0.0, 0.0), "PAK": Vector3(-0.0569, 0.0, 0.0), "ORG": Vector3(-0.0561, 0.0, 0.0), "KRG": Vector3(-0.0994, 0.0, -0.015), "AST": Vector3(-0.0862, 0.0, 0.0), "IVR": Vector3(-0.041, 0.0, 0.0), "MNO": Vector3(-0.023, 0.0, 0.0), "RNG": Vector3(-0.0252, 0.0, 0.0), "BLD": Vector3(-0.0221, 0.0, 0.0), "TAL": Vector3(-0.0662, 0.0, 0.0), "SUI": Vector3(-0.1193, 0.0, 0.0), "RBA": Vector3(-0.0654, 0.0, 0.0), "RBC": Vector3(-0.076, 0.0, 0.0), "RBD": Vector3(-0.047, 0.0, 0.0), "RBG": Vector3(-0.0595, 0.0, 0.0), "RBH": Vector3(-0.0566, 0.0, 0.0), "MAR": Vector3(-0.0744, 0.0, 0.0), "TWN": Vector3(-0.0806, 0.0, 0.0), "GAI": Vector3(-0.1557, 0.0, 0.0), "KAM": Vector3(-0.1436, 0.0, 0.0), "BEN": Vector3(-0.1359, 0.0, 0.0), "BAN": Vector3(-0.1085, 0.0, 0.0), "MAK": Vector3(-0.0965, 0.0, 0.0), "HKG": Vector3(-0.1268, 0.0, 0.0), "HWK": Vector3(-0.0277, 0.0, 0.0), "RIN": Vector3(-0.0424, 0.0, 0.0), "VAL": Vector3(-0.0309, 0.0, 0.0), "OBS": Vector3(-0.0293, 0.0, 0.0), "SND": Vector3(-0.065, 0.0, 0.0), "SWF": Vector3(-0.0805, 0.0, 0.0)},
        "back": {"WHT": Vector3(0.0, 0.0, -0.039), "D02": Vector3(0.0, 0.0, -0.039), "ARIA": Vector3(0.0, 0.0, -0.0807), "VSP": Vector3(0.0, 0.0, -0.0159), "AST": Vector3(0.0, 0.0, -0.0627), "S13": Vector3(0.0, -0.13, -0.092), "SUI": Vector3(0.0, 0.0, -0.0124), "RBA": Vector3(0.0, 0.0, -0.0074), "RBD": Vector3(0.0, 0.0, -0.0119), "KAM": Vector3(0.0, -0.18, 0.0267), "MAK": Vector3(-0.144, 0.006, -0.2802), "GAI": Vector3(0.0, 0.0, 0.1048), "BEN": Vector3(0.0, 0.0, -0.012), "RIN": Vector3(0.0, 0.0, -0.0529)},
        "pack_on": {},
        "head_on": {"AST": -0.0066},
        "on_head": {"S13": -0.0348},
        "over": {"AST": Vector3(0.0, -0.0426, 0.0), "KAM": Vector3(0.0, -0.0323, 0.0), "BEN": Vector3(0.0, -0.0099, 0.0), "BAN": Vector3(0.0, -0.0608, 0.0), "MAK": Vector3(0.0, -0.0563, 0.0)},
        "under": {},
    },
    # 尾刃機
    "TAL": {
        "bind": {
            "head": {"Head": Vector3(0.0, 0.100128, -0.057216)},
            "torso": {"Torso": Vector3(0.0, 0.147207, -0.018995), "Chest": Vector3(0.0, 0.132962, 0.006332), "Neck": Vector3(0.0, 0.21987, -0.02302)},
            "arms": {"Forearm_L": Vector3(-0.287843, 0.0, 0.0), "Forearm_R": Vector3(0.287843, 0.0, 0.0), "Hand_L": Vector3(-0.312586, 0.0, 0.0), "Hand_R": Vector3(0.312586, 0.0, 0.0)},
            "legs": {"Waist": Vector3(0.0, 1.195414, 0.0), "Thigh_L": Vector3(-0.147808, -0.038745, -0.045219), "Thigh_R": Vector3(0.147808, -0.038745, -0.045219), "LowerLeg_L": Vector3(0.0, -0.454846, 0.011873), "LowerLeg_R": Vector3(0.0, -0.454846, 0.011873), "Foot_L": Vector3(0.0, -0.451503, -0.011873), "Foot_R": Vector3(0.0, -0.451503, -0.011873)},
        },
        "shoulder": {"Shoulder_L": Vector3(-0.195488, 0.179342, 0.015124), "Shoulder_R": Vector3(0.195488, 0.179342, 0.015124), "UpperArm_L": Vector3(0.0, 0.0, 0.0), "UpperArm_R": Vector3(0.0, 0.0, 0.0)},
        "seat": Vector3(-0.068852, 0.028969, -0.060854),
        "grip": Vector3(0.087916, -0.035073, 0.0),
        "shield_lift": -0.0311,
        "r24_reach": 0.065,
        "arms_on": {"NEON": Vector3(-0.0535, 0.0, 0.0), "DOM": Vector3(-0.0133, 0.0, 0.0), "GRN": Vector3(-0.0133, 0.0, 0.0)},
        "on_arms": {"C": Vector3(-0.075, 0.0, 0.0), "ARIA": Vector3(-0.0208, 0.0, 0.0), "R07": Vector3(-0.0166, 0.0, 0.0), "S04": Vector3(-0.056, 0.0, 0.0), "NEON": Vector3(-0.0737, 0.0, 0.0), "TIN": Vector3(-0.0165, 0.0, 0.0), "VSP": Vector3(-0.0321, 0.0, 0.0), "S01": Vector3(-0.0109, 0.0, 0.0), "SUI": Vector3(-0.0264, 0.0, 0.0), "GAI": Vector3(-0.0449, 0.0, 0.0), "KAM": Vector3(-0.0256, 0.0, 0.0), "BEN": Vector3(-0.0301, 0.0, 0.0), "BAN": Vector3(-0.0165, 0.0, 0.0), "HKG": Vector3(-0.0186, 0.0, 0.0)},
        "back": {"WHT": Vector3(0.0, 0.0, -0.0638), "D02": Vector3(0.0, 0.0, -0.042), "ARIA": Vector3(0.0, 0.0, -0.0257), "VSP": Vector3(0.0, 0.0, -0.0425), "R07": Vector3(0.0, 0.0, -0.0235), "AST": Vector3(0.0, 0.0, -0.0115), "C": Vector3(0.0, 0.0, -0.0078), "S13": Vector3(0.0, -0.13, -0.091), "RBA": Vector3(0.0, 0.0, -0.0389), "RBG": Vector3(0.0, 0.0, -0.0231), "KAM": Vector3(0.0, -0.18, 0.0298), "MAK": Vector3(-0.21, -0.024, -0.2163), "GAI": Vector3(0.0, 0.0, 0.1235), "BEN": Vector3(0.0, 0.0, -0.0163), "RIN": Vector3(0.0, 0.0, -0.0556)},
        "pack_on": {"WHT": Vector3(0.0, 0.0, 0.0866), "ARIA": Vector3(0.0, 0.0, 0.0743), "R07": Vector3(0.0, 0.0, 0.0313), "S01": Vector3(0.0, 0.0, 0.0686), "TIN": Vector3(0.0, 0.0, 0.1048), "ORG": Vector3(0.0, 0.0, 0.0939), "AST": Vector3(0.0, 0.0, 0.0234), "SUI": Vector3(0.0, 0.0, 0.0409), "RBC": Vector3(0.0, 0.0, 0.0211), "RBG": Vector3(0.0, 0.0, 0.1278), "MAR": Vector3(0.0, 0.0, 0.1253), "GAI": Vector3(0.0, 0.0, 0.1341), "BEN": Vector3(0.0, 0.0, 0.0154), "MAK": Vector3(0.0, 0.0, 0.3466), "D02": Vector3(0.0, 0.0, 0.0866), "VSP": Vector3(0.0, 0.0, 0.0904), "S13": Vector3(0.0, 0.0, 0.1275), "FIN": Vector3(0.0, 0.0, 0.1321), "PAK": Vector3(0.0, 0.0, 0.0831), "KRG": Vector3(0.0, 0.0, 0.0369), "IVR": Vector3(0.0, 0.0, 0.0228), "RBA": Vector3(0.0, 0.0, 0.087), "RBD": Vector3(0.0, 0.0, 0.1138), "RBH": Vector3(0.0, 0.0, 0.0323), "TWN": Vector3(0.0, 0.0, 0.0656), "KAM": Vector3(0.0, 0.0, 0.3642), "BAN": Vector3(0.0, 0.0, 0.0728), "HKG": Vector3(0.0, 0.0, 0.0855), "HWK": Vector3(0.0, 0.0, 0.0831), "DOM": Vector3(0.0, 0.0, 0.1671), "GRN": Vector3(0.0, 0.0, 0.1671), "RIN": Vector3(0.0, 0.0, 0.1158), "VAL": Vector3(0.0, 0.0, 0.0669), "OBS": Vector3(0.0, 0.0, 0.0463), "SND": Vector3(0.0, 0.0, 0.0839), "SWF": Vector3(0.0, 0.0, 0.1298)},
        "head_on": {"S01": -0.0089, "AST": -0.0219},
        "on_head": {"S13": -0.1627},
        "over": {"AST": Vector3(0.0, -0.0452, 0.0), "LPS": Vector3(0.0, -0.0048, 0.0), "GAI": Vector3(0.0, -0.0209, 0.0), "KAM": Vector3(0.0, -0.0683, 0.0), "BEN": Vector3(0.0, -0.0443, 0.0), "BAN": Vector3(0.0, -0.0845, 0.0)},
        "under": {},
    },
    # 長刃機
    "BLD": {
        "bind": {
            "head": {"Head": Vector3(0.0, 0.085824, -0.009536)},
            "torso": {"Torso": Vector3(0.0, 0.147207, -0.018995), "Chest": Vector3(0.0, 0.132962, 0.006332), "Neck": Vector3(0.0, 0.212718, 0.022276)},
            "arms": {"Forearm_L": Vector3(-0.245425, 0.0, 0.0), "Forearm_R": Vector3(0.245425, 0.0, 0.0), "Hand_L": Vector3(-0.284656, 0.0, 0.0), "Hand_R": Vector3(0.284656, 0.0, 0.0)},
            "legs": {"Waist": Vector3(0.0, 1.17303, 0.0), "Thigh_L": Vector3(-0.157344, 0.032775, 0.000077), "Thigh_R": Vector3(0.157344, 0.032775, 0.000077), "LowerLeg_L": Vector3(0.0, -0.401403, 0.003588), "LowerLeg_R": Vector3(0.0, -0.401403, 0.003588), "Foot_L": Vector3(0.0, -0.525475, -0.003588), "Foot_R": Vector3(0.0, -0.525475, -0.003588)},
        },
        "shoulder": {"Shoulder_L": Vector3(-0.207408, 0.145966, 0.055652), "Shoulder_R": Vector3(0.207408, 0.145966, 0.055652), "UpperArm_L": Vector3(0.0, 0.0, 0.0), "UpperArm_R": Vector3(0.0, 0.0, 0.0)},
        "seat": Vector3(-0.056932, -0.004407, -0.020326),
        "grip": Vector3(0.098412, -0.033262, 0.0),
        "shield_lift": -0.0219,
        "r24_reach": 0.108,
        "arms_on": {"NEON": Vector3(-0.011, 0.0, 0.0)},
        "on_arms": {"C": Vector3(-0.137, 0.0, 0.0), "WHT": Vector3(-0.04, 0.0, 0.0), "D02": Vector3(-0.0399, 0.0, 0.0), "ARIA": Vector3(-0.0493, 0.0, 0.0), "VSP": Vector3(-0.0526, 0.0, 0.0), "R07": Vector3(-0.0714, 0.0, 0.0), "S04": Vector3(-0.1023, 0.0, 0.0), "NEON": Vector3(-0.0908, 0.0, 0.0), "S01": Vector3(-0.0231, 0.0, 0.0), "FIN": Vector3(-0.0382, 0.0, 0.0), "TIN": Vector3(-0.0502, 0.0, 0.0), "KRG": Vector3(-0.0156, 0.0, 0.0), "SUI": Vector3(-0.0372, 0.0, 0.0), "TWN": Vector3(-0.0067, 0.0, 0.0), "GAI": Vector3(-0.0761, 0.0, 0.0), "KAM": Vector3(-0.0652, 0.0, 0.0), "BEN": Vector3(-0.0587, 0.0, 0.0), "BAN": Vector3(-0.0273, 0.0, 0.0), "MAK": Vector3(-0.0213, 0.0, 0.0), "HKG": Vector3(-0.0479, 0.0, 0.0), "SWF": Vector3(-0.0078, 0.0, 0.0)},
        "back": {"WHT": Vector3(0.0, 0.0, -0.0402), "D02": Vector3(0.0, 0.0, -0.0402), "ARIA": Vector3(0.0, 0.0, -0.0118), "VSP": Vector3(0.0, 0.0, -0.0171), "AST": Vector3(0.0, 0.0, -0.0107), "S13": Vector3(0.0, -0.13, -0.095), "RBD": Vector3(0.0, -0.015, -0.0681), "KAM": Vector3(0.0, -0.18, -0.0071), "MAK": Vector3(-0.21, -0.024, -0.2125), "GAI": Vector3(0.0, 0.0, 0.1082), "BEN": Vector3(0.0, 0.0, -0.0077), "RIN": Vector3(0.0, -0.015, -0.0783)},
        "pack_on": {},
        "head_on": {"S01": -0.0078, "AST": -0.0141},
        "on_head": {},
        "over": {"AST": Vector3(0.0, -0.0384, 0.0), "KAM": Vector3(0.0, -0.0516, 0.0), "BEN": Vector3(0.0, -0.0286, 0.0), "BAN": Vector3(0.0, -0.0796, 0.0), "MAK": Vector3(0.0, -0.0761, 0.0)},
        "under": {},
    },
    # 車輪機
    "WHL": {
        "bind": {
            "head": {"Head": Vector3(0.0, 0.09536, 0.014304)},
            "torso": {"Torso": Vector3(0.0, 0.147207, -0.018995), "Chest": Vector3(0.0, 0.132962, 0.006332), "Neck": Vector3(0.0, 0.296158, 0.007972)},
            "arms": {"Forearm_L": Vector3(-0.302815, 0.0, 0.0), "Forearm_R": Vector3(0.302815, 0.0, 0.0), "Hand_L": Vector3(-0.376838, 0.0, 0.0), "Hand_R": Vector3(0.376838, 0.0, 0.0)},
            "legs": {"Waist": Vector3(0.0, 1.22767, 0.0), "Thigh_L": Vector3(-0.195488, -0.002985, -0.023763), "Thigh_R": Vector3(0.195488, -0.002985, -0.023763), "LowerLeg_L": Vector3(0.0, -0.423444, 0.012033), "LowerLeg_R": Vector3(0.0, -0.423444, 0.012033), "Foot_L": Vector3(0.0, -0.660585, -0.012033), "Foot_R": Vector3(0.0, -0.660585, -0.012033)},
        },
        "shoulder": {"Shoulder_L": Vector3(-0.278928, 0.262782, 0.069956), "Shoulder_R": Vector3(0.278928, 0.262782, 0.069956), "UpperArm_L": Vector3(0.0, 0.0, 0.0), "UpperArm_R": Vector3(0.0, 0.0, 0.0)},
        "seat": Vector3(0.014588, 0.112409, -0.006022),
        "grip": Vector3(0.08201, -0.035979, 0.0),
        "shield_lift": -0.0555,
        "r24_reach": 0.141,
        "arms_on": {},
        "on_arms": {"C": Vector3(-0.192, 0.0, 0.0), "WHT": Vector3(-0.0854, 0.0, 0.0), "D02": Vector3(-0.0854, 0.0, 0.0), "ARIA": Vector3(-0.0949, 0.0, 0.0), "VSP": Vector3(-0.105, 0.0, 0.0), "R07": Vector3(-0.119, 0.0, 0.0), "S04": Vector3(-0.155, 0.0, 0.0), "NEON": Vector3(-0.1575, 0.0, 0.0), "S13": Vector3(-0.0223, 0.0, 0.0), "S01": Vector3(-0.0814, 0.0, 0.0), "FIN": Vector3(-0.0786, 0.0, 0.0), "TIN": Vector3(-0.0921, 0.0, 0.0), "PAK": Vector3(-0.0359, 0.0, 0.0), "ORG": Vector3(-0.0438, 0.0, 0.0), "KRG": Vector3(-0.0638, 0.0, 0.0), "AST": Vector3(-0.0508, 0.0, 0.0), "IVR": Vector3(-0.0194, 0.0, 0.0), "TAL": Vector3(-0.0326, 0.0, 0.0), "SUI": Vector3(-0.0936, 0.015, 0.0), "RBA": Vector3(-0.0426, 0.0, 0.0), "RBC": Vector3(-0.0518, 0.0, 0.0), "RBD": Vector3(-0.0248, 0.0, 0.0), "RBG": Vector3(-0.0356, 0.0, 0.0), "RBH": Vector3(-0.0513, 0.0, 0.0), "MAR": Vector3(-0.0466, 0.015, 0.0), "TWN": Vector3(-0.0548, 0.0, 0.0), "GAI": Vector3(-0.1195, 0.0, 0.0), "KAM": Vector3(-0.1152, 0.0, 0.0), "BEN": Vector3(-0.1039, 0.0, 0.0), "BAN": Vector3(-0.0694, 0.0, 0.0), "MAK": Vector3(-0.0675, 0.0, 0.0), "HKG": Vector3(-0.0964, 0.0, 0.0), "HWK": Vector3(-0.0129, 0.0, 0.0), "RIN": Vector3(-0.0325, 0.0, 0.0), "OBS": Vector3(-0.0192, 0.0, 0.0), "SND": Vector3(-0.0365, 0.015, 0.0), "SWF": Vector3(-0.0495, 0.015, 0.0)},
        "back": {"WHT": Vector3(0.0, 0.0, -0.0352), "D02": Vector3(0.0, 0.0, -0.0353), "ARIA": Vector3(0.0, 0.0, -0.0335), "S01": Vector3(0.0, 0.03, -0.0279), "ORG": Vector3(0.0, 0.0, -0.0112), "S13": Vector3(0.0, -0.13, -0.06), "RBA": Vector3(0.0, 0.0, -0.0253), "RBG": Vector3(0.0, 0.0, -0.0183), "RBH": Vector3(0.0, 0.0, -0.0067), "KAM": Vector3(0.0, -0.18, 0.058), "MAK": Vector3(-0.144, -0.009, -0.2693), "GAI": Vector3(0.0, 0.0, 0.1449), "BEN": Vector3(0.0, 0.0, 0.0256), "RIN": Vector3(0.0, 0.0, -0.0221)},
        "pack_on": {},
        "head_on": {"S01": -0.0101, "AST": -0.0234},
        "on_head": {},
        "over": {"GAI": Vector3(0.0, -0.0183, 0.0), "KAM": Vector3(0.0, -0.0681, 0.0), "BEN": Vector3(0.0, -0.0366, 0.0), "BAN": Vector3(0.0, -0.0891, 0.0)},
        "under": {},
    },
}


static func has(set_id: String) -> bool:
    return SETS.has(set_id)


static func changes(a: String, b: String) -> bool:
    return a != b and (SETS.has(a) or SETS.has(b))


static func bind(set_id: String, slot: String, fallback: Dictionary) -> Dictionary:
    return SETS[set_id]["bind"].get(slot, fallback)


static func entry(set_id: String, kind: String, other: String, fallback: Variant) -> Variant:
    if not SETS.has(set_id):
        return fallback
    var table: Dictionary = SETS[set_id][kind]
    return table.get(other, table.get("", fallback))


## 自分の肩軸から相手の肩軸への移動(右肩)。両方が新しい機体なら差し引きになる。
static func shoulder(torso: String, arms: String) -> Vector3:
    # T03の胴は、肩の輪の中心へ直接合わせる(sera_equipment の _seat_six_on_r24)。ここで足すと二重になる。
    if torso == arms or (torso == "C" and SETS.has(arms)):
        return Vector3.ZERO
    var result := Vector3.ZERO
    if SETS.has(torso):
        result += SETS[torso]["seat"] + entry(torso, "on_arms", arms, Vector3.ZERO)
    if SETS.has(arms):
        result += entry(arms, "arms_on", torso, Vector3.ZERO) - SETS[arms]["seat"]
    return result


static func pack(torso: String, booster: String) -> Vector3:
    if torso == booster:
        return Vector3.ZERO
    return entry(torso, "back", booster, Vector3.ZERO) + entry(booster, "pack_on", torso, Vector3.ZERO)


static func waist(torso: String, legs: String) -> Vector3:
    if torso == legs:
        return Vector3.ZERO
    return entry(torso, "over", legs, Vector3.ZERO) + entry(legs, "under", torso, Vector3.ZERO)
