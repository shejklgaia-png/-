extends Node3D
## 銃口の火、弾の筋、床に散る破片と煙、それに銃声と回転音。見た目と音だけで、当たりは持たない。
## 強い着地は bittaran_ground_fx.gd の白い衝撃と割れる床(RULES_EFFECTS_ja.md)。
## 粒はすべて使い回しの箱。音は起動時に一度だけ計算して作る(音声素材は使わない)。
const Actor = preload("res://gheli_gate/gheli_actor.gd")
const ORDER = preload("res://scripts/render_order_policy.gd")
const RATE := 22050
const ROUNDS := 24.0        # 1門あたり毎秒
const SPEED := 58.0
const LENGTH := 2.1
const TRACERS := 64
const BITS := 150
const HOT := Color(1.0, 0.86, 0.48, 1.0)
const EMBER := Color(1.0, 0.48, 0.16, 1.0)
const DUST := Color(0.66, 0.70, 0.74, 0.75)
## 壊れた砲から逸れて飛ぶ、当たらない弾。白っぽい灰色で短く、遅く、曲がりながら散る
const DUD := Color(0.80, 0.85, 0.90, 0.95)
const DUD_SPEED := 20.0
const SOOT := Color(0.13, 0.15, 0.19, 0.80)
var _tracers: MultiMesh
var _bits: MultiMesh
var _flash := {}
var _due := {"L": 0.0, "R": 0.5 / ROUNDS}
var _count := 0
var _rounds: Array[Dictionary] = []
var _grit: Array[Dictionary] = []
var _firing := false
var _soot := 0.0
var _gun: AudioStreamPlayer
var _whine: AudioStreamPlayer
var _rotor: AudioStreamPlayer
var _boom: AudioStreamPlayer
var _air: AudioStreamPlayer
var _rng := RandomNumberGenerator.new()
const Ground = preload("res://scripts/bittaran_ground_fx.gd")
var _ground: Node3D


func stomp(at: Transform3D) -> void:
    _boom.pitch_scale = 0.9
    _boom.play()
    _ground.emit_stomp(at)


## 羽根の後ろに沿う4本の短い白い筋。正面向きの板や攻撃範囲の輪にはしない。
var _wake: MeshInstance3D
var _trail_paint: StandardMaterial3D
var _last_scrape := Vector3.INF
var _scrape_time := 0.0
const SWEEP := {"kind": "sweep", "hit_window": true}


func _build_wake() -> void:
    var tool := SurfaceTool.new()
    tool.begin(Mesh.PRIMITIVE_TRIANGLES)
    for blade in 4:
        var start := PI * 0.26 + blade * PI * 0.5
        for band in 2:
            for i in 13:
                var u := i / 12.0
                var angle := start + u * (1.11 if band == 0 else 0.68)
                var radial := Vector3(cos(angle), 0.0, sin(angle))
                var width := (0.090 if band == 0 else 0.022) * (1.0 - u)
                var radius := 0.998 if band == 0 else 0.85
                for side in 2:
                    var alpha := (1.0 - u) * (0.92 if side == 0 else 0.12)
                    tool.set_color(Color(0.83, 0.94, 1.0, alpha))
                    tool.add_vertex(radial * (radius - width * side))
            var base := (blade * 2 + band) * 26
            for i in 12:
                for index in [0, 1, 2, 2, 1, 3]:
                    tool.add_index(base + i * 2 + index)
    _wake = MeshInstance3D.new()
    _wake.name = "BladeWake"
    _wake.mesh = tool.commit()
    _trail_paint = _ink(false)
    _trail_paint.render_priority = ORDER.SLASH_SURFACE
    _wake.material_override = _trail_paint
    _wake.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    _wake.hide()
    add_child(_wake)


