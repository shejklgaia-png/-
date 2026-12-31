extends RefCounted
## 膝・肘・腹部の「総合目標角度」を、機体ごとの関節構造に配分する。
##
## 動き・IK・判定が書き込む骨の回転は、関節1か所ぶんの総角度のまま変えない。
## 姿勢がすべて決まった後に apply() が次のように振り分け、次の姿勢計算の前に
## restore() が元へ戻す（装備のAP補正と同じ、累積しない可逆の補正）。
##   単一関節  … 登録なし。骨の回転をそのまま使う。
##   二重関節  … 中間リンクが share[0]、先の部品が残りを曲げる。合計は総角度。
##   多段の腹部 … Torso・Chest の回転を段ごとの比率で割り振る。合計は胸の向き。
##   追従装甲  … 装甲だけが総角度の一定割合で回る（膝当てなど）。先の部品は動かさない。
##
## 新しい機体は PROFILES に関節を登録し、GLBのメッシュ名の関節欄に中間リンク名
## （Elbow_L、Knee_L、KneeArmor_L、Abdomen_1 など）を使う。例：legs__Knee_L__Frame
##   "knee": {"near": 股側の軸, "far": 足側の軸, "share": [中間リンク, すね]}
##   "knee_armor": {"near": 装甲の軸, "share": [0.5], "tuck": 90度で膝へ引き込む量（任意）}
##   "hip_armor": {"near": Waist座標の軸（左）, "share": [0.25]}  腿を前へ上げた角度に追従する腰板
##       "aside" は横へ開いた角度、"flare" は前上げに応じて外へ逃がす割合、"front" は中央の前垂れの軸（いずれも任意）
##   "shoulder_armor": {"share": [0.5]}  上腕の回転の一定割合だけ回る肩装甲（ShoulderArmor_）
##       "hang"（腕を下げた角度）と "stray" があれば、下げた姿勢では半分、そこからの振りは stray の割合だけ追う
##       "follow" があれば、胸から見た上腕の向きへ、その割合だけ回る。"clear" は頭を避ける時の量: 外へ寄せる幅(m)、上腕に沿ってずらす幅(m)、外へ倒す角度(度)
##   "abdomen": {"pivots": [Waist座標の軸, …], "stages": ABDOMEN_SINGLE など}
## 腹部は最後の段が胸そのもの。それより下の段を Abdomen_1 から順に置く。
##
## 肘は前腕と手の向きを変えずに配分する。両手持ちの大剣だけは握り位置を優先する。
## 膝は足首の位置と靴の向きを保つ。軸が2本になるぶん脚の届く長さが変わるため、
## 膝の総角度を数度の範囲で解き直し、腿は長軸ひねりなしで向け直す。
const Links = preload("res://assets/sera_split_joint_links.gd")
const HandRules = preload("res://scripts/sera_hand_equipment_rules.gd")
const ScrapFit = preload("res://scripts/sera_scrap_fit.gd")
const ModularArmor = preload("res://scripts/sera_modular_armor.gd")

const Letters = preload("res://scripts/sera_letter_machines.gd")

