extends "res://scripts/bittaran_ground_fx.gd"
## 白色工廠の土煙、破片、めくれる床板、衝撃波、ひび。どれも立体の面で作り、絵の板は使わない。
## 出る時、場所、広がる速さ、消える時は元のまま。変えたのは形、数、色だけ。粒はまとめて1回で描き、動きは頂点で計算する。
const PUFF_PAINT := preload("res://works_gate/works_dust.gdshader")
const DEBRIS_PAINT := preload("res://works_gate/works_debris.gdshader")
const SHOCK_PAINT := preload("res://works_gate/works_shock.gdshader")
const FISSURE_PAINT := preload("res://works_gate/works_crack.gdshader")
const DUST_TONES := {"lit": Color("#c9cfd0"), "mid": Color("#a3acaf"), "dark": Color("#7d878b")}
const FLOOR_TONES := {"paint": Color("#cfd4d6"), "steel": Color("#7c858b"), "core": Color("#3c4349")}
const MANY_PUFFS := 160
const MANY_CHIPS := 120
const MANY_SLABS := 24
const CHIP_LIFE := 1.0
const SLAB_LIFE := 1.9

var _debris_paint: ShaderMaterial
var _plates: MultiMeshInstance3D
var _chip_next := 0
var _plate_next := 0
var _debris_until := 0.0


## こぶ10個。中央の大きい1つと、まわりの9つ。カメラ側の半分だけを作る。
func _build_dust() -> void:
    _dust_paint = _paint(PUFF_PAINT, RENDER_ORDER.DEPTH_TESTED_EMISSIVE, DUST_TONES.merged({"clock": 0.0}))
    var dice := RandomNumberGenerator.new()
    dice.seed = 11
    var kit := SurfaceTool.new()
    kit.begin(Mesh.PRIMITIVE_TRIANGLES)
    _lump(kit, Vector3(0.0, -0.06, 0.06), 0.62, 12, 0.32)
    for i in 9:
        var a := TAU * (i + dice.randf_range(-0.30, 0.30)) / 9.0
        var size := dice.randf_range(0.20, 0.40)
        var far := 0.92 - size + dice.randf_range(-0.06, 0.06)
        _lump(kit, Vector3(cos(a) * far, sin(a) * far, dice.randf_range(0.02, 0.34)), size, 9, dice.randf_range(0.15, 1.0))
    kit.index()
    var shape := kit.commit()
    shape.surface_set_material(0, _dust_paint)
    var many := _pool(shape, MANY_PUFFS)
    _dust_ends.resize(MANY_PUFFS)
    _dust = MultiMeshInstance3D.new()
    _dust.multimesh = many
    _show_node(_dust, "GroundDust", AABB(Vector3(-90, -5, -90), Vector3(180, 30, 180)))


func _lump(kit: SurfaceTool, hub: Vector3, size: float, sides: int, last: float) -> void:
    kit.set_uv(Vector2(hub.x, hub.y))
    kit.set_uv2(Vector2(hub.z, last))
    for i in sides:
        for v: Vector3 in [Vector3(0, 0, 1), _around(i, sides, 0.70), _around(i + 1, sides, 0.70),
                _around(i, sides, 0.70), _around(i, sides, 1.0), _around(i + 1, sides, 1.0),
                _around(i, sides, 0.70), _around(i + 1, sides, 1.0), _around(i + 1, sides, 0.70)] if sides > 9 else [
                Vector3(0, 0, 1), _around(i, sides, 1.0), _around(i + 1, sides, 1.0)]:
            kit.set_normal(v)
            kit.add_vertex(hub + v * size)


static func _around(i: int, sides: int, wide: float) -> Vector3:
    var a := TAU * i / sides
    return Vector3(cos(a) * wide, sin(a) * wide, sqrt(maxf(0.0, 1.0 - wide * wide)))


