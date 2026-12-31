extends RefCounted
## 体つきをスカベンジャー（PAK）のバランスへ寄せる変形（2026-12-27 ユーザー採用。試作は Create_Tool の tools/body_balance r6）。
## モデルの原本（GLB）と関節の位置は変えない。読み込んだ部品の頂点を、高さごとの太さの倍率で動かす。頭の大きさは sera_modular_armor.gd の HEAD_FIT。
## 値を作る道具は Create_Tool の tools/body_balance/shape.py。

## core は床からの高さ 0.92m から 0.055m ごと、leg は 0.14m から 0.065m ごと、arm は中心から 0.20m から 0.05m ごとの [幅, 厚み]（腕は [縦, 前後]）。
## foot・hand は足首・手首を中心にした倍率。neck は首を伸ばす長さ(m)。pack は背部の倍率。
const SETS := {
    "WHT": { # セラホワイト
        "core": [0.726, 0.888, 0.726, 0.888, 0.726, 0.888, 0.746, 0.898, 0.831, 0.940, 0.924, 0.986, 0.963, 1.005, 0.986, 1.016, 1.029, 1.038, 1.069, 1.059, 1.083, 1.065, 1.076, 1.062, 1.061, 1.055, 1.050, 1.050, 1.050, 1.050, 1.050, 1.050],
        "leg": [0.898, 0.991, 0.898, 0.991, 0.898, 0.991, 0.898, 0.991, 0.898, 0.991, 0.898, 0.991, 0.905, 0.999, 0.930, 1.027, 0.968, 1.068, 1.010, 1.115, 1.051, 1.159, 1.082, 1.194, 1.096, 1.210, 1.097, 1.210, 1.097, 1.210, 1.097, 1.210],
        "arm": [1.069, 1.244, 1.069, 1.244, 1.069, 1.244, 1.069, 1.244, 1.064, 1.222, 1.049, 1.160, 1.030, 1.078, 1.011, 0.999, 0.997, 0.943, 0.994, 0.929, 0.994, 0.929, 0.994, 0.929, 0.994, 0.929],
        "foot": Vector3(0.8449, 1.0004, 1.0600), "hand": 0.8445, "neck": 0.0371, "pack": 1.0336},
    "D02": { # 破損セラホワイト。オープニングの機体。手と背部は、演出と道具の位置に合わせてあるので変えない
        "core": [0.726, 0.888, 0.726, 0.888, 0.726, 0.888, 0.746, 0.898, 0.831, 0.940, 0.924, 0.986, 0.963, 1.005, 0.986, 1.016, 1.029, 1.038, 1.069, 1.059, 1.083, 1.065, 1.076, 1.062, 1.061, 1.055, 1.050, 1.050, 1.050, 1.050, 1.050, 1.050],
        "leg": [0.898, 0.991, 0.898, 0.991, 0.898, 0.991, 0.898, 0.991, 0.898, 0.991, 0.898, 0.991, 0.905, 0.999, 0.930, 1.027, 0.968, 1.068, 1.010, 1.115, 1.051, 1.159, 1.082, 1.194, 1.096, 1.210, 1.097, 1.210, 1.097, 1.210, 1.097, 1.210],
        "arm": [1.069, 1.244, 1.069, 1.244, 1.069, 1.244, 1.069, 1.244, 1.064, 1.222, 1.049, 1.160, 1.030, 1.078, 1.011, 0.999, 0.997, 0.943, 0.994, 0.929, 0.994, 0.929, 0.994, 0.929, 0.994, 0.929],
        "foot": Vector3(0.8449, 1.0004, 1.0600), "hand": 1.0, "neck": 0.0371, "pack": 1.0000},
    "FIN": { # ミリタリー
        "core": [0.700, 0.789, 0.700, 0.789, 0.700, 0.789, 0.726, 0.807, 0.833, 0.884, 0.951, 0.968, 1.000, 1.002, 0.992, 0.975, 0.977, 0.922, 0.964, 0.874, 0.959, 0.858, 0.959, 0.858, 0.959, 0.858, 0.959, 0.858, 0.959, 0.858, 0.959, 0.858],
        "leg": [0.976, 0.793, 0.976, 0.793, 0.976, 0.793, 0.976, 0.793, 0.976, 0.793, 0.976, 0.793, 0.978, 0.796, 0.986, 0.807, 0.999, 0.824, 1.013, 0.843, 1.027, 0.860, 1.037, 0.874, 1.042, 0.880, 1.042, 0.881, 1.042, 0.881, 1.042, 0.881],
        "arm": [0.816, 0.866, 0.816, 0.866, 0.816, 0.866, 0.816, 0.866, 0.828, 0.870, 0.860, 0.880, 0.903, 0.893, 0.945, 0.906, 0.974, 0.916, 0.981, 0.918, 0.981, 0.918, 0.981, 0.918, 0.981, 0.918],
        "foot": Vector3(0.7960, 0.9936, 0.8536), "hand": 0.9624, "neck": 0.0414, "pack": 0.9496},
    "ARIA": { # アリア
        "core": [0.795, 0.951, 0.795, 0.951, 0.795, 0.951, 0.805, 0.966, 0.847, 1.029, 0.893, 1.099, 0.913, 1.128, 0.944, 1.106, 1.004, 1.066, 1.059, 1.028, 1.078, 1.015, 1.072, 1.015, 1.059, 1.015, 1.050, 1.015, 1.050, 1.015, 1.050, 1.015],
        "leg": [1.048, 0.900, 1.048, 0.900, 1.048, 0.900, 1.048, 0.900, 1.048, 0.900, 1.048, 0.900, 1.052, 0.909, 1.067, 0.942, 1.088, 0.992, 1.113, 1.047, 1.136, 1.100, 1.154, 1.141, 1.162, 1.160, 1.162, 1.160, 1.162, 1.160, 1.162, 1.160],
        "arm": [0.894, 0.914, 0.894, 0.914, 0.894, 0.914, 0.894, 0.914, 0.920, 0.934, 0.993, 0.991, 1.089, 1.065, 1.182, 1.137, 1.248, 1.187, 1.264, 1.200, 1.264, 1.200, 1.264, 1.200, 1.264, 1.200],
        "foot": Vector3(0.8634, 1.0004, 0.9961), "hand": 0.8359, "neck": 0.0480, "pack": 1.0342},
}
const HAND_SCALE := &"sera_hand_scale"
const KNOTS := {"core": [0.92, 0.055], "leg": [0.14, 0.065], "arm": [0.20, 0.05]}
## 基準姿勢の関節（床から、右側。左はXを反転）。3機とも同じ。
const JOINTS := {
    "Waist": Vector3(0.0, 1.0511, 0.0), "Torso": Vector3(0.0, 1.1983, -0.019), "Abdomen_1": Vector3(0.0, 1.1983, -0.019),
    "Abdomen_2": Vector3(0.0, 1.2616, -0.016), "Chest": Vector3(0.0, 1.3312, -0.0127),
    "HipArmor": Vector3(0.16, 1.1881, 0.158), "Thigh": Vector3(0.1741, 1.0463, 0.0),
    "LowerLeg": Vector3(0.1741, 0.8026, 0.0348), "Knee": Vector3(0.1741, 0.8026, 0.0348), "KneeArmor": Vector3(0.1741, 0.8026, 0.0348),
    "Shoulder": Vector3(0.2643, 1.4816, 0.0633), "UpperArm": Vector3(0.2643, 1.4816, 0.0633),
    "Forearm": Vector3(0.5087, 1.4816, 0.0633), "Elbow": Vector3(0.5087, 1.4816, 0.0633)}
