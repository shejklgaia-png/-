extends RefCounted
## ガーディアンの技。1つの鍵 = 腰(hip: 前後の位置)、足(fl, fr: 前後の位置)、上体、両手。手は腰から見た位置(+z=前, -x=右手側)。
## 腰は当たる時に前足の上まで出し、後ろ足はかかとを上げて押し切る。上体と背中の輪は一緒に前へ倒れる
const A := {
    "w1": {"torso": Vector3(24, -34, 0), "head": Vector3(-16, 40, 0), "turn": -22, "cr": 1.35, "tilt": 12, "R": [Vector3(-1.75, 2.55, -1.0), Vector3(-0.5, 0.5, -0.6), Vector3(-0.62, 0.02, -0.78), Vector3(-0.78, 0, 0.62)], "L": [Vector3(1.25, 3.0, 1.6), Vector3(1, 1.0, 0), Vector3(-0.35, -0.1, 0.93), Vector3(-0.93, 0, -0.35)]},
    "h1": {"torso": Vector3(34, 16, 0), "head": Vector3(-34, -22, 0), "turn": 14, "cr": 1.35, "tilt": 26, "R": [Vector3(-0.55, 1.75, 2.45), Vector3(-1, 0.2, 0), Vector3(0.1, -0.16, 0.98), Vector3(1, 0, -0.1)], "L": [Vector3(2.1, 3.1, 0.0), Vector3(0.7, 1.0, -0.3), Vector3(0.66, 0.05, -0.75), Vector3(0.75, 0, 0.66)]},
    "f1": {"torso": Vector3(34, 36, 0), "head": Vector3(-26, -42, 0), "turn": 28, "cr": 1.38, "tilt": 26, "R": [Vector3(1.25, 2.1, 2.05), Vector3(-0.8, 0.8, 0.3), Vector3(0.93, 0.02, 0.36), Vector3(0.36, 0, -0.93)], "L": [Vector3(1.75, 3.25, -0.55), Vector3(0.8, 0.3, -0.3), Vector3(0.42, 0.42, -0.8), Vector3(0.8, 0, 0.42)]},
    "x1": {"torso": Vector3(20, 14, 0), "head": Vector3(-16, -18, 0), "turn": 14, "cr": 1.05, "tilt": 16, "R": [Vector3(-1.2, 3.1, 1.7), Vector3(-1, 0.7, 0), Vector3(-0.45, 0.1, 0.88), Vector3(0.88, 0, 0.45)], "L": [Vector3(1.95, 3.3, -0.7), Vector3(0.8, 0.3, -0.3), Vector3(0.5, 0.25, -0.82), Vector3(0.82, 0, 0.5)]},
    "x3": {"torso": Vector3(24, 0, 0), "head": Vector3(-18, 0, 0), "turn": 0, "cr": 1.0, "tilt": 14, "R": [Vector3(-1.75, 2.5, 1.35), Vector3(-0.9, 0.3, -0.3), Vector3(-0.35, -0.05, 0.93), Vector3(0.93, 0, 0.35)], "L": [Vector3(1.75, 2.7, 1.35), Vector3(0.9, 0.3, -0.3), Vector3(0.35, 0.02, 0.93), Vector3(-0.93, 0, 0.35)]},
    "w2": {"torso": Vector3(8, -34, 8), "head": Vector3(-2, 42, 0), "turn": -20, "cr": 1.10, "tilt": 8, "R": [Vector3(-2.2, 4.2, -0.3), Vector3(-1, 0.2, -0.3), Vector3(-0.72, 0.5, -0.48), Vector3(-0.3, 0.68, 0.66)], "L": [Vector3(1.35, 2.85, 1.45), Vector3(1, 0.3, -0.3), Vector3(0.3, -0.3, 0.9), Vector3(-0.9, 0, 0.3)]},
    "h2": {"torso": Vector3(40, 14, -8), "head": Vector3(-38, -20, 0), "turn": 14, "cr": 1.35, "tilt": 28, "R": [Vector3(-0.4, 2.05, 2.55), Vector3(-1, 0.3, 0), Vector3(0.14, -0.24, 0.96), Vector3(0.7, -0.7, -0.2)], "L": [Vector3(2.15, 3.2, 0.1), Vector3(0.8, 0.5, -0.4), Vector3(0.55, 0.3, -0.78), Vector3(0.3, 0.8, 0.5)]},
    "f2": {"torso": Vector3(46, 32, -10), "head": Vector3(-38, -40, 0), "turn": 24, "cr": 1.35, "tilt": 30, "R": [Vector3(1.0, 1.45, 2.05), Vector3(-0.8, 0.7, 0.4), Vector3(0.9, -0.1, 0.4), Vector3(0.35, -0.6, -0.7)], "L": [Vector3(2.2, 3.15, 0.15), Vector3(0.8, 0.5, -0.4), Vector3(0.62, 0.36, -0.66), Vector3(0.3, 0.8, 0.5)]},
    "w3": {"torso": Vector3(16, 0, 0), "head": Vector3(-10, 0, 0), "turn": 0, "cr": 1.3, "tilt": 10, "R": [Vector3(-2.15, 2.75, -0.35), Vector3(-0.5, 0.5, -0.7), Vector3(-0.93, 0.1, -0.35), Vector3(-0.35, 0, 0.93)], "L": [Vector3(2.15, 3.25, -0.35), Vector3(0.5, 0.5, -0.7), Vector3(0.93, 0.22, -0.35), Vector3(0.35, 0, 0.93)]},
    "h3": {"torso": Vector3(38, 0, 0), "head": Vector3(-32, 0, 0), "turn": 0, "cr": 1.35, "tilt": 28, "R": [Vector3(-1.1, 1.7, 2.15), Vector3(-1, 0.3, 0), Vector3(0.12, -0.16, 0.98), Vector3(1, 0, 0)], "L": [Vector3(1.1, 2.35, 2.25), Vector3(1, 0.3, 0), Vector3(-0.12, -0.02, 0.98), Vector3(-1, 0, 0)]},
    "f3": {"torso": Vector3(42, 0, 0), "head": Vector3(-34, 0, 0), "turn": 0, "cr": 1.4, "tilt": 30, "R": [Vector3(0.1, 2.5, 2.45), Vector3(-0.9, 0.6, 0.2), Vector3(0.92, 0.04, 0.38), Vector3(0.38, 0, -0.92)], "L": [Vector3(-0.1, 3.5, 2.2), Vector3(0.9, 0.5, 0.1), Vector3(-0.92, 0.12, 0.38), Vector3(-0.38, 0, -0.92)]},
    "idle": {"torso": Vector3(10, 0, 0), "head": Vector3(-6, 0, 0), "turn": 0, "cr": 0.45, "tilt": 0, "R": [Vector3(-1.85, 3.05, 0.0), Vector3(-0.9, 0.3, -0.3), Vector3(-0.92, 0.0, 0.25), Vector3(0.25, 0, 0.92)], "L": [Vector3(1.85, 3.05, 0.0), Vector3(0.9, 0.3, -0.3), Vector3(0.92, 0.0, 0.25), Vector3(-0.25, 0, 0.92)]},
    # 拳 → 盾を掴む → ビンタ。拳から後は、腰を前足の上に残したまま打つ
    "p0": {"torso": Vector3(20, 34, 0), "head": Vector3(-14, -34, 0), "turn": 18, "cr": 1.35, "tilt": 12, "R": [Vector3(-1.0, 3.0, 1.35), Vector3(-1, -0.4, 0)], "L": [Vector3(1.5, 2.75, -0.55), Vector3(0.6, -0.2, -0.8)]},
    "p1": {"torso": Vector3(56, -38, -6), "head": Vector3(-46, 38, 0), "turn": -28, "cr": 1.3, "tilt": 34, "R": [Vector3(-1.75, 2.75, 0.0), Vector3(-0.7, 0.3, -0.6)], "L": [Vector3(0.05, 1.75, 2.75), Vector3(1, 0.1, 0)]},
    "p2": {"torso": Vector3(34, -42, 4), "head": Vector3(-24, 48, 0), "turn": -24, "cr": 1.25, "tilt": 20, "R": [Vector3(-2.3, 2.95, -0.25), Vector3(-0.6, -0.5, -0.2), Vector3(-0.85, 0.22, -0.45), Vector3(0.4, 0.8, 0)], "L": [Vector3(0.95, 2.4, 1.95), Vector3(1, -0.2, 0)]},
    "p3": {"torso": Vector3(50, 22, 0), "head": Vector3(-44, -28, 0), "turn": 20, "cr": 1.3, "tilt": 28, "R": [Vector3(-0.4, 2.0, 2.6), Vector3(-1, 0.1, 0), Vector3(0.1, -0.08, 0.98), Vector3(0, 1, 0)], "L": [Vector3(2.0, 2.6, 0.2), Vector3(0.8, -0.2, -0.6)]},
    "p4": {"torso": Vector3(46, 44, 0), "head": Vector3(-36, -44, 0), "turn": 32, "cr": 1.3, "tilt": 26, "R": [Vector3(1.6, 2.7, 1.75), Vector3(-0.2, -0.5, 0.9), Vector3(0.85, 0.35, 0.2), Vector3(0, 1, 0)], "L": [Vector3(1.9, 2.5, -0.1), Vector3(0.8, 0, -0.6)]}}
