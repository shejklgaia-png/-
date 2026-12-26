extends RefCounted
## 2体の兎のボスの違い。名前、体の大きさ、間合い、技の時間割をここだけで決める。
## 技の時刻はすべて動作の中の秒。溜めも余韻も動作の中にあり、ここでは止めない。
##
##  range 選ぶ間合い(機体の中心から) / gap 選んでよい向きのずれ / weight 選ばれやすさ / rest 次までの間 / lead 相手の何秒先を狙うか(chase は、まっすぐ逃げる分だけ何秒先まで読むか)
##  spot  動作のままなら当たる所の、始まりの足元からの距離。相手がここへ来るよう、宙にいる間の距離を伸び縮みさせる
##  off   狙いを横へずらす長さ。両前足の間にいる相手をすり抜けず、片方の前足が正面から当たる
##  air   足が離れている間 [踏み切り, 着地] / spin 宙で体の向きを変える間 / reach 伸び縮みの範囲(m)
##  pivots 足を軸にした向き直り [軸の足, 始め, 終わり, 回してよい角度]。片足が浮いている間だけ回す
##  ring  光輪を飛ばす技。aim この時刻に行き先が決まる / spot 動作のままなら輪の中心がいちばん遠くへ行く距離
##  hits  触れて当たる間 {span, edges, damage}。1つの行につき1回まで
##  ghost 機体の壁を外す間 / steady よろけない間 / through カメラを振り向かせない間
const LIMB := {
    # 線は [関節, 端, 端, 太さ]。左の値で、右は左右を返す。部品の表面に合わせてある
    "halo_fore": [["Claw", Vector3(-0.17, -0.09, 0.22), Vector3(0.17, -0.08, 0.22), 0.27], ["Paw", Vector3(-0.10, 0.10, 0.12), Vector3(0.12, 0.05, 0.10), 0.32],
        ["Forearm", Vector3(-0.01, -0.79, 0.63), Vector3(0.02, -0.12, -0.05), 0.32]],
    "halo_hind": [["Foot", Vector3(0.0, -0.18, -0.20), Vector3(0.0, -0.03, 0.45), 0.32], ["Shin", Vector3(0.0, -0.29, -1.0), Vector3(0.0, -0.11, -0.09), 0.26]],
    "blade": [["Blade", Vector3(0.06, 0.48, -0.60), Vector3(0.46, -0.88, 0.98), 0.17]],
    "blade_arm": [["Forearm", Vector3(0.01, -0.05, 0.05), Vector3(0.25, -0.72, 0.45), 0.17], ["Hand", Vector3(0.03, -0.30, 0.31), Vector3(0.01, 0.05, -0.03), 0.18]],
    "kick": [["Toe", Vector3(0.05, 0.02, -0.15), Vector3(-0.05, -0.02, 0.32), 0.28], ["Foot", Vector3(0.03, -0.15, -0.15), Vector3(0.04, -0.27, 0.48), 0.29],
        ["Shin", Vector3(-0.16, 0.09, -0.31), Vector3(-0.04, -0.60, -1.70), 0.28]],
}
const HALO_HEAD := [["Head", Vector3(-0.03, -0.40, 0.37), Vector3(0.0, 0.30, 0.05), 0.38]]
const BLADE_BUST := [["Head", Vector3(0.0, -0.36, 0.66), Vector3(0.0, 0.33, 0.12), 0.36], ["Chest", Vector3(0.0, 0.06, 0.55), Vector3(0.0, -0.05, 0.05), 0.48]]

