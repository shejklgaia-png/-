extends RefCounted
const EquipmentAtlas = preload("res://scripts/sera_equipment_atlas.gd")
const PlayerAtlas = preload("res://scripts/sera_player_atlas.gd")
## Rigid White R9 / ARIA R8 / VESPA R10 armor, converted into Standard bone-local
## space at authoring time. One surface per material keeps paint and cel
## shading on the same paths as the other swappable equipment.
const NeonArmor = preload("res://scripts/sera_neon_armor.gd")
const HandRules = preload("res://scripts/sera_hand_equipment_rules.gd")
const SplitJoints = preload("res://scripts/sera_split_joints.gd")
const BodyShape = preload("res://scripts/sera_body_shape.gd")
const MechSix = preload("res://scripts/sera_mech_six.gd")
const Letters = preload("res://scripts/sera_letter_machines.gd")
const S04 := "S04"
const S01 := "S01"
const S13 := "S13"
const FIN := "FIN"
const R07 := "R07"
## R07 Fit(身長2.3m)。S04と同じく、装備枠ごとに専用の骨の位置を持つ。
## 膝と肘の骨は標準の比率の位置に置き、実際の2軸は sera_split_joints.gd の near / far に書く。
const R07_HEAD_BIND := {
    "Head": Vector3(0.0, 0.079464, -0.047678),
}
const R07_TORSO_BIND := {
    "Torso": Vector3(0.0, 0.103303, 0.0),
    "Chest": Vector3(0.0, 0.217095, 0.007946),
    "Neck": Vector3(0.0, 0.350276, -0.103303),
}
const R07_ARM_BIND := {
    "Forearm_L": Vector3(-0.359215, 0.0, 0.0),
    "Forearm_R": Vector3(0.359215, 0.0, 0.0),
    "Hand_L": Vector3(-0.395611, 0.0, 0.0),
    "Hand_R": Vector3(0.395611, 0.0, 0.0),
}
const R07_LEG_BIND := {
    "Waist": Vector3(0.0, 1.339283, -0.063571),
    "Thigh_L": Vector3(-0.257341, 0.000748, -0.039547),
    "Thigh_R": Vector3(0.257341, 0.000748, -0.039547),
    "LowerLeg_L": Vector3(-0.026645, -0.334274, 0.060429),
    "LowerLeg_R": Vector3(0.026645, -0.334274, 0.060429),
    "Foot_L": Vector3(-0.061681, -0.779286, 0.074475),
    "Foot_R": Vector3(0.061681, -0.779286, 0.074475),
}
const R07_SHOULDER_BIND := {
    "Shoulder_L": Vector3(-0.317855, 0.302598, 0.055625),
    "Shoulder_R": Vector3(0.317855, 0.302598, 0.055625),
    "UpperArm_L": Vector3(-0.148995, -0.039732, 0.015893),
    "UpperArm_R": Vector3(0.148995, -0.039732, 0.015893),
}
const R07_GRIP := Vector3(0.1460, -0.0660, 0.0)
const ORG := "ORG"
const PAK := "PAK"
const TIN := "TIN"
const Rabbit = preload("res://scripts/sera_rabbit_sets.gd")
const CarrySeat = preload("res://scripts/sera_carry_seat.gd")
const KRG := "KRG"
# 廃材機5体。骨の位置と合わせは sera_scrap_fit.gd。
const Scrap = preload("res://scripts/sera_scrap_fit.gd")
const GAI := "GAI"
const KAM := "KAM"
const BEN := "BEN"
const BAN := "BAN"
const MAK := "MAK"
const IVR := "IVR"
# 白刃機。肩・腕・脚は専用バインド。Torso・Chest・Neck は黒鋼機と同じ位置。
const IVR_GRIP := Vector3(0.098, -0.037, 0.0)
const IVR_TORSO_BIND := {
    "Torso": Vector3(0.0, 0.14720738, -0.0189945),
    "Chest": Vector3(0.0, 0.13296151, 0.0063315),
    "Neck": Vector3(0.0, 0.27359387, -0.02),
}
const IVR_ARM_BIND := {
    "Forearm_L": Vector3(-0.25, 0.0, 0.0),
    "Forearm_R": Vector3(0.25, 0.0, 0.0),
    "Hand_L": Vector3(-0.345, 0.0, 0.0),
    "Hand_R": Vector3(0.345, 0.0, 0.0),
}
const IVR_LEG_BIND := {
    "Waist": Vector3(0.0, 1.195, 0.0),
    "Thigh_L": Vector3(-0.136, 0.045, -0.0227),
    "Thigh_R": Vector3(0.136, 0.045, -0.0227),
    "LowerLeg_L": Vector3(0.0, -0.425, 0.0),
    "LowerLeg_R": Vector3(0.0, -0.425, 0.0),
    "Foot_L": Vector3(0.0, -0.62, 0.0),
    "Foot_R": Vector3(0.0, -0.62, 0.0),
}
const IVR_SHOULDER_BIND := {
    "Shoulder_L": Vector3(-0.255, 0.2, 0.04),
    "Shoulder_R": Vector3(0.255, 0.2, 0.04),
    "UpperArm_L": Vector3(0.0, 0.0, 0.0),
    "UpperArm_R": Vector3(0.0, 0.0, 0.0),
}
const SUI := "SUI"
# 翠嵐機。首・肩・腕・脚は専用バインド。Torso・Chest は共通位置のまま。
const SUI_GRIP := Vector3(0.098, -0.037, 0.0)
const SUI_TORSO_BIND := {
    "Torso": Vector3(0.0, 0.1472, -0.019),
    "Chest": Vector3(0.0, 0.133, 0.0063),
    "Neck": Vector3(0.0, 0.2206, 0.0317),
}
const SUI_ARM_BIND := {
    "Forearm_L": Vector3(-0.245, 0.0, 0.0),
    "Forearm_R": Vector3(0.245, 0.0, 0.0),
    "Hand_L": Vector3(-0.34, 0.0, 0.0),
    "Hand_R": Vector3(0.34, 0.0, 0.0),
}
const SUI_LEG_BIND := {
    "Waist": Vector3(0.0, 1.285, 0.0),
    "Thigh_L": Vector3(-0.125, 0.05, -0.02),
    "Thigh_R": Vector3(0.125, 0.05, -0.02),
    "LowerLeg_L": Vector3(0.0, -0.535, 0.0),
    "LowerLeg_R": Vector3(0.0, -0.535, 0.0),
    "Foot_L": Vector3(0.0, -0.5, 0.0),
    "Foot_R": Vector3(0.0, -0.5, 0.0),
}
const SUI_SHOULDER_BIND := {
    "Shoulder_L": Vector3(-0.285, 0.1345, 0.045),
    "Shoulder_R": Vector3(0.285, 0.1345, 0.045),
    "UpperArm_L": Vector3(0.0, 0.0, 0.0),
    "UpperArm_R": Vector3(0.0, 0.0, 0.0),
}
const MAR := "MAR"
# 丸装甲機。首・肩・腕・脚は専用バインド。Torso・Chest は共通位置のまま。
const MAR_GRIP := Vector3(0.098, -0.037, 0.0)
const MAR_TORSO_BIND := {
    "Torso": Vector3(0.0, 0.1472, -0.019),
    "Chest": Vector3(0.0, 0.133, 0.0063),
    "Neck": Vector3(0.0, 0.352, -0.045),
}
const MAR_ARM_BIND := {
    "Forearm_L": Vector3(-0.29, 0.0, 0.0),
    "Forearm_R": Vector3(0.29, 0.0, 0.0),
    "Hand_L": Vector3(-0.355, 0.0, 0.0),
    "Hand_R": Vector3(0.355, 0.0, 0.0),
}
const MAR_LEG_BIND := {
    "Waist": Vector3(0.0, 1.2, 0.0),
    "Thigh_L": Vector3(-0.15, 0.045, -0.02),
    "Thigh_R": Vector3(0.15, 0.045, -0.02),
    "LowerLeg_L": Vector3(0.0, -0.465, 0.0),
    "LowerLeg_R": Vector3(-0.0, -0.465, 0.0),
    "Foot_L": Vector3(0.0, -0.575, 0.0),
    "Foot_R": Vector3(-0.0, -0.575, 0.0),
}
const MAR_SHOULDER_BIND := {
    "Shoulder_L": Vector3(-0.3, 0.215, 0.02),
    "Shoulder_R": Vector3(0.3, 0.215, 0.02),
    "UpperArm_L": Vector3(0.0, 0.0, 0.0),
    "UpperArm_R": Vector3(-0.0, 0.0, 0.0),
}
const TWN := "TWN"
# 双剣機。首・肩・腕・脚は専用バインド。Torso・Chest は共通位置のまま。
const TWN_GRIP := Vector3(0.098, -0.037, 0.0)
const TWN_TORSO_BIND := {
    "Torso": Vector3(0.0, 0.1472, -0.019),
    "Chest": Vector3(0.0, 0.133, 0.0063),
    "Neck": Vector3(0.0, 0.345, -0.035),
}
## 胸の中央が前へ突き出た胴。前腕と一体の剣を胸の前で交差させる時、この深さ(胸の骨から前へm)より前を通す
const CHEST_FRONT := {TWN: 0.47}
const TWN_ARM_BIND := {
    "Forearm_L": Vector3(-0.3, 0.0, 0.0),
    "Forearm_R": Vector3(0.3, 0.0, 0.0),
    "Hand_L": Vector3(-0.36, 0.0, 0.0),
    "Hand_R": Vector3(0.36, 0.0, 0.0),
}
const TWN_LEG_BIND := {
    "Waist": Vector3(0.0, 1.2, 0.0),
    "Thigh_L": Vector3(-0.158, 0.035, -0.02),
    "Thigh_R": Vector3(0.158, 0.035, -0.02),
    "LowerLeg_L": Vector3(0.0, -0.475, 0.0),
    "LowerLeg_R": Vector3(-0.0, -0.475, 0.0),
    "Foot_L": Vector3(0.0, -0.555, 0.0),
    "Foot_R": Vector3(-0.0, -0.555, 0.0),
}
const TWN_SHOULDER_BIND := {
    "Shoulder_L": Vector3(-0.345, 0.225, 0.03),
    "Shoulder_R": Vector3(0.345, 0.225, 0.03),
    "UpperArm_L": Vector3(0.0, 0.0, 0.0),
    "UpperArm_R": Vector3(-0.0, 0.0, 0.0),
}
# 専用の骨の位置を持つ機体の表。左の値だけを書き、右はXを反転する。
const DME := "DME"
const SOH := "SOH"
const OWN_BINDS := {
    # ベスパ。脚は原画の立ち姿のまま、付け根から外へ開いて作ってある
    "VSP": {
        "legs": {
            "Waist": Vector3(0.0, 1.051, 0.0),
            "Thigh_L": Vector3(-0.208, -0.01, -0.0496), "Thigh_R": Vector3(0.208, -0.01, -0.0496),
            "LowerLeg_L": Vector3(-0.043, -0.5023, -0.0099), "LowerLeg_R": Vector3(0.043, -0.5023, -0.0099),
            "Foot_L": Vector3(-0.066, -0.3837, 0.1485), "Foot_R": Vector3(0.066, -0.3837, 0.1485),
        },
        "shoulder": {
            "Shoulder_L": Vector3(-0.2843399, 0.15037295, 0.0759785), "Shoulder_R": Vector3(0.2843399, 0.15037295, 0.0759785),
            "UpperArm_L": Vector3(-0.0727, -0.1001, 0.0656), "UpperArm_R": Vector3(0.0727, -0.1001, 0.0656),
        },
    },
    # ドーム機。脚は付け根から外へ6.5度開いたまま作ってある。頭は兜の中心で回る
    DME: {
        "head": {"Head": Vector3(0.0, 0.1167, 0.0146)},
        "torso": {"Torso": Vector3(0.0, 0.147207, -0.018995), "Chest": Vector3(0.0, 0.132962, 0.006332), "Neck": Vector3(0.0, 0.2849, -0.02)},
        "arms": {
            "Forearm_L": Vector3(-0.23, 0.0, 0.0), "Forearm_R": Vector3(0.23, 0.0, 0.0),
            "Hand_L": Vector3(-0.303, 0.0, 0.0), "Hand_R": Vector3(0.303, 0.0, 0.0),
        },
        "shoulder": {
            "Shoulder_L": Vector3(-0.255, 0.168, 0.088), "Shoulder_R": Vector3(0.255, 0.168, 0.088),
            "UpperArm_L": Vector3(-0.118, 0.0, 0.0), "UpperArm_R": Vector3(0.118, 0.0, 0.0),
        },
        "legs": {
            "Waist": Vector3(0.0, 1.185, 0.0),
            "Thigh_L": Vector3(-0.19, 0.035, -0.0227), "Thigh_R": Vector3(0.19, 0.035, -0.0227),
            "LowerLeg_L": Vector3(-0.0316, -0.2775, 0.0076), "LowerLeg_R": Vector3(0.0316, -0.2775, 0.0076),
            "Foot_L": Vector3(-0.0934, -0.8193, 0.0224), "Foot_R": Vector3(0.0934, -0.8193, 0.0224),
        },
    },
    # 双砲機。背中の二連の砲は飾りで、噴射は砲の台の下から出る。脚は付け根から外へ4.5度開いている
    SOH: {
        "head": {"Head": Vector3(0.0, 0.0797, -0.0374)},
        "torso": {"Torso": Vector3(0.0, 0.147207, -0.018995), "Chest": Vector3(0.0, 0.132962, 0.006332), "Neck": Vector3(0.0, 0.294, -0.044)},
        "arms": {
            "Forearm_L": Vector3(-0.2523, 0.0, 0.0), "Forearm_R": Vector3(0.2523, 0.0, 0.0),
            "Hand_L": Vector3(-0.329, 0.0, 0.0), "Hand_R": Vector3(0.329, 0.0, 0.0),
        },
        "shoulder": {
            "Shoulder_L": Vector3(-0.232, 0.181, 0.0824), "Shoulder_R": Vector3(0.232, 0.181, 0.0824),
            "UpperArm_L": Vector3(-0.106, 0.0, 0.0), "UpperArm_R": Vector3(0.106, 0.0, 0.0),
        },
        "legs": {
            "Waist": Vector3(0.0, 1.235, 0.0),
            "Thigh_L": Vector3(-0.171, -0.009, -0.0374), "Thigh_R": Vector3(0.171, -0.009, -0.0374),
            "LowerLeg_L": Vector3(-0.0323, -0.4097, 0.0208), "LowerLeg_R": Vector3(0.0323, -0.4097, 0.0208),
            "Foot_L": Vector3(-0.0528, -0.6711, 0.0341), "Foot_R": Vector3(0.0528, -0.6711, 0.0341),
        },
    },
}
const OWN_GRIPS := {DME: Vector3(0.1387, -0.016, -0.0538), SOH: Vector3(0.1387, -0.0176, -0.0547)}
const AST := "AST"
# 黒鋼機 R02。首・肩・腕・脚は専用バインド。Torso・Chest は共通位置のまま。
# 手のひらと指の付け根に、柄ごとの太さで接する位置。AMB は WR04 と同じ柄の武器で共通。
const KRG_GRIPS := {
    "A": Vector3(0.0135, -0.0835, 0.0), "B": Vector3(0.0135, -0.0835, 0.0),
    "AMB": Vector3(0.0304, -0.0664, 0.0), "K": Vector3(0.0295, -0.0566, 0.0),
}
const KRG_TORSO_BIND := {
    "Torso": Vector3(0.0, 0.14720738, -0.0189945),
    "Chest": Vector3(0.0, 0.13296151, 0.0063315),
    "Neck": Vector3(0.0, 0.27359387, -0.02),
}
const KRG_ARM_BIND := {
    "Forearm_L": Vector3(-0.275, 0.0, 0.0),
    "Forearm_R": Vector3(0.275, 0.0, 0.0),
    "Hand_L": Vector3(-0.373, 0.0, 0.0),
    "Hand_R": Vector3(0.373, 0.0, 0.0),
}
const KRG_LEG_BIND := {
    "Waist": Vector3(0.0, 1.19483111, 0.0),
    "Thigh_L": Vector3(-0.115, 0.04516889, -0.022663),
    "Thigh_R": Vector3(0.115, 0.04516889, -0.022663),
    "LowerLeg_L": Vector3(0.0, -0.43, 0.0),
    "LowerLeg_R": Vector3(0.0, -0.43, 0.0),
    "Foot_L": Vector3(0.0, -0.575, 0.0),
    "Foot_R": Vector3(0.0, -0.575, 0.0),
}
# アストラ機 R01。首・肩・腕・脚は専用バインド。Torso・Chest は共通位置のまま。
const AST_GRIP := Vector3(0.080850, -0.049000, 0.0)
const AST_TORSO_BIND := {
    "Torso": Vector3(0.0, 0.14720738, -0.0189945),
    "Chest": Vector3(0.0, 0.13296151, 0.0063315),
    "Neck": Vector3(0.0, 0.2550, -0.0077),
}
const AST_ARM_BIND := {
    "Forearm_L": Vector3(-0.194, 0.0, 0.0),
    "Forearm_R": Vector3(0.194, 0.0, 0.0),
    "Hand_L": Vector3(-0.275, 0.0, 0.0),
    "Hand_R": Vector3(0.275, 0.0, 0.0),
}
const AST_LEG_BIND := {
    "Waist": Vector3(0.0, 1.1627, 0.0),
    "Thigh_L": Vector3(-0.1176, 0.0452, -0.0227),
    "Thigh_R": Vector3(0.1176, 0.0452, -0.0227),
    "LowerLeg_L": Vector3(0.0, -0.5268, 0.0),
    "LowerLeg_R": Vector3(0.0, -0.5268, 0.0),
    "Foot_L": Vector3(0.0, -0.4802, 0.0),
    "Foot_R": Vector3(0.0, -0.4802, 0.0),
}
const AST_SHOULDER_BIND := {
    "Shoulder_L": Vector3(-0.140, 0.0520, 0.0030),
    "Shoulder_R": Vector3(0.140, 0.0520, 0.0030),
    "UpperArm_L": Vector3(-0.024, 0.0, 0.0),
    "UpperArm_R": Vector3(0.024, 0.0, 0.0),
}
const KRG_SHOULDER_BIND := {
    "Shoulder_L": Vector3(-0.2, 0.225, 0.0),
    "Shoulder_R": Vector3(0.2, 0.225, 0.0),
    "UpperArm_L": Vector3(-0.1, 0.0, 0.0),
    "UpperArm_R": Vector3(0.1, 0.0, 0.0),
}
# セラ13 重装型 R05。首・肩・腕・脚は専用バインド。Torso・Chest は共通位置のまま。
# 頭は頭頂部に留めた円い蓋で、メッシュを Chest に付ける（head__Chest__…）。首の動きは受けない。
# Neck・Head は他機の頭を載せる位置。
# 柄の中心を握りの中に置く位置。AMB は WR04 と同じ柄の武器で共通。
const S13_GRIPS := {
    "A": Vector3(0.1155, -0.0480, -0.030), "B": Vector3(0.1155, -0.0480, -0.030),
    "AMB": Vector3(0.1155, -0.0480, -0.030), "K": Vector3(0.1155, -0.0480, -0.030),
}
const S13_TORSO_BIND := {
    "Torso": Vector3(0.0, 0.14720738, -0.0189945),
    "Chest": Vector3(0.0, 0.13296151, 0.0063315),
    "Neck": Vector3(0.0, 0.346003, -0.004903),
}
const S13_ARM_BIND := {
    "Forearm_L": Vector3(-0.319707, 0.0, 0.0),
    "Forearm_R": Vector3(0.319707, 0.0, 0.0),
    "Hand_L": Vector3(-0.473972, 0.0, 0.0),
    "Hand_R": Vector3(0.473972, 0.0, 0.0),
}
const S13_LEG_BIND := {
    "Waist": Vector3(0.0, 1.313201, 0.0),
    "Thigh_L": Vector3(-0.247585, -0.001735, -0.037176),
    "Thigh_R": Vector3(0.247585, -0.001735, -0.037176),
    "LowerLeg_L": Vector3(0.0, -0.43879, 0.014524),
    "LowerLeg_R": Vector3(0.0, -0.43879, 0.014524),
    "Foot_L": Vector3(0.0, -0.598127, 0.019795),
    "Foot_R": Vector3(0.0, -0.598127, 0.019795),
}
const S13_SHOULDER_BIND := {
    "Shoulder_L": Vector3(-0.451046, 0.264745, 0.161788),
    "Shoulder_R": Vector3(0.451046, 0.264745, 0.161788),
    "UpperArm_L": Vector3.ZERO,
    "UpperArm_R": Vector3.ZERO,
}
# ブリキ機 R01。体格は機体固有のため専用バインド。Torso・Chest は共通位置のまま。
const TIN_GRIP := Vector3(0.08706790, -0.05597222, 0.00000000)
const TIN_TORSO_BIND := {
    "Torso": Vector3(0.0, 0.14720738, -0.0189945),
    "Chest": Vector3(0.0, 0.13296151, 0.0063315),
    "Neck": Vector3(0.00000000, 0.25260374, 0.01266300),
}
const TIN_ARM_BIND := {
    "Forearm_L": Vector3(-0.33997942, 0.00000000, 0.00000000),
    "Forearm_R": Vector3(0.33997942, 0.00000000, 0.00000000),
    "Hand_L": Vector3(-0.23218107, 0.00000000, 0.00000000),
    "Hand_R": Vector3(0.23218107, 0.00000000, 0.00000000),
}
const TIN_LEG_BIND := {
    "Waist": Vector3(0.00000000, 1.10493313, 0.00000000),
    "Thigh_L": Vector3(-0.15133230, -0.16169753, 0.00000000),
    "Thigh_R": Vector3(0.15133230, -0.16169753, 0.00000000),
    "LowerLeg_L": Vector3(0.00000000, -0.29022634, 0.00000000),
    "LowerLeg_R": Vector3(0.00000000, -0.29022634, 0.00000000),
    "Foot_L": Vector3(0.00000000, -0.40838992, 0.00000000),
    "Foot_R": Vector3(0.00000000, -0.40838992, 0.00000000),
}
const TIN_SHOULDER_BIND := {
    "Shoulder_L": Vector3(-0.19486626, 0.09712535, 0.02924736),
    "Shoulder_R": Vector3(0.19486626, 0.09712535, 0.02924736),
    "UpperArm_L": Vector3(-0.06219136, 0.00000000, 0.00000000),
    "UpperArm_R": Vector3(0.06219136, 0.00000000, 0.00000000),
}
const S04_ARM_BIND := {
    "Forearm_L": Vector3(-0.26558488, 0, 0),
    "Hand_L": Vector3(-0.40154905, 0, 0),
    "Forearm_R": Vector3(0.26558488, 0, 0),
    "Hand_R": Vector3(0.40154905, 0, 0),
}
const S04_LEG_BIND := {
    "Waist": Vector3(0, 1.05102907, 0),
    "Thigh_L": Vector3(-0.17554924, -0.07405937, 0.02544192),
    "LowerLeg_L": Vector3(-0.04833965, -0.36127525, -0.05780404),
    "Foot_L": Vector3(-0.03561869, -0.41888848, 0.05780404),
    "Thigh_R": Vector3(0.17554924, -0.07405937, 0.02544192),
    "LowerLeg_R": Vector3(0.04833965, -0.36127525, -0.05780404),
    "Foot_R": Vector3(0.03561869, -0.41888848, 0.05780404),
}
const S04_SHOULDER_BIND := {
    "Shoulder_L": Vector3(-0.39943813, 0.13701442, 0.12243408),
    "UpperArm_L": Vector3(-0.0636048, -0.03048846, 0.00159783),
    "Shoulder_R": Vector3(0.39943813, 0.13701442, 0.12243408),
    "UpperArm_R": Vector3(0.0636048, -0.03048846, 0.00159783),
}
const SOURCES := {
    NeonArmor.SET: "res://models/modular/neon_r19.glb",
    S04: "res://models/modular/s04_r5.glb",
    "WHT": "res://models/modular/white_r9.glb",
    "D02": "res://models/modular/white_d02.glb",
    "VSP": "res://models/modular/vespa_r12.glb",
    S13: "res://models/modular/s13_heavy_r06.glb",
    FIN: "res://models/modular/fin_r14.glb",
    R07: "res://models/modular/heavy_white_r24.glb",
    ORG: "res://models/modular/orange_r06.glb",
    PAK: "res://models/modular/pak_r02.glb",
    TIN: "res://models/modular/tin_r02.glb",
    KRG: "res://models/modular/krg_r04.glb",
    GAI: "res://models/modular/gai_r01.glb",
    KAM: "res://models/modular/kam_r01.glb",
    BEN: "res://models/modular/ben_r01.glb",
    BAN: "res://models/modular/ban_r01.glb",
    MAK: "res://models/modular/mak_r01.glb",
    "RBA": "res://models/modular/rba_r01.glb",
    "RBC": "res://models/modular/rbc_r01.glb",
    "RBD": "res://models/modular/rbd_r01.glb",
    "RBG": "res://models/modular/rbg_r01.glb",
    "RBH": "res://models/modular/rbh_r01.glb",
    "LPS": "res://models/modular/lps_r02.glb",
    "LNX": "res://models/modular/lnx_r01.glb",
    "SHR": "res://models/modular/shr_r05.glb",
    "FLR": "res://models/modular/flr_r01.glb",
    "CRW": "res://models/modular/crw_r01.glb",
    "RAI": "res://models/modular/rai_r05.glb",
    "TAR": "res://models/modular/tar_r05.glb",
    "FUJ": "res://models/modular/fuj_r05.glb",
    "HKG": "res://models/modular/hkg_r02.glb",
    IVR: "res://models/modular/ivr_r02.glb",
    DME: "res://models/modular/dme_r01.glb",
    SOH: "res://models/modular/soh_r01.glb",
    "RNG": "res://models/modular/rng_r01.glb",
    "MNO": "res://models/modular/mno_r01.glb",
    "SPK": "res://models/modular/spk_r01.glb",
    "TAL": "res://models/modular/tal_r01.glb",
    "BLD": "res://models/modular/bld_r01.glb",
    "WHL": "res://models/modular/whl_r01.glb",
    SUI: "res://models/modular/sui_r02.glb",
    MAR: "res://models/modular/mar_r01.glb",
    TWN: "res://models/modular/twn_r01.glb",
    AST: "res://models/modular/ast_r03.glb",
    "HWK": "res://models/modular/hwk_r02.glb",
    "DOM": "res://models/modular/dom_r02.glb",
    "GRN": "res://models/modular/grn_r01.glb",
    "RIN": "res://models/modular/rin_r02.glb",
    "VAL": "res://models/modular/val_r02.glb",
    "OBS": "res://models/modular/obs_r02.glb",
    "SND": "res://models/modular/snd_r02.glb",
    "SWF": "res://models/modular/swf_r02.glb",
}
const REQUIRED := {
    S13: ["head", "torso", "arms", "legs", "booster"],
    FIN: ["head", "torso", "arms", "legs", "booster"],
    R07: ["head", "torso", "arms", "legs", "booster"],
    ORG: ["head", "torso", "arms", "legs", "booster"],
    PAK: ["head", "torso", "arms", "legs", "booster"],
    NeonArmor.SET: ["head", "torso", "arms", "legs"],
    TIN: ["head", "torso", "arms", "legs"],
    KRG: ["head", "torso", "arms", "legs", "booster"],
    GAI: ["head", "torso", "arms", "legs", "booster"],
    KAM: ["head", "torso", "arms", "legs", "booster"],
    BEN: ["head", "torso", "arms", "legs", "booster"],
    BAN: ["head", "torso", "arms", "legs"],
    MAK: ["head", "torso", "arms", "legs", "booster"],
    "RBA": ["head", "torso", "arms", "legs", "booster"],
    "RBC": ["head", "torso", "arms", "legs", "booster"],
    "RBD": ["head", "torso", "arms", "legs", "booster"],
    "RBG": ["head", "torso", "arms", "legs", "booster"],
    "RBH": ["head", "torso", "arms", "legs", "booster"],
    "LPS": ["head", "torso", "arms", "legs", "booster"],
    "LNX": ["head", "torso", "arms", "legs", "booster"],
    "SHR": ["head", "torso", "arms", "legs"], "CRW": ["head", "torso", "arms", "legs", "booster"],
    "FLR": ["head", "torso", "arms", "legs"],
    "RAI": ["head", "torso", "arms", "legs"],
    "TAR": ["head", "torso", "arms", "legs"],
    "FUJ": ["head", "torso", "arms", "legs"],
    "HKG": ["head", "torso", "arms", "legs"],
    IVR: ["head", "torso", "arms", "legs"],
    DME: ["head", "torso", "arms", "legs"],
    SOH: ["head", "torso", "arms", "legs", "booster"],
    "RNG": ["head", "torso", "arms", "legs", "booster"],
    "MNO": ["head", "torso", "arms", "legs"],
    "SPK": ["head", "torso", "arms", "legs"],
    "TAL": ["head", "torso", "arms", "legs", "booster"],
    "BLD": ["head", "torso", "arms", "legs"],
    "WHL": ["head", "torso", "arms", "legs"],
    SUI: ["head", "torso", "arms", "legs", "booster"],
    MAR: ["head", "torso", "arms", "legs"],
    TWN: ["head", "torso", "arms", "legs"],
    AST: ["head", "torso", "arms", "legs", "booster"],
    "HWK": ["head", "torso", "arms", "legs"],
    "DOM": ["head", "torso", "arms", "legs"],
    "GRN": ["head", "torso", "arms", "legs"],
    "RIN": ["head", "torso", "arms", "legs", "booster"],
    "VAL": ["head", "torso", "arms", "legs"],
    "OBS": ["head", "torso", "arms", "legs"],
    "SND": ["head", "torso", "arms", "legs", "booster"],
    "SWF": ["head", "torso", "arms", "legs", "booster"],
    S04: ["head", "torso", "arms", "legs"],
    "WHT": ["head", "torso", "arms", "legs"],
    "D02": ["head", "torso", "arms", "legs"],
    "VSP": ["head", "torso", "arms", "legs", "booster"],
}
# Measured from the authored closed right fist in the White/ARIA viewer.
const RIGHT_GRIP := Vector3(0.134, -0.10925, 0.040)
const FIN_GRIP := Vector3(0.088, -0.047, 0.0)
const ORG_GRIP := Vector3(0.112, -0.040, 0.0)
const PAK_GRIP := Vector3(0.121, -0.054, 0.0)
# Metres in the immediate parent frame, measured from H06/T04/A04/L05
# and H07/T05/A05/L06/B04. These nine masters have identical mating pivots.
# The game merges the authored elbow extension and the knee with the
# adjacent articulated links. The mesh positions use the same roots.
const HEAD_BIND := {
    "Head": Vector3(0.0, 0.03640613, 0.0),
}
const TORSO_BIND := {
    "Torso": Vector3(0.0, 0.14720738, -0.0189945),
    "Chest": Vector3(0.0, 0.13296151, 0.0063315),
    "Neck": Vector3(0.0, 0.24059701, 0.0316575),
}
const ARM_BIND := {
    "Forearm_L": Vector3(-0.2443326, 0.0, 0.0),
    "Hand_L": Vector3(-0.26908876, 0.0, 0.0),
    "Forearm_R": Vector3(0.2443326, 0.0, 0.0),
    "Hand_R": Vector3(0.26908876, 0.0, 0.0),
}
const LEG_BIND := {
    "Waist": Vector3(0.0, 1.05102907, 0.0),
    "Thigh_L": Vector3(-0.17411626, -0.00474863, 0.0),
    "LowerLeg_L": Vector3(0.0, -0.24376277, 0.03482325),
    "Foot_L": Vector3(0.0, -0.56825216, 0.03324038),
    "Thigh_R": Vector3(0.17411626, -0.00474863, 0.0),
    "LowerLeg_R": Vector3(0.0, -0.24376277, 0.03482325),
    "Foot_R": Vector3(0.0, -0.56825216, 0.03324038),
}
const SHOULDER_BIND := {
    "Shoulder_L": Vector3(-0.26434014, 0.15037313, 0.075978),
    "UpperArm_L": Vector3.ZERO,
    "Shoulder_R": Vector3(0.26434014, 0.15037313, 0.075978),
    "UpperArm_R": Vector3.ZERO,
}
const BACK_SOCKET := Vector3(0.0, 0.09180675, 0.20893951)
# A modular arm on a standard torso keeps the standard hanger and clearance.
const LEGACY_SHOULDER_MESH_OFFSET := {
    "Shoulder_L": Vector3(-0.110, 0.0, 0.0),
    "Shoulder_R": Vector3(0.110, 0.0, 0.0),
}
# Front mating faces of the legacy packs and the contact plane of the
# original ARIA mount. A/B share the same authored BoosterBody geometry.
const STOCK_BOOSTER_FIT_SCALE := 0.70
const STOCK_BOOSTER_FACE := Vector3(0.0, 0.00655, 0.2587)
const BACK_CONTACT := Vector3(0.0, BACK_SOCKET.y, 0.143)