func rotor_cut(dt: float, main: MeshInstance3D, tail: MeshInstance3D, speed: float,
        cutting: bool, sweeping: bool, edge: Vector3) -> void:
    _wake.visible = cutting or sweeping
    if _wake.visible:
        var pose := tail.global_transform if sweeping else main.global_transform
        # 尾翼はX軸、主翼はY軸。縁の高さもGLBの羽根に合わせる。
        if sweeping:
            pose = pose.translated_local(Vector3.RIGHT * 0.03) * Transform3D(Basis(Vector3.BACK, -PI * 0.5), Vector3.ZERO)
        else:
            pose = pose.translated_local(Vector3.UP * Actor.TIP_Y)
        _wake.global_transform = pose.scaled_local(Vector3.ONE * (Actor.TAIL_RADIUS if sweeping else Actor.TIP_RADIUS))
        _trail_paint.albedo_color = Color(1, 1, 1, smoothstep(0.8, 1.70, speed))
    if not cutting or edge.y > 0.02:
        if _last_scrape.is_finite():
            _ground.advance_attack({}, _last_scrape, _last_scrape, dt)
            _last_scrape = Vector3.INF
            _scrape_time = 0.0
        return
    var at := Vector3(edge.x, 0.031, edge.z)
    var axis := main.global_basis.y.normalized()
    var tangent := axis.cross(Vector3.DOWN).normalized()
    _ground.advance_attack(SWEEP, at, at, dt, true)
    var first := not _last_scrape.is_finite()
    var path := Vector3.ZERO if first else at - _last_scrape
    _scrape_time -= dt
    if not first and path.length() < 0.18 and _scrape_time > 0.0:
        return
    # 進んだ長さだけ床に溝を残す。静止中も刃が床をかく方向に破片が飛ぶ。
    if first or path.length() > 0.04:
        var line := tangent * 0.28 if first else path
        _sliver(at - path * 0.5, line, Vector3.ZERO, 0.12, 1.15, Color("372f2c"), 0.0)
    for i in 3:
        var launch := tangent * (3.5 + i * 1.9) + Vector3.UP * (1.6 + i * 0.63)
        _sliver(at, launch * 0.052, launch, 0.036, 0.19 + i * 0.042, Color("fff3cf"), 17.0)
    _last_scrape = at
    _scrape_time = 0.055


## 銃火の粒と同じ描画枠。発射や逸れに使う乱数には触れない。
func _sliver(at: Vector3, line: Vector3, velocity: Vector3, width: float, life: float, color: Color, pull: float) -> void:
    if _grit.size() >= BITS:
        return
    var basis := Basis.looking_at(line) * Basis.from_scale(Vector3(width, 0.015, line.length() + 0.04))
    _grit.append({"at": at, "move": velocity, "size": 1.0, "grow": 0.0, "life": life, "age": 0.0,
        "tint": color, "pull": pull, "turn": basis})


## 速さの付いた刃や尾の風切り
func swish(pitch: float) -> void:
    _air.pitch_scale = pitch
    _air.play()


func seed_with(n: int) -> void:
    _rng.seed = n


func _ready() -> void:
    _ground = Ground.new()
    _ground.sole = Vector2(1.5, 1.5)
    _ground.reach = Vector2(2.3, 2.3)
    _ground.corner = 2.1
    add_child(_ground)
    _air = _voice("Swish", _make_swish(), -6.0)
    physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
    var streak := BoxMesh.new()
    streak.size = Vector3(0.07, 0.07, 1.0)
    _tracers = _pool("Tracers", streak, TRACERS, false)
    var chip := BoxMesh.new()
    chip.size = Vector3.ONE
    _build_wake()
    _bits = _pool("Bits", chip, BITS, true)
    for side: String in ["L", "R"]:
        var star := MeshInstance3D.new()
        star.name = "MuzzleFlash" + side
        star.mesh = _star()
        star.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        star.hide()
        add_child(star)
        _flash[side] = star
    _gun = _voice("GunLoop", _make_gun(), -9.0)
    _whine = _voice("BarrelWhine", _make_whine(), -24.0)
    _rotor = _voice("RotorLoop", _make_rotor(), -21.0)
    _boom = _voice("CrashThud", _make_boom(), -3.0)