const MechSix = preload("res://scripts/sera_mech_six.gd")
const HALF: Array[float] = [0.5, 0.5]
## つま先の計算に使う床の高さ（sera_equipment.gd の TRAINING_VISIBLE_FLOOR_Y と同じ値）。
const FLOOR_Y := -0.0335
## near / far: 骨の基準位置から見た肩・股側の軸と、手・足側の軸（m、左側。右はXを反転）。
## 値は原本 A04/A05・L05/L06 の Elbow・Forearm、Knee・LowerLeg のPivot差×0.065。
const WHITE_ELBOW := {"near": Vector3(0.04842891, 0.0, 0.0), "far": Vector3.ZERO, "share": HALF}
const WHITE_KNEE := {"near": Vector3.ZERO, "far": Vector3(0.0, -0.12818041, 0.0), "share": HALF}
const OWN_PROFILES := {
    "WHT": {"elbow": WHITE_ELBOW, "knee": WHITE_KNEE},
    "ARIA": {"elbow": WHITE_ELBOW, "knee": WHITE_KNEE},
    "D02": {"elbow": WHITE_ELBOW, "knee": WHITE_KNEE},
    # Fin mech R13。膝の2軸は股と足首を結ぶ直線上に88mm間隔。膝当ては上の軸で膝の半分。
    "FIN": {
        "elbow": WHITE_ELBOW,
        "knee": {"near": Vector3(0.0, -0.11081707, -0.00510213),
            "far": Vector3(0.0, -0.19850955, 0.00224831), "share": HALF},
        "knee_armor": {"near": Vector3(0.0, -0.11081707, -0.00510213), "share": [0.5],
            "tuck": Vector3(0.0, 0.015, 0.06)},
        "hip_armor": {"near": Vector3(-0.16, 0.137, 0.158), "share": [0.25]},
        "toe": {"pivot": Vector3(0.0, -0.20427, -0.24206), "sole": 0.030, "length": 0.237,
            "up": 0.96, "down": 0.31},
        "abdomen": {"pivots": [Vector3(0.0, 0.14720738, -0.0189945),
            Vector3(0.0, 0.2105, -0.016), Vector3(0.0, 0.264, -0.0127)],
            "stages": [[0.5, 0.2], [0.5, 0.3], [0.0, 0.5]]},
    },
    # オレンジ機 R04。つま先は足裏の切れ込みを軸に、床との距離から曲げる。膝は股と足首を結ぶ直線上の2軸。前腰の翼は腿の前上げの半分だけ開く。
    "ORG": {
        "elbow": {"near": Vector3(0.030, 0.0, 0.0), "far": Vector3(-0.030, 0.0, 0.0), "share": HALF},
        "knee": {"near": Vector3(0.0, -0.11081707, -0.00510213),
            "far": Vector3(0.0, -0.19850955, 0.00224831), "share": HALF},
        "knee_armor": {"near": Vector3(0.0, -0.11081707, -0.00510213), "share": [0.5]},
        "hip_armor": {"near": Vector3(-0.10, 0.17397093, -0.120), "share": [0.5]},
        "toe": {"pivot": Vector3(0.0, -0.20427, -0.24206), "sole": 0.030, "length": 0.331,
            "up": 0.96, "down": 0.31},
        "abdomen": {"pivots": [Vector3(0.0, 0.14720738, -0.0189945),
            Vector3(0.0, 0.2105, -0.016), Vector3(0.0, 0.264, -0.0127)],
            "stages": [[0.5, 0.2], [0.5, 0.3], [0.0, 0.5]]},
    },
    # セラ13 重装型 R04。膝当ては膝の半分、腰板は腿の前上げの60%、肩装甲は上腕の半分。
    "S13": {
        "elbow": {"near": Vector3(0.029265, 0.0, 0.0), "far": Vector3(-0.029265, 0.0, 0.0), "share": HALF},
        "shoulder_armor": {"share": [0.5]},
        "knee": {"near": Vector3(0.0, 0.044124, -0.001459), "far": Vector3(0.0, -0.044124, 0.001459), "share": HALF},
        "knee_armor": {"near": Vector3(0.0, 0.071089, -0.083162), "share": [0.5]},
        "hip_armor": {"near": Vector3(-0.247585, 0.137991, -0.046982), "share": [0.6]},
        "abdomen": {"pivots": [Vector3(0.0, 0.147797, -0.017566),
            Vector3(0.0, 0.211531, -0.017566), Vector3(0.0, 0.280169, -0.012663)],
            "stages": [[0.3, 0.3], [0.3, 0.3], [0.4, 0.4]]},
    },
    # R07 Fit R23。2軸の間隔は膝185mm・肘99mm。前後の腰板と肩装甲も追従する。
    "R07": {
        "elbow": {"near": Vector3(-0.018079, 0.0, 0.0), "far": Vector3(-0.117409, 0.0, 0.0), "share": HALF},
        "knee": {"near": Vector3(-0.003571, -0.05722, -0.014278), "far": Vector3(-0.020278, -0.239227, 0.011239), "share": HALF},
        "elbow_armor": {"near": Vector3(0.175475, 0.168274, -0.060714), "share": [0.75], "slack": 0.55},
        "stance": {"rise": 0.5},
        "front_plate": {"near": Vector3(0.0, 0.023839, -0.28607), "share": [0.75]},
        "rear_plate": {"near": Vector3(-0.257341, 0.000748, -0.039547), "share": [1.0, 0.5]},
        "pauldron": {"share": [0.55], "raised_share": 1.0, "clear_turn": Vector3(0.088, 0.070, -0.161), "clear_move": Vector3(0.026, -0.018, 0.013)},
        "abdomen": {"pivots": [Vector3(0.0, 0.103303, 0.0), Vector3(0.0, 0.212009, 0.003973), Vector3(0.0, 0.320398, 0.007946)], "stages": [[0.5, 0.0], [0.5, 0.0], [0.0, 1.0]]},
    },
    # ブリキ機 R01。肘60px・膝65px間隔の二重関節、腹部は胸と別に二段。
    "TIN": {
        "elbow": {"near": Vector3(0.12438272, 0.00000000, 0.00000000), "far": Vector3.ZERO, "share": HALF},
        "knee": {"near": Vector3.ZERO, "far": Vector3(0.00000000, -0.13474794, 0.00000000), "share": HALF},
        "abdomen": {"pivots": [Vector3(0.00000000, 0.00000000, -0.04560700), Vector3(0.00000000, 0.08706790, -0.04560700), Vector3(0.00000000, 0.16377058, -0.04560700)],
            "stages": [[0.5, 0.2], [0.5, 0.3], [0.0, 0.5]]},
    },
    # 黒鋼機 R02。肩の大装甲は上腕の半分、腰板は腿の前上げの72%と横開きの75%、中央の前垂れは高い方の腿の80%で、上げた分だけ前へ逃がす。
    "KRG": {
        "elbow": {"near": Vector3(0.028, 0.0, 0.0), "far": Vector3(-0.028, 0.0, 0.0), "share": HALF},
        "shoulder_armor": {"share": [0.5], "hang": 72.0, "stray": 0.4},
        "knee": {"near": Vector3(0.0, 0.04, 0.0), "far": Vector3(0.0, -0.04, 0.0), "share": HALF},
        "knee_armor": {"near": Vector3(0.0, 0.04, 0.0), "share": [0.8]},
        "hip_armor": {"near": Vector3(-0.1, 0.13516889, -0.042663), "share": [0.72],
            "aside": 0.75, "flare": 0.14, "front": Vector3(0.0, 0.13016889, -0.117663), "front_share": 0.8, "front_push": 0.055},
        "abdomen": {"pivots": [Vector3(0.0, 0.15016889, -0.002663),
            Vector3(0.0, 0.21516889, -0.002663), Vector3(0.0, 0.28016889, -0.012663)],
            "stages": [[0.3, 0.3], [0.3, 0.3], [0.4, 0.4]]},
    },
    # アストラ機 R01。膝当ては上の軸で膝の半分。腰板は腿の前上げの72%と横開きの全部。前と後ろの腰板は腿に追従。
    # 長い腰板は、盾と重なる間だけ前上げを弱める（shield は板の上の点）。腹部は三段。
    "AST": {
        "elbow": {"near": Vector3(0.027, 0.0, 0.0), "far": Vector3(-0.027, 0.0, 0.0), "share": HALF},
        "shoulder_armor": {"share": [0.5], "hang": 62.0, "stray": 0.4},
        "knee": {"near": Vector3(0.0, 0.0539, 0.0), "far": Vector3(0.0, -0.05635, 0.0), "share": HALF},
        "knee_armor": {"near": Vector3(0.0, 0.0539, 0.0), "share": [0.5]},
        "hip_armor": {"near": Vector3(-0.1225, 0.11865, -0.0637), "share": [0.72], "aside": 1.0, "flare": 0.14,
            "shield": [Vector3(-0.260, -0.885, 0.140), Vector3(-0.255, -0.750, 0.100), Vector3(-0.200, -0.560, 0.010), Vector3(-0.060, -0.450, -0.090)]},
        "front_plate": {"near": Vector3(0.0, 0.09905, -0.1225), "share": [0.75]},
        "rear_plate": {"near": Vector3(-0.1225, 0.11865, -0.0637), "share": [1.0, 0.72], "aside": 1.0, "flare": 0.14},
        "abdomen": {"pivots": [Vector3(0.0, 0.09415, -0.027685),
            Vector3(0.0, 0.1603, -0.027685), Vector3(0.0, 0.2289, -0.027685)],
            "stages": [[0.3, 0.3], [0.3, 0.3], [0.4, 0.4]]},
    },
    # ネオン。膝は腿側の円盤とすね側の円盤が2軸。肩当ては腕を下げた姿勢を基準に、振りの半分を追う。
    "NEON": {
        "elbow": {"near": Vector3(0.03, 0.0, 0.0), "far": Vector3(-0.03, 0.0, 0.0), "share": HALF},
        "shoulder_armor": {"share": [0.5], "hang": 75.0, "stray": 0.5},
        "knee": {"near": Vector3.ZERO, "far": Vector3(0.0, -0.052, 0.0145), "share": HALF},
        "abdomen": {"pivots": [Vector3(0.0, 0.13538, -0.012), Vector3(0.0, 0.19738, -0.012),
            Vector3(0.0, 0.25938, -0.012)],
            "stages": [[0.4, 0.3], [0.4, 0.3], [0.2, 0.4]]},
    },
    # 白刃機。肩の覆いは腕を下げた姿勢を基準に振りの70%、腰の横板は腿の前上げの72%と横開きの75%、前垂れは高い方の腿の80%を追う。
    "IVR": {
        "elbow": {"near": Vector3(0.024, 0.0, 0.0), "far": Vector3(-0.024, 0.0, 0.0), "share": HALF},
        "shoulder_armor": {"share": [0.5], "hang": 72.0, "stray": 0.7},
        "knee": {"near": Vector3(0.0, 0.028, 0.0), "far": Vector3(0.0, -0.028, 0.0), "share": HALF},
        "hip_armor": {"near": Vector3(-0.1, 0.135, -0.0427), "share": [0.72],
            "aside": 0.75, "flare": 0.14, "front": Vector3(0.0, 0.045, -0.15), "front_share": 0.8, "front_push": 0.055},
        "abdomen": {"pivots": [Vector3(0.0, 0.15, -0.0027), Vector3(0.0, 0.215, -0.0027), Vector3(0.0, 0.28, -0.0127)],
            "stages": [[0.3, 0.3], [0.3, 0.3], [0.4, 0.4]]},
    },
    # 丸装甲機。膝と肘は独立した中間リンクを挟む2軸、腹部は2段。丸い肩装甲は腕を下げた姿勢を基準に、振りの60%を追う。
    "MAR": {
        "elbow": {"near": Vector3(0.024, 0.0, 0.0), "far": Vector3(-0.024, 0.0, 0.0), "share": HALF},
        "shoulder_armor": {"share": [0.5], "hang": 72.0, "stray": 0.6},
        "knee": {"near": Vector3(0.0, 0.028, 0.0), "far": Vector3(0.0, -0.028, 0.0), "share": HALF},
        "abdomen": {"pivots": [Vector3(0, 0.1472, -0.019), Vector3(0, 0.2137, -0.016), Vector3(0, 0.2802, -0.0127)],
            "stages": [[0.3, 0.3], [0.3, 0.3], [0.4, 0.4]]},
    },
    # 双剣機。膝と肘は独立した中間リンクを挟む2軸、腹部は2段。肩装甲は腕を下げた姿勢を基準に、振りの60%を追う。
    "TWN": {
        "elbow": {"near": Vector3(0.024, 0.0, 0.0), "far": Vector3(-0.024, 0.0, 0.0), "share": HALF},
        "shoulder_armor": {"share": [0.5], "hang": 72.0, "stray": 0.6},
        "knee": {"near": Vector3(0.0, 0.028, 0.0), "far": Vector3(0.0, -0.028, 0.0), "share": HALF},
        "abdomen": {"pivots": [Vector3(0, 0.1472, -0.019), Vector3(0, 0.2137, -0.016), Vector3(0, 0.2802, -0.0127)],
            "stages": [[0.3, 0.3], [0.3, 0.3], [0.4, 0.4]]},
    },
    "SUI": {
        "elbow": {"near": Vector3(0.024, 0.0, 0.0), "far": Vector3(-0.024, 0.0, 0.0), "share": HALF},
        "shoulder_armor": {"share": [0.5], "hang": 72.0, "stray": 0.6},
        "knee": {"near": Vector3(0.0, 0.028, 0.0), "far": Vector3(0.0, -0.028, 0.0), "share": HALF},
        "hip_armor": {"near": Vector3(-0.125, 0.05, -0.02), "share": [0.5]},
        "abdomen": {"pivots": [Vector3(0.0, 0.1472, -0.019), Vector3(0.0, 0.2137, -0.016), Vector3(0.0, 0.2802, -0.0127)],
            "stages": [[0.3, 0.3], [0.3, 0.3], [0.4, 0.4]]},
    },
    # 砲兎機。肘と膝は二重関節。腹部は二段（支点3つ）。
    "RBA": {
        "elbow": {"near": Vector3(0.02488, 0.0, 0.0), "far": Vector3(-0.02385, 0.0, 0.0), "share": HALF},
        "knee": {"near": Vector3(0.0, 0.09042, -0.0224), "far": Vector3(0.0, -0.08759, 0.0196), "share": HALF},
        "shoulder_armor": {"share": [0.5], "hang": 66.0, "stray": 0.7},
        "hip_armor": {"near": Vector3(-0.1316, 0.084, 0.0112), "share": [0.72], "aside": 0.75, "flare": 0.14},
        "abdomen": {"pivots": [Vector3(0.0, 0.0896, -0.0336), Vector3(0.0, 0.1456, -0.0308), Vector3(0.0, 0.2072, -0.0084)],
            "stages": [[0.3, 0.3], [0.3, 0.3], [0.4, 0.4]]},
    },
    # 駆兎機。肘と膝は二重関節。腹部は二段（支点3つ）。
    "RBC": {
        "elbow": {"near": Vector3(0.03775, 0.0, 0.0), "far": Vector3(-0.03984, 0.0, 0.0), "share": HALF},
        "knee": {"near": Vector3(0.0, 0.04314, 0.0128), "far": Vector3(0.0, -0.04314, -0.0128), "share": HALF},
        "shoulder_armor": {"share": [0.5], "hang": 57.0, "stray": 0.7},
        "abdomen": {"pivots": [Vector3(0.0, 0.0928, -0.0512), Vector3(0.0, 0.144, -0.0576), Vector3(0.0, 0.2048, -0.064)],
            "stages": [[0.3, 0.3], [0.3, 0.3], [0.4, 0.4]]},
    },
    # 拳兎機。肘と膝は二重関節。腹部は二段（支点3つ）。
    "RBD": {
        "elbow": {"near": Vector3(0.03328, 0.0, 0.0), "far": Vector3(-0.04807, 0.0, 0.0), "share": HALF},
        "knee": {"near": Vector3(0.0, 0.05259, 0.0296), "far": Vector3(0.0, -0.05664, -0.0296), "share": HALF},
        "shoulder_armor": {"share": [0.5], "hang": 45.0, "stray": 0.7},
        "abdomen": {"pivots": [Vector3(0.0, 0.0481, -0.0296), Vector3(0.0, 0.1073, -0.0592), Vector3(0.0, 0.1628, -0.074)],
            "stages": [[0.3, 0.3], [0.3, 0.3], [0.4, 0.4]]},
    },
    # 盾兎機。肘と膝は二重関節。腹部は二段（支点3つ）。
    "RBG": {
        "elbow": {"near": Vector3(0.02798, 0.0, 0.0), "far": Vector3(-0.02798, 0.0, 0.0), "share": HALF},
        "knee": {"near": Vector3(0.0, 0.0422, -0.021), "far": Vector3(0.0, -0.04923, 0.014), "share": HALF},
        "shoulder_armor": {"share": [0.5], "hang": 49.0, "stray": 0.7},
        "abdomen": {"pivots": [Vector3(0.0, 0.098, -0.021), Vector3(0.0, 0.21, -0.014), Vector3(0.0, 0.28, 0.0)],
            "stages": [[0.3, 0.3], [0.3, 0.3], [0.4, 0.4]]},
    },
    # 翔兎機。肘と膝は二重関節。腹部は二段（支点3つ）。
    "RBH": {
        "elbow": {"near": Vector3(0.02026, 0.0, 0.0), "far": Vector3(-0.02423, 0.0, 0.0), "share": HALF},
        "knee": {"near": Vector3(0.0, 0.04155, 0.0), "far": Vector3(0.0, -0.04474, 0.0), "share": HALF},
        "shoulder_armor": {"share": [0.5], "hang": 39.0, "stray": 0.7},
        "abdomen": {"pivots": [Vector3(0.0, 0.0928, -0.0192), Vector3(0.0, 0.144, -0.0096), Vector3(0.0, 0.1952, 0.0128)],
            "stages": [[0.3, 0.3], [0.3, 0.3], [0.4, 0.4]]},
    },
    # 廃材機5体。肘と膝は二重関節、腹は骨盤と胸から独立した2段。肩の覆いは腕を下げた姿勢からの振りの一部を追う。
    "GAI": {
        "elbow": {"near": Vector3(0.037983, 0.002836, 0.001232), "far": Vector3(-0.036661, -0.001904, 0.014523), "share": HALF},
        "shoulder_armor": {"share": [0.5], "hang": 72.0, "stray": 0.7},
        "knee": {"near": Vector3(0.0, 0.037512, -0.004878), "far": Vector3(0.0, -0.029584, 0.028689), "share": HALF},
        "abdomen": {"pivots": [Vector3(0.0, 0.05784, 0.005784), Vector3(0.0, 0.11568, 0.005784), Vector3(0.0, 0.17352, 0.005784)],
            "stages": [[0.3, 0.3], [0.3, 0.3], [0.4, 0.4]]},
    },
    "KAM": {
        "elbow": {"near": Vector3(0.024577, 0.006407, 0.014487), "far": Vector3(-0.02236, 0.000642, 0.001077), "share": HALF},
        "shoulder_armor": {"share": [0.5], "hang": 72.0, "stray": 0.7},
        "knee": {"near": Vector3(0.000145, 0.051604, -0.009898), "far": Vector3(0.00251, -0.046372, 0.022459), "share": HALF},
        "abdomen": {"pivots": [Vector3(0.0, 0.01686, 0.01405), Vector3(0.0, 0.0562, 0.02248), Vector3(0.0, 0.09554, 0.03091)],
            "stages": [[0.3, 0.3], [0.3, 0.3], [0.4, 0.4]]},
    },
    "BEN": {
        "elbow": {"near": Vector3(0.030893, -0.000452, 0.026471), "far": Vector3(-0.02598, 0.0001, 0.002333), "share": HALF},
        "shoulder_armor": {"share": [0.5], "hang": 72.0, "stray": 0.7},
        "knee": {"near": Vector3(-0.000146, 0.061426, -0.009999), "far": Vector3(0.000146, -0.059913, 0.00922), "share": HALF},
        "abdomen": {"pivots": [Vector3(0.0, 0.08976, 0.00544), Vector3(0.0, 0.15504, 0.01088), Vector3(0.0, 0.22032, 0.01632)],
            "stages": [[0.3, 0.3], [0.3, 0.3], [0.4, 0.4]]},
    },
    "BAN": {
        "elbow": {"near": Vector3(0.027789, 0.002733, 0.009103), "far": Vector3(-0.026532, 0.001056, -0.00253), "share": HALF},
        "knee": {"near": Vector3(0.00262, 0.11528, -0.2751), "far": Vector3(-0.00524, -0.11528, 0.02096), "share": [1.6, -0.6], "span": Vector2(-0.6, 1.7)},
        "abdomen": {"pivots": [Vector3(0.0, 0.06026, 0.01048), Vector3(0.0, 0.13362, 0.01048), Vector3(0.0, 0.20698, 0.01048)],
            "stages": [[0.3, 0.3], [0.3, 0.3], [0.4, 0.4]]},
    },
    "MAK": {
        "elbow": {"near": Vector3(0.041789, 0.005607, 0.012008), "far": Vector3(-0.041334, 0.011141, 0.005292), "share": HALF},
        "shoulder_armor": {"share": [0.5], "hang": 72.0, "stray": 0.7},
        "knee": {"near": Vector3(0.000513, 0.053873, -0.000138), "far": Vector3(-0.000187, -0.053867, -0.00102), "share": HALF},
        "abdomen": {"pivots": [Vector3(0.0, 0.0626, 0.01565), Vector3(0.0, 0.13772, 0.02504), Vector3(0.0, 0.21284, 0.03443)],
            "stages": [[0.3, 0.3], [0.3, 0.3], [0.4, 0.4]]},
    },
    # 白牙機。肘と膝は二重関節、腹は骨盤と胸から独立した2段。肩の覆いは腕を下げた姿勢からの振りの一部を追う。
    "HKG": {
        "elbow": {"near": Vector3(0.02883, 0.00064, 0.00015), "far": Vector3(-0.02871, 0.00349, 0.00249), "share": HALF},
        "knee": {"near": Vector3(0.00181, 0.03434, 0.01471), "far": Vector3(0.00289, -0.03369, 0.00536), "share": HALF},
        "shoulder_armor": {"share": [0.5], "hang": 72.0, "stray": 0.7},
        "abdomen": {"pivots": [Vector3(0.0, 0.0885, 0.0), Vector3(0.0, 0.1829, 0.0118), Vector3(0.0, 0.2773, 0.0236)],
            "stages": [[0.3, 0.3], [0.3, 0.3], [0.4, 0.4]]},
    },
    # 環翼機。肩の覆いは腕を下げた姿勢を基準に振りの70%を追う。腹部は二段。
    "RNG": {
        "elbow": {"near": Vector3(0.02384, 0.0, 0.0), "far": Vector3(-0.02384, 0.0, 0.0), "share": HALF},
        "shoulder_armor": {"share": [0.5], "hang": 74.97, "stray": 0.7},
        "knee": {"near": Vector3(-0.002377, 0.023714, 0.000565), "far": Vector3(0.002377, -0.023714, -0.000565), "share": HALF},
        "abdomen": {"pivots": [Vector3(0.0, 0.147207, -0.018995), Vector3(0.0, 0.213688, -0.015829), Vector3(0.0, 0.280169, -0.012663)],
            "stages": [[0.3, 0.3], [0.3, 0.3], [0.4, 0.4]]},
    },
    # 単眼機。肩の覆いは腕を下げた姿勢を基準に振りの70%を追う。腹部は二段。
    "MNO": {
        "elbow": {"near": Vector3(0.028608, 0.0, 0.0), "far": Vector3(-0.028608, 0.0, 0.0), "share": HALF},
        "shoulder_armor": {"share": [0.5], "hang": 59.44, "stray": 0.7},
        "knee": {"near": Vector3(-0.002466, 0.02707, -0.190272), "far": Vector3(0.002466, -0.020347, -0.191108), "share": HALF, "reach": 0.75},
        "abdomen": {"pivots": [Vector3(0.0, 0.147207, -0.018995), Vector3(0.0, 0.213688, -0.015829), Vector3(0.0, 0.280169, -0.012663)],
            "stages": [[0.3, 0.3], [0.3, 0.3], [0.4, 0.4]]},
    },
    # 棘冠機。肩の覆いは腕を下げた姿勢を基準に振りの70%を追う。腹部は二段。
    "SPK": {
        "elbow": {"near": Vector3(0.02384, 0.0, 0.0), "far": Vector3(-0.02384, 0.0, 0.0), "share": HALF},
        "shoulder_armor": {"share": [0.5], "hang": 67.26, "stray": 0.7},
        "knee": {"near": Vector3(-0.004184, 0.083822, -0.168485), "far": Vector3(0.004184, -0.083822, 0.168485), "share": HALF, "reach": 1.1},
        "abdomen": {"pivots": [Vector3(0.0, 0.147207, -0.018995), Vector3(0.0, 0.213688, -0.015829), Vector3(0.0, 0.280169, -0.012663)],
            "stages": [[0.3, 0.3], [0.3, 0.3], [0.4, 0.4]]},
    },
    # 尾刃機。肩の覆いは腕を下げた姿勢を基準に振りの70%を追う。腹部は二段。
    "TAL": {
        "elbow": {"near": Vector3(0.02384, 0.0, 0.0), "far": Vector3(-0.02384, 0.0, 0.0), "share": HALF},
        "shoulder_armor": {"share": [0.5], "hang": 69.73, "stray": 0.7},
        "knee": {"near": Vector3(-0.010024, 0.086318, -0.104608), "far": Vector3(0.00491, -0.08534, 0.121335), "share": HALF, "reach": 0.6},
        "abdomen": {"pivots": [Vector3(0.0, 0.147207, -0.018995), Vector3(0.0, 0.213688, -0.015829), Vector3(0.0, 0.280169, -0.012663)],
            "stages": [[0.3, 0.3], [0.3, 0.3], [0.4, 0.4]]},
    },
    # 長刃機。肩の覆いは腕を下げた姿勢を基準に振りの70%を追う。腹部は二段。
    "BLD": {
        "elbow": {"near": Vector3(0.02384, 0.0, 0.0), "far": Vector3(-0.02384, 0.0, 0.0), "share": HALF},
        "shoulder_armor": {"share": [0.5], "hang": 75.28, "stray": 0.7},
        "knee": {"near": Vector3(-0.001866, 0.023749, 0.000917), "far": Vector3(0.001866, -0.023749, -0.000917), "share": HALF},
        "abdomen": {"pivots": [Vector3(0.0, 0.147207, -0.018995), Vector3(0.0, 0.213688, -0.015829), Vector3(0.0, 0.280169, -0.012663)],
            "stages": [[0.3, 0.3], [0.3, 0.3], [0.4, 0.4]]},
    },
    # 車輪機。肩の覆いは腕を下げた姿勢を基準に振りの70%を追う。腹部は二段。
    "WHL": {
        "elbow": {"near": Vector3(0.02384, 0.0, 0.0), "far": Vector3(-0.02384, 0.0, 0.0), "share": HALF},
        "shoulder_armor": {"share": [0.5], "hang": 80.02, "stray": 0.7},
        "knee": {"near": Vector3(-0.002015, 0.023753, 0.000261), "far": Vector3(0.002015, -0.023753, -0.000261), "share": HALF},
        "abdomen": {"pivots": [Vector3(0.0, 0.147207, -0.018995), Vector3(0.0, 0.213688, -0.015829), Vector3(0.0, 0.280169, -0.012663)],
            "stages": [[0.3, 0.3], [0.3, 0.3], [0.4, 0.4]]},
    },
    # ドーム機。肩の覆いは腕を下げた姿勢を基準に振りの60%、腰の横板は腿の前上げの92%と横開きのすべてを追う。前垂れは高い方の腿の60%を追い、腿を高く上げた時だけ前へ逃げる。膝は股と足首を結ぶ直線上の2軸。
    "DME": {
        "elbow": {"near": Vector3(0.027, 0.0, 0.0), "far": Vector3(-0.027, 0.0, 0.0), "share": HALF},
        "shoulder_armor": {"share": [0.5], "hang": 72.0, "stray": 0.6},
        "knee": {"near": Vector3(0.003396, 0.029796, -0.000815), "far": Vector3(-0.003396, -0.029796, 0.000815), "share": HALF},
        "hip_armor": {"near": Vector3(-0.125, 0.105, 0.004), "share": [0.92],
            "aside": 1.0, "flare": 0.2, "front": Vector3(0.0, 0.105, -0.105), "front_share": 0.6, "front_push": 0.0, "front_late": [1.1, 1.7, 0.125]},
        # 左右のすねが触れる姿勢でだけ離す。すねを表す球[ひざから見た中心, 半径]、ひざを外へ向ける角度と足を開く角度の上限、足裏の四隅。
        "shin_gap": {"balls": [[Vector3(-0.0051, -0.045, 0.0012), 0.17], [Vector3(-0.03, -0.2, 0.004), 0.215], [Vector3(-0.05, -0.327, 0.004), 0.252], [Vector3(-0.065, -0.45, 0.004), 0.215]],
            "most": [0.45, 0.35], "sole": [Vector3(-0.07, -0.1256, -0.31), Vector3(0.07, -0.1256, -0.31), Vector3(-0.09, -0.1256, 0.17), Vector3(0.09, -0.1256, 0.17)]},
        "abdomen": {"pivots": [Vector3(0.0, 0.15, -0.0027), Vector3(0.0, 0.215, -0.0027), Vector3(0.0, 0.28, -0.0127)],
            "stages": [[0.3, 0.3], [0.3, 0.3], [0.4, 0.4]]},
    },
    # 双砲機。肩の大きな装甲は腕を下げた姿勢を基準に振りの50%、腰の横板は腿の前上げの72%と横開きの75%、前垂れは高い方の腿の80%、後ろの横板は腿に追従。膝は股と足首を結ぶ直線上の2軸。
    "SOH": {
        "elbow": {"near": Vector3(0.025, 0.0, 0.0), "far": Vector3(-0.025, 0.0, 0.0), "share": HALF},
        "shoulder_armor": {"share": [0.5], "hang": 72.0, "stray": 0.5},
        "knee": {"near": Vector3(0.002509, 0.03186, -0.001618), "far": Vector3(-0.002509, -0.03186, 0.001618), "share": HALF},
        "hip_armor": {"near": Vector3(-0.125, 0.11, -0.03), "share": [0.72],
            "aside": 0.75, "flare": 0.14, "front": Vector3(0.0, 0.115, -0.15), "front_share": 0.8, "front_push": 0.05},
        "rear_plate": {"near": Vector3(-0.125, 0.11, -0.03), "share": [1.0, 0.6], "aside": 0.75, "flare": 0.14},
        "abdomen": {"pivots": [Vector3(0.0, 0.15, -0.0027), Vector3(0.0, 0.215, -0.0027), Vector3(0.0, 0.28, -0.0127)],
            "stages": [[0.3, 0.3], [0.3, 0.3], [0.4, 0.4]]},
    },
    # サクラバニー。肘と膝は二重関節。腹部は二段（支点3つ）。
    "RAI": {
        "elbow": {"near": Vector3(0.01778, 0.0, 0.0), "far": Vector3(-0.017758, -0.000329, 0.001206), "share": HALF},
        "knee": {"near": Vector3(0.0, 0.0254, 0.0), "far": Vector3(0.0, -0.025393, -0.000853), "share": HALF},
        "shoulder_armor": {"share": [0.5], "hang": 63.4, "stray": 0.7},
        "abdomen": {"pivots": [Vector3(0.0, 0.04064, -0.0254), Vector3(0.0, 0.11176, -0.04064), Vector3(0.0, 0.18288, -0.05588)],
            "stages": [[0.3, 0.3], [0.3, 0.3], [0.4, 0.4]]},
    },
    # タルトバニー。肘と膝は二重関節。腹部は二段（支点3つ）。
    "TAR": {
        "elbow": {"near": Vector3(0.0162, 0.0, 0.0), "far": Vector3(-0.015648, 0.001992, 0.005611), "share": HALF},
        "knee": {"near": Vector3(0.0, 0.0243, 0.0), "far": Vector3(0.0, -0.024291, 0.000913), "share": HALF},
        "shoulder_armor": {"share": [0.5], "hang": 54.6, "stray": 0.7},
        "abdomen": {"pivots": [Vector3(0.0, 0.0648, -0.0216), Vector3(0.0, 0.135, -0.027), Vector3(0.0, 0.2052, -0.0324)],
            "stages": [[0.3, 0.3], [0.3, 0.3], [0.4, 0.4]]},
    },
    # フジバニー。肘と膝は二重関節。腹部は二段（支点3つ）。
    "FUJ": {
        "elbow": {"near": Vector3(0.0156, 0.0, 0.0), "far": Vector3(-0.015569, -0.000002, 0.001392), "share": HALF},
        "knee": {"near": Vector3(0.0, 0.0234, 0.0), "far": Vector3(0.0, -0.023399, 0.000315), "share": HALF},
        "shoulder_armor": {"share": [0.5], "hang": 59.0, "stray": 0.7},
        "abdomen": {"pivots": [Vector3(0.0, 0.0572, -0.0104), Vector3(0.0, 0.1248, -0.0078), Vector3(0.0, 0.1924, -0.0052)],
            "stages": [[0.3, 0.3], [0.3, 0.3], [0.4, 0.4]]},
    },
    # ラピス。肘と膝は二重関節。膝の結晶と腰の横の装甲、肩の覆いは追従する。腹部は二段（支点3つ）。
    "LPS": {
        "elbow": {"near": Vector3(0.02247, -0.00005, -0.00031), "far": Vector3(-0.02245, -0.00165, -0.00007), "share": HALF},
        "knee": {"near": Vector3(-0.00529, 0.0319, 0.02235), "far": Vector3(0.00203, -0.03147, 0.02304), "share": HALF},
        "knee_armor": {"near": Vector3(-0.00529, 0.0319, 0.02235), "share": [0.75], "tuck": Vector3(0.0, 0.0, 0.035)},
        "shoulder_armor": {"share": [0.5], "hang": 72.0, "stray": 0.5},
        "hip_armor": {"near": Vector3(-0.1914, 0.145, 0.0116), "share": [0.72], "aside": 0.75, "flare": 0.14},
        "abdomen": {"pivots": [Vector3(0.0, 0.0638, 0.0116), Vector3(0.0, 0.1392, 0.0174), Vector3(0.0, 0.2146, 0.0232)],
            "stages": [[0.3, 0.3], [0.3, 0.3], [0.4, 0.4]]},
    },
    "LNX": {
        "elbow": {"near": Vector3(0.015, 0.0, 0.0), "far": Vector3(-0.015, 0.0, 0.0), "share": HALF},
        "knee": {"near": Vector3(0.0, 0.022, 0.0), "far": Vector3(0.0, -0.022, 0.0), "share": HALF},
        "shoulder_armor": {"share": [0.5], "hang": 72.0, "stray": 0.6},
        "hip_armor": {"near": Vector3(-0.16827, 0.05751, 0.01065), "share": [0.72], "aside": 0.75, "flare": 0.14},
        "abdomen": {"pivots": [Vector3(0.00000, 0.07029, 0.00000), Vector3(0.00000, 0.16614, 0.00426), Vector3(0.00000, 0.21726, 0.01917)],
            "stages": [[0.3, 0.3], [0.3, 0.3], [0.4, 0.4]]},
    },
    # 百舌機。肘と膝は二重関節。膝の当て板と肩の球は追従する。腹部は二段（支点3つ）。
    "CRW": {
        "elbow": {"near": Vector3(0.0005, 0.0, 0.0), "far": Vector3(-0.0005, 0.0, 0.0), "share": HALF},
        "knee": {"near": Vector3(0.0, 0.0005, 0.0), "far": Vector3(0.0, -0.0005, 0.0), "share": HALF},
        "knee_armor": {"near": Vector3(0.0, 0.0005, 0.0), "share": [0.5], "tuck": Vector3(0.0, 0.0, 0.0)},
        "shoulder_armor": {"share": [0.5], "follow": 0.9, "clear": {"out": 0.05, "along": 0.03, "roll": 20.0}},
        "hip_armor": {"near": Vector3(-0.13000, 0.13000, -0.02000), "front": Vector3(0.00000, 0.13000, -0.12000), "share": [0.72], "aside": 0.75, "flare": 0.10},
        "abdomen": {"pivots": [Vector3(0.00000, 0.15000, -0.01500), Vector3(0.00000, 0.23000, -0.01500), Vector3(0.00000, 0.30500, -0.01000)],
            "stages": [[0.3, 0.3], [0.3, 0.3], [0.4, 0.4]]},
    },
    "SHR": {
        "elbow": {"near": Vector3(0.02592, 0.0, 0.0), "far": Vector3(-0.02592, 0.0, 0.0), "share": HALF},
        "knee": {"near": Vector3(0.0, 0.04105, -0.00216), "far": Vector3(0.0, -0.04105, 0.00216), "share": HALF},
        "knee_armor": {"near": Vector3(0.0, 0.04105, -0.00216), "share": [0.5], "tuck": Vector3(0.0, 0.0, 0.0)},
        "shoulder_armor": {"share": [0.5], "hang": 72.0, "stray": 0.5},
        "abdomen": {"pivots": [Vector3(0.0, 0.15, -0.01512), Vector3(0.0, 0.22776, -0.01512), Vector3(0.0, 0.30552, -0.01512)],
            "stages": [[0.3, 0.3], [0.3, 0.3], [0.4, 0.4]]},
    },
    "FLR": {
        "elbow": {"near": Vector3(0.022, 0.0, 0.0), "far": Vector3(-0.022, 0.0, 0.0), "share": HALF},
        "knee": {"near": Vector3(0.0, 0.03, 0.0), "far": Vector3(0.0, -0.03, 0.0), "share": HALF},
        "knee_armor": {"near": Vector3(0.0, 0.03, 0.0), "share": [0.5], "tuck": Vector3(0.0, 0.0, 0.0)},
        "shoulder_armor": {"share": [0.5], "hang": 72.0, "stray": 0.5},
        "hip_armor": {"near": Vector3(-0.1368, 0.054, -0.0144), "share": [1.2], "aside": 0.8, "flare": 0.25},
        "front_plate": {"near": Vector3(0.0, 0.0, -0.1), "share": [0.0]},
        "rear_plate": {"near": Vector3(-0.144, 0.0612, 0.0432), "share": [1.0, 0.0], "aside": 0.9, "flare": 0.22},
        "abdomen": {"pivots": [Vector3(0.0, 0.09, 0.0), Vector3(0.0, 0.1584, -0.0216), Vector3(0.0, 0.2124, -0.0108)],
            "stages": [[0.3, 0.3], [0.3, 0.3], [0.4, 0.4]]},
    },
    # バックパック機 R01。膝は股と足首を結ぶ直線上の2軸。円盤は中間リンクで半分だけ回る。
    "PAK": {
        "elbow": {"near": Vector3(0.020, 0.0, 0.0), "far": Vector3(-0.020, 0.0, 0.0), "share": HALF},
        "knee": {"near": Vector3(0.0, -0.065520, -0.008900),
            "far": Vector3(0.0, -0.131520, -0.003360), "share": HALF},
        "abdomen": {"pivots": [Vector3(0.0, 0.14720738, -0.0189945),
            Vector3(0.0, 0.2105, -0.016), Vector3(0.0, 0.264, -0.0127)],
            "stages": [[0.5, 0.2], [0.5, 0.3], [0.0, 0.5]]},
        "shoulder_armor": {"share": [1.0]}, # 上腕の形から分けた肩アーマー(sera_shoulder_cut.gd)
    },
}
static var PROFILES: Dictionary = OWN_PROFILES.merged(Letters.SPLIT)
## A03(F1)は専用の実関節を持つ。可動限界 80°+64° に比例して配分する。
const F1_ELBOW: Array[float] = [80.0 / 144.0, 64.0 / 144.0]
## 腹部の段ごとの [Torso回転の比率, Chest回転の比率]。列の合計は1。
## 登録のない胴は Torso と Chest の2段で、モーションの値をそのまま使う。
const ABDOMEN_SINGLE := [[1.0, 1.0]]
const ABDOMEN_R24 := [[0.6, 0.0], [0.4, 0.0], [0.0, 1.0]]