func _pool(shape: Mesh, count: int) -> MultiMesh:
    var many := MultiMesh.new()
    many.transform_format = MultiMesh.TRANSFORM_3D
    many.use_colors = true
    many.use_custom_data = true
    many.mesh = shape
    many.instance_count = count
    many.visible_instance_count = 0
    return many


func _build_chips() -> void:
    _debris_paint = _paint(DEBRIS_PAINT, 0, FLOOR_TONES.merged({"clock": 0.0}))
    # 欠片: 上と下で形の違う、ゆがんだ六面体。大きさの比を1つずつ変えて、板、とげ、かたまりに見せる
    var shard := _solid([Vector2(-0.5, -0.32), Vector2(0.18, -0.5), Vector2(0.52, 0.06), Vector2(0.10, 0.48), Vector2(-0.42, 0.30)], 0.62, 0.55, Vector2(0.10, -0.08))
    _chips = MultiMeshInstance3D.new()
    _chips.multimesh = _pool(shard, MANY_CHIPS)
    _show_node(_chips, "GroundChips", AABB(Vector3(-90, -5, -90), Vector3(180, 30, 180)))
    # 床板: 割れ口がぎざぎざの厚い板。手前の辺(z=0)が軸
    var slab := _solid([Vector2(-0.52, 0.02), Vector2(-0.16, -0.05), Vector2(0.20, 0.03), Vector2(0.55, -0.02), Vector2(0.47, 0.38),
        Vector2(0.58, 0.70), Vector2(0.24, 0.86), Vector2(0.02, 0.74), Vector2(-0.27, 0.95), Vector2(-0.45, 0.60)], 0.92, 1.0, Vector2.ZERO)
    _plates = MultiMeshInstance3D.new()
    _plates.multimesh = _pool(slab, MANY_SLABS)
    _show_node(_plates, "GroundSlabs", AABB(Vector3(-90, -5, -90), Vector3(180, 30, 180)))


## 上の面を少し小さくした、厚みのある板。面ごとに頂点を分ける。UV.x = 0 は上の面(床の色)、1 は割れ口
func _solid(rim: Array, top: float, tall: float, shift: Vector2) -> ArrayMesh:
    var kit := SurfaceTool.new()
    kit.begin(Mesh.PRIMITIVE_TRIANGLES)
    var mid := Vector2.ZERO
    for p: Vector2 in rim:
        mid += p / rim.size()
    var up: Array[Vector3] = []
    var low: Array[Vector3] = []
    for p: Vector2 in rim:
        var q := mid + (p - mid) * top + shift
        up.append(Vector3(q.x, tall * 0.5, q.y))
        low.append(Vector3(p.x, -tall * 0.5, p.y))
    var n := rim.size()
    for i in n:
        var j := (i + 1) % n
        if i > 0 and i < n - 1:
            _face(kit, up[0], up[i], up[i + 1], 0.0)
            _face(kit, low[0], low[i + 1], low[i], 1.0)
        _face(kit, low[i], low[j], up[j], 1.0)
        _face(kit, low[i], up[j], up[i], 1.0)
    var shape := kit.commit()
    shape.surface_set_material(0, _debris_paint)
    return shape


func _face(kit: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, broken: float) -> void:
    kit.set_uv(Vector2(broken, 0.0))
    kit.set_normal((c - a).cross(b - a).normalized())
    for v: Vector3 in [a, b, c]:
        kit.add_vertex(v)


func _build_wave() -> void:
    var span := maxf(reach.x, reach.y) * 1.5
    var room := AABB(Vector3(-span, -1.0, -span), Vector3(span * 2.0, 3.0, span * 2.0))
    var band := _wave_band()
    _wave_paint = _paint(SHOCK_PAINT, RENDER_ORDER.DEPTH_TESTED_EMISSIVE, {"lit": LIT, "mid": DUST_TONES.mid})
    band.surface_set_material(0, _wave_paint)
    _wave = MeshInstance3D.new()
    _wave.mesh = band
    _show_node(_wave, "StompShockwave", room)
    _crack_paint = _paint(FISSURE_PAINT, RENDER_ORDER.PHYSICAL_TINTED_ARMOR, {"gap": Color("#14181c"), "lip": Color("#8a9397")})
    _crack = MeshInstance3D.new()
    _crack.mesh = _fissures()
    _crack.material_override = _crack_paint
    _show_node(_crack, "StompCracks", room)


