extends RefCounted
## 重装二脚「ブルワーク」の表。項目の意味は walker_gate/walker_kinds.gd と同じ。この表で増えた項目は次のとおり。
##  tilt   撃つ間に足してよい狙い {most 角度(左右, 下)rad, share 下向きを胴・砲の台・砲へ分ける割合, until この秒まで}。めり込みが5cmを超えない範囲を測った値
##  pivots 5つ目は、上げた足が落ちる所(軸の足から見た x, z)
##  creep  撃ち始めた後に、着弾を相手の方へ寄せる速さ(m/秒)
##  press  踏みつけ {span 当たる間, foot, damage}。足の裏の四角(bulwark_moves.gd の SOLE)で当たる
##  treads 床に着く物 [秒, 部品, 種類(step 足音 / stomp 踏みつけ / fall 倒れた体), 中心, 半分の大きさ]
##  frame  画面に収める範囲(床の中心から)
const KINDS := {
    "bulwark": {
        "name": "ブルワーク", "code": "BULWARK", "model": "BULWARK", "clips": ["Cannon", "Sweep", "Missile", "Stomp"],
        "half": Vector3(2.2, 3.5, 1.6), "aim": Vector3(0.0, 4.2, 0.4), "mark": Vector3(3.3, 1.0, 3.0), "entry": -18.0,
        "frame": Vector3(3.4, 7.9, 3.4),
        "near": 2.9, "close": 7.0, "shy": 0.3, "twist": Vector2.ZERO, "arms": ["stream", "shell", "missile"],
        "moves": {
            "砲撃": {
                "clip": "Cannon", "range": Vector2(9.0, 24.0), "gap": 0.16, "weight": 1.0, "rest": 0.6, "lead": 0.3, "aim": 0.48, "due": 0.80, "creep": 1.6,
                "tilt": {"most": Vector2(0.061, 0.1745), "share": Vector3(0.5, 0.3, 0.2), "until": 1.98},
                "shots": [
                    {"t": 0.70, "kind": "shell", "from": [["Muzzle_L", Vector3(0.0, 0.135, 0.0), Vector3(0.0, 0.0, 1.0)], ["Muzzle_R", Vector3(0.0, 0.135, 0.0), Vector3(0.0, 0.0, 1.0)]], "damage": 14, "volley": 0, "speed": 46.0, "blast": 0.9},
                    {"t": 0.87, "kind": "shell", "from": [["Muzzle_L", Vector3(0.0, -0.135, 0.0), Vector3(0.0, 0.0, 1.0)], ["Muzzle_R", Vector3(0.0, -0.135, 0.0), Vector3(0.0, 0.0, 1.0)]], "damage": 14, "volley": 0, "speed": 46.0, "blast": 0.9},
                    {"t": 1.04, "kind": "shell", "from": [["Muzzle_L", Vector3(0.0, 0.135, 0.0), Vector3(0.0, 0.0, 1.0)], ["Muzzle_R", Vector3(0.0, 0.135, 0.0), Vector3(0.0, 0.0, 1.0)]], "damage": 14, "volley": 1, "speed": 46.0, "blast": 0.9},
                    {"t": 1.21, "kind": "shell", "from": [["Muzzle_L", Vector3(0.0, -0.135, 0.0), Vector3(0.0, 0.0, 1.0)], ["Muzzle_R", Vector3(0.0, -0.135, 0.0), Vector3(0.0, 0.0, 1.0)]], "damage": 14, "volley": 1, "speed": 46.0, "blast": 0.9},
                    {"t": 1.38, "kind": "shell", "from": [["Muzzle_L", Vector3(0.0, 0.135, 0.0), Vector3(0.0, 0.0, 1.0)], ["Muzzle_R", Vector3(0.0, 0.135, 0.0), Vector3(0.0, 0.0, 1.0)]], "damage": 14, "volley": 2, "speed": 46.0, "blast": 0.9},
                    {"t": 1.55, "kind": "shell", "from": [["Muzzle_L", Vector3(0.0, -0.135, 0.0), Vector3(0.0, 0.0, 1.0)], ["Muzzle_R", Vector3(0.0, -0.135, 0.0), Vector3(0.0, 0.0, 1.0)]], "damage": 14, "volley": 2, "speed": 46.0, "blast": 0.9},
                    {"t": 1.72, "kind": "shell", "from": [["Muzzle_L", Vector3(0.0, 0.135, 0.0), Vector3(0.0, 0.0, 1.0)], ["Muzzle_R", Vector3(0.0, 0.135, 0.0), Vector3(0.0, 0.0, 1.0)]], "damage": 14, "volley": 3, "speed": 46.0, "blast": 0.9},
                    {"t": 1.89, "kind": "shell", "from": [["Muzzle_L", Vector3(0.0, -0.135, 0.0), Vector3(0.0, 0.0, 1.0)], ["Muzzle_R", Vector3(0.0, -0.135, 0.0), Vector3(0.0, 0.0, 1.0)]], "damage": 14, "volley": 3, "speed": 46.0, "blast": 0.9}]},
            "掃射": {
                "clip": "Sweep", "range": Vector2(7.2, 17.0), "gap": 0.14, "weight": 1.0, "rest": 0.6, "lead": 0.4, "aim": 0.55, "due": 1.60,
                "tilt": {"most": Vector2(0.0, 0.1396), "share": Vector3(0.25, 0.5, 0.25), "until": 2.46},
                "stream": {"span": Vector2(0.75, 2.45), "guns": [["Muzzle_L", Vector3.ZERO, Vector3(0.0, 0.0, 1.0)], ["Muzzle_R", Vector3.ZERO, Vector3(0.0, 0.0, 1.0)]], "rate": 9.0, "damage": 18, "tick": 0.3, "most": 2}},
            "ミサイル斉射": {
                "clip": "Missile", "range": Vector2(0.0, 26.0), "gap": 3.2, "weight": 0.8, "rest": 0.7, "lead": 0.3, "aim": 0.95, "due": 1.6,
                "shots": [
                    {"t": 1.05, "kind": "missile", "from": [["Missile1_L", Vector3.ZERO, Vector3(0.0, 0.2313, 0.9729)]], "damage": 14, "volley": 0, "blast": 1.1, "flight": 1.55, "lock": 0.36, "side": -1.4},
                    {"t": 1.21, "kind": "missile", "from": [["Missile1_R", Vector3.ZERO, Vector3(0.0, 0.2313, 0.9729)]], "damage": 14, "volley": 0, "blast": 1.1, "flight": 1.55, "lock": 0.36, "side": 1.4},
                    {"t": 1.37, "kind": "missile", "from": [["Missile2_L", Vector3.ZERO, Vector3(0.0, 0.2313, 0.9729)]], "damage": 14, "volley": 1, "blast": 1.1, "flight": 1.55, "lock": 0.36, "side": -1.9},
                    {"t": 1.53, "kind": "missile", "from": [["Missile2_R", Vector3.ZERO, Vector3(0.0, 0.2313, 0.9729)]], "damage": 14, "volley": 1, "blast": 1.1, "flight": 1.55, "lock": 0.36, "side": 1.9},
                    {"t": 1.69, "kind": "missile", "from": [["Missile3_L", Vector3.ZERO, Vector3(0.0, 0.2313, 0.9729)]], "damage": 14, "volley": 2, "blast": 1.1, "flight": 1.55, "lock": 0.36, "side": -1.4},
                    {"t": 1.85, "kind": "missile", "from": [["Missile3_R", Vector3.ZERO, Vector3(0.0, 0.2313, 0.9729)]], "damage": 14, "volley": 2, "blast": 1.1, "flight": 1.55, "lock": 0.36, "side": 1.4},
                    {"t": 2.01, "kind": "missile", "from": [["Missile4_L", Vector3.ZERO, Vector3(0.0, 0.2313, 0.9729)]], "damage": 14, "volley": 3, "blast": 1.1, "flight": 1.55, "lock": 0.36, "side": -1.9},
                    {"t": 2.17, "kind": "missile", "from": [["Missile4_R", Vector3.ZERO, Vector3(0.0, 0.2313, 0.9729)]], "damage": 14, "volley": 3, "blast": 1.1, "flight": 1.55, "lock": 0.36, "side": 1.9}]},
            "踏みつけ": {
                "clip": "Stomp", "range": Vector2(0.0, 3.2), "gap": 0.85, "weight": 1.6, "rest": 0.6, "lead": 0.4, "aim": 0.98, "due": 1.12, "face": -0.6,
                "pivots": [["Foot_L", 0.36, 1.06, 0.42, Vector2(-3.2, 1.05)]],
                "press": {"span": Vector2(1.09, 1.21), "foot": "Foot_R", "damage": 36}},
        },
        "stance": {"Walk": [["Foot_L", 0.13, 0.49], ["Foot_R", 0.63, 0.99]], "Back": [["Foot_L", 0.13, 0.49], ["Foot_R", 0.63, 0.99]]},
        "steps": {},
        "treads": {
            "Walk": [[0.0, "Foot_L", "step"], [0.8, "Foot_R", "step"]],
            "Back": [[0.0, "Foot_L", "step"], [0.85, "Foot_R", "step"]],
            "TurnL": [[0.0, "Foot_L", "step"], [0.75, "Foot_R", "step"]],
            "TurnR": [[0.0, "Foot_R", "step"], [0.75, "Foot_L", "step"]],
            "Stomp": [[1.12, "Foot_R", "stomp"], [2.18, "Foot_R", "step"]],
            "Defeat": [[1.95, "Torso", "fall", Vector3(-6.2, 0.0, 0.8), Vector2(4.4, 2.6)]],
        },
        "blackout": [[0.1, 1.0], [0.2, 0.35], [0.45, 0.92], [1.5, 0.8], [1.95, 0.2], [2.2, 0.55], [2.65, 0.12], [3.1, 0.03]],
        "limbs": {},
    },
}