const KINDS := {
    "halo": {
        "name": "ヘイローラビット", "code": "HALO RABBIT", "model": "HALO_RABBIT", "clips": ["Attack_LeapPress", "Attack_HaloDash", "Attack_HaloThrow"],
        "half": Vector3(1.40, 2.2, 2.25), "aim": Vector3(0.0, 2.8, 0.7), "mark": Vector3(2.0, 1.0, 2.7), "entry": -16.0,
        "near": 7.2, "close": 4.2,
        # 走る動作の中で、4本とも床から離れている間(1周を1とする)。向きはこの間だけ変える
        "airy": [Vector2(0.31, 0.46), Vector2(0.79, 1.0)], "start": 0.80,
        "blackout": [[0.10, 1.0], [0.20, 0.35], [0.45, 0.95], [1.55, 0.9], [1.70, 0.25], [1.95, 0.75], [2.20, 0.30], [2.90, 0.03]],
        "moves": {
            "前足の踏みつけ": {"clip": "Attack_LeapPress", "range": Vector2(2.4, 12.5), "gap": 0.9, "weight": 1.0, "rest": 0.55, "lead": 0.35,
                "spot": 9.6, "air": Vector2(0.92, 1.68), "spin": Vector2(0.94, 1.50), "reach": Vector2(-6.4, 3.2),
                "ghost": Vector2(0.92, 1.80), "steady": Vector2(0.86, 1.76), "through": Vector2(0.98, 1.62),
                "hits": [{"span": Vector2(1.46, 1.74), "edges": ["halo_fore:LR", "head"], "damage": 38}]},
            "光輪の突進": {"clip": "Attack_HaloDash", "range": Vector2(5.4, 12.2), "gap": 0.6, "weight": 1.0, "rest": 0.6, "lead": 0.25,
                "spot": 7.2, "off": 0.42, "air": Vector2(1.08, 1.64), "spin": Vector2(1.08, 1.32), "reach": Vector2(-2.6, 5.0),
                "ghost": Vector2(1.04, 2.05), "steady": Vector2(1.0, 1.95), "through": Vector2(1.10, 1.95),
                "hits": [{"span": Vector2(1.18, 1.86), "edges": ["halo_fore:LR", "halo_hind:LR", "head"], "damage": 36}]},
            "光輪投げ": {"clip": "Attack_HaloThrow", "range": Vector2(5.6, 15.0), "gap": 0.45, "weight": 1.0, "rest": 0.5, "lead": 0.40, "chase": 0.65,
                "ring": {"aim": 1.06, "spot": 11.0, "out": Vector2(0.45, 1.6)},
                "hits": [{"span": Vector2(1.22, 2.30), "edges": ["ring"], "damage": 32}]},
        },
        "steps": {
            "Move": [[0.01, "Foot_L", 0.5, -0.5], [0.42, "Paw_R", 0.5, -0.2], [0.48, "Paw_L", 0.5, -0.2]],
            "Turn": [[0.02, "Paw_R", 0.25, 0.0], [0.52, "Paw_L", 0.25, 0.0]], "TurnR": [[0.02, "Paw_L", 0.25, 0.0], [0.52, "Paw_R", 0.25, 0.0]],
            "Back": [[0.40, "Foot_L", 0.6, 0.6], [0.84, "Foot_L", 0.7, -0.5], [0.85, "Foot_R", 0.7, -0.5], [0.92, "Paw_R", 0.6, -0.4]],
            "Attack_LeapPress": [[0.99, "Foot_L", 0.9, -1.0], [0.99, "Foot_R", 0.9, -1.0], [1.65, "Paw_L", 1.5, 0.5], [1.65, "Paw_R", 1.5, 0.5], [1.75, "Foot_L", 0.8, 0.3], [1.76, "Foot_R", 0.8, 0.3]],
            "Attack_HaloDash": [[1.13, "Foot_L", 1.0, -1.0], [1.13, "Foot_R", 1.0, -1.0], [1.66, "Paw_L", 0.9, 0.9], [1.70, "Paw_R", 0.9, 0.9], [1.78, "Paw_L", 0.7, 0.8], [1.84, "Foot_L", 0.9, 0.9],
                [1.88, "Foot_R", 0.9, 0.9], [1.94, "Paw_R", 0.5, 0.6]],
            "Attack_HaloThrow": [[1.12, "Paw_L", 0.5, -0.3], [1.12, "Paw_R", 0.5, -0.3], [3.20, "Foot_L", 0.4, -0.3]],
            "Intro_Boot": [[3.32, "Paw_L", 1.1, 0.3], [3.36, "Paw_R", 1.1, 0.3]],
            "Defeat": [[1.80, "Paw_L", 0.5, 0.0], [2.75, "Chest", 1.5, 0.3], [2.80, "Halo", 1.2, 0.0]],
        }},
    "blade": {
        "name": "リッパーラビット", "code": "RIPPER RABBIT", "model": "BLADE_RABBIT", "clips": ["Attack_BladeCross", "Attack_JumpKick", "Attack_JetRush"],
        "half": Vector3(1.30, 2.2, 1.35), "aim": Vector3(0.0, 2.8, 0.6), "mark": Vector3(1.8, 1.0, 1.9), "entry": -16.0,
        "near": 6.2, "close": 3.6,
        "airy": [Vector2(0.37, 0.49), Vector2(0.87, 0.99)], "start": 0.88,
        "blackout": [[0.10, 1.0], [0.18, 0.35], [0.42, 0.95], [1.95, 0.85], [2.05, 0.25], [2.30, 0.70], [2.90, 0.45], [3.24, 0.12], [3.60, 0.03]],
        "ports": [["Core", Vector3(0.0, 0.90, -1.44), Vector3(0.0, 0.55, -0.84), 0.30], ["Core", Vector3(0.0, -0.62, -1.56), Vector3(0.0, -0.38, -0.92), 0.30]],
        "moves": {
            "菱刃の三連斬り": {"clip": "Attack_BladeCross", "range": Vector2(3.6, 6.4), "gap": 0.6, "weight": 2.2, "rest": 0.5, "lead": 0.22,
                "pivots": [["Toe_L", 0.40, 0.68, 0.55], ["Toe_R", 0.86, 1.14, 0.40], ["Toe_L", 1.32, 1.60, 0.40]],
                "hits": [{"span": Vector2(0.71, 0.88), "edges": ["blade:R", "blade_arm:R"], "damage": 16}, {"span": Vector2(1.15, 1.35), "edges": ["blade:L", "blade_arm:L"], "damage": 16},
                    {"span": Vector2(1.655, 1.81), "edges": ["blade:LR", "blade_arm:LR"], "damage": 26}]},
            "跳び蹴り": {"clip": "Attack_JumpKick", "range": Vector2(1.8, 12.0), "gap": 0.9, "weight": 0.9, "rest": 0.55, "lead": 0.32,
                "spot": 8.9, "air": Vector2(0.62, 1.33), "spin": Vector2(0.64, 1.06), "reach": Vector2(-6.6, 3.6),
                "ghost": Vector2(0.60, 1.60), "steady": Vector2(0.56, 1.45), "through": Vector2(0.66, 1.36),
                "hits": [{"span": Vector2(1.04, 1.32), "edges": ["kick:L"], "damage": 36}]},
            "噴射の突進": {"clip": "Attack_JetRush", "range": Vector2(7.0, 20.0), "gap": 0.6, "weight": 1.0, "rest": 0.6, "lead": 0.30, "chase": 0.80,
                "spot": 14.2, "air": Vector2(1.06, 1.86), "spin": Vector2(1.08, 1.34), "reach": Vector2(-7.2, 4.5),
                "ghost": Vector2(1.04, 2.10), "steady": Vector2(1.0, 1.95), "through": Vector2(1.10, 1.92),
                "hits": [{"span": Vector2(1.18, 1.98), "edges": ["blade:LR", "blade_arm:LR", "bust"], "damage": 36}]},
        },
        "jets": {"Attack_JetRush": [[0.40, 0.0], [0.90, 0.14], [1.03, 0.30], [1.08, 1.0], [1.55, 0.95], [1.70, 0.0]], "Attack_JumpKick": [[0.52, 0.0], [0.62, 0.65], [0.90, 0.45], [1.05, 0.7], [1.28, 0.0]],
            "Intro_Boot": [[2.70, 0.0], [2.85, 0.35], [3.20, 0.0]]},
        "steps": {
            "Move": [[0.02, "Toe_L", 0.5, -0.5], [0.42, "Toe_R", 0.5, -0.5]],
            "Turn": [[0.04, "Toe_L", 0.25, 0.0], [0.54, "Toe_R", 0.25, 0.0]], "TurnR": [[0.04, "Toe_R", 0.25, 0.0], [0.54, "Toe_L", 0.25, 0.0]],
            "Back": [[0.32, "Toe_L", 0.6, 0.6], [0.78, "Toe_L", 0.7, -0.5], [0.84, "Toe_R", 0.7, -0.5]],
            "Attack_BladeCross": [[0.76, "Toe_R", 0.6, 0.4], [1.16, "Toe_L", 0.6, 0.4], [1.66, "Toe_R", 0.8, 0.5], [2.38, "Toe_L", 0.3, 0.0], [2.85, "Toe_R", 0.3, 0.0]],
            "Attack_JumpKick": [[0.62, "Toe_L", 0.8, -1.0], [0.64, "Toe_R", 0.8, -1.0], [1.36, "Toe_R", 1.2, 0.6], [1.42, "Toe_L", 1.0, 0.6]],
            "Attack_JetRush": [[1.06, "Toe_L", 1.0, -1.0], [1.10, "Toe_R", 1.0, -1.0], [1.80, "Toe_L", 0.9, 0.9], [1.87, "Toe_L", 0.7, 0.8], [1.92, "Toe_R", 0.9, 0.9]],
            "Intro_Boot": [[3.32, "Toe_L", 0.5, 0.0], [3.32, "Toe_R", 0.5, 0.0]],
            "Defeat": [[2.02, "Shin_R", 1.1, 0.2], [3.24, "Hand_L", 0.7, 0.2], [3.30, "Hand_R", 0.7, 0.2]],
        }},
}