const LIMBS := {
    "elbow": {"slot": "arms", "link": "Elbow_", "root": "UpperArm_", "bone": "Forearm_", "end": "Hand_"},
    "knee": {"slot": "legs", "link": "Knee_", "root": "Thigh_", "bone": "LowerLeg_", "end": "Foot_"},
}
## 追従装甲。骨は動かさず、総角度の一定割合だけ装甲を回す。
const FOLLOWERS := {
    "elbow_armor": {"slot": "arms", "link": "ElbowArmor_", "root": "UpperArm_", "bone": "Forearm_", "end": "Hand_"},
    "knee_armor": {"slot": "legs", "link": "KneeArmor_", "root": "Thigh_", "bone": "LowerLeg_", "end": "Foot_"},
}
## 腰板。Waistに付き、腿を前へ上げた角度の一定割合だけ開く。後ろへ引く動きでは動かない。
const HIP_ARMOR_LINK := "HipArmor_"
const HIP_ARMOR_LIMIT := 1.9
const SHOULDER_ARMOR_LINK := "ShoulderArmor_"
## 肩当ての「follow」と「clear」の計算に使う値。頭は角を除いた丸い箱として扱う（頭の骨から見た中心と半分の大きさ、m）。
const ARM_HANGS := Vector3(0.34, -0.94, 0.0) # 胸から見た、力を抜いて下げた右の上腕の向き
const ARM_FORWARD := deg_to_rad(45.0) # ここを経由して回す。向きが決まらない点が、腕のほとんど来ない後ろ上になる
const PAD_TWIST_SHARE := 0.5 # 上腕を軸にした回り。1コマで、上腕が動いた角度のこの割合と、次の速さの分までに抑える
const PAD_TWIST_SPEED := deg_to_rad(180.0)
const PAD_CLEAR_IN := 1.8 # 頭をよける寄せ方が増える速さと、戻る速さ（m/秒）。頭が急に向きを変えても、肩当てが1コマで動かない
const PAD_CLEAR_OUT := 0.6
const CLEAR_STEPS := 3 # 増やすと頭の横を通る時の逃げが急になる
const CLEAR_ROLL_PER_M := 300.0 # 寄せる幅が足りない分 1m あたりの倒す角度(度)
const PAD_HEAD := Vector3(0.0, 0.1561, 0.0043)
const PAD_HEAD_SIZE := Vector3(0.2046, 0.1387, 0.2081)
const PAD_POINTS: Array[Vector3] = [ # 右の肩当ての内側と上の縁（肩の軸から見た位置）
    Vector3(-0.092, 0.08, -0.12), Vector3(-0.09, 0.13, -0.12), Vector3(-0.085, 0.02, -0.12), Vector3(-0.078, -0.03, -0.12), Vector3(-0.07, 0.16, -0.12), Vector3(0, 0.172, -0.12), Vector3(0.07, 0.178, -0.12),
    Vector3(-0.092, 0.08, 0), Vector3(-0.09, 0.13, 0), Vector3(-0.085, 0.02, 0), Vector3(-0.078, -0.03, 0), Vector3(-0.07, 0.16, 0), Vector3(0, 0.172, 0), Vector3(0.07, 0.178, 0),
    Vector3(-0.092, 0.08, 0.12), Vector3(-0.09, 0.13, 0.12), Vector3(-0.085, 0.02, 0.12), Vector3(-0.078, -0.03, 0.12), Vector3(-0.07, 0.16, 0.12), Vector3(0, 0.172, 0.12), Vector3(0.07, 0.178, 0.12),
]
const REACH_LIMIT := 0.35
const SWING_DAMPING := 0.03
const SWING_ROOM := 1.5