func _ink(faded: bool) -> StandardMaterial3D:
    var m := StandardMaterial3D.new()
    m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    m.vertex_color_use_as_albedo = true
    m.vertex_color_is_srgb = true
    m.cull_mode = BaseMaterial3D.CULL_DISABLED if not faded else BaseMaterial3D.CULL_BACK
    m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    m.render_priority = ORDER.HIT_SPARKS if faded else ORDER.DEPTH_TESTED_EMISSIVE
    return m


func _pool(key: String, mesh: Mesh, size: int, faded: bool) -> MultiMesh:
    var pool := MultiMesh.new()
    pool.transform_format = MultiMesh.TRANSFORM_3D
    pool.use_colors = true
    pool.mesh = mesh
    pool.instance_count = size
    pool.visible_instance_count = 0
    var node := MultiMeshInstance3D.new()
    node.name = key
    node.multimesh = pool
    node.material_override = _ink(faded)
    node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    # 粒は場面のどこへでも散る。まとめて消えないよう、囲みは広く取る。
    node.custom_aabb = AABB(Vector3(-200, -2, -200), Vector3(400, 40, 400))
    add_child(node)
    return pool


## 銃口から前へ伸びる、角ばった火。+Zが撃つ向き。
func _star() -> ArrayMesh:
    var tool := SurfaceTool.new()
    tool.begin(Mesh.PRIMITIVE_TRIANGLES)
    for i in 6:
        var side := Vector3.RIGHT.rotated(Vector3.BACK, TAU * i / 6.0)
        var next := Vector3.RIGHT.rotated(Vector3.BACK, TAU * (i + 1) / 6.0)
        var spike := (side + next).normalized() * (0.40 if i % 2 == 0 else 0.27) + Vector3.BACK * 0.22
        for v: Array in [[side * 0.13, HOT], [spike, EMBER], [next * 0.13, HOT],
                [side * 0.13, HOT], [next * 0.13, HOT], [Vector3.BACK * 0.95, EMBER]]:
            tool.set_color(v[1])
            tool.add_vertex(v[0])
    tool.set_material(_ink(false))
    return tool.commit()


# --- 撃つ ---------------------------------------------------------------

func shoot(side: String, at: Transform3D, dt: float, reach: float, wall: float, stray := 0.0) -> void:
    if not _firing:
        _firing = true
        _gun.play()
    var axis := at.basis.z.normalized()
    var star: MeshInstance3D = _flash[side]
    star.visible = _rng.randf() < 0.72
    star.global_transform = Transform3D(at.basis.orthonormalized() * Basis(Vector3.BACK, _rng.randf() * TAU)
        * Basis.from_scale(Vector3.ONE * _rng.randf_range(0.75, 1.25)), at.origin)
    _due[side] -= dt
    while float(_due[side]) <= 0.0:
        _due[side] += 1.0 / ROUNDS
        _count += 1
        var way := axis
        if stray > 0.0 and _rng.randf() < stray:
            _dud(at)
            continue
        if _count % 3 == 0:
            # 散った弾。床で跳ねて、今どこを撃っているかを見せる。
            var flat := Vector3(axis.x, 0.0, axis.z).normalized().rotated(Vector3.UP, _rng.randf_range(-0.03, 0.03))
            var spot := Vector3(at.origin.x, 0.0, at.origin.z) + flat * _rng.randf_range(2.2, reach - 2.0)
            way = (spot - at.origin).normalized()
        else:
            way = way.rotated(Vector3.UP, _rng.randfn(0.0, 0.009))
            way.y += _rng.randfn(0.0, 0.007)
            way = way.normalized()
        var stop := minf(reach, maxf(0.4, wall))
        if way.y < -0.001:
            stop = minf(stop, at.origin.y / -way.y)
        if _rounds.size() < TRACERS:
            _rounds.append({"from": at.origin, "way": way, "run": _rng.randf() * SPEED * dt, "stop": stop})


func _dud(at: Transform3D) -> void:
    if _rounds.size() >= TRACERS:
        return
    var side := at.basis.x.normalized() * (1.0 if _rng.randf() < 0.5 else -1.0)
    var way := (at.basis.z.normalized() + side * _rng.randf_range(0.35, 1.1) + Vector3.UP * _rng.randf_range(-0.15, 0.9)).normalized()
    _rounds.append({"from": at.origin, "way": way, "run": 0.0, "stop": _rng.randf_range(6.0, 10.0), "dud": true, "curl": Vector3(_rng.randf_range(-3.0, 3.0), _rng.randf_range(-4.0, 4.0), 0.0)})


