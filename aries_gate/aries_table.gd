extends RefCounted
## 半人半馬の騎士アリエスの表。名前、体の大きさ、技の時間割、当たる部品の線をここだけで決める。
## 時刻は、GLBの動作から読んだ値。溜めも余韻も動作の中にあり、ここでは止めない。
##
##  areas 立ち止まる相手に当たる場所。機体から見た四角(x 左が正, z 前が正, 幅, 奥行き)。この中にいる相手にだけ選ぶ
##  range 走って届かせる技の、選ぶ間合い(機体の中心から) / gap 選んでよい向きのずれ / weight 選ばれやすさ / rest 次までの間
##  lead  技を選ぶ時に、相手の何秒先の居場所で見るか / aims 上半身をひねって狙ってよい間。過ぎたら、もう狙いを変えない
##  run   突進。走り出しの動作の後に loop を何周か挟んで last で止まる。reach は止まる動作の角が届く距離、flee は逃げる分の先読み(秒)
##  hits  触れて当たる間 {spans(動作ごと), parts, damage}。1つの行につき1回まで。trail は残光を引く [関節, 内, 外]
##  ghost 機体の壁を外す間 / steady よろけない間 / through カメラを振り向かせない間。いずれも動作ごと
const NAME := "アリエス"
const CODE := "ARIES"
## 体の大きさの半分(四本の脚の広がり)、狙われる所、床の影、始めの位置
const HALF := Vector3(0.88, 2.0, 1.90)
const AIM := Vector3(0.0, 2.3, 0.8)
const MARK := Vector3(1.35, 1.0, 2.35)
const ENTRY := -16.0
const CLIPS := ["Slash", "Combo", "Thrust", "ShieldBash", "TailSweep", "Stomp", "ChargeReady", "Charge", "ChargeEnd"]
const EDGE := [["Sword", Vector3(0.0, 0.0, 1.0), Vector3(0.0, 0.0, 2.0)]]
const TAIL := ["Tail4", "Tail5", "Tail6", "Tail7", "Tail8", "TailBlade"]
const MOVES := {
    "横薙ぎ": {
        "clip": "Slash", "areas": [Rect2(-2.0, 2.0, 4.0, 1.6), Rect2(-1.0, 3.6, 2.0, 0.5), Rect2(-3.2, -0.6, 2.0, 2.6), Rect2(1.2, 1.5, 1.1, 0.5)], "weight": 1.2, "rest": 0.5, "lead": 0.55, "aims": [Vector2(0.0, 0.72)],
        "hits": [{"spans": {"Slash": Vector2(0.77, 0.98)}, "parts": ["Sword"], "damage": 26, "trail": EDGE}]},
    "二連撃": {
        "clip": "Combo", "areas": [Rect2(-1.8, 2.0, 3.6, 1.6), Rect2(-1.1, 3.6, 2.2, 0.8)], "weight": 1.1, "rest": 0.6, "lead": 0.55, "aims": [Vector2(0.0, 0.72), Vector2(1.0, 1.28)],
        "hits": [{"spans": {"Combo": Vector2(0.78, 0.94)}, "parts": ["Sword"], "damage": 16, "trail": EDGE},
            {"spans": {"Combo": Vector2(1.34, 1.51)}, "parts": ["Sword"], "damage": 24, "trail": EDGE}]},
    "突進突き": {
        "clip": "Thrust", "areas": [Rect2(-1.1, 3.6, 2.2, 2.1)], "weight": 1.4, "rest": 0.55, "lead": 0.7, "aims": [Vector2(0.0, 0.77)],
        "steady": {"Thrust": Vector2(0.80, 1.02)},
        "hits": [{"spans": {"Thrust": Vector2(0.80, 1.06)}, "parts": ["Sword"], "damage": 30, "trail": EDGE}]},
    "盾打ち": {
        "clip": "ShieldBash", "areas": [Rect2(-0.9, 2.0, 2.0, 1.5), Rect2(1.1, 0.0, 0.55, 2.6)], "weight": 1.2, "rest": 0.45, "lead": 0.45, "aims": [Vector2(0.0, 0.62)],
        "hits": [{"spans": {"ShieldBash": Vector2(0.64, 0.86)}, "parts": ["Shield"], "damage": 22}]},
    "尾の薙ぎ払い": {
        "clip": "TailSweep", "areas": [Rect2(-2.0, -2.5, 4.0, 1.5), Rect2(-1.1, -2.95, 2.2, 0.45)], "weight": 1.5, "rest": 0.4, "lead": 0.4,
        "hits": [{"spans": {"TailSweep": Vector2(0.77, 0.99)}, "parts": TAIL, "damage": 26, "trail": [["TailBlade", Vector3(0.0, 0.0, 0.05), Vector3(0.0, -0.55, 0.08)]]}]},
    "踏みつけ": {
        "clip": "Stomp", "areas": [Rect2(-0.8, 2.0, 1.4, 0.75)], "weight": 1.1, "rest": 0.6, "lead": 0.6,
        "steady": {"Stomp": Vector2(0.40, 1.12)}, "ghost": {"Stomp": Vector2(0.95, 1.15)},
        "hits": [{"spans": {"Stomp": Vector2(0.93, 1.07)}, "parts": ["ForeHoof_L", "ForeHoof_R", "ForeKnee_L", "ForeKnee_R"], "damage": 34}]},
    "突進": {
        "clip": "ChargeReady", "range": Vector2(5.4, 17.0), "gap": 0.16, "weight": 1.3, "rest": 0.6, "lead": 1.4,
        "run": {"from": 1.02, "loop": "Charge", "last": "ChargeEnd", "reach": 5.3, "flee": 0.7, "most": 4},
        "ghost": {"ChargeReady": Vector2(1.02, 9.0), "Charge": Vector2(0.0, 9.0), "ChargeEnd": Vector2(0.0, 0.90)},
        "steady": {"ChargeReady": Vector2(1.0, 9.0), "Charge": Vector2(0.0, 9.0), "ChargeEnd": Vector2(0.0, 0.85)},
        "through": {"ChargeReady": Vector2(1.05, 9.0), "Charge": Vector2(0.0, 9.0), "ChargeEnd": Vector2(0.0, 1.0)},
        "hits": [{"spans": {"ChargeReady": Vector2(1.05, 9.0), "Charge": Vector2(0.0, 9.0), "ChargeEnd": Vector2(0.0, 0.40)},
                "parts": ["Shield", "Fore", "ForeKnee_L", "ForeKnee_R", "ForeHoof_L", "ForeHoof_R"], "damage": 20},
            {"spans": {"ChargeEnd": Vector2(0.44, 0.78)}, "parts": ["Head", "Shield"], "damage": 30}]},
}
## 向きを変えても蹄が滑らない間。床に着いている足が1本ならその蹄を軸に、宙にいるなら("")その場で回す
const LOOSE := {
    "ChargeReady": [[1.23, 1.28, "ForeHoof_L"], [1.38, 1.43, "ForeHoof_R"], [1.44, 9.0, ""]],
    "Charge": [[0.0, 0.05, "HindHoof_L"], [0.15, 0.20, "HindHoof_R"], [0.21, 0.26, "ForeHoof_L"], [0.36, 0.42, "ForeHoof_R"], [0.43, 9.0, ""]],
    "ChargeEnd": [[0.0, 0.05, "HindHoof_L"], [0.15, 0.18, "HindHoof_R"], [0.21, 0.26, "ForeHoof_L"]],
}
## 蹄が床をこすってよい間 [蹄, 始め, 終わり]。前脚で地面をかく構えと、膝をついて崩れる所
const SCRAPE := {
    "ChargeReady": [["ForeHoof_R", 0.32, 0.48], ["ForeHoof_R", 0.64, 0.80]],
    "Down": [["ForeHoof_L", 0.94, 9.0], ["ForeHoof_R", 0.96, 9.0]],
}
## 土ぼこり [時刻, 関節, 強さ(1以上は床が割れて破片が飛ぶ), 流れる向き]。歩きと足踏みは、1周の中の時刻
const DUST := {
    "Walk": [[0.02, "HindHoof_L", 0.22, -0.2], [0.25, "ForeHoof_L", 0.24, -0.2], [0.50, "HindHoof_R", 0.22, -0.2], [0.75, "ForeHoof_R", 0.24, -0.2]],
    "Back": [[0.22, "ForeHoof_R", 0.22, 0.2], [0.54, "HindHoof_L", 0.22, 0.2], [0.80, "ForeHoof_L", 0.22, 0.2]],
    "TurnL": [[0.02, "HindHoof_L", 0.2, 0.0], [0.25, "ForeHoof_L", 0.2, 0.0], [0.50, "HindHoof_R", 0.2, 0.0], [0.75, "ForeHoof_R", 0.2, 0.0]],
    "TurnR": [[0.02, "HindHoof_L", 0.2, 0.0], [0.25, "ForeHoof_L", 0.2, 0.0], [0.50, "HindHoof_R", 0.2, 0.0], [0.75, "ForeHoof_R", 0.2, 0.0]],
    "Slash": [[0.85, "ForeHoof_L", 0.5, 0.4], [0.96, "HindHoof_R", 0.3, 0.0], [1.06, "HindHoof_L", 0.3, 0.0]],
    "Combo": [[0.85, "ForeHoof_R", 0.5, 0.4], [0.92, "HindHoof_L", 0.3, 0.0], [1.45, "ForeHoof_L", 0.5, 0.4], [1.58, "HindHoof_R", 0.3, 0.0]],
    "Thrust": [[0.81, "HindHoof_L", 0.6, -0.9], [0.81, "HindHoof_R", 0.6, -0.9], [0.97, "ForeHoof_R", 0.8, 0.8], [1.03, "ForeHoof_L", 0.7, 0.8], [1.05, "HindHoof_R", 0.5, 0.4]],
    "ShieldBash": [[0.75, "ForeHoof_R", 0.6, 0.5], [0.82, "HindHoof_L", 0.3, 0.2], [0.92, "ForeHoof_L", 0.4, 0.3]],
    "TailSweep": [[0.31, "HindHoof_R", 0.3, 0.0], [0.90, "HindHoof_L", 0.3, 0.0]],
    "Stomp": [[1.05, "ForeHoof_R", 1.30, 0.3], [1.06, "ForeHoof_L", 1.30, 0.3]],
    "ChargeReady": [[0.20, "ForeHoof_L", 0.4, -0.9], [0.33, "ForeHoof_R", 0.4, -0.9], [0.55, "ForeHoof_R", 0.45, -0.9], [1.05, "HindHoof_L", 0.7, -1.0], [1.18, "HindHoof_R", 0.7, -1.0], [1.23, "ForeHoof_L", 0.6, -0.8], [1.30, "ForeHoof_R", 0.6, -0.8]],
    "Charge": [[0.03, "HindHoof_L", 0.6, -0.9], [0.08, "HindHoof_R", 0.6, -0.9], [0.22, "ForeHoof_L", 0.6, -0.8], [0.27, "ForeHoof_R", 0.6, -0.8]],
    "ChargeEnd": [[0.03, "HindHoof_L", 0.6, -0.9], [0.22, "ForeHoof_L", 0.7, 0.8], [0.27, "ForeHoof_R", 0.7, 0.8], [0.52, "ForeHoof_L", 0.9, 1.0], [0.58, "ForeHoof_R", 0.9, 1.0], [0.65, "HindHoof_L", 0.6, 0.8], [0.71, "HindHoof_R", 0.6, 0.8]],
    "Intro": [[1.94, "ForeHoof_L", 1.10, 0.3], [1.97, "ForeHoof_R", 1.10, 0.3]],
}
## 撃破で目と灯が消えていく明るさ
const BLACKOUT := [[0.1, 1.0], [0.2, 0.35], [0.45, 0.92], [1.5, 0.8], [1.7, 0.25], [2.1, 0.6], [2.6, 0.12], [3.2, 0.03]]
## 部品に沿う線 [端, 端, 太さ]。関節の座標
const LIMBS := {
    "Sword": [[Vector3(0.0, 0.17, 0.30), Vector3(0.0, 0.17, 1.05), 0.07], [Vector3(0.0, -0.17, 0.30), Vector3(0.0, -0.17, 1.05), 0.07], [Vector3(0.0, 0.0, 0.9), Vector3(0.0, 0.0, 2.0), 0.06]],
    "Shield": [[Vector3(0.24, 0.0, -1.50), Vector3(0.24, 0.0, 1.0), 0.14], [Vector3(0.24, -0.34, -0.60), Vector3(0.24, -0.34, 0.70), 0.18], [Vector3(0.24, 0.34, -0.60), Vector3(0.24, 0.34, 0.70), 0.18]],
    "Head": [[Vector3(0.25, 0.16, 0.12), Vector3(0.53, 0.24, -0.16), 0.11], [Vector3(0.53, 0.24, -0.16), Vector3(0.65, -0.09, -0.20), 0.10], [Vector3(0.65, -0.09, -0.20), Vector3(0.51, -0.40, 0.10), 0.10],
        [Vector3(-0.25, 0.16, 0.12), Vector3(-0.53, 0.24, -0.16), 0.11], [Vector3(-0.53, 0.24, -0.16), Vector3(-0.65, -0.09, -0.20), 0.10], [Vector3(-0.65, -0.09, -0.20), Vector3(-0.51, -0.40, 0.10), 0.10],
        [Vector3(0.0, 0.45, 0.10), Vector3(0.0, -0.22, 0.32), 0.15]],
    "Fore": [[Vector3(0.0, -0.45, 0.70), Vector3(0.0, 0.25, 0.80), 0.24]],
    "ForeKnee_L": [[Vector3(0.0, 0.10, 0.14), Vector3(0.0, -0.62, 0.14), 0.20]],
    "ForeKnee_R": [[Vector3(0.0, 0.10, 0.14), Vector3(0.0, -0.62, 0.14), 0.20]],
    "ForeHoof_L": [[Vector3(0.0, -0.10, -0.12), Vector3(0.0, -0.12, 0.28), 0.17]],
    "ForeHoof_R": [[Vector3(0.0, -0.10, -0.12), Vector3(0.0, -0.12, 0.28), 0.17]],
    "Tail4": [[Vector3.ZERO, Vector3(0.0, -0.05, -0.25), 0.13]],
    "Tail5": [[Vector3.ZERO, Vector3(0.0, -0.11, -0.24), 0.12]],
    "Tail6": [[Vector3.ZERO, Vector3(0.0, -0.18, -0.21), 0.11]],
    "Tail7": [[Vector3.ZERO, Vector3(0.0, -0.22, -0.15), 0.10]],
    "Tail8": [[Vector3.ZERO, Vector3(0.0, -0.25, -0.06), 0.09]],
    "TailBlade": [[Vector3(0.0, 0.0, 0.05), Vector3(0.0, -0.53, 0.08), 0.06]],
}
