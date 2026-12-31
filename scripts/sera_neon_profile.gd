extends RefCounted
## Generated from the accepted opaque Modesta shape + its separate 75% optical map.
const SET := "NEON"
const HEAD_BIND := {
    "Head": Vector3(0, 0.06539736, 0.0137187),
}
const TORSO_BIND := {
    "Torso": Vector3(0, 0.18217837, 0),
    "Chest": Vector3(0, 0.09809605, 0),
    "Neck": Vector3(0, 0.24757574, 0),
}
const ARMS_BIND := {
    "Forearm_R": Vector3(0.2443326, 0.0, 0.0),
    "Hand_R": Vector3(0.26908876, 0.0, 0.0),
    "Forearm_L": Vector3(-0.2443326, 0.0, 0.0),
    "Hand_L": Vector3(-0.26908876, 0.0, 0.0),
}
const LEGS_BIND := {
    "Waist": Vector3(0, 1.05102907, 0),
    "Thigh_R": Vector3(0.08408233, 0, 0),
    "LowerLeg_R": Vector3(0.00467124, -0.38304171, -0.01401372),
    "Foot_R": Vector3(0.00467969, -0.43442534, 0.02899906),
    "Thigh_L": Vector3(-0.08408233, 0, 0),
    "LowerLeg_L": Vector3(-0.00467124, -0.38304171, -0.01401372),
    "Foot_L": Vector3(-0.00467969, -0.43442534, 0.02899906),
}
const SHOULDER_BIND := {
    "Shoulder_R": Vector3(0.12682417, 0.15882217, 0.0092285),
    "UpperArm_R": Vector3(0.03736993, 0, 0),
    "Shoulder_L": Vector3(-0.12682417, 0.15882217, 0.0092285),
    "UpperArm_L": Vector3(-0.03736993, 0, 0),
}
const AUX_AXES := {
    "Digit_R_1": ["Hand_R", Vector3(0.109526457, -0.001199830323, -0.03133045177)],
    "Digit_R_1_tip": ["Digit_R_1", Vector3(0.04099947406, -0.01019312422, -0.004166703743)],
    "Digit_R_2": ["Hand_R", Vector3(0.1112190274, -0.001311451736, -0.01044394659)],
    "Digit_R_2_tip": ["Digit_R_2", Vector3(0.04341326852, -0.005739588572, -0.0009371118324)],
    "Digit_R_3": ["Hand_R", Vector3(0.1083044339, 0.0003026483354, 0.01047238718)],
    "Digit_R_3_tip": ["Digit_R_3", Vector3(0.04315338807, -0.0003179338717, 0.002307348446)],
    "Digit_R_4": ["Hand_R", Vector3(0.1002317377, 0.002208633723, 0.03130201118)],
    "Digit_R_4_tip": ["Digit_R_4", Vector3(0.03743411771, 0.004969906974, 0.005427622326)],
    "Thumb_R": ["Hand_R", Vector3(0.05656369033, -0.01573919259, -0.02862633528)],
    "ThumbTip_R": ["Thumb_R", Vector3(0.02864973301, -0.0219744893, -0.02230311528)],
    "Digit_L_1": ["Hand_L", Vector3(-0.109526457, -0.001199830323, -0.03133045177)],
    "Digit_L_1_tip": ["Digit_L_1", Vector3(-0.04099947406, -0.01019312422, -0.004166703743)],
    "Digit_L_2": ["Hand_L", Vector3(-0.1112190274, -0.001311451736, -0.01044394659)],
    "Digit_L_2_tip": ["Digit_L_2", Vector3(-0.04341326852, -0.005739588572, -0.0009371118324)],
    "Digit_L_3": ["Hand_L", Vector3(-0.1083044339, 0.0003026483354, 0.01047238718)],
    "Digit_L_3_tip": ["Digit_L_3", Vector3(-0.04315338807, -0.0003179338717, 0.002307348446)],
    "Digit_L_4": ["Hand_L", Vector3(-0.1002317377, 0.002208633723, 0.03130201118)],
    "Digit_L_4_tip": ["Digit_L_4", Vector3(-0.03743411771, 0.004969906974, 0.005427622326)],
    "Thumb_L": ["Hand_L", Vector3(-0.05656369033, -0.01573919259, -0.02862633528)],
    "ThumbTip_L": ["Thumb_L", Vector3(-0.02864973301, -0.0219744893, -0.02230311528)],
    "Hair_mount": ["Head", Vector3(0, 0.24913248, 0.0062813)],
    "Hair_C1": ["Hair_mount", Vector3(0, -0.015, 0.052)],
    "Hair_R1": ["Hair_C1", Vector3(0.06, -0.085, 0.006)],
    "Hair_L1": ["Hair_C1", Vector3(-0.06, -0.085, 0.006)],
    "Hair_C2": ["Hair_C1", Vector3(0, -0.1, 0.05)],
    "Hair_R2": ["Hair_C2", Vector3(0.072, -0.08, -0.024)],
    "Hair_L2": ["Hair_C2", Vector3(-0.072, -0.08, -0.024)],
    "Hair_C3": ["Hair_C2", Vector3(0, -0.105, 0.03)],
    "Hair_R3": ["Hair_C3", Vector3(0.066, -0.085, -0.024)],
    "Hair_L3": ["Hair_C3", Vector3(-0.066, -0.085, -0.024)],
    "Hair_C4": ["Hair_C3", Vector3(0, -0.11, 0.029)],
    "Hair_R4": ["Hair_C4", Vector3(0.06, -0.095, -0.033)],
    "Hair_L4": ["Hair_C4", Vector3(-0.06, -0.095, -0.033)],
    "Hair_C5": ["Hair_C4", Vector3(0, -0.12, 0.006)],
    "Hair_R5": ["Hair_C5", Vector3(0.046, -0.085, -0.044)],
    "Hair_L5": ["Hair_C5", Vector3(-0.046, -0.085, -0.044)],
    "Hair_C6": ["Hair_C5", Vector3(0, -0.105, -0.007)],
}
## 透過する外装の材質。この名で終わる部品だけに、内側の壁と色付きの殻を重ねる。
const OPTICAL_MATERIALS := ["_Rose", "_Cyan"]
## 中が見えない、厚い色ガラスの部品。奥の壁は要らず、不透明の1枚で描く。
const SOLID_GLASS := ["_RoseLit", "_CyanLit"]
## 艶のある骨格と金具。バイザーは奥の光を持つ別の描き方。
const ENAMEL := ["_Frame", "_Ink", "_Iron", "_Steel", "_Lemon", "_Amber", "_Brass", "_Visor"]
## 殻の濃さの例外。髪の板は原画で明るい桃なので濃くする。1.0 は奥の壁を殻と同じ面に置く
## （かかとの殻は後ろが開いていて、斜めから背景が抜けるため）。
const SHELL_DENSITY := {"Scale": 0.72, "Vane": 0.72, "Crest": 0.72, "Counter": 1.0, "Breastplate": 0.48,
    "Pelvis": 0.52, "ThighShell": 0.50, "ShinShell": 0.50, "Dome": 0.58}
## 内部骨格の材質と、前後の明るさを測らない向き（長い骨の長さの向き）。
const BONE_MATERIALS := ["_BoneRose", "_BoneCyan"]
const BONE_ACROSS := {
    "ThighBone": Vector3(1, 0, 1),
    "ShinBone": Vector3(1, 0, 1),
    "UpperBone": Vector3(0, 1, 1),
}