## 衝撃波の形。裾の帯と、しぶきの歯
func _wave_band() -> ArrayMesh:
    const TEETH := 34
    const CURVE: Array[Vector2] = [Vector2(1.0, 0.0), Vector2(0.56, 0.10), Vector2(0.27, 0.34), Vector2(0.11, 0.66), Vector2(0.0, 1.0)]
    var dice := RandomNumberGenerator.new()
    dice.seed = 5
    var kit := SurfaceTool.new()
    kit.begin(Mesh.PRIMITIVE_TRIANGLES)
    for i in TEETH * 2:      # 裾の白い帯
        var a := float(i) / (TEETH * 2)
        var b := float(i + 1) / (TEETH * 2)
        for p: Vector2 in [Vector2(a, 0.0), Vector2(b, 0.0), Vector2(b, 0.22), Vector2(a, 0.0), Vector2(b, 0.22), Vector2(a, 0.22)]:
            _wave_point(kit, p.x, p.y, 0.0, 1.0, 0.8)
    for i in TEETH:      # しぶきの歯。裾が広く、先へ行くほど急に細くなる。高い物ほど幅も広い。左右で明るさを分ける
        var tall := 0.28 + pow(dice.randf(), 2.2) * 0.72
        var wide := (0.95 + tall * 2.1) / TEETH
        var middle := (i + dice.randf_range(-0.35, 0.35)) / TEETH
        var lean := wide * dice.randf_range(-0.35, 0.35)
        var last := dice.randf()
        for side: float in [-1.0, 1.0]:
            var shade := 0.45 if side < 0.0 else 0.88
            for k in 4:
                var a: Vector2 = CURVE[k]
                var b: Vector2 = CURVE[k + 1]
                var ua := middle + wide * side * a.x + lean * a.y
                var ub := middle + wide * side * b.x + lean * b.y
                var core_a := middle + lean * a.y
                var core_b := middle + lean * b.y
                var quad: Array = [Vector2(ua, a.y), Vector2(core_a, a.y), Vector2(core_b, b.y), Vector2(ua, a.y), Vector2(core_b, b.y), Vector2(ub, b.y)]
                for p: Vector2 in quad.slice(0, 6 if k < 3 else 3):
                    _wave_point(kit, p.x, p.y * tall, 0.10 * (1.0 - p.y), shade, last)
    return kit.commit()


## 歯は当たる所の縁より外へ出ない(内側へだけ寄せる)
func _wave_point(kit: SurfaceTool, u: float, tall: float, inward: float, shade: float, last: float) -> void:
    var edge := _rim(reach, CORNER, u)
    var start := _rim(sole, CORNER, u) * 0.96
    edge *= 1.0 - maxf(inward, 0.0) * 0.5
    kit.set_uv(start)
    kit.set_uv2(Vector2(shade, last))
    kit.add_vertex(Vector3(edge.x, tall, edge.y))


