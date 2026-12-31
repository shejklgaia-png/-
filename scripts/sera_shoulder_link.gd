extends RefCounted
## 引き出した肩と胸の間をつなぐ、黒い関節。胸の受けに立つ縦の軸、伸び縮みする腕、肩の側の玉の3つで見せる。
## 形は全機共通。機体ごとの値は、受けの場所、太さ、暗い色を取る絵の点だけ。引いていない時は隠すので、描く回数も増えない。
## 値は右側の胸の座標(m)。from=胸の受け, to=肩の側の端(肩の骨から見た位置), size=太さの倍率, tone=[暗い, 中, 縁]の絵の点, donor=色を借りる部品
const FITS := {
    "WHT": {"from": Vector3(0.190, 0.150, 0.070), "to": Vector3(-0.030, 0.0, -0.004), "size": 1.0, "donor": "Ceramic_and_Frame",
        "tone": [Vector2(0.0049, 0.0107), Vector2(0.0869, 0.0107), Vector2(0.2393, 0.0107)]},
    "R07": {"from": Vector3(0.300, 0.232, 0.030), "to": Vector3(0.020, -0.070, -0.050), "size": 1.35, "donor": "Frame",
        "tone": [Vector2(0.14, 0.5), Vector2(0.20, 0.5), Vector2(0.33, 0.5)]},
}
const SHOW := 0.004 # この長さ(m)より出たら見せる

var _pieces := {} # side -> [胸の側, 肩の側]
var _worn := ""
static var _shapes := {}

func present(nodes: Dictionary, torso: String, arms: String, out: Dictionary) -> void:
    var chest: Node3D = nodes["Chest"]
    var key := arms if FITS.has(arms) and torso == arms else ""
    if key != _worn or (key != "" and not is_instance_valid(_pieces.get("R", [null])[0])):
        _build(nodes, key)
    if key == "":
        return
    var fit: Dictionary = FITS[key]
    for side: String in ["R", "L"]:
        var pair: Array = _pieces[side]
        var move: Vector3 = out[side]
        var shown := move.length() > SHOW
        for piece: MeshInstance3D in pair:
            piece.visible = shown
        if not shown:
            continue
        var s := 1.0 if side == "R" else -1.0
        var mirror := Vector3(s, 1.0, 1.0)
        var from: Vector3 = (fit["from"] as Vector3) * mirror
        var shoulder: Node3D = nodes["Shoulder_" + side]
        var to: Vector3 = shoulder.position + (fit["to"] as Vector3) * mirror
        var way := to - from
        var long := way.length()
        # 縦の軸は立てたまま、腕だけ向ける
        var ahead := way / maxf(long, 0.001)
        var across := Vector3.UP.cross(ahead)
        if across.length() < 0.05:
            across = Vector3.RIGHT
        across = across.normalized()
        var turn := Basis(across, ahead.cross(across).normalized(), ahead)
        (pair[0] as Node3D).transform = Transform3D(turn, from)
        (pair[1] as Node3D).transform = Transform3D(turn, to)

func _build(nodes: Dictionary, key: String) -> void:
    for side: String in _pieces:
        for piece in _pieces[side]:
            if is_instance_valid(piece):
                piece.queue_free()
    _pieces.clear()
    _worn = key
    if key == "":
        return
    var fit: Dictionary = FITS[key]
    var chest: Node3D = nodes["Chest"]
    for side: String in ["R", "L"]:
        var donor: MeshInstance3D = null
        for piece in (nodes["Shoulder_" + side] as Node3D).get_children():
            if piece is MeshInstance3D and String(piece.name).ends_with("_arms__Shoulder_%s__%s" % [side, fit["donor"]]) and String(piece.name).begins_with(key + "_"):
                donor = piece
        var pair := []
        for part in 2:
            var piece := MeshInstance3D.new()
            piece.name = "LINK_%s_%s_%d" % [key, side, part]
            piece.mesh = _shape(key, part)
            if donor != null:
                for meta in donor.get_meta_list():
                    if not String(meta).begins_with("sera_paint"):
                        piece.set_meta(meta, donor.get_meta(meta))
                piece.material_override = donor.material_override if donor.material_override != null else donor.get_active_material(0)
                piece.layers = donor.layers
                piece.cast_shadow = donor.cast_shadow
            piece.visible = false
            chest.add_child(piece)
            pair.append(piece)
        _pieces[side] = pair

