extends RefCounted
## マリオンの大きさ、間合い、技の時間割、当たる部品の線をここだけで決める。
## 時刻・足の着き方・部品の線は、GLBの動作と形から計算した値。溜めも余韻も動作の中にあり、ここでは止めない。
##
##  range 選ぶ間合い(機体の中心から) / gap 選んでよい向きのずれ / weight 選ばれやすさ / rest 次までの間 / lead 技を選ぶ時に、相手の何秒先の居場所で間合いを見るか
##  aim   この時刻を過ぎたら、もう狙いを変えない / due 当たる時刻。走っている相手は、その頃の居場所を狙う
##  pivots 片足が浮いていて、向きを直してよい間 [軸の足, 始め, 終わり, 回してよい角度]
##  side  当たる所が正面からずれている分だけ、向きをずらす角度(左が正)
##  hits  触れて当たる間 {span, parts, damage}。1つの行につき1回まで。trail は振った部品の残光を引く [骨, 内, 外]
##  steady よろけない間
const NAME := "マリオン"
const CODE := "MARION"
const HP := 1200
## 体の壁の半分の大きさ、狙いを付ける点、影の大きさ、現れる所
const HALF := Vector3(0.85, 2.2, 0.75)
const AIM := Vector3(0.0, 3.2, 0.1)
const MARK := Vector3(1.4, 1.0, 1.3)
const ENTRY := -15.0
## 歩いて寄るのを止める距離
const NEAR := 3.0
const HAND_R := ["hand_R", "index1_R", "index2_R", "index3_R", "middle1_R", "middle2_R", "middle3_R", "ring3_R", "thumb2_R", "thumb3_R"]
const HAND_L := ["hand_L", "index1_L", "index2_L", "index3_L", "middle1_L", "middle2_L", "middle3_L", "ring3_L", "thumb2_L", "thumb3_L"]
const MOVES := {
    "吊り上げ拳の打ち下ろし": {
        "clip": "Attack_Drop", "range": Vector2(3.1, 4.1), "gap": 0.45, "side": -0.08, "weight": 1.0, "rest": 0.5, "lead": 0.6, "aim": 1.30, "due": 1.53,
        "pivots": [["foot_L", 0.70, 1.30, 0.70]],
        "hits": [{"span": Vector2(1.44, 1.63), "parts": HAND_R, "damage": 36}]},
    "長い袖の薙ぎ払い": {
        "clip": "Attack_Reap", "range": Vector2(2.7, 4.9), "gap": 0.8, "weight": 1.0, "rest": 0.5, "lead": 0.6, "aim": 1.28, "due": 1.62,
        "pivots": [["foot_L", 0.14, 0.31, 0.20], ["foot_R", 0.84, 1.28, 0.65]],
        "hits": [{"span": Vector2(1.46, 1.78), "parts": HAND_L + ["forearm_L"], "damage": 30, "trail": [["middle3_L", Vector3(0.0, 0.25, 0.0), Vector3(0.1, -0.13, 0.01)]]}]},
    "両手の挟み込み": {
        "clip": "Attack_Clap", "range": Vector2(3.4, 4.5), "gap": 0.45, "weight": 1.0, "rest": 0.5, "lead": 0.6, "aim": 1.24, "due": 1.53,
        "pivots": [["foot_L", 0.77, 1.24, 0.60]],
        "hits": [{"span": Vector2(1.40, 1.62), "parts": HAND_L + HAND_R + ["forearm_L", "forearm_R"], "damage": 34}]},
    "ヒールの突き蹴り": {
        "clip": "Attack_Heel", "range": Vector2(0.0, 4.2), "gap": 0.5, "weight": 1.1, "rest": 0.5, "lead": 0.5, "aim": 1.18, "due": 1.36,
        "pivots": [["foot_L", 0.20, 1.18, 0.85]],
        "hits": [{"span": Vector2(1.26, 1.60), "parts": ["foot_R", "shin_R"], "damage": 26, "trail": [["foot_R", Vector3(0.0, -0.2, -0.05), Vector3(0.0, -0.8, -0.25)]]},
            {"span": Vector2(1.80, 2.02), "parts": ["foot_R"], "damage": 24}]},
    "糸で飛ばす手": {
        "clip": "Attack_Cast", "range": Vector2(5.0, 10.0), "gap": 0.35, "side": -0.05, "weight": 1.2, "rest": 0.6, "lead": 0.5, "aim": 0.56, "due": 1.60, "steady": Vector2(1.40, 3.12),
        "pivots": [["foot_L", 0.10, 0.27, 0.30], ["foot_R", 0.37, 0.56, 0.32]],
        "hits": [{"span": Vector2(1.46, 1.80), "parts": HAND_R, "damage": 30}, {"span": Vector2(2.20, 3.00), "parts": HAND_R, "damage": 14}]},
    "飛び退き": {
        "clip": "Back", "range": Vector2(0.0, 2.9), "gap": 9.0, "weight": 0.5, "rest": 0.0, "lead": 0.0, "aim": 0.0, "due": 0.0},
}
## 靴底のつま先とかかとの先(足の骨から)
const TOE := Vector3(0.0, -0.80, 0.40)
const HEEL := Vector3(0.0, -0.80, -0.24)
## 歩きの中で片足だけで立っている間(1周を1とする)
const STANCE := [["foot_L", 0.13, 0.45], ["foot_R", 0.63, 0.955]]
## 足・手・膝が床に着く時刻と、土ぼこりの強さ。1以上は床を打つ [時刻, 骨, 強さ]
const STEPS := {
    "Walk": [[0.80, "foot_R", 0.45], [1.67, "foot_L", 0.45]],
    "Turn": [[0.45, "foot_L", 0.40], [0.97, "foot_R", 0.40]],
    "TurnR": [[0.45, "foot_R", 0.40], [0.97, "foot_L", 0.40]],
    "Back": [[0.53, "foot_R", 0.60], [0.68, "foot_L", 0.55], [1.40, "foot_R", 0.40]],
    "Attack_Drop": [[1.52, "foot_R", 0.55], [1.61, "middle3_R", 0.70], [3.03, "foot_L", 0.50], [3.30, "foot_R", 0.40]],
    "Attack_Reap": [[0.33, "foot_R", 0.45], [1.57, "foot_L", 0.55], [3.42, "foot_L", 0.45], [3.67, "foot_R", 0.40]],
    "Attack_Clap": [[1.52, "foot_R", 0.50], [3.30, "foot_L", 0.45], [3.45, "foot_R", 0.40]],
    "Attack_Heel": [[1.97, "foot_R", 1.25], [3.15, "foot_L", 0.50], [3.25, "foot_R", 0.40]],
    "Attack_Cast": [[0.30, "foot_R", 0.45], [0.58, "foot_L", 0.40], [1.60, "foot_L", 0.45], [1.70, "middle3_R", 1.05], [3.97, "foot_R", 0.45], [4.13, "foot_L", 0.40]],
    "Intro": [[1.90, "foot_L", 0.45]],
    "Defeat": [[0.88, "hand_L", 0.80], [1.30, "foot_R", 0.45], [1.60, "hand_R", 0.60], [1.68, "foot_L", 0.45]],
}
## 撃破で灯が消えていく [時刻, 明るさ]
const BLACKOUT := [[0.1, 1.0], [0.2, 0.35], [0.45, 0.92], [1.6, 0.8], [1.8, 0.25], [2.2, 0.6], [3.4, 0.45], [3.7, 0.12], [4.1, 0.03]]
## 部品に沿う線 [端, 端, 太さ]
const LIMBS := {
    "hand_L": [[Vector3(-0.070, -0.446, 0.234), Vector3(0.043, 0.126, -0.056), 0.164]],
    "index1_L": [[Vector3(-0.105, -0.207, 0.070), Vector3(0.010, 0.010, 0.015), 0.054]],
    "index2_L": [[Vector3(-0.108, -0.121, 0.039), Vector3(0.012, 0.009, 0.017), 0.049]],
    "index3_L": [[Vector3(-0.105, -0.101, 0.009), Vector3(0.011, 0.002, 0.019), 0.043]],
    "middle1_L": [[Vector3(-0.062, -0.245, 0.051), Vector3(0.015, 0.011, 0.014), 0.052]],
    "middle2_L": [[Vector3(-0.113, -0.160, 0.059), Vector3(0.015, 0.008, 0.014), 0.049]],
    "middle3_L": [[Vector3(-0.100, -0.132, 0.010), Vector3(0.015, 0.005, 0.017), 0.041]],
    "ring3_L": [[Vector3(-0.037, -0.112, 0.006), Vector3(0.013, 0.007, 0.015), 0.036]],
    "thumb2_L": [[Vector3(-0.128, -0.158, 0.094), Vector3(0.016, 0.013, 0.014), 0.051]],
    "thumb3_L": [[Vector3(-0.055, -0.216, 0.031), Vector3(0.009, 0.010, 0.018), 0.045]],
    "forearm_L": [[Vector3(0.043, 0.041, -0.011), Vector3(0.410, -1.048, 0.147), 0.342]],
    "hand_R": [[Vector3(0.070, -0.446, 0.234), Vector3(-0.043, 0.126, -0.056), 0.164]],
    "index1_R": [[Vector3(-0.010, 0.010, 0.015), Vector3(0.105, -0.207, 0.070), 0.054]],
    "index2_R": [[Vector3(-0.012, 0.009, 0.017), Vector3(0.108, -0.121, 0.039), 0.049]],
    "index3_R": [[Vector3(-0.011, 0.002, 0.019), Vector3(0.105, -0.101, 0.009), 0.043]],
    "middle1_R": [[Vector3(-0.015, 0.011, 0.014), Vector3(0.062, -0.245, 0.051), 0.052]],
    "middle2_R": [[Vector3(-0.015, 0.008, 0.014), Vector3(0.113, -0.160, 0.059), 0.049]],
    "middle3_R": [[Vector3(-0.015, 0.005, 0.017), Vector3(0.100, -0.132, 0.010), 0.041]],
    "ring3_R": [[Vector3(-0.013, 0.007, 0.015), Vector3(0.037, -0.112, 0.006), 0.036]],
    "thumb2_R": [[Vector3(-0.016, 0.013, 0.014), Vector3(0.128, -0.158, 0.094), 0.051]],
    "thumb3_R": [[Vector3(-0.009, 0.010, 0.018), Vector3(0.055, -0.216, 0.031), 0.045]],
    "forearm_R": [[Vector3(-0.410, -1.048, 0.147), Vector3(-0.043, 0.041, -0.011), 0.342]],
    "foot_R": [[Vector3(-0.002, -0.711, -0.234), Vector3(-0.002, -0.247, -0.234), 0.149], [Vector3(-0.031, -0.668, 0.112), Vector3(-0.034, -0.769, 0.437), 0.147], [Vector3(0.000, 0.000, 0.000), Vector3(0.000, -0.450, 0.120), 0.200]],
    "shin_R": [[Vector3(-0.164, -1.647, 0.048), Vector3(0.006, 0.119, -0.003), 0.265]],
}
