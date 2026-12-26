extends Node3D
## 銃と砲の、火・弾・煙・着弾と音。床に範囲は描かない。当たるのは、見えている弾そのものと、砲弾がはじけたすぐ周りだけ。
##  stream 回転砲の連射。砲身の向きへ細い弾の筋が続く(当たりは戦闘の進行側が同じ向きの線で調べる)
##  slug   まっすぐ速い徹甲弾 / shell 着弾ではじける砲弾 / missile 立ち上がってから相手へ向かうミサイル
## 粒はすべて使い回し。音は起動時に、その機体が使う分だけ計算して作る(音声素材は使わない)。
const Impact = preload("res://boss_motion/impact.gd")
const SERA_RADIUS := 0.29
const RATE := 22050
const STARS := 6
const ROUNDS := 56
const BOLTS := 8
const PUFFS := 72
const SPARKS := 60
const TRACER_SPEED := 62.0
const TRACER_LONG := 1.7
const STAR_TIME := 0.085
const HOT := Color(1.0, 0.90, 0.62)
const EMBER := Color(1.0, 0.52, 0.20)
const SMOKE := Color(0.62, 0.63, 0.66)
const SOOT := Color(0.30, 0.30, 0.33)
const STEEL := Color(0.30, 0.31, 0.34)

var _impact: Impact
var _stars: Array[MeshInstance3D] = []
var _star_left := PackedFloat32Array()
var _star_size := PackedFloat32Array()
var _next_star := 0
var _tracers: MultiMeshInstance3D
var _slugs: MultiMeshInstance3D
var _shells: MultiMeshInstance3D
var _missiles: MultiMeshInstance3D
var _flames: MultiMeshInstance3D
var _puffs: MultiMeshInstance3D
var _sparks: MultiMeshInstance3D
var _rounds: Array[Dictionary] = []
var _bolts: Array[Dictionary] = []
var _smoke: Array[Array] = []
var _glints: Array[Array] = []
var _due := {}
var _count := 0
var _streaming := false
var _voices := {}
var _rng := RandomNumberGenerator.new()


## arms は、この機体が使う弾の種類("stream" "slug" "shell" "missile")
func setup(impact: Impact, arms: Array) -> void:
    name = "WalkerFire"
    top_level = true
    _impact = impact
    _star_left.resize(STARS)
    _star_size.resize(STARS)
    for i in STARS:
        var star := MeshInstance3D.new()
        star.mesh = _star()
        star.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        star.hide()
        add_child(star)
        _stars.append(star)
    var streak := BoxMesh.new()
    streak.size = Vector3(0.055, 0.055, 1.0)
    _tracers = _pool("Tracers", streak, ROUNDS, false)
    var slug := BoxMesh.new()
    slug.size = Vector3(0.10, 0.10, 1.0)
    _slugs = _pool("Slugs", slug, BOLTS, false)
    _shells = _pool("Shells", _lathe([[0.0, 0.34], [0.10, 0.10], [0.13, -0.05], [0.13, -0.30], [0.09, -0.34], [0.0, -0.34]], false), BOLTS, true)
    _missiles = _pool("Missiles", _lathe([[0.0, 0.46], [0.07, 0.28], [0.09, 0.16], [0.09, -0.40], [0.06, -0.46], [0.0, -0.46]], true), BOLTS, true)
    _flames = _pool("Flames", _lathe([[0.05, 0.0], [0.08, -0.14], [0.0, -0.75]], false), BOLTS, false)
    var puff := SphereMesh.new()
    puff.radius = 1.0
    puff.height = 1.6
    puff.radial_segments = 7
    puff.rings = 3
    _puffs = _pool("Smoke", puff, PUFFS, false)
    var chip := PrismMesh.new()
    chip.size = Vector3(1.0, 0.5, 1.8)
    _sparks = _pool("Sparks", chip, SPARKS, false)
    for one: String in arms:
        match one:
            "stream":
                _voice("gun", _make_gun(), -9.0)
            "slug":
                _voice("rail", _make_shot(1.0, 210.0, 34.0, 0.55), -6.0)
            "shell":
                _voice("cannon", _make_shot(1.4, 92.0, 11.0, 0.40), -4.0)
            "missile":
                _voice("launch", _make_launch(), -9.0)
    if "shell" in arms or "missile" in arms:
        _voice("blast", _make_shot(1.6, 64.0, 7.5, 0.22), -6.0)


