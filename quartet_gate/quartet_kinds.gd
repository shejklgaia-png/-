extends RefCounted
## 白い大型機4体の違い。名前、体の大きさ、間合い、飛び方、技の時間割をここだけで決める。
## 技の時刻はすべて動作の中の秒。溜めも余韻も動作の中にあり、ここでは止めない。
##
##  range 使う間合い(機体の中心から) / weight 選ばれやすさ / rest 次までの間 / lead 相手の何秒先を狙うか
##  aim   この時刻で向きと狙いが決まり、後は変えない / turn 決まるまでに向き直る速さ
##  reach [相手までの距離に足す長さ, 進む長さの範囲]。動作に書かれた前進を、この長さへ伸び縮みさせる
##  top   走る速さの上限。遠い相手へは、動作の時計を遅らせて長く走る / through 相手を通り抜ける間
##  hits  刃や機体に触れて当たる間 / edges 当たる線 [部品, 半径, 部品から見た両端, 残光を引くか]
##  lay   砲や角を狙いへ向ける間 [向け始め, 向き切り, 戻し始め, 戻し切り] / points [部品, 向き] / high 狙う高さ / limit 動かしてよい角度
##  shots 弾ごとの [撃つ時刻, 砲口, 相手の何秒先か]
##  dust  動作ごとの土ぼこり [時刻, 床の位置(左, 前), 強さ, 破片も飛ぶなら真, 浮遊砲が落ちる分なら真]
##  jets  後ろの炎の強さ [時刻, 強さ] / skid 床を擦る間 [始め, 終わり, 強さ, 床の位置…]
##
## fly は飛び方: speed 寄る / back 退く / side 横へ流れる速さ、beat 横へ動く [周期, 動く秒]、
##  tilt 傾く速さ / pull 速さの差を詰める強さ / push 押す力の上限 / lean 押す力で傾く角度
const CANNON_WAY := Vector3(0.0, -0.1495, 0.9888)
const MUZZLES := {"L": ["Barrel_L", Vector3(0.0, -0.796, 5.273)], "R": ["Barrel_R", Vector3(0.0, -0.796, 5.273)]}
const FANS := [["Fan_L", Vector3(0.0, 0.0, 0.5)], ["Fan_R", Vector3(0.0, 0.0, 0.5)]]
const BLADES := [["Blade_L", 0.16, Vector3(-0.10, -0.50, 1.0), Vector3(-0.463, -1.90, 3.5), true],
    ["Blade_R", 0.16, Vector3(0.10, -0.50, 1.0), Vector3(0.463, -1.90, 3.5), true]]
## 突進でぶつかる所: 両脚のファン、前垂れ、下向きの槍、大角
const HULL := [["Shin_L", 1.15, Vector3(0.34, -1.05, -0.9), Vector3(0.34, -1.05, 0.55), false],
    ["Shin_R", 1.15, Vector3(-0.34, -1.05, -0.9), Vector3(-0.34, -1.05, 0.55), false],
    ["Skirt", 0.35, Vector3(0.0, -1.35, 0.2), Vector3(0.0, -0.35, 0.2), false],
    ["Lance_L", 0.15, Vector3(0.02, -0.09, 0.0), Vector3(0.22, -0.67, 1.58), false],
    ["Lance_R", 0.15, Vector3(-0.02, -0.09, 0.0), Vector3(-0.22, -0.67, 1.58), false],
    ["Spike_L", 0.15, Vector3.ZERO, Vector3(0.136, -1.052, 1.636), false],
    ["Spike_R", 0.15, Vector3.ZERO, Vector3(-0.136, -1.052, 1.636), false]]
const BASE_CLIPS := ["Idle", "Move", "Back", "Hit", "Intro_Boot", "Defeat"]