## 太さを変える時の中心の線（高さの順）。腕は横一直線。
const LINES := {
    "core": [Vector3(0.0, 1.0511, 0.0), Vector3(0.0, 1.1983, -0.019), Vector3(0.0, 1.3312, -0.0127), Vector3(0.0, 1.5718, 0.019)],
    "leg": [Vector3(0.1741, 0.2343, 0.0681), Vector3(0.1741, 0.8026, 0.0348), Vector3(0.1741, 1.0463, 0.0)]}
## アリアの胴だけ、えりが低い。胸の骨から首の骨までを伸ばして、ほかと同じ高さにする。[始まり, 終わり, 伸ばす長さ]（床から m）
const COLLAR := {"ARIA": [1.3312, 1.5478, 0.0241]}


static func has(set_id: String) -> bool:
    return SETS.has(set_id)


## 頭を持ち上げる長さ。頭パーツで決まる。
static func neck(head: String) -> float:
    return float(SETS[head]["neck"]) if SETS.has(head) else 0.0


## えりが上がった分。首の座を持ち上げる。胴で決まる。
static func collar(torso: String) -> float:
    return float(COLLAR[torso][2]) if COLLAR.has(torso) else 0.0


## 手の大きさ。握りの位置も同じ比率で手首へ寄せる。
static func hand(arms: String) -> float:
    if not SETS.has(arms) or load("res://scripts/sera_modular_armor.gd").is_high(arms): # 高精細の手は仕上がりの寸法
        return 1.0
    return float(SETS[arms]["hand"])