# --- 形と材質 -------------------------------------------------------------

func _ink(solid: bool) -> StandardMaterial3D:
    var m := StandardMaterial3D.new()
    m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    m.vertex_color_use_as_albedo = true
    m.vertex_color_is_srgb = true
    if not solid:
        m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
        m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
    return m


func _pool(key: String, mesh: Mesh, size: int, solid: bool) -> MultiMeshInstance3D:
    mesh.surface_set_material(0, _ink(solid))
    var many := MultiMesh.new()
    many.transform_format = MultiMesh.TRANSFORM_3D
    many.use_colors = true
    many.mesh = mesh
    many.instance_count = size
    many.visible_instance_count = 0
    var node := MultiMeshInstance3D.new()
    node.name = key
    node.multimesh = many
    node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    # 弾は場面のどこへでも飛ぶ。まとめて消えないよう、囲みは広く取る。
    node.custom_aabb = AABB(Vector3(-200.0, -5.0, -200.0), Vector3(400.0, 60.0, 400.0))
    add_child(node)
    return node


## [半径, 前後] の列を +Z の軸のまわりに回した形。fins は後ろに4枚の羽を付ける。
func _lathe(rows: Array, fins: bool) -> ArrayMesh:
    var tool := SurfaceTool.new()
    tool.begin(Mesh.PRIMITIVE_TRIANGLES)
    const SIDES := 8
    for i in range(1, rows.size()):
        for k in SIDES:
            var ring: Array[Vector3] = []
            for spot: Array in [[rows[i - 1], k], [rows[i - 1], k + 1], [rows[i], k + 1], [rows[i], k]]:
                var turn := TAU * int(spot[1]) / SIDES
                ring.append(Vector3(cos(turn) * spot[0][0], sin(turn) * spot[0][0], spot[0][1]))
            # 陰の代わりに、上を明るく下を暗くする
            var shade := lerpf(0.55, 1.0, 0.5 + 0.5 * sin(TAU * (k + 0.5) / SIDES))
            tool.set_color(Color(shade, shade, shade))
            for v: Vector3 in [ring[0], ring[2], ring[1], ring[0], ring[3], ring[2]]:
                tool.add_vertex(v)
    if fins:
        for k in 4:
            var out := Vector3.RIGHT.rotated(Vector3.BACK, TAU * k / 4.0 + TAU / 8.0)
            var side := out.cross(Vector3.BACK) * 0.008
            tool.set_color(Color(0.7, 0.7, 0.7))
            for way: float in [-1.0, 1.0]:
                var a := out * 0.08 + Vector3.BACK * -0.22 + side * way
                var b := out * 0.20 + Vector3.BACK * -0.42 + side * way
                var c := out * 0.08 + Vector3.BACK * -0.44 + side * way
                for v: Vector3 in ([a, b, c] if way > 0.0 else [a, c, b]):
                    tool.add_vertex(v)
    return tool.commit()


## 砲口から前へ伸びる、角ばった短い火。+Z が撃つ向き。
func _star() -> ArrayMesh:
    var tool := SurfaceTool.new()
    tool.begin(Mesh.PRIMITIVE_TRIANGLES)
    for i in 6:
        var side := Vector3.RIGHT.rotated(Vector3.BACK, TAU * i / 6.0)
        var next := Vector3.RIGHT.rotated(Vector3.BACK, TAU * (i + 1) / 6.0)
        var spike := (side + next).normalized() * (0.42 if i % 2 == 0 else 0.28) + Vector3.BACK * 0.24
        for v: Array in [[side * 0.13, HOT], [spike, EMBER], [next * 0.13, HOT], [side * 0.13, HOT], [next * 0.13, HOT], [Vector3.BACK * 1.05, EMBER]]:
            tool.set_color(v[1])
            tool.add_vertex(v[0])
    var ink := _ink(false)
    ink.cull_mode = BaseMaterial3D.CULL_DISABLED
    tool.set_material(ink)
    return tool.commit()