const KINDS := {
    # 観測手。相手を中心にゆっくり回り込み、手は浮遊砲に出させる
    "H": {"name": "サテライト", "code": "SATELLITE", "half": Vector3(2.0, 2.2, 1.2), "mark": Vector3(1.8, 1.0, 1.7),
        "entry": -14.0, "near": 7.5, "far": 12.5, "hop": 5.2, "drones": true,
        "fly": {"speed": 3.0, "back": 2.2, "side": 1.5, "beat": Vector2(5.0, 3.8), "tilt": 3.0, "pull": 1.5, "push": 4.0, "lean": 0.060},
        "moves": {
            "浮遊砲の斉射": {"type": "drones", "clip": "Attack_Drones", "range": Vector2(7.0, 18.0), "weight": 1.2, "rest": 0.5,
                "aim": 2.60, "turn": 0.9, "volley": [1.90, 2.02, 2.14, 2.26], "dive": [2.70, 2.88, 3.06, 3.24], "damage": 11},
            "大角の射出": {"type": "horns", "clip": "Attack_HornShot", "range": Vector2(4.5, 16.0), "weight": 1.0, "rest": 0.5,
                "lead": 0.10, "aim": 0.86, "fire": 1.08, "lay": Vector4(0.45, 0.80, 1.10, 1.30), "high": 1.0, "limit": 0.35,
                "points": [["Horn_L", Vector3(0.136, -1.052, 1.636)], ["Horn_R", Vector3(-0.136, -1.052, 1.636)]], "pull": {"L": Vector2(1.86, 0.48), "R": Vector2(2.16, 0.46)}, "damage": 32},
        },
        "skid": {"Attack_HornShot": [1.10, 1.50, 0.5, Vector2(1.7, 0.2), Vector2(-1.7, 0.2)]},
        "dust": {
            "Intro_Boot": [[2.10, Vector2(-1.5, 0.0), 0.7], [2.42, Vector2(1.5, 0.0), 0.7]],
            "Defeat": [[0.88, Vector2(4.9, -0.4), 0.6, false, true], [1.03, Vector2(-2.5, -0.1), 1.0, true],
                [1.08, Vector2(1.5, -0.3), 0.5], [1.63, Vector2(-6.3, 0.0), 0.6, false, true],
                [1.72, Vector2(-4.4, 0.4), 0.6, false, true], [1.83, Vector2(-2.6, 0.4), 0.8, true],
                [2.03, Vector2(-8.4, 0.9), 0.3, false, true], [4.88, Vector2(0.3, 4.5), 0.6, false, true]],
        }},
    # 居合の機体。寄る時は一直線、止まれば動かない
    "B": {"name": "ツインエッジ", "code": "TWIN EDGE", "half": Vector3(2.1, 2.2, 1.1), "mark": Vector3(1.9, 1.0, 1.7),
        "entry": -14.0, "near": 4.4, "far": 7.2, "hop": 2.9,
        "fly": {"speed": 4.0, "back": 2.4, "side": 0.0, "beat": Vector2(1.0, 0.0), "tilt": 5.5, "pull": 2.8, "push": 7.5, "lean": 0.042},
        "ports": [["Chest", Vector3(0.0, 0.65, -2.85), Vector3(0.0, -0.10, -1.0), 0.40],
            ["Shin_L", Vector3(-0.37, -1.40, -1.28), Vector3(0.0, -0.15, -1.0), 0.20],
            ["Shin_R", Vector3(0.37, -1.40, -1.28), Vector3(0.0, -0.15, -1.0), 0.20]],
        "moves": {
            "双刃の突進": {"type": "body", "clip": "Attack_BladeRush", "range": Vector2(5.0, 30.0), "weight": 1.1, "rest": 0.45,
                "lead": 0.10, "aim": 0.68, "reach": [6.4, Vector2(11.4, 36.4)], "top": 42.0, "through": Vector2(0.93, 1.44),
                "hits": Vector2(0.95, 1.42), "edges": BLADES, "damage": 34},
            "双刃のなぎ払い": {"type": "body", "clip": "Attack_BladeSweep", "range": Vector2(1.8, 8.3), "weight": 1.3, "rest": 0.45,
                "lead": 0.10, "aim": 0.64, "reach": [-4.3, Vector2(-2.4, 3.9)], "hits": Vector2(0.93, 1.30), "edges": BLADES, "damage": 30},
        },
        "jets": {"Attack_BladeRush": [[0.60, 0.0], [0.90, 0.16], [0.94, 1.0], [1.24, 0.9], [1.34, 0.0]]},
        "skid": {"Attack_BladeRush": [1.28, 2.10, 0.7, Vector2(1.6, 0.6), Vector2(-1.4, -0.6)]},
        "dust": {
            "Intro_Boot": [[0.84, Vector2(1.5, 0.0), 0.7], [1.18, Vector2(-1.5, 0.0), 0.7]],
            "Attack_BladeRush": [[0.82, Vector2(0.2, -2.2), 0.4], [0.93, Vector2(0.0, -0.6), 1.0]],
            "Defeat": [[0.52, Vector2(-2.5, 3.2), 0.5], [0.88, Vector2(-2.0, -0.2), 0.9, true],
                [1.80, Vector2(-1.1, -1.0), 1.1, true], [3.11, Vector2(-3.9, 4.6), 0.7]],
        }},
    # 榴弾砲。普段は据わったまま、時々だけ短く場所を変える
    "G": {"name": "ツインキャノン", "code": "TWIN CANNON", "half": Vector3(2.0, 2.2, 1.2), "mark": Vector3(1.8, 1.0, 1.7),
        "entry": -16.0, "near": 9.5, "far": 15.5, "hop": 6.8,
        "fly": {"speed": 2.5, "back": 1.9, "side": 1.7, "beat": Vector2(3.4, 0.9), "tilt": 2.2, "pull": 1.3, "push": 2.8, "lean": 0.055},
        "moves": {
            "双砲の同時砲撃": {"type": "guns", "clip": "Attack_TwinCannon", "range": Vector2(8.5, 23.0), "weight": 1.0, "rest": 0.45,
                "aim": 1.32, "turn": 1.2, "lay": Vector4(0.55, 1.10, 1.66, 2.10), "high": 0.3, "limit": 0.45,
                "points": [["Cannon_L", CANNON_WAY], ["Cannon_R", CANNON_WAY]],
                "shots": [[1.66, ["L", "R"], 0.0]], "shell": {"size": 0.40, "speed": 46.0, "arc": 0.10, "blast": 1.8, "damage": 36}},
            "左右の連射": {"type": "guns", "clip": "Attack_Barrage", "range": Vector2(7.5, 19.0), "weight": 1.2, "rest": 0.5,
                "aim": 2.95, "turn": 0.8, "shots": [[1.22, ["L"], 0.0], [1.56, ["R"], 0.8], [1.90, ["L"], 0.0],
                    [2.24, ["R"], 0.8], [2.58, ["L"], 0.4], [2.92, ["R"], 0.0]],
                "shell": {"size": 0.26, "speed": 15.0, "arc": 1.0, "blast": 1.2, "damage": 15}},
        },
        "skid": {"Attack_TwinCannon": [1.70, 2.15, 0.7, Vector2(2.2, 1.0), Vector2(-2.2, 1.0)]},
        "haze": {"Attack_TwinCannon": Vector2(1.95, 3.70), "Attack_Barrage": Vector2(2.95, 4.20)},
        "dust": {
            "Intro_Boot": [[1.14, Vector2(-1.6, 0.0), 0.8], [1.48, Vector2(1.6, 0.0), 0.8], [3.31, Vector2(1.9, 0.1), 0.5],
                [3.32, Vector2(-1.9, 0.1), 0.5]],
            "Attack_TwinCannon": [[0.76, Vector2(2.2, 1.0), 0.5, true], [0.78, Vector2(-2.2, 1.0), 0.5]],
            "Defeat": [[0.92, Vector2(3.2, 3.8), 0.8, true], [1.00, Vector2(1.5, -0.4), 0.7],
                [2.13, Vector2(0.5, 0.9), 1.2, true], [3.56, Vector2(2.5, 5.7), 1.0, true]],
        }},
    # 噴流の機体。弧を描いて寄る
    "I": {"name": "ブロワー", "code": "BLOWER", "half": Vector3(2.9, 2.2, 1.5), "mark": Vector3(2.4, 1.0, 1.9),
        "entry": -14.0, "near": 6.0, "far": 10.0, "hop": 4.4,
        "fly": {"speed": 3.4, "back": 2.2, "side": 1.9, "beat": Vector2(4.4, 2.3), "tilt": 3.2, "pull": 1.7, "push": 4.8, "lean": 0.060},
        "ports": [["Chest", Vector3(0.0, 0.69, -2.85), Vector3(0.0, -0.10, -1.0), 0.36],
            ["Shin_L", Vector3(0.34, -1.17, -1.70), Vector3(0.0, 0.0, -1.0), 0.60],
            ["Shin_R", Vector3(-0.34, -1.17, -1.70), Vector3(0.0, 0.0, -1.0), 0.60]],
        "moves": {
            "ファンの送風": {"type": "gale", "clip": "Attack_FanGale", "range": Vector2(3.5, 11.5), "weight": 1.2, "rest": 0.5,
                "aim": 1.62, "turn": 1.0, "suck": Vector2(0.80, 1.62), "blow": Vector2(1.84, 3.50), "push": 2.6, "draw": 0.9,
                "gap": 0.42, "most": 5, "damage": 10},
            "噴射の体当たり": {"type": "body", "clip": "Attack_TurboRam", "range": Vector2(8.0, 40.0), "weight": 1.0, "rest": 0.5,
                "lead": 0.10, "aim": 0.70, "reach": [9.6, Vector2(17.6, 49.6)], "top": 36.0, "through": Vector2(1.02, 1.95),
                "hits": Vector2(1.02, 1.74), "edges": HULL, "damage": 36},
        },
        "jets": {"Attack_TurboRam": [[0.45, 0.0], [0.70, 0.12], [0.98, 0.42], [1.02, 1.0], [1.44, 1.0], [1.56, 0.0]]},
        "skid": {"Attack_TurboRam": [1.52, 2.55, 0.9, Vector2(1.9, 0.4), Vector2(-1.9, 0.4)]},
        "dust": {
            "Intro_Boot": [[1.70, Vector2(1.9, 0.0), 0.9], [2.04, Vector2(-1.9, 0.0), 0.9]],
            "Attack_TurboRam": [[0.68, Vector2(3.0, -1.9), 0.6], [0.75, Vector2(-3.0, -1.9), 0.6],
                [0.82, Vector2(3.2, -2.3), 0.8], [0.88, Vector2(-3.2, -2.3), 0.8], [0.94, Vector2(3.4, -2.7), 1.0],
                [0.98, Vector2(-3.4, -2.7), 1.0], [1.02, Vector2(0.0, -1.2), 1.2]],
            "Defeat": [[0.84, Vector2(1.9, -0.8), 0.6], [1.35, Vector2(1.5, -1.1), 0.5],
                [2.31, Vector2(0.3, 2.9), 1.1, true], [3.80, Vector2(2.5, 1.9), 1.2, true], [3.82, Vector2(-0.8, 3.3), 0.7]],
        }},
}


static func clips(kind: String) -> Array:
    var out: Array = BASE_CLIPS.duplicate()
    for m: Dictionary in KINDS[kind].moves.values():
        out.append(m.clip)
    return out
