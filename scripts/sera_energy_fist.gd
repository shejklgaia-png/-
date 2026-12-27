extends RefCounted
## 格闘腕（蕾兎・樽兎・藤兎）の拳をつつむエネルギー。腕の先の結晶・砲口・花の芯から出て、殴る瞬間だけ大きくふくらむ。
## 形は式で作る。明るさは動きの表の命中のコマから決めるので、攻撃の時間や当たりには影響しない。
const Order = preload("res://scripts/render_order_policy.gd")
const LOOK := {
    "RAI": {"rim": Color(1.0, 0.10, 0.58), "core": Color(1.0, 0.86, 0.95), "bands": 4.0, "flow": 16.0},
    "TAR": {"rim": Color(0.05, 0.78, 0.86), "core": Color(0.90, 1.0, 0.98), "bands": 6.0, "flow": 8.0},
    "FUJ": {"rim": Color(0.55, 0.20, 1.0), "core": Color(1.0, 0.84, 0.98), "bands": 2.0, "flow": 5.0}}
const REST := 0.16    # 構えている時の、ほのかな光
const GUARD := 0.55
const RISE := 14.0    # 命中の何コマ前から光り始めるか
const FADE := 13.0
const BURST := 15.0   # 重い一撃のはじける輪が見えているコマ数
var joints := {}
var worn := ""
var built := {}       # 機体 → {R・L: {root, parts:[MeshInstance3D], mats}}
var bursts := {}
var turn := 0.0

func bind(all_joints: Dictionary) -> void:
    joints = all_joints

## arms=今の腕 clip=今の動き info=攻撃の表(攻撃中でなければ空) f=攻撃のコマ
func present(arms: String, guard: bool, info: Dictionary, f: float, delta: float) -> void:
    if arms != worn:
        for side: String in built.get(worn, {}):
            (built[worn][side].root as Node3D).visible = false
        _stop_bursts()
        worn = arms if LOOK.has(arms) else ""
    if worn.is_empty() or not joints.has("Hand_R"):
        return
    if not built.has(worn):
        _build(worn)
    turn = fposmod(turn + delta, 1000.0)
    for side: String in ["R", "L"]:
        var glow := GUARD if guard else REST
        var swell := 0.0
        var hits: Array = info.get("hits", [])
        for i in hits.size():
            if not str(info.sides[i]).contains(side):
                continue
            var off := f - float(hits[i])
            var big := 1.0 if _heavy(info, i) else 0.72
            swell = maxf(swell, big * smoothstep(-RISE, -1.0, off) * (1.0 - smoothstep(2.0, FADE, off)))
            if _heavy(info, i):
                _burst(side, i, off)
        _shape(worn, side, glow, swell)
    if (info.get("hits", []) as Array).is_empty():
        _stop_bursts()

func _heavy(info: Dictionary, i: int) -> bool:
    return (info.heavy as Array).any(func(x: Variant) -> bool: return int(x) == i)

func _shape(arms: String, side: String, glow: float, swell: float) -> void:
    var own: Dictionary = built[arms][side]
    var root: Node3D = own.root
    root.visible = true
    var way := 1.0 if side == "R" else -1.0
    var size := Vector3.ONE
    match arms:
        "RAI": # つぼみ：細く長く伸びて突く
            size = Vector3(0.62 + 0.62 * swell, 0.86 + 0.20 * swell, 0.86 + 0.20 * swell)
            (own.parts[1] as Node3D).rotation.x = way * turn * (3.0 + 16.0 * swell)
        "TAR": # たる：ひと回り大きな拳になる
            size = Vector3.ONE * (0.84 + 0.42 * swell)
            (own.parts[1] as Node3D).scale = Vector3.ONE * (1.0 + 0.05 * sin(turn * 9.0))
            var jet: Node3D = own.parts[2]
            jet.visible = swell > 0.05
            jet.scale = Vector3(maxf(0.05, swell) * (1.0 + 0.10 * sin(turn * 71.0)), 1.0, 1.0)
        "FUJ": # 花：閉じた花びらが、打つ瞬間に開く
            size = Vector3(1.12 - 0.24 * swell, 0.60 + 0.66 * swell, 0.60 + 0.66 * swell)
            (own.parts[0] as Node3D).rotation.x = way * turn * (1.2 + 5.0 * swell)
            (own.parts[1] as Node3D).rotation.x = -way * turn * (1.8 + 7.0 * swell)
    root.scale = size
    for mat: ShaderMaterial in own.mats:
        mat.set_shader_parameter("power", clampf(glow + swell, 0.0, 1.0))