static func mirror(q: Dictionary) -> Dictionary:
    var f := Vector3(-1, 1, 1); var r := func(a: Array) -> Array: return a.map(func(v): return (v as Vector3) * f)
    return {"torso": (q.torso as Vector3) * Vector3(1, -1, -1), "head": (q.head as Vector3) * Vector3(1, -1, -1), "turn": -q.turn, "cr": q.cr, "tilt": q.tilt, "R": r.call(q.L), "L": r.call(q.R)}
## 静止画: 拳からビンタの5枚。[姿勢, 腰, 左足, 右足, 左かかと, 右かかと]
const SLAP := [["p0", 0.30, 1.05, -0.25, 0, 8], ["p1", 1.75, 2.60, -0.02, 0, 42], ["p2", 1.70, 2.60, -0.02, 0, 30], ["p3", 1.95, 2.60, -0.02, 0, 46], ["p4", 2.10, 2.60, -0.02, 0, 50]]
## 連撃の姿勢。turn=腰の回り, ch=胸(前傾, 腰からさらに回す, 横の傾き), 腕は肩を支点に [向き(0=正面, -90=右), 上下, 伸び, 手首の遅れ, 刃の傾き]
## 肩・ひじ・手・盾を一直線にして、肩の線の延長で振る。腰と胸を合わせて150度ほど回し、溜めと終わりで背中を見せる
const B := {
    "idle": {"turn": -12, "ch": Vector3(9, -9, 2), "cr": 0.75, "tk": 0.0, "R": [-50, -56, 0.82, 0, 0], "L": [40, -44, 0.74, 0, 0]},
    "w1": {"turn": -36, "ch": Vector3(2, -42, 0), "cr": 1.35, "tk": 1.0, "R": [-138, 9, 0.90, -24, 0], "L": [20, -8, 0.94, 6, 0], "bR": 1.0},
    "h1": {"turn": 14, "ch": Vector3(6, 12, 0), "cr": 1.6, "tk": 1.0, "R": [-14, -14, 0.995, -4, 0], "L": [118, -4, 0.90, 0, 0]},
    "f1": {"turn": 42, "ch": Vector3(4, 52, 0), "cr": 1.45, "tk": 1.0, "R": [78, -6, 0.94, 8, 0], "L": [132, 25, 0.93, 6, 0]},
    "g1": {"turn": 45, "ch": Vector3(9, 59, 2), "cr": 1.25, "tk": 1.0, "R": [92, -13, 0.86, 10, 0], "L": [130, 27, 0.93, 8, 0]},
    "w3": {"turn": -34, "ch": Vector3(-9, -38, -12), "cr": 0.55, "tk": 1.40, "R": [-130, 42, 0.90, -12, 156], "L": [24, 24, 0.94, 6, 0], "bR": 1.0},
    "h3": {"turn": 16, "ch": Vector3(10, 18, 6), "cr": 1.05, "tk": 1.18, "R": [-10, -14, 0.995, -4, 150], "L": [120, 13, 0.90, 0, -20]},
    "f3": {"turn": 42, "ch": Vector3(10, 48, 14), "cr": 1.3, "tk": 1.0, "R": [74, -27, 0.94, 8, 156], "L": [134, 30, 0.88, 6, -20]},
    "g3": {"turn": 45, "ch": Vector3(11, 49, 14), "cr": 1.2, "tk": 1.0, "R": [85, -31, 0.87, 10, 156], "L": [135, 34, 0.87, 8, -20]},
    "w4": {"turn": -22, "ch": Vector3(-4, -28, 0), "cr": 1.1, "tk": 1.0, "R": [-120, 3, 0.88, -20, 0], "L": [66, -4, 0.86, 14, 0], "bR": 1.0, "bL": 1.0},
    "h4": {"turn": 4, "ch": Vector3(8, 2, 0), "cr": 1.65, "tk": 1.0, "R": [-16, -20, 0.995, -4, 0], "L": [26, 4, 0.995, 4, 0]},
    "f4": {"turn": 8, "ch": Vector3(10, 6, 0), "cr": 1.7, "tk": 1.0, "R": [22, -22, 0.985, 8, 0], "L": [-8, 8, 0.985, -8, 0]},
    "g4": {"turn": 9, "ch": Vector3(16, 8, 3), "cr": 1.62, "tk": 1.0, "R": [28, -23, 0.965, 10, 0], "L": [-12, 8, 0.94, -10, 0]},
    # 蛇の突進: 吊られる → 盾を構えて狙う → ひねって引く → 脇を抜けながら薙ぐ → 振り抜き
    "n0": {"turn": 0, "ch": Vector3(5, 5, 2), "cr": 0.0, "tk": 0.3, "R": [-70, -46, 0.86, 0, 0], "L": [80, -34, 0.92, 0, 0]},
    "ng": {"turn": 4, "ch": Vector3(6, 10, 0), "cr": 0.0, "tk": 0.6, "R": [-14, -36, 0.86, 56, 74], "L": [96, -14, 0.95, 6, 0]},
    "n1": {"turn": -16, "ch": Vector3(-6, -46, 0), "cr": 0.0, "tk": 0.8, "R": [-140, 10, 0.985, -8, 0], "L": [22, -30, 0.985, 0, 0]},
    "n2": {"turn": 8, "ch": Vector3(0, 6, 0), "cr": 0.0, "tk": 1.0, "R": [-76, -5, 0.995, -4, 0], "L": [108, 4, 0.985, 0, 0]},
    "n3": {"turn": 20, "ch": Vector3(0, 46, 0), "cr": 0.0, "tk": 1.0, "R": [30, -4, 0.92, 8, 0], "L": [146, 12, 0.985, 6, 0]},
    # 素早い殴り → 盾をつかむ → 体ごと前へ出るビンタ(盾の面で叩く)
    "p1": {"turn": -22, "ch": Vector3(8, -34, 0), "cr": 1.25, "tk": 0.0, "R": [-104, -12, 0.70, 0, 0], "L": [6, -24, 0.80, 0, 0]},
    "ph": {"turn": 20, "ch": Vector3(20, 28, 0), "cr": 1.45, "tk": 0.0, "R": [-2, -32, 0.995, 0, 0], "L": [104, -18, 0.80, 0, 0]},
    "pf": {"turn": 24, "ch": Vector3(22, 34, 0), "cr": 1.5, "tk": 0.0, "R": [4, -34, 0.99, 0, 0], "L": [108, -24, 0.74, 0, 0]},
    "sw": {"turn": -33, "ch": Vector3(0, -54, 4), "cr": 0.55, "tk": 0.22, "R": [-138, 3, 0.90, -22, 90], "L": [14, -14, 0.92, 0, 0], "bR": 1.0},
    "sh": {"turn": 18, "ch": Vector3(20, 18, 6), "cr": 1.6, "tk": 0.0, "R": [-12, -21, 0.995, -4, 90], "L": [118, 14, 0.94, 0, 0]},
    "sf": {"turn": 42, "ch": Vector3(13, 54, 4), "cr": 1.5, "tk": 0.35, "R": [80, -8, 0.99, 8, 90], "L": [138, 28, 0.96, 0, 0]},
    "sg": {"turn": 44, "ch": Vector3(15, 59, 5), "cr": 1.4, "tk": 0.35, "R": [90, -12, 0.87, 10, 90], "L": [136, 27, 0.86, 0, 0]},
    # 盾投げ: 片方を振り抜いた形が、もう片方の振りかぶりになる
    "tf": {"turn": 34, "ch": Vector3(5, 42, 4), "cr": 1.25, "tk": 1.0, "R": [46, -20, 0.96, 0, 0], "L": [136, 6, 0.90, 20, 0], "bL": 0.8},
    "tg": {"turn": 24, "ch": Vector3(5, 38, 4), "cr": 1.15, "tk": 1.0, "R": [46, -20, 0.96, 0, 0], "L": [114, 10, 0.90, 20, 0], "bL": 0.8},
    # 拳を振り抜いたあと。前へのめった体を起こし切れず、胸が空く
    "po": {"turn": 12, "ch": Vector3(17, 18, 4), "cr": 0.95, "tk": 0.0, "R": [-26, -48, 0.94, 0, 0], "L": [100, -30, 0.86, 0, 0]},
    # 斬られてのけぞる → 前へ返る
    "s1": {"turn": -8, "ch": Vector3(-14, -14, 7), "cr": 0.5, "tk": 0.0, "R": [-104, 6, 0.86, 0, 0], "L": [62, -4, 0.88, 0, 0]},
    "s2": {"turn": 4, "ch": Vector3(13, 6, -4), "cr": 0.3, "tk": 0.0, "R": [-52, -50, 0.92, 0, 0], "L": [58, -54, 0.92, 0, 0]},
    # 盾の花: 盾を前へ集めて押さえる → 押し込む → 当たって腕が縮む → 息が切れて腕が落ちる
    "b0": {"turn": 0, "ch": Vector3(16, 7, 2), "cr": 0.0, "tk": 0.0, "R": [-26, -12, 0.64, 0, 0], "L": [36, -24, 0.56, 0, 0]},
    "b1": {"turn": 0, "ch": Vector3(-10, -6, 2), "cr": 0.0, "tk": 0.0, "R": [-18, -2, 0.82, 0, 0], "L": [24, -12, 0.74, 0, 0]},
    "b2": {"turn": 0, "ch": Vector3(20, 5, -3), "cr": 0.0, "tk": 0.0, "R": [-34, -18, 0.58, 0, 0], "L": [44, -26, 0.52, 0, 0]},
    "b3": {"turn": 5, "ch": Vector3(24, 5, 3), "cr": 0.0, "tk": 0.0, "R": [-52, -50, 0.74, 0, 0], "L": [56, -46, 0.74, 0, 0]},
    # 背骨に吊り上げられる / 引き戻される(手足が遅れて前へ残る)
    "u0": {"turn": 0, "ch": Vector3(-10, 6, 3), "cr": 0.0, "tk": 0.0, "R": [-88, -50, 0.86, 0, 0], "L": [102, -36, 0.92, 0, 0]},
    "u1": {"turn": 0, "ch": Vector3(30, 0, 0), "cr": 0.0, "tk": 0.0, "R": [-34, -30, 0.93, 0, 0], "L": [30, -24, 0.93, 0, 0]},
    "u2": {"turn": 0, "ch": Vector3(26, 0, 0), "cr": 0.0, "tk": 0.0, "R": [-58, -40, 0.66, 0, 0], "L": [54, -36, 0.66, 0, 0]},
    # 段階ごとの立ち方: 腰を落として両腕を開く / 背骨に引かれて前のめりに浮く
    "lo": {"turn": -16, "ch": Vector3(17, -13, 3), "cr": 1.06, "tk": 0.0, "R": [-72, -44, 0.80, 0, 0], "L": [62, -34, 0.76, 0, 0]},
    "hv": {"turn": 6, "ch": Vector3(23, 8, -2), "cr": 0.62, "tk": 0.0, "R": [-104, -46, 0.90, 0, 0], "L": [96, -40, 0.90, 0, 0]},
    # 左右の分からない構え: 花の突進 / 蛇の突進
    "bs": {"turn": 0, "ch": Vector3(18, 0, 0), "cr": 0.0, "tk": 0.0, "R": [-30, -16, 0.62, 0, 0], "L": [30, -16, 0.62, 0, 0]},
    "ns": {"turn": 0, "ch": Vector3(10, 0, 0), "cr": 0.0, "tk": 0.6, "R": [-30, -26, 0.90, 44, 60], "L": [30, -26, 0.90, -44, 60]},
    # 壁へ盾の面を叩きつける: ひねって引く → 面を壁に押し当てる → 押し込んだまま息をつく
    "c0": {"turn": -26, "ch": Vector3(-8, -44, 0), "cr": 0.0, "tk": 0.8, "R": [-128, 14, 0.96, -20, 90], "L": [34, -22, 0.90, 0, 0]},
    "c1": {"turn": 16, "ch": Vector3(26, 20, 0), "cr": 0.0, "tk": 0.6, "R": [-34, -7, 0.985, -56, 90], "L": [112, 6, 0.94, 0, 0]},
    "c2": {"turn": 12, "ch": Vector3(33, 14, 4), "cr": 0.0, "tk": 0.4, "R": [-40, -4, 0.90, -50, 90], "L": [104, -26, 0.90, 0, 0]},
    # 滑り込みの後、床をつかんで止まる → 肩で息をする
    "n4": {"turn": 12, "ch": Vector3(34, 26, 4), "cr": 0.0, "tk": 0.4, "R": [56, -34, 0.93, 8, 0], "L": [126, -2, 0.95, 6, 0]},
    "n5": {"turn": 6, "ch": Vector3(27, 10, 3), "cr": 0.0, "tk": 0.2, "R": [-40, -52, 0.90, 0, 40], "L": [74, -48, 0.92, 0, 40]},
    # 腕を胸の前へ巻き込む → 外へ振り払いながら飛び退る
    "k0": {"turn": 28, "ch": Vector3(24, 40, 4), "cr": 0.0, "tk": 0.2, "R": [66, -16, 0.72, 0, 0], "L": [84, -46, 0.80, 0, 0]},
    "k1": {"turn": -26, "ch": Vector3(14, -46, -4), "cr": 0.0, "tk": 0.4, "R": [-112, -6, 0.995, 0, 0], "L": [40, -26, 0.90, 0, 0]},
    # 背骨に吊り上げられて、両腕を広げてのけぞる
    "ro": {"turn": 0, "ch": Vector3(-20, 0, 0), "cr": 0.0, "tk": 0.0, "R": [-98, 12, 0.96, 0, 0], "L": [98, 12, 0.96, 0, 0]},
    # 盾の輪: 腕を抱え込んで体をねじる → 両腕を振り開いて輪を放つ → 輪が広がる間、腰と胸を前へ乗せて押し広げる
    "o0": {"turn": 24, "ch": Vector3(26, 30, 5), "cr": 0.0, "tk": 0.1, "R": [22, -34, 0.66, 0, 0], "L": [58, -48, 0.66, 0, 0]},
    "o1": {"turn": -14, "ch": Vector3(16, -24, -4), "cr": 0.0, "tk": 0.1, "R": [-92, -16, 0.97, 0, 0], "L": [70, -12, 0.95, 0, 0]},
    "o2": {"turn": -20, "ch": Vector3(17, -30, -3), "cr": 0.0, "tk": 0.1, "R": [-116, -4, 0.99, 0, 0], "L": [92, 4, 0.98, 0, 0]},
    # 踏みつけ(右足で): 背を向けたまま沈む → 片ひざを胸まで上げて浮く → 踏み抜く → 反対のひざが床に落ちて、つんのめる
    "t0": {"turn": -10, "ch": Vector3(26, -22, 3), "cr": 1.2, "tk": 0.5, "R": [-128, -28, 0.90, 0, 0], "L": [96, -40, 0.90, 0, 0]},
    "t1": {"turn": 14, "ch": Vector3(-12, 12, 6), "cr": 0.0, "tk": 0.5, "R": [-120, -6, 0.94, 0, 0], "L": [62, -30, 0.80, 0, 0]},
    "t2": {"turn": 18, "ch": Vector3(26, 10, 4), "cr": 1.25, "tk": 0.5, "R": [-110, 34, 0.94, 0, 0], "L": [86, 6, 0.92, 0, 0]},
    "t3": {"turn": 10, "ch": Vector3(46, 8, 8), "cr": 2.60, "tk": 0.2, "R": [-22, -40, 0.80, 0, 0], "L": [58, -64, 0.96, 0, 0]},
    "x4": {"turn": 6, "ch": Vector3(14, -5, 3), "cr": 1.2, "tk": 0.6, "R": [-60, -14, 0.84, 0, 0], "L": [66, -4, 0.88, 0, 0]}}
