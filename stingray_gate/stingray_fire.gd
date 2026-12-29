extends "res://walker_gate/walker_fire.gd"
## スティングレイの弾と音。翼の下の筒から撃つとげが、まっすぐ飛んで床に刺さり、しばらくして消える。
## 色は口の砲と同じ水色。橙は、目と、斬り返しの合図のために空けておく。
const ICE := Color(0.78, 0.97, 1.0)
const CYAN := Color(0.24, 0.72, 0.96)
const SPINE := Color(0.62, 0.68, 0.75)
const STUCK := 1.1
const LONG := 0.52
## 床に刺さったとげ [残り秒, 置き方]
var _stuck: Array[Array] = []


func setup(impact: Impact, arms: Array) -> void:
    super.setup(impact, arms)
    name = "StingrayFire"
    _shells.multimesh.mesh = _lathe([[0.0, LONG], [0.055, 0.12], [0.085, -0.10], [0.05, -0.34], [0.0, -0.40]], false)
    _shells.multimesh.mesh.surface_set_material(0, _ink(true))
    _shells.multimesh.instance_count = 0
    _shells.multimesh.instance_count = BOLTS * 2
    _voice("spike", _make_shot(0.6, 340.0, 30.0, 0.62), -9.0)
    _voice("thud", _make_shot(1.5, 58.0, 8.0, 0.24), -5.0)
    _voice("swing", _make_swing(), -9.0)


func say(key: String) -> void:
    _voices[key].play()


func spike(at: Vector3, way: Vector3, shot: Dictionary) -> void:
    flash(at, way, 0.85)
    _haze(at, way, 3, 0.13, SMOKE)
    _bolts.append(shot.merged({"kind": "spike", "at": at, "way": way, "age": 0.0, "far": 38.0}))
    _voices["spike"].play()


func _star() -> ArrayMesh:
    var tool := SurfaceTool.new()
    tool.begin(Mesh.PRIMITIVE_TRIANGLES)
    for i in 6:
        var side := Vector3.RIGHT.rotated(Vector3.BACK, TAU * i / 6.0)
        var next := Vector3.RIGHT.rotated(Vector3.BACK, TAU * (i + 1) / 6.0)
        var spike_ := (side + next).normalized() * (0.42 if i % 2 == 0 else 0.28) + Vector3.BACK * 0.24
        for v: Array in [[side * 0.13, ICE], [spike_, CYAN], [next * 0.13, ICE], [side * 0.13, ICE], [next * 0.13, ICE], [Vector3.BACK * 1.05, CYAN]]:
            tool.set_color(v[1])
            tool.add_vertex(v[0])
    var ink := _ink(false)
    ink.cull_mode = BaseMaterial3D.CULL_DISABLED
    tool.set_material(ink)
    return tool.commit()


func _land(s: Dictionary, spot: Vector3, ground: bool) -> void:
    _burst(spot, 7, 4.5)
    if ground:
        _impact.dust(spot, 0.45, (s.way as Vector3) * 0.5)
        _stuck.append([STUCK, Transform3D(_facing(s.way), spot + (s.way as Vector3) * -0.22)])


func _draw(dt: float) -> void:
    var count := 0
    var body := _shells.multimesh
    var streak := _slugs.multimesh
    var lines := 0
    for s in _bolts:
        if count >= body.instance_count:
            break
        var turn := _facing(s.way)
        body.set_instance_transform(count, Transform3D(turn, s.at))
        body.set_instance_color(count, SPINE.lightened(0.25))
        count += 1
        if lines < BOLTS:
            var tail := minf(1.7, float(s.age) * float(s.speed))
            streak.set_instance_transform(lines, Transform3D(turn * Basis.from_scale(Vector3(0.75, 0.75, maxf(0.05, tail))), (s.at as Vector3) - (s.way as Vector3) * (0.3 + tail * 0.5)))
            streak.set_instance_color(lines, CYAN)
            lines += 1
    var keep: Array[Array] = []
    for p in _stuck:
        p[0] -= dt
        if p[0] <= 0.0 or count >= body.instance_count:
            continue
        keep.append(p)
        var at: Transform3D = p[1]
        body.set_instance_transform(count, at.scaled_local(Vector3.ONE * clampf(p[0] / 0.22, 0.02, 1.0)))
        body.set_instance_color(count, SPINE)
        count += 1
    _stuck = keep
    body.visible_instance_count = count
    streak.visible_instance_count = lines
    var smoke: Array[Array] = []
    for p in _smoke:
        p[0] -= dt
        if p[0] > 0.0:
            p[3] *= exp(-dt * 3.2)
            p[2] += p[3] * dt
            smoke.append(p)
    _smoke = smoke
    _puffs.multimesh.visible_instance_count = _smoke.size()
    for i in _smoke.size():
        var p := _smoke[i]
        var u: float = 1.0 - p[0] / p[1]
        _puffs.multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * float(p[4]) * lerpf(0.6, 1.7, 1.0 - (1.0 - u) * (1.0 - u))), p[2]))
        _puffs.multimesh.set_instance_color(i, Color(p[5], 0.50 * (1.0 - u) * (1.0 - u)))
    var glints: Array[Array] = []
    for g in _glints:
        g[0] -= dt
        if g[0] > 0.0:
            g[3] += Vector3.DOWN * 14.0 * dt
            g[2] += g[3] * dt
            glints.append(g)
    _glints = glints
    _sparks.multimesh.visible_instance_count = _glints.size()
    for i in _glints.size():
        var g := _glints[i]
        var way: Vector3 = (g[3] as Vector3).normalized() if (g[3] as Vector3).length() > 0.01 else Vector3.UP
        _sparks.multimesh.set_instance_transform(i, Transform3D(_facing(way) * Basis.from_scale(Vector3.ONE * float(g[4]) * clampf(g[0] / 0.12, 0.05, 1.0)), g[2]))
        _sparks.multimesh.set_instance_color(i, ICE if i % 3 > 0 else CYAN)


func clear() -> void:
    super.clear()
    _stuck.clear()


## 尾が風を切る音。
func _make_swing() -> AudioStreamWAV:
    var frames := PackedFloat32Array()
    frames.resize(RATE * 45 / 100)
    var noise := RandomNumberGenerator.new()
    noise.seed = 4177
    var soft := 0.0
    var base := 0.0
    for i in frames.size():
        var u := float(i) / frames.size()
        soft = lerpf(soft, noise.randf_range(-1.0, 1.0), 0.05 + 0.30 * sin(PI * u))
        base = lerpf(base, soft, 0.02)
        frames[i] = (soft - base) * pow(sin(PI * pow(u, 0.7)), 2.0) * 1.5
    return _wave(frames, false)
