extends RefCounted
## 白いパイルバンカー5種（PBB〜PBF）の仕掛け。部品の動きは表（assets/arms/pile_moves.gd）から、技のコマに合わせて読む。
## 部品の原点は、ひじから手先へ BASE の所の前腕の甲の面。+X=杭の先、+Y=腕の甲の外、-Z=上（親指側）。長さはm。
const Moves = preload("res://assets/arms/pile_moves.gd")
const Exhaust = preload("res://scripts/back_thruster_fx.gd")
const BASE := 0.130 # ひじから部品の原点まで
const STRIDE := 24 # 表の1部品1コマのバイト数（x軸・y軸・z軸・置き場所を2で割った16ビット）
const EASE := 0.13 # 途中で技が切れた時、仕掛けがその場から次の形へ移る秒数
## 杭：[根元, 先端]（引いている時）、軸の高さ、動きを読む部品。burst=当たりごとの間（コマ。1発だけなら0）
const KIT := {
    "PBB": {"edge": [0.44, 0.736], "high": 0.114, "pile": ["Pile"]},
    "PBC": {"edge": [0.44, 0.724], "high": 0.094, "pile": ["Pile"]},
    "PBD": {"edge": [0.44, 0.665], "high": 0.078, "pile": ["Pile"]},
    "PBE": {"edge": [0.44, 0.670], "high": 0.196, "pile": ["Pile_1", "Pile_2", "Pile_3"]},
    "PBF": {"edge": [0.50, 0.812], "high": 0.122, "pile": ["Pile"]}}
## 火と排気：[置き場所, 向き, 太さ, 長さ, 0=杭の先の火 1=排気]。左右にある物は両側へ出す
const FIRES := {
    "PBB": [[Vector3(0.650, 0.114, 0.0), Vector3(1.0, 0.75, 0.0), 0.040, 0.30, 0], [Vector3(0.650, 0.114, 0.0), Vector3(1.0, -0.75, 0.0), 0.040, 0.30, 0],
        [Vector3(0.650, 0.114, 0.03), Vector3(1.0, 0.0, 0.8), 0.040, 0.30, 0], [Vector3(0.262, 0.052, 0.085), Vector3(-1.0, 0.1, 0.55), 0.034, 0.42, 1]],
    "PBC": [[Vector3(0.500, 0.094, 0.05), Vector3(1.0, 0.0, 0.75), 0.034, 0.26, 0], [Vector3(-0.110, 0.215, 0.040), Vector3(-0.5, 1.0, 0.62), 0.030, 0.26, 1]],
    "PBD": [[Vector3(0.560, 0.078, 0.03), Vector3(1.0, 0.0, 0.8), 0.036, 0.28, 0], [Vector3(-0.155, 0.066, 0.084), Vector3(-1.0, 0.0, 0.05), 0.042, 0.56, 1]],
    "PBE": [[Vector3(0.560, 0.196, 0.02), Vector3(1.0, 0.25, 0.8), 0.030, 0.24, 0], [Vector3(0.560, 0.196, 0.0), Vector3(1.0, 0.9, 0.0), 0.030, 0.24, 0], [Vector3(-0.170, 0.250, 0.030), Vector3(-1.0, 0.75, 0.25), 0.030, 0.34, 1]],
    "PBF": [[Vector3(0.790, 0.122, 0.03), Vector3(1.0, 0.0, 0.7), 0.034, 0.26, 0], [Vector3(-0.060, 0.124, 0.120), Vector3(-0.35, 0.0, 1.0), 0.026, 0.24, 1]]}