## 砲が壊れた瞬間。火花と破片が散り、黒い煙が上がる
func burst(at: Vector3) -> void:
    _boom.pitch_scale = 1.6
    _boom.play()
    for i in 18:
        var way := Vector3(_rng.randf_range(-1.0, 1.0), _rng.randf_range(-0.1, 1.0), _rng.randf_range(-1.0, 1.0)).normalized()
        _bit(at, way * _rng.randf_range(3.0, 7.5), _rng.randf_range(0.07, 0.17), 0.0, _rng.randf_range(0.4, 0.8), HOT if i % 3 == 0 else (EMBER if i % 3 == 1 else SOOT), 11.0)
    for i in 3:
        _bit(at + Vector3(_rng.randf_range(-0.3, 0.3), 0.0, _rng.randf_range(-0.3, 0.3)), Vector3(_rng.randf_range(-0.8, 0.8), _rng.randf_range(0.8, 2.0), _rng.randf_range(-0.8, 0.8)), 0.22, 0.6, 0.9, SOOT, 0.0)


## 壊れた砲から細く上がる煙。砲が隠れない薄さにする
func leak(at: Vector3, dt: float) -> void:
    if _rng.randf() < dt * 3.0:
        _bit(at + Vector3.UP * 0.3, Vector3(_rng.randf_range(-0.12, 0.12), _rng.randf_range(0.8, 1.2), _rng.randf_range(-0.12, 0.12)), 0.05, 0.16, 0.9, Color(0.30, 0.31, 0.34, 0.55), 0.0)


func cease() -> void:
    if not _firing:
        return
    _firing = false
    _gun.stop()
    for side: String in _flash:
        (_flash[side] as MeshInstance3D).hide()


func quiet() -> void:
    cease()
    _whine.stop()
    _rotor.stop()


func start_rotor() -> void:
    _rotor.play()
    _whine.play()


# --- 破片と煙 -----------------------------------------------------------

func _bit(at: Vector3, move: Vector3, size: float, grow: float, life: float, tint: Color, pull: float) -> void:
    if _grit.size() < BITS:
        _grit.append({"at": at, "move": move, "size": size, "grow": grow, "life": life, "age": 0.0, "tint": tint, "pull": pull,
            "turn": Basis.from_euler(Vector3(_rng.randf() * TAU, _rng.randf() * TAU, 0.0))})


func _splash(at: Vector3) -> void:
    _bit(at, Vector3(_rng.randf_range(-0.5, 0.5), 1.3, _rng.randf_range(-0.5, 0.5)), 0.10, 0.42, 0.30, DUST, 0.0)
    for i in 2:
        _bit(at, Vector3(_rng.randf_range(-1.8, 1.8), _rng.randf_range(2.0, 4.0), _rng.randf_range(-1.8, 1.8)), 0.075, 0.0, 0.32, HOT, 12.0)


func _spark(at: Vector3, way: Vector3) -> void:
    for i in 2:
        _bit(at, -way * _rng.randf_range(1.0, 3.0) + Vector3(_rng.randf_range(-2.0, 2.0), _rng.randf_range(0.5, 3.0), _rng.randf_range(-2.0, 2.0)), 0.065, 0.0, 0.22, HOT, 9.0)


func crash(at: Vector3) -> void:
    _boom.play()
    for i in 42:
        var way := Vector3.BACK.rotated(Vector3.UP, TAU * i / 42.0 + _rng.randf_range(-0.1, 0.1))
        _bit(at + way * _rng.randf_range(1.2, 2.2) + Vector3.UP * 0.12, way * _rng.randf_range(2.0, 4.6) + Vector3.UP * _rng.randf_range(0.3, 1.5),
            _rng.randf_range(0.20, 0.34), 0.9, _rng.randf_range(0.55, 0.95), DUST, 0.0)
        if i % 3 == 0:
            _bit(at + way * 1.4 + Vector3.UP * 0.3, way * 3.0 + Vector3.UP * _rng.randf_range(3.0, 6.0), 0.10, 0.0, 0.7, EMBER, 12.0)