const SLOT_BIND := {"head": HEAD_BIND, "torso": TORSO_BIND, "arms": ARM_BIND, "legs": LEG_BIND}
static var _templates: Dictionary = {}


static func uses_standard_legs(set_id: String) -> bool:
    return set_id == "A" or SOURCES.has(set_id)


static func is_modular(set_id: String) -> bool:
    return SOURCES.has(set_id)


static func set_shoulder_mesh_centers(available: Dictionary, fitted: bool) -> void:
    for set_id in SOURCES:
        if set_id == NeonArmor.SET:
            continue # Preserve NEON shoulder mesh origins.
        var parts: Dictionary = available.get(set_id, {})
        for piece: MeshInstance3D in parts.get("arms", []):
            var joint := String(piece.get_parent().name)
            if LEGACY_SHOULDER_MESH_OFFSET.has(joint):
                piece.position = Vector3.ZERO if fitted else LEGACY_SHOULDER_MESH_OFFSET[joint]
                piece.basis = Basis.IDENTITY


## 上腕に付いて回す肩当て。元の決まりでは、腕を前後に振っても肩当ては横を向いたままなので、腕が肩当ての口から外れて見える。
## 部品は「腕を真横へ出した形」で作ってあり、口は +X を向く。口を上腕の横の向きへ合わせ、上へ少し傾ける（構えなどは COVER_REST、大剣で斬る間は肩が入って見えるように COVER_RAISE）。
## strike は大剣で斬っている割合。-1 なら従わせない（オープニングの映像）。
const COVER_FOLLOWS := ["WHT", "D02"]
const COVER_REST := deg_to_rad(12.0) # 腕が水平の時の、口の上向きの角度。構え、歩き、ほかの武器
const COVER_RAISE := deg_to_rad(36.0) # 同じ角度。大剣で斬る間は、肩が入って見えるように高く上げる
const COVER_YAW := 0.85 # 横の向きを追う割合。全部追うと、後ろから見て胸との間が開く
const COVER_LIFT := 0.45 # 上腕の上げ下げを追う割合。残りは口の中で腕が動く
const COVER_SIDE := 0.30 # 腕が下がり切った所や体の内側で、口を外へ向けておく強さ
const COVER_TURN := 0.7 # 1コマに回ってよい量。上腕が動いた角度のこの割合と、次の角度の分まで
const COVER_TURN_LEAST := deg_to_rad(7.0)
const COVER_TURN_MOST := deg_to_rad(24.0) # 腕が1コマで大きく跳ぶ所（槍の左手の持ち直しなど）でも、肩当ては数コマかけて回す
const COVER_OUT := Vector2(0.004, 0.018) # 口の先へ、体の外へずらす幅
const COVER_OUT_AT := deg_to_rad(50.0)
static func _cover_on_arm(shoulder: Node3D, joint: String, side: float, was: Dictionary, own: Quaternion, strike: float) -> Quaternion:
    var upper := shoulder.get_node_or_null("UpperArm_" + joint.right(1)) as Node3D
    if upper == null or strike < 0.0:
        was.erase(joint)
        return own
    var arm := (shoulder.basis.orthonormalized() * (upper.basis * Vector3(side, 0.0, 0.0))).normalized()
    var yaw := COVER_YAW * atan2(-arm.z, maxf(arm.x * side, 0.0) + COVER_SIDE)
    var lift := lerpf(COVER_REST, COVER_RAISE, strike) + COVER_LIFT * asin(clampf(arm.y, -1.0, 1.0))
    var want := Quaternion(Vector3.UP, side * yaw) * Quaternion(Vector3.BACK, side * lift)
    var tick := Engine.get_process_frames()
    var last: Array = was.get(joint, [])
    if last.size() == 4 and tick - int(last[0]) <= 2:
        # 同じコマで何度呼ばれても、前のコマから数える
        var from: Quaternion = last[1] if tick != int(last[0]) else last[3]
        var arm_from: Vector3 = last[2]
        if tick != int(last[0]):
            was[joint + "_arm"] = arm_from
        else:
            arm_from = was.get(joint + "_arm", arm_from)
        var left := from.angle_to(want)
        var most := minf(COVER_TURN * arm_from.angle_to(arm), COVER_TURN_MOST) + COVER_TURN_LEAST
        if left > most:
            want = from.slerp(want, most / left)
        was[joint] = [tick, want, arm, from]
    else:
        was[joint] = [tick, want, arm, want]
    return want


