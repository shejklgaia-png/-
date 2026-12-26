extends Node3D
## 送風。吸われていく砂ぼこりと、吹き飛ぶ砂ぼこり・板切れ。
## 風に押されるのは砂ぼこりが流れている所だけで、傷が付くのは飛んできた板切れが触れた時だけ。
const DUST := 90
const SCRAP := 26
const REACH := 14.0
## 風の広がり(中心からの角度)と、押される幅の半分(m)
const HALF := 0.30
const WIDE := 2.7
const SPEED := 19.0
const RADIUS := 0.17
const HAZE := Color(0.72, 0.71, 0.68)
const PLATE := Color(0.27, 0.29, 0.33)
var _haze := MultiMeshInstance3D.new()
var _plates := MultiMeshInstance3D.new()
## 1つ分は [残り秒, 寿命, 位置, 速さ, 大きさ, 砂ぼこりは速さの変わり方・板切れは回る軸, 速さで伸びる割合]
var _dust: Array[Array] = []
var _scrap: Array[Array] = []
var _due := 0.0
var _next := {}
var _rng := RandomNumberGenerator.new()


func _init() -> void:
    name = "QuartetGale"
    top_level = true
    var ball := SphereMesh.new()
    ball.radius = 1.0
    ball.height = 1.6
    ball.radial_segments = 8
    ball.rings = 4
    var chip := BoxMesh.new()
    chip.size = Vector3(1.0, 0.22, 0.7)
    _fill(_haze, ball, _dust, DUST, true)
    _fill(_plates, chip, _scrap, SCRAP, false)


func _fill(node: MultiMeshInstance3D, mesh: PrimitiveMesh, store: Array[Array], count: int, soft: bool) -> void:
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
    node.multimesh = many
    node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    node.custom_aabb = AABB(Vector3(-60.0, -5.0, -60.0), Vector3(120.0, 25.0, 120.0))
    add_child(node)
    for i in count:
        store.append([0.0, 1.0, Vector3.ZERO, Vector3.ZERO, 0.0, Vector3.UP, 0.0])
        _hide(node, i)
    _next[store.size()] = 0


func _hide(node: MultiMeshInstance3D, i: int) -> void:
    node.multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * 0.0001), Vector3.DOWN * 9.0))


func _add(store: Array[Array], bit: Array) -> void:
    var i: int = _next[store.size()]
    if store[i][0] <= 0.0:
        store[i] = bit
        _next[store.size()] = (i + 1) % store.size()


func _spread(yaw: float, wide: float) -> Vector3:
    return Vector3.BACK.rotated(Vector3.UP, yaw + clampf(_rng.randfn(0.0, wide), -HALF, HALF))


## 床の砂ぼこりが、筋になってファンの口へ吸われていく。
func draw_in(mouths: Array[Vector3], yaw: float, power: float, dt: float) -> void:
    _due -= dt * power
    while _due <= 0.0:
        _due += 0.013
        var mouth := mouths[_rng.randi() % mouths.size()]
        var from := Vector3(mouth.x, 0.06, mouth.z) + _spread(yaw, 0.30) * _rng.randf_range(1.6, 8.0)
        var way := mouth + Vector3(_rng.randf_range(-0.5, 0.5), _rng.randf_range(-0.5, 0.5), 0.0) - from
        var life := _rng.randf_range(0.45, 0.75)
        # 始めはゆっくり、口の近くで速く
        _add(_dust, [life, life, from, way / life * 0.30, _rng.randf_range(0.045, 0.075), way / life / life * 1.4, 1.0])


