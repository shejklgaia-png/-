extends Node3D
## バイシクルスター戦の土、破片、床の傷、脚の細い軌跡、音。見た目の決まりは docs/agent/RULES_EFFECTS_ja.md。
## 時間は技の時計(bikeman_moves.gd)が advance() で進める。
const ORDER = preload("res://scripts/render_order_policy.gd")
const Ground = preload("res://scripts/bittaran_ground_fx.gd")
const RATE := 22050
const BITS := 110
const DUST := Color(0.66, 0.70, 0.74, 0.75)
const SPARK := Color(0.92, 0.95, 0.98, 1.0)
const SOOT := Color(0.13, 0.15, 0.19, 0.80)
const WAKE := Color(0.80, 0.85, 0.88)
const WAKE_TIME := 0.13
const WAKE_WIDE := 0.13
const SCARS := 420                 # 床の傷の数の上限
const SCAR_TIME := 7.0
var _grounds: Array[Node3D] = []
var _turn := 0
var _bits: MultiMesh
var _grit: Array[Dictionary] = []
var _wake: ImmediateMesh
var _trail: Array = []             # [先, 幅の向き, 経った秒]
var _trail_on := false
var _scars: MultiMesh
var _scar_rows: Array[Dictionary] = []
var _scar_from := Vector3.INF
var _hum: AudioStreamPlayer
var _grind: AudioStreamPlayer
var _boom: AudioStreamPlayer
var _air: AudioStreamPlayer
var _clang: AudioStreamPlayer
var _rng := RandomNumberGenerator.new()
var _due := 0.0
var _big: Node3D
var _plank: Node3D
var _slips: Array = []
var _sweeps: Array = []
var _sweep := ImmediateMesh.new()
const SWEEP_TIME := 0.36
var _slip := ImmediateMesh.new()
const SLIP_TIME := 0.42
var _wing := {}
var _grind_goal := 0.0


func seed_with(n: int) -> void:
    _rng.seed = n


func _ready() -> void:
    physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
    for i in 2:                    # 続けて2つ打つ技があるので、衝撃波は2つを交代で使う
        var g: Node3D = Ground.new()
        g.sole = Vector2(0.55, 0.55)
        g.reach = Vector2(1.55, 1.55)
        g.corner = 1.5
        add_child(g)
        _grounds.append(g)
    var chip := BoxMesh.new()
    _bits = _pool("Bits", chip, BITS, ORDER.HIT_SPARKS)
    var groove := PlaneMesh.new()
    groove.size = Vector2.ONE
    _scars = _pool("FloorScars", groove, SCARS, ORDER.DEPTH_TESTED_EMISSIVE)
    _wake = ImmediateMesh.new()
    var ribbon := MeshInstance3D.new()
    ribbon.name = "LegWake"
    ribbon.mesh = _wake
    ribbon.material_override = _ink(ORDER.DEPTH_TESTED_EMISSIVE)
    ribbon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    ribbon.custom_aabb = AABB(Vector3(-200, -2, -200), Vector3(400, 40, 400))
    add_child(ribbon)
    var line := ribbon.duplicate() as MeshInstance3D
    line.name = "RunSlip"
    line.mesh = _slip
    add_child(line)
    var band := ribbon.duplicate() as MeshInstance3D
    band.name = "SwingArc"
    band.mesh = _sweep
    add_child(band)
    _air = _voice("Swish", _make_swish(), -6.0)
    _boom = _voice("Stab", _make_boom(), -3.0)
    _clang = _voice("Clang", _make_clang(), -13.0)
    _hum = _voice("Hover", _make_hum(), -26.0)
    _grind = _voice("Grind", _make_grind(), -80.0)


func _ink(order: int) -> StandardMaterial3D:
    var m := StandardMaterial3D.new()
    m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    m.vertex_color_use_as_albedo = true
    m.vertex_color_is_srgb = true
    m.cull_mode = BaseMaterial3D.CULL_DISABLED
    m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    m.render_priority = order
    return m


func _pool(key: String, mesh: Mesh, size: int, order: int) -> MultiMesh:
    var pool := MultiMesh.new()
    pool.transform_format = MultiMesh.TRANSFORM_3D
    pool.use_colors = true
    pool.mesh = mesh
    pool.instance_count = size
    pool.visible_instance_count = 0
    var node := MultiMeshInstance3D.new()
    node.name = key
    node.multimesh = pool
    node.material_override = _ink(order)
    node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    node.custom_aabb = AABB(Vector3(-200, -2, -200), Vector3(400, 40, 400))
    add_child(node)
    return pool