# --- 撃つ ----------------------------------------------------------------

static func _facing(way: Vector3) -> Basis:
    return Basis.looking_at(-way, Vector3.UP if absf(way.y) < 0.95 else Vector3.RIGHT)


func flash(at: Vector3, way: Vector3, size: float) -> void:
    var star := _stars[_next_star]
    _star_left[_next_star] = STAR_TIME
    _star_size[_next_star] = size
    star.global_transform = Transform3D(_facing(way) * Basis(Vector3.BACK, _rng.randf() * TAU) * Basis.from_scale(Vector3.ONE * size), at)
    star.show()
    _next_star = (_next_star + 1) % STARS


## 1本の砲身から rate 発/秒で撃つ。stop はその弾が止まる距離。
func stream(key: String, at: Vector3, way: Vector3, rate: float, stop: float, dt: float) -> void:
    if not _streaming:
        _streaming = true
        _due.clear()
        _voices["gun"].play()
    if not _due.has(key):
        _due[key] = 0.31 * _due.size() / rate
    _due[key] -= dt
    while float(_due[key]) <= 0.0:
        _due[key] += 1.0 / rate
        _count += 1
        if _count % 2 == 0:
            flash(at, way, _rng.randf_range(0.42, 0.62))
        var out := way.rotated(Vector3.UP, _rng.randfn(0.0, 0.008))
        out.y += _rng.randfn(0.0, 0.007)
        out = out.normalized()
        var run := stop
        if out.y < -0.001:
            run = minf(run, at.y / -out.y)
        if _rounds.size() < ROUNDS:
            _rounds.append({"from": at, "way": out, "run": _rng.randf() * TRACER_SPEED * dt, "stop": run, "done": false})


func cease() -> void:
    if _streaming:
        _streaming = false
        _voices["gun"].stop()


## shot は damage / speed / blast(はじける広さ、0なら直撃だけ) / volley(同じ番号の弾は1回だけ当たる)
func slug(at: Vector3, way: Vector3, shot: Dictionary) -> void:
    flash(at, way, 1.15)
    _haze(at, way, 4, 0.16, SMOKE)
    _bolts.append(shot.merged({"kind": "slug", "at": at, "way": way, "age": 0.0, "far": 34.0}))
    _voices["rail"].play()


func shell(at: Vector3, way: Vector3, shot: Dictionary) -> void:
    flash(at, way, 1.9)
    _haze(at, way, 8, 0.30, SMOKE)
    _bolts.append(shot.merged({"kind": "shell", "at": at, "way": way, "age": 0.0, "far": 40.0}))
    _voices["cannon"].play()


## 架の向きへ飛び出し、上へ伸びてから相手の所へ落ちる。行き先は flight 秒の途中(lock)で決まる。
func missile(at: Vector3, way: Vector3, side: float, shot: Dictionary) -> void:
    flash(at, way, 0.8)
    _haze(at, -way, 5, 0.22, SMOKE)
    _bolts.append(shot.merged({"kind": "missile", "from": at, "at": at, "way": way, "launch": way, "side": side, "age": 0.0, "goal": Vector3.INF, "puff": 0.0}))
    _voices["launch"].play()


func _haze(at: Vector3, way: Vector3, count: int, size: float, tint: Color) -> void:
    for i in count:
        var out := way * _rng.randf_range(0.6, 3.2) + Vector3(_rng.randf_range(-0.8, 0.8), _rng.randf_range(0.1, 0.9), _rng.randf_range(-0.8, 0.8))
        puff(at + way * _rng.randf_range(0.0, 0.3), out, size * _rng.randf_range(0.7, 1.2), _rng.randf_range(0.45, 0.85), tint)


func puff(at: Vector3, move: Vector3, size: float, life: float, tint: Color) -> void:
    if _smoke.size() < PUFFS:
        _smoke.append([life, life, at, move, size, tint])


func _burst(at: Vector3, count: int, speed: float) -> void:
    for i in count:
        if _glints.size() >= SPARKS:
            return
        var out := Vector3(_rng.randfn(), absf(_rng.randfn()) * 0.9 + 0.2, _rng.randfn()).normalized()
        _glints.append([_rng.randf_range(0.14, 0.30), 0.30, at, out * _rng.randf_range(0.5, 1.0) * speed, _rng.randf_range(0.035, 0.075)])