static func fit_shoulder_covers(parts: Array, arms: String, torso: String, was: Dictionary = {}, strike: float = -1.0) -> void:
    # The covers sit over the common pivot, but the inherited legacy yaw
    # swings their rear edges into the backpack. Follow lift and roll only.
    if arms in [S04, NeonArmor.SET, TIN, KRG, AST, IVR, SUI, GAI, KAM, BEN, BAN, MAK, MAR, TWN, DME, SOH, "RNG", "MNO", "SPK", "TAL", "BLD", "WHL", S13, R07, "RBA", "RBC", "RBD", "RBG", "RBH", "HKG", "RAI", "TAR", "FUJ", "LPS", "LNX", "SHR", "CRW", "FLR"] or arms in Letters.IDS:
        return
    var wide_collar := arms in ["WHT", "D02"] and torso == "ARIA"
    var clearance := 0.036 if wide_collar else 0.020
    var depth := -0.020 if wide_collar else 0.0
    for piece: MeshInstance3D in parts:
        var shoulder := piece.get_parent_node_3d()
        var joint := String(shoulder.name)
        if not LEGACY_SHOULDER_MESH_OFFSET.has(joint):
            continue
        if (arms == PAK and torso == PAK) or (arms == ORG and torso == ORG):
            # The paired plates already have a measured sweep clearance.
            # Reset the mixed-torso fit on return to the authored sockets.
            piece.transform = Transform3D.IDENTITY
            continue
        var angles := shoulder.quaternion.get_euler()
        angles.y = 0.0
        var from_chest := shoulder.basis.inverse()
        var side := -1.0 if joint.ends_with("_L") else 1.0
        piece.position = from_chest * Vector3(side * clearance, 0.0, depth)
        var turn := Quaternion.from_euler(angles)
        if arms in COVER_FOLLOWS:
            turn = _cover_on_arm(shoulder, joint, side, was, turn, strike)
            # 回した分だけ、口の先の方と外へずらす。元の位置で回すと、内側の角が胸と頭へ入る
            var moved := minf(1.0, turn.angle_to(Quaternion.from_euler(angles)) / COVER_OUT_AT)
            piece.position += from_chest * (turn * Vector3(side * COVER_OUT.x, 0.0, 0.0) + Vector3(side * COVER_OUT.y, 0.0, 0.0)) * moved
        piece.basis = from_chest * Basis(turn)