## 割れ目。中心から外へ折れながら進む太い筋と枝、それをつなぐ短い筋。どれも当たる所の縁の内側で終わる。
func _fissures() -> ArrayMesh:
    var dice := RandomNumberGenerator.new()
    dice.seed = 23
    var kit := SurfaceTool.new()
    kit.begin(Mesh.PRIMITIVE_TRIANGLES)
    kit.set_custom_format(0, SurfaceTool.CUSTOM_RG_FLOAT)
    const RAYS := 13
    var joints: Array[PackedVector2Array] = []
    for i in RAYS:
        var u := (i + dice.randf_range(-0.25, 0.25)) / RAYS
        var path := PackedVector2Array()
        for k in 6:
            var f := lerpf(0.16, 0.99, k / 5.0)
            path.append(_rim(reach, CORNER, u + dice.randf_range(-0.020, 0.020) * (1.0 if k > 0 else 0.0)) * f)
        joints.append(path)
        _fissure(kit, path, dice.randf_range(0.036, 0.062), 0.004)
        var from: Vector2 = path[2 + dice.randi() % 2]
        var side := -1.0 if dice.randf() < 0.5 else 1.0
        _fissure(kit, PackedVector2Array([from, from.rotated(side * 0.16) * 1.16, _inside(from.rotated(side * 0.24) * 1.42)]), 0.028, 0.003)
    for i in RAYS:
        var a: PackedVector2Array = joints[i]
        var b: PackedVector2Array = joints[(i + 1) % RAYS]
        for k: int in [2 + i % 2, 4]:
            if dice.randf() < 0.72:
                var middle := (a[k] + b[k]) * 0.5 * dice.randf_range(0.94, 1.08)
                _fissure(kit, PackedVector2Array([a[k], _inside(middle), b[k]]), 0.026, 0.020)
    return kit.commit()


func _inside(p: Vector2) -> Vector2:
    var limit := _rim(reach, CORNER, p.angle() / TAU) * 0.985
    return limit if p.length() > limit.length() else p


func _fissure(kit: SurfaceTool, path: PackedVector2Array, wide: float, end: float) -> void:
    for layer: Vector2 in [Vector2(1.0, 1.75), Vector2(0.0, 1.0)]:      # 先に欠けた縁、上に溝
        for i in path.size() - 1:
            var way := (path[i + 1] - path[i]).normalized().orthogonal()
            var w0 := lerpf(wide, end, float(i) / (path.size() - 1)) * layer.y
            var w1 := lerpf(wide, end, float(i + 1) / (path.size() - 1)) * layer.y
            var shift := Vector2(0.008, 0.012) * layer.x
            for p: Array in [[i, 1, w0], [i + 1, 1, w1], [i + 1, -1, w1], [i, 1, w0], [i + 1, -1, w1], [i, -1, w0]]:
                var at: Vector2 = path[p[0]]
                var off: Vector2 = way * float(p[1]) * float(p[2]) * 0.5 + shift
                kit.set_uv(Vector2(at.length() / _rim(reach, CORNER, at.angle() / TAU).length(), layer.x))
                kit.set_custom(0, Color(off.x, off.y, 0.0, 0.0))
                kit.add_vertex(Vector3(at.x, 0.002 * (1.0 - layer.x), at.y))


func _puff(at: Vector3, speed: Vector3, rise: float, size: float, life: float, late: float = 0.0) -> void:
    if _live == 0:
        _next = 0      # 使う粒を前に詰めて、描く数を減らす
        _dust.multimesh.visible_instance_count = 0
    var many := _dust.multimesh
    many.set_instance_transform(_next, Transform3D(Basis(), at))
    many.set_instance_color(_next, Color(speed.x, speed.y, speed.z, rise))
    many.set_instance_custom_data(_next, Color(fposmod(_now + late, CLOCK_SPAN), life, size, _dice.randf()))
    if _dust_ends[_next] <= 0.0:
        _live += 1
    _dust_ends[_next] = _now + late + life
    _next = (_next + 1) % MANY_PUFFS
    many.visible_instance_count = maxi(many.visible_instance_count, _next if _next > 0 else MANY_PUFFS)
    _dust.visible = true


