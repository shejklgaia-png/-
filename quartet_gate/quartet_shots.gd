extends Node3D
## 弾、閃光、着弾の輪、床の円。どれも使い回しで、戦闘の1コマごとに進める。
const Cue = preload("res://kite_gate/kite_telegraph.gd")
const AMBER := Color(1.0, 0.66, 0.20)
const CORE := Color(1.0, 0.93, 0.72)
const FLASH := Color(1.0, 0.80, 0.45)
const BALLS := 6
const CUES := 6
const RINGS := 4
const FLASHES := 4
var _balls: Array[Node3D] = []
var _cues: Array[Cue] = []
var _rings: Array[Cue] = []
var _flashes: Array[MeshInstance3D] = []
var _flash_left := PackedFloat32Array()
var _next_ring := 0
var _next_flash := 0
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
    for i in CUES:
        _cues.append(_cue("QuartetCue%d" % i))
    for i in RINGS:
        _rings.append(_cue("QuartetRing%d" % i))


func _cue(key: String) -> Cue:
    var cue := Cue.new()
    cue.name = key
    add_child(cue)
    return cue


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


## 床の円を出し、その番号を返す。
func mark(at: Vector3, radius: float) -> int:
    for i in CUES:
        if not _cues[i].visible:
            _cues[i].arc(at, Vector3.BACK, radius, 1, 0.0, TAU)
            return i
    return -1


func unmark(slot: int) -> void:
    if slot >= 0:
        _cues[slot].hide()


## ways は砲口の向き。arc が大きいほど、その向きへ長く飛んでから落ちる。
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
        "time": clampf(far / float(shot.speed), 0.16, 0.7)}))
    _place(_flying.back())


func _place(s: Dictionary) -> void:
    var u: float = clampf(s.age / s.time, 0.0, 1.0)
    for i in s.balls.size():
        var a: Vector3 = s.from[i]
        var b: Vector3 = s.bend[i]
        var c: Vector3 = s.goal
        var way := (b - a).lerp(c - b, u).normalized()
        var ball := _balls[s.balls[i]]
        var side := Vector3.UP if absf(way.y) < 0.95 else Vector3.RIGHT
        ball.global_transform = Transform3D(Basis.looking_at(-way, side).scaled_local(Vector3(1.0, 1.0, 2.4) * float(s.size)),
            a.lerp(b, u).lerp(b.lerp(c, u), u))


## 着弾した弾を返す。
func advance(dt: float) -> Array[Dictionary]:
    for ring in _rings:
        ring.advance_shock(dt)
    for i in FLASHES:
        if _flash_left[i] > 0.0:
            _flash_left[i] -= dt
            _flashes[i].scale = Vector3.ONE * float(_flashes[i].get_meta(&"size")) * maxf(0.05, sin(PI * 0.5 * clampf(_flash_left[i] / 0.18, 0.0, 1.0)))
            if _flash_left[i] <= 0.0:
                _flashes[i].hide()
    var landed: Array[Dictionary] = []
    for s in _flying.duplicate():
        s.age += dt
        if s.age < s.time:
            _place(s)
            continue
        _flying.erase(s)
        for b: int in s.balls:
            _balls[b].hide()
        unmark(s.cue)
        burst(s.goal + Vector3.UP * 0.3, minf(1.25, float(s.blast) * 0.5))
        shock(s.goal, s.blast)
        landed.append(s)
    return landed


func burst(at: Vector3, size: float) -> void:
    var flash := _flashes[_next_flash]
    flash.global_position = at
    flash.set_meta(&"size", size)
    flash.scale = Vector3.ONE * size * 0.5
    flash.show()
    _flash_left[_next_flash] = 0.18
    _next_flash = (_next_flash + 1) % FLASHES


func shock(at: Vector3, radius: float) -> void:
    _rings[_next_ring].shock(at, radius)
    _next_ring = (_next_ring + 1) % RINGS


func clear() -> void:
    _flying.clear()
    for node in _balls + _cues + _rings + _flashes:
        (node as Node3D).hide()