static func pack(booster: String) -> float:
    return float(SETS[booster]["pack"]) if SETS.has(booster) else 1.0


static func mesh_hand(mesh: Mesh) -> float:
    return float(mesh.get_meta(HAND_SCALE, 1.0))


## 手首に近い前腕の、甲の高さの倍率。盾と、前腕に載せる剣の座に使う。
static func forearm(arms: String) -> float:
    return _size(SETS[arms]["arm"], 0.20, 0.05, 0.68).x if SETS.has(arms) else 1.0


## 胸の骨から見た点が、胴の太さの変化でどれだけ動くか。背部の座と中継ぎに使う。
static func on_chest(torso: String, p: Vector3) -> Vector3:
    if not SETS.has(torso):
        return Vector3.ZERO
    var root: Vector3 = JOINTS["Chest"]
    return _place(SETS[torso]["core"], COLLAR.get(torso, []), root + p)[0] - root - p


## 読み込んだ部品（sera_modular_armor.gd の _read_templates の形）の形を変える。
static func bend(set_id: String, parts: Array) -> void:
    if not SETS.has(set_id):
        return
    var shape: Dictionary = SETS[set_id]
    for part: Dictionary in parts:
        var slot := String(part["slot"])
        var joint := String(part["joint"])
        var side := -1.0 if joint.ends_with("_L") else 1.0
        var bone := joint.trim_suffix("_L").trim_suffix("_R")
        if slot == "head" and bone == "Neck":
            part["geometry"] = _stretch(part["geometry"], set_id)
        elif bone in ["Hand", "Foot"]:
            var size: Vector3 = shape["foot"] if bone == "Foot" else Vector3.ONE * float(shape["hand"])
            if not size.is_equal_approx(Vector3.ONE):
                part["geometry"] = _scaled(part["geometry"], size)
                if bone == "Hand": # 指の動きは、元の大きさの点の位置で部品を見分ける
                    (part["geometry"] as Mesh).set_meta(HAND_SCALE, size.x)
        elif slot in ["torso", "arms", "legs"] and JOINTS.has(bone):
            var chain := "arm" if slot == "arms" and bone != "Chest" else "leg" if slot == "legs" and bone != "Waist" else "core"
            part["geometry"] = _bent(part["geometry"], shape[chain], chain, JOINTS[bone], side, COLLAR.get(set_id, []))


static func _size(rows: Array, from: float, step: float, t: float) -> Vector2:
    var u := clampf((t - from) / step, 0.0, rows.size() / 2.0 - 1.0)
    var i := mini(int(u), rows.size() / 2 - 2)
    return Vector2(rows[i * 2], rows[i * 2 + 1]).lerp(Vector2(rows[i * 2 + 2], rows[i * 2 + 3]), u - i)