func _chip(at: Vector3, speed: Vector3, size: float) -> void:
    if _now >= _debris_until:
        _chip_next = 0
        _plate_next = 0
        _chips.multimesh.visible_instance_count = 0
        _plates.multimesh.visible_instance_count = 0
    var many := _chips.multimesh
    var kind := _dice.randf()
    var shape := Vector3(_dice.randf_range(0.7, 1.4), _dice.randf_range(0.25, 0.9), _dice.randf_range(0.6, 1.1)) * size
    many.set_instance_transform(_chip_next, Transform3D(Basis.from_scale(shape), at))
    many.set_instance_color(_chip_next, Color(speed.x, speed.y, speed.z, kind))
    many.set_instance_custom_data(_chip_next, Color(fposmod(_now, CLOCK_SPAN), CHIP_LIFE, 9.0, _dice.randf()))
    _chip_next = (_chip_next + 1) % MANY_CHIPS
    many.visible_instance_count = maxi(many.visible_instance_count, _chip_next if _chip_next > 0 else MANY_CHIPS)
    _debris_until = maxf(_debris_until, _now + CHIP_LIFE)
    _chips.visible = true


func emit_stomp(foot: Transform3D, drift: Vector3 = Vector3.ZERO) -> void:
    super(foot, drift)
    _slabs.clear()      # 元の板の代わりに、割れ口のある板を起こす
    var turn := Basis(Vector3.UP, foot.basis.get_euler().y)
    var middle := Vector3(foot.origin.x, 0.0, foot.origin.z)
    var many := _plates.multimesh
    for i in MANY_SLABS:
        var outer := i % 2 == 0
        var edge := _rim(reach * (0.80 if outer else 0.60), CORNER, (i + _dice.randf() * 0.5) / MANY_SLABS)
        var way: Vector3 = turn * Vector3(edge.x, 0.0, edge.y)
        var out := way.normalized()
        var size := _dice.randf_range(0.36, 0.56) if outer else _dice.randf_range(0.22, 0.34)
        var spin := Basis(Vector3.UP, atan2(out.x, out.z))
        many.set_instance_transform(_plate_next, Transform3D(spin * Basis.from_scale(Vector3(size * 1.45, 0.085, size)), middle + way))
        many.set_instance_color(_plate_next, Color(out.x, _dice.randf_range(0.45, 0.85) * (1.0 if outer else 0.7), out.z, -1.0))
        many.set_instance_custom_data(_plate_next, Color(fposmod(_now, CLOCK_SPAN), SLAB_LIFE, 0.0, _dice.randf()))
        _plate_next = (_plate_next + 1) % MANY_SLABS
    many.visible_instance_count = MANY_SLABS
    _debris_until = maxf(_debris_until, _now + SLAB_LIFE)
    _plates.visible = true


func reset() -> void:
    super()
    for i in range(PUFFS, MANY_PUFFS):
        _empty(i)
    _debris_until = 0.0
    _chips.visible = false
    _plates.visible = false


func _empty(i: int) -> void:
    if i < _dust_ends.size() and _dust_ends[i] > 0.0:
        _dust_ends[i] = 0.0
        _live -= 1
        _dust.multimesh.set_instance_custom_data(i, Color(0.0, 1.0, 0.0, 0.0))


func _process(delta: float) -> void:
    _now += delta
    var time := fposmod(_now, CLOCK_SPAN)
    if _live > 0:
        _dust_paint.set_shader_parameter("clock", time)
        for i in _dust.multimesh.visible_instance_count:
            if _dust_ends[i] > 0.0 and _dust_ends[i] <= _now:
                _empty(i)
    elif _dust.visible:
        _dust.visible = false
    if _crack.visible:
        _wave_age += delta
        _wave_paint.set_shader_parameter("age", _wave_age)
        _crack_paint.set_shader_parameter("age", _wave_age)
        _wave.visible = _wave_age < 0.45
        _crack.visible = _wave_age < 2.1
    if _chips.visible or _plates.visible:
        _debris_paint.set_shader_parameter("clock", time)
        if _now >= _debris_until:
            _chips.visible = false
            _plates.visible = false


func _draw_chips() -> void:
    pass