func _burst(side: String, index: int, off: float) -> void:
    var key := side + str(index)
    if off < 0.0 or off > BURST:
        if bursts.has(key):
            (bursts[key].node as Node3D).visible = false
            bursts[key].live = false
        return
    if not bursts.has(key):
        var node := MeshInstance3D.new()
        node.top_level = true
        node.mesh = _burst_mesh(worn)
        _dress(node, _material(worn))
        joints["Hand_" + side].add_child(node)
        bursts[key] = {"node": node, "live": false}
    var one: Dictionary = bursts[key]
    var at: MeshInstance3D = one.node
    if not one.live:
        one.live = true
        var hand: Node3D = joints["Hand_" + side]
        var way := 1.0 if side == "R" else -1.0
        # 輪は、殴った向きへ正面を向けて広がる
        var basis_now := hand.global_basis.orthonormalized()
        at.global_transform = Transform3D(basis_now * Basis(Vector3.UP, 0.0 if way > 0.0 else PI), hand.to_global(Vector3(way * 0.16, 0.0, 0.0)))
        one.rest = at.global_transform
    at.visible = true
    var grow := 1.0 - pow(1.0 - clampf(off / BURST, 0.0, 1.0), 2.6)
    at.global_transform = (one.rest as Transform3D).scaled_local(Vector3.ONE * (0.25 + 1.0 * grow))
    (at.material_override as ShaderMaterial).set_shader_parameter("power", 0.95 * (1.0 - smoothstep(0.35, 1.0, off / BURST)))

func _stop_bursts() -> void:
    for key: String in bursts:
        (bursts[key].node as Node).queue_free()
    bursts.clear()

# ---- 形
func _material(arms: String) -> ShaderMaterial:
    var mat := ShaderMaterial.new()
    mat.shader = preload("res://assets/arms/energy.gdshader")
    mat.render_priority = Order.SLASH_SURFACE
    for name: String in LOOK[arms]:
        mat.set_shader_parameter(name, LOOK[arms][name])
    return mat

func _dress(piece: MeshInstance3D, mat: ShaderMaterial) -> void:
    piece.material_override = mat
    piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    piece.add_to_group("no_outline")
    piece.set_meta("no_outline", true)

func _build(arms: String) -> void:
    built[arms] = {}
    for side: String in ["R", "L"]:
        var root := Node3D.new()
        root.name = "Energy_%s_%s" % [arms, side]
        joints["Hand_" + side].add_child(root)
        var parts: Array = []
        var mats: Array = []
        for shape: Mesh in _meshes(arms, 1.0 if side == "R" else -1.0):
            var piece := MeshInstance3D.new()
            piece.mesh = shape
            var mat := _material(arms)
            _dress(piece, mat)
            root.add_child(piece)
            parts.append(piece)
            mats.append(mat)
        built[arms][side] = {"root": root, "parts": parts, "mats": mats}

static func _meshes(arms: String, way: float) -> Array:
    match arms:
        "RAI":
            return [_lathe([[-0.20, 0.120, 0.0], [-0.08, 0.158, 0.45], [0.06, 0.140, 0.8], [0.20, 0.088, 1.0], [0.36, 0.036, 1.0], [0.50, 0.001, 1.0]], 6, way, 0.9),
                _petals(4, way, [[-0.26, 0.120, 0.004, 0.0], [-0.12, 0.185, 0.050, 0.7], [0.06, 0.178, 0.052, 0.95], [0.24, 0.112, 0.034, 1.0], [0.44, 0.030, 0.004, 1.0]], 1.5)]
        "TAR":
            return [_lathe([[-0.32, 0.190, 0.0], [-0.20, 0.228, 0.32], [-0.04, 0.252, 0.62], [0.10, 0.246, 0.85], [0.20, 0.190, 1.0], [0.25, 0.100, 1.0], [0.265, 0.001, 0.9]], 12, way, 0.0),
                _hoops([[-0.19, 0.262], [-0.02, 0.290], [0.13, 0.274]], 0.030, way),
                _jets(way)]
    return [_petals(6, way, [[-0.10, 0.060, 0.010, 0.0], [0.03, 0.150, 0.075, 0.7], [0.14, 0.235, 0.105, 0.95], [0.22, 0.300, 0.066, 1.0], [0.25, 0.345, 0.004, 1.0]], 0.25),
        _petals(5, way, [[-0.06, 0.040, 0.010, 0.2], [0.08, 0.095, 0.058, 0.9], [0.20, 0.140, 0.060, 1.0], [0.30, 0.155, 0.004, 1.0]], -0.35),
        _lathe([[-0.10, 0.060, 0.3], [0.02, 0.105, 0.9], [0.12, 0.100, 1.0], [0.20, 0.050, 1.0], [0.225, 0.001, 1.0]], 8, way, 0.0)]

static func _tool() -> SurfaceTool:
    var tool := SurfaceTool.new()
    tool.begin(Mesh.PRIMITIVE_TRIANGLES)
    return tool

static func _quad(tool: SurfaceTool, p: Array, uv: Array, a: Array) -> void:
    var face := (p[1] - p[0] as Vector3).cross(p[2] - p[0] as Vector3)
    if face.length_squared() < 1e-12:
        face = (p[2] - p[0] as Vector3).cross(p[3] - p[0] as Vector3)
    for i: int in [0, 1, 2, 0, 2, 3]:
        tool.set_normal(face.normalized())
        tool.set_uv(uv[i])
        tool.set_color(Color(1, 1, 1, a[i]))
        tool.add_vertex(p[i])