static func flip(q: Dictionary) -> Dictionary:
    var m := func(a: Array) -> Array: return [-a[0], a[1], a[2], -a[3], a[4]]
    return {"turn": -q.turn, "ch": (q.ch as Vector3) * Vector3(1, -1, -1), "cr": q.cr, "tk": q.tk, "R": m.call(q.L), "L": m.call(q.R), "bR": q.get("bL", 0.0), "bL": q.get("bR", 0.0)}
static var deep := {}
static var stance := 0; static var CR := [0.09, 0.162, 0.075]      # 今の段階の立ち方
static func kb(n: String) -> Dictionary:
    if stance > 0 and n.begins_with("idle"): return B[["idle", "lo", "hv"][stance]]
    if deep.has(n): return deep[n]
    if n.ends_with("+"): var d: Dictionary = kb(n.trim_suffix("+")).duplicate(true); d.turn *= 1.12; d.ch = (d.ch as Vector3) * Vector3(1, 1.10, 1.15) ; d.cr += 0.05; deep[n] = d; return d
    if n.begins_with("-"): deep[n] = flip(B[n.substr(1)]); return deep[n]      # 鏡写しは、一度作ったら使い回す
    return B[n]
## 横(右から) → 返しの横 → 右の斜め打ち下ろし → 左の斜め打ち下ろし → 両側から挟む。どの段も f で振り抜き、g まで流れて余韻を残す。[秒, 姿勢, 腰, 左足, 右足, 左かかと, 右かかと, つなぎ方]
const COMBO := [
    [0.00, "idle", 0.00, 0.40, -0.35, 0, 0, "io"],
    [0.30, "idle", 0.03, 0.40, -0.35, 0, 0, "io"],
    [0.82, "w1", 0.05, 0.95, -0.25, 0, 0, "io"],
    [1.00, "w1+", 0.10, 0.95, -0.25, 0, 0, "io"],
    [1.13, "h1", 1.25, 2.20, -0.25, 0, 38, "in"],
    [1.29, "f1", 1.42, 2.20, -0.25, 0, 46, "out"],
    [1.50, "g1", 1.47, 2.20, -0.25, 0, 46, "io"],
    [1.74, "g1", 1.78, 2.20, 1.45, 0, 0, "io"],
    [1.89, "-h1", 2.80, 2.20, 3.70, 38, 0, "in"],
    [2.05, "-f1", 2.98, 2.20, 3.70, 46, 0, "out"],
    [2.28, "-g1", 3.02, 2.20, 3.70, 46, 0, "io"],
    [2.68, "w3", 3.10, 3.70, 3.70, 0, 0, "io"],
    [2.82, "w3+", 3.00, 3.90, 3.70, 0, 0, "io"],
    [2.95, "h3", 4.65, 5.60, 3.70, 0, 40, "in"],
    [3.11, "f3", 4.85, 5.60, 3.70, 0, 48, "out"],
    [3.36, "g3", 4.90, 5.60, 3.70, 0, 48, "io"],
    [3.76, "-w3", 4.95, 5.60, 5.50, 0, 0, "io"],
    [3.90, "-w3+", 4.88, 5.60, 5.70, 0, 0, "io"],
    [4.03, "-h3", 6.42, 5.60, 7.35, 40, 0, "in"],
    [4.19, "-f3", 6.56, 5.60, 7.35, 48, 0, "out"],
    [4.44, "-g3", 6.58, 5.60, 7.35, 48, 0, "io"],
    [4.86, "w4", 6.95, 7.15, 7.35, 0, 0, "io"],
    [5.04, "w4+", 6.95, 7.35, 7.35, 0, 0, "io"],
    [5.17, "h4", 8.40, 9.25, 7.35, 0, 40, "in"],
    [5.32, "f4", 8.55, 9.25, 7.35, 0, 48, "out"],
    [5.76, "g4", 8.60, 9.25, 7.35, 0, 48, "io"],
    [6.18, "x4", 8.62, 9.25, 7.90, 0, 0, "io"],
    [6.66, "idle", 8.86, 9.25, 8.51, 0, 0, "io"],
    [6.95, "idle", 8.86, 9.26, 8.51, 0, 0, "io"]]