# --- 進める ---------------------------------------------------------------

## 当たった弾を返す。{damage, direction}
func advance(dt: float, player_pos: Vector3, player_run: Vector3) -> Array[Dictionary]:
    var struck: Array[Dictionary] = []
    var low := player_pos + Vector3.UP * 0.29
    var high := player_pos + Vector3.UP * 1.71
    for s in _bolts.duplicate():
        var before: Vector3 = s.at
        s.age += dt
        if s.kind == "missile":
            _steer(s, player_pos, player_run, dt)
        else:
            s.at += (s.way as Vector3) * float(s.speed) * dt
        var after: Vector3 = s.at
        var ground := after.y <= 0.04 and after.y < before.y
        if ground:
            after = before.lerp(after, clampf((before.y - 0.04) / maxf(0.001, before.y - after.y), 0.0, 1.0))
            s.at = after
        var ends := Geometry3D.get_closest_points_between_segments(before, after, low, high)
        var touch := ends[0].distance_to(ends[1]) <= SERA_RADIUS + 0.10
        var spot := ends[0] if touch else after
        if not touch and not ground and float(s.age) * float(s.speed) < float(s.get("far", 99.0)):
            continue
        _bolts.erase(s)
        if not touch and not ground:
            continue
        var near := touch or float(s.blast) > 0.0 and Geometry3D.get_closest_point_to_segment(spot, low, high).distance_to(spot) <= float(s.blast) + SERA_RADIUS
        if near and not s.volley.get("spent", false):
            s.volley["spent"] = true
            var way: Vector3 = Vector3(s.way.x, 0.0, s.way.z)
            if way.length() < 0.3:
                way = player_pos - spot
            struck.append({"damage": s.damage, "direction": Vector3(way.x, 0.0, way.z).normalized()})
        _land(s, spot, ground)
    for i in STARS:
        if _star_left[i] > 0.0:
            _star_left[i] -= dt
            if _star_left[i] <= 0.0:
                _stars[i].hide()
            else:
                _stars[i].scale = Vector3(1.0, 1.0, lerpf(0.55, 1.0, _star_left[i] / STAR_TIME)) * _star_size[i]
    _draw(dt)
    return struck


## 決まった秒数で行き先に着く曲線。途中までは相手を追い、決めた後は真っすぐそこへ落ちる。
func _steer(s: Dictionary, player_pos: Vector3, player_run: Vector3, dt: float) -> void:
    var u := clampf(float(s.age) / float(s.flight), 0.0, 1.2)
    if not (s.goal as Vector3).is_finite() or u < float(s.lock):
        s.goal = Vector3(player_pos.x, 0.0, player_pos.z) + player_run * (1.0 - u) * float(s.flight) * 0.85
    var from: Vector3 = s.from
    var goal: Vector3 = s.goal
    var across := (goal - from).cross(Vector3.UP).normalized() * float(s.side)
    var rise := from + (s.launch as Vector3) * 2.4 + Vector3.UP * 2.6 + across * 0.8
    var top := from.lerp(goal, 0.72) + Vector3.UP * 5.4 + across
    var v := minf(u, 1.0)
    var spot := from * pow(1.0 - v, 3.0) + rise * 3.0 * v * (1.0 - v) * (1.0 - v) + top * 3.0 * v * v * (1.0 - v) + goal * v * v * v
    if u > 1.0:
        spot = (s.at as Vector3) + (s.way as Vector3) * dt * 16.0
    var step := spot - (s.at as Vector3)
    if step.length_squared() > 0.000001:
        s.way = step.normalized()
    s.at = spot
    s.puff -= dt
    if float(s.puff) <= 0.0:
        s.puff = 0.035
        puff(spot - (s.way as Vector3) * 0.5, Vector3(_rng.randf_range(-0.3, 0.3), 0.25, _rng.randf_range(-0.3, 0.3)), 0.11, 0.55, SMOKE)