var rig: Node3D
var equipment: RefCounted
## true の間は apply() を保留する（1フレームの姿勢計算の途中）。
var hold := false
var _nodes: Dictionary = {}
var _links: Dictionary = {}
var _source: Dictionary = {}
var _applied: Dictionary = {}


# ---- 総角度の配分 -------------------------------------------------------

## 総回転を、曲げ（手足の長軸に直交）と長軸ひねりに分ける。[曲げ, ひねり]
static func split_twist(total: Quaternion, axis: Vector3) -> Array[Quaternion]:
    var along := axis * Vector3(total.x, total.y, total.z).dot(axis)
    if along.length_squared() + total.w * total.w < 1e-12:
        return [total, Quaternion.IDENTITY]
    var twist := Quaternion(along.x, along.y, along.z, total.w).normalized()
    var bend := (total * twist.inverse()).normalized()
    return [bend if bend.w >= 0.0 else -bend, twist]


## 総回転 total を near / far の2軸へ配分する。
## 戻り値は親(上腕・腿)座標の [中間リンクの変換, 先の部品の骨の変換]。
static func distribute(bind: Vector3, near: Vector3, far: Vector3, share: float,
        bend: Quaternion, twist: Quaternion) -> Array[Transform3D]:
    var first := Basis(Quaternion.IDENTITY.slerp(bend, share))
    var total := Basis((bend * twist).normalized())
    var pivot := bind + near
    return [Transform3D(first, pivot - first * near),
        Transform3D(total, pivot + first * (far - near) - total * far)]


## 腹部の段ごとの累積回転。最後の段は必ず Torso×Chest に一致する。
static func abdomen_rotations(stages: Array, torso: Quaternion, chest: Quaternion) -> Array[Quaternion]:
    var result: Array[Quaternion] = []
    var lower := 0.0
    var upper := 0.0
    for stage: Array in stages:
        lower += stage[0]
        upper += stage[1]
        result.append((Quaternion.IDENTITY.slerp(torso, minf(lower, 1.0))
            * Quaternion.IDENTITY.slerp(chest, minf(upper, 1.0))).normalized())
    return result


## オイラー角で動く専用胴(T03)用。各段の角度を返す。合計は torso + chest。
static func abdomen_angles(stages: Array, torso: Vector3, chest: Vector3) -> Array[Vector3]:
    var result: Array[Vector3] = []
    for stage: Array in stages:
        result.append(torso * float(stage[0]) + chest * float(stage[1]))
    return result


## 長軸ひねりを足さずに、`local`の点が親座標の`goal`へ近づくよう`from`を少しだけ振る。
## 姿勢のブレンド中に元の腿へ残っている数度のひねりは、そのままの値で引き継ぐ。
## 膝を深く曲げた姿勢では、足先の位置からひねり0の腿を直接求めると解が裏返る。元の
## 姿勢から減衰つきで寄せ、届かない残りは足先に残す（関節制約を優先）。
static func swing_to(from: Quaternion, local: Vector3, goal: Vector3, axis: Vector3) -> Quaternion:
    var reach := local.length()
    if reach < 0.0001:
        return from
    var point := local / reach
    var target := goal / reach
    var start := (from * axis).normalized()
    var aim := start
    var turn := from
    var twist := split_twist(from, axis)[1]
    # 必要な補正角のSWING_ROOM倍までしか元の腿から離れない。
    var room := (from * point).angle_to(target) * SWING_ROOM
    for step in 6:
        var miss := target - turn * point
        if miss.length_squared() < 1e-12:
            break
        var side := aim.cross(Vector3.RIGHT if absf(aim.x) < 0.8 else Vector3.UP).normalized()
        var lift := aim.cross(side)
        var a := (Quaternion(axis, (aim + side * 0.001).normalized()) * twist * point - turn * point) * 1000.0
        var b := (Quaternion(axis, (aim + lift * 0.001).normalized()) * twist * point - turn * point) * 1000.0
        var aa := a.length_squared() + SWING_DAMPING
        var bb := b.length_squared() + SWING_DAMPING
        var ab := a.dot(b)
        var det := aa * bb - ab * ab
        var ma := a.dot(miss)
        var mb := b.dot(miss)
        var move := side * ((ma * bb - mb * ab) / det) + lift * ((mb * aa - ma * ab) / det)
        aim = (aim + move.limit_length(0.2)).normalized()
        var strayed := start.angle_to(aim)
        if strayed > room:
            aim = start.slerp(aim, room / strayed)
        if aim.dot(axis) < -0.9999:
            break
        var tried := (Quaternion(axis, aim) * twist).normalized()
        if (target - tried * point).length_squared() >= miss.length_squared():
            break
        turn = tried
    return turn if turn.dot(from) >= 0.0 else -turn


# ---- 装備の組み込み -----------------------------------------------------

## 結合済みメッシュから中間リンクを切り出し、独立した部品として返す。
static func divide(set_id: String, parts: Array) -> Array:
    if not PROFILES.has(set_id) or not Links.VERTICES.has(set_id):
        return parts
    var table: Dictionary = Links.VERTICES[set_id]
    var result: Array = []
    for part: Dictionary in parts:
        var label := String(part["label"])
        var pair: Array = _cut(part["geometry"], table[label]) if table.has(label) else []
        if pair.is_empty():
            if table.has(label):
                push_warning("SERA split joint: %s changed, kept as a single joint" % label)
            result.append(part)
            continue
        var joint := String(part["joint"])
        var link := part.duplicate()
        link["geometry"] = pair[0]
        link["joint"] = ("Elbow_" if joint.begins_with("Forearm_") else "Knee_") + joint.right(1)
        result.append(link)
        if pair[1] != null:
            part = part.duplicate()
            part["geometry"] = pair[1]
            result.append(part)
    return result


static func _cut(mesh: Mesh, spec: Array) -> Array:
    var arrays := mesh.surface_get_arrays(0)
    var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
    var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
    if index.size() != int(spec[2]) * 3:
        return []
    var bytes := Marshalls.base64_to_raw(spec[0])
    var known: Dictionary = {}
    for i in range(0, bytes.size(), 6):
        var p := Vector3i(bytes.decode_s16(i), bytes.decode_s16(i + 2), bytes.decode_s16(i + 4))
        # 取り込み時の座標の丸めを0.1mmまで許す。
        for x in range(-1, 2):
            for y in range(-1, 2):
                for z in range(-1, 2):
                    known[p + Vector3i(x, y, z)] = true
    var link := PackedInt32Array()
    var rest := PackedInt32Array()
    for i in range(0, index.size(), 3):
        var hits := 0
        for k in 3:
            if known.has(Vector3i((points[index[i + k]] * 10000.0).round())):
                hits += 1
        if hits == 3:
            link.append_array(index.slice(i, i + 3))
        else:
            rest.append_array(index.slice(i, i + 3))
    if link.size() != int(spec[1]) * 3:
        return []
    return [_subset(arrays, link), _subset(arrays, rest) if not rest.is_empty() else null]


static func _subset(arrays: Array, index: PackedInt32Array) -> ArrayMesh:
    var used: Dictionary = {}
    var order := PackedInt32Array()
    var moved := PackedInt32Array()
    for i in index:
        if not used.has(i):
            used[i] = order.size()
            order.append(i)
        moved.append(used[i])
    var count := (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
    var cut: Array = []
    cut.resize(Mesh.ARRAY_MAX)
    for kind in Mesh.ARRAY_INDEX:
        if arrays[kind] == null or arrays[kind].is_empty():
            continue
        var width: int = arrays[kind].size() / count
        var values: Variant = arrays[kind].slice(0, 0)
        for i in order:
            values.append_array(arrays[kind].slice(i * width, (i + 1) * width))
        cut[kind] = values
    cut[Mesh.ARRAY_INDEX] = moved
    var mesh := ArrayMesh.new()
    mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, cut)
    return mesh


## 機体の中間リンク用の軸を、上腕・腿の下に用意する。
static func with_links(set_id: String, bones: Dictionary) -> Dictionary:
    if not PROFILES.has(set_id):
        return bones
    var result := bones.duplicate()
    var profile: Dictionary = PROFILES[set_id]
    for k in range(1, (profile.get("abdomen", {}).get("pivots", []) as Array).size()):
        var stage := Node3D.new()
        stage.name = "SPLIT_%s_Abdomen_%d" % [set_id, k]
        stage.position = profile["abdomen"]["pivots"][k - 1]
        (bones["Waist"] as Node3D).add_child(stage)
        result["Abdomen_%d" % k] = stage
    if profile.has("hip_armor"):
        for side in ["L", "R"]:
            var plate := Node3D.new()
            plate.name = "SPLIT_%s_%s%s" % [set_id, HIP_ARMOR_LINK, side]
            plate.position = profile["hip_armor"]["near"] * Vector3(1.0 if side == "L" else -1.0, 1.0, 1.0)
            (bones["Waist"] as Node3D).add_child(plate)
            result[HIP_ARMOR_LINK + side] = plate
        if (profile["hip_armor"] as Dictionary).has("front"):
            var apron := Node3D.new()
            apron.name = "SPLIT_%s_%sF" % [set_id, HIP_ARMOR_LINK]
            apron.position = profile["hip_armor"]["front"]
            (bones["Waist"] as Node3D).add_child(apron)
            result[HIP_ARMOR_LINK + "F"] = apron
    if profile.has("shoulder_armor"):
        for side in ["L", "R"]:
            var cover := Node3D.new()
            cover.name = "SPLIT_%s_%s%s" % [set_id, SHOULDER_ARMOR_LINK, side]
            cover.position = (bones["UpperArm_" + side] as Node3D).position
            (bones["Shoulder_" + side] as Node3D).add_child(cover)
            result[SHOULDER_ARMOR_LINK + side] = cover
    if profile.has("toe"):
        for side in ["L", "R"]:
            var toe := Node3D.new()
            toe.name = "SPLIT_%s_%s%s" % [set_id, TOE_LINK, side]
            toe.position = profile["toe"]["pivot"]
            (bones["Foot_" + side] as Node3D).add_child(toe)
            result[TOE_LINK + side] = toe
    for extra: Array in [["front_plate", "FrontSkirt", ""], ["rear_plate", "RearSkirt_", "LR"], ["pauldron", "Pauldron_", "LR"]]:
        if not profile.has(extra[0]):
            continue
        for side: String in (["L", "R"] if extra[2] == "LR" else [""]):
            var carrier: Node3D = bones["Waist"] if extra[0] != "pauldron" else bones["Shoulder_" + side]
            var plate := Node3D.new()
            plate.name = "SPLIT_%s_%s%s" % [set_id, extra[1], side]
            plate.position = (profile[extra[0]]["near"] * Vector3(-1.0 if side == "R" else 1.0, 1.0, 1.0)
                if profile[extra[0]].has("near") else (bones["UpperArm_" + side] as Node3D).position)
            carrier.add_child(plate)
            result[extra[1] + side] = plate
    for kind: String in _limbs(profile):
        var limb: Dictionary = _limbs(profile)[kind]
        for side in ["L", "R"]:
            var root: Node3D = bones.get(limb["root"] + side)
            var bone: Node3D = bones.get(limb["bone"] + side)
            if root == null or bone == null:
                continue
            var name := "SPLIT_%s_%s%s" % [set_id, limb["link"], side]
            var link := root.get_node_or_null(NodePath(name)) as Node3D
            if link == null:
                link = Node3D.new()
                link.name = name
                link.position = bone.position
                root.add_child(link)
            result[limb["link"] + side] = link
    return result


static func _limbs(profile: Dictionary) -> Dictionary:
    var result: Dictionary = {}
    for table: Dictionary in [LIMBS, FOLLOWERS]:
        for kind: String in table:
            if profile.has(kind):
                result[kind] = table[kind]
    return result


func setup(target: Node3D, handler: RefCounted) -> void:
    rig = target
    equipment = handler
    for bone: Node3D in (rig.get("bones") as Dictionary).values():
        _nodes[String(bone.name)] = bone
    for set_id: String in PROFILES:
        var limbs := _limbs(PROFILES[set_id])
        for kind: String in limbs:
            for side in ["L", "R"]:
                var root: Node3D = _nodes.get(limbs[kind]["root"] + side)
                if root == null:
                    continue
                var link := root.get_node_or_null("SPLIT_%s_%s%s" % [set_id, limbs[kind]["link"], side])
                # 中間リンクの形がない側（D02の左腕など）は配分しない。
                if link != null and link.get_child_count() > 0:
                    _links[set_id + kind + side] = link


# ---- 毎フレームの適用 ---------------------------------------------------

## 配分のあとに外から新しい姿勢が書かれた成分（ネクサスの立ち姿など）は、
## それが正しい姿勢なので残す。残りの成分だけを配分前へ戻す。
func restore() -> void:
    for node: Node3D in _source:
        if not is_instance_valid(node):
            continue
        var from: Transform3D = _source[node]
        var done: Transform3D = _applied.get(node, node.transform)
        var turned := not node.basis.is_equal_approx(done.basis)
        var moved := not node.position.is_equal_approx(done.origin)
        node.transform = Transform3D(node.basis if turned else from.basis,
            node.position if moved else from.origin)
    _source.clear()
    _applied.clear()


## 遷移の開始姿勢などが、配分前の元の姿勢を読むための窓口。
func source(node: Node3D) -> Transform3D:
    return _source.get(node, node.transform)


## 映画の画。本編と同じ2軸で曲げ、戸・鉄骨・箱に触れた手の位置だけは動かさない。
var on_film := false
## 1で手の位置を保つ。戦闘へ渡る直前だけ0へ下げ、本編のひじの置き方に合わせる。
var film_reach := 1.0
## 映像だけの調整。0にした場面では、肩当てが上腕を追わず、肩の骨に付いたままになる。戦闘では使わない。
var film_shoulder := 1.0
func present_film() -> void:
    # 上映中は hold のまま。途中で装備側が apply() を呼んでも、計算中の骨を触らせない。
    on_film = true
    _film_rest = AFTER_FILM
    _pad_now.clear()
    hold = false
    apply()
    hold = true
    on_film = false


## 配分後のすねの置き場所。すねに付く小道具（補修板、傷口、工具の当て先）が読む。
## 姿勢の計算はまだ続くので、骨は配分前へ戻しておく。
func film_shin(side: String) -> Transform3D:
    present_film()
    var frame := (_nodes["LowerLeg_" + side] as Node3D).global_transform
    restore()
    return frame


## 配分と腰の高さまで済んだ姿勢で look を1回だけ呼び、骨と控えを元へ戻す。廃材機の刃と床の計算が読む。
func probe(look: Callable) -> Variant:
    var kept := [_hip_ready, _hip_seen, _hip_world, _last_lift, hold]
    hold = false
    apply()
    var seen: Variant = look.call()
    restore()
    _hip_ready = kept[0]
    _hip_seen = kept[1]
    _hip_world = kept[2]
    _last_lift = kept[3]
    hold = kept[4]
    return seen