const HIT := [
    [0.00, "idle", 0.00, 0.40, -0.35, 0, 0, "io"],
    [0.12, "idle", 0.03, 0.40, -0.35, 0, 0, "io"],
    [0.55, "p1", 0.05, 0.95, -0.25, 0, 0, "io"],
    [0.68, "p1+", 0.10, 0.95, -0.25, 0, 0, "io"],
    [0.78, "ph", 1.25, 2.20, -0.25, 0, 38, "in"],
    [0.92, "pf", 1.40, 2.20, -0.25, 0, 44, "out"],
    [1.34, "sw", 1.62, 2.20, 0.90, 0, 0, "io"],
    [1.62, "sw+", 1.68, 2.20, 0.90, 0, 0, "io"],
    [1.76, "sh", 3.00, 3.85, 0.90, 0, 42, "in"],
    [1.94, "sf", 3.22, 3.85, 0.90, 0, 48, "out"],
    [2.36, "sg", 3.28, 3.85, 0.90, 0, 48, "io"],
    [2.84, "x4", 3.45, 3.85, 2.90, 0, 0, "io"],
    [3.32, "idle", 3.50, 3.85, 3.15, 0, 0, "io"],
    [3.60, "idle", 3.48, 3.88, 3.13, 0, 0, "io"]]
## 技ごとの設定。hits=当たる時刻, from=向き直り始める時刻, reach=腰から当たる所まで, grab=[盾, 手, 握り始め, 握り終わり, 離し始め, 離し終わり, 迂回]
const COMBO_ := {"K": COMBO, "hits": [1.13, 1.89, 2.95, 4.03, 5.17], "from": [0.20, 1.30, 2.10, 3.16, 4.24], "reach": [3.15, 3.15, 3.15, 3.15, 3.15], "shake": [0.5, 0.5, 0.8, 0.8, 1.0], "grab": [[5, "R", 0.38, 0.68, 6.04, 6.36, 0.6], [2, "L", 0.38, 0.68, 6.04, 6.36, 0.5]]}
const SLAP_ := {"K": HIT, "rig": 0.70, "hits": [0.78, 1.76], "from": [0.10, 0.96], "reach": [2.2, 2.9], "shake": [0.5, 1.0], "grab": [[5, "R", 1.00, 1.32, 2.74, 3.06, 0.75]]}
const THROW := [
    [0.00, "idle", 0.00, 0.40, -0.35, 0, 0, "io"],
    [0.52, "w1", -0.08, 1.20, -0.35, 0, 0, "io"],
    [0.66, "w1+", -0.10, 1.20, -0.35, 0, 0, "io"],
    [0.78, "h1", 0.62, 1.20, -0.35, 0, 34, "in"],
    [1.08, "tf", 0.80, 1.20, -0.35, 0, 26, "out"],
    [1.22, "-h1", 1.05, 1.20, -0.35, 24, 0, "in"],
    [1.52, "-tf", 0.62, 1.20, -0.35, 20, 0, "out"],
    [1.68, "-tf+", 0.60, 1.20, -0.35, 20, 0, "io"],
    [1.80, "h1", 0.95, 1.20, -0.35, 0, 34, "in"],
    [2.10, "tg", 0.90, 1.20, -0.35, 0, 26, "out"],
    [2.26, "tg+", 0.88, 1.20, -0.35, 0, 26, "io"],
    [2.38, "-h1", 1.10, 1.20, -0.35, 24, 0, "in"],
    [2.58, "-f1", 1.15, 1.20, -0.35, 34, 0, "out"],
    [2.80, "-g1", 1.12, 1.20, -0.35, 34, 0, "io"],
    [3.02, "x4", 0.80, 0.80, -0.35, 0, 0, "io"],
    [3.23, "idle", 0.42, 0.80, 0.07, 0, 0, "io"],
    [3.38, "idle", 0.40, 0.80, 0.05, 0, 0, "io"]]
const PUNCH := [
    [0.00, "idle", 0.00, 0.40, -0.35, 0, 0, "io"],
    [0.10, "idle", 0.02, 0.40, -0.35, 0, 0, "io"],
    [0.52, "p1", 0.00, 0.95, -0.25, 0, 0, "io"],
    [0.68, "p1+", 0.02, 0.95, -0.25, 0, 0, "io"],
    [0.79, "ph", 1.50, 2.55, -0.25, 0, 40, "in"],
    [0.95, "pf", 1.70, 2.55, -0.25, 0, 46, "out"],
    [1.12, "pf+", 1.72, 2.55, -0.25, 0, 46, "io"],
    [1.55, "po", 1.80, 2.55, 1.10, 0, 0, "io"],
    [1.70, "po+", 1.80, 2.55, 1.10, 0, 0, "io"],
    [1.86, "s1", 1.45, 2.55, 1.10, 0, 0, "out"],
    [2.30, "s2", 1.15, 2.55, 0.40, 0, 0, "io"],
    [2.85, "idle", 0.80, 1.18, 0.40, 0, 0, "io"],
    [3.05, "idle", 0.78, 1.18, 0.40, 0, 0, "io"]]