## +Z が肩の側へ向く。0=胸の側(縦の軸と外の筒)、1=肩の側(内の棒と玉)
static func _shape(key: String, part: int) -> ArrayMesh:
    var id := "%s%d" % [key, part]
    if _shapes.has(id):
        return _shapes[id]
    var fit: Dictionary = FITS[key]
    var k: float = fit["size"]
    var made := {"at": PackedVector3Array(), "up": PackedVector3Array(), "uv": PackedVector2Array()}
    var tone: Array = fit["tone"]
    if part == 0:
        # 縦の軸: 上下のふたを一段細く
        _drum(made, Vector3.ZERO, Vector3.UP, 0.034 * k, 0.030 * k, 12, tone[1], tone[2])
        _drum(made, Vector3(0, 0.036 * k, 0), Vector3.UP, 0.024 * k, 0.007 * k, 12, tone[0], tone[2])
        _drum(made, Vector3(0, -0.036 * k, 0), Vector3.UP, 0.024 * k, 0.007 * k, 12, tone[0], tone[2])
        # 外の筒: 角を落とした箱
        _beam(made, 0.012 * k, 0.070 * k, 0.026 * k, 0.026 * k, tone[1], tone[2])
        _beam(made, 0.060 * k, 0.070 * k, 0.030 * k, 0.030 * k, tone[0], tone[2])
    else:
        _beam(made, -0.095 * k, -0.010 * k, 0.019 * k, 0.019 * k, tone[0], tone[1])
        _drum(made, Vector3.ZERO, Vector3.UP, 0.036 * k, 0.026 * k, 12, tone[1], tone[2])
        _drum(made, Vector3(0, 0.032 * k, 0), Vector3.UP, 0.026 * k, 0.008 * k, 12, tone[0], tone[2])
        _drum(made, Vector3(0, -0.032 * k, 0), Vector3.UP, 0.026 * k, 0.008 * k, 12, tone[0], tone[2])
    var arrays := []
    arrays.resize(Mesh.ARRAY_MAX)
    arrays[Mesh.ARRAY_VERTEX] = made.at
    arrays[Mesh.ARRAY_NORMAL] = made.up
    arrays[Mesh.ARRAY_TEX_UV] = made.uv
    var mesh := ArrayMesh.new()
    mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
    _shapes[id] = mesh
    return mesh

static func _face(made: Dictionary, points: Array, uv: Vector2) -> void:
    # 点は外から見て反時計回り。Godotの表は時計回り
    var n: Vector3 = ((points[1] as Vector3) - points[0]).cross((points[2] as Vector3) - points[0]).normalized()
    for i in range(1, points.size() - 1):
        for p: Vector3 in [points[0], points[i + 1], points[i]]:
            made.at.append(p); made.up.append(n); made.uv.append(uv)

## 角を落とした円柱。half=高さの半分
static func _drum(made: Dictionary, at: Vector3, axis: Vector3, radius: float, half: float, sides: int, dark: Vector2, edge: Vector2) -> void:
    var a := axis.cross(Vector3.RIGHT).normalized(); var b := axis.cross(a)
    var cut := minf(radius, half * 2.0) * 0.16
    var ring: Callable = func(r: float, h: float) -> Array:
        var out := []
        for i in sides:
            var t := TAU * i / sides
            out.append(at + (a * cos(t) + b * sin(t)) * r + axis * h)
        return out
    var r := [ring.call(radius - cut, -half), ring.call(radius, -half + cut), ring.call(radius, half - cut), ring.call(radius - cut, half)]
    for j in 3:
        for i in sides:
            var n := (i + 1) % sides
            _face(made, [r[j][i], r[j][n], r[j + 1][n], r[j + 1][i]], dark if j == 1 else edge)
    _face(made, r[3], dark)
    var back: Array = (r[0] as Array).duplicate(); back.reverse()
    _face(made, back, dark)

## Z に沿う、角を落とした角材
static func _beam(made: Dictionary, z0: float, z1: float, w: float, h: float, dark: Vector2, edge: Vector2) -> void:
    var c := minf(w, h) * 0.32
    var ring := [Vector2(w, -h + c), Vector2(w, h - c), Vector2(w - c, h), Vector2(-w + c, h), Vector2(-w, h - c), Vector2(-w, -h + c), Vector2(-w + c, -h), Vector2(w - c, -h)]
    var lo := []; var hi := []
    for p: Vector2 in ring:
        lo.append(Vector3(p.x, p.y, z0)); hi.append(Vector3(p.x, p.y, z1))
    for i in 8:
        var n := (i + 1) % 8
        _face(made, [lo[i], lo[n], hi[n], hi[i]], dark if i % 2 == 0 else edge)
    _face(made, hi, dark)
    var back := lo.duplicate(); back.reverse()
    _face(made, back, dark)
