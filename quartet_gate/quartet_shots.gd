extends Node3D
## 弾、閃光、着弾の土ぼこり。どれも使い回しで、戦闘の1コマごとに進める。
## 見えている玉が触れた時と、はじけた炎の中にいた時だけ当たる。
const Impact = preload("res://boss_motion/impact.gd")
const AMBER := Color(1.0, 0.66, 0.20)
const CORE := Color(1.0, 0.95, 0.80)
const SERA_RADIUS := 0.29
const BALLS := 8
const FLASHES := 8
## 砲口の炎は数コマで消える。はじけた炎はそれより少し長い
const MUZZLE_TIME := 0.10
const BURST_TIME := 0.17
var _balls: Array[Node3D] = []
var _flashes: Array[Node3D] = []
## 1つ分は [残り秒, 寿命, 位置, 大きさ, 噴く向き(0なら周り全部)]
var _flares: Array[Array] = []
var _next_flash := 0
var _impact := Impact.new()
## 飛んでいる弾。1つの着弾に、砲口の数だけ弾を割り当てる
var _flying: Array[Dictionary] = []


func _init() -> void:
    name = "QuartetShots"


func _ready() -> void:
    top_level = true
    for i in BALLS:
        # 芯の周りの薄い光と、後ろへ引く尾
        var ball := _ball(CORE, false)
        for shape: Array in [[1.32, 0.50, 0.0, true], [0.86, 0.38, -1.05, false]]:
            var glow := _ball(Color(AMBER, shape[1]), shape[3])
            glow.scale = Vector3(shape[0], shape[0], 1.32)
            glow.position.z = shape[2]
            glow.show()
            ball.add_child(glow)
        add_child(ball)
        _balls.append(ball)
    for i in FLASHES:
        # 外の炎、芯、左右へ抜ける舌
        var flash := Node3D.new()
        for tint: Color in [AMBER, CORE, AMBER, AMBER]:
            var tongue := _ball(tint, false)
            tongue.show()
            flash.add_child(tongue)
        flash.hide()
        add_child(flash)
        _flashes.append(flash)
        _flares.append([0.0, 1.0, Vector3.ZERO, 0.0, Vector3.ZERO])
    add_child(_impact)


## 機体の下に置く。光は枠線より後に描くので、機体の線が光の上に出ない。破片のように中身の詰まった物は、後ろの線だけを隠す。
func join(model: Node3D) -> void:
    under(self, model)


static func under(node: Node3D, model: Node3D) -> void:
    node.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
    model.add_child(node)
    for part in node.find_children("*", "GeometryInstance3D", true, false):
        var mesh: Mesh = part.multimesh.mesh if part is MultiMeshInstance3D else part.mesh
        var clear := (mesh.surface_get_material(0) as BaseMaterial3D).transparency != BaseMaterial3D.TRANSPARENCY_DISABLED
        part.set_meta(&"sera_skip_common_id_outline" if clear else &"sera_outline_occluder_only", true)


## 光の材質。半透明の順番で描くと、枠線より後になる。芯(core)は外の炎より後に重ねる。
static func light(tint: Color, core: bool) -> StandardMaterial3D:
    var glow := StandardMaterial3D.new()
    glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    glow.albedo_color = tint
    glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    glow.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
    glow.render_priority = 1 if core else 0
    return glow


## 半径1の光る玉。shell は裏の面だけを描き、芯を中に見せる。
static func _ball(tint: Color, shell: bool) -> MeshInstance3D:
    var glow := light(tint, tint == CORE)
    if shell:
        glow.cull_mode = BaseMaterial3D.CULL_FRONT
    var ball := SphereMesh.new()
    ball.radius = 1.0
    ball.height = 2.0
    ball.radial_segments = 12
    ball.rings = 6
    ball.material = glow
    var node := MeshInstance3D.new()
    node.mesh = ball
    node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    node.hide()
    return node


## ways は砲口の向き。arc が大きいほど、その向きへ長く飛んでから落ちる。
## shot は size 玉の半径 / speed / arc / blast はじけた炎の半径 / damage。
func fire(from: Array[Vector3], ways: Array[Vector3], goal: Vector3, shot: Dictionary) -> void:
    var far := from[0].distance_to(goal)
    var used: Array[int] = []
    for i in from.size():
        burst(from[i], float(shot.size) * 2.1, ways[i])
        for b in BALLS:
            if not _balls[b].visible:
                _balls[b].show()
                used.append(b)
                break
    var bend: Array[Vector3] = []
    for i in from.size():
        bend.append(from[i].lerp(goal, 0.5).lerp(from[i] + ways[i] * far * 0.55, float(shot.arc)))
    _flying.append(shot.merged({"from": from, "bend": bend, "goal": goal, "balls": used, "age": 0.0,
        "time": clampf(far / float(shot.speed), 0.16, 0.9)}))
    _place(_flying.back())


static func _along(s: Dictionary, i: int, u: float) -> Vector3:
    return (s.from[i] as Vector3).lerp(s.bend[i], u).lerp((s.bend[i] as Vector3).lerp(s.goal, u), u)