## ハイモデル版だけで着る、100万最適化版の形。型式、塗装、装備の記録は通常の形と共通。
## 関節から見た仕上がりの寸法で作ってあるので、体つきと頭の大きさの変形は掛けない。オープニングと冒頭の戦いは、始める時に選んだ方の形（sera_opening_screening.gd）。
const HIGH_SOURCES := {
    "WHT": "res://models/modular/white_hi.glb",
    "D02": "res://models/modular/white_d02_hi.glb",
}


static var _catalog: GDScript
static func is_high(set_id: String, rig: Node = null) -> bool:
    if not HIGH_SOURCES.has(set_id):
        return false
    if _catalog == null:
        _catalog = load("res://scripts/sera_prototype_catalog.gd")
    return _catalog.high_models_only


static func _load_scene(path: String) -> Node3D:
    path = EquipmentAtlas.SCENES.get(path, path)
    if ResourceLoader.exists(path, "PackedScene"):
        var scene := ResourceLoader.load(path, "PackedScene") as PackedScene
        if scene != null:
            return scene.instantiate() as Node3D
    if not FileAccess.file_exists(path):
        return null
    # Android editor may be synchronizing the project before import.
    var reader := GLTFDocument.new()
    var state := GLTFState.new()
    if reader.append_from_file(path, state) != OK:
        return null
    return reader.generate_scene(state) as Node3D