const ArmLimits = preload("res://scripts/sera_arm_limits.gd")
var arm_limits: RefCounted = ArmLimits.new()
const ArmReach = preload("res://scripts/sera_arm_reach.gd")
var arm_reach: RefCounted = ArmReach.new()
func _limit_arms() -> void:
    var weapon := String(equipment.call("current_for", "weapon_r"))
    arm_reach.apply(String(rig.get("current_clip")), float(rig.get("clip_time")), _nodes, _source, weapon, String(equipment.call("current_for", "arms")))
    var held: Array = []
    if HandRules.swings_greatsword(weapon):
        var heavy := rig.get("greatsword") as RefCounted
        if heavy != null and is_instance_valid(heavy.get("sword")):
            held.append(heavy.get("sword"))
    arm_limits.apply(rig, _nodes, _source, weapon, String(equipment.call("current_for", "arms")), held)

const ShoulderSlide = preload("res://scripts/sera_shoulder_slide.gd")
const ShoulderLink = preload("res://scripts/sera_shoulder_link.gd")
var shoulder_slide: RefCounted = ShoulderSlide.new()
var shoulder_link: RefCounted = ShoulderLink.new()
var _new_shoulders := false
## 握り直しと、肩の引き出し。映像は場面ごとに決めた形のまま。
func _slide_shoulders() -> void:
    var arms := String(equipment.call("current_for", "arms"))
    _new_shoulders = not on_film and ShoulderSlide.moves(arms)
    if not _new_shoulders:
        return
    var weapon := String(equipment.call("current_for", "weapon_r"))
    var held: Array = []
    if HandRules.swings_greatsword(weapon):
        var heavy := rig.get("greatsword") as RefCounted
        if heavy != null and is_instance_valid(heavy.get("sword")):
            held.append(heavy.get("sword"))
    shoulder_slide.striking = bool(rig.get("combat_playback")) and not String(rig.get("current_clip")).contains("Return")
    shoulder_slide.dodging = bool(rig.get("step_playback"))
    shoulder_slide.apply(_nodes, _source, arms, String(equipment.call("current_for", "torso")), held, float(equipment.call("_cover_share_now")),
        HandRules.combo_for(weapon) in ArmLimits.REACH, arm_reach.stretch("R") if weapon in HandRules.HAMMERS else 0.0)

## 映像の体がそのまま戦闘へ移る時は、肩アーマーを映像の終わりの向きから、この秒数で新しい向きへ移す。
const AFTER_FILM := 0.6
var _film_rest := 0.0
var _film_frame := -1
func _film_gone() -> float:
    var now := Engine.get_process_frames()
    if now != _film_frame:
        _film_frame = now
        _film_rest = maxf(_film_rest - rig.get_process_delta_time(), 0.0)
    return 1.0 - smoothstep(0.0, AFTER_FILM, _film_rest)

func _hinge(side: String, pad: Node3D, arms: String, gone: float) -> void:
    if pad == null:
        return
    var was := pad.transform
    shoulder_slide.hinge_pad(_nodes, side, pad, arms)
    if gone < 1.0:
        pad.transform = was.interpolate_with(pad.transform, gone)

## 肩アーマーを、胴体の左右の軸だけで回す。
func _hinge_shoulders() -> void:
    var arms := String(equipment.call("current_for", "arms"))
    if _new_shoulders:
        var gone := _film_gone()
        for side in ["L", "R"]:
            var shoulder := _nodes["Shoulder_" + side] as Node3D
            if arms in ShoulderSlide.WHOLE:
                for piece in shoulder.get_children():
                    if piece is MeshInstance3D and piece.visible and str(piece.get_meta("sera_equipment_slot", "")) == "arms":
                        _hinge(side, piece, arms, gone)
                continue
            for kind in ["Pauldron_", SHOULDER_ARMOR_LINK]:
                _hinge(side, shoulder.get_node_or_null("SPLIT_%s_%s%s" % [arms, kind, side]) as Node3D, arms, gone)
    shoulder_link.present(_nodes, String(equipment.call("current_for", "torso")), arms if _new_shoulders and ShoulderSlide.full(arms) else "", shoulder_slide.out)

func apply() -> void:
    if hold or not is_instance_valid(rig):
        return
    restore()
    var raise := _hip_ready
    _hip_ready = false
    var torso := String(equipment.call("current_for", "torso"))
    if PROFILES.has(torso) and PROFILES[torso].has("abdomen"):
        _bend_abdomen(torso, PROFILES[torso]["abdomen"])
    var lower := String(equipment.call("current_for", "legs"))
    if raise:
        _raise_hips()
    if PROFILES.has(lower) and PROFILES[lower].has("stance"):
        _rise(float(PROFILES[lower]["stance"]["rise"]))
    _limit_arms()
    _slide_shoulders()
    for kind: String in LIMBS:
        var limb: Dictionary = LIMBS[kind]
        var set_id := String(equipment.call("current_for", limb["slot"]))
        if not PROFILES.has(set_id) or not PROFILES[set_id].has(kind):
            continue
        var keep_end: bool = kind == "knee" or on_film or (HandRules.holds_shaft(String(equipment.call("current_for", "weapon_r"))) and not rig.katana_noto.leads())
        for side in ["L", "R"]:
            var link: Node3D = _links.get(set_id + kind + side)
            if link != null:
                _bend(link, limb, side, PROFILES[set_id][kind], keep_end)
    rig.call("settle_katana_grasp")
    var legs := String(equipment.call("current_for", "legs"))
    if PROFILES.has(legs) and PROFILES[legs].has("shin_gap"):
        _part_shins(PROFILES[legs]["shin_gap"])
    _swing_high_skirts(legs)
    if PROFILES.has(legs) and PROFILES[legs].has("hip_armor"):
        _lift_hip_armor(legs, PROFILES[legs]["hip_armor"])
    var arms := String(equipment.call("current_for", "arms"))
    if PROFILES.has(arms) and PROFILES[arms].has("shoulder_armor"):
        _turn_shoulder_armor(arms, PROFILES[arms]["shoulder_armor"])
    if PROFILES.has(legs) and PROFILES[legs].has("front_plate"):
        _follow_thighs(legs, PROFILES[legs])
    if PROFILES.has(arms) and PROFILES[arms].has("pauldron"):
        _follow_upper_arms(arms, PROFILES[arms]["pauldron"])
    _hinge_shoulders()
    for kind: String in FOLLOWERS:
        var limb: Dictionary = FOLLOWERS[kind]
        var set_id := String(equipment.call("current_for", limb["slot"]))
        if not PROFILES.has(set_id) or not PROFILES[set_id].has(kind):
            continue
        for side in ["L", "R"]:
            var link: Node3D = _links.get(set_id + kind + side)
            if link != null:
                _follow(link, limb, side, PROFILES[set_id][kind])
    for node: Node3D in _source:
        _applied[node] = node.transform
    settle_toes()


## つま先。足の向きと床までの距離だけから決まり、前の姿勢を覚えない。
## 踵が上がると、つま先は床に平らに残って曲がる。足が床から離れると、先の高さは
## 付け根の高さの TOE_LIFT 倍以上を保ち、空中では down まで下がる。
## planted は、足が床に着いたと仮定した形。機体の高さを足裏から決めるときに使う。
## 展示（grounding_enabled が偽）は台の高さも倍率も違うので、常に着いた形にする。
const TOE_LINK := "Toe_"
const TOE_LIFT := 0.5
func settle_toes(planted := false) -> void:
    if not is_instance_valid(rig) or equipment == null:
        return
    var set_id := String(equipment.call("current_for", "legs"))
    if not PROFILES.has(set_id) or not PROFILES[set_id].has("toe"):
        return
    var spec: Dictionary = PROFILES[set_id]["toe"]
    var sole: float = spec["sole"]
    var length: float = spec["length"]
    for side in ["L", "R"]:
        var foot: Node3D = _nodes.get("Foot_" + side)
        if foot == null:
            continue
        var toe := foot.get_node_or_null("SPLIT_%s_%s%s" % [set_id, TOE_LINK, side]) as Node3D
        if toe == null:
            continue
        var turn := foot.global_basis.orthonormalized()
        var height: float = (foot.global_transform * (spec["pivot"] as Vector3)).y - FLOOR_Y
        if planted or not bool(equipment.get("grounding_enabled")):
            height = sole
        # 付け根の下の、床からのすき間。
        var room := maxf(height - sole, 0.0)
        var a := turn.y.y * length - turn.z.y * sole
        var b := -turn.y.y * sole - turn.z.y * length
        var reach := maxf(sqrt(a * a + b * b), 0.0001)
        var need := asin(clampf((room * TOE_LIFT - height) / reach, -1.0, 1.0)) - atan2(b, a)
        var rest := -float(spec["down"]) * smoothstep(0.04, 0.30, room)
        toe.quaternion = Quaternion(Vector3.RIGHT, clampf(maxf(need, rest), -float(spec["down"]), float(spec["up"])))


## 腿の向きを腰の横から見て、前へ上げた角度だけを腰板へ配分する。
func _lift_hip_armor(set_id: String, spec: Dictionary) -> void:
    var waist: Node3D = _nodes["Waist"]
    var highest := 0.0
    for side in ["L", "R"]:
        var plate := waist.get_node_or_null("SPLIT_%s_%s%s" % [set_id, HIP_ARMOR_LINK, side]) as Node3D
        if plate == null:
            continue
        var down := (_nodes["Thigh_" + side] as Node3D).quaternion * Vector3.DOWN
        var lift := clampf(atan2(-down.z, maxf(-down.y, -0.35)), 0.0, HIP_ARMOR_LIMIT)
        plate.quaternion = Quaternion(Vector3.RIGHT, lift * float(spec["share"][0]))
        highest = maxf(highest, lift)
        if spec.has("aside"):
            var out := -1.0 if side == "L" else 1.0
            var spread := maxf(asin(clampf(down.x * out, 0.0, 1.0)), 0.0)
            plate.quaternion *= Quaternion(Vector3.BACK, out * (spread * float(spec["aside"]) + lift * float(spec["flare"])))
        if side == "L" and spec.has("shield"):
            plate.quaternion = _short_of_shield(plate, spec["shield"])
    if spec.has("front"):
        var apron := waist.get_node_or_null("SPLIT_%s_%sF" % [set_id, HIP_ARMOR_LINK]) as Node3D
        if apron != null:
            apron.quaternion = Quaternion(Vector3.RIGHT, highest * float(spec.get("front_share", spec["share"][0])))
            apron.position = (spec["front"] as Vector3) + Vector3.FORWARD * highest * float(spec.get("front_push", 0.0))
            if spec.has("front_late"): # 腿を高く上げた時だけ、腿の前へ逃がす。始まりと終わりの角度と、距離。
                apron.position += Vector3.FORWARD * float(spec["front_late"][2]) * smoothstep(float(spec["front_late"][0]), float(spec["front_late"][1]), highest)


## ハイモデル版のセラホワイト2体の腰板。腿が前(後ろ)へ上がった分だけ、上端の軸で跳ねる。[軸, 向き]
const HIGH_SKIRTS := {
    "Skirt_front_R": [Vector3(0.1245, 0.1257, -0.055), 1.0], "Skirt_front_L": [Vector3(-0.1245, 0.1257, -0.055), 1.0],
    "Skirt_rear_R": [Vector3(0.116, 0.1294, 0.045), -1.0], "Skirt_rear_L": [Vector3(-0.116, 0.1294, 0.045), -1.0],
}
const HIGH_SKIRT_FROM := deg_to_rad(16.0)
const HIGH_SKIRT_SHARE := 0.8
const HIGH_SKIRT_LIMIT := deg_to_rad(72.0)
func _swing_high_skirts(set_id: String) -> void:
    if set_id not in ["WHT", "D02"]:
        return
    var waist: Node3D = _nodes["Waist"]
    for title: String in HIGH_SKIRTS:
        var plate := waist.get_node_or_null("%s_legs__Waist__%s" % [set_id, title]) as Node3D
        if plate == null:
            return
        var pivot: Vector3 = HIGH_SKIRTS[title][0]
        var way: float = HIGH_SKIRTS[title][1]
        var down := (_nodes["Thigh_" + title.right(1)] as Node3D).quaternion * Vector3.DOWN
        var lift := atan2(-down.z, -down.y) * way
        var turn := Basis(Vector3.RIGHT, clampf((lift - HIGH_SKIRT_FROM) * HIGH_SKIRT_SHARE, 0.0, HIGH_SKIRT_LIMIT) * way)
        plate.transform = Transform3D(turn, pivot - turn * pivot)


## 着けている盾を円盤とみなす。中心・外向き・半径と、外向きに測った前後の厚み（m）。盾がなければ空。
var _shield_shapes: Dictionary = {}
func shield_disc() -> Dictionary:
    var hand: Node3D = _nodes.get("Hand_L")
    var socket: Node3D = _nodes.get("Shield")
    if hand == null or socket == null:
        return {}
    for part: Node in socket.get_children():
        var shield := part as MeshInstance3D
        if shield == null or shield.mesh == null or not shield.visible:
            continue
        var out := hand.global_basis.y.normalized()
        var to_mesh := shield.global_basis.inverse()
        if not _shield_shapes.has(shield.mesh):
            var axis := (to_mesh * out).normalized()
            var points := shield.mesh.get_faces()
            var middle := shield.mesh.get_aabb().get_center()
            var radius := 0.0
            for point in points:
                radius = maxf(radius, ((point - middle) - axis * (point - middle).dot(axis)).length())
            var span := [INF, -INF, INF]
            for point in points:
                var depth := (point - middle).dot(axis)
                span[0] = minf(span[0], depth)
                span[1] = maxf(span[1], depth)
                if ((point - middle) - axis * depth).length() > radius * 0.72:
                    span[2] = minf(span[2], depth)
            _shield_shapes[shield.mesh] = [middle, radius, span]
        var shape: Array = _shield_shapes[shield.mesh]
        var size := shield.global_basis.x.length()
        return {"center": shield.global_transform * (shape[0] as Vector3), "out": out, "radius": float(shape[1]) * size,
            "back": float(shape[2][0]) * size, "front": float(shape[2][1]) * size, "rim_back": float(shape[2][2]) * size}
    return {}


## 長い腰板が盾の裏へ届く姿勢では、届かない角度まで戻す。盾がなければ何もしない。
func _short_of_shield(plate: Node3D, points: Array) -> Quaternion:
    var turn := plate.quaternion
    var disc := shield_disc()
    if disc.is_empty():
        return turn
    var carrier := (plate.get_parent() as Node3D).global_transform
    var fits := func(amount: float) -> bool:
        var pose := carrier * Transform3D(Basis(Quaternion.IDENTITY.slerp(turn, amount)), plate.position)
        for point: Vector3 in points:
            var away: Vector3 = pose * point - disc.center
            var depth := away.dot(disc.out)
            if (away - (disc.out as Vector3) * depth).length() < float(disc.radius) + 0.03 and depth > float(disc.rim_back) - 0.03:
                return false
        return true
    if fits.call(1.0):
        return turn
    var low := 0.0
    var high := 1.0
    for i in 7:
        var half := (low + high) * 0.5
        if fits.call(half):
            low = half
        else:
            high = half
    return Quaternion.IDENTITY.slerp(turn, low)