# --- 場面から呼ぶ物 -------------------------------------------------------

## 脚の先が床を突いた。reach は当たりの半径
func stab(at: Vector3, _reach: float, loud := 1.0) -> void:
    _turn = 1 - _turn
    var g := _grounds[_turn]
    g.emit_stomp(Transform3D(Basis.IDENTITY.scaled(Vector3.ONE), Vector3(at.x, 0.0, at.z)))
    _boom.pitch_scale = lerpf(1.25, 0.95, loud)
    _boom.play()
    _clang.pitch_scale = _rng.randf_range(0.92, 1.05)
    _clang.play()
    for i in 10:
        _bit(at + Vector3.UP * 0.1, Vector3(_rng.randf_range(-2.4, 2.4), _rng.randf_range(2.0, 5.0), _rng.randf_range(-2.4, 2.4)), 0.06, 0.0, 0.4, SPARK, 12.0)


## 太い基部が床を叩いた。reach は当たりの半径
func slam(at: Vector3, _reach: float) -> void:
    if _big == null:
        _big = Ground.new()
        _big.sole = Vector2(1.35, 1.35)
        _big.reach = Vector2(2.4, 2.4)
        _big.corner = 2.1
        add_child(_big)
    _big.emit_stomp(Transform3D(Basis.IDENTITY, Vector3(at.x, 0.0, at.z)))
    _boom.pitch_scale = 0.72
    _boom.play()
    _clang.pitch_scale = 0.55
    _clang.play()


## 手のひらが床を打つ音
func thump(loud: float) -> void:
    _boom.pitch_scale = lerpf(1.9, 1.2, loud)
    _boom.play()


## 基部の底が床を引きずる。土を後ろへ巻く
func drag(at: Vector3, dt: float) -> void:
    _due -= dt
    if _due > 0.0:
        return
    _due = 0.06
    _grounds[_turn].emit_footstep(at, Vector2(0.5, 0.5), 0.8)


## 壊れた主翼。付け根から外れて倒れ、しばらく床に残ってから沈む
func drop_wing(piece: MeshInstance3D, at: Transform3D, away: Vector3) -> void:
    if piece == null:
        return
    add_child(piece)
    piece.global_transform = at
    _wing = {"node": piece, "age": 0.0, "from": at, "away": -away, "landed": false}


## 静かに着く(登場の着地、脚を抜く)
func touch(at: Vector3, weight := 0.6) -> void:
    _grounds[_turn].emit_footstep(at, Vector2(0.35, 0.35), weight)


## 脚が抜ける時、土を跳ね上げる
func pluck(at: Vector3, way: Vector3) -> void:
    _grounds[_turn].emit_kick(at, way)
    _air.pitch_scale = 1.1
    _air.play()


## 床すれすれを通った脚が巻き上げる土
func scuff(at: Vector3, way: Vector3) -> void:
    _grounds[1 - _turn].emit_kick(at, way)


func fall(at: Vector3, half: Vector2, weight: float) -> void:
    _grounds[_turn].emit_body_fall(at, half, weight)
    _boom.pitch_scale = 0.8
    _boom.play()


func swish(pitch: float) -> void:
    _air.pitch_scale = pitch
    _air.play()


func grind(amount: float) -> void:
    _grind_goal = amount


## 脚の先が床を引っかいた跡。点を続けて渡すと、傷がつながる
func scar(at: Vector3) -> void:
    var p := Vector3(at.x, 0.013, at.z)
    if not _scar_from.is_finite():
        _scar_from = p
        return
    var step := p - _scar_from
    var long := step.length()
    if long < 0.16:
        return
    if _scar_rows.size() >= SCARS:
        _scar_rows.pop_front()
    _scar_rows.append({"at": (_scar_from + p) * 0.5, "way": atan2(step.x, step.z), "long": long * 1.25, "wide": _rng.randf_range(0.10, 0.17), "age": 0.0})
    _scar_from = p
    if _rng.randf() < 0.5:
        _bit(p + Vector3.UP * 0.05, -step / long * _rng.randf_range(0.5, 2.0) + Vector3(_rng.randf_range(-1.0, 1.0), _rng.randf_range(1.0, 2.6), _rng.randf_range(-1.0, 1.0)), 0.05, 0.0, 0.3, SPARK, 10.0)


func scar_end() -> void:
    _scar_from = Vector3.INF