## 杭の先が、ブリーチパイルバンカーより手前にある分（m）
const NEAR := {"PBB": 0.18, "PBC": 0.25, "PBD": 0.235, "PBE": 0.285, "PBF": 0.105}
## 体の動き。SPIKE=ブリーチと同じ（溜めの左腕だけ武器をよける）、TRIPLE=同じ動きで3回打つ
const CLIP := {"PBB": "SPIKE_1", "PBC": "SPIKE_1", "PBD": "SPIKE_1", "PBE": "TRIPLE_1", "PBF": "SPIKE_1"}
const LIFT := {"PBB": {"HKG": 0.020}, "PBC": {"HKG": 0.022}, "PBD": {"HKG": 0.014}, "PBE": {"HKG": 0.020, "LPS": 0.012}, "PBF": {"HKG": 0.016, "KRG": 0.012}} # 前腕の甲に部品が当たる腕で、足す高さ(m)。型式 → {腕: 高さ}
const MIDDLE := Vector3(-0.17, -0.11, 0.0) # 棚と一覧で、武器の中ほどを真ん中へ寄せる量
const FLASH := Vector4(-2.0, 0.0, 1.0, 6.0) # 杭の先の火。出始め・いっぱい・消え始め・消える（当たりのコマから）
const VENT := Vector4(-1.0, 1.0, 4.0, 12.0) # 排気
const GLOW := Vector4(-26.0, 0.0, 6.0, 44.0) # 灯りの明るさ。溜めで上がり、撃った後に冷める

static var _tables := {}
var set_id := ""
var parts := {}
var stroke := 0.0
var _table := {}
var _holder: Node3D
var _row := -1000.0 # 今の形（表のコマ）。技の外は、しまった形
var _from := [] # 途中で切れた時の、切れた所の形
var _left := 0.0
var _blast: Node3D
var _fires := [[], []]
var _lamps := [] # [材質, もとの明るさ]
var _level := 0.0

func _init(label: String) -> void:
    set_id = label
    if not _tables.has(label):
        var raw: Dictionary = Moves.TABLES[label].duplicate()
        raw.rows = Marshalls.base64_to_raw(raw.data).decompress(int(raw.bytes), FileAccess.COMPRESSION_GZIP)
        raw.erase("data")
        _tables[label] = raw
    _table = _tables[label]

func bind(holder: Node3D) -> void:
    _holder = holder
    for piece: MeshInstance3D in holder.find_children("*", "MeshInstance3D", false, false):
        parts[String(piece.name).trim_prefix(set_id + "_").trim_suffix("_R")] = piece

## 前腕の甲へ載せる。手には何も握らない
static func rest_at(seat: float) -> Vector3:
    return Vector3(BASE, seat, 0.0)

static func lift(label: String, arms: String) -> float:
    return float((LIFT.get(label, {}) as Dictionary).get(arms, 0.0))

func _read(row: int, k: int) -> Transform3D:
    var rows: PackedByteArray = _table.rows
    var at := (row * (_table.parts as Array).size() + k) * STRIDE
    var v := PackedFloat32Array()
    v.resize(12)
    for i in 12:
        v[i] = rows.decode_s16(at + i * 2) / 16383.5
    return Transform3D(Basis(Vector3(v[0], v[1], v[2]), Vector3(v[3], v[4], v[5]), Vector3(v[6], v[7], v[8])), Vector3(v[9], v[10], v[11]))

static func _between(one: Transform3D, two: Transform3D, mix: float) -> Transform3D:
    return Transform3D(Basis(one.basis.x.lerp(two.basis.x, mix), one.basis.y.lerp(two.basis.y, mix), one.basis.z.lerp(two.basis.z, mix)), one.origin.lerp(two.origin, mix))

## 0から1へ上がり、いっぱいを保って0へ戻る
static func _swell(span: Vector4, t: float) -> float:
    return smoothstep(span.x, span.y, t) * (1.0 - smoothstep(span.z, span.w, t))