## 肩装甲。上腕と同じ軸で、上腕の回転の一定割合だけ回る。
func _turn_shoulder_armor(set_id: String, spec: Dictionary) -> void:
    for side in ["L", "R"]:
        var upper: Node3D = _nodes["UpperArm_" + side]
        var cover := (_nodes["Shoulder_" + side] as Node3D).get_node_or_null(
            "SPLIT_%s_%s%s" % [set_id, SHOULDER_ARMOR_LINK, side]) as Node3D
        if cover != null and spec.has("follow"):
            # 肩の丸い軸の部品は、胴ごとの寄せが済んだ位置にある。肩当ても同じ所を軸に回る。
            var axle := cover.get_parent().get_node_or_null("%s_arms__Shoulder_%s__Joint" % [set_id, side]) as Node3D
            cover.transform = _turn_pad_with_arm(cover.get_parent() as Node3D, side, set_id, spec, axle.transform if axle != null else Transform3D(Basis.IDENTITY, upper.position))
        elif cover != null:
            var turn := upper.quaternion if upper.quaternion.w >= 0.0 else -upper.quaternion
            var angle := Quaternion.IDENTITY.slerp(turn, float(spec["share"][0]))
            if spec.has("hang"):
                # 腕を下げた姿勢を基準に、そこからの振りは一部だけ追う。大きな肩が顔の前や横に立たない。
                var half := Quaternion(Vector3.BACK, deg_to_rad(float(spec["hang"]) * 0.5) * (1.0 if side == "L" else -1.0))
                var away := (turn * (half * half).inverse()).normalized()
                angle = Quaternion.IDENTITY.slerp(away if away.w >= 0.0 else -away, float(spec["stray"])) * half
            cover.transform = Transform3D(Basis(angle), upper.position)


## 大きな箱型の肩当て。胸から見て、上腕が下がった向きから振れた分だけ同じ向きへ回る。上腕の長軸ひねりは追わない。
## 頭へ入る姿勢では、入った深さに応じて 外と上腕の先の方へずらし、足りない分だけ外へ倒す。どれも連続なので跳ねない。
func _turn_pad_with_arm(shoulder: Node3D, side: String, set_id: String, spec: Dictionary, axle: Transform3D) -> Transform3D:
    var pivot := axle.origin
    if on_film and film_shoulder < 0.5:
        # 肩の骨の傾きは、10度を超えた分を6割戻す（v769 の見え方）。
        var own := (shoulder.basis * axle.basis).get_rotation_quaternion()
        own = own if own.w >= 0.0 else -own
        var lean := own.get_angle()
        var kept := 1.0 - 0.6 * maxf(lean - deg_to_rad(10.0), 0.0) / maxf(lean, 0.001)
        return Transform3D(shoulder.basis.orthonormalized().inverse() * Basis(Quaternion.IDENTITY.slerp(own, kept)), pivot)
    var out := -1.0 if side == "L" else 1.0
    var to_chest := shoulder.basis.orthonormalized()
    var arm := (to_chest * ((_nodes["UpperArm_" + side] as Node3D).basis * Vector3(out, 0.0, 0.0))).normalized()
    var forward := Quaternion(Vector3.RIGHT, ARM_FORWARD)
    var hangs := Vector3(ARM_HANGS.x * out, ARM_HANGS.y, ARM_HANGS.z).normalized()
    var facing := Quaternion.IDENTITY.slerp(Quaternion(forward * hangs, arm) * forward, float(spec["follow"]))
    if not on_film:
        facing = _hold_pad_twist(set_id + side, arm, facing)
    var stand := Basis(facing)
    var head := _nodes.get("Head") as Node3D
    var most: Dictionary = spec["clear"]
    var from_chest := to_chest.inverse()
    var pose := func(need: float) -> Transform3D:
        var part := 1.0 - exp(-need / float(most["out"]))
        var tilt := float(most["roll"]) * (1.0 - exp((part * float(most["out"]) - need) * CLEAR_ROLL_PER_M / float(most["roll"])))
        var aside := Vector3(out * float(most["out"]), 0.0, 0.0) + arm * float(most["along"])
        return Transform3D(from_chest * Basis(Vector3.BACK, -out * deg_to_rad(tilt)) * stand, pivot + from_chest * aside * part)
    var need := 0.0
    var placed: Transform3D = pose.call(0.0)
    if head == null:
        return placed
    var to_head := head.global_transform.affine_inverse() * shoulder.global_transform
    for i in CLEAR_STEPS:
        var there := to_head * placed
        var deep := 0.0
        for corner: Vector3 in PAD_POINTS:
            var p := ((there * (corner * Vector3(out, 1.0, 1.0)) - PAD_HEAD) / PAD_HEAD_SIZE).abs()
            deep = maxf(deep, 1.02 - pow(p.x * p.x * p.x + p.y * p.y * p.y + p.z * p.z * p.z, 1.0 / 3.0))
        if deep <= 0.0:
            break
        need += deep * 0.16
        placed = pose.call(need)
    if on_film or not _pad_now.has(set_id + side):
        return placed
    if _pad_was.has(set_id + side) and Engine.get_process_frames() - _pad_frame <= 2:
        var last := float(_pad_was[set_id + side][2])
        need = clampf(need, last - PAD_CLEAR_OUT * _pad_delta, last + PAD_CLEAR_IN * _pad_delta)
    _pad_now[set_id + side][2] = need
    return pose.call(need)


## 腕が後ろ上を通ると、向きが決まらない点のそばで、肩当てだけが上腕を軸に一気に回る（大剣の3段目の戻り）。
## 前のコマの肩当てを上腕と一緒に動かした向きから始め、軸まわりの回りだけを抑える。上腕に従う向きは変わらない。
## 映像は秒を指定して作るので使わない。同じコマで何度呼んでも、同じ答えになる。
var _pad_was: Dictionary = {}
var _pad_now: Dictionary = {}
var _pad_delta := 0.0
var _pad_frame := -9
func _hold_pad_twist(key: String, arm: Vector3, facing: Quaternion) -> Quaternion:
    var was: Array = _pad_was.get(key, [])
    if was.size() == 3 and Engine.get_process_frames() - _pad_frame <= 2:
        var moved: float = (was[0] as Vector3).angle_to(arm)
        if moved < PI * 0.9:
            var carried := (Quaternion(was[0] as Vector3, arm) * (was[1] as Quaternion)).normalized()
            var left := carried.angle_to(facing)
            var most := moved * PAD_TWIST_SHARE + PAD_TWIST_SPEED * _pad_delta
            if left > most:
                facing = carried.slerp(facing, most / left)
    _pad_now[key] = [arm, facing, 0.0]
    return facing


## 前の腰板は、より前へ上げた腿に追従する。後ろの腰板は左右それぞれの腿に、後ろへは等しく、前へは半分だけ。
func _follow_thighs(set_id: String, profile: Dictionary) -> void:
    var waist: Node3D = _nodes["Waist"]
    var front := 0.0
    for side in ["L", "R"]:
        var down := (_nodes["Thigh_" + side] as Node3D).quaternion * Vector3.DOWN
        var lift := clampf(atan2(-down.z, maxf(-down.y, -0.35)), -HIP_ARMOR_LIMIT, HIP_ARMOR_LIMIT)
        front = maxf(front, lift)
        var rear := waist.get_node_or_null("SPLIT_%s_RearSkirt_%s" % [set_id, side]) as Node3D
        if rear != null:
            rear.quaternion = Quaternion(Vector3.RIGHT, lift * float(profile["rear_plate"]["share"][1 if lift > 0.0 else 0]))
            if profile["rear_plate"].has("aside"):
                # 横の腰板と同じだけ開き、前へ上げた時も一枚に見せる。
                var out := -1.0 if side == "L" else 1.0
                var spread := maxf(asin(clampf(down.x * out, 0.0, 1.0)), 0.0)
                rear.quaternion *= Quaternion(Vector3.BACK, out * (spread * float(profile["rear_plate"]["aside"])
                    + maxf(lift, 0.0) * float(profile["rear_plate"]["flare"])))
                if side == "L" and lift > 0.0 and (profile["hip_armor"] as Dictionary).has("shield"):
                    rear.quaternion = _short_of_shield(rear, profile["hip_armor"]["shield"])
    var plate := waist.get_node_or_null("SPLIT_%s_FrontSkirt" % set_id) as Node3D
    if plate != null:
        plate.quaternion = Quaternion(Vector3.RIGHT, front * float(profile["front_plate"]["share"][0]))


## 肩装甲は上腕の振りの一定割合だけ回る。上腕の長軸ひねりには追従しない。
func _follow_upper_arms(set_id: String, spec: Dictionary) -> void:
    for side in ["L", "R"]:
        var shoulder: Node3D = _nodes["Shoulder_" + side]
        var upper: Node3D = _nodes["UpperArm_" + side]
        var plate := shoulder.get_node_or_null("SPLIT_%s_Pauldron_%s" % [set_id, side]) as Node3D
        if plate == null:
            continue
        var axis := Vector3.LEFT if side == "L" else Vector3.RIGHT
        var bend := split_twist(source(upper).basis.get_rotation_quaternion(), axis)[0]
        var share := float(spec["share"][0])
        if spec.has("raised_share"):
            # 肩ごと持ち上げた時は、上腕の振りへ全部付いて行かせる。肩当てが背中の砲へ入る深さが減る。
            var lifted := ((_nodes["Chest"] as Node3D).global_basis.orthonormalized().inverse() * shoulder.global_basis.orthonormalized() * axis).y
            share = lerpf(share, float(spec["raised_share"]), smoothstep(0.33, 0.5, lifted))
        var turn := Quaternion.IDENTITY.slerp(bend, share)
        var at := upper.position
        if spec.has("clear_turn"):
            # 腕を前へ出すほど、肩当てを少し外へ倒して前へ送り、兜の横を空ける。値は右肩、左は鏡。
            var ahead := smoothstep(0.35, 0.7, -(bend * axis).z)
            var mirror := -1.0 if side == "L" else 1.0
            var tilt := (spec["clear_turn"] as Vector3) * Vector3(1.0, mirror, mirror) * ahead
            if tilt.length() > 0.0001:
                turn = Quaternion(tilt.normalized(), tilt.length()) * turn
            at += (spec["clear_move"] as Vector3) * Vector3(mirror, 1.0, 1.0) * ahead
        plate.transform = Transform3D(Basis(turn), at)


func _follow(link: Node3D, limb: Dictionary, side: String, spec: Dictionary) -> void:
    var bone: Node3D = _nodes[limb["bone"] + side]
    var near: Vector3 = spec["near"] * Vector3(1.0 if side == "L" else -1.0, 1.0, 1.0)
    var bend := split_twist(bone.quaternion, (_nodes[limb["end"] + side] as Node3D).position.normalized())[0]
    if spec.has("slack"):
        # 浅い曲げでは動かさず、装甲が当たり始める角度を超えた分だけ追従する。
        var total := 2.0 * acos(clampf(absf(bend.w), 0.0, 1.0))
        bend = Quaternion.IDENTITY.slerp(bend, clampf((total - float(spec["slack"])) / maxf(total, 0.001), 0.0, 1.0))
    link.transform = distribute(source(bone).origin, near, near, spec["share"][0], bend, Quaternion.IDENTITY)[0]
    if spec.has("tuck"):
        # 向きの配分は変えず、曲げた分だけ膝へ引き込む。90度で全量。
        var angle := 2.0 * acos(clampf(absf(bend.w), 0.0, 1.0))
        link.position += link.basis * (spec["tuck"] as Vector3) * smoothstep(0.0, PI * 0.5, angle)


## 腹部の段を下から順に積む。胸の向きは元のまま、位置は実際の軸の並びに従う。
func _bend_abdomen(set_id: String, spec: Dictionary) -> void:
    var waist: Node3D = _nodes["Waist"]
    var torso: Node3D = _nodes["Torso"]
    var chest: Node3D = _nodes["Chest"]
    var pivots: Array = spec["pivots"]
    var turns := abdomen_rotations(spec["stages"], torso.quaternion, chest.quaternion)
    # 廃材機と他機の胴・脚を組み合わせた時は、胴の移動に腹の段も付いていく。
    var at: Vector3 = pivots[0] + ScrapFit.waist(set_id, String(equipment.call("current_for", "legs"))) + MechSix.waist(set_id, String(equipment.call("current_for", "legs"))) + ModularArmor.Letters.waist_shift(set_id, String(equipment.call("current_for", "legs")))
    for k in pivots.size() - 1:
        var stage := waist.get_node_or_null("SPLIT_%s_Abdomen_%d" % [set_id, k + 1]) as Node3D
        if stage != null:
            stage.transform = Transform3D(Basis(turns[k]), at)
        at += turns[k] * ((pivots[k + 1] as Vector3) - (pivots[k] as Vector3))
    var last: Vector3 = (pivots.back() as Vector3) + ScrapFit.waist(set_id, String(equipment.call("current_for", "legs"))) + MechSix.waist(set_id, String(equipment.call("current_for", "legs"))) + ModularArmor.Letters.waist_shift(set_id, String(equipment.call("current_for", "legs")))
    var turn := Basis(turns.back())
    _source[chest] = chest.transform
    chest.transform = torso.transform.affine_inverse() * Transform3D(turn,
        at + turn * (torso.position + chest.position - last))


# ---- 腰の高さ -----------------------------------------------------------

## 動きは標準の脚の関節の角度で作ってある。長さや、腿とすねの比率が違う脚(sera_rig.gd の LONG_LEGS)では、
## そのままだと膝が深く折れて腰が沈む。標準の脚と同じ割合の高さまで、足を動かさずに腰を上げる。
## 腰を上げる量のならし。60分の1秒ごとに残す割合。
const HIP_SETTLE := 0.7
const HIP_HANDOVER := 0.82
## 脚の角度を写す機体が、浮いている間に腰を下げてよい量(m)
const HIP_LOWER := 0.15
## 届く範囲が急に狭まった時、腰を下ろす速さ(m/秒)。その間だけ足を体の下へ寄せる。
const HIP_FALL := 1.2
## 脚が伸び切る手前で、上げ方をゆるめ始める幅(m)。
const HIP_EASE := 0.08
## 走行の停止で、待機の高さへ受け渡す秒数。
const HIP_STOP := 0.55
var _hip_ready := false
var _hip_lift := 0.0
var _hip_free := 0.0
var _hip_set := ""
var _hip_air := false
var _hip_seen := 0.0
var _hip_drop := 0.0
var _hip_floor := 0.0
var _hip_carry := 0.0
## 標準の靴の輪郭（足首から見た右半分。左右対称）
const PLAIN_TIPS := [Vector3(0.1377, -0.2343, -0.3324), Vector3(0.1377, -0.2105, -0.3435), Vector3(0.1527, -0.2343, 0.1029),
    Vector3(0.1322, -0.2343, 0.1235), Vector3(0.129, -0.1235, 0.129), Vector3(0.1575, -0.1235, 0.1005)]
const FOLD_MOST := 2.3
const FOLD_AIR := 2.0
const REACH_SOFT := 0.04
var _hip_airy := 0.0 # 足が床から離れている度合い
var _hip_share := 0.0 # 足の位置を背丈の比で写す割合。走る間は走りの足運びに任せて 0
var _hip_goal := 0.0
var _hip_base := 0.0
var _hip_world := NAN
var _hip_calm := INF
## 廃材機の脚の、待機の時の腰の高さと、走りから止まり始めた時の高さ。
var _hip_rest := NAN
var _hip_brake := NAN
const HIP_BRAKE := 0.4
## 廃材機の脚で、宙の動きから立つ動きへ移った後、腰の速さを抑える秒数。
const HIP_CALM := 0.2