func _land(s: Dictionary, spot: Vector3, ground: bool) -> void:
    if float(s.blast) <= 0.0:
        _burst(spot, 9, 5.0)
        if ground:
            _impact.dust(spot, 0.5, (s.way as Vector3) * 0.6)
        return
    _burst(spot + Vector3.UP * 0.1, 16, 8.0)
    for i in 7:
        var out := Vector3(_rng.randf_range(-1.0, 1.0), _rng.randf_range(0.2, 1.2), _rng.randf_range(-1.0, 1.0)) * 2.4
        puff(spot + Vector3.UP * 0.15 + out * 0.08, out, _rng.randf_range(0.26, 0.42) * float(s.blast), _rng.randf_range(0.40, 0.75), SOOT if i % 2 == 0 else SMOKE)
    if spot.y < 1.2:
        _impact.strike(spot, 0.7 * float(s.blast), Vector3.ZERO)
    if _voices.has("blast"):
        _voices["blast"].play()


func _draw(dt: float) -> void:
    var keep: Array[Dictionary] = []
    for r in _rounds:
        r.run += TRACER_SPEED * dt
        if float(r.run) >= float(r.stop) and not r.done:
            r.done = true
            var end: Vector3 = (r.from as Vector3) + (r.way as Vector3) * float(r.stop)
            if end.y < 0.06:
                _burst(end, 1, 4.0)
                puff(end, Vector3(_rng.randf_range(-0.5, 0.5), 1.2, _rng.randf_range(-0.5, 0.5)), 0.13, 0.35, SMOKE)
            elif float(r.stop) < 20.0:
                _burst(end, 2, 4.0)
        if float(r.run) - TRACER_LONG < float(r.stop):
            keep.append(r)
    _rounds = keep
    _tracers.multimesh.visible_instance_count = _rounds.size()
    for i in _rounds.size():
        var r := _rounds[i]
        var head := minf(float(r.run), float(r.stop))
        var tail := maxf(0.0, float(r.run) - TRACER_LONG)
        _tracers.multimesh.set_instance_transform(i, Transform3D(_facing(r.way) * Basis.from_scale(Vector3(1.0, 1.0, maxf(0.02, head - tail))), (r.from as Vector3) + (r.way as Vector3) * (head + tail) * 0.5))
        _tracers.multimesh.set_instance_color(i, HOT if i % 2 == 0 else EMBER)
    var count := {"slug": 0, "shell": 0, "missile": 0}
    for s in _bolts:
        var many: MultiMesh = {"slug": _slugs, "shell": _shells, "missile": _missiles}[s.kind].multimesh
        var i: int = count[s.kind]
        if i >= BOLTS:
            continue
        count[s.kind] += 1
        var turn := _facing(s.way)
        if s.kind == "slug":
            var long := minf(2.6, float(s.age) * float(s.speed))
            many.set_instance_transform(i, Transform3D(turn * Basis.from_scale(Vector3(1.0, 1.0, maxf(0.05, long))), (s.at as Vector3) - (s.way as Vector3) * long * 0.5))
            many.set_instance_color(i, HOT)
            continue
        many.set_instance_transform(i, Transform3D(turn, s.at))
        many.set_instance_color(i, STEEL.lightened(0.25))
        if s.kind == "shell" and count["slug"] < BOLTS:
            # 飛んでいる砲弾が見えるよう、底から短い光の尾を引く
            var tail := minf(1.3, float(s.age) * float(s.speed))
            _slugs.multimesh.set_instance_transform(count["slug"], Transform3D(turn * Basis.from_scale(Vector3(0.9, 0.9, maxf(0.05, tail))), (s.at as Vector3) - (s.way as Vector3) * (0.3 + tail * 0.5)))
            _slugs.multimesh.set_instance_color(count["slug"], EMBER)
            count["slug"] += 1
        if s.kind == "missile":
            var flame := _flames.multimesh
            flame.set_instance_transform(i, Transform3D(turn * Basis.from_scale(Vector3(1.0, 1.0, _rng.randf_range(0.7, 1.15))), (s.at as Vector3) - (s.way as Vector3) * 0.46))
            flame.set_instance_color(i, EMBER.lightened(0.25))
    _slugs.multimesh.visible_instance_count = count["slug"]
    _shells.multimesh.visible_instance_count = count["shell"]
    _missiles.multimesh.visible_instance_count = count["missile"]
    _flames.multimesh.visible_instance_count = count["missile"]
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
            if (g[2] as Vector3).y < 0.02:
                g[2].y = 0.02
                g[3].y = 0.0
            glints.append(g)
    _glints = glints
    _sparks.multimesh.visible_instance_count = _glints.size()
    for i in _glints.size():
        var g := _glints[i]
        var way: Vector3 = (g[3] as Vector3).normalized() if (g[3] as Vector3).length() > 0.01 else Vector3.UP
        _sparks.multimesh.set_instance_transform(i, Transform3D(_facing(way) * Basis.from_scale(Vector3.ONE * float(g[4]) * clampf(g[0] / 0.12, 0.05, 1.0)), g[2]))
        _sparks.multimesh.set_instance_color(i, HOT if i % 3 > 0 else EMBER)


