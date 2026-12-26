extends Node3D
## 弾、閃光、着弾の土ぼこり。どれも使い回しで、戦闘の1コマごとに進める。
## 見えている玉が触れた時と、はじけた炎の中にいた時だけ当たる。
const Impact = preload("res://boss_motion/impact.gd")
const AMBER := Color(1.0, 0.66, 0.20)
const CORE := Color(1.0, 0.93, 0.72)
const FLASH := Color(1.0, 0.80, 0.45)
const SERA_RADIUS := 0.29
const BALLS := 8
const FLASHES := 8
const FLASH_TIME := 0.18
var _balls: Array[Node3D] = []
var _flashes: Array[MeshInstance3D] = []
var _flash_left := PackedFloat32Array()
var _next_flash := 0
var _impact := Impact.new()
## 飛んでいる弾。1つの着弾に、砲口の数だけ弾を割り当てる
var _flying: Array[Dictionary] = []


func _init() -> void:
    name = "QuartetShots"


func _ready() -> void:
    top_level = true
    for i in BALLS:
        var ball := _ball(CORE, false)
        var halo := _ball(AMBER, true)
        halo.scale = Vector3.ONE * 1.5
        halo.show()
        ball.add_child(halo)
        add_child(ball)
        _balls.append(ball)
    for i in FLASHES:
        var flash := _ball(FLASH, false)
        add_child(flash)
        _flashes.append(flash)
        _flash_left.append(0.0)
    add_child(_impact)


## 枠線は機体の下にある物だけの前後を見て描かれる。光る玉も機体の下に置き、奥の線が玉の上に出ないようにする。
func join(model: Node3D) -> void:
    physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
    model.add_child(self)
    for part in find_children("*", "GeometryInstance3D", true, false):
        var mist: bool = part is MultiMeshInstance3D and ((part.multimesh.mesh as PrimitiveMesh).material as BaseMaterial3D).transparency != 0
        part.set_meta(&"sera_skip_common_id_outline" if mist else &"sera_outline_occluder_only", true)


## 半径1の光る玉。shell は裏の面だけを描き、芯を中に見せる。
static func _ball(tint: Color, shell: bool) -> MeshInstance3D:
    var glow := StandardMaterial3D.new()
    glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    glow.albedo_color = tint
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
        burst(from[i], float(shot.size) * 2.1)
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
            Basis.looking_at(-way, side).scaled_local(Vector3(1.0, 1.0, 2.4) * float(s.size)), _along(s, i, u))


## 相手に当たった弾を返す。push は弾が押す向き。
func advance(dt: float, player_pos: Vector3) -> Array[Dictionary]:
    _impact.advance(dt)
    for i in FLASHES:
        if _flash_left[i] > 0.0:
            _flash_left[i] -= dt
            _flashes[i].scale = Vector3.ONE * float(_flashes[i].get_meta(&"size")) * maxf(0.05, sin(PI * 0.5 * clampf(_flash_left[i] / FLASH_TIME, 0.0, 1.0)))
            if _flash_left[i] <= 0.0:
                _flashes[i].hide()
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


func burst(at: Vector3, size: float) -> void:
    var flash := _flashes[_next_flash]
    flash.global_position = at
    flash.set_meta(&"size", size)
    flash.scale = Vector3.ONE * size * 0.5
    flash.show()
    _flash_left[_next_flash] = FLASH_TIME
    _next_flash = (_next_flash + 1) % FLASHES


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