## 上げる量を決める。部位の調整(sera_part_tuning.gd)を足す前の姿勢から決めるので、調整はそのまま上に足される。
## 走行中の腰の高さは走行の計算と調整が持つので上げない。発進と停止で、待機の高さと受け渡す。
func plan_hips(delta: float) -> void:
    _pad_was = _pad_now.duplicate()
    _pad_delta = delta
    _pad_frame = Engine.get_process_frames()
    _hip_ready = false
    var legs := String(equipment.call("current_for", "legs"))
    var clip := String(rig.get("current_clip"))
    if not rig.LONG_LEGS.has(legs) or PROFILES.get(legs, {}).has("stance") or clip in ["NEXUS_pose", "NEXUSpose"] or not _nodes.has("Waist"):
        _hip_set = ""
        return
    var own: Dictionary = rig.LONG_LEGS[legs]["bind"]
    var plain := ModularArmor.LEG_BIND
    var waist: Node3D = _nodes["Waist"]
    var up: Vector3 = (waist.basis.orthonormalized().inverse() * Vector3.UP).normalized()
    var height := 0.0
    var wanted := 0.0
    var low := INF
    var fitted: bool = rig.LONG_LEGS[legs].get("retarget", false)
    var own_low := INF
    var goal_low := INF
    var sole_low := INF
    var landing: bool = rig.get("landing_pose_active") or rig.get("wait_to_run_landing_active")
    var soles: Dictionary = equipment.call("get_active_flat_sole_offsets")
    var floor_y: float = rig.get_parent_node_3d().global_position.y + FLOOR_Y
    for side in ["L", "R"]:
        var thigh: Node3D = _nodes["Thigh_" + side]
        var shin: Node3D = _nodes["LowerLeg_" + side]
        var foot: Node3D = _nodes["Foot_" + side]
        var knee: Vector3 = plain["LowerLeg_" + side]
        var ankle: Vector3 = plain["Foot_" + side]
        height = maxf(height, -(thigh.quaternion * (shin.transform * foot.position)).dot(up))
        wanted = maxf(wanted, -(thigh.quaternion * (knee + shin.quaternion * ankle)).dot(up)
            * (shin.position + foot.position).length() / (knee + ankle).length())
        if ModularArmor.Rabbit.SETS.has(legs): # 腿とすねの向きは自分の脚のまま、長さの比だけを標準にした時の高さ
            wanted = maxf(wanted, -(thigh.quaternion * (shin.position.normalized() * knee.length()
                + shin.quaternion * foot.position.normalized() * ankle.length())).dot(up)
                * (shin.position + foot.position).length() / (knee + ankle).length())
        low = minf(low, foot.global_position.y + float(soles.get(side, 0.0)) - floor_y)
        if fitted:
            var scaled := _scaled_foot(legs, side, up)
            own_low = minf(own_low, (thigh.quaternion * (shin.transform * foot.position)).dot(up) + float(scaled[1]))
            goal_low = minf(goal_low, (scaled[0] as Vector3).dot(up) + float(scaled[1]))
            sole_low = minf(sole_low, (thigh.position + (scaled[0] as Vector3)).dot(up) + float(scaled[1]))
    var lift := maxf(own_low - goal_low if fitted else wanted - height, 0.0)
    if not fitted:
        lift *= 1.0 - float(rig.call("blade_stance")) # ツインブレード腕の構えは、付けている脚の寸法で解いてある
    if ModularArmor.Rabbit.SETS.has(legs) and (clip == rig.WAIT_CLIP or clip in rig.RUN_CLIPS) and not rig.call("_heavy_stance"):
        var stood: float = rig.call("standard_wait_height") * (own["Waist"] as Vector3).y / (plain["Waist"] as Vector3).y
        lift = maxf(floor_y + stood - waist.global_position.y, 0.0)
    var keep := HIP_SETTLE
    _hip_share = 1.0 if fitted else 0.0
    # 足が浮いていれば、届かない足を体の下へ寄せてよい。
    var free := smoothstep(0.01, 0.2 if legs in TIPTOE and rig.jump_playback else 0.05, low) # 跳び始めに腰が跳ねないよう、3機はゆるやかに
    var air := false
    if clip in rig.RUN_CLIPS:
        var gait: RefCounted = rig.get("v107")
        var done := 1.0
        if gait != null and int(gait.get("transition")) == 1:
            done = clampf(float(gait.get("transition_time")) / float(gait.START_SECONDS), 0.0, 1.0)
        elif gait != null and int(gait.get("transition")) == 2:
            done = 1.0 - clampf(float(gait.get("transition_time")) / HIP_STOP, 0.0, 1.0)
        lift *= 1.0 - smoothstep(0.0, 1.0, done)
        _hip_share *= 1.0 - smoothstep(0.0, 1.0, done)
        if ModularArmor.Scrap.has(legs) and gait != null and int(gait.get("transition")) == 2 and is_finite(_hip_rest) and is_finite(_hip_world):
            # 廃材機5体が走りから止まる時。止まり始めの高さから立つ高さまでを結ぶ線より、背丈の3%を超えて沈まない。
            if not is_finite(_hip_brake):
                _hip_brake = _hip_world
            var past := clampf(float(gait.get("transition_time")) / HIP_BRAKE, 0.0, 1.0)
            var line := lerpf(_hip_brake, _hip_rest, smoothstep(0.0, 1.0, past))
            if _hip_brake > _hip_rest:
                line -= 0.03 * sin(PI * past) * (own["Waist"] as Vector3).y
            lift = maxf(lift, line - (waist.global_position.y - floor_y))
        else:
            _hip_brake = NAN
            if ModularArmor.Scrap.has(legs) and gait != null and int(gait.get("transition")) == 1 and is_finite(_hip_rest):
                # 走り出しは、立つ高さから背丈の8%を超えて沈まない。走りの高さへ渡すので、終わりに向けて弱める。
                var line := _hip_rest - 0.08 * smoothstep(0.0, 0.35, done) * (own["Waist"] as Vector3).y
                lift += maxf(line - (waist.global_position.y - floor_y) - lift, 0.0) * (1.0 - smoothstep(0.7, 1.0, done))
    else:
        _hip_brake = NAN
        if legs in TIPTOE and not HandRules.ENERGY_ARMS.has(rig.get_equipment_selection("arms")) and (clip in rig.HEAVY_CLIPS or clip in rig.HEAVY_RETURNS):
            # 大剣・大槌・爪の攻撃。標準の脚は、足を伸ばすと長いつま先の分だけ腰が高く残る。足の短い3機は、その分を腰で足す。
            lift = maxf(lift, _even_leap(up, (own["Waist"] as Vector3).y))
            if clip in rig.HEAVY_CLIPS: # 足の高さは後で標準の脚に合わせ直すので、足を体の下へ寄せても浮かない
                lift += 0.02 * (own["Waist"] as Vector3).y
                free = 1.0
            else:
                free = maxf(free, 0.5)
        if ModularArmor.Scrap.has(legs) and low > 0.06:
            lift = maxf(lift, _even_leap(up, (own["Waist"] as Vector3).y) * smoothstep(0.06, 0.2, low))
        if ModularArmor.Scrap.has(legs) and (clip == "Wait_motion" or clip.begins_with("ComboRecovery")) and is_finite(_hip_rest): # 攻撃などから待機へ戻る途中で、待機より深く沈まない。
            lift = maxf(lift, _hip_rest - 0.015 * (own["Waist"] as Vector3).y - (waist.global_position.y - floor_y))
        var common: float = rig.get("common_waist_y")
        if is_finite(common):
            # 浮く動き。標準の脚なら腰が来る高さを、自分の背丈へ換算する。
            var stand: float = (plain["Waist"] as Vector3).y
            var tall: float = (own["Waist"] as Vector3).y
            var at := common - floor_y
            var planted: bool = ModularArmor.Rabbit.SETS.has(legs) and (rig.guard_playback
                or clip in [rig.GUARD_CLIP, rig.GUARD_REACTION_CLIP, "Wait_Pose"] or clip in rig.COMBO_RECOVERY.CLIPS)
            var aim := minf(at * tall / stand, at + tall - stand)
            if ModularArmor.Scrap.has(legs):
                # 廃材機5体。標準の脚より2割以上短い脚は、同じ長さだけ沈むと割合では沈みすぎるので、割合だけで決める。
                # 高く跳ぶ攻撃でも、背丈に対する割合を標準の脚から3%より離さない。
                aim = maxf(at * tall / stand if tall < stand * 0.8 else aim, (at / stand - 0.03) * tall)
            lift = maxf(floor_y + aim - waist.global_position.y, -HIP_LOWER if fitted else lift if planted else 0.0)
            if fitted and landing: # 着地は床に立つ。低い方の靴底を床へ合わせる。
                lift = maxf(lift, floor_y - waist.global_position.y - sole_low)
            keep = 0.0
            air = true
            if bool(rig.get("step_playback")) or clip in rig.BOOST_CLIPS:
                free = 1.0
    if rig.Blowback.playing(clip): # 体が横や逆さを向いている間は、腰を真上へ上げても脚は伸びない
        lift *= smoothstep(0.3, 0.8, up.y)
    _hip_goal = lift
    var fresh := _hip_set != legs
    _hip_airy = lerpf(_hip_airy, smoothstep(0.05, 0.25, low), 1.0 if fresh or landing else 1.0 - pow(HIP_SETTLE, maxf(delta, 0.0) * 60.0))
    _hip_floor = 0.0 if fresh else maxf(_hip_seen + _hip_drop - HIP_FALL * maxf(delta, 0.0), 0.0)
    _hip_drop = rig.get("common_drop")
    _hip_lift = lift if fresh or air != _hip_air or keep <= 0.0 else lerpf(_hip_lift, lift, 1.0 - pow(keep, maxf(delta, 0.0) * 60.0))
    # 床に立つ動きと浮く動きの切り替わりで、腰の高さを跳ねさせない。
    if fresh:
        _hip_carry = 0.0
    elif air != _hip_air:
        _hip_carry = _hip_seen - (_hip_lift - _hip_drop)
        if not air and ModularArmor.Scrap.has(legs) and is_finite(_hip_world):
            # 廃材機5体が宙から立つ動きへ移る時。長い脚は、足を床へ下ろす計算だけで腰が1コマに30cm以上動く。上げた量でなく、床からの高さを引き継ぐ。
            _hip_carry = _hip_world - (waist.global_position.y - floor_y) - _hip_lift
            _hip_floor = maxf(_hip_floor, _hip_world - HIP_FALL * maxf(delta, 0.0) - (waist.global_position.y - floor_y))
            _hip_calm = 0.0
    _hip_calm += maxf(delta, 0.0)
    if not air and not fresh and _hip_calm < HIP_CALM and ModularArmor.Scrap.has(legs) and clip not in rig.RUN_CLIPS and is_finite(_hip_world):
        # 立つ姿勢へ混ざる間は、床に足を合わせる計算の高さが数コマで上下する。腰が動く速さを抑える。
        var span := HIP_FALL * maxf(delta, 0.0)
        var ground := waist.global_position.y - floor_y + _hip_lift
        _hip_carry = clampf(ground + _hip_carry, _hip_world - span, _hip_world + span) - ground
    _hip_base = waist.global_position.y - floor_y
    _hip_carry *= pow(HIP_HANDOVER, maxf(delta, 0.0) * 60.0)
    _hip_set = legs
    _hip_air = air
    _hip_free = free
    _hip_ready = true


## 廃材機5体が、床の高さを決めない跳び方（クローの3段目など）をする時に足りない高さ。
## 腰から低い方の足の先までの長さを、背丈に対する割合で、同じ姿勢の標準の脚に合わせる。
## 体の傾きが標準の機体と違う分として2%足す。
const PLAIN_SOLE: Array[Vector3] = [Vector3(0.0, -0.234, -0.332), Vector3(0.0, -0.211, -0.343), Vector3(0.0, -0.234, 0.123)]
## 足が短くとがっていて、足を伸ばしても腰から足裏までが伸びない脚
const TIPTOE := ["RAI", "TAR", "FUJ"]
func _even_leap(up: Vector3, tall: float) -> float:
    var plain := ModularArmor.LEG_BIND
    var most := 0.0
    var low := INF
    var feet: Dictionary = equipment.call("get_active_foot_heights")
    for side in ["L", "R"]:
        var thigh: Node3D = _nodes["Thigh_" + side]
        var shin: Node3D = _nodes["LowerLeg_" + side]
        var foot: Node3D = _nodes["Foot_" + side]
        for point: Vector3 in PLAIN_SOLE:
            var end: Vector3 = plain["Foot_" + side] + foot.quaternion * point
            most = maxf(most, -((plain["Thigh_" + side] as Vector3) + thigh.quaternion * ((plain["LowerLeg_" + side] as Vector3) + shin.quaternion * end)).dot(up))
        low = minf(low, float(feet.get(side, INF)))
    if not is_finite(low):
        return 0.0
    var length := rig.to_local((_nodes["Waist"] as Node3D).global_position).y - low
    return maxf((most / (plain["Waist"] as Vector3).y + 0.02) * tall - length, 0.0)


## いまの姿勢で実際に上がる量。両脚が届く範囲を超えない。
func hip_rise() -> float:
    return _hip_reach()[0] if _hip_ready else 0.0


func _hip_reach() -> Array:
    var waist: Node3D = _nodes["Waist"]
    var up: Vector3 = (waist.basis.orthonormalized().inverse() * Vector3.UP).normalized()
    var most := INF
    var legs := []
    for side in ["L", "R"]:
        var thigh: Node3D = _nodes["Thigh_" + side]
        var shin: Node3D = _nodes["LowerLeg_" + side]
        var foot: Node3D = _nodes["Foot_" + side]
        var full := (shin.position + foot.position).length() * 0.992
        var to := thigh.quaternion * (shin.transform * foot.position)
        if _hip_share > 0.0:
            var scaled := _scaled_foot(_hip_set, side, up)
            var goal: Vector3 = (scaled[0] as Vector3) + up * _hip_goal
            if _hip_air: # 浮く動き。靴底が床より下に出る時は、その足だけを床まで上げる。
                goal += up * maxf(rig.get_parent_node_3d().global_position.y + FLOOR_Y - waist.global_position.y - (thigh.position + goal).dot(up) - float(scaled[1]), 0.0)
            else: # 床に立つ動き。足の高さはもう床に合わせてあるので、前後と左右だけを写す。
                goal += up * (to.dot(up) - goal.dot(up))
            to = to.lerp(goal, _hip_share)
        var along := to.dot(up)
        most = minf(most, maxf(sqrt(maxf(along * along - to.length_squared() + full * full, 0.0)) + along, 0.0))
        legs.append([thigh, shin, foot, to])
    most = maxf(most, _hip_floor)
    var lift := maxf(_hip_lift + _hip_carry, -HIP_LOWER if _hip_share > 0.0 else 0.0)
    var soft := maxf(HIP_EASE - absf(lift - most), 0.0)
    return [lerpf(clampf(minf(lift, most) - soft * soft / (4.0 * HIP_EASE), 0.0, lift), lift, _hip_free), up, legs]


func _raise_hips() -> void:
    var plan := _hip_reach()
    _hip_seen = float(plan[0]) - _hip_drop
    _hip_world = _hip_base + float(plan[0])
    if String(rig.get("current_clip")) == "Wait_motion" and _hip_calm > 0.5:
        _hip_rest = _hip_world
    if float(plan[0]) >= 0.0005 or _hip_share > 0.0:
        _lift_waist(plan[1], plan[0], plan[2], FOLD_MOST if _hip_share > 0.0 else 0.0)