static func _read_templates(set_id: String, source_override: String = "") -> Array:
    var key_id := set_id if source_override.is_empty() else set_id + "@" + source_override
    if _templates.has(key_id):
        return _templates[key_id]
    var path := String(SOURCES[set_id]) if source_override.is_empty() else source_override
    var model := _load_scene(path)
    if model == null:
        return []
    var result: Array = []
    var found: Dictionary = {}
    var solid_materials: Dictionary = {}
    for node in model.find_children("*", "MeshInstance3D", true, false):
        var mesh_node := node as MeshInstance3D
        var key := String(mesh_node.name).split("__", false)
        if key.size() != 3 or key[0] not in REQUIRED[set_id] or mesh_node.mesh == null:
            model.free()
            return []
        var material := mesh_node.get_active_material(0) as StandardMaterial3D
        if material == null or mesh_node.mesh.get_surface_count() != 1:
            model.free()
            return []
        # R10 exports an explicit black emissiveFactor. Godot imports that
        # as emission ON, excluding solid armor from cel shading and ID depth.
        if (set_id in ["VSP", S04, NeonArmor.SET, S13, S01, FIN, TIN, PAK, ORG, KRG, AST, IVR, SUI, GAI, KAM, BEN, BAN, MAK, MAR, TWN, DME, SOH, "RNG", "MNO", "SPK", "TAL", "BLD", "WHL", R07, "RBA", "RBC", "RBD", "RBG", "RBH", "HKG", "RAI", "TAR", "FUJ", "LPS", "LNX", "SHR", "CRW", "FLR"] or set_id in Letters.IDS) and material.emission_enabled and (
                material.emission == Color.BLACK and material.emission_texture == null):
            if not solid_materials.has(material):
                var solid := material.duplicate() as StandardMaterial3D
                solid.emission_enabled = false
                solid_materials[material] = solid
            material = solid_materials[material]
        result.append({"slot": key[0], "joint": key[1], "label": String(mesh_node.name),
            "geometry": mesh_node.mesh, "material": material})
        found[key[0]] = true
    model.free()
    if found.size() != REQUIRED[set_id].size():
        return []
    if source_override not in HIGH_SOURCES.values():
        # The masters' separate elbow/knee links were merged into the next part.
        result = SplitJoints.divide(set_id, result)
        BodyShape.bend(set_id, result)
        preload("res://scripts/sera_groove_width.gd").widen(set_id, result)
        result = preload("res://scripts/sera_shoulder_cut.gd").divide(set_id, result)
        result = preload("res://scripts/sera_shoulder_rib.gd").fill(set_id, result)
    else:
        preload("res://scripts/sera_groove_width.gd").widen(set_id + "@hi", result)
    _templates[key_id] = result
    return result


