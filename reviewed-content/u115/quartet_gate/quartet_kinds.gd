extends RefCounted
## 白い大型機4体の違い。名前、体の大きさ、間合い、技の時間割をここだけで決める。
##
## 技の時刻はすべて動作の中の秒。
##  range 使う間合い(機体の中心から) / weight 選ばれやすさ / rest 次までの間 / lead 相手の何秒先を狙うか
##  face  相手へ向き直る時間 / wait 構えを保つ時刻と秒数(避ける余裕を作る)
##  type  shots 床の円へ撃つ、rush 走り抜ける、sweep 刃で払う(edge は、刃先から伸びる光の刃の長さ)、gale 前へ風を出す
##  shots の1発は [狙いを決める, 撃つ, 砲口(複数可), 狙いからのずれ(機体から見た左, 前), 円の半径, 威力]
const DRONE_WAY := Vector3(0.0, -0.2588, 0.9659)
const CANNON_WAY := Vector3(0.0, -0.1495, 0.9888)
const DRONE_TIP := Vector3(0.0, 0.004, 0.815)
const HORN_L := ["Spike_L", Vector3(0.136, -1.052, 1.636)]
const HORN_R := ["Spike_R", Vector3(-0.136, -1.052, 1.636)]
const GUN_L := ["Barrel_L", Vector3(0.0, -0.796, 5.273)]
const GUN_R := ["Barrel_R", Vector3(0.0, -0.796, 5.273)]
const BASE_CLIPS := ["Idle", "Move", "Hit", "Intro_Boot", "Defeat"]

