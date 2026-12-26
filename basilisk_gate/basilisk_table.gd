extends RefCounted
## 機械の蛇人バジリスクの表。名前、体の大きさ、技の時間割、当たる部品の線をここだけで決める。
## 時刻と部品の線は、GLBの動作と形から計算して書き出した値。溜めも余韻も動作の中にあり、ここでは止めない。
##
##  range 選ぶ間合い(機体の中心から) / gap 選んでよい向きのずれ / weight 選ばれやすさ / rest 次までの間 / lead 技を選ぶ時に、相手の何秒先の居場所で間合いを見るか
##  aim   この時刻を過ぎたら、もう狙いを変えない / pivots とぐろごと向きを直してよい間 [始め, 終わり, 回してよい角度]
##  rush  突っ込む間 / spot 動作のままなら切っ先が当たる距離 / reach その間に伸び縮みさせてよい長さ(m)
##  hits  触れて当たる間 {span, parts, damage}。1つの行につき1回まで。trail は残光を引く [関節, 内, 外]
##  ghost 機体の壁を外す間 / steady よろけない間 / through カメラを振り向かせない間
const NAME := "バジリスク"
const CODE := "BASILISK"
## 体の大きさの半分(とぐろの広がり)、狙われる所、床の影、始めの位置
const HALF := Vector3(0.95, 2.2, 0.95)
const AIM := Vector3(0.0, 2.6, 0.2)
const MARK := Vector3(1.45, 1.0, 1.45)
const ENTRY := -16.0
const CLIPS := ["Fang_Thrust", "Triple_Thrust", "Shield_Bash", "Tail_Reap", "Hood_Drop", "Serpent_Rush"]
const MOVES := {
    "牙突き": {
        "clip": "Fang_Thrust", "range": Vector2(3.0, 6.4), "gap": 0.42, "weight": 1.3, "rest": 0.5, "lead": 0.7, "aim": 0.98, "pivots": [[0.12, 0.96, 0.55]], "steady": Vector2(1.0, 1.3),
        "hits": [{"span": Vector2(1.07, 1.24), "parts": ["Rapier"], "damage": 30, "trail": [["Rapier", Vector3(0.0, -0.9, 0.0), Vector3(0.0, -2.572, 0.0)]]}]},
    "三連突き": {
        "clip": "Triple_Thrust", "range": Vector2(2.2, 5.2), "gap": 0.42, "weight": 1.2, "rest": 0.55, "lead": 0.6, "aim": 1.76, "pivots": [[0.12, 0.72, 0.5], [0.95, 1.20, 0.16], [1.45, 1.76, 0.35]],
        "hits": [{"span": Vector2(0.79, 0.94), "parts": ["Rapier"], "damage": 14, "trail": [["Rapier", Vector3(0.0, -0.9, 0.0), Vector3(0.0, -2.572, 0.0)]]},
            {"span": Vector2(1.23, 1.38), "parts": ["Rapier"], "damage": 14, "trail": [["Rapier", Vector3(0.0, -0.9, 0.0), Vector3(0.0, -2.572, 0.0)]]},
            {"span": Vector2(1.86, 2.02), "parts": ["Rapier"], "damage": 24, "trail": [["Rapier", Vector3(0.0, -0.9, 0.0), Vector3(0.0, -2.572, 0.0)]]}]},
    "盾打ち": {
        "clip": "Shield_Bash", "range": Vector2(0.0, 3.0), "gap": 0.5, "weight": 1.4, "rest": 0.45, "lead": 0.5, "aim": 0.8, "pivots": [[0.12, 0.78, 0.6]],
        "hits": [{"span": Vector2(0.87, 1.08), "parts": ["Shield"], "damage": 24}]},
    "尾の薙ぎ": {
        "clip": "Tail_Reap", "range": Vector2(0.0, 4.4), "gap": 3.2, "weight": 0.9, "rest": 0.6, "lead": 0.4, "aim": 0.95,
        "hits": [{"span": Vector2(1.12, 1.86), "parts": TAIL, "damage": 28, "trail": [["TailTip", Vector3(0.0, 0.5, 0.0), Vector3(0.0, -0.221, 0.0)]]}]},
    "鎌首落とし": {
        "clip": "Hood_Drop", "range": Vector2(3.2, 4.8), "gap": 0.42, "weight": 1.1, "rest": 0.6, "lead": 0.8, "aim": 1.3, "pivots": [[0.12, 1.28, 0.6]], "steady": Vector2(1.30, 1.75),
        "hits": [{"span": Vector2(1.40, 1.62), "parts": ["Rapier"], "damage": 34, "trail": [["Rapier", Vector3(0.0, -0.9, 0.0), Vector3(0.0, -2.572, 0.0)]]}]},
    "蛇行突進": {
        "clip": "Serpent_Rush", "range": Vector2(6.0, 13.0), "gap": 0.34, "weight": 1.5, "rest": 0.6, "lead": 0.9, "aim": 0.98, "pivots": [[0.12, 0.96, 0.45], [1.02, 1.30, 0.20]], "rush": Vector2(1.0, 1.72), "spot": 8.4, "reach": Vector2(-2.4, 4.2), "ghost": Vector2(1.0, 2.1), "steady": Vector2(0.98, 2.0), "through": Vector2(1.0, 2.2),
        "hits": [{"span": Vector2(1.05, 1.56), "parts": ["Shield"], "damage": 18},
            {"span": Vector2(1.57, 1.78), "parts": ["Rapier"], "damage": 30, "trail": [["Rapier", Vector3(0.0, -0.9, 0.0), Vector3(0.0, -2.572, 0.0)]]}]},
}
const TAIL := ["Coil_09", "Coil_10", "Coil_11", "Coil_12", "Coil_13", "Coil_14", "Tail_01", "Tail_02", "Tail_03", "Tail_04", "Tail_05", "Tail_06", "Tail_07", "Tail_08", "Tail_09", "Tail_10", "TailTip"]
## 土ぼこり [時刻, 関節, 強さ(1以上は床が割れて破片が飛ぶ), 流れる向き, 関節の中の位置]
const DUST := {
    "Fang_Thrust": [[1.10, "Coil_10", 0.45, -0.5, Vector3.ZERO]],
    "Triple_Thrust": [[0.84, "Coil_11", 0.35, -0.4, Vector3.ZERO], [1.90, "Coil_10", 0.45, -0.5, Vector3.ZERO]],
    "Shield_Bash": [[0.94, "Coil_10", 0.42, -0.4, Vector3.ZERO]],
    "Tail_Reap": [[1.20, "Tail_01", 0.45, 0.0, Vector3.ZERO], [1.50, "Tail_01", 0.45, 0.0, Vector3.ZERO], [1.80, "Tail_01", 0.40, 0.0, Vector3.ZERO]],
    "Hood_Drop": [[1.53, "Rapier", 1.15, 0.3, Vector3(0.0, -2.572, 0.0)]],
    "Serpent_Rush": [[1.08, "Coil_10", 0.5, -0.8, Vector3.ZERO], [1.25, "Coil_06", 0.5, -0.8, Vector3.ZERO], [1.42, "Coil_04", 0.5, -0.8, Vector3.ZERO], [1.60, "Coil_04", 0.5, -0.8, Vector3.ZERO]],
    "Defeat": [[1.67, "Chest", 1.30, 0.3, Vector3.ZERO], [2.05, "Shield", 0.5, 0.2, Vector3.ZERO]],
}
## 撃破で目と灯が消えていく明るさ
const BLACKOUT := [[0.1, 1.0], [0.2, 0.35], [0.45, 0.92], [1.6, 0.8], [1.8, 0.25], [2.2, 0.6], [2.8, 0.12], [3.4, 0.03]]
## 部品に沿う線 [端, 端, 太さ]
const LIMBS := {
    "Rapier": [[Vector3(0.0, -2.552, 0.0), Vector3(0.0, -0.35, 0.0), 0.035]],
    "Shield": [[Vector3(-0.229, -0.561, 0.18), Vector3(-0.229, 0.561, 0.18), 0.16], [Vector3(0.287, -0.715, 0.18), Vector3(0.287, 0.715, 0.18), 0.16], [Vector3(0.802, -0.561, 0.18), Vector3(0.802, 0.561, 0.18), 0.16]],
    "Coil_09": [[Vector3(0.0, 0.0, 0.0), Vector3(0.0, -0.307, 0.0), 0.14]],
    "Coil_10": [[Vector3(0.0, 0.0, 0.0), Vector3(0.0, -0.307, 0.0), 0.14]],
    "Coil_11": [[Vector3(0.0, 0.0, 0.0), Vector3(0.0, -0.307, 0.0), 0.13]],
    "Coil_12": [[Vector3(0.0, 0.0, 0.0), Vector3(0.0, -0.307, 0.0), 0.12]],
    "Coil_13": [[Vector3(0.0, 0.0, 0.0), Vector3(0.0, -0.307, 0.0), 0.11]],
    "Coil_14": [[Vector3(0.0, 0.0, 0.0), Vector3(0.0, -0.307, 0.0), 0.1]],
    "Tail_01": [[Vector3(0.0, 0.0, 0.0), Vector3(0.0, -0.154, 0.0), 0.075]],
    "Tail_02": [[Vector3(0.0, 0.0, 0.0), Vector3(0.0, -0.144, 0.0), 0.07]],
    "Tail_03": [[Vector3(0.0, 0.0, 0.0), Vector3(0.0, -0.139, 0.0), 0.065]],
    "Tail_04": [[Vector3(0.0, 0.0, 0.0), Vector3(0.0, -0.134, 0.0), 0.06]],
    "Tail_05": [[Vector3(0.0, 0.0, 0.0), Vector3(0.0, -0.13, 0.0), 0.054]],
    "Tail_06": [[Vector3(0.0, 0.0, 0.0), Vector3(0.0, -0.125, 0.0), 0.049]],
    "Tail_07": [[Vector3(0.0, 0.0, 0.0), Vector3(0.0, -0.11, 0.0), 0.043]],
    "Tail_08": [[Vector3(0.0, 0.0, 0.0), Vector3(0.0, -0.096, 0.0), 0.037]],
    "Tail_09": [[Vector3(0.0, 0.0, 0.0), Vector3(0.0, -0.086, 0.0), 0.031]],
    "Tail_10": [[Vector3(0.0, 0.0, 0.0), Vector3(0.0, -0.077, 0.0), 0.025]],
    "TailTip": [[Vector3(0.0, 0.0, 0.0), Vector3(0.0, -0.221, 0.0), 0.023]],
}