# 頭身合わせ（v714）：頭だけを、あごの高さを動かさずに拡大・縮小して、5・6・7.5・9頭身のどれかに寄せる。
# 頭身は「頭頂までの高さ ÷ 頭の高さ」。耳・角・アンテナ・髪は数えない。体・首・動きは変えない。
# 段から約5%以内に入り、どの体や武器と組んでも新しく目立つ食い込みが出にくい所で止めてある。ここに無い頭は、そのままで段に近い。
# 値は [倍率, 頭の骨から見たあごの高さ(m)]。
const HEAD_FIT := {
    # 体つきをスカベンジャーへ寄せた機体（2026-12-27 採用）。頭の骨を中心に拡大・縮小し、首を伸ばす（sera_body_shape.gd）。約6頭身
    "WHT": [0.8177, 0.0], # セラホワイト 5.0 → 6.0頭身
    "D02": [0.8177, 0.0], # 破損セラホワイト 5.0 → 6.0頭身
    "FIN": [0.8398, 0.0], # ミリタリー 5.2 → 6.1頭身
    "ARIA": [1.0349, 0.0], # アリア 6.1頭身のまま
    # 5頭身
    "TAR": [0.953, -0.0201], # タルトバニー 4.6 → 4.8頭身
    "MNO": [0.919, -0.1616], # サイクロプス 4.6 → 4.9頭身
    "RBD": [0.949, -0.1505], # ボクサーバニー 4.7 → 4.9頭身
    # 6頭身
    "MAK": [0.891, -0.1376], # ウインチ 5.5 → 6.0頭身
    "GAI": [1.042, -0.0950], # ボルト 6.5 → 6.2頭身
    "PAK": [1.053, 0.0105], # スカベンジャー 6.6 → 6.3頭身
    # 7.5頭身
    "DOM": [0.886, 0.0381], # Lゴーレム 6.8 → 7.5頭身
    "GRN": [1.0, 0.0364],
    "RNG": [0.925, -0.0754], # オービット 7.0 → 7.5頭身
    "VSP": [0.929, -0.0017], # ベスパ 7.0 → 7.5頭身
    "RBC": [0.936, -0.0956], # ローラーバニー 7.1 → 7.5頭身
    "SUI": [0.946, -0.0766], # エメラルド 7.2 → 7.5頭身
    "RBA": [1.062, -0.0034], # ルナバニー 8.1 → 7.7頭身
    "LPS": [1.071, -0.0141], # ラピス 8.1 → 7.7頭身
    "LNX": [0.87, -0.036],
    "RIN": [1.069, 0.0492], # Lサイクロン 8.2 → 7.7頭身
    # 9頭身
    "DME": [0.908, -0.1090], # アポロ 8.3 → 9.0頭身
    "MAR": [0.947, -0.0360], # タービン 8.6 → 9.0頭身
    "RBG": [1.046, 0.0021], # シールドバニー 9.6 → 9.2頭身
    "IVR": [1.079, 0.0099], # アイボリー 9.6 → 9.0頭身
    "TWN": [1.083, -0.0084], # スラッシャー 9.7 → 9.0頭身
    "BLD": [1.087, -0.0467], # サーベル 9.7 → 9.0頭身
    "RBH": [1.087, 0.0120], # ウイングバニー 9.9 → 9.2頭身
    "VAL": [1.077, 0.0494], # Lバルキリー 10.0 → 9.4頭身
    "WHL": [1.082, -0.0357], # ホイール 10.1 → 9.4頭身
    "BAN": [1.073, 0.0035], # スプリング 10.1 → 9.4頭身
    "SWF": [1.082, 0.0109], # Lフェニックス 10.2 → 9.4頭身
    "KRG": [1.095, -0.0832], # レイブン 10.2 → 9.4頭身
    "OBS": [1.101, 0.0393], # Lアメジスト 10.3 → 9.4頭身
    "SOH": [1.198, -0.0664], # バイソン 11.1 → 9.5頭身
}


static func install(rig: Node3D, register: Callable, only_sets: Variant = null) -> void:
    var bones: Dictionary = {}
    for candidate in (rig.get("bones") as Dictionary).values():
        if candidate is Node3D:
            bones[String(candidate.name)] = candidate
    for set_id: String in SOURCES:
        if only_sets is Array and not only_sets.has(set_id):
            continue
        if (set_id in [NeonArmor.SET, S13, S01, FIN, TIN, PAK, ORG, KRG, AST, IVR, SUI, GAI, KAM, BEN, BAN, MAK, MAR, TWN, DME, SOH, "RNG", "MNO", "SPK", "TAL", "BLD", "WHL", R07, "RBA", "RBC", "RBD", "RBG", "RBH", "HKG", "RAI", "TAR", "FUJ", "LPS", "LNX", "SHR", "CRW", "FLR"] or set_id in Letters.IDS) and bool(rig.get_meta("sera_screening_only", false)):
            continue # The film pins separate, damaged cast assets.
        # A finished cut pins its fitted hand geometry separately from the
        # current player part. Keep gameplay's cached resources independent.
        var screening_source := ""
        if set_id == "D02" and bool(rig.get_meta("sera_screening_only", false)):
            screening_source = String(rig.get_meta("sera_screening_d02_source", ""))
        var high := is_high(set_id, rig)
        if high:
            screening_source = HIGH_SOURCES[set_id]
        var parts := _read_templates(set_id, screening_source)
        if parts.is_empty():
            push_warning("SERA armor: unavailable " + set_id)
            continue
        var set_bones := SplitJoints.with_links(set_id, bones)
        if set_id == NeonArmor.SET:
            set_bones = NeonArmor.with_aux_axes(set_bones)
        var all_present := true
        for part: Dictionary in parts:
            if not set_bones.has(part["joint"]):
                all_present = false
                break
        if not all_present:
            push_warning("SERA armor: Standard mount missing for " + set_id)
            continue
        var rear: Node3D
        if "booster" in REQUIRED[set_id]:
            rear = Node3D.new()
            rear.name = "BOOSTER_" + set_id
            rear.position = BACK_SOCKET
            (bones["Chest"] as Node3D).add_child(rear)
        for part: Dictionary in parts:
            var pivot: Node3D = rear if part["slot"] == "booster" else set_bones[part["joint"]]
            var piece := MeshInstance3D.new()
            piece.name = set_id + "_" + part["label"]
            piece.mesh = part["geometry"]
            if set_id != NeonArmor.SET:
                piece.position = LEGACY_SHOULDER_MESH_OFFSET.get(part["joint"], Vector3.ZERO)
            if part["slot"] == "head" and part["joint"] == "Head" and HEAD_FIT.has(set_id) and not high:
                var chin := Vector3(0.0, HEAD_FIT[set_id][1], 0.0)
                piece.position = chin + (piece.position - chin) * float(HEAD_FIT[set_id][0])
                piece.scale = Vector3.ONE * float(HEAD_FIT[set_id][0])
            if part["slot"] == "booster" and BodyShape.has(set_id):
                piece.scale = Vector3.ONE * BodyShape.pack(set_id)
            piece.material_override = preload("res://scripts/sera_visor_glass.gd").dress(preload("res://scripts/sera_visor_depth.gd").dress(set_id, part["material"], part["label"]))
            if set_id == NeonArmor.SET:
                NeonArmor.tag_panel(piece, part["label"], part["material"])
            if (set_id in ["VSP", S04, NeonArmor.SET, S13, S01, FIN, TIN, PAK, ORG, KRG, AST, IVR, SUI, GAI, KAM, BEN, BAN, MAK, MAR, TWN, DME, SOH, "RNG", "MNO", "SPK", "TAL", "BLD", "WHL", R07, "RBA", "RBC", "RBD", "RBG", "RBH", "HKG", "RAI", "TAR", "FUJ", "LPS", "LNX", "SHR", "CRW", "FLR"] or set_id in Letters.IDS) and (part["material"] as StandardMaterial3D).emission_enabled:
                # The luminous optics still hide outlines of objects behind them.
                piece.set_meta("sera_outline_occluder_only", true)
                piece.set_meta("sera_outline_emissive_protect", true)
            if set_id == IVR and part["label"] in ["torso__Chest__Armor", "arms__ShoulderArmor_L__Armor", "arms__ShoulderArmor_R__Armor"]:
                piece.set_meta("sera_outline_group", "%d_ivr_chest" % rig.get_instance_id())
            elif set_id == IVR and str(part["label"]).get_slice("__", 2) in ["Armor", "Accent"] and str(part["label"]).get_slice("__", 0) in ["arms", "legs"]:
                piece.set_meta("sera_outline_group", "%d_ivr_%s" % [rig.get_instance_id(), str(part["label"]).get_slice("__", 1)])
            if set_id in [BEN, BAN] and part["slot"] in ["arms", "legs"] and not String(part["label"]).ends_with("__Armor") and not String(part["joint"]).begins_with("Hand") and not String(part["joint"]).begins_with("Foot"):
                # 細い棒と管の束は、束の外側だけに線を引く(戦闘で黒い針金に見えないように)
                piece.set_meta("sera_outline_group", "%d_%s_%s_%s" % [rig.get_instance_id(), set_id, part["slot"], String(part["joint"]).right(1)])
            if high:
                piece.set_meta("sera_high_model", true)
            piece.set_meta("sera_equipment_slot", part["slot"])
            piece.set_meta("sera_equipment_set", set_id)
            piece.set_meta("sera_graphics_outline_category", "part")
            piece.set_meta("sera_paint_region_id", part.get("region", part["label"]))
            piece.set_meta("sera_paint_material_id", "native")
            piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
            piece.visible = false
            pivot.add_child(piece)
            register.call(set_id, part["slot"], piece)