# rows=[腕の先へ向かう位置, 太さ, 濃さ]。腕の軸のまわりに回した面。twist は先へ向かうねじり
static func _lathe(rows: Array, count: int, way: float, twist: float) -> Mesh:
    var tool := _tool()
    for i in rows.size() - 1:
        for k in count:
            var p: Array = []
            var uv: Array = []
            var a: Array = []
            for at: Array in [[i, k], [i + 1, k], [i + 1, k + 1], [i, k + 1]]:
                var row: Array = rows[at[0]]
                var share := float(at[0]) / (rows.size() - 1)
                var angle: float = TAU * at[1] / count + twist * share
                p.append(Vector3(way * row[0], cos(angle) * row[1], sin(angle) * row[1]))
                uv.append(Vector2(float(at[1]) / count, share))
                a.append(row[2])
            _quad(tool, p, uv, a)
    return tool.commit()

# rows=[位置, 軸からの距離, 花びらの半幅, 濃さ]
static func _petals(count: int, way: float, rows: Array, twist: float) -> Mesh:
    var tool := _tool()
    for n in count:
        for i in rows.size() - 1:
            for half: float in [-1.0, 1.0]:
                var p: Array = []
                var uv: Array = []
                var a: Array = []
                for at: Array in [[i, 0.0], [i + 1, 0.0], [i + 1, half], [i, half]]:
                    var row: Array = rows[at[0]]
                    var share := float(at[0]) / (rows.size() - 1)
                    var angle: float = TAU * n / count + twist * share
                    var out := Vector3(0.0, cos(angle), sin(angle))
                    var across := Vector3(0.0, -sin(angle), cos(angle))
                    # 花びらは、縁が少し内へ丸まる
                    p.append(Vector3(way * row[0], 0.0, 0.0) + out * (row[1] - absf(at[1]) * row[2] * 0.45) + across * at[1] * row[2])
                    uv.append(Vector2(0.25 * at[1], share))
                    a.append(row[3])
                _quad(tool, p, uv, a)
    return tool.commit()

static func _hoops(rows: Array, wide: float, way: float) -> Mesh:
    var tool := _tool()
    for row: Array in rows:
        for k in 16:
            var p: Array = []
            var uv: Array = []
            for at: Array in [[-0.5, k], [0.5, k], [0.5, k + 1], [-0.5, k + 1]]:
                var angle: float = TAU * at[1] / 16.0
                p.append(Vector3(way * (row[0] + at[0] * wide), cos(angle) * row[1], sin(angle) * row[1]))
                uv.append(Vector2(at[1] / 16.0, 0.5 + at[0]))
            _quad(tool, p, uv, [1.0, 1.0, 1.0, 1.0])
    return tool.commit()

# たるの後ろのふちから吹く噴射。先で消える
static func _jets(way: float) -> Mesh:
    var tool := _tool()
    for n in 5:
        var angle: float = TAU * (n + 0.5) / 5.0
        var centre := Vector3(0.0, cos(angle), sin(angle)) * 0.165
        for k in 6:
            for i in 2:
                var rows := [[-0.30, 0.046, 1.0], [-0.46, 0.036, 0.75], [-0.86, 0.001, 0.0]]
                var p: Array = []
                var uv: Array = []
                var a: Array = []
                for at: Array in [[i, k], [i + 1, k], [i + 1, k + 1], [i, k + 1]]:
                    var row: Array = rows[at[0]]
                    var side: float = TAU * at[1] / 6.0
                    p.append(centre + Vector3(way * row[0], cos(side) * row[1], sin(side) * row[1]))
                    uv.append(Vector2(at[1] / 6.0, at[0] * 0.5))
                    a.append(row[2])
                _quad(tool, p, uv, a)
    return tool.commit()

# 重い一撃ではじける形：蕾兎=結晶の破片の星 樽兎=二重の衝撃の輪 藤兎=散る花びら
static func _burst_mesh(arms: String) -> Mesh:
    if arms == "TAR":
        var tool := _tool()
        for ring: Array in [[0.60, 0.74, 0.0], [0.34, 0.42, 0.10]]:
            for k in 24:
                var p: Array = []
                var uv: Array = []
                for at: Array in [[0, k], [1, k], [1, k + 1], [0, k + 1]]:
                    var angle: float = TAU * at[1] / 24.0
                    p.append(Vector3(ring[2], cos(angle), sin(angle)) * Vector3(1.0, ring[at[0]], ring[at[0]]))
                    uv.append(Vector2(at[1] / 24.0, at[0]))
                _quad(tool, p, uv, [0.35, 1.0, 1.0, 0.35])
        return tool.commit()
    if arms == "RAI":
        return _petals(8, 1.0, [[0.02, 0.26, 0.004, 0.5], [0.06, 0.44, 0.066, 1.0], [0.10, 0.84, 0.002, 1.0]], 0.0)
    return _petals(10, 1.0, [[0.0, 0.30, 0.008, 0.2], [0.05, 0.46, 0.085, 1.0], [0.05, 0.62, 0.085, 1.0], [-0.02, 0.76, 0.006, 1.0]], 0.5)