## 遅れて床に落ちた砲。重い音と、低く広がる土煙だけ。
func thump(at: Vector3) -> void:
    _boom.pitch_scale = 1.35
    _boom.play()
    for i in 12:
        var way := Vector3.BACK.rotated(Vector3.UP, TAU * i / 12.0 + _rng.randf_range(-0.2, 0.2))
        _bit(at + way * 0.3 + Vector3.UP * 0.08, way * _rng.randf_range(0.8, 1.9) + Vector3.UP * 0.4, 0.16, 0.45, 0.6, DUST, 0.0)


## 撃ち終えた銃口の煙
func haze(points: Array[Vector3], dt: float) -> void:
    _soot -= dt
    if _soot > 0.0:
        return
    _soot = 0.07
    for at in points:
        _bit(at, Vector3(_rng.randf_range(-0.15, 0.15), _rng.randf_range(0.7, 1.2), _rng.randf_range(-0.15, 0.15)), 0.07, 0.24, 0.8, DUST, 0.0)


func smoke(at: Vector3, dt: float) -> void:
    _soot -= dt
    if _soot > 0.0:
        return
    _soot = 0.045
    _bit(at + Vector3(_rng.randf_range(-0.5, 0.5), 0.7, _rng.randf_range(-0.5, 0.5)),
        Vector3(_rng.randf_range(-0.4, 0.4), _rng.randf_range(1.4, 2.4), _rng.randf_range(-0.4, 0.4)), 0.24, 0.75, 1.1, SOOT, 0.0)


func advance(dt: float, barrel: float, rotor: float) -> void:
    var keep: Array[Dictionary] = []
    for r in _rounds:
        if r.has("dud"):
            r.run += DUD_SPEED * dt
            r.from += (r.way as Vector3) * DUD_SPEED * dt
            r.way = (r.way as Vector3).rotated(Vector3.UP, r.curl.y * dt).rotated(Vector3.RIGHT, r.curl.x * dt).normalized()
            if float(r.run) < float(r.stop) and (r.from as Vector3).y > 0.05:
                keep.append(r)
            continue
        r.run += SPEED * dt
        if float(r.run) - LENGTH < float(r.stop):
            keep.append(r)
        if float(r.run) >= float(r.stop) and not r.has("done"):
            r["done"] = true
            var end: Vector3 = (r.from as Vector3) + (r.way as Vector3) * float(r.stop)
            if end.y < 0.05:
                _splash(end)
            elif float(r.stop) < 13.0:
                _spark(end, r.way)
    _rounds = keep
    _tracers.visible_instance_count = _rounds.size()
    for i in _rounds.size():
        var r := _rounds[i]
        if r.has("dud"):
            # 曲がりながら飛ぶ、短い弾。先へ行くほど細くなる
            var fade := 1.0 - float(r.run) / float(r.stop)
            _tracers.set_instance_transform(i, Transform3D(Basis.looking_at(-(r.way as Vector3), Vector3.RIGHT if absf(r.way.y) > 0.95 else Vector3.UP)
                * Basis.from_scale(Vector3(1.3 * fade + 0.3, 1.3 * fade + 0.3, 1.0)), r.from))
            _tracers.set_instance_color(i, DUD)
            continue
        var head := minf(float(r.run), float(r.stop))
        var tail := maxf(0.0, float(r.run) - LENGTH)
        var way: Vector3 = r.way
        _tracers.set_instance_transform(i, Transform3D(Basis.looking_at(-way) * Basis.from_scale(Vector3(1, 1, maxf(0.02, head - tail))),
            (r.from as Vector3) + way * ((head + tail) * 0.5)))
        _tracers.set_instance_color(i, HOT if i % 2 == 0 else EMBER)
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
        var s := float(g.size) + float(g.grow) * (1.0 - pow(1.0 - u, 2.0))
        _bits.set_instance_transform(i, Transform3D((g.turn as Basis) * Basis.from_scale(Vector3.ONE * s), g.at))
        var tint: Color = g.tint
        tint.a *= 1.0 - u * u
        _bits.set_instance_color(i, tint)
    _whine.volume_db = linear_to_db(maxf(0.0001, barrel)) - 17.0
    _whine.pitch_scale = lerpf(0.35, 1.25, barrel)
    _rotor.volume_db = linear_to_db(maxf(0.0001, rotor)) - 19.0
    _rotor.pitch_scale = lerpf(0.4, 1.0, rotor)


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