## 脚の先の細い軌跡。速く振っている間だけ呼ぶ
## broad は、平たい側で打つ時の、幅の広い空気の帯
func wake(tip: Vector3, along: Vector3, broad := false) -> void:
    _trail_on = true
    _trail.append([tip, along, 0.0, broad])


## 1振り全体の軌道。振り始めから止まるまで、通った跡が短く残る。broad は平たい側で打つ時の、広く薄い帯
func sweep(tip: Vector3, hip: Vector3, broad: bool) -> void:
    _sweeps.append([tip, tip.lerp(hip, 0.72 if broad else 0.16), 0.0, 0.26 if broad else 0.62])


func _draw_sweep(dt: float) -> void:
    _sweeps = _sweeps.filter(func(p: Array) -> bool:
        p[2] = float(p[2]) + dt
        return float(p[2]) < SWEEP_TIME)
    _sweep.clear_surfaces()
    if _sweeps.size() < 2:
        return
    _sweep.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
    for p: Array in _sweeps:
        var u := 1.0 - float(p[2]) / SWEEP_TIME
        _sweep.surface_set_color(Color(WAKE, float(p[3]) * u))
        _sweep.surface_add_vertex(p[0])
        _sweep.surface_set_color(Color(WAKE, 0.0))
        _sweep.surface_add_vertex((p[0] as Vector3).lerp(p[1], u))
    _sweep.surface_end()


## 走りの速さの筋。at は主翼の先、床から少し浮いた細い帯が後ろに残る
func slip(at: Vector3, power: float) -> void:
    _slips.append([at, 0.0, power])


func _draw_slip(dt: float) -> void:
    _slips = _slips.filter(func(p: Array) -> bool:
        p[1] = float(p[1]) + dt
        return float(p[1]) < SLIP_TIME)
    _slip.clear_surfaces()
    if _slips.size() < 2:
        return
    _slip.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
    for p: Array in _slips:
        var u := 1.0 - float(p[1]) / SLIP_TIME
        _slip.surface_set_color(Color(WAKE, 0.55 * u * float(p[2])))
        _slip.surface_add_vertex((p[0] as Vector3) + Vector3.UP * (0.10 * u))
        _slip.surface_set_color(Color(WAKE, 0.0))
        _slip.surface_add_vertex((p[0] as Vector3) - Vector3.UP * (0.10 + 0.14 * u))
    _slip.surface_end()


## 平たい側が床を打った。at は打った帯の真ん中、way は帯の長い向き
func press(at: Vector3, way: Vector3) -> void:
    if _plank == null:
        _plank = Ground.new()
        _plank.sole = Vector2(0.35, 1.9)
        _plank.reach = Vector2(1.0, 2.6)
        _plank.corner = 1.0
        add_child(_plank)
    _plank.emit_stomp(Transform3D(Basis(Vector3.UP, atan2(way.x, way.z)), Vector3(at.x, 0.0, at.z)))
    _boom.pitch_scale = 0.66
    _boom.play()
    _clang.pitch_scale = 0.5
    _clang.play()


func smoke(at: Vector3, dt: float) -> void:
    _due -= dt
    if _due > 0.0:
        return
    _due = 0.05
    _bit(at + Vector3(_rng.randf_range(-0.5, 0.5), 0.3, _rng.randf_range(-0.5, 0.5)),
        Vector3(_rng.randf_range(-0.4, 0.4), _rng.randf_range(1.2, 2.2), _rng.randf_range(-0.4, 0.4)), 0.20, 0.7, 1.1, SOOT, 0.0)


func sparks(at: Vector3, count: int) -> void:
    for i in count:
        _bit(at, Vector3(_rng.randf_range(-3.0, 3.0), _rng.randf_range(0.5, 4.0), _rng.randf_range(-3.0, 3.0)), 0.06, 0.0, 0.5, SPARK, 9.0)


func start() -> void:
    _hum.play()
    _grind.play()


func quiet() -> void:
    _hum.stop()
    _grind.stop()
    _grind_goal = 0.0


func _bit(at: Vector3, move: Vector3, size: float, grow: float, life: float, tint: Color, pull: float) -> void:
    if _grit.size() < BITS:
        _grit.append({"at": at, "move": move, "size": size, "grow": grow, "life": life, "age": 0.0, "tint": tint, "pull": pull,
            "turn": Basis.from_euler(Vector3(_rng.randf() * TAU, _rng.randf() * TAU, 0.0))})