func _place(s: Dictionary) -> void:
    var u: float = clampf(s.age / s.time, 0.0, 1.0)
    for i in s.balls.size():
        var way := ((s.bend[i] - s.from[i]) as Vector3).lerp(s.goal - s.bend[i], u).normalized()
        var side := Vector3.UP if absf(way.y) < 0.95 else Vector3.RIGHT
        _balls[s.balls[i]].global_transform = Transform3D(
            Basis.looking_at(-way, side).scaled_local(Vector3(1.0, 1.0, 3.0) * float(s.size)), _along(s, i, u))


## 相手に当たった弾を返す。push は弾が押す向き。
func advance(dt: float, player_pos: Vector3) -> Array[Dictionary]:
    _impact.advance(dt)
    for i in FLASHES:
        if _flares[i][0] > 0.0:
            _flares[i][0] -= dt
            _flare(i)
    var struck: Array[Dictionary] = []
    var low := player_pos + Vector3.UP * 0.29
    var high := player_pos + Vector3.UP * 1.71
    for s in _flying.duplicate():
        var before: float = clampf(s.age / s.time, 0.0, 1.0)
        s.age += dt
        var now: float = clampf(s.age / s.time, 0.0, 1.0)
        var spot := Vector3.INF
        for i in s.balls.size():
            var ends := Geometry3D.get_closest_points_between_segments(_along(s, i, before), _along(s, i, now), low, high)
            if ends[0].distance_to(ends[1]) <= float(s.size) + SERA_RADIUS:
                spot = ends[0]
                break
        var hit := spot.is_finite()
        if not hit:
            if now < 1.0:
                _place(s)
                continue
            spot = s.goal
            hit = Geometry3D.get_closest_point_to_segment(spot, low, high).distance_to(spot) <= float(s.blast) + SERA_RADIUS
        _flying.erase(s)
        for b: int in s.balls:
            _balls[b].hide()
        burst(spot + Vector3.UP * 0.2, float(s.blast) * 0.55)
        if spot.y < 1.0:
            _impact.strike(spot, float(s.blast) * 0.55)
        if hit:
            var way: Vector3 = s.goal - s.from[0]
            struck.append({"damage": s.damage, "push": Vector3(way.x, 0.0, way.z).normalized()})
    return struck


## 光をはじけさせる。way は砲口の向き。省くと、その場で周りへ広がる。
func burst(at: Vector3, size: float, way: Vector3 = Vector3.ZERO) -> void:
    var time := BURST_TIME if way.is_zero_approx() else MUZZLE_TIME
    _flares[_next_flash] = [time, time, at, size, way]
    _flashes[_next_flash].show()
    _flare(_next_flash)
    _next_flash = (_next_flash + 1) % FLASHES


## 砲口では前と左右へ抜ける短い炎、着弾では広がって薄れる玉にする。
func _flare(i: int) -> void:
    var flare: Array = _flares[i]
    var flash := _flashes[i]
    if flare[0] <= 0.0:
        flash.hide()
        return
    var t: float = 1.0 - flare[0] / flare[1]
    var open := 1.0 - pow(1.0 - t, 3.0)
    var fade := 1.0 - smoothstep(0.30, 1.0, t)
    var size: float = flare[3]
    var way: Vector3 = flare[4]
    var ahead := not way.is_zero_approx()
    var side := Vector3.UP if absf(way.y) < 0.95 else Vector3.RIGHT
    flash.global_transform = Transform3D(Basis.looking_at(-way, side) if ahead else Basis.IDENTITY, flare[2])
    var lights := flash.get_children()
    var shape: Array[Vector3] = [Vector3.ONE * (0.55 + 0.45 * open), Vector3.ONE * (0.40 + 0.18 * open)]
    if ahead:
        shape = [Vector3(0.50, 0.50, 0.75 + 0.55 * open) * (1.0 - 0.35 * t), Vector3(0.30, 0.30, 0.60 + 0.45 * open) * (1.0 - 0.45 * t)]
    for k in 2:
        lights[k].transform = Transform3D(Basis.from_scale(shape[k] * size), Vector3(0.0, 0.0, shape[k].z * size * 0.75 if ahead else 0.0))
        _fade(lights[k], (1.0 if ahead else 0.6) * fade if k == 0 else 1.0 - smoothstep(0.15, 0.80, t))
    for k in [2, 3]:
        lights[k].visible = ahead
        if ahead:
            var out := Vector3(1.0 if k == 2 else -1.0, 0.12, -0.32).normalized()
            var long := size * (0.55 + 0.60 * open)
            lights[k].transform = Transform3D(Basis.looking_at(-out, Vector3.UP).scaled_local(Vector3(0.30, 0.24, 1.0) * Vector3(size, size, long) * (1.0 - 0.4 * t)), out * long * 0.85)
            _fade(lights[k], 0.85 * fade)


func _fade(node: MeshInstance3D, alpha: float) -> void:
    ((node.mesh as PrimitiveMesh).material as BaseMaterial3D).albedo_color.a = alpha


## 弾を使わない技の、床を打った時の土ぼこり。
func strike(at: Vector3, power: float, way: Vector3 = Vector3.ZERO) -> void:
    _impact.strike(at, power, way)


func dust(at: Vector3, power: float, way: Vector3 = Vector3.ZERO) -> void:
    _impact.dust(at, power, way)


func clear() -> void:
    _flying.clear()
    _impact.clear()
    for node in _balls + _flashes:
        (node as Node3D).hide()