const KINDS := {
    "H": {"name": "ボスH 浮遊砲", "code": "BOSS H", "half": Vector3(2.0, 2.2, 1.2), "mark": Vector3(1.8, 1.0, 1.7),
        "entry": -14.0, "near": 7.0, "far": 13.0, "hop": 5.2,
        "moves": {
            "浮遊砲の斉射": {"type": "shots", "clip": "Attack_Drones", "range": Vector2(6.0, 19.0), "weight": 1.2, "rest": 0.8,
                "lead": 0.15, "face": [Vector2(0.0, 1.0), Vector2(2.05, 2.62)], "speed": 34.0, "arc": 0.0, "size": 0.15,
                "aim": {"parts": ["Drone_1", "Drone_2", "Drone_3", "Drone_4"], "way": DRONE_WAY, "time": Vector4(0.6, 1.0, 3.9, 4.5), "limit": PI},
                # 1回目は横一列、2回目は縦一列。前後か左右へ外す
                "shots": [
                    [1.0, 1.51, [["Drone_1", DRONE_TIP]], Vector2(1.1, 0.0), 1.3, 16],
                    [1.0, 1.67, [["Drone_2", DRONE_TIP]], Vector2(-1.1, 0.0), 1.3, 16],
                    [1.0, 1.83, [["Drone_3", DRONE_TIP]], Vector2(3.3, 0.0), 1.3, 16],
                    [1.0, 1.99, [["Drone_4", DRONE_TIP]], Vector2(-3.3, 0.0), 1.3, 16],
                    [2.62, 3.12, [["Drone_1", DRONE_TIP]], Vector2(0.0, 1.1), 1.3, 16],
                    [2.62, 3.24, [["Drone_2", DRONE_TIP]], Vector2(0.0, -1.1), 1.3, 16],
                    [2.62, 3.36, [["Drone_3", DRONE_TIP]], Vector2(0.0, 3.3), 1.3, 16],
                    [2.62, 3.48, [["Drone_4", DRONE_TIP]], Vector2(0.0, -3.3), 1.3, 16]]},
            "大角の射出": {"type": "shots", "clip": "Attack_HornShot", "range": Vector2(4.5, 16.0), "weight": 1.0, "rest": 0.7,
                "lead": 0.1, "face": [Vector2(0.0, 0.68)], "wait": Vector2(1.0, 0.40), "speed": 42.0, "arc": 0.0, "size": 0.26,
                "shots": [[0.68, 1.09, [HORN_L, HORN_R], Vector2.ZERO, 2.1, 32]]},
        }},
    "B": {"name": "ボスB 双刃", "code": "BOSS B", "half": Vector3(2.1, 2.2, 1.1), "mark": Vector3(1.9, 1.0, 1.7),
        "entry": -14.0, "near": 4.2, "far": 7.5, "hop": 2.9,
        "moves": {
            "双刃の突進": {"type": "rush", "clip": "Attack_BladeRush", "range": Vector2(5.0, 30.0), "weight": 1.1, "rest": 0.8,
                "lead": 0.25, "face": [Vector2(0.0, 0.55)], "wait": Vector2(0.9, 0.2), "lock": 0.55, "go": 0.95, "hold": Vector2(1.15, 1.6),
                "past": 3.5, "span": Vector2(8.0, 26.0), "speed": 19.0, "side": 2.0, "front": 6.0, "damage": 34,
                "boxes": [AABB(Vector3(-1.15, 0.0, 2.6), Vector3(2.3, 2.2, 3.4)), AABB(Vector3(-2.0, 0.0, -0.6), Vector3(4.0, 3.0, 3.2))]},
            "双刃のなぎ払い": {"type": "sweep", "clip": "Attack_BladeSweep", "range": Vector2(1.8, 8.5), "weight": 1.3, "rest": 0.7,
                "lead": 0.1, "face": [Vector2(0.0, 0.5)], "wait": Vector2(0.6, 0.32), "lock": 0.5, "slide": Vector2(0.62, 0.98), "reach": 5.2, "most": Vector2(-2.6, 3.6),
                "lit": Vector2(0.96, 1.36), "band": Vector2(4.0, 6.2), "arc": Vector2(-1.1, 1.2), "damage": 30, "edge": 2.3,
                "blades": [["Blade_L", Vector3(-0.10, -0.50, 1.0), Vector3(-0.463, -1.90, 3.5)], ["Blade_R", Vector3(0.10, -0.50, 1.0), Vector3(0.463, -1.90, 3.5)]]},
        }},
    "G": {"name": "ボスG 双砲", "code": "BOSS G", "half": Vector3(2.0, 2.2, 1.2), "mark": Vector3(1.8, 1.0, 1.7),
        "entry": -16.0, "near": 9.0, "far": 16.0, "hop": 6.8,
        "moves": {
            "双砲の同時砲撃": {"type": "shots", "clip": "Attack_TwinCannon", "range": Vector2(8.0, 23.0), "weight": 1.0, "rest": 0.7,
                "lead": 0.2, "face": [Vector2(0.0, 1.05)], "speed": 30.0, "arc": 0.5, "size": 0.40,
                "aim": {"parts": ["Cannon_L", "Cannon_R"], "way": CANNON_WAY, "time": Vector4(0.5, 1.1, 1.95, 2.3), "limit": 0.2},
                "shots": [[1.05, 1.96, [GUN_L, GUN_R], Vector2.ZERO, 2.8, 36]]},
            "左右の連射": {"type": "shots", "clip": "Attack_Barrage", "range": Vector2(7.5, 19.0), "weight": 1.2, "rest": 0.8,
                "lead": 0.05, "face": [Vector2(0.0, 2.5)], "speed": 32.0, "arc": 0.5, "size": 0.26,
                "aim": {"parts": ["Cannon_L", "Cannon_R"], "way": CANNON_WAY, "time": Vector4(0.2, 0.5, 2.7, 3.2), "limit": 0.2},
                "shots": [
                    [0.15, 0.61, [GUN_L], Vector2.ZERO, 1.5, 12], [0.52, 0.99, [GUN_R], Vector2.ZERO, 1.5, 12],
                    [0.90, 1.37, [GUN_L], Vector2.ZERO, 1.5, 12], [1.28, 1.75, [GUN_R], Vector2.ZERO, 1.5, 12],
                    [1.66, 2.13, [GUN_L], Vector2.ZERO, 1.5, 12], [2.04, 2.51, [GUN_R], Vector2.ZERO, 1.5, 12]]},
        }},
    "I": {"name": "ボスI 送風", "code": "BOSS I", "half": Vector3(2.9, 2.2, 1.5), "mark": Vector3(2.4, 1.0, 1.9),
        "entry": -14.0, "near": 5.8, "far": 10.5, "hop": 4.4,
        "moves": {
            "ファンの送風": {"type": "gale", "clip": "Attack_FanGale", "range": Vector2(3.5, 11.5), "weight": 1.2, "rest": 0.8,
                "lead": 0.1, "face": [Vector2(0.0, 0.6)], "lock": 0.6, "lit": Vector2(1.25, 3.45), "radius": 12.0, "half": 0.52,
                "ticks": [1.55, 2.0, 2.45, 2.9, 3.35], "push": 2.6, "damage": 10,
                "fans": [["Fan_L", Vector3(0.0, 0.0, 0.5)], ["Fan_R", Vector3(0.0, 0.0, 0.5)]]},
            "噴射の体当たり": {"type": "rush", "clip": "Attack_TurboRam", "range": Vector2(8.0, 40.0), "weight": 1.0, "rest": 0.9,
                "lead": 0.25, "face": [Vector2(0.0, 0.5)], "wait": Vector2(0.95, 0.35), "lock": 0.5, "go": 1.05, "hold": Vector2(1.25, 2.0),
                "past": 4.5, "span": Vector2(9.0, 28.0), "speed": 18.0, "side": 3.1, "front": 4.8, "damage": 36,
                "boxes": [AABB(Vector3(-1.2, 0.0, 2.4), Vector3(2.4, 2.6, 2.3)), AABB(Vector3(-3.1, 0.0, -0.8), Vector3(6.2, 3.0, 3.6))]},
        }},
}


static func clips(kind: String) -> Array:
    var out: Array = BASE_CLIPS.duplicate()
    for m: Dictionary in KINDS[kind].moves.values():
        out.append(m.clip)
    return out