const THROW_ := {"K": THROW, "tk": 0.45, "hits": [0.78, 1.22, 1.80, 2.38], "from": [0.10, 0.80, 1.24, 1.82], "reach": [3.0, 3.0, 3.0, 3.0], "shake": [0.2, 0.2, 0.2, 0.3], "grab": [], "throw": [[5, "R", 0.24, 0.48, 0.78], [2, "L", 0.82, 1.07, 1.22], [0, "R", 1.38, 1.66, 1.80], [1, "L", 1.96, 2.24, 2.38]]}
const PUNCH_ := {"K": PUNCH, "rig": 0.70, "hits": [0.79], "from": [0.06], "reach": [2.4], "shake": [0.9], "grab": [], "hold": 1.62}
## 力のかけ方。技の姿勢ごとに [踏み込み, 前への乗り]。立っている間は0。
## 踏み込み=腰を落とす度合い、前への乗り=腰を前へ出し、上体を相手の方へ倒す度合い(負は振りかぶり。腰を引いて溜める)
const WEIGHT := {"w1": [0.60, -0.40], "h1": [1.0, 0.95], "f1": [1.0, 1.0], "g1": [0.90, 0.80], "w3": [0.40, -0.45], "h3": [0.95, 0.95], "f3": [1.0, 1.0], "g3": [0.90, 0.85], "w4": [0.60, -0.45], "h4": [1.0, 1.0], "f4": [1.0, 1.0], "g4": [0.90, 0.85],
    "p1": [0.60, -0.40], "ph": [1.0, 1.0], "pf": [1.0, 1.0], "sw": [0.55, -0.40], "sh": [1.0, 1.0], "sf": [1.0, 1.0], "sg": [0.85, 0.80], "tf": [0.80, 0.60], "tg": [0.80, 0.55], "po": [0.60, 0.50], "s2": [0.30, 0.20], "x4": [0.40, 0.25]}
const SINK := 0.45; const GO := 0.34; const BOW := 34.0      # 踏み込みの沈み(crouch)、腰を前へ出す長さ(m)、当たる時の上体の前傾(度)
static func weight(n: String) -> Array: return WEIGHT.get(n.trim_prefix("-").trim_suffix("+"), [0.0, 0.0])
const LX := 0.60      # 足は腰幅より少し外。ひざは正面へ曲げる(がに股にしない)
const KNEE := 0.0
## 腰の高さ。表の cr は「昔の沈み込み」のまま残し、ここで立ち姿へ直す。中腰で構えず、踏み込みに要る分だけ沈む
static func up(cr: float) -> float: return cr * 0.12 if cr <= 1.0 else 0.12 + (cr - 1.0) * 0.7
## 床に足を着けた時の腰(場面の高さ)。深くしゃがむ鍵を、半分ほどの沈みに直す
static func rise(y: float) -> float: var d := 8.12 - y; return y if d <= 0.10 else 8.02 - (d - 0.10) * 0.45
## 両足が届く高さまで、腰を下げる。ひざは伸び切らせない。most=ここまで(昔の沈み込みより深くはしない)。急に落ちないよう、1コマの下げ幅に上限を置く
static var dip := 0.0; static var dip_was := 0.0
static func reach_down(g: Node3D, most: float) -> void:
    var inv: Transform3D = g.transform.affine_inverse(); var need := 0.0; dip_was = dip
    for i in 2:
        var s: String = ["L", "R"][i]; var a: Vector3 = inv * (g.feet[i].p as Vector3); if g.heel[i] != 0.0: a += g.toe(s, g.heel[i])
        var hp: Vector3 = g.parts.hip.transform * (g.rest["thigh" + s] as Transform3D).origin; var l: float = ((g.rest["shin" + s] as Transform3D).origin.length() + (g.rest["foot" + s] as Transform3D).origin.length()) * 0.985
        need = maxf(need, hp.y - a.y - sqrt(maxf(0.25, l * l - Vector2(a.x - hp.x, a.z - hp.z).length_squared())))
    dip = move_toward(dip, minf(need / 0.62, maxf(0.0, most - g.s.crouch)), 0.085)
    if dip > 0.0: g.s.crouch += dip; g.bend()
static func key(n: String) -> Dictionary: return mirror(A[n.substr(1)]) if n.begins_with("-") else A[n]
static func sph(v: Vector3) -> Vector3: var n := v.normalized(); return Vector3(atan2(n.x, n.z), asin(clampf(n.y, -1, 1)), 0)
static func dirs(d: Vector3, e: Vector3) -> Vector3:      # 盾の向きを、回り・上下・ねじれの3つの角度で持つ
    var a := sph(d); var e0 := Vector3(cos(a.x), 0, -sin(a.x)); var u := d.normalized().cross(e0); a.z = atan2(e.dot(u), e.dot(e0)); a.z = wrapf(a.z, -PI / 2, PI / 2); return a
static func undir(a: Vector3) -> Array: var d := Vector3(sin(a.x) * cos(a.y), sin(a.y), cos(a.x) * cos(a.y)); var e0 := Vector3(cos(a.x), 0, -sin(a.x)); return [d, e0 * cos(a.z) + d.cross(e0) * sin(a.z)]
static func ease_(e: String, f: float) -> float: return {"io": f * f * (3.0 - 2.0 * f), "in": pow(f, 1.7), "out": 1.0 - pow(1.0 - f, 1.9)}[e]
static func seg(K: Array, t: float) -> Array:
    var i := 0
    while i < K.size() - 2 and t >= K[i + 1][0]: i += 1
    return [K[i], K[i + 1], ease_(K[i + 1][7], clampf((t - K[i][0]) / (K[i + 1][0] - K[i][0]), 0.0, 1.0))]
## 時刻 t の形。腰 → 上体 → 腕の順に少しずつ遅れて動く
static func at(K: Array, t: float) -> Dictionary:
    var h := seg(K, t + 0.05); var b := seg(K, t + 0.03); var m := seg(K, t); var q := {}
    var ba := key(b[0][1]); var bb := key(b[1][1]); for k in ["torso", "head"]: q[k] = (ba[k] as Vector3).lerp(bb[k], b[2])
    q["tilt"] = lerpf(ba.tilt, bb.tilt, b[2]); var ha := key(h[0][1]); var hb := key(h[1][1]); q["turn"] = lerpf(ha.turn, hb.turn, h[2]); q["cr"] = lerpf(ha.cr, hb.cr, h[2]); q["hip"] = lerpf(h[0][2], h[1][2], h[2])
    var ma := key(m[0][1]); var mb := key(m[1][1])
    for s in ["R", "L"]:
        var a: Array = ma[s]; var z: Array = mb[s]; var f: float = m[2]; var c0 := Vector3(atan2(a[0].x, a[0].z), Vector2(a[0].x, a[0].z).length(), a[0].y); var c1 := Vector3(atan2(z[0].x, z[0].z), Vector2(z[0].x, z[0].z).length(), z[0].y); var c := c0.lerp(c1, f)      # 手は体の外側を回る弧で動く
        var back: float = (c0.x - c1.x) * (1.0 if s == "R" else -1.0); c.z += 0.95 * sin(PI * pow(f, 0.7)) * clampf(back / 2.0, 0.0, 1.0)      # 引き戻す手は、ひじを上げて脚の上を通す
        var o := [Vector3(sin(c.x) * c.y, c.z, cos(c.x) * c.y), (a[1] as Vector3).lerp(z[1], f)]
        if a.size() > 2 and z.size() > 2: var d0 := dirs(a[2], a[3]); var d1 := dirs(z[2], z[3]); d1.z = d0.z + wrapf(d1.z - d0.z, -PI / 2, PI / 2); o.append_array(undir(d0.lerp(d1, f)))
        q[s] = o
    for i in 2:      # 足: 踏み出す時だけ浮く。着いている間は動かない
        var u: float = h[2] if h[1][7] == "io" else clampf((t + 0.05 - h[0][0]) / (h[1][0] - h[0][0]) * 1.15, 0.0, 1.0); var z0: float = h[0][3 + i]; var z1: float = h[1][3 + i]; var dz := absf(z1 - z0)
        q[["fl", "fr"][i]] = lerpf(z0, z1, u); q[["ul", "ur"][i]] = minf(0.18, dz * 0.2) * sin(u * PI); q[["kl", "kr"][i]] = lerpf(h[0][5 + i], h[1][5 + i], u)
    var w := func(k: Array) -> float: return 0.0 if String(k[1]) == "idle" else 1.0
    q["wide"] = lerpf(w.call(h[0]), w.call(h[1]), h[2]); return q
static func still(k: Array) -> Dictionary: var q: Dictionary = key(k[0]).duplicate(); q.merge({"hip": k[1], "fl": k[2], "fr": k[3], "wide": 1.0, "ul": 0.0, "ur": 0.0, "kl": k[4], "kr": k[5]}); return q
static func put(g: Node3D, q: Dictionary) -> String:
    g.manual = true; g.rate = 1000.0; g.tws.clear(); g.s.crouch = q.cr; g.s.turn = q.turn; g.s.gap = 0.22; g.s.lean = 0.0; g.s.push = q.hip; g.s.tilt = q.tilt; g.heel = [q.kl, q.kr]; g.knee = KNEE; var lx := LX
    for i in 2: g.feet[i].p = g.transform * Vector3(lx if i == 0 else -lx, 0.42 + [q.ul, q.ur][i], [q.fl, q.fr][i]); g.feet[i].p.y += g.floor_y.call(g.feet[i].p) - 5.0; g.feet[i].t = 1.0; g.feet[i].yaw = g.rotation.y; if q.has("feet"): g.feet[i].p = q.feet[i].p + Vector3(0, [q.ul, q.ur][i], 0); g.feet[i].p.y += g.floor_y.call(g.feet[i].p) - 5.0; g.feet[i].yaw = q.feet[i].yaw
    for k in g.BONES: g.goal[k] = Vector3.ZERO; g.ang[k] = Vector3.ZERO
    for k in ["torso", "head"]: g.goal[k] = q[k]; g.ang[k] = q[k]
    g.bend(); var o := Vector3(0, 0, q.hip); var r := {}
    for s in ["R", "L"]:
        var a: Array = q[s]; r[s] = g.reach(s, a[0] + o, a[1], a[2] if a.size() > 2 else Vector3.ZERO, a[3] if a.size() > 2 else Vector3.ZERO)
        for k in r[s]: if g.goal.has(k): g.goal[k] = r[s][k]; g.ang[k] = r[s][k]
    g.bend(); return "ひじ R%.0f L%.0f 手首 R%.0f L%.0f 届かない R%.2f L%.2f 足 L%.2f R%.2f" % [r.R.bend, r.L.bend, r.R.wrist, r.L.wrist, r.R.far, r.L.far, g.miss[0], g.miss[1]]