func advance(dt: float, speed: float) -> void:
    var live: Array[Dictionary] = []
    for g in _grit:
        g.age += dt
        if float(g.age) >= float(g.life):
            continue
        g.move += Vector3.DOWN * float(g.pull) * dt
        g.at += (g.move as Vector3) * dt
        if (g.at as Vector3).y < 0.03:
            g.at.y = 0.03
            g.move = Vector3.ZERO
        live.append(g)
    _grit = live
    _bits.visible_instance_count = _grit.size()
    for i in _grit.size():
        var g := _grit[i]
        var u := float(g.age) / float(g.life)
        _bits.set_instance_transform(i, Transform3D((g.turn as Basis) * Basis.from_scale(Vector3.ONE * (float(g.size) + float(g.grow) * (1.0 - pow(1.0 - u, 2.0)))), g.at))
        var tint: Color = g.tint
        tint.a *= 1.0 - u * u
        _bits.set_instance_color(i, tint)
    _advance_scars(dt)
    _draw_wake(dt)
    _advance_wing(dt)
    _hum.pitch_scale = lerpf(0.9, 1.5, clampf(speed / 14.0, 0.0, 1.0))
    _grind.volume_db = lerpf(_grind.volume_db, -12.0 if _grind_goal > 0.0 else -80.0, 1.0 - exp(-dt * 14.0))


## 先を床に突いたまま立ち、付け根から横へ倒れる
func _advance_wing(dt: float) -> void:
    if _wing.is_empty():
        return
    _wing.age = float(_wing.age) + dt
    var t := float(_wing.age)
    var node: MeshInstance3D = _wing.node
    var from: Transform3D = _wing.from
    var long := 4.05
    var tip: Vector3 = from * Vector3(0.0, long, 0.0)
    var foot := Vector3(tip.x, 0.10, tip.z)
    var up: Vector3 = -from.basis.y
    var side := Vector3.UP.cross(_wing.away as Vector3).normalized()
    var flat_way: Vector3 = ((_wing.away as Vector3) * 0.25 + side).normalized()
    var rest := (flat_way * 0.999 + Vector3.UP * 0.035).normalized()
    var u := clampf((t - 0.10) / 0.95, 0.0, 1.0)
    var now := up.slerp(rest, u * u * u) if up.dot(rest) > -0.99 else rest
    if u >= 1.0:
        now = rest.slerp((rest + Vector3.UP * 0.10).normalized(), maxf(0.0, sin((t - 1.05) * 14.0)) * exp(-(t - 1.05) * 9.0))
        if not _wing.landed:
            _wing.landed = true
            _grounds[1 - _turn].emit_body_fall(foot + flat_way * 2.0, Vector2(1.9, 0.7), 0.3)
            thump(0.3)
    var turn := Quaternion(up, now) if up.dot(now) > -0.9999 else Quaternion.IDENTITY
    var base := Basis(turn) * from.basis
    var drop := lerpf(tip.y, 0.16, clampf(t / 0.28, 0.0, 1.0))
    node.global_transform = Transform3D(base, Vector3(foot.x, drop, foot.z) - base.y * long - Vector3.UP * maxf(0.0, t - 9.0) * 0.5)
    if t > 10.5:
        node.queue_free()
        _wing = {}


func _advance_scars(dt: float) -> void:
    while not _scar_rows.is_empty() and float(_scar_rows[0].age) > SCAR_TIME:
        _scar_rows.pop_front()
    _scars.visible_instance_count = _scar_rows.size()
    for i in _scar_rows.size():
        var s := _scar_rows[i]
        s.age += dt
        _scars.set_instance_transform(i, Transform3D(Basis(Vector3.UP, s.way) * Basis.from_scale(Vector3(s.wide, 1.0, s.long)), s.at))
        # 刻んだ直後は白い縁の色、すぐに暗い溝へ落ち着く
        var fresh := clampf(1.0 - float(s.age) / 0.5, 0.0, 1.0)
        var tint := Color("#1d242b").lerp(Color("#f4ead8"), fresh * fresh)
        tint.a = 0.85 * (1.0 - smoothstep(SCAR_TIME - 1.6, SCAR_TIME, float(s.age)))
        _scars.set_instance_color(i, tint)