# B07 has its own source so the existing four D02 pieces remain usable if
# the optional pack is absent. The two GLB markers, not the skin or an FX
# animation, define the shared film and tutorial origins.
const D02_BOOSTER_PATH := "res://models/modular/b07_d02.glb"
const D02_BOOSTER_HIGH := "res://models/modular/b07_d02_hi.glb"
const D02_PORTS := ["D02_Nozzle_L", "D02_Nozzle_R"]

# Godot UV origin is at the top left. Cells (0,3) and (1,3) alone carry
# the two enamels. Keep the contacts, fractured edges and throat unpainted.
static var _d02_enamel_mask: ImageTexture

static func install_d02_booster(rig: Node3D, register: Callable) -> Node3D:
    var chest := rig.get_node_or_null("Waist/Torso/Chest") as Node3D
    if chest == null:
        return null
    var high := is_high("D02", rig)
    var rear := _load_scene(D02_BOOSTER_PATH if not high else D02_BOOSTER_HIGH)
    if rear == null:
        return null
    var piece := rear.get_node_or_null("booster__Chest__D02_Worn") as MeshInstance3D
    if piece == null or piece.mesh == null or piece.mesh.get_surface_count() != 1:
        rear.free()
        return null
    for path in D02_PORTS:
        if not rear.get_node_or_null(path) is Node3D:
            rear.free()
            return null
    var solid := piece.get_active_material(0) as StandardMaterial3D
    if solid == null:
        rear.free()
        return null
    rear.name = "BOOSTER_D02"
    rear.position = BACK_SOCKET if not high else Vector3.ZERO
    if _d02_enamel_mask == null:
        var mask := Image.create(4, 4, false, Image.FORMAT_L8)
        mask.fill(Color.BLACK)
        mask.fill_rect(Rect2i(0, 3, 2, 1), Color.WHITE)
        _d02_enamel_mask = ImageTexture.create_from_image(mask)
    if high:
        piece.set_meta("sera_high_model", true)
    else:
        piece.set_meta("sera_paint_mask", _d02_enamel_mask)
    piece.set_meta("sera_wear_id", "B07.D02.housing")
    piece.set_meta("sera_wear_material", 0)
    piece.set_meta("sera_wear_age", 1)
    piece.set_meta("sera_paint_region_id", str(piece.name))
    piece.set_meta("sera_paint_material_id", "native")
    piece.set_meta("sera_equipment_slot", "booster")
    piece.set_meta("sera_equipment_set", "D02")
    piece.set_meta("sera_graphics_outline_category", "part")
    piece.material_override = solid
    piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    piece.visible = false
    piece.name = "D02_" + str(piece.name)
    chest.add_child(rear)
    register.call("D02", "booster", piece)
    return rear


# B09 is the intact twin-nozzle housing. It retains B07's mating face and
# actual marker bases; do not replace the damaged story asset.
const WHITE_BOOSTER_PATH := "res://models/modular/b09_white.glb"
const WHITE_BOOSTER_HIGH := "res://models/modular/b09_white_hi.glb"
const WHITE_PORTS := ["WHT_Nozzle_L", "WHT_Nozzle_R"]
const WHITE_PIECES := ["booster__Chest__WHT_Standard", "booster__Chest__Amber_Core"]
# Older saves tint only the two white enamel atlas cells, not the metalwork
# or exhaust throats. Zone paint uses assets/paint_zones like the body.
static var _white_enamel_mask: ImageTexture

static func install_white_booster(rig: Node3D, register: Callable) -> Node3D:
    var chest := rig.get_node_or_null("Waist/Torso/Chest") as Node3D
    if chest == null:
        return null
    var high := is_high("WHT", rig)
    var rear := _load_scene(WHITE_BOOSTER_PATH if not high else WHITE_BOOSTER_HIGH)
    if rear == null:
        return null
    # 外装は本体と同じ描き方、灯りだけが光る。
    var pieces: Array[MeshInstance3D] = []
    for path: String in WHITE_PIECES if not high else ["booster__Chest__Ceramic_and_Frame", "booster__Chest__Amber_Core"]:
        var piece := rear.get_node_or_null(path) as MeshInstance3D
        if piece == null or piece.mesh == null or piece.mesh.get_surface_count() != 1 \
                or not piece.get_active_material(0) is StandardMaterial3D:
            rear.free()
            return null
        pieces.append(piece)
    for path in WHITE_PORTS:
        if not rear.get_node_or_null(path) is Node3D:
            rear.free()
            return null
    rear.name = "BOOSTER_WHT"
    rear.position = BACK_SOCKET if not high else Vector3.ZERO # 高精細の背部は胸の関節から見た座標
    if _white_enamel_mask == null:
        var mask := Image.create(4, 2, false, Image.FORMAT_L8)
        mask.fill(Color.BLACK)
        mask.fill_rect(Rect2i(0, 0, 2, 1), Color.WHITE)
        _white_enamel_mask = ImageTexture.create_from_image(mask)
    if high:
        for piece in pieces:
            piece.set_meta("sera_high_model", true)
    else:
        pieces[0].set_meta("sera_paint_mask", _white_enamel_mask)
    pieces[0].set_meta("sera_wear_id", "B09.WHT.housing")
    pieces[0].set_meta("sera_wear_material", 0)
    pieces[0].set_meta("sera_wear_age", 1)
    var size := BodyShape.pack("WHT") if not high else 1.0
    for port in WHITE_PORTS:
        (rear.get_node(port) as Node3D).position *= size
    chest.add_child(rear)
    for piece in pieces:
        piece.set_meta("sera_paint_region_id", str(piece.name))
        piece.set_meta("sera_paint_material_id", "native")
        piece.set_meta("sera_equipment_slot", "booster")
        piece.set_meta("sera_equipment_set", "WHT")
        piece.set_meta("sera_graphics_outline_category", "part")
        piece.material_override = piece.get_active_material(0)
        piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        piece.visible = false
        piece.name = "WHT_" + str(piece.name)
        piece.position *= size
        piece.scale *= size
        register.call("WHT", "booster", piece)
    return rear


# Keep the handheld variants separate from SOURCES (arm/leg fit IDs).
# Distances are in the animated Standard Sword / Shield frames.
# Rear rails touch just beyond the A/B palm. Centre the shorter grip on
# the Standard fist centre (z = 0.2181), relative to the Sword pivot (-14).
# WL03's inner supports sit on the hand and distal forearm, measured
# from their original meshes at the neutral exhibit wrist angle.
const SHIELD_CONTACT := 0.262
const FOREARM_FACE := 0.120 # 盾が載る、前腕の甲のだいたいの高さ(m)
const WHITE_SHIELD_SEAT := -0.0045 # セラホワイトの前腕の甲は、元の形より低い
const SHIELD_BASIS := Basis(Vector3.BACK, Vector3.RIGHT, Vector3.UP)
const SHIELD_MOUNTS := {
    TIN: Vector2(0.0, 0.167),
    PAK: Vector2(0.0, 0.251),
    S13: Vector2(0.0, 0.228),
    S04: Vector2(0.0, 0.039),
    "WHT": Vector2(13.6, 0.212),
    "D02": Vector2(13.6, 0.212),
    "ARIA": Vector2(2.9, 0.184),
    IVR: Vector2(0.0, 0.196),
    DME: Vector2(0.0, 0.23),
    SOH: Vector2(0.0, 0.21),
    "RNG": Vector2(0.0, 0.21),
    "MNO": Vector2(0.0, 0.21),
    "SPK": Vector2(0.0, 0.21),
    "TAL": Vector2(0.0, 0.21),
    "BLD": Vector2(0.0, 0.21),
    "WHL": Vector2(0.0, 0.21),
    GAI: Vector2(0.0, 0.2325),
    KAM: Vector2(0.0, 0.218),
    BEN: Vector2(0.0, 0.166),
    BAN: Vector2(0.0, 0.172),
    MAK: Vector2(0.0, 0.276),
    SUI: Vector2(0.0, 0.196),
    MAR: Vector2(0.0, 0.166),
    TWN: Vector2(0.0, 0.25),
}
# Extra lift for WL04 on bulky forearms (its rear face is flat, WL03 is hollow).
# Negative values close the gap on slim forearms.
const AST_FOREARM_LIFT := -0.0825
const KRG_SHIELD_LIFT := {"WHT": -0.0085, S04: 0.12, FIN: -0.050, S13: -0.021, S01: -0.056,
    PAK: -0.016, ORG: -0.033, NeonArmor.SET: -0.099, KRG: -0.082, AST: AST_FOREARM_LIFT, IVR: 0.010, SUI: 0.0, GAI: -0.008, KAM: 0.0, BEN: 0.01, BAN: 0.0, MAK: 0.0, MAR: 0.0, TWN: 0.023, DME: -0.008, SOH: 0.0, "RNG": -0.0277, "MNO": -0.0133, "SPK": -0.0463, "TAL": -0.0157, "BLD": -0.0526, "WHL": -0.0425}