## 胴の1点。[動いた後の点, その場の倍率]
static func _place(rows: Array, tall: Array, p: Vector3) -> Array:
    var line: Array = LINES["core"]
    var i := 0
    while i < line.size() - 2 and p.y > line[i + 1].y:
        i += 1
    var axis := lerpf(line[i].z, line[i + 1].z, clampf((p.y - line[i].y) / (line[i + 1].y - line[i].y), 0.0, 1.0))
    var y := p.y
    var slope := 1.0
    if not tall.is_empty():
        y += float(tall[2]) * clampf((p.y - float(tall[0])) / (float(tall[1]) - float(tall[0])), 0.0, 1.0)
        if p.y > float(tall[0]) and p.y < float(tall[1]):
            slope += float(tall[2]) / (float(tall[1]) - float(tall[0]))
    var size := _size(rows, 0.92, 0.055, y)
    return [Vector3(p.x * size.x, y, axis + (p.z - axis) * size.y), Vector3(size.x, slope, size.y)]


static func _bent(mesh: Mesh, rows: Array, chain: String, joint: Vector3, side: float, tall: Array) -> Mesh:
    var data := mesh.surface_get_arrays(0)
    var at: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
    var up: PackedVector3Array = data[Mesh.ARRAY_NORMAL]
    var root := Vector3(joint.x * side, joint.y, joint.z)
    var from: float = KNOTS[chain][0]
    var step: float = KNOTS[chain][1]
    for i in at.size():
        var p := root + at[i]
        var size := Vector3.ONE
        if chain == "core":
            var moved := _place(rows, tall, p)
            p = moved[0]
            size = moved[1]
        elif chain == "arm":
            var s := _size(rows, from, step, p.x * side)
            size = Vector3(1.0, s.x, s.y)
            p.y = joint.y + (p.y - joint.y) * s.x
            p.z = joint.z + (p.z - joint.z) * s.y
        else:
            var line: Array = LINES["leg"]
            var k := 0 if p.y < line[1].y else 1
            var axis: Vector3 = line[k].lerp(line[k + 1], clampf((p.y - line[k].y) / (line[k + 1].y - line[k].y), 0.0, 1.0))
            var s := _size(rows, from, step, p.y)
            size = Vector3(s.x, 1.0, s.y)
            p.x = axis.x * side + (p.x - axis.x * side) * s.x
            p.z = axis.z + (p.z - axis.z) * s.y
        at[i] = p - root
        up[i] = (up[i] / size).normalized()
    return _made(mesh, data, at, up)


static func _scaled(mesh: Mesh, size: Vector3) -> Mesh:
    var data := mesh.surface_get_arrays(0)
    var at: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
    var up: PackedVector3Array = data[Mesh.ARRAY_NORMAL]
    for i in at.size():
        at[i] *= size
        up[i] = (up[i] / size).normalized()
    return _made(mesh, data, at, up)


## 首の部品。頭と同じ大きさにして、上の端が頭に付いていくように伸ばす。
static func _stretch(mesh: Mesh, set_id: String) -> Mesh:
    var fit := float(load("res://scripts/sera_modular_armor.gd").HEAD_FIT[set_id][0])
    var top := maxf(mesh.get_aabb().end.y * fit, 0.02)
    return _scaled(mesh, Vector3(fit, fit * (1.0 + float(SETS[set_id]["neck"]) / top), fit))


static func _made(mesh: Mesh, data: Array, at: PackedVector3Array, up: PackedVector3Array) -> Mesh:
    data[Mesh.ARRAY_VERTEX] = at
    data[Mesh.ARRAY_NORMAL] = up
    var made := ArrayMesh.new()
    made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data)
    made.surface_set_material(0, mesh.surface_get_material(0))
    made.resource_name = mesh.resource_name
    for key in mesh.get_meta_list():
        made.set_meta(key, mesh.get_meta(key))
    return made