## 時刻 t の形。腰 → 胸 → 腕の順に少しずつ遅れて回る
static func swing(K: Array, t: float) -> Dictionary:
    var h := seg(K, t + 0.05); var w := seg(K, t + 0.080); var b := seg(K, t + 0.042); var m := seg(K, t); var o := seg(K, t - 0.014); var ba := kb(b[0][1]); var bb := kb(b[1][1]); var wa := kb(w[0][1]); var wb := kb(w[1][1]); var ma := kb(m[0][1]); var mb := kb(m[1][1])
    var both: bool = String(m[1][1]).trim_prefix("-").begins_with("h4") or String(m[1][1]).trim_prefix("-").begins_with("f4"); var lead := "L" if String(m[1][1]).begins_with("-") else "R"; var ha := kb(h[0][1]); var hb := kb(h[1][1])
    var q := {"turn": lerpf(wa.turn, wb.turn, w[2]), "cr": lerpf(ha.cr, hb.cr, h[2]), "hip": lerpf(h[0][2], h[1][2], h[2]), "ch": (ba.ch as Vector3).lerp(bb.ch, b[2]), "tk": lerpf(ma.tk, mb.tk, m[2]), "sink": lerpf(weight(h[0][1])[0], weight(h[1][1])[0], h[2]), "go": lerpf(weight(h[0][1])[1], weight(h[1][1])[1], h[2]), "bow": lerpf(weight(m[0][1])[1], weight(m[1][1])[1], m[2])}
    for s in ["R", "L"]:
        var e: Array = m if s == lead or both else o; var ea := kb(e[0][1]); var eb := kb(e[1][1]); q[s] = range(5).map(func(i): return lerpf(ea[s][i], eb[s][i], e[2])); q["b" + s] = lerpf(ea.get("b" + s, 0.0), eb.get("b" + s, 0.0), e[2])      # b: 振りかぶりで、ひじが手より先に行く度合い
    for i in 2: q[["ul", "ur"][i]] = 0.0; q[["kl", "kr"][i]] = lerpf(h[0][5 + i], h[1][5 + i], foot_u(h, t))
    for i in 2: q[["ul", "ur"][i]] = minf(0.30, absf(h[1][3 + i] - h[0][3 + i]) * 0.24) * sin(foot_u(h, t) * PI); q[["kl", "kr"][i]] += 14.0 * sin(clampf(foot_u(h, t) * 1.6, 0.0, 1.0) * PI) * clampf(absf(h[1][3 + i] - h[0][3 + i]), 0.0, 1.0)      # 踏み出す足は、かかとから離れる
    return q
static func foot_u(h: Array, t: float) -> float: return h[2] if h[1][7] == "io" else clampf((t + 0.05 - h[0][0]) / (h[1][0] - h[0][0]) * 1.15, 0.0, 1.0)
static func put_swing(g: Node3D, q: Dictionary) -> String:
    g.manual = true; g.rate = 1000.0; g.tws.clear(); var was: float = q.get("was", q.cr); g.s.crouch = (q.cr if q.get("raw", false) else up(q.cr)) + SINK * q.get("sink", 0.0); g.s.turn = q.turn; g.s.lean = q.get("lean", 0.0) + 6.0 * maxf(0.0, was - g.s.crouch); g.s.push = q.hip + GO * q.get("go", 0.0); g.s.tilt = 0.0; g.s.rig = q.get("rig", 1.0); g.s.tuck = q.tk; g.heel = [q.kl, q.kr]; g.knee = q.get("knee", KNEE)
    var conv: Basis = q.get("conv", Basis.IDENTITY); var low := 0.0
    for i in 2: g.feet[i].p = q.feet[i].p + Vector3(0, [q.ul, q.ur][i], 0); g.feet[i].p.y += 0.0 if q.has("conv") else g.floor_y.call(g.feet[i].p) - 5.0; g.feet[i].yaw = q.feet[i].yaw; g.feet[i].t = 1.0
    for k in g.BONES: g.goal[k] = Vector3.ZERO; g.ang[k] = Vector3.ZERO
    var tot: float = q.turn + q.ch.y; g.goal.torso = q.ch
    if q.get("bow", 0.0) > 0.0:      # 上体は、腰と胸がどちらへ回っていても、相手の方へ倒す
        var hb_ := Basis(Vector3.UP, deg_to_rad(q.turn)); var sp: Vector3 = Basis.from_euler(Vector3(deg_to_rad(q.ch.x), deg_to_rad(tot), deg_to_rad(q.ch.z))) * Vector3.UP; var more: float = maxf(0.0, BOW - rad_to_deg(atan2(sp.z, sp.y))) * q.bow
        g.goal.torso = (hb_.inverse() * Basis(Vector3.RIGHT, deg_to_rad(more)) * hb_ * Basis.from_euler((q.ch as Vector3) * PI / 180.0)).get_euler() * 180.0 / PI
    g.goal.head = Vector3(-6.0 - 0.4 * q.ch.x, clampf(-tot, -66.0, 66.0) + q.get("look", 0.0), 0.0) + Vector3(q.get("nod", 0.0), 0, 0); g.ang.torso = g.goal.torso; g.ang.head = g.goal.head      # 顔は相手を見たまま
    g.bend()
    if not q.has("conv"): reach_down(g, maxf(was, 0.75)); low = maxf(0.0, was - g.s.crouch) * 0.62 * smoothstep(1.0, 1.3, was)      # low: 腰が高くなった分。前へ振る手は、その分だけ低くねらう
    if not q.has("conv"):      # 頭は傾けない。胴がどう傾いても、顔は水平のまま相手へ向ける
        var hb: Basis = (g.global_transform.basis.inverse() * g.parts.torso.global_transform.basis).orthonormalized(); var yw: float = tot + clampf(-tot, -74.0, 74.0) + q.get("look", 0.0); g.goal.head = (hb.inverse() * Basis.from_euler(Vector3(deg_to_rad(4.0), deg_to_rad(yw), 0))).get_euler() * 180.0 / PI; g.ang.head = g.goal.head; g.bend()
    var r := {}; var tb: Transform3D = g.global_transform.affine_inverse() * g.parts.torso.global_transform
    for s in ["R", "L"]:
        var a: Array = (q[s] as Array).duplicate(); var o: Vector3 = tb * (g.rest["arm" + s] as Transform3D).origin; var L_: float = (g.rest["fore" + s] as Transform3D).origin.length() + (g.rest["hand" + s] as Transform3D).origin.length()
        var dir := func(az: float, el: float) -> Vector3: return Vector3(sin(deg_to_rad(az)) * cos(deg_to_rad(el)), sin(deg_to_rad(el)), cos(deg_to_rad(az)) * cos(deg_to_rad(el)))
        if low > 0.0: a[1] -= rad_to_deg(asin(clampf(low / (a[2] * L_), 0.0, 0.62))) * smoothstep(-0.25, 0.30, cos(deg_to_rad(a[0]))) * (1.0 - smoothstep(0.0, 30.0, a[1]))
        var bl: float = q.get("b" + s, 0.0); var ax: Vector3 = dir.call(a[0], a[1]); var d: Vector3 = dir.call(a[0] + a[3], a[1]); var tg := Vector3(cos(deg_to_rad(a[0])), 0, -sin(deg_to_rad(a[0]))); var e := tg.rotated(d, deg_to_rad(a[4] * (1.0 if s == "R" else -1.0))); ax = conv * ax; d = conv * d; e = conv * e; tg = conv * tg
        r[s] = g.reach(s, o + ax * a[2] * L_, tg * (-1.0 if s == "R" else 1.0) * (1.0 - 2.0 * bl) + conv * Vector3(0, 0.25 - 0.45 * bl + 2.4 * bl * (1.0 - bl), 0), d, e)      # ひじは振りの後ろ側へ。振りかぶりでは先に出て、手と盾が後から付いてくる
        for k in r[s]: if g.goal.has(k): g.goal[k] = r[s][k]; g.ang[k] = r[s][k]
    g.bend(); return "ひじ R%.0f L%.0f 手首 R%.0f L%.0f 足 L%.2f R%.2f 胸%.0f 掌 R%.1f L%.1f" % [r.R.bend, r.L.bend, r.R.wrist, r.L.wrist, g.miss[0], g.miss[1], tot, g.parts.handR.global_transform.basis.x.normalized().y, -g.parts.handL.global_transform.basis.x.normalized().y]