## 標準の脚が同じ姿勢をとった時の足の位置を、背丈の比で写す。
## 返すのは、腰から見た股から足首までと、足首から靴底のいちばん低い点までの高さ。
## 作り付けの開きと姿勢の開きは二重に足さない。脚をそろえる姿勢では作り付けの開きのまま。
func _scaled_foot(legs: String, side: String, up: Vector3) -> Array:
    var own: Dictionary = rig.LONG_LEGS[legs]["bind"]
    var plain := ModularArmor.LEG_BIND
    var size: float = (own["Waist"] as Vector3).y / (plain["Waist"] as Vector3).y
    var thigh: Quaternion = (_nodes["Thigh_" + side] as Node3D).quaternion
    var shin: Quaternion = (_nodes["LowerLeg_" + side] as Node3D).quaternion
    var turn := thigh * shin * (_nodes["Foot_" + side] as Node3D).quaternion
    var hip: Vector3 = plain["Thigh_" + side]
    var bent: Vector3 = thigh * ((plain["LowerLeg_" + side] as Vector3) + shin * (plain["Foot_" + side] as Vector3))
    var rest: Vector3 = own["LowerLeg_" + side] + own["Foot_" + side]
    var moved: Vector3 = (bent - (plain["LowerLeg_" + side] as Vector3) - (plain["Foot_" + side] as Vector3)) * size
    moved.x -= rest.x * clampf(moved.x / rest.x, 0.0, 1.0)
    var face := turn.inverse() * up
    var deep := INF
    for tip: Vector3 in PLAIN_TIPS:
        deep = minf(deep, face.dot(Vector3(-absf(tip.x) * signf(face.x), tip.y, tip.z)))
    var short := INF
    for tip: Vector3 in rig.LONG_LEGS[legs]["tips"]:
        short = minf(short, face.dot(tip if side == "L" else Vector3(-tip.x, tip.y, tip.z)))
    var goal := rest + moved
    return [goal + up * (((hip + bent).dot(up) + deep) * size - (own["Thigh_" + side] as Vector3).dot(up) - short - goal.dot(up)), short]


## 重い機体の構え。足の位置と向きはそのまま、腰だけを上げて膝と足首の曲げを浅くする。
## rise は、脚が伸びきるまでの余りのうち使う割合。伸びの大きい方の脚に合わせる。
var _last_lift := -1.0
func _rise(rise: float) -> void:
    var waist: Node3D = _nodes["Waist"]
    var up: Vector3 = (waist.basis.orthonormalized().inverse() * Vector3.UP).normalized()
    var lift := INF
    var most := INF
    var legs := []
    for side in ["L", "R"]:
        var thigh: Node3D = _nodes["Thigh_" + side]
        var shin: Node3D = _nodes["LowerLeg_" + side]
        var foot: Node3D = _nodes["Foot_" + side]
        var full := (shin.position + foot.position).length()
        var to := thigh.quaternion * (shin.transform * foot.position)
        var goal := minf(lerpf(to.length(), full, rise), full * 0.992)
        var along := to.dot(up)
        var room := sqrt(maxf(along * along - to.length_squared() + goal * goal, 0.0)) + along
        lift = minf(lift, maxf(room, 0.0))
        most = minf(most, maxf(sqrt(maxf(along * along - to.length_squared() + pow(full * 0.992, 2.0), 0.0)) + along, 0.0))
        legs.append([thigh, shin, foot, to])
    # 腰の高さが1コマで跳ねないようにならす。脚が届く範囲は超えない。
    if _last_lift >= 0.0 and is_finite(lift):
        var pace := 0.1 if rig.get("current_clip") in rig.RUN_CLIPS else 0.5
        lift = minf(lerpf(_last_lift, lift, pace), most)
    _last_lift = lift if is_finite(lift) else -1.0
    if lift < 0.0005 or not is_finite(lift):
        return
    _lift_waist(up, lift, legs)


## 足の位置と向きを保って、腰を上げる。脚が届かない分は、足を体の下へ寄せる。
## fold は、元の姿勢より深く曲げてよいひざの角度（ラジアン）。0 なら伸ばすだけ。
func _lift_waist(up: Vector3, lift: float, legs: Array, fold := 0.0) -> void:
    var waist: Node3D = _nodes["Waist"]
    _source[waist] = waist.transform
    waist.position += waist.basis.orthonormalized() * up * lift
    var planned := INF
    var reached := INF
    for leg: Array in legs:
        var thigh: Node3D = leg[0]
        var shin: Node3D = leg[1]
        var foot: Node3D = leg[2]
        var goal: Vector3 = leg[3] - up * lift
        var longest := maxf((shin.position + foot.position).length() * 0.992, (leg[3] as Vector3).length())
        if goal.length() > longest + 0.0001: # 端数では動かさない
            var depth := goal.dot(up)
            goal = up * depth + (goal - up * depth).limit_length(sqrt(maxf(longest * longest - depth * depth, 0.0)))
        for node: Node3D in [thigh, shin, foot]:
            _source[node] = node.transform
        var sole := thigh.basis.orthonormalized() * shin.basis.orthonormalized() * foot.basis.orthonormalized()
        var low := 0.0
        var high := maxf(2.0 * atan2(absf(shin.quaternion.x), absf(shin.quaternion.w)), fold)
        if fold > 0.0: # 腿の短い脚は、空中で深くたたむとひざが腰より上へ回る。足を股から遠ざけて浅くする。
            high = lerpf(high, FOLD_AIR, _hip_airy)
            var span := (shin.position + foot.position).length() * REACH_SOFT * _hip_free
            var near := (shin.position + foot.position).length() * 0.992 - span
            if span > 0.0001 and goal.length() > near: # 浮いている足は、伸びきる手前からゆっくり止める。
                goal = goal.normalized() * (near + span * (1.0 - exp((near - goal.length()) / span)))
        for step in 18:
            var middle := (low + high) * 0.5
            if (shin.position + Quaternion(Vector3.RIGHT, -middle) * foot.position).length_squared() > goal.length_squared():
                low = middle
            else:
                high = middle
        shin.quaternion = Quaternion(Vector3.RIGHT, -(low + high) * 0.5)
        if fold > 0.0: # 曲げの上限に当たった分だけ、同じ向きの遠い所へ足を置く。
            goal = goal.normalized() * (shin.transform * foot.position).length()
        thigh.quaternion = swing_to(thigh.quaternion, shin.transform * foot.position, goal, shin.position.normalized())
        foot.quaternion = ((thigh.basis.orthonormalized() * shin.basis.orthonormalized()).inverse() * sole).get_rotation_quaternion()
        if fold > 0.0:
            var under := INF
            for tip: Vector3 in rig.LONG_LEGS[_hip_set]["tips"]:
                under = minf(under, (sole * (tip if String(thigh.name).ends_with("_L") else Vector3(-tip.x, tip.y, tip.z))).dot(up))
            planned = minf(planned, (thigh.position + (leg[3] as Vector3) - up * lift).dot(up) + under)
            reached = minf(reached, (thigh.position + thigh.quaternion * (shin.transform * foot.position)).dot(up) + under)
    if fold > 0.0 and not _hip_air: # 曲げの上限で足が予定より下がった分は、腰ごと上げて、低い方の靴底の高さを保つ。
        waist.position += waist.basis.orthonormalized() * up * maxf(planned - reached, 0.0)


## 太いすねの機体。左右のすねを球の集まりとみなし、いちばん食い込んでいる所を横へだけ離す。
## まず股と足首を結ぶ線のまわりへ、ひざを外へ向ける（足は動かない）。足りない分は、上がっている足だけを開く。
## 足の裏の向きは変えない。離れている姿勢では何もせず、前の姿勢も覚えない。
func _part_shins(spec: Dictionary) -> void:
    var legs: Array[Node3D] = []
    var soles: Array[Basis] = []
    var free: Array[float] = [1.0, 1.0] # 足を動かしてよい割合。床に近いほど小さい
    var spare: Array[float] = [INF, INF] # 足裏のいちばん低い点の、床からの高さ
    var tall: Array[float] = [0.0, 0.0]
    for i in 2:
        for bone: String in ["Thigh_", "LowerLeg_", "Foot_"]:
            legs.append(_nodes[bone + ["L", "R"][i]])
        var foot := legs[i * 3 + 2]
        soles.append(legs[i * 3].basis.orthonormalized() * legs[i * 3 + 1].basis.orthonormalized() * foot.basis.orthonormalized())
        tall[i] = foot.global_position.y
        if bool(equipment.get("grounding_enabled")):
            for corner: Vector3 in spec["sole"]:
                spare[i] = minf(spare[i], (foot.global_transform * corner).y - FLOOR_Y)
            spare[i] = maxf(spare[i] - 0.012, 0.0)
            free[i] = smoothstep(0.0, 0.08, spare[i])
    var used := [[0.0, 0.0], [0.0, 0.0]] # ひざの向きと足の開きに、それぞれ使った角度
    var spread: Array[Quaternion] = [Quaternion.IDENTITY, Quaternion.IDENTITY]
    for step in 6:
        var way := step / 3 # 0 はひざの向き、1 は足の開き
        var short := 0.0005
        var at: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
        for one: Array in spec["balls"]:
            var left := legs[0].transform * (legs[1].transform * (one[0] as Vector3))
            for two: Array in spec["balls"]:
                var right := legs[3].transform * (legs[4].transform * ((two[0] as Vector3) * Vector3(-1.0, 1.0, 1.0)))
                var apart := right - left
                var room := pow(float(one[1]) + float(two[1]), 2.0) - apart.y * apart.y - apart.z * apart.z
                if room > 0.0 and sqrt(room) - apart.x > short:
                    short = sqrt(room) - apart.x
                    at = [left, right]
        if short <= 0.0005:
            break
        var gain := 0.0
        var turns: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
        for i in 2:
            var arm := at[i] - legs[i * 3].position
            var push := arm.cross(Vector3.LEFT if i == 0 else Vector3.RIGHT)
            if way == 1:
                turns[i] = push * free[i]
            else:
                var axis := (legs[i * 3].basis * (legs[i * 3 + 1].transform * legs[i * 3 + 2].position)).normalized()
                turns[i] = axis * axis.dot(push)
            if used[i][way] >= float(spec["most"][way]):
                turns[i] = Vector3.ZERO
            gain += push.dot(turns[i])
        if gain < 0.0001:
            continue
        for i in 2:
            var angle := minf(turns[i].length() * short / gain, float(spec["most"][way]) - float(used[i][way]))
            if angle < 0.00001:
                continue
            for k in 3:
                if not _source.has(legs[i * 3 + k]):
                    _source[legs[i * 3 + k]] = legs[i * 3 + k].transform
            var turn := Quaternion(turns[i].normalized(), angle)
            legs[i * 3].quaternion = (turn * legs[i * 3].quaternion).normalized()
            used[i][way] += angle
            if way == 1:
                spread[i] = turn * spread[i]
    for i in 2:
        if float(used[i][0]) + float(used[i][1]) <= 0.0:
            continue
        var thigh := legs[i * 3]
        var foot := legs[i * 3 + 2]
        var sunk := tall[i] - foot.global_position.y
        if sunk > spare[i]:
            thigh.quaternion = (Quaternion.IDENTITY.slerp(spread[i], spare[i] / sunk) * spread[i].inverse() * thigh.quaternion).normalized()
        foot.quaternion = ((thigh.basis.orthonormalized() * legs[i * 3 + 1].basis.orthonormalized()).inverse() * soles[i]).get_rotation_quaternion()
    if String(rig.get("current_clip")) in rig.HEAVY_CLIPS and is_finite(spare[0] + spare[1]): # 空中の攻撃では、開いて下がった分だけ腰ごと上げて、低い方の靴底の高さを保つ。
        var now := minf(spare[0] - tall[0] + legs[2].global_position.y, spare[1] - tall[1] + legs[5].global_position.y)
        var waist: Node3D = _nodes["Waist"]
        if not _source.has(waist):
            _source[waist] = waist.transform
        waist.position += Vector3.UP * maxf(minf(spare[0], spare[1]) - now, 0.0)


func _bend(link: Node3D, limb: Dictionary, side: String, spec: Dictionary, keep_end: bool) -> void:
    var root: Node3D = _nodes[limb["root"] + side]
    var bone: Node3D = _nodes[limb["bone"] + side]
    var end: Node3D = _nodes[limb["end"] + side]
    var mirror := Vector3(1.0 if side == "L" else -1.0, 1.0, 1.0)
    var near: Vector3 = spec["near"] * mirror
    var far: Vector3 = spec["far"] * mirror
    var share: float = spec["share"][0]
    var axis := end.position.normalized()
    var bind := bone.position
    var parts := split_twist(bone.quaternion, axis)
    if limb["link"] == "Knee_":
        # 膝はXヒンジだけ。長軸ひねりは上流の制約で0。
        parts = [bone.quaternion if bone.quaternion.w >= 0.0 else -bone.quaternion, Quaternion.IDENTITY]
    var bend := parts[0]
    var normal := Vector3(bend.x, bend.y, bend.z)
    var angle := 2.0 * atan2(normal.length(), bend.w)
    if angle < 0.0005:
        link.transform = Transform3D(Basis.IDENTITY, bind)
        return
    for node: Node3D in [root, bone, end]:
        if not _source.has(node):
            _source[node] = node.transform
    var hinge := normal.normalized()
    var before := bone.transform * end.position
    var pose := distribute(bind, near, far, share, bend, parts[1])
    if keep_end:
        if on_film and limb["link"] == "Elbow_":
            before = (pose[1] * end.position).lerp(before, film_reach)
        var end_basis := root.basis.orthonormalized() * Basis(bone.quaternion) * Basis(end.quaternion)
        # 浅い曲げでは2軸のほうが遠く、深い曲げでは近くに届く。元と同じ距離になる
        # 総角度を、伸ばす側・曲げる側のうち必要な向きへ二分法で求める。
        var low := angle
        var reach: float = spec.get("reach", REACH_LIMIT)
        var high := minf(angle + reach, PI - 0.01)
        if (pose[1] * end.position).length_squared() < before.length_squared():
            low = maxf(angle - reach, 0.0)
            high = angle
        for step in 16:
            var middle := (low + high) * 0.5
            pose = distribute(bind, near, far, share, Quaternion(hinge, middle), parts[1])
            if (pose[1] * end.position).length_squared() > before.length_squared():
                low = middle
            else:
                high = middle
        # 板バネ機は鳥脚で、膝の中間リンクが長く斜めに付く。伸ばす側から曲げる側までを1続きの範囲で探すと、
        # 答えが必ず1つに決まり、膝が逆へ折れたり1コマで反転したりしない。
        if limb["link"] == "Knee_" and spec.has("span"):
            hinge = Vector3(-1.0, 0.0, 0.0)
            low = (spec["span"] as Vector2).x
            high = (spec["span"] as Vector2).y
            for step in 18:
                var middle := (low + high) * 0.5
                pose = distribute(bind, near, far, share, Quaternion(hinge, middle), parts[1])
                if (pose[1] * end.position).length_squared() > before.length_squared():
                    low = middle
                else:
                    high = middle
        var after := pose[1] * end.position
        var scale := root.scale
        if limb["link"] == "Knee_":
            root.quaternion = swing_to(root.quaternion, after, root.quaternion * before, bind.normalized())
        else:
            root.quaternion = (root.quaternion * Quaternion(after.normalized(), before.normalized())).normalized()
        root.scale = scale
        end.quaternion = (root.basis.orthonormalized() * pose[1].basis).inverse() * end_basis
    link.transform = pose[0]
    bone.position = pose[1].origin
    bone.quaternion = pose[1].basis.get_rotation_quaternion()