# WL05-WL14 are authored on the WL03 seat: same axes, rear bars at z = -0.064 m.
# The lift clears the S-04 forearm and closes the gap on the two slim forearms.
const CORE_SHIELD_LIFT := {S04: 0.125, NeonArmor.SET: -0.104, S01: -0.056, AST: AST_FOREARM_LIFT, SUI: 0.0, GAI: 0.0, KAM: 0.0, BEN: 0.0, BAN: -0.008, MAK: 0.0, MAR: 0.0, TWN: 0.012, DME: -0.005, SOH: 0.0, "RNG": -0.0455, "MNO": -0.0134, "SPK": -0.0467, "TAL": -0.0355, "BLD": -0.032, "WHL": -0.0537}
# WL03 on the slim NEON forearm: closes the gap between the hollow rear and the arm.
const AMBER_SHIELD_ON_NEON := -0.086
const CORE_SHIELDS := ["RBG", "AST", "J01", "J02", "J03", "J04", "J05", "J06", "J07", "J08", "J09", "J10", "J11", "J12", "J13", "J14", "J15"]
const MECH_SHIELDS := ["AMB", "KRG", "RBG", "AST", "J01", "J02", "J03", "J04", "J05", "J06", "J07", "J08", "J09", "J10", "J11", "J12", "J13", "J14", "J15"]
const AMBER_GRIP := Vector3(0.0, 4.0, 14.2181) * 0.065
# WR06 and WR07 are authored on the WR04 socket: same origin, scale, tip (-Y) and leading edge (+X).
const DKO := "DKO"
const DKO_LABEL := "DKO_Blade"
const RKO := "RKO"
const RKO_LABEL := "RKO_Blade"
# WR08-WR17 except WR15 (two-handed, sera_wr05.gd): one-handed axes on the same socket. The bit is the leading edge.
const AXES := ["AXA", "AXB", "AXC", "AXD", "AXE", "AXF", "AXG", "AXI", "AXJ"]
# WR29-WR33: one-handed swords on the same socket.
const SWORDS := ["SWA", "SWB", "SWC", "SWD", "SWE", "KNA", "KNB", "KNC", "KND", "KNE"]
# WR34, WR35, WR60: rapiers. Same socket and scale; their own carriage and strikes (sera_rapier_motion.gd).
const RAPIERS := ["RPA", "RPB", "RPC"]
# WR28: the lance. Same socket and scale; its own strikes (sera_lance_motion.gd).
const LNC := "LNC"
const LNC_LABEL := "AST_Lance"
# WR71-WR74: the same mount, tip and strikes.
const LANCES := HandRules.LANCES
const AMBER_SOCKET := ["AMB", DKO, RKO, LNC, "AXA", "AXB", "AXC", "AXD", "AXE", "AXF", "AXG", "AXI", "AXJ", "SWA", "SWB", "SWC", "SWD", "SWE", "KNA", "KNB", "KNC", "KND", "KNE", "RPA", "RPB", "RPC", "LNA", "LNB", "LND", "LNE"]
static var _hand_meshes: Dictionary = {}


# Every weapon on the WR04 socket plays the WR04 clips and uses its grip. The katanas share the WR03 ones.
static func sword_motion_set(set_id: String) -> String:
    return "AMB" if set_id in AMBER_SOCKET else "K" if HandRules.is_katana(set_id) else set_id


static func install_hand_parts(sword: Node3D, shield: Node3D, register: Callable) -> void:
    _install_hand_part(sword, "weapon_r", "SERA_Sword_1000T", register)
    _install_hand_part(sword, "weapon_r", DKO_LABEL, register, DKO)
    _install_hand_part(sword, "weapon_r", RKO_LABEL, register, RKO)
    for lance: String in LANCES:
        _install_hand_part(sword, "weapon_r", LNC_LABEL if lance == LNC else lance + "_Lance", register, lance)
    for blade: String in AXES + SWORDS + RAPIERS:
        _install_hand_part(sword, "weapon_r", blade + "_Blade", register, blade)
    _install_hand_part(shield, "weapon_l", "SERA_Shield_1000T", register)
    _install_hand_part(shield, "weapon_l", "KRG_Shield", register, "KRG")
    for core: String in CORE_SHIELDS:
        _install_hand_part(shield, "weapon_l", core + "_Shield", register, core)


static func _install_hand_part(pivot: Node3D, slot: String, label: String, register: Callable, set_id: String = "AMB") -> void:
    if pivot == null:
        push_warning("Missing SERA hand mount: " + slot)
        return
    if not _hand_meshes.has(label):
        var scene := _load_scene("res://models/modular/" + label + ".glb")
        if scene == null:
            push_warning("Missing SERA equipment: " + label)
            return
        var nodes := scene.find_children("*", "MeshInstance3D", true, false)
        var source := nodes.front() as MeshInstance3D if not nodes.is_empty() else null
        if source != null and source.mesh != null:
            _hand_meshes[label] = EquipmentAtlas.mesh(PlayerAtlas.hand_mesh(label, source.mesh))
        scene.free()
        if not _hand_meshes.has(label):
            push_warning("Missing SERA equipment mesh: " + label)
            return
    var part := MeshInstance3D.new()
    part.name = label
    part.mesh = _hand_meshes[label]
    # Keep the emissive materials on the imported mesh, including WR04 Edge_Light.
    if slot == "weapon_r":
        # White bevel (+X) leads the three strikes. Keep local -Y pointing toward the tip.
        part.basis = Basis(Vector3.RIGHT, Vector3.BACK, Vector3.DOWN).scaled(Vector3.ONE * 1.62)
        part.position = AMBER_GRIP
    else:
        seat_mechanical_shield(part, "A")
    part.set_meta("sera_preserve_imported_mesh", true)
    part.set_meta("sera_equipment_slot", slot)
    part.set_meta("sera_equipment_set", set_id)
    part.set_meta("sera_graphics_outline_category", "part")
    part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    part.visible = false
    pivot.add_child(part)
    register.call(set_id, slot, part)


static func seat_mechanical_shield(part: MeshInstance3D, arms: String, weapon := "") -> void:
    # Apply this only to the shield mesh. The carrier and wrist keep their pose.
    var mount: Vector2 = SHIELD_MOUNTS.get(arms, Letters.SHIELD.get(arms, Vector2(0.0, SHIELD_CONTACT)))
    var tilt := Basis(Vector3.BACK, deg_to_rad(mount.x))
    part.basis = tilt * SHIELD_BASIS
    var depth := -part.mesh.get_aabb().position.z
    var set_id := str(part.get_meta("sera_equipment_set", "AMB"))
    if Rabbit.SETS.has(arms):
        depth += float(Rabbit.SETS[arms]["shield"])
        mount.y = float(Rabbit.SETS[arms]["shield_along"])
    elif set_id == "KRG":
        depth += float(KRG_SHIELD_LIFT.get(arms, 0.0))
    elif arms == KRG:
        depth -= 0.083
    elif MechSix.has(arms) and set_id not in CORE_SHIELDS:
        depth += float(MechSix.SETS[arms]["shield_lift"])
    elif arms == AST and set_id not in CORE_SHIELDS:
        depth += AST_FOREARM_LIFT
    elif set_id == "AMB" and arms == NeonArmor.SET:
        depth += AMBER_SHIELD_ON_NEON
    elif set_id in CORE_SHIELDS:
        depth += float(CORE_SHIELD_LIFT.get(arms, 0.0))
    if arms == "WHT":
        depth += WHITE_SHIELD_SEAT
    if BodyShape.has(arms): # 前腕の厚みが変わった分
        depth += FOREARM_FACE * (BodyShape.forearm(arms) - 1.0)
    depth -= CarrySeat.shield(arms, "LANCE" if weapon in LANCES else set_id) # 測った浮きの分
    part.position = Vector3(0.0, mount.y, 0.0) + tilt * Vector3(0.0, depth, 0.0)
    if Rabbit.SETS.has(arms):
        part.position.x -= float(Rabbit.SETS[arms].get("shield_out", 0.0))