## 大きく踏み込んで後ろ足が届かなくなったら、つま先を引きずって付いてこさせる
static func drag(g: Node3D, q: Dictionary) -> void:
    if maxf(g.miss[0], g.miss[1]) < 0.02: return
    for i in 2: var d: Vector3 = g.transform * Vector3([0.45, -0.45][i], 3.0, g.s.push) - q.feet[i].p; d.y = 0.0; q.feet[i].p += d.normalized() * minf(g.miss[i] * 1.35, d.length())
    dip = dip_was; put_swing(g, q)
const LOCK := 0.07
## 宙に浮いた体。H=腰の場所。腰を軸に、向き・前傾・横傾きを付ける。腕の向きは床から見た水平のまま
static func put_air(g: Node3D, p: Dictionary, H: Vector3, yaw: float, pitch: float, roll: float, legs: Array, toe: float) -> String:
    var R := Basis.from_euler(Vector3(deg_to_rad(pitch), yaw, deg_to_rad(roll))); g.yaw = yaw; g.rotation = Vector3(deg_to_rad(pitch), yaw, deg_to_rad(roll)); H.y = lerpf(H.y, rise(H.y), clampf(p.get("gr", 0.0), 0.0, 1.0)); g.position = H - R * Vector3(0, 3.12 - 0.62 * up(p.cr), 0)
    var q := p.duplicate(); q.merge({"hip": 0.0, "ul": 0.0, "ur": 0.0, "kl": 0.0, "kr": 0.0, "conv": R.inverse() * Basis(Vector3.UP, yaw), "nod": -clampf(pitch * 0.8, -20.0, 48.0), "feet": range(2).map(func(i): return {"p": g.transform * (legs[i] as Vector3) + g.hang(i), "yaw": yaw})}, true)
    if p.get("gr", 0.0) > 0.0: for i in 2: q.feet[i].p = (q.feet[i].p as Vector3).lerp(p.world[i], p.gr)      # 床に着いている割合
    var gr_: float = p.get("gr", 0.0); g.limp = [0, 1].map(func(i): return Vector3(deg_to_rad(lerpf(toe * (1.0 + 0.15 * i), -pitch, gr_)), 0, deg_to_rad(-roll * gr_)))
    for i in 2:      # つま先が床に入らない高さまで上げる
        var fp: Vector3 = q.feet[i].p; q.feet[i].p.y = maxf(fp.y, g.floor_y.call(fp) + 0.43 + 0.85 * absf(sin(deg_to_rad(pitch) + g.limp[i].x)))
    var m := put_swing(g, q)
    if maxf(g.miss[0], g.miss[1]) > 0.0:      # 残した足が脚の長さを超えたら、付け根の方へ寄せる
        for i in 2: var hp: Vector3 = g.transform * Vector3([0.45, -0.45][i], 3.0, 0); q.feet[i].p += (hp - q.feet[i].p).normalized() * (g.miss[i] * 1.12)
        m = put_swing(g, q)
    return m
static func mixq(A_: Dictionary, Z_: Dictionary, f: float) -> Dictionary:
    var q := {"turn": lerpf(A_.turn, Z_.turn, f), "cr": lerpf(A_.cr, Z_.cr, f), "tk": lerpf(A_.tk, Z_.tk, f), "ch": (A_.ch as Vector3).lerp(Z_.ch, f)}
    for s in ["R", "L"]: q[s] = range(5).map(func(i): return lerpf(A_[s][i], Z_[s][i], f))
    return q
static func mixb(a: String, z: String, f: float, sg: float) -> Dictionary:
    var A_: Dictionary = B[a]; var Z_: Dictionary = B[z]; if sg < 0.0: A_ = flip(A_); Z_ = flip(Z_)
    var q := {"turn": lerpf(A_.turn, Z_.turn, f), "cr": 0.0, "tk": lerpf(A_.tk, Z_.tk, f), "ch": (A_.ch as Vector3).lerp(Z_.ch, f)}
    for s in ["R", "L"]: q[s] = range(5).map(func(i): return lerpf(A_[s][i], Z_[s][i], f))
    return q
static func hip_at(K: Array, t: float) -> float: var h := seg(K, t + 0.05); return lerpf(h[0][2], h[1][2], h[2])
static func chase(D: Dictionary, t: float, dt: float, g: Node3D, me: Vector3, st: Dictionary) -> Dictionary:
    var K: Array = D.K; var HITS: Array = D.hits; var FROM: Array = D["from"]; var q := swing(K, t)
    if st.is_empty(): st.merge({"H": Vector3(g.position), "yaw": g.rotation.y, "v": 0.0, "gain": 1.0, "hip": q.hip, "key": -1.0, "feet": [{"p": Vector3(g.feet[0].p), "yaw": g.rotation.y}, {"p": Vector3(g.feet[1].p), "yaw": g.rotation.y}]}); st.H += Vector3(sin(st.yaw), 0, cos(st.yaw)) * q.hip
    var to: Vector3 = me - st.H; var off := angle_difference(st.yaw, PI + clampf(angle_difference(PI, atan2(to.x, to.z)), -1.45, 1.45)); var goal := 0.0; var n := 0
    while n < HITS.size() - 1 and t >= HITS[n]: n += 1
    if t >= FROM[n] and t < HITS[n] - LOCK:
        goal = clampf(off * 11.0, -4.2, 4.2); var rest_ := hip_at(K, HITS[n]) - hip_at(K, t); st.gain = lerpf(st.gain, clampf((Vector2(to.x, to.z).length() - D.reach[n]) / maxf(rest_, 0.2), 0.40, D.get("far", 2.1)), 1.0 - exp(-14.0 * dt))
    elif t > HITS[n] or n > 0 and t < FROM[n]: st.gain = move_toward(st.gain, 1.0, dt * 4.0)
    st.v = move_toward(st.v, goal, dt * (34.0 if goal != 0.0 else 44.0)); st.yaw += st.v * dt; var F := Vector3(sin(st.yaw), 0, cos(st.yaw)); var X := Vector3(F.z, 0, -F.x)
    st.pin = move_toward(st.get("pin", 0.0), 1.0 if D.get("pin", false) and t > 0.2 else 0.0, dt * 8.0); var free: float = 1.0 - st.pin
    var dz: float = q.hip - st.hip; st.hip = q.hip; st.H += F * dz * (st.gain if dz > 0.0 else 1.0) * free; st.H.x = clampf(st.H.x, -4.6, 4.6); st.H.z = clampf(st.H.z, -5.0, 10.0)      # 壁へは寄らない
    var h := seg(K, t + 0.05)
    for i in 2:
        var f: Dictionary = st.feet[i]; var z0: float = h[0][3 + i]; var z1: float = h[1][3 + i]
        if st.key != h[0][0]: f.from = f.p; f.fy = f.yaw; f["stay"] = st.pin > 0.5
        if step_out(K, HITS, n, t, i, f, st, F, X, q, dt): pass
        elif f.get("stay", false) or st.pin > 0.5 and absf(z1 - z0) <= 0.01: q[["ul", "ur"][i]] = 0.0; q[["kl", "kr"][i]] *= 0.55; f.p.y = 5.42; f.yaw = lerp_angle(f.yaw, st.yaw + deg_to_rad(q.turn) * 0.45, 1.0 - exp(-9.0 * dt))      # 足は置いたまま
        elif absf(z1 - z0) > 0.01:      # 踏み出す足: 着く時の腰の位置から、着く所を決める
            var u: float = h[2] if h[1][7] == "io" else clampf((t + 0.05 - h[0][0]) / (h[1][0] - h[0][0]) * 1.15, 0.0, 1.0); var land: Vector3 = st.H + F * ((h[1][2] - q.hip) * st.gain + z1 - h[1][2]) + X * (LX if i == 0 else -LX); land.y = 5.42; f.p = (f.from as Vector3).lerp(land, u); f.p.y = 5.42; f.yaw = lerp_angle(f.fy, st.yaw, u)
        else: var fy: float = st.yaw + deg_to_rad(q.turn) * 0.45; f.yaw = fy - clampf(angle_difference(f.yaw, fy), -0.30, 0.30)      # 着いた足は残し、ひねり過ぎた分だけつま先で回す
    st.key = h[0][0]; q["rig"] = D.get("rig", 1.0); q["feet"] = st.feet; var look := clampf(rad_to_deg(off) * 0.6, -24.0, 24.0) if goal != 0.0 else 0.0; st.look = lerpf(st.get("look", 0.0), look, 1.0 - exp(-10.0 * dt)); q["look"] = st.look
    if st.pin > 0.0:      # 前へ出ない分、腰を前後へ送って、体重を乗せて振る
        var sw := 0.0; for x in HITS: sw += exp(-pow((t - x) / 0.20, 2.0)) - 0.45 * exp(-pow((t - x + 0.42) / 0.22, 2.0))
        st.H_ = st.H + F * 0.34 * sw * st.pin
    g.rotation.y = st.yaw; g.yaw = st.yaw; g.position = (st.H_ if st.pin > 0.0 else st.H) - F * q.hip; return q