## 2門が交互に撃つ、毎秒40発の連射。0.5秒で繰り返す。
func _make_gun() -> AudioStreamWAV:
    var frames := PackedFloat32Array()
    frames.resize(RATE / 2)
    var noise := RandomNumberGenerator.new()
    noise.seed = 4127
    var low := 0.0
    for shot in 20:
        var from := roundi(frames.size() * shot / 20.0)
        var weight := noise.randf_range(0.80, 1.0)
        for i in 1900:
            var t := float(i) / RATE
            low = lerpf(low, noise.randf_range(-1.0, 1.0), 0.42)
            var crack := low * exp(-t * 105.0) * 0.85
            var thump := sin(TAU * (128.0 * t - 330.0 * t * t)) * exp(-t * 52.0) * 0.55
            var ring := sin(TAU * 1710.0 * t) * exp(-t * 130.0) * 0.08
            frames[(from + i) % frames.size()] += (crack + thump + ring) * weight * 0.70
    return _wave(frames, true)


func _make_whine() -> AudioStreamWAV:
    var frames := PackedFloat32Array()
    frames.resize(RATE / 5)
    for i in frames.size():
        var t := float(i) / RATE
        frames[i] = (sin(TAU * 310.0 * t) * 0.42 + sin(TAU * 620.0 * t) * 0.24 + sin(TAU * 1240.0 * t) * 0.10) * (0.82 + 0.18 * sin(TAU * 40.0 * t))
    return _wave(frames, true)


## 4枚羽根が毎秒4回転 = 毎秒16回の羽音
func _make_rotor() -> AudioStreamWAV:
    var frames := PackedFloat32Array()
    frames.resize(RATE)
    var noise := RandomNumberGenerator.new()
    noise.seed = 911
    var soft := 0.0
    for i in frames.size():
        var t := float(i) / RATE
        soft = lerpf(soft, noise.randf_range(-1.0, 1.0), 0.09)
        var beat := fmod(t * 16.0, 1.0)
        frames[i] = (soft * 1.9 + sin(TAU * 64.0 * t) * 0.35) * (0.22 + 0.78 * exp(-beat * 4.2)) * minf(1.0, beat * 14.0)
    return _wave(frames, true)


func _make_boom() -> AudioStreamWAV:
    var frames := PackedFloat32Array()
    frames.resize(roundi(RATE * 0.9))
    var noise := RandomNumberGenerator.new()
    noise.seed = 77
    var soft := 0.0
    for i in frames.size():
        var t := float(i) / RATE
        soft = lerpf(soft, noise.randf_range(-1.0, 1.0), 0.22)
        frames[i] = sin(TAU * (52.0 * t - 9.0 * t * t)) * exp(-t * 6.0) * 0.72 + soft * exp(-t * 9.0) * 0.75
    return _wave(frames, false)


func _make_swish() -> AudioStreamWAV:
    var frames := PackedFloat32Array()
    frames.resize(roundi(RATE * 0.5))
    var noise := RandomNumberGenerator.new()
    noise.seed = 31
    var soft := 0.0
    for i in frames.size():
        var t := float(i) / RATE
        var u := t / 0.5
        soft = lerpf(soft, noise.randf_range(-1.0, 1.0), 0.10 + 0.25 * sin(PI * u))
        frames[i] = soft * pow(sin(PI * u), 2.0) * 1.3 * (0.7 + 0.3 * sin(TAU * 30.0 * t))
    return _wave(frames, false)
