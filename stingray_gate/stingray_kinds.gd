extends RefCounted
## スティングレイの表。項目の意味は walker_gate/walker_kinds.gd と taran_gate/taran_kinds.gd と同じ。この表で増えた項目は次のとおり。
##  keep   保つ間合い(近い方, 遠い方)。技を出せないまま待つと、close まで寄る
##  home   空から相手の真上へ動く間と、その速さの上限 {span, speed}。span を過ぎたら、もう追わない
##  press  床を打つ四角 {span 当たる間, at 機体から見た中心, half 半分の大きさ, damage, ground 床の絵(belly / tail)}
##  creep  照射しながら向きを変えてよい速さ(rad/秒)
##  blow   受けた相手が吹っ飛ぶ技(体の下に押さえ込んだままにしない)
##  aside  吹っ飛ぶ向きを、突っ込む線の斜め外にする
##  marks  床に着く物 [動作の秒, 種類]
const KINDS := {
    "stingray": {
        "name": "スティングレイ", "code": "STINGRAY", "model": "STINGRAY",
        "clips": ["Tail_Thrust", "Tail_Slam", "Tail_Spin", "Glide_Ram", "Mouth_Beam", "Spike_Volley", "Dive_Press"],
        "half": Vector3(1.35, 2.6, 1.9), "aim": Vector3(0.0, 2.7, 0.5), "mark": Vector3(2.65, 1.0, 1.95), "entry": -15.0,
        "frame": Vector3(3.7, 5.3, 2.6),
        "near": 5.0, "close": 3.6, "shy": 0.0, "keep": Vector2(4.8, 8.2), "twist": Vector2.ZERO, "arms": [], "mount": 0.0,
        "jets": {
            "lift": [["Wing1_L", Vector3(0.66, -0.20, 0.18), Vector3(0.0, -1.0, 0.0), 0.17], ["Wing1_R", Vector3(-0.66, -0.20, 0.18), Vector3(0.0, -1.0, 0.0), 0.17]],
            "tail": [["Nozzle_L", Vector3(0.0, 0.0, -0.56), Vector3(0.0, 0.0, -1.0), 0.13], ["Nozzle_R", Vector3(0.0, 0.0, -0.56), Vector3(0.0, 0.0, -1.0), 0.13]]},
        "moves": {
            "滑空突進": {
                "clip": "Glide_Ram", "blow": true, "aside": true, "range": Vector2(6.5, 21.0), "gap": 0.7, "weight": 1.2, "rest": 0.7, "lead": 0.7, "aim": 1.06, "due": 1.60,
                "pivots": [["", 0.20, 1.06, 1.1]], "air": [Vector2(1.20, 1.95)], "spot": 9.2, "reach": Vector2(-2.5, 9.0), "bend": 0.0,
                "ghost": Vector2(1.15, 2.9), "steady": Vector2(1.10, 2.3), "through": Vector2(1.12, 3.0),
                "hits": [{"span": Vector2(1.20, 2.08), "parts": ["Body", "Head", "Wing1_L", "Wing1_R"], "damage": 34}],
                "jets": {"lift": [[0.0, 0.5], [0.6, 1.1], [1.0, 0.9], [1.2, 0.2], [2.0, 0.2], [2.5, 1.2], [3.4, 0.5]], "tail": [[0.0, 0.0], [0.7, 0.25], [1.05, 0.4], [1.17, 1.7], [1.9, 1.5], [2.1, 0.1], [2.6, 0.7], [3.3, 0.0]]}},
            "尾の槍・二段突き": {
                "clip": "Tail_Thrust", "range": Vector2(0.9, 7.6), "gap": 0.75, "weight": 1.5, "rest": 0.8, "lead": 0.5, "aim": 1.88, "due": 2.12,
                "aims": [[0.0, 0.80, 1.05], [1.26, 1.88, 2.12]],
                "pivots": [["", 0.15, 0.80, 0.9], ["", 1.32, 1.88, 0.9]], "air": [Vector2(0.20, 0.80), Vector2(1.34, 1.90)], "spot": 5.7, "reach": Vector2(-2.6, 2.6), "bend": 0.0,
                "hits": [
                    {"span": Vector2(0.99, 1.16), "parts": ["Tail4", "Tail5", "Tail6", "Tail7", "Tail8", "Tail9", "Sting"], "damage": 22, "trail": [["Sting", Vector3(0.0, 0.0, 0.0), Vector3(0.0, 0.0, -1.42)]]},
                    {"span": Vector2(2.06, 2.24), "parts": ["Tail4", "Tail5", "Tail6", "Tail7", "Tail8", "Tail9", "Sting"], "damage": 26, "trail": [["Sting", Vector3(0.0, 0.0, 0.0), Vector3(0.0, 0.0, -1.42)]]}],
                "jets": {"lift": [[0.0, 0.5], [0.6, 1.2], [1.0, 0.9], [2.7, 0.9], [3.6, 0.5]], "tail": [[0.0, 0.0], [0.9, 0.0], [0.98, 0.9], [1.2, 0.1], [1.95, 0.0], [2.05, 1.0], [2.3, 0.1]]}},
            "反転尾落とし": {
                "clip": "Tail_Slam", "blow": true, "range": Vector2(2.8, 9.6), "gap": 0.9, "weight": 1.5, "rest": 0.6, "lead": 0.6, "aim": 1.10, "due": 1.35,
                "pivots": [["", 0.20, 1.10, 1.1]], "air": [Vector2(0.30, 1.05)], "spot": 6.4, "reach": Vector2(-3.4, 3.2), "bend": 0.0, "steady": Vector2(0.40, 1.36),
                "press": {"span": Vector2(1.345, 1.46), "at": Vector3(0.0, 0.0, 6.30), "half": Vector2(0.24, 2.58), "damage": 40, "ground": "tail"},
                "hits": [{"span": Vector2(1.20, 1.40), "parts": [], "damage": 0, "trail": [["Sting", Vector3(0.0, 0.0, 0.0), Vector3(0.0, 0.0, -1.42)]]}],
                "jets": {"lift": [[0.0, 0.5], [0.5, 1.2], [1.2, 0.8], [1.35, 0.3], [1.9, 0.4], [2.0, 1.2], [2.15, 0.4], [2.4, 1.4], [3.0, 0.8], [4.0, 0.5]], "tail": [[0.0, 0.0], [1.9, 0.0], [2.0, 1.0], [2.15, 0.1], [2.4, 1.2], [2.7, 0.0]]}},
            "旋回尾払い": {
                "clip": "Tail_Spin", "range": Vector2(0.0, 6.0), "gap": 3.2, "weight": 0.8, "rest": 0.7, "lead": 0.5, "aim": 0.84, "due": 1.30,
                "pivots": [["", 0.10, 0.84, 1.5]], "air": [Vector2(0.10, 0.84)], "spot": 4.4, "reach": Vector2(-3.6, 1.2), "bend": 0.0, "steady": Vector2(0.86, 1.76),
                "hits": [{"span": Vector2(1.02, 1.74), "parts": ["Tail3", "Tail4", "Tail5", "Tail6", "Tail7", "Tail8", "Tail9", "Sting"], "damage": 30, "trail": [["Sting", Vector3(0.0, 0.0, 0.0), Vector3(0.0, 0.0, -1.42)]]}],
                "jets": {"lift": [[0.0, 0.5], [0.8, 0.3], [1.0, 0.8], [1.8, 0.8], [2.6, 0.5]], "tail": [[0.0, 0.0], [0.9, 0.0], [1.0, 1.0], [1.5, 0.8], [1.8, 0.0]]}},
            "口の砲・照射": {
                "clip": "Mouth_Beam", "range": Vector2(4.6, 22.0), "gap": 0.6, "weight": 1.0, "rest": 0.7, "lead": 0.3, "aim": 1.22, "due": 1.50,
                "pivots": [["", 0.10, 1.22, 1.0]], "creep": 0.11,
                "beam": {"span": Vector2(1.50, 2.54), "charge": 0.55, "gun": ["Head", Vector3(0.0, -0.33, 0.68), Vector3(0.0, -0.7660, 0.6428)], "radius": 0.26, "damage": 30, "tick": 0.6, "most": 1, "tint": "cyan"},
                "jets": {"lift": [[0.0, 0.5], [0.9, 0.9], [1.45, 0.8], [1.52, 1.4], [2.6, 1.1], [3.4, 0.5]], "tail": [[0.0, 0.0], [1.45, 0.0], [1.55, 0.9], [2.5, 0.7], [2.7, 0.0]]}},
            "とげの斉射": {
                "clip": "Spike_Volley", "range": Vector2(5.5, 24.0), "gap": 0.6, "weight": 0.9, "rest": 0.6, "lead": 0.3, "aim": 1.60, "due": 1.10,
                "pivots": [["", 0.10, 1.64, 1.2]],
                "shots": [
                    {"t": 1.02, "kind": "spike", "lead": 0.0, "damage": 14, "volley": 0, "speed": 25.0, "from": [["Wing2_L", Vector3(0.36, -0.13, -0.20), Vector3(0.0, -0.7071, 0.7071)], ["Wing2_R", Vector3(-0.36, -0.13, -0.20), Vector3(0.0, -0.7071, 0.7071)]]},
                    {"t": 1.36, "kind": "spike", "lead": 1.0, "damage": 14, "volley": 1, "speed": 25.0, "from": [["Wing2_L", Vector3(0.61, -0.12, -0.32), Vector3(0.0, -0.7071, 0.7071)], ["Wing2_R", Vector3(-0.61, -0.12, -0.32), Vector3(0.0, -0.7071, 0.7071)]]},
                    {"t": 1.70, "kind": "spike", "lead": 0.0, "damage": 14, "volley": 2, "speed": 25.0, "from": [["Wing2_L", Vector3(0.86, -0.11, -0.45), Vector3(0.0, -0.7071, 0.7071)], ["Wing2_R", Vector3(-0.86, -0.11, -0.45), Vector3(0.0, -0.7071, 0.7071)]]}],
                "jets": {"lift": [[0.0, 0.5], [0.8, 1.0], [2.0, 1.0], [2.8, 0.5]]}},
            "急降下": {
                "clip": "Dive_Press", "blow": true, "range": Vector2(0.0, 12.0), "gap": 3.2, "weight": 0.9, "rest": 0.6, "lead": 0.6, "aim": 1.32, "due": 1.76,
                "pivots": [["", 0.50, 1.32, 1.6]], "home": {"span": Vector2(0.48, 1.32), "speed": 17.0},
                "ghost": Vector2(0.55, 2.2), "steady": Vector2(0.45, 1.95), "through": Vector2(0.50, 1.80),
                "press": {"span": Vector2(1.735, 1.86), "at": Vector3(0.0, 0.0, -0.05), "half": Vector2(0.92, 2.30), "damage": 42, "ground": "belly"},
                "jets": {"lift": [[0.0, 0.5], [0.34, 0.3], [0.5, 1.9], [1.0, 1.0], [1.44, 1.0], [1.54, 0.0], [3.0, 0.0], [3.15, 1.8], [3.8, 0.7], [4.6, 0.5]], "tail": [[0.0, 0.0], [1.52, 0.0], [1.58, 1.2], [1.74, 0.0], [3.1, 0.0], [3.25, 0.8], [3.7, 0.0]]}},
        },
        "steps": {},
        "marks": {"Tail_Slam": [[1.35, "tail"]], "Dive_Press": [[1.745, "belly"]], "Defeat": [[1.64, "crash"], [2.16, "settle"]]},
        "fall_jets": [[0.0, 1.3], [0.3, 0.2], [0.55, 1.0], [0.8, 0.3], [1.1, 0.7], [1.3, 0.0]],
        "wake_jets": [[0.0, 0.3], [1.2, 0.3], [1.6, 1.4], [2.2, 1.1], [2.8, 0.8], [4.2, 0.5]],
        "blackout": [[0.1, 1.0], [0.2, 0.35], [0.45, 0.92], [1.3, 0.8], [1.65, 0.25], [2.0, 0.6], [2.5, 0.12], [3.1, 0.03]],
        "limbs": {
            "Head": [[Vector3(-0.38, -0.06, 0.55), Vector3(0.38, -0.06, 0.55), 0.46]],
            "Body": [[Vector3(0.0, 0.0, -1.85), Vector3(0.0, 0.0, 0.75), 0.58], [Vector3(-0.50, 0.0, -0.9), Vector3(-0.50, 0.0, 0.5), 0.45], [Vector3(0.50, 0.0, -0.9), Vector3(0.50, 0.0, 0.5), 0.45]],
            "Wing1_L": [[Vector3(0.10, 0.02, 0.85), Vector3(1.30, 0.0, 0.45), 0.17], [Vector3(0.10, 0.02, 0.05), Vector3(1.30, 0.0, -0.10), 0.20], [Vector3(0.10, 0.02, -0.75), Vector3(1.30, 0.0, -0.65), 0.18], [Vector3(0.10, 0.02, -1.5), Vector3(1.30, 0.0, -1.2), 0.14]],
            "Wing1_R": [[Vector3(-0.10, 0.02, 0.85), Vector3(-1.30, 0.0, 0.45), 0.17], [Vector3(-0.10, 0.02, 0.05), Vector3(-1.30, 0.0, -0.10), 0.20], [Vector3(-0.10, 0.02, -0.75), Vector3(-1.30, 0.0, -0.65), 0.18], [Vector3(-0.10, 0.02, -1.5), Vector3(-1.30, 0.0, -1.2), 0.14]],
            "Tail3": [[Vector3(0.0, 0.03, 0.0), Vector3(0.0, 0.03, -0.50), 0.19]],
            "Tail4": [[Vector3(0.0, 0.03, 0.0), Vector3(0.0, 0.03, -0.48), 0.18]],
            "Tail5": [[Vector3(0.0, 0.03, 0.0), Vector3(0.0, 0.03, -0.46), 0.17]],
            "Tail6": [[Vector3(0.0, 0.03, 0.0), Vector3(0.0, 0.03, -0.44), 0.15]],
            "Tail7": [[Vector3(0.0, 0.03, 0.0), Vector3(0.0, 0.03, -0.42), 0.14]],
            "Tail8": [[Vector3(0.0, 0.03, 0.0), Vector3(0.0, 0.03, -0.40), 0.13]],
            "Tail9": [[Vector3(0.0, 0.03, 0.0), Vector3(0.0, 0.03, -0.38), 0.12]],
            "Sting": [[Vector3.ZERO, Vector3(0.0, 0.0, -1.36), 0.13]],
        },
    },
}