## 足を前後に開いて構える。振りかぶりの間に、残す足を後ろへ1歩引く。前へ出ずに振る時(pin)は、前へ出る足もここで踏みかえる
static func step_out(K: Array, HITS: Array, n: int, t: float, i: int, f: Dictionary, st: Dictionary, F: Vector3, X: Vector3, q: Dictionary, dt: float) -> bool:
    var pin: bool = st.pin > 0.5; var hit: float = HITS[n]
    if not f.has("s"):
        var k: Array = K[0]; for x in K: if x[0] >= hit: k = x; break
        var lead: bool = (float(k[3]) > float(k[4])) == (i == 0); if lead and not pin: return false
        var wait := 0.12 if lead else 0.0; if t < maxf(hit - 0.75, (HITS[n - 1] + 0.32) if n > 0 else 0.12) + wait or t > hit - (0.42 if pin else 0.50) + wait: return false
        var go_: float = 0.0 if pin else (hip_at(K, hit) - q.hip) * st.gain; var want: Vector3 = st.H + F * (0.80 if lead else (-0.80 if pin else minf(go_ - 1.15, 0.0))) + X * (LX if i == 0 else -LX); want.y = 5.42; var d: float = (want - (f.p as Vector3)).dot(F)
        if absf(d) < 0.25 or not pin and d > 0.0: return false
        f["s"] = 0.0; f["s0"] = f.p; f["s1"] = want; f["sy"] = f.yaw
    f.s = minf(1.0, f.s + dt / 0.28); var u: float = smoothstep(0.0, 1.0, f.s); f.p = (f.s0 as Vector3).lerp(f.s1, u); f.p.y = 5.42; f.yaw = lerp_angle(f.sy, st.yaw, u); f.from = f.p; f.fy = f.yaw; if pin: f["stay"] = true
    q[["ul", "ur"][i]] = 0.22 * sin(u * PI); q[["kl", "kr"][i]] = 14.0 * sin(u * PI)
    if f.s >= 1.0: f.erase("s")
    return true
## 技が終わった所へ、本体の置き場所を移す(見た目は動かない)
static func done(g: Node3D, z: float) -> void: g.position += g.transform.basis * Vector3(0, 0, z); g.s.push = 0.0; g.s.tilt = 0.0; g.s.rig = 0.0; g.s.tuck = 0.0; g.goal.head = g.ang.head; g.wide = [0.0, 0.0]; g.heel = [0.0, 0.0]; g.knee = 0.0; g.manual = false; g.s.crouch = CR[stance]

# ---- 宙と床をまたぐ動き。鍵 = {t:秒, H:腰, p:前傾, r:横傾き, q:姿勢, l:脚, toe, gr:床に着く割合, wall:盾を前へ, bloom:花の開き, spin, fa:花の面の下向き, stop:そこで止まる}
const LEGS := {"std": [Vector3(0.60, 0.42, 0.40), Vector3(-0.60, 0.42, -0.35)], "hang": [Vector3(0.50, 0.55, -0.25), Vector3(-0.48, 0.74, -0.55)], "trail": [Vector3(0.46, 0.50, -0.72), Vector3(-0.46, 0.80, -1.00)], "fwd": [Vector3(0.62, 0.62, 1.15), Vector3(-0.60, 0.80, 0.85)]}
const DEF := {"p": 0.0, "r": 0.0, "toe": 0.0, "gr": 0.0, "wall": 0.0, "bloom": 0.0, "spin": 0.0, "fa": 0.0, "st": 0.0}
## 鍵の間を、速さが途切れない曲線でつなぐ。山と谷、stop の鍵では速さが0になる
static func curve(K: Array, t: float, f: Callable) -> float:
    var i := 0
    while i < K.size() - 2 and t >= K[i + 1].t: i += 1
    var h: float = K[i + 1].t - K[i].t; var u := clampf((t - K[i].t) / h, 0.0, 1.0); var a: float = f.call(K[i]); var z: float = f.call(K[i + 1])
    var tan_ := func(j: int) -> float:
        if j <= 0 or j >= K.size() - 1 or K[j].get("stop", false): return 0.0
        var d0: float = (f.call(K[j]) - f.call(K[j - 1])) / (K[j].t - K[j - 1].t); var d1: float = (f.call(K[j + 1]) - f.call(K[j])) / (K[j + 1].t - K[j].t)
        return 0.0 if d0 * d1 <= 0.0 else 2.0 * d0 * d1 / (d0 + d1)
    var m0: float = tan_.call(i) * h; var m1: float = tan_.call(i + 1) * h; var u2 := u * u; var u3 := u2 * u
    return a * (2.0 * u3 - 3.0 * u2 + 1.0) + m0 * (u3 - 2.0 * u2 + u) + z * (3.0 * u2 - 2.0 * u3) + m1 * (u3 - u2)
static func pose_at(K: Array, t: float) -> Dictionary:
    var i := 0
    while i < K.size() - 2 and t >= K[i + 1].t: i += 1
    var u := smoothstep(0.0, 1.0, clampf((t - K[i].t) / (K[i + 1].t - K[i].t), 0.0, 1.0)); if K[i + 1].get("fast", false): u = 1.0 - pow(1.0 - clampf((t - K[i].t) / (K[i + 1].t - K[i].t), 0.0, 1.0), 2.0)
    return mixq(kb(K[i].q), kb(K[i + 1].q), u)
static func fly_put(g: Node3D, K: Array, t: float, yaw: float) -> Dictionary:
    var o := {}; for k in DEF: o[k] = curve(K, t, func(d): return d.get(k, DEF[k]))
    var H := Vector3(curve(K, t + 0.03, func(d): return d.H.x), curve(K, t + 0.03, func(d): return d.H.y), curve(K, t + 0.03, func(d): return d.H.z))      # 腰が先、腕が後
    var q := pose_at(K, t - 0.03); var qo := pose_at(K, t - 0.075); q.L = qo.L; var lg := []; for i in 2: lg.append(Vector3(curve(K, t, func(d): return LEGS[d.get("l", "std")][i].x), curve(K, t, func(d): return LEGS[d.get("l", "std")][i].y), curve(K, t, func(d): return LEGS[d.get("l", "std")][i].z)))
    var i0 := 0
    while i0 < K.size() - 2 and t >= K[i0 + 1].t: i0 += 1
    var anc: Dictionary = K[i0]; if K[i0].get("gr", 0.0) < 0.99: for j in range(i0 + 1, K.size()): if K[j].get("gr", 0.0) >= 0.99: anc = K[j]; break
    var A_: Vector3 = anc.get("a", anc.H); var yb := Basis(Vector3.UP, anc.get("ay", yaw)); q["gr"] = clampf(o.gr, 0.0, 1.0); q["world"] = range(2).map(func(i): return Vector3(A_.x, 5.0, A_.z) + yb * (LEGS.std[i] as Vector3)); 
    for i in 2:      # st: 足を前後に開く。前の足が先、後ろの足が後。動く間だけ床から離れる
        var late := 0.0 if i == 0 else 0.07; var sv := func(x: float) -> float: return curve(K, x - late, func(d): return d.get("st", 0.0))
        var k_: float = sv.call(t); var sp: float = absf(sv.call(t + 0.02) - sv.call(t - 0.02)) / 0.04
        q.world[i] += yb * Vector3(0, minf(0.20, sp * 0.05), k_ * (0.50 if i == 0 else -0.55)); q.world[i].y += g.floor_y.call(q.world[i]) - 5.0
    var R := Basis.from_euler(Vector3(deg_to_rad(o.p), yaw, deg_to_rad(o.r))); g.front_on = true; g.front_b = R.inverse() * Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, deg_to_rad(o.fa)); g.s.wall = clampf(o.wall, 0.0, 1.0); g.s.bloom = o.bloom; g.s.spin = o.spin
    o["H"] = H; o["msg"] = put_air(g, q, H, yaw, o.p, o.r, lg, o.toe); return o