## ファンの口から前へ。筋になる砂、床を転がる土煙、床からめくれて人の高さを飛ぶ板切れ。
## reach は見えている流れの長さ(相手の少し先まで)。
func blow(mouths: Array[Vector3], yaw: float, power: float, reach: float, dt: float) -> void:
    _due -= dt * power
    while _due <= 0.0:
        _due += 0.008
        var mouth := mouths[_rng.randi() % mouths.size()]
        var middle := (mouths[0] + mouths[-1]) * 0.5
        var goal := Vector3(middle.x, 0.0, middle.z) + _spread(yaw, 0.13) * reach
        var kind := _rng.randf()
        if kind < 0.24:
            var from := Vector3(mouth.x, _rng.randf_range(0.25, 0.9), mouth.z)
            var run := goal + Vector3.UP * _rng.randf_range(0.35, 1.9) - from
            var time := run.length() / (SPEED * _rng.randf_range(0.85, 1.15))
            _add(_scrap, [time, time, from, run / time, _rng.randf_range(0.24, 0.42), Vector3(_rng.randfn(), _rng.randfn(), _rng.randfn()).normalized(), 0.0])
        elif kind < 0.46:
            var from := Vector3(mouth.x, 0.12, mouth.z) + _spread(yaw, 0.2) * _rng.randf_range(0.5, 3.0)
            var way := (goal - from) * _rng.randf_range(0.35, 0.7)
            _add(_dust, [0.6, 0.6, from, way / 0.42, _rng.randf_range(0.16, 0.30), -way / 0.7, 0.05])
        else:
            var from := mouth + Vector3(_rng.randf_range(-0.7, 0.7), _rng.randf_range(-0.9, 0.7), 0.0).rotated(Vector3.UP, yaw)
            var run := goal + Vector3.UP * _rng.randf_range(0.1, 2.8) - from
            var time := run.length() / (SPEED * _rng.randf_range(1.0, 1.35))
            _add(_dust, [time, time, from, run / time, _rng.randf_range(0.045, 0.085), Vector3.ZERO, 1.0])


## 撃ち終えた砲口から上がる、熱い煙。
func vent(at: Vector3) -> void:
    var life := _rng.randf_range(0.7, 1.1)
    _add(_dust, [life, life, at, Vector3(_rng.randf_range(-0.2, 0.2), 0.9, _rng.randf_range(-0.2, 0.2)), _rng.randf_range(0.17, 0.30), Vector3.UP * 0.6, 0.1])


## 風の中にいるか。いれば 1、縁では弱い。流れの幅は2つのファンの幅で、奥まで変わらない。
static func inside(at: Vector3, from: Vector3, yaw: float) -> float:
    var away := Vector3(at.x - from.x, 0.0, at.z - from.z).rotated(Vector3.UP, -yaw)
    return 1.0 - smoothstep(WIDE - 0.6, WIDE, absf(away.x)) if away.z > 0.3 and away.z < REACH else 0.0


## 粒を進め、飛んでいる板切れが相手に触れたかを返す。
func advance(dt: float, touches: Callable) -> bool:
    var struck := false
    for i in DUST:
        var d := _dust[i]
        if d[0] <= 0.0:
            continue
        d[0] -= dt
        d[3] += d[5] * dt
        d[2] += d[3] * dt
        if d[0] <= 0.0:
            _hide(_haze, i)
            continue
        var u := 1.0 - float(d[0]) / float(d[1])
        # 速い時は、流れの向きへ伸びて見える
        var speed: float = d[3].length()
        var way: Vector3 = d[3] / maxf(0.01, speed)
        var size: float = d[4] * (0.7 + 0.9 * u)
        _haze.multimesh.set_instance_transform(i, Transform3D(Basis.looking_at(way, Vector3.UP if absf(way.y) < 0.95 else Vector3.RIGHT)
            .scaled_local(Vector3(size, size, size * (1.0 + speed * float(d[6])))), d[2]))
        _haze.multimesh.set_instance_color(i, Color(HAZE, (0.70 if float(d[6]) > 0.5 else 0.40) * sin(PI * clampf(u, 0.08, 1.0))))
    for i in SCRAP:
        var s := _scrap[i]
        if s[0] <= 0.0:
            continue
        var last: Vector3 = s[2]
        s[0] -= dt
        s[2] += s[3] * dt
        if s[0] <= 0.0:
            _hide(_plates, i)
            continue
        if not struck and touches.call(last, s[2], RADIUS):
            struck = true
            s[0] = 0.0
            _hide(_plates, i)
            continue
        var u := 1.0 - float(s[0]) / float(s[1])
        _plates.multimesh.set_instance_transform(i, Transform3D(Basis(s[5], u * 17.0).scaled(Vector3.ONE * s[4] * minf(1.0, u * 8.0 + 0.1)), s[2]))
        _plates.multimesh.set_instance_color(i, PLATE.lightened(0.12 * (i % 3)))
    return struck


func clear() -> void:
    for i in DUST:
        _dust[i][0] = 0.0
        _hide(_haze, i)
    for i in SCRAP:
        _scrap[i][0] = 0.0
        _hide(_plates, i)