func clear() -> void:
    cease()
    _bolts.clear()
    _rounds.clear()
    for star in _stars:
        star.hide()


func quiet() -> void:
    clear()
    for one: AudioStreamPlayer in _voices.values():
        one.stop()


## 決着の後、飛んでいる弾を残さず、煙だけを流す。
func settle(dt: float) -> void:
    clear()
    _draw(dt)


# --- 音 -------------------------------------------------------------------

func _voice(key: String, stream_data: AudioStreamWAV, volume: float) -> void:
    var voice := AudioStreamPlayer.new()
    voice.name = "Voice_" + key
    voice.stream = stream_data
    voice.volume_db = volume
    voice.max_polyphony = 3
    add_child(voice)
    _voices[key] = voice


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


## 4基が続けて撃つ連射。0.4秒で繰り返す。
func _make_gun() -> AudioStreamWAV:
    var frames := PackedFloat32Array()
    frames.resize(RATE * 2 / 5)
    var noise := RandomNumberGenerator.new()
    noise.seed = 6151
    var low := 0.0
    for shot in 18:
        var from := roundi(frames.size() * shot / 18.0)
        var weight := noise.randf_range(0.78, 1.0)
        for i in 1500:
            var t := float(i) / RATE
            low = lerpf(low, noise.randf_range(-1.0, 1.0), 0.36)
            frames[(from + i) % frames.size()] += (low * exp(-t * 95.0) * 0.80 + sin(TAU * (112.0 * t - 280.0 * t * t)) * exp(-t * 48.0) * 0.55) * weight * 0.66
    return _wave(frames, true)


## 1発の砲声。long 秒数の目安 / tone 低い胴鳴りの高さ / fade 消える速さ / hiss 雑音の明るさ
func _make_shot(long: float, tone: float, fade: float, hiss: float) -> AudioStreamWAV:
    var frames := PackedFloat32Array()
    frames.resize(roundi(RATE * minf(0.9, long * 5.0 / fade + 0.15)))
    var noise := RandomNumberGenerator.new()
    noise.seed = roundi(tone)
    var soft := 0.0
    for i in frames.size():
        var t := float(i) / RATE
        soft = lerpf(soft, noise.randf_range(-1.0, 1.0), hiss)
        frames[i] = (sin(TAU * tone * (t - 0.8 * t * t)) * exp(-t * fade) * 0.60 + soft * exp(-t * fade * 1.5) * 0.85) * minf(1.0, (frames.size() - i) / 800.0)
    return _wave(frames, false)


func _make_launch() -> AudioStreamWAV:
    var frames := PackedFloat32Array()
    frames.resize(RATE * 7 / 10)
    var noise := RandomNumberGenerator.new()
    noise.seed = 2207
    var soft := 0.0
    for i in frames.size():
        var t := float(i) / RATE
        soft = lerpf(soft, noise.randf_range(-1.0, 1.0), 0.10 + 0.35 * exp(-t * 4.0))
        frames[i] = soft * minf(1.0, t * 40.0) * exp(-t * 4.2) * 1.5 + sin(TAU * 70.0 * t) * exp(-t * 14.0) * 0.4
    return _wave(frames, false)