func _draw_wake(dt: float) -> void:
    _draw_slip(dt)
    _draw_sweep(dt)
    var keep: Array = []
    for p: Array in _trail:
        p[2] = float(p[2]) + dt
        if float(p[2]) < WAKE_TIME:
            keep.append(p)
    _trail = keep
    _wake.clear_surfaces()
    if _trail.size() < 2:
        return
    _wake.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
    for p: Array in _trail:
        var u := 1.0 - float(p[2]) / WAKE_TIME
        var broad: bool = p.size() > 3 and p[3]
        # 縁で斬る時は、先だけの細く明るい筋。平たい側で打つ時は、広くて薄い帯
        _wake.surface_set_color(Color(WAKE, (0.22 if broad else 0.85) * u))
        _wake.surface_add_vertex(p[0])
        _wake.surface_set_color(Color(WAKE, 0.16 * u if broad else 0.0))
        _wake.surface_add_vertex((p[0] as Vector3) - (p[1] as Vector3) * (2.9 if broad else WAKE_WIDE + 0.55 * u))
    _wake.surface_end()


# --- 音 -----------------------------------------------------------------

func _voice(key: String, stream: AudioStreamWAV, volume: float) -> AudioStreamPlayer:
    var voice := AudioStreamPlayer.new()
    voice.name = key
    voice.stream = stream
    voice.volume_db = volume
    add_child(voice)
    return voice


func _wave(frames: PackedFloat32Array, looped: bool) -> AudioStreamWAV:
    var bytes := PackedByteArray()
    bytes.resize(frames.size() * 2)
    for i in frames.size():
        bytes.encode_s16(i * 2, roundi(clampf(frames[i], -0.96, 0.96) * 32767.0))
    var wave := AudioStreamWAV.new()
    wave.mix_rate = RATE
    wave.format = AudioStreamWAV.FORMAT_16_BITS
    wave.data = bytes
    if looped:
        wave.loop_mode = AudioStreamWAV.LOOP_FORWARD
        wave.loop_end = frames.size()
    return wave


func _frames(seconds: float) -> PackedFloat32Array:
    var frames := PackedFloat32Array()
    frames.resize(roundi(RATE * seconds))
    return frames


func _make_boom() -> AudioStreamWAV:
    var frames := _frames(0.8)
    var noise := RandomNumberGenerator.new()
    noise.seed = 177
    var soft := 0.0
    for i in frames.size():
        var t := float(i) / RATE
        soft = lerpf(soft, noise.randf_range(-1.0, 1.0), 0.30)
        frames[i] = sin(TAU * (64.0 * t - 16.0 * t * t)) * exp(-t * 7.0) * 0.68 + soft * exp(-t * 13.0) * 0.85
    return _wave(frames, false)


## 長い槍が床を貫いた、硬い響き
func _make_clang() -> AudioStreamWAV:
    var frames := _frames(0.9)
    for i in frames.size():
        var t := float(i) / RATE
        var s := 0.0
        for p: Array in [[412.0, 0.34, 6.0], [1093.0, 0.26, 9.0], [1741.0, 0.18, 13.0], [2877.0, 0.10, 22.0]]:
            s += sin(TAU * float(p[0]) * t) * float(p[1]) * exp(-t * float(p[2]))
        frames[i] = s * minf(1.0, t * 900.0)
    return _wave(frames, false)


func _make_hum() -> AudioStreamWAV:
    var frames := _frames(1.0)
    for i in frames.size():
        var t := float(i) / RATE
        frames[i] = (sin(TAU * 88.0 * t) * 0.5 + sin(TAU * 176.0 * t) * 0.25 + sin(TAU * 264.0 * t) * 0.14) * (0.85 + 0.15 * sin(TAU * 6.0 * t))
    return _wave(frames, true)


## 脚の先が床を削る音。1秒で繰り返す
func _make_grind() -> AudioStreamWAV:
    var frames := _frames(1.0)
    var noise := RandomNumberGenerator.new()
    noise.seed = 52
    var a := 0.0
    var b := 0.0
    for i in frames.size():
        var t := float(i) / RATE
        var n := noise.randf_range(-1.0, 1.0)
        a = lerpf(a, n, 0.55)
        b = lerpf(b, n, 0.12)
        frames[i] = (a - b) * (0.55 + 0.45 * absf(sin(TAU * 17.0 * t))) * 0.8 + sin(TAU * 620.0 * t) * 0.06
    return _wave(frames, true)


func _make_swish() -> AudioStreamWAV:
    var frames := _frames(0.5)
    var noise := RandomNumberGenerator.new()
    noise.seed = 31
    var soft := 0.0
    for i in frames.size():
        var u := float(i) / frames.size()
        soft = lerpf(soft, noise.randf_range(-1.0, 1.0), 0.10 + 0.28 * sin(PI * u))
        frames[i] = soft * pow(sin(PI * u), 2.0) * 1.3
    return _wave(frames, false)