## f=技のコマ、hits=命中のコマ。技の外では hits を空にする
func present(f: float, hits: Array) -> void:
    var first := float(_table.from)
    var last := first + float(_table.count) - 1.0
    var t := first if hits.is_empty() else clampf(f - float(hits[0]), first, last)
    if t >= last:
        t = first # 最後の形は、しまった形と同じ
    var names: Array = _table.parts
    var rest := is_equal_approx(t, first)
    # 技が途中で切れた時は、今の形から次の形へ短く移す
    if (t < _row - 0.5 and _row < last - 1.5) or t > _row + 6.0 and _row > -999.0:
        _from = names.map(func(n: String) -> Transform3D: return (parts[n] as Node3D).transform)
        _left = EASE
    if not (rest and _left <= 0.0 and is_equal_approx(_row, first)):
        var a := floori(t - first)
        var b := mini(a + 1, int(_table.count) - 1)
        var mix := t - first - a
        var old := smoothstep(0.0, 1.0, _left / EASE) if _left > 0.0 else 0.0
        for k in names.size():
            var now := _between(_read(a, k), _read(b, k), mix) if mix > 0.001 else _read(a, k)
            (parts[names[k]] as Node3D).transform = _between(now, _from[k], old) if old > 0.0 else now
        if _left > 0.0:
            _left -= _holder.get_process_delta_time()
    _row = t
    stroke = 0.0
    for n: String in KIT[set_id].pile:
        stroke = maxf(stroke, (parts[n] as Node3D).transform.origin.x)
    # 3連発は、いちばん近い当たりから数える
    var near := -1000.0
    for hit: float in hits:
        if near < -900.0 or f >= hit + FLASH.x:
            near = f - hit
    _burn(near)
    _heat(_swell(GLOW, near) if hits.size() < 2 or f >= float(hits[-1]) else smoothstep(GLOW.x, GLOW.y, f - float(hits[0])) if not hits.is_empty() else 0.0)

# 灯りの材質は、この機体の分だけ分けて明るさを変える
func _heat(level: float) -> void:
    if is_equal_approx(level, _level):
        return
    if _lamps.is_empty():
        for piece: MeshInstance3D in parts.values():
            for i in piece.mesh.get_surface_count():
                var own := piece.mesh.surface_get_material(i)
                if own is StandardMaterial3D and own.resource_name == "heat":
                    var mine := own.duplicate() as StandardMaterial3D
                    piece.set_surface_override_material(i, mine)
                    _lamps.append([mine, mine.emission_energy_multiplier])
    _level = level
    for lamp: Array in _lamps:
        (lamp[0] as StandardMaterial3D).emission_energy_multiplier = float(lamp[1]) * (1.0 + 0.9 * level)

func _build_blast() -> void:
    _blast = Node3D.new()
    _blast.name = "PileBlast"
    for label in ["sera_no_view_edges", "sera_skip_common_id_outline", "FX_NO_OUTLINE"]:
        _blast.set_meta(label, true)
    _holder.add_child(_blast)
    _fires = [[], []]
    for row: Array in FIRES[set_id]:
        for side: float in ([1.0] if is_zero_approx((row[1] as Vector3).z) else [1.0, -1.0]):
            var turn := Vector3(1.0, 1.0, side)
            var nozzle := Node3D.new()
            nozzle.transform = Transform3D(Basis(Quaternion(Vector3.BACK, ((row[1] as Vector3) * turn).normalized())), (row[0] as Vector3) * turn)
            _blast.add_child(nozzle)
            (_fires[int(row[4])] as Array).append({"node": nozzle, "mats": [Exhaust.attach_tube(nozzle, float(row[2]), float(row[3]), Color("#ff6811cc"), 0.0, 8, 6),
                Exhaust.attach_tube(nozzle, float(row[2]) * 0.5, float(row[3]) * 0.62, Color("#ffd27ae0"), 2.1, 6, 6)]})

func _burn(t: float) -> void:
    var levels := [_swell(FLASH, t), _swell(VENT, t)]
    if levels[0] + levels[1] <= 0.0:
        if _blast != null:
            _blast.hide()
        return
    if _blast == null:
        _build_blast()
    _blast.show()
    for i in 2:
        for fire: Dictionary in _fires[i]:
            fire.node.visible = levels[i] > 0.0
            fire.node.scale = Vector3(1.0, 1.0, 0.2 + 0.8 * levels[i])
            for mat: ShaderMaterial in fire.mats:
                mat.set_shader_parameter("strength", levels[i])

## 軌跡に使う杭の[根元, 先端]
func line() -> PackedVector3Array:
    var kit: Dictionary = KIT[set_id]
    return PackedVector3Array([Vector3(float(kit.edge[0]) + stroke, float(kit.high), 0.0), Vector3(float(kit.edge[1]) + stroke, float(kit.high), 0.0)])
