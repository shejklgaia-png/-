extends Node3D
## 重い物が床を打った時の土ぼこりと、はねる破片。起きたことを見せるだけで、当たる範囲の形はなぞらない。
const SHARDS := 40
const PUFFS := 24
const FALL := 24.0
const DUST := Color(0.70, 0.68, 0.64)
const STONE := Color(0.30, 0.31, 0.34)
var _shards := MultiMeshInstance3D.new()
var _puffs := MultiMeshInstance3D.new()
## 1つ分は [残り秒, 寿命, 位置, 速さ, 大きさ, 回る軸]
var _bits: Array[Array] = []
var _smoke: Array[Array] = []
var _next_bit := 0
var _next_puff := 0
var _busy := false
var _rng := RandomNumberGenerator.new()


func _init() -> void:
    name = "BossImpact"
    top_level = true
    var chip := PrismMesh.new()
    chip.size = Vector3(1.0, 0.7, 0.6)
    _fill(_shards, chip, SHARDS, false)
    var ball := SphereMesh.new()
    ball.radius = 1.0
    ball.height = 1.5
    ball.radial_segments = 9
    ball.rings = 4
    _fill(_puffs, ball, PUFFS, true)
    for i in SHARDS:
        _bits.append([0.0, 1.0, Vector3.ZERO, Vector3.ZERO, 0.0, Vector3.UP])
    for i in PUFFS:
        _smoke.append([0.0, 1.0, Vector3.ZERO, Vector3.ZERO, 0.0, Vector3.UP])
    hide()


func _fill(node: MultiMeshInstance3D, mesh: PrimitiveMesh, count: int, soft: bool) -> void:
    var tint := StandardMaterial3D.new()
    tint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    tint.vertex_color_use_as_albedo = true
    tint.vertex_color_is_srgb = true
    if soft:
        tint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
        tint.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
    mesh.material = tint
    var many := MultiMesh.new()
    many.transform_format = MultiMesh.TRANSFORM_3D
    many.use_colors = true
    many.mesh = mesh
    many.instance_count = count
    many.visible_instance_count = 0
    for i in count:
        many.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * 0.0001), Vector3.DOWN * 9.0))
    node.multimesh = many
    node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    node.custom_aabb = AABB(Vector3(-40.0, -10.0, -40.0), Vector3(80.0, 30.0, 80.0))
    add_child(node)


## 床を打つ。power は 1 で大型機の強い一撃。way は破片が主に飛ぶ向き(長さ0なら周り全部)。
func strike(at: Vector3, power: float, way: Vector3 = Vector3.ZERO) -> void:
    var spot := Vector3(at.x, 0.0, at.z)
    for i in roundi(12.0 * power):
        var turn := _rng.randf() * TAU
        var out := (Vector3(sin(turn), 0.0, cos(turn)) * _rng.randf_range(0.4, 1.0) + way * _rng.randf_range(0.3, 1.1)) * (2.6 + 1.6 * power)
        _bits[_next_bit] = [0.9, 0.9, spot + out * 0.05 + Vector3.UP * 0.1, out + Vector3.UP * _rng.randf_range(3.0, 7.5) * sqrt(power),
            _rng.randf_range(0.07, 0.20) * sqrt(power), Vector3(_rng.randfn(), _rng.randfn(), _rng.randfn()).normalized()]
        _next_bit = (_next_bit + 1) % SHARDS
    dust(at, power, way)


## 足が着いた時、滑って止まる時の土ぼこり。
func dust(at: Vector3, power: float, way: Vector3 = Vector3.ZERO) -> void:
    _busy = true
    show()
    for i in ceili(5.0 * power):
        var turn := _rng.randf() * TAU
        var out := (Vector3(sin(turn), 0.0, cos(turn)) * _rng.randf_range(0.5, 1.0) + way * _rng.randf_range(0.2, 0.9)) * (1.5 + 1.5 * power)
        var life := _rng.randf_range(0.45, 0.85)
        _smoke[_next_puff] = [life, life, Vector3(at.x, 0.10, at.z) + out * 0.12, out + Vector3.UP * _rng.randf_range(0.2, 0.8),
            _rng.randf_range(0.35, 0.75) * sqrt(power), Vector3.UP]
        _next_puff = (_next_puff + 1) % PUFFS


func advance(dt: float) -> void:
    if not _busy:
        return
    _busy = false
    # 生存中のものを元の順で先頭へ詰める。物理と乱数には元のスロット番号を使う。
    var chips := 0
    var smoke := 0
    for i in SHARDS:
        var b := _bits[i]
        if b[0] <= 0.0:
            continue
        b[0] -= dt
        if b[0] <= 0.0:
            continue
        b[3] += Vector3.DOWN * FALL * dt
        b[2] += b[3] * dt
        if b[2].y < 0.03 and b[3].y < 0.0:
            b[2].y = 0.03
            b[3] = Vector3(b[3].x * 0.35, -b[3].y * 0.25, b[3].z * 0.35)
        var left := clampf(b[0] / 0.25, 0.0, 1.0)
        var spin := Basis(b[5], (b[1] - b[0]) * 9.0)
        _put(_shards, chips, spin.scaled(Vector3.ONE * maxf(0.0001, b[4] * left)), b[2], STONE.lightened(0.10 * (i % 3)))
        chips += 1
    for i in PUFFS:
        var p := _smoke[i]
        if p[0] <= 0.0:
            continue
        p[0] -= dt
        if p[0] <= 0.0:
            continue
        p[3] *= exp(-dt * 4.5)
        p[2] += p[3] * dt
        var u := clampf(1.0 - p[0] / p[1], 0.0, 1.0)
        var size: float = p[4] * lerpf(0.45, 1.5, 1.0 - (1.0 - u) * (1.0 - u))
        _put(_puffs, smoke, Basis.from_scale(Vector3(size, size * 0.62, size)), p[2], Color(DUST, 0.42 * (1.0 - u) * (1.0 - u)))
        smoke += 1
    if _shards.multimesh.visible_instance_count != chips:
        _shards.multimesh.visible_instance_count = chips
    if _puffs.multimesh.visible_instance_count != smoke:
        _puffs.multimesh.visible_instance_count = smoke
    _busy = chips + smoke > 0
    if not _busy:
        hide()


func _put(node: MultiMeshInstance3D, i: int, turn: Basis, at: Vector3, tint: Color) -> void:
    node.multimesh.set_instance_transform(i, Transform3D(turn, at))
    node.multimesh.set_instance_color(i, tint)


func clear() -> void:
    for list: Array[Array] in [_bits, _smoke]:
        for one in list:
            one[0] = 0.0
    for node: MultiMeshInstance3D in [_shards, _puffs]:
        node.multimesh.visible_instance_count = 0
    _busy = false
    hide()
