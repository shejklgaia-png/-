extends Node3D
## ボス戦の背景。地域ごとの床・遠景・空を、読み込みの時に1回だけ組み立てる。
## 描くのは床1枚と、遠景と空をまとめた1枚の計2回で、前の無地の床と線(2回)と同じ。当たり判定は無い。
## 同じ地域でも、正面の目印と並びはボスごとに変える。色と地域は sera_battle_areas.gd が決める。
const Areas = preload("res://scripts/sera_battle_areas.gd")
const SHADER = preload("res://shaders/sera_battle_stage.gdshader")
const BACKDROP = preload("res://shaders/sera_battle_backdrop.gdshader")
const FLOOR_Y := -0.045  ## 前の床の上の面と同じ高さ
const TILE := 24.0       ## 床の模様の繰り返し。線の間隔4mの倍数
const REACH := 192.0     ## 床を敷く範囲(中心から)
const SKY := 196.0       ## 空の殻の半径。カメラの奥行き200mに収める。円や雲は、殻の面にめり込まない分だけ手前に置く
const SLACK := 14.0      ## 遠景は、中心がこれより離れた分だけ付いてくる。近い動きでは奥行きがずれて見える
const SKY_PIN := 0.5     ## 頂点の色の透明度がこの値の面は、カメラに付いて動く(空)
const SUN := Vector3(-0.42, 0.62, 0.66)

const DemoLight = preload("res://scripts/sera_demo_light.gd")
var demo_light: DemoLight
var _sun_axis := SUN
var area: Dictionary = {}
var follow: Node3D
var _ground: MeshInstance3D
var ground_scroll := 0.0  # 巨大重機戦の走行距離。空と遠景には加えない
var _scenery: MeshInstance3D
var _rng := RandomNumberGenerator.new()
var _points := PackedVector3Array()
var _colors := PackedColorArray()
var _order := PackedInt32Array()
var _tones: Array = []
var _sky := Color.BLACK
var _lift := 0.0


## 戦闘の部品から地域を調べ、背景を作る。地域のない場面では null。
static func make(battle: Node) -> Node3D:
    var scene: String = Areas.scene_of(battle)
    if scene.is_empty():
        return null
    var stage: Node3D = load("res://scripts/sera_battle_stage.gd").new()
    stage.build_scene(scene, Areas.area(Areas.BOSSES[scene]), Areas.order_of(scene), battle.battle_lighting)
    return stage


## 地域表はゲートと共用。本編と体験版の戦闘ごとの空の色は戦闘用の写しにだけ入れる。
func build_scene(scene: String, which: Dictionary, order: int, lighting: bool) -> void:
    if lighting and DemoLight.PROFILES.has(scene):
        demo_light = DemoLight.new()
        which = which.merged(DemoLight.PROFILES[scene], true)
    build(which, order)


func build(which: Dictionary, order: int) -> void:
    name = "BattleStage"
    set_meta("sera_no_view_edges", true)
    physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
    area = which
    _tones = area["tones"]
    _sky = area["sky"]
    _rng.seed = hash(str(area["id"])) + order * 7919
    var material := ShaderMaterial.new()
    material.shader = load(DemoLight.GROUND) if demo_light != null else SHADER
    material.set_shader_parameter("haze_color", Vector3(_sky.r, _sky.g, _sky.b))
    material.set_shader_parameter("haze_range", area["haze"])
    # 機体→床→遠景→空の順に描き、手前に隠れる所は塗らない(どれも不透明なので、見た目は順番で変わらない)
    material.render_priority = 1
    var behind := ShaderMaterial.new()
    behind.shader = load(DemoLight.SKY) if demo_light != null else BACKDROP
    behind.render_priority = 2
    _lay_ground()
    _ground = _finish("StageGround", material)
    call("_place_" + str(area["id"]), order)
    _paint_sky()
    if demo_light != null:
        demo_light.dress(material, behind, area)
    _scenery = _finish("StageScenery", behind)


## 機体に当たる光を、地域の色へ少しだけ寄せる。強さは変えない。
func tint(env: Environment, sun: DirectionalLight3D) -> void:
    env.background_color = _sky
    env.ambient_light_color = area["ambient"]
    sun.light_color = area["sun"]
    if demo_light != null:
        sun.basis = Basis.looking_at(-demo_light.direction, Vector3.UP)


func _process(_delta: float) -> void:
    if not is_instance_valid(follow):
        return
    var at := follow.get_global_transform_interpolated().origin
    var center := Vector3(roundf(at.x / TILE) * TILE, 0.0, roundf((at.z + ground_scroll) / TILE) * TILE - ground_scroll)
    if _ground.position != center:
        _ground.position = center
    # 自機とボスが離れるとカメラは後ろへ引く。遠景の裏へ回り込まないよう、自機との中間を中心にする
    var camera := get_viewport().get_camera_3d()
    if camera != null:
        at = (at + camera.global_position) * 0.5
    var gap := Vector3(at.x - _scenery.position.x, 0.0, at.z - _scenery.position.z)
    var far := gap.length()
    if far > SLACK:
        _scenery.position += gap * ((far - SLACK) / far)


func _finish(label: String, material: ShaderMaterial) -> MeshInstance3D:
    var data := []
    data.resize(Mesh.ARRAY_MAX)
    data[Mesh.ARRAY_VERTEX] = _points
    data[Mesh.ARRAY_COLOR] = _colors
    data[Mesh.ARRAY_INDEX] = _order
    var mesh := ArrayMesh.new()
    mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data)
    var node := MeshInstance3D.new()
    node.name = label
    node.mesh = mesh
    node.material_override = material
    node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    add_child(node)
    _points = PackedVector3Array()
    _colors = PackedColorArray()
    _order = PackedInt32Array()
    return node


# ---- 形の部品 ----

func _tri(a: Vector3, b: Vector3, c: Vector3, ca: Color, cb: Color, cc: Color) -> void:
    var first := _points.size()
    _order.append(first); _order.append(first + 1); _order.append(first + 2)
    _points.append(a); _points.append(b); _points.append(c)
    _colors.append(ca); _colors.append(cb); _colors.append(cc)


## 1面の中で頂点を共用する。面をまたいで色を混ぜず、元の三角形と描画順を保つ。
func _fan(count: int) -> void:
    var first := _points.size() - count
    for i in range(1, count - 1):
        _order.append(first)
        _order.append(first + i)
        _order.append(first + i + 1)


## 遠景の1面。光の向きで3段の明るさにし、遠いほど、低いほど地平の色へ寄せる。
func _face(corners: Array, tone: Color, lit := true) -> void:
    var center := Vector3.ZERO
    for p: Vector3 in corners:
        center += p
    center /= float(corners.size())
    if lit:
        var normal: Vector3 = (corners[1] - corners[0]).cross(corners[2] - corners[0]).normalized()
        if normal.dot(center) > 0.0:
            normal = -normal
        var light := normal.dot(_sun_axis)
        tone = tone.lightened(0.10) if light > 0.55 else (tone if light > 0.12 else tone.darkened(0.20))
    for p: Vector3 in corners:
        _points.append(p)
        _colors.append(_hazed(tone, p))
    _fan(corners.size())


func _hazed(tone: Color, at: Vector3) -> Color:
    var away := Vector2(at.x, at.z).length()
    var veil := clampf(remap(away, 45.0, 150.0, 0.34, 0.86), 0.0, 0.9)
    veil = lerpf(veil, 1.0, 0.45 * clampf(1.0 - at.y / 9.0, 0.0, 1.0))
    var shade := tone.lerp(_air(rad_to_deg(atan2(at.y - 5.0, away))), veil)
    shade.a = 0.0
    return shade


## その高さ(度)の空の色。遠景は、うしろの空の色へ溶ける。
func _air(high: float) -> Color:
    for i in range(1, SKY_STEPS.size()):
        if high <= SKY_STEPS[i]:
            var t := clampf(inverse_lerp(SKY_STEPS[i - 1], SKY_STEPS[i], high), 0.0, 1.0)
            return _sky.lerp(area["top"], lerpf(SKY_MIX[i - 1], SKY_MIX[i], t))
    return area["top"]


func _box(frame: Transform3D, size: Vector3, tone: Color) -> void:
    var h := size * 0.5
    var c: Array[Vector3] = []
    for i in 8:
        c.append(frame * Vector3(h.x if i & 1 else -h.x, size.y if i & 2 else 0.0, h.z if i & 4 else -h.z))
    _face([c[0], c[1], c[3], c[2]], tone)
    _face([c[4], c[5], c[7], c[6]], tone)
    _face([c[0], c[4], c[6], c[2]], tone)
    _face([c[1], c[5], c[7], c[3]], tone)
    _face([c[2], c[3], c[7], c[6]], tone)


## 2点を結ぶ角材。
func _beam(a: Vector3, b: Vector3, thick: float, tone: Color, thin := -1.0) -> void:
    var along := (b - a).normalized()
    var side := along.cross(Vector3.UP if absf(along.y) < 0.95 else Vector3.RIGHT).normalized() * thick * 0.5
    var up := side.cross(along).normalized() * thick * 0.5
    var end := 1.0 if thin < 0.0 else thin / thick
    var ring := [side + up, up - side, -side - up, side - up]
    for i in 4:
        var p: Vector3 = ring[i]
        var q: Vector3 = ring[(i + 1) % 4]
        _face([a + p, a + q, b + q * end, b + p * end], tone)


func _drum(frame: Transform3D, low: float, high: float, tall: float, sides: int, tone: Color, lid := true) -> void:
    var top := []
    for i in sides:
        var a := TAU * float(i) / float(sides)
        var b := TAU * float(i + 1) / float(sides)
        var pa := Vector3(cos(a), 0.0, sin(a))
        var pb := Vector3(cos(b), 0.0, sin(b))
        _face([frame * (pa * low), frame * (pb * low), frame * (pb * high + Vector3.UP * tall),
            frame * (pa * high + Vector3.UP * tall)], tone)
        top.append(frame * (pa * high + Vector3.UP * tall))
    if lid:
        _face(top, tone)


## がれきの山。輪ごとに高さと張り出しを崩す。
func _mound(at: Vector3, wide: float, tall: float, tone: Color, rough := 0.35) -> void:
    var rings: Array = []
    var sides := 9
    for level in 3:
        var ring := []
        for i in sides:
            var a := TAU * (float(i) + 0.5 * float(level % 2)) / float(sides)
            var out: float = wide * [1.0, 0.66, 0.30][level] * _rng.randf_range(1.0 - rough, 1.0 + rough)
            ring.append(at + Vector3(cos(a) * out, tall * [0.0, 0.50, 0.88][level] * _rng.randf_range(0.8, 1.15) * float(level > 0),
                sin(a) * out))
        rings.append(ring)
    var peak := at + Vector3(_rng.randf_range(-0.1, 0.1) * wide, tall, 0.0)
    for level in 3:
        for i in sides:
            var n := (i + 1) % sides
            var shade := tone.lerp(_tones[_rng.randi() % 3], 0.35)
            if level == 2:
                _face([rings[2][i], rings[2][n], peak], shade)
            else:
                _face([rings[level][i], rings[level][n], rings[level + 1][i]], shade)
                _face([rings[level][n], rings[level + 1][n], rings[level + 1][i]], shade)


## 輪(歯車、バラ窓、アーチ)。from〜to は角度の範囲。
func _arc(frame: Transform3D, radius: float, wide: float, deep: float, steps: int, tone: Color, from := 0.0, to := TAU) -> void:
    for i in steps:
        var a := lerpf(from, to, float(i) / float(steps))
        var b := lerpf(from, to, float(i + 1) / float(steps))
        var pa := Vector3(cos(a), sin(a), 0.0)
        var pb := Vector3(cos(b), sin(b), 0.0)
        var z := Vector3(0.0, 0.0, deep * 0.5)
        var out := radius + wide
        _face([frame * (pa * radius + z), frame * (pb * radius + z), frame * (pb * out + z), frame * (pa * out + z)], tone)
        _face([frame * (pa * radius - z), frame * (pb * radius - z), frame * (pb * out - z), frame * (pa * out - z)], tone)
        _face([frame * (pa * radius + z), frame * (pb * radius + z), frame * (pb * radius - z), frame * (pa * radius - z)], tone)
        _face([frame * (pa * out + z), frame * (pb * out + z), frame * (pb * out - z), frame * (pa * out - z)], tone)


## 角度(度)と距離から、中心を向いた置き場所を作る。0度は、始まりにボスが立つ方。turn はその場での回転。
func _spot(degrees: float, away: float, turn := 0.0) -> Transform3D:
    var a := deg_to_rad(degrees)
    return Transform3D(Basis(Vector3.UP, -a + deg_to_rad(turn)), Vector3(sin(a) * away, 0.0, -cos(a) * away))


func _at(frame: Transform3D, x: float, y: float, z: float, turn := Vector3.ZERO) -> Transform3D:
    return frame * Transform3D(Basis.from_euler(turn * (PI / 180.0)), Vector3(x, y, z))


func _pick(from: float, to: float) -> float:
    return _rng.randf_range(from, to)


# ---- 空と床 ----

const SKY_STEPS: Array[float] = [-8.0, 0.5, 4.0, 8.0, 13.0, 20.0, 32.0, 90.0]
const SKY_MIX: Array[float] = [0.0, 0.0, 0.14, 0.40, 0.68, 0.86, 0.96, 1.0]

func _dome(degrees: float, high: float, away := SKY) -> Vector3:
    var a := deg_to_rad(degrees)
    var h := deg_to_rad(high)
    return Vector3(sin(a) * cos(h), sin(h), -cos(a) * cos(h)) * away


func _paint_sky() -> void:
    for level in SKY_STEPS.size() - 1:
        var low := _air(SKY_STEPS[level])
        var high := _air(SKY_STEPS[level + 1])
        low.a = SKY_PIN
        high.a = SKY_PIN
        for i in 24:
            var a := 15.0 * float(i)
            var p := [_dome(a, SKY_STEPS[level]), _dome(a + 15.0, SKY_STEPS[level]), _dome(a + 15.0, SKY_STEPS[level + 1]), _dome(a, SKY_STEPS[level + 1])]
            _tri(p[0], p[1], p[2], low, low, high)
            _tri(p[0], p[2], p[3], low, high, high)
    # 横に長い雲。下の縁は平らで、上が段になる
    for i in 13:
        var at := 360.0 * float(i) / 13.0 + _pick(-9.0, 9.0)
        _cloud(at, _pick(9.0, 25.0), _pick(11.0, 24.0), _pick(1.2, 2.8), _pick(0.35, 0.8))


func _cloud(at: float, high: float, wide: float, tall: float, thick: float) -> void:
    # 上の雲ほど空の色に近づける。HUDの文字の後ろを明るくしない
    var tone: Color = _air(high).lerp(area["cloud"], thick * clampf(remap(high, 5.0, 14.0, 1.0, 0.18), 0.18, 1.0))
    tone.a = SKY_PIN
    var crest := [0.0, 0.45, 0.62, 1.0, 0.80, 0.92, 0.40, 0.0]
    for i in crest.size() - 1:
        var a := at + wide * (float(i) / 7.0 - 0.5)
        var b := at + wide * (float(i + 1) / 7.0 - 0.5)
        var p := [_dome(a, high, SKY - 9.0), _dome(b, high, SKY - 9.0), _dome(b, high + tall * crest[i + 1], SKY - 9.0),
            _dome(a, high + tall * crest[i], SKY - 9.0)]
        _tri(p[0], p[1], p[2], tone, tone, tone)
        _tri(p[0], p[2], p[3], tone, tone, tone)


## 太陽と月。戦闘のHUDの文字の後ろに来ないよう、中心は高さ10度までに置く。
func _disc(at: float, high: float, size: float, tone: Color) -> void:
    size *= SKY / 164.0
    tone.a = SKY_PIN
    var center := _dome(at, high, SKY - 5.0)
    if demo_light != null:
        _sun_axis = center.normalized()
        demo_light.direction = _sun_axis
    var side := center.cross(Vector3.UP).normalized() * size
    var up := side.cross(center).normalized() * size
    for i in 18:
        var a := TAU * float(i) / 18.0
        var b := TAU * float(i + 1) / 18.0
        _tri(center, center + side * cos(a) + up * sin(a), center + side * cos(b) + up * sin(b), tone, tone, tone)


func _flat(corners: Array, tone: Color, height: float) -> void:
    tone.a = 1.0
    for p: Vector2 in corners:
        _points.append(Vector3(p.x, FLOOR_Y + height, p.y))
        _colors.append(tone)
    _fan(corners.size())


## 模様どうしが重なっても、ちらつかないよう、1つごとに高さをわずかに変える
func _blot(at: Vector2, size: float, tone: Color, height: float, squash := 1.0, sides := 8) -> void:
    _lift = fmod(_lift + 0.0002, 0.0018)
    height += _lift
    var turn := _pick(0.0, TAU)
    var ring := []
    for i in sides:
        var a := TAU * float(i) / float(sides)
        ring.append(at + (Vector2(cos(a), sin(a) * squash) * size * _pick(0.72, 1.15)).rotated(turn))
    _flat(ring, tone, height)


func _strip(a: Vector2, b: Vector2, wide: float, tone: Color, height: float) -> void:
    var side := (b - a).normalized().orthogonal() * wide * 0.5
    _flat([a + side, b + side, b - side, a - side], tone, height)


func _lay_ground() -> void:
    _flat([Vector2(-REACH, -REACH), Vector2(REACH, -REACH), Vector2(REACH, REACH), Vector2(-REACH, REACH)], area["ground"], 0.0)
    # 1区画分の模様を作り、同じ物を並べる
    var keep_points := _points
    var keep_colors := _colors
    var keep_order := _order
    _points = PackedVector3Array()
    _colors = PackedColorArray()
    _order = PackedInt32Array()
    call("_mark_" + str(area["id"]))
    var tile := _points
    var paint := _colors
    var tile_order := _order
    _points = keep_points
    _colors = keep_colors
    _order = keep_order
    var span := int(REACH / TILE)
    for x in range(-span, span):
        for z in range(-span, span):
            var move := Vector3((float(x) + 0.5) * TILE, 0.0, (float(z) + 0.5) * TILE)
            if move.length() > 92.0:
                continue
            var first := _points.size()
            for k in tile_order:
                _order.append(k + first)
            for p in tile:
                _points.append(p + move)
            _colors.append_array(paint)
    # 4mごとの線。動いた距離と間合いの目安なので、どの地域にも残す
    var line: Color = area["line"]
    for n in range(-160, 161, 4):
        _strip(Vector2(float(n), -160.0), Vector2(float(n), 160.0), 0.034, line, 0.007)
        _strip(Vector2(-160.0, float(n)), Vector2(160.0, float(n)), 0.034, line, 0.007)


func _anywhere(edge := 3.0) -> Vector2:
    return Vector2(_pick(edge - TILE * 0.5, TILE * 0.5 - edge), _pick(edge - TILE * 0.5, TILE * 0.5 - edge))


func _mark_scrap() -> void:
    var mark: Color = area["mark"]
    for i in 7:
        _blot(_anywhere(3.0), _pick(1.2, 3.6), mark.lerp(area["ground"], _pick(0.0, 0.5)), 0.002, _pick(0.4, 0.9))
    for i in 4:
        _blot(_anywhere(2.0), _pick(0.5, 1.2), area["line"].lerp(area["ground"], 0.35), 0.004, _pick(0.5, 1.0))
    # 埋もれた鉄板
    for i in 4:
        var at := _anywhere(2.0)
        var turn := _pick(0.0, PI)
        var half := Vector2(_pick(0.7, 1.7), _pick(0.5, 1.1))
        var ring := []
        for c in [Vector2(-1, -1), Vector2(0.6, -1), Vector2(1, -0.5), Vector2(1, 1), Vector2(-1, 1)]:
            ring.append(at + (c * half).rotated(turn))
        _flat(ring, _tones[3].darkened(0.48) if i % 2 else _tones[0].darkened(0.45), 0.004)
    # わだち
    for side in [-1.1, 1.1]:
        _strip(Vector2(7.0 + side, -12.0), Vector2(7.0 + side, 12.0), 0.5, mark.darkened(0.28), 0.003)


func _mark_front() -> void:
    var mark: Color = area["mark"]
    for i in 6:
        _blot(_anywhere(3.0), _pick(1.4, 3.6), mark.lerp(area["ground"], _pick(0.0, 0.5)), 0.002, _pick(0.45, 0.9))
    # 着弾の跡
    for i in 3:
        var at := _anywhere(3.0)
        var size := _pick(0.8, 1.9)
        _blot(at, size * 1.35, mark.lightened(0.05), 0.003, 1.0, 9)
        _blot(at, size, area["line"].lerp(area["ground"], 0.30), 0.005, 1.0, 9)
    # 履帯の跡
    for x in [-9.4, -7.0]:
        for n in 20:
            _strip(Vector2(x - 0.42, -11.6 + 1.2 * n), Vector2(x + 0.42, -11.6 + 1.2 * n), 0.42, mark.darkened(0.22), 0.0035)


func _mark_works() -> void:
    var mark: Color = area["mark"]
    # 舗装の継ぎ目に合わせた濃淡
    for n in [1, 4, 8, 11, 14, 19, 22, 27, 29, 32]:
        var cell := Vector2(float(n % 6) - 3.0, float(n / 6) - 3.0) * 4.0
        _flat([cell, cell + Vector2(4, 0), cell + Vector2(4, 4), cell + Vector2(0, 4)], mark.lerp(area["ground"], _pick(0.25, 0.75)), 0.002)
    var yellow: Color = _tones[3].lerp(area["ground"], 0.42)
    for x in [-10.6, -9.4]:
        _strip(Vector2(x, -12.0), Vector2(x, 12.0), 0.22, yellow, 0.004)
    # 組立区画の枠と、立入注意の縞
    var a := Vector2(-6.5, -9.5)
    var b := Vector2(9.5, 4.5)
    for edge in [[a, Vector2(b.x, a.y)], [Vector2(b.x, a.y), b], [b, Vector2(a.x, b.y)], [Vector2(a.x, b.y), a]]:
        _strip(edge[0], edge[1], 0.18, mark.lightened(0.24), 0.004)
    for n in 8:
        _strip(Vector2(-6.2 + 2.0 * n, 5.1), Vector2(-5.2 + 2.0 * n, 6.7), 0.5, yellow, 0.004)
    _strip(Vector2(-12.0, 10.0), Vector2(12.0, 10.0), 0.7, area["line"].lerp(area["ground"], 0.25), 0.003)


func _mark_skyway() -> void:
    var paint: Color = area["mark"].lerp(area["ground"], 0.30)
    _strip(Vector2(-10.0, -12.0), Vector2(-10.0, 12.0), 0.24, paint, 0.004)
    for x in [-2.0, 6.0]:
        for n in 3:
            _strip(Vector2(x, -11.0 + 8.0 * n), Vector2(x, -7.0 + 8.0 * n), 0.22, paint, 0.004)
    # 打ち継ぎと補修の跡
    _strip(Vector2(-12.0, -8.4), Vector2(12.0, -8.4), 0.42, area["line"], 0.003)
    for i in 4:
        var at := _anywhere(4.0)
        var half := Vector2(_pick(0.7, 2.0), _pick(0.7, 2.6))
        _flat([at - half, at + Vector2(half.x, -half.y), at + half, at + Vector2(-half.x, half.y)],
            area["ground"].darkened(_pick(0.10, 0.2)) if i % 2 else area["ground"].lightened(_pick(0.03, 0.07)), 0.0015 + 0.0002 * i)
    # 進む向きの矢印
    var tip := Vector2(2.0, 0.0)
    _flat([tip, tip + Vector2(0.9, 2.2), tip + Vector2(-0.9, 2.2)], paint, 0.004)
    _strip(tip + Vector2(0.0, 2.2), tip + Vector2(0.0, 6.0), 0.34, paint, 0.004)


func _mark_cathedral() -> void:
    var mark: Color = area["mark"]
    for x in range(-3, 3):
        for z in range(-3, 3):
            var cell := Vector2(float(x), float(z)) * 4.0
            if (x + z) % 2 == 0:
                _flat([cell, cell + Vector2(4, 0), cell + Vector2(4, 4), cell + Vector2(0, 4)],
                    mark.lerp(area["ground"], _pick(0.35, 0.8)), 0.002)
    # 床の円い文様
    var middle := Vector2.ZERO
    var gold: Color = _tones[3].lerp(area["ground"], 0.58)
    for ring in [[9.6, 10.0], [6.6, 6.85]]:
        for i in 20:
            var a := TAU * float(i) / 20.0
            var b := TAU * float(i + 1) / 20.0
            var pa := Vector2(cos(a), sin(a))
            var pb := Vector2(cos(b), sin(b))
            _flat([middle + pa * ring[0], middle + pb * ring[0], middle + pb * ring[1], middle + pa * ring[1]], gold, 0.004)
    for i in 12:
        var a := TAU * float(i) / 12.0
        var out := Vector2(cos(a), sin(a))
        var side := out.orthogonal() * 0.55
        _flat([middle + out * 2.6, middle + out * 4.4 + side, middle + out * 6.4, middle + out * 4.4 - side], gold, 0.004)
    for i in 3:
        _blot(_anywhere(3.0), _pick(0.6, 1.5), area["line"].lerp(area["ground"], 0.4), 0.005, _pick(0.4, 0.8), 7)


func _mark_mist() -> void:
    var mark: Color = area["mark"]
    for i in 7:
        _blot(_anywhere(3.0), _pick(1.4, 3.6), mark.lerp(area["ground"], _pick(0.0, 0.5)), 0.002, _pick(0.45, 0.9))
    # 水たまり
    for i in 3:
        var at := _anywhere(4.0)
        var size := _pick(1.1, 2.6)
        _blot(at, size, area["ground"].lerp(_sky, 0.30), 0.003, 0.55, 10)
    # 地を這う導線
    for i in 3:
        var a := _anywhere(4.0)
        for n in 4:
            var b := a + Vector2(_pick(-2.4, 2.4), _pick(1.2, 3.0))
            if absf(b.x) > 12.0 or absf(b.y) > 12.0:
                break
            _strip(a, b, 0.13, area["line"], 0.005)
            a = b


# ---- 遠景 ----
# 縦長の画面には横に35度ほどしか入らないので、どちらを向いても、手前・中ほど・奥の3層が見えるように並べる。
# 目印(背の高い物)は3種類を120度おきに置く。ボスごとに、始まりの正面に来る物と、間の並びが変わる。

func _landmarks(order: int, kinds: Array) -> void:
    for i in kinds.size():
        var side := -1.0 if (order + i) % 2 else 1.0
        call(kinds[(order + i) % kinds.size()], 360.0 / float(kinds.size()) * float(i) + side * _pick(6.0, 10.0))


## 目印の後ろに物が重ならないよう、間だけに並べる。
func _between(count: int, skip: float, put: Callable) -> void:
    for i in count:
        var at := 360.0 * (float(i) + 0.5) / float(count) + _pick(-5.0, 5.0)
        var near := absf(fposmod(at + 60.0, 120.0) - 60.0)
        if near >= skip:
            put.call(at, i)


func _place_scrap(order: int) -> void:
    _disc(_pick(18.0, 30.0) * (-1.0 if order % 2 else 1.0), 9.5, 8.5, _sky.lerp(area["glow"], 0.62))
    for i in 26:
        _mound(_spot(360.0 * i / 26.0 + _pick(-4.0, 4.0), _pick(136.0, 146.0)).origin, _pick(14.0, 24.0), _pick(7.0, 18.0), _tones[1])
    _landmarks(order, ["_scrap_crane", "_scrap_wheel", "_scrap_stacks"])
    _between(17, 13.0, func(at: float, i: int) -> void:
        if i % 3 == 2:
            _scrap_cars(_spot(at, _pick(80.0, 96.0), _pick(-30.0, 30.0)))
        else:
            _scrap_heap(at, _pick(84.0, 102.0), _pick(11.0, 17.0), _pick(8.0, 15.0)))
    for i in 13:
        _scrap_heap(360.0 * i / 13.0 + _pick(-7.0, 7.0), _pick(60.0, 72.0), _pick(4.0, 8.0), _pick(1.6, 4.2))


func _scrap_heap(at: float, away: float, wide: float, tall: float) -> void:
    var frame := _spot(at, away)
    _mound(frame.origin, wide, tall, _tones[_rng.randi() % 2])
    for i in 4:
        var foot := frame * Vector3(_pick(-0.5, 0.5) * wide, tall * _pick(0.25, 0.6), wide * 0.25)
        var lean := Vector3(_pick(-0.9, 0.9), _pick(0.5, 1.2), _pick(-0.2, 0.4)).normalized() * tall * _pick(0.45, 0.85)
        _beam(foot, foot + frame.basis * lean, tall * 0.055, _tones[3] if i % 2 else _tones[2])
    var plate := _at(frame, _pick(-0.4, 0.4) * wide, tall * 0.35, wide * 0.45, Vector3(_pick(-30, 10), _pick(-40, 40), _pick(-35, 35)))
    _box(plate, Vector3(tall * 0.55, tall * 0.42, tall * 0.05), _tones[3].darkened(0.15))


func _scrap_cars(frame: Transform3D) -> void:
    for column in 3:
        for level in _rng.randi_range(2, 5):
            var place := _at(frame, (column - 1) * 7.2 + _pick(-0.6, 0.6), level * 2.3, _pick(-0.7, 0.7), Vector3(0, _pick(-9, 9), _pick(-2, 2)))
            _box(place, Vector3(6.4, 1.5, 3.4), _tones[_rng.randi() % 4])
            _box(_at(place, 0.3, 1.4, 0.0), Vector3(3.4, 0.8, 3.0), _tones[2])


## 塔型のクレーンと、つかみ具
func _scrap_crane(at: float) -> void:
    var frame := _spot(at, 98.0, 24.0 if at < 180.0 else -24.0)
    var steel: Color = _tones[2]
    for x in [-1.7, 1.7]:
        for z in [-1.7, 1.7]:
            _beam(frame * Vector3(x, 0, z), frame * Vector3(x, 40, z), 0.65, steel)
    for level in 9:
        var y := 4.4 * level
        var flip := 1.0 if level % 2 else -1.0
        for z in [-1.7, 1.7]:
            _beam(frame * Vector3(-1.7 * flip, y, z), frame * Vector3(1.7 * flip, y + 4.4, z), 0.42, steel)
    _box(_at(frame, 0, 39.5, 0), Vector3(5.2, 3.2, 5.2), _tones[0])
    _beam(frame * Vector3(-15, 43, 0), frame * Vector3(34, 43, 0), 1.5, _tones[0], 0.9)
    _beam(frame * Vector3(0, 42, 0), frame * Vector3(0, 51, 0), 1.0, steel)
    for x in [-14.0, 16.0, 32.0]:
        _beam(frame * Vector3(0, 51, 0), frame * Vector3(x, 43.6, 0), 0.32, steel)
    _box(_at(frame, -13.5, 38.6, 0), Vector3(5.0, 4.2, 3.6), _tones[1])
    _beam(frame * Vector3(25, 43, 0), frame * Vector3(25, 24, 0), 0.36, steel)
    _drum(_at(frame, 25, 21.4, 0), 2.2, 1.0, 2.8, 6, _tones[3])
    for i in 4:
        var a := TAU * (i + 0.5) / 4.0
        var out := Vector3(cos(a), 0, sin(a))
        _beam(frame * (Vector3(25, 21.6, 0) + out * 1.9), frame * (Vector3(25, 18.6, 0) + out * 3.6), 0.8, _tones[2])
        _beam(frame * (Vector3(25, 18.6, 0) + out * 3.6), frame * (Vector3(25, 15.6, 0) + out * 1.2), 0.8, _tones[2], 0.2)
    _scrap_heap(at + 6.0, 90.0, 13.0, 9.0)


## 半ば埋もれた、回転式の巨大な掘削機
func _scrap_wheel(at: float) -> void:
    var frame := _spot(at, 96.0, 18.0)
    var hub := _at(frame, -9.0, 15.0, 0.0, Vector3(0, 0, _pick(0, 40)))
    _arc(hub, 12.4, 2.2, 4.0, 18, _tones[0])
    _arc(hub, 2.4, 2.0, 5.2, 8, _tones[2])
    for i in 6:
        var a := TAU * i / 6.0
        var out := Vector3(cos(a), sin(a), 0)
        _beam(hub * (out * 3.6), hub * (out * 13.0), 1.1, _tones[1])
    for i in 9:
        var a := TAU * i / 9.0
        _box(_at(hub, cos(a) * 14.4, sin(a) * 14.4, 0, Vector3(0, 0, rad_to_deg(a) - 62.0)), Vector3(3.6, 3.0, 4.8), _tones[3])
    _beam(frame * Vector3(-9, 15, -3.2), frame * Vector3(24, 24, -3.2), 3.0, _tones[1])
    _beam(frame * Vector3(24, 24, -3.2), frame * Vector3(30, 0, -3.2), 3.4, _tones[2])
    _beam(frame * Vector3(24, 24, -3.2), frame * Vector3(17, 0, -3.2), 2.6, _tones[2])
    _box(_at(frame, 25, 22, -3.2), Vector3(12, 7, 7), _tones[0])
    _beam(frame * Vector3(25, 29, -3.2), frame * Vector3(8, 34, -3.2), 0.9, _tones[2])
    _beam(frame * Vector3(8, 34, -3.2), frame * Vector3(-7, 17, -3.2), 0.4, _tones[2])
    _mound(frame * Vector3(-9, 0, 4), 19.0, 7.0, _tones[1])


## 傾いた煙突と、流れる煙
func _scrap_stacks(at: float) -> void:
    var frame := _spot(at, 104.0)
    var lean := [Vector3(0, 0, 2), Vector3(0, 0, -5), Vector3(0, 0, 1)]
    var tall := [44.0, 33.0, 24.0]
    for i in 3:
        var place := _at(frame, [-9.0, 3.5, 13.0][i], 0, [0.0, 3.0, -2.0][i], lean[i])
        _drum(place, 3.3, 2.2, tall[i], 9, _tones[i])
        _drum(_at(place, 0, tall[i] * 0.93, 0), 2.7, 2.7, 1.4, 9, _tones[2])
        _drum(_at(place, 0, tall[i] * 0.60, 0), 2.95, 2.95, 1.1, 9, _tones[2])
    _box(_at(frame, 2, 0, 9), Vector3(36, 9, 10), _tones[1])
    _box(_at(frame, -8, 9, 9), Vector3(13, 5, 9), _tones[2])
    var puff := frame * Vector3(-10.5, 46, 0)
    for i in 4:
        var grow := 2.6 + 1.7 * i
        puff += frame.basis * Vector3(grow * 1.35, grow * 0.55, 0)
        _face(_circle(puff, grow, 8), _tones[2].lerp(_sky, 0.35 + 0.14 * i), false)


func _circle(center: Vector3, size: float, sides: int) -> Array:
    var side := center.cross(Vector3.UP).normalized() * size
    var ring := []
    for i in sides:
        var a := TAU * i / sides
        ring.append(center + side * cos(a) + Vector3.UP * size * 0.72 * sin(a))
    return ring


func _place_front(order: int) -> void:
    _disc(_pick(16.0, 26.0) * (1.0 if order % 2 else -1.0), 9.5, 7.5, _sky.lerp(area["glow"], 0.6))
    # 途切れながら続く防壁
    for i in 30:
        if i % 10 == 7:
            continue
        var frame := _spot(12.0 * i + 6.0, 134.0)
        var tall := _pick(13.0, 17.0)
        _box(frame, Vector3(28.6, tall, 7.0), _tones[1])
        _box(_at(frame, 0, tall, 0), Vector3(25.0, 2.2, 5.0), _tones[2])
        for x in [-9.0, 0.0, 9.0]:
            _box(_at(frame, x, 0, 4.4), Vector3(2.4, tall * 0.92, 3.0), _tones[0])
    _landmarks(order, ["_front_gun", "_front_dish", "_front_gate"])
    _between(16, 14.0, func(at: float, i: int) -> void:
        if i % 3 == 0:
            _front_bunker(_spot(at, _pick(80.0, 92.0), _pick(-18.0, 18.0)))
        elif i % 3 == 1:
            _front_tower(_spot(at, _pick(88.0, 100.0), _pick(-25.0, 25.0)))
        else:
            _mound(_spot(at, 90.0).origin, _pick(14.0, 20.0), _pick(5.0, 9.0), _tones[1], 0.2))
    for i in 22:
        _front_hedgehog(_spot(360.0 * i / 22.0 + _pick(-5.0, 5.0), _pick(56.0, 70.0), _pick(0.0, 90.0)), _pick(1.5, 2.3))


## 戦車を止める、鉄骨の組み物
func _front_hedgehog(frame: Transform3D, size: float) -> void:
    for way: Vector3 in [Vector3(1, 0.8, 0.5), Vector3(-1, 0.8, 0.5), Vector3(0, 0.8, -1.1)]:
        var reach := way * size
        var middle := Vector3(0, size * 0.8, 0)
        _beam(frame * (middle - reach), frame * (middle + reach), size * 0.24, _tones[2])


func _front_bunker(frame: Transform3D) -> void:
    _drum(_at(frame, 0, 0, 0, Vector3(0, 45, 0)), 12.0, 8.6, 6.0, 4, _tones[0])
    _box(_at(frame, 0, 2.7, 6.9), Vector3(8.4, 1.3, 1.6), _tones[2].darkened(0.35))
    _box(_at(frame, 0, 6.0, 0), Vector3(6.4, 2.0, 5.0), _tones[1])
    _beam(frame * Vector3(0, 7.0, 2.0), frame * Vector3(3.0, 8.6, 11.0), 0.8, _tones[2])


func _front_tower(frame: Transform3D) -> void:
    for x in [-1.0, 1.0]:
        for z in [-1.0, 1.0]:
            _beam(frame * Vector3(x * 3.8, 0, z * 3.8), frame * Vector3(x * 2.0, 19, z * 2.0), 0.7, _tones[2])
    for level in 3:
        var wide := 3.6 - level * 0.55
        _beam(frame * Vector3(-wide, 1.0 + 6.0 * level, 3.6 - level * 0.55), frame * Vector3(wide - 0.5, 7.0 + 6.0 * level, 3.0 - level * 0.55), 0.4, _tones[2])
    _box(_at(frame, 0, 19, 0), Vector3(7.4, 4.0, 7.4), _tones[0])
    _box(_at(frame, 0, 20.6, 3.8), Vector3(5.4, 1.2, 0.5), _tones[2].darkened(0.3))
    _box(_at(frame, 0, 23, 0), Vector3(8.6, 0.8, 8.6), _tones[1])
    _beam(frame * Vector3(2.4, 23, 0), frame * Vector3(2.4, 31, 0), 0.3, _tones[2])


## 空をにらんだまま止まった要塞砲
func _front_gun(at: float) -> void:
    var frame := _spot(at, 94.0, 52.0 if at < 180.0 else -52.0)
    _drum(frame, 17.0, 14.0, 6.0, 10, _tones[1])
    _drum(_at(frame, 0, 6, 0), 11.5, 10.5, 3.0, 10, _tones[2])
    _box(_at(frame, 0, 9, -1.5), Vector3(15, 9, 17), _tones[0])
    _box(_at(frame, 0, 11, 6.0, Vector3(-32, 0, 0)), Vector3(13, 7, 5), _tones[1])
    for x in [-3.4, 3.4]:
        var root := Vector3(x, 14, 5)
        var way := Vector3(0, 0.56, 0.83)
        _beam(frame * root, frame * (root + way * 17.0), 3.4, _tones[2])
        _beam(frame * (root + way * 17.0), frame * (root + way * 44.0), 2.1, _tones[2], 1.5)
        _beam(frame * (root + way * 42.0), frame * (root + way * 46.0), 2.6, _tones[1])
    _box(_at(frame, 0, 18, -4), Vector3(6, 3.2, 6), _tones[2])


## 傾いた電探の皿
func _front_dish(at: float) -> void:
    var frame := _spot(at, 98.0, _pick(-20.0, 20.0))
    _box(frame, Vector3(20, 9, 14), _tones[1])
    _box(_at(frame, 0, 9, 0), Vector3(11, 5, 9), _tones[0])
    _drum(_at(frame, 0, 14, 0), 3.0, 2.2, 9.0, 8, _tones[2])
    var face := _at(frame, 0, 29, 3, Vector3(62, 0, 14))
    _drum(face, 2.6, 15.0, 5.2, 14, _tones[0], false)
    _arc(face * Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 5.2, 0)), 14.2, 1.1, 0.9, 14, _tones[2])
    for i in 3:
        var a := TAU * i / 3.0
        _beam(face * Vector3(cos(a) * 12.5, 4.6, sin(a) * 12.5), face * Vector3(0, 14, 0), 0.45, _tones[2])
    _drum(_at(face, 0, 13.4, 0), 1.2, 1.2, 2.4, 6, _tones[3])


## 破られた門
func _front_gate(at: float) -> void:
    var frame := _spot(at, 106.0)
    for x in [-17.0, 17.0]:
        _box(_at(frame, x, 0, 0), Vector3(13, 33 if x < 0.0 else 26, 13), _tones[0])
        _box(_at(frame, x, 33 if x < 0.0 else 26, 0), Vector3(15, 3, 15), _tones[2])
        _box(_at(frame, x, 9, 6.8), Vector3(5, 12, 1.2), _tones[2])
    _box(_at(frame, -5, 25, 0, Vector3(0, 0, -7)), Vector3(16, 5, 8), _tones[1])
    _box(_at(frame, -9.5, 0, 5, Vector3(0, 24, 0)), Vector3(10, 21, 2.4), _tones[3])
    _box(_at(frame, 9.0, 0, 9, Vector3(-62, -14, 8)), Vector3(10, 20, 2.4), _tones[3])
    for i in 5:
        _box(_at(frame, -9.5 + 0.2 * i, 3.4 * i + 1.2, 6.6, Vector3(0, 24, 0)), Vector3(9.4, 0.9, 0.9), _tones[2])
    _mound(frame * Vector3(8, 0, 8), 11.0, 5.0, _tones[1])


func _place_works(order: int) -> void:
    # のこぎり屋根の工場が、奥まで続く
    for i in 24:
        var frame := _spot(15.0 * i, 136.0)
        var tall := _pick(13.0, 25.0)
        _box(frame, Vector3(35, tall, 12), _tones[1])
        for n in 4:
            var x := -13.2 + 8.8 * n
            _face([frame * Vector3(x - 4.4, tall, 6), frame * Vector3(x + 4.4, tall, 6), frame * Vector3(x + 4.4, tall + 5.4, 6)], _tones[2])
    _landmarks(order, ["_works_gantry", "_works_tower", "_works_coolers"])
    _between(16, 14.0, func(at: float, i: int) -> void:
        if i % 3 == 2:
            _works_silos(_spot(at, _pick(84.0, 94.0)))
        else:
            _works_hall(_spot(at, _pick(90.0, 100.0), _pick(-12.0, 12.0))))
    # 低い配管が、手前をつなぐ
    for i in 20:
        var a := _spot(18.0 * i, 70.0)
        var b := _spot(18.0 * (i + 1), 70.0)
        if i % 5 == 3:
            continue
        for y in [3.4, 4.9]:
            _beam(a * Vector3(0, y, 0), b * Vector3(0, y, 0), 0.85, _tones[0] if y > 4.0 else _tones[1])
        _box(a, Vector3(1.0, 5.6, 1.6), _tones[2])


func _works_hall(frame: Transform3D) -> void:
    var tall := _pick(14.0, 24.0)
    var wide := _pick(20.0, 27.0)
    _box(frame, Vector3(wide, tall, 14), _tones[0])
    _box(_at(frame, 0, tall, 0), Vector3(wide * 0.8, 2.4, 9), _tones[1])
    _box(_at(frame, 0, 0, 7.2), Vector3(8.0, 9.0, 0.5), _tones[2])
    for level in 2:
        _box(_at(frame, 0, tall * (0.62 + 0.17 * level), 7.1), Vector3(wide * 0.84, 1.1, 0.3),
            area["glow"] if (level + _rng.randi()) % 3 == 0 else _tones[2])
    for x in [-0.42, 0.42]:
        _box(_at(frame, wide * x, 0, 7.6), Vector3(1.3, tall, 1.0), _tones[1])
    _drum(_at(frame, wide * 0.3, tall, -3), 1.6, 1.3, _pick(7.0, 13.0), 8, _tones[2])


func _works_silos(frame: Transform3D) -> void:
    for i in 3:
        var tall := _pick(15.0, 21.0)
        var place := _at(frame, (i - 1) * 9.2, 0, _pick(-1.5, 1.5))
        _drum(place, 4.1, 4.1, tall, 10, _tones[0], false)
        _drum(_at(place, 0, tall, 0), 4.1, 1.0, 2.8, 10, _tones[1])
        _drum(_at(place, 0, tall * 0.55, 0), 4.3, 4.3, 0.7, 10, _tones[2])
    _beam(frame * Vector3(-14, 13, 5), frame * Vector3(14, 13, 5), 1.0, _tones[3])


## 門形のクレーンが、白い機体の殻を吊っている
func _works_gantry(at: float) -> void:
    var frame := _spot(at, 98.0, _pick(-14.0, 14.0))
    var legs: Color = _tones[3]
    for x in [-24.0, 24.0]:
        for z in [-6.0, 6.0]:
            _beam(frame * Vector3(x * 1.12, 0, z * 1.5), frame * Vector3(x, 39, z * 0.5), 2.3, legs)
        _beam(frame * Vector3(x * 1.06, 17, -5), frame * Vector3(x * 1.06, 17, 5), 1.2, _tones[2])
        _box(_at(frame, x * 1.12, 0, 0), Vector3(4.6, 2.2, 23), _tones[2])
    for z in [-3.0, 3.0]:
        _beam(frame * Vector3(-31, 40.5, z), frame * Vector3(31, 40.5, z), 2.8, legs)
    for i in 8:
        _beam(frame * Vector3(-28 + 7 * i, 39.2, 4.5), frame * Vector3(-21 + 7 * i, 42.0, 4.5), 0.5, _tones[2])
    _box(_at(frame, 5, 42, 0), Vector3(9, 3.6, 9), _tones[1])
    for x in [-3.0, 13.0]:
        _beam(frame * Vector3(5, 41, 0), frame * Vector3(x, 28, 0), 0.4, _tones[2])
    var shell := _at(frame, 5, 13, 0, Vector3(0, 0, 6))
    var white: Color = _tones[0].lightened(0.42)
    _drum(shell, 2.6, 8.0, 6.5, 9, white.darkened(0.22), false)
    _drum(_at(shell, 0, 6.5, 0), 8.0, 7.2, 4.6, 9, white, false)
    _drum(_at(shell, 0, 11.1, 0), 7.2, 2.4, 4.4, 9, white)
    _box(_at(shell, 0, 5.2, 7.2), Vector3(5.6, 1.6, 1.4), _tones[2])


## 組立塔と、左右の作業腕
func _works_tower(at: float) -> void:
    var frame := _spot(at, 100.0)
    _box(frame, Vector3(24, 10, 16), _tones[1])
    _box(_at(frame, 0, 10, 0), Vector3(12, 38, 11), _tones[0])
    for level in 5:
        _box(_at(frame, 0, 15 + 7 * level, 0.4), Vector3(14.6, 1.2, 13), _tones[2])
        _box(_at(frame, 0, 18.5 + 7 * level, 5.6), Vector3(5.5, 1.3, 0.4), area["glow"] if level % 2 else _tones[2])
    _drum(_at(frame, 0, 48, 0), 3.0, 1.2, 9.0, 8, _tones[1])
    for side in [-1.0, 1.0]:
        var root := Vector3(side * 6.0, 36.0 if side > 0.0 else 28.0, 2.0)
        var elbow := root + Vector3(side * 15.0, 6.0, 2.0)
        var tip := elbow + Vector3(side * 5.0, -14.0, 2.0)
        _beam(frame * root, frame * elbow, 2.4, _tones[3])
        _beam(frame * elbow, frame * tip, 1.8, _tones[1], 1.1)
        _drum(_at(frame, elbow.x, elbow.y - 1.6, elbow.z), 1.9, 1.9, 3.2, 8, _tones[2])


func _works_coolers(at: float) -> void:
    for i in 2:
        var place := _at(_spot(at, 106.0), -15.0 + 29.0 * i, 0, -6.0 * i)
        var tall: float = [38.0, 31.0][i]
        _drum(place, 12.5, 7.8, tall * 0.66, 14, _tones[0], false)
        _drum(_at(place, 0, tall * 0.66, 0), 7.8, 9.0, tall * 0.34, 14, _tones[0], false)
        _drum(_at(place, 0, tall * 0.965, 0), 9.3, 9.3, 1.5, 14, _tones[2], false)
        var puff := place * Vector3(0, tall + 3.0, 0)
        for n in 3:
            _face(_circle(puff, 6.0 + 2.6 * n, 9), _sky.lerp(area["glow"], 0.24 - 0.05 * n), false)
            puff += Vector3(0, 5.4, 0) + place.basis.x * (4.0 + n)
    _box(_at(_spot(at, 92.0), 0, 0, 0), Vector3(42, 7, 6), _tones[1])


func _place_skyway(order: int) -> void:
    _disc(_pick(18.0, 30.0) * (-1.0 if order % 2 else 1.0), 10.0, 6.0, _sky.lerp(area["glow"], 0.75))
    # 雲の上に頭だけ出た街
    for i in 34:
        var frame := _spot(360.0 * i / 34.0 + _pick(-3.0, 3.0), _pick(134.0, 146.0), _pick(-20.0, 20.0))
        var tall := _pick(14.0, 46.0)
        _box(frame, Vector3(_pick(7.0, 14.0), tall, 9), _tones[1])
        if i % 3 == 0:
            _beam(frame * Vector3(0, tall, 0), frame * Vector3(0, tall + 11, 0), 0.9, _tones[1])
    for i in 15:
        _bank(360.0 * i / 15.0 + _pick(-8.0, 8.0), 126.0, _pick(20.0, 34.0), _pick(6.0, 12.0))
    _landmarks(order, ["_sky_pylon", "_sky_junction", "_sky_turbine"])
    # 途切れた高架道路
    for i in 24:
        if i % 8 == 5:
            continue
        var a := _spot(15.0 * i, 94.0)
        var b := _spot(15.0 * (i + 1), 94.0)
        var cut := 0.55 if i % 8 == 4 else 1.0
        _deck(a * Vector3(0, 15, 0), (a * Vector3(0, 15, 0)).lerp(b * Vector3(0, 15, 0), cut), 9.0)
        _pier(a, 13.6)


## 層になった雲の土手
func _bank(at: float, away: float, wide: float, tall: float) -> void:
    var frame := _spot(at, away)
    var tone: Color = _sky.lerp(area["cloud"], 0.75)
    for i in 4:
        var x := (float(i) - 1.5) * wide * 0.36
        var lump: float = wide * [0.30, 0.42, 0.36, 0.24][i]
        var ring := []
        for n in 7:
            var a := PI * n / 6.0
            ring.append(frame * Vector3(x + cos(a) * lump, sin(a) * tall * [0.6, 1.0, 0.8, 0.5][i], float(i % 2)))
        _face(ring, tone.lightened(0.05 * (i % 2)), false)


func _deck(a: Vector3, b: Vector3, wide: float) -> void:
    var out := Vector3(a.x + b.x, 0, a.z + b.z).normalized() * wide * 0.5
    var low := Vector3(0, -2.2, 0)
    var rail := Vector3(0, 1.3, 0)
    _face([a - out + low, b - out + low, b - out + rail, a - out + rail], _tones[0])
    _face([a - out + low, b - out + low, b + out + low, a + out + low], _tones[2])
    _face([a + out, b + out, b + out + rail, a + out + rail], _tones[1])
    _face([b - out + low, b + out + low, b + out, b - out], _tones[2])
    for i in 2:
        var foot := a.lerp(b, 0.25 + 0.5 * i) - out
        _beam(foot + rail, foot + rail + Vector3(0, 5.5, 0), 0.32, _tones[2])
        _beam(foot + rail + Vector3(0, 5.5, 0), foot + rail + Vector3(0, 6.1, 0) + out * 0.45, 0.32, _tones[2])


func _pier(frame: Transform3D, tall: float) -> void:
    _box(frame, Vector3(3.2, tall - 2.4, 4.0), _tones[1])
    _box(_at(frame, 0, tall - 2.6, 0), Vector3(4.6, 2.0, 9.6), _tones[2])


## 斜張橋の塔。片側の路は落ちている
func _sky_pylon(at: float) -> void:
    var frame := _spot(at, 104.0, 30.0 if at < 180.0 else -30.0)
    for z in [-6.5, 6.5]:
        _beam(frame * Vector3(0, 0, z * 1.35), frame * Vector3(0, 30, z), 4.2, _tones[0], 3.6)
        _beam(frame * Vector3(0, 30, z), frame * Vector3(0, 61, z * 0.35), 3.6, _tones[0], 2.2)
    for y in [19.0, 42.0]:
        _beam(frame * Vector3(0, y, -6.6), frame * Vector3(0, y, 6.6), 2.8, _tones[1])
    _beam(frame * Vector3(-44, 20.5, 0), frame * Vector3(15, 20.5, 0), 3.0, _tones[1])
    _beam(frame * Vector3(15, 20.5, 0), frame * Vector3(27, 13, 0), 3.0, _tones[2])
    for i in 6:
        _beam(frame * Vector3(0, 58 - 3.4 * i, 0), frame * Vector3(-41 + 6.2 * i, 21.5, 0), 0.5, _tones[2])
        if i > 2:
            _beam(frame * Vector3(0, 58 - 3.4 * i, 0), frame * Vector3(33 - 6.0 * i, 21.5, 0), 0.5, _tones[2])


## 折り重なる分岐路と案内板
func _sky_junction(at: float) -> void:
    var frame := _spot(at, 108.0)
    for loop in 3:
        var y := 23.0 + 9.5 * loop
        var last := Vector3.ZERO
        for i in 9:
            var t := float(i) / 8.0
            var p := frame * Vector3(-30 + 60 * t, y + 9.0 * sin(t * PI) * (0.4 + 0.3 * loop), -14 + 30.0 * absf(t - 0.5) * (1 - loop))
            if i > 0 and not (loop == 1 and i == 6):
                _deck(last, p, 7.0)
            last = p
    for x in [-20.0, 0.0, 19.0]:
        _pier(_at(frame, x, 0, -6), 40.0 if x == 0.0 else 27.0)
    var board := _at(_spot(at + 5.0, 84.0), 0, 0, 0)
    for x in [-9.0, 9.0]:
        _beam(board * Vector3(x, 0, 0), board * Vector3(x, 24, 0), 1.0, _tones[2])
    _beam(board * Vector3(-9, 23, 0), board * Vector3(9, 23, 0), 0.9, _tones[2])
    _box(_at(board, -3.2, 18.5, 0.6), Vector3(9.4, 6.2, 0.5), _tones[0])
    _box(_at(board, 6.0, 19.6, 0.6, Vector3(0, 0, -9)), Vector3(5.0, 4.4, 0.5), _tones[3])


## 風車の列
func _sky_turbine(at: float) -> void:
    for i in 3:
        var frame := _spot(at - 13.0 + 11.5 * i, [112.0, 96.0, 122.0][i], _pick(-25.0, 25.0))
        var tall: float = [42.0, 50.0, 36.0][i]
        _drum(frame, 2.2, 1.2, tall, 8, _tones[0])
        _box(_at(frame, 0, tall - 0.6, -1.0), Vector3(2.6, 2.6, 6.4), _tones[1])
        var hub := _at(frame, 0, tall + 0.7, 2.8, Vector3(0, 0, _pick(0, 120)))
        _drum(hub * Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3.ZERO), 1.5, 0.6, 1.6, 7, _tones[2])
        for n in 3:
            if i == 1 and n == 2:
                _beam(hub.origin, hub * (Vector3(cos(TAU * n / 3.0), sin(TAU * n / 3.0), 0) * 8.0), 1.9, _tones[1])
                continue
            var out := Vector3(cos(TAU * n / 3.0), sin(TAU * n / 3.0), 0)
            var side := Vector3(-out.y, out.x, 0)
            _face([hub * (out * 1.0 - side * 0.5), hub * (out * 5.0 - side * 1.5), hub * (out * 21.0), hub * (out * 5.0 + side * 0.7)], _tones[0], false)


func _place_cathedral(order: int) -> void:
    _disc(_pick(31.0, 38.0) * (1.0 if order % 2 else -1.0), 6.0, 12.0, _sky.lerp(area["glow"], 0.45))
    for i in 26:
        var frame := _spot(360.0 * i / 26.0 + _pick(-3.0, 3.0), _pick(136.0, 146.0))
        var tall := _pick(12.0, 27.0)
        _box(frame, Vector3(_pick(9.0, 17.0), tall, 9), _tones[1])
        if i % 2:
            _drum(_at(frame, 0, tall, 0, Vector3(0, 45, 0)), 4.6, 0.1, _pick(10.0, 20.0), 4, _tones[1], false)
    _landmarks(order, ["_holy_front", "_holy_ribs", "_holy_belfry"])
    # 崩れた回廊
    for i in 30:
        var near := absf(fposmod(12.0 * i + 60.0, 120.0) - 60.0)
        if near < 13.0:
            continue
        var a := _spot(12.0 * i, 88.0)
        var b := _spot(12.0 * (i + 1), 88.0)
        var whole := i % 4 != 2
        _column(a, 17.0 if whole else _pick(7.0, 13.0))
        if whole and (i + 1) % 4 != 2 and absf(fposmod(12.0 * (i + 1) + 60.0, 120.0) - 60.0) >= 13.0:
            _pointed(a * Vector3(0, 17, 0), b * Vector3(0, 17, 0), 9.5, 1.7, _tones[0])
            _beam(a * Vector3(0, 28, 0), b * Vector3(0, 28, 0), 2.2, _tones[1])
            _beam(a * Vector3(0, 17, 0), a * Vector3(0, 29, 0), 1.9, _tones[0])
            _beam(b * Vector3(0, 17, 0), b * Vector3(0, 29, 0), 1.9, _tones[0])
    for i in 12:
        var frame := _spot(30.0 * i + _pick(-9.0, 9.0), _pick(58.0, 68.0), _pick(0.0, 90.0))
        if i % 3 == 0:
            _beam(frame * Vector3(-5, 1.0, 0), frame * Vector3(5, 1.4, 0), 2.4, _tones[0])
        else:
            _mound(frame.origin, _pick(3.0, 5.5), _pick(1.2, 2.6), _tones[1])


func _column(frame: Transform3D, tall: float) -> void:
    _box(frame, Vector3(4.2, 1.8, 4.2), _tones[1])
    _drum(_at(frame, 0, 1.8, 0), 1.55, 1.3, tall - 3.4, 8, _tones[0])
    if tall > 15.0:
        _drum(_at(frame, 0, tall - 1.6, 0), 1.3, 2.4, 1.6, 8, _tones[1])


## 2点をつなぐ、先のとがったアーチ
func _pointed(a: Vector3, b: Vector3, rise: float, thick: float, tone: Color) -> void:
    var top := (a + b) * 0.5 + Vector3(0, rise, 0)
    for ends: Array in [[a, top], [b, top]]:
        var last: Vector3 = ends[0]
        for i in range(1, 5):
            var t := i / 4.0
            var p: Vector3 = ends[0].lerp(ends[1], t)
            p.y = ends[0].y + rise * sin(t * PI * 0.5) * (0.82 + 0.18 * t)
            _beam(last, p, thick, tone)
            last = p


## 正面の大壁。円い窓から夕日が抜ける
func _holy_front(at: float) -> void:
    var frame := _spot(at, 104.0)
    for x in [-17.0, 17.0]:
        var tall := 44.0 if x < 0.0 else 31.0
        _box(_at(frame, x, 0, 0), Vector3(11, tall, 11), _tones[0])
        for level in 3:
            _box(_at(frame, x, tall * (0.27 + 0.27 * level), 0), Vector3(12.4, 1.2, 12.4), _tones[1])
            _box(_at(frame, x, tall * (0.31 + 0.27 * level), 5.7), Vector3(3.2, tall * 0.15, 0.5), _tones[2])
        if x < 0.0:
            _drum(_at(frame, x, tall, 0, Vector3(0, 45, 0)), 7.6, 0.2, 21.0, 4, _tones[1], false)
    var wall: Color = _tones[0]
    _box(_at(frame, 0, 0, -1), Vector3(24, 16, 7), wall)
    _box(_at(frame, -9.6, 16, -1), Vector3(4.6, 17, 7), wall)
    _box(_at(frame, 9.6, 16, -1), Vector3(4.6, 15, 7), wall)
    var rose := _at(frame, 0, 24.5, 1.4)
    _face(_ring(rose * Transform3D(Basis.IDENTITY, Vector3(0, 0, -2)), 8.2, 16), _sky.lerp(area["glow"], 0.75), false)
    _arc(rose, 6.9, 1.7, 3.0, 16, _tones[1])
    _arc(rose, 2.0, 0.6, 2.0, 8, _tones[2])
    for i in 8:
        var out := Vector3(cos(TAU * i / 8.0), sin(TAU * i / 8.0), 0)
        _beam(rose * (out * 2.4), rose * (out * 7.2), 0.6, _tones[2])
    _face([frame * Vector3(-12, 33, 0), frame * Vector3(2, 33, 0), frame * Vector3(-1, 42, 0)], _tones[1])
    _pointed(frame * Vector3(-5, 0, 3), frame * Vector3(5, 0, 3), 13.0, 1.8, _tones[1])
    _face([frame * Vector3(-4.4, 0, 2.8), frame * Vector3(4.4, 0, 2.8), frame * Vector3(3.2, 8, 2.8), frame * Vector3(0, 12.2, 2.8), frame * Vector3(-3.2, 8, 2.8)], _tones[2], false)


func _ring(frame: Transform3D, size: float, sides: int) -> Array:
    var ring := []
    for i in sides:
        ring.append(frame * (Vector3(cos(TAU * i / sides), sin(TAU * i / sides), 0) * size))
    return ring


## 屋根の落ちた身廊。骨だけが奥へ続く
func _holy_ribs(at: float) -> void:
    var frame := _spot(at, 92.0, 16.0 if at < 180.0 else -16.0)
    for i in 5:
        var z := -11.0 * i
        var a := frame * Vector3(-15, 0, z)
        var b := frame * Vector3(15, 0, z)
        for foot: Vector3 in [a, b]:
            _beam(foot, foot + Vector3(0, 24, 0), 2.6, _tones[0])
        if i == 2:
            _beam(a + Vector3(0, 24, 0), a + Vector3(0, 33, 0) + frame.basis.x * 5.0, 2.0, _tones[0], 1.0)
            continue
        _pointed(a + Vector3(0, 24, 0), b + Vector3(0, 24, 0), 17.0, 2.1, _tones[0])
    for x in [-19.0, 19.0]:
        for i in 4:
            _beam(frame * Vector3(x * 1.25, 0, -11.0 * i), frame * Vector3(x * 0.82, 23, -11.0 * i), 1.6, _tones[1])
    _mound(frame * Vector3(3, 0, 3), 9.0, 3.6, _tones[1])


## 傾いた鐘楼
func _holy_belfry(at: float) -> void:
    var frame := _at(_spot(at, 100.0, 24.0), 0, -1.0, 0, Vector3(0, 0, 5.0 if at < 180.0 else -5.0))
    _box(frame, Vector3(13, 30, 13), _tones[0])
    for level in 3:
        _box(_at(frame, 0, 9.0 * (level + 1), 0), Vector3(14.6, 1.4, 14.6), _tones[1])
    for x in [-5.0, 5.0]:
        for z in [-5.0, 5.0]:
            _beam(frame * Vector3(x, 30, z), frame * Vector3(x, 43, z), 2.0, _tones[0])
    _pointed(frame * Vector3(-5, 37, 5), frame * Vector3(5, 37, 5), 5.4, 1.2, _tones[1])
    _drum(_at(frame, 0, 34, 0), 3.4, 1.4, 5.0, 9, _tones[3])
    _beam(frame * Vector3(0, 39, 0), frame * Vector3(0, 43, 0), 0.6, _tones[2])
    _box(_at(frame, 0, 43, 0), Vector3(14, 1.6, 14), _tones[1])
    _drum(_at(frame, 0, 44.6, 0, Vector3(0, 45, 0)), 9.0, 0.3, 16.0, 4, _tones[1], false)
    _box(_at(frame, 16, 0, -3), Vector3(20, 13, 11), _tones[1])
    _mound(frame * Vector3(-9, 0, 6), 9.0, 4.4, _tones[1])


func _place_mist(order: int) -> void:
    _disc(_pick(6.0, 14.0) * (-1.0 if order % 2 else 1.0), 10.0, 9.0, _sky.lerp(area["glow"], 0.72))
    # 霧の奥の影
    for i in 44:
        var frame := _spot(360.0 * i / 44.0 + _pick(-3.0, 3.0), _pick(118.0, 146.0))
        var tall := _pick(20.0, 42.0)
        _beam(frame.origin, frame * Vector3(_pick(-3.0, 3.0), tall, 0), 2.0, _tones[1], 0.5)
        for n in 2:
            var y := tall * _pick(0.45, 0.85)
            _beam(frame * Vector3(0, y, 0), frame * Vector3(_pick(4.0, 8.0) * (1.0 if n else -1.0), y + _pick(2.0, 6.0), 0), 0.9, _tones[1], 0.3)
    _landmarks(order, ["_mist_elder", "_mist_fallen", "_mist_mast"])
    var last := Vector3.ZERO
    for i in 21:
        var at := 360.0 * i / 21.0 + _pick(-4.0, 4.0)
        if absf(fposmod(at + 60.0, 120.0) - 60.0) < 11.0:
            last = Vector3.ZERO
            continue
        var tip := _mist_tree(_spot(at, _pick(74.0, 98.0), _pick(-30.0, 30.0)), _pick(19.0, 33.0))
        if last != Vector3.ZERO and i % 2:
            _cable(last, tip)
        last = tip
    for i in 16:
        var frame := _spot(22.5 * i + _pick(-6.0, 6.0), _pick(56.0, 68.0))
        if i % 3 == 0:
            _mist_tree(frame, _pick(9.0, 14.0))
        else:
            _mound(frame.origin, _pick(3.0, 6.0), _pick(0.9, 2.0), _tones[1], 0.2)


## 枯れ木のように枝を伸ばした鉄塔。戻り値は、導線をかける所
func _mist_tree(frame: Transform3D, tall: float) -> Vector3:
    var bend := _pick(-0.10, 0.10) * tall
    var knee := frame * Vector3(bend, tall * 0.52, 0)
    var top := frame * Vector3(bend * 0.3, tall, 0)
    _beam(frame.origin, knee, tall * 0.085, _tones[2], tall * 0.058)
    _beam(knee, top, tall * 0.058, _tones[2], tall * 0.018)
    for i in 3:
        var a := TAU * i / 3.0
        _beam(frame * Vector3(cos(a) * tall * 0.13, 0, sin(a) * tall * 0.13), frame * Vector3(bend * 0.35, tall * 0.20, 0), tall * 0.032, _tones[2])
    var hang := top
    for i in 5:
        var t := 0.40 + 0.12 * i
        var root := frame.origin.lerp(knee, t / 0.52) if t < 0.52 else knee.lerp(top, (t - 0.52) / 0.48)
        var side := 1.0 if i % 2 else -1.0
        var reach := tall * _pick(0.20, 0.34) * (1.2 - t * 0.6)
        var elbow := root + frame.basis * Vector3(side * reach, reach * 0.22, _pick(-0.3, 0.3) * reach)
        var tip := elbow + frame.basis * Vector3(side * reach * 0.45, reach * _pick(0.45, 0.8), 0)
        _beam(root, elbow, tall * 0.032, _tones[2], tall * 0.022)
        _beam(elbow, tip, tall * 0.022, _tones[2], tall * 0.007)
        if i == 2:
            hang = elbow
        if i % 2 == 0:
            _box(Transform3D(frame.basis, elbow - Vector3(0, tall * 0.075, 0)), Vector3(tall * 0.022, tall * 0.075, tall * 0.022), _tones[3])
    return hang


func _cable(a: Vector3, b: Vector3) -> void:
    var sag := a.distance_to(b) * 0.16
    var last := a
    for i in range(1, 7):
        var t := i / 6.0
        var p := a.lerp(b, t) - Vector3(0, sag * 4.0 * t * (1.0 - t), 0)
        _beam(last, p, 0.24, _tones[2])
        last = p


## 森の主のような大鉄塔
func _mist_elder(at: float) -> void:
    var frame := _spot(at, 92.0)
    _mist_tree(frame, 58.0)
    _mist_tree(_at(frame, -8, 0, -7), 40.0)
    for i in 7:
        var a := PI * (i + 0.5) / 7.0
        _beam(frame * Vector3(0, 6, 0), frame * Vector3(cos(a) * 17.0, 0, sin(a) * 9.0), 2.2, _tones[2], 0.7)


## 倒れかけの送電塔
func _mist_fallen(at: float) -> void:
    var way := 1.0 if at < 180.0 else -1.0
    var frame := _at(_spot(at, 90.0), -12.0 * way, 0, 0, Vector3(0, 0, -33.0 * way))
    for x in [-1.0, 1.0]:
        for z in [-1.0, 1.0]:
            _beam(frame * Vector3(x * 4.6, -4, z * 4.6), frame * Vector3(x * 0.9, 46, z * 0.9), 0.95, _tones[2], 0.5)
    for level in 7:
        var wide := 4.4 - 0.52 * level
        var flip := 1.0 if level % 2 else -1.0
        for z in [-1.0, 1.0]:
            _beam(frame * Vector3(-wide * flip, 6.2 * level, z * wide), frame * Vector3((wide - 0.5) * flip, 6.2 * (level + 1), z * (wide - 0.5)), 0.5, _tones[2])
    for y in [26.0, 34.0, 42.0]:
        var reach: float = 15.0 - (y - 26.0) * 0.35
        for side in [-1.0, 1.0]:
            _beam(frame * Vector3(0, y, 0), frame * Vector3(side * reach, y + 1.0, 0), 1.2, _tones[2], 0.4)
            _box(_at(frame, side * reach * 0.92, y - 2.4, 0), Vector3(0.7, 2.8, 0.7), _tones[3])
    _mist_tree(_at(_spot(at, 96.0), 15.0 * way, 0, -4), 27.0)


## 並んで立つ細い塔と、張り渡した導線
func _mist_mast(at: float) -> void:
    var tips: Array[Vector3] = []
    for i in 4:
        var frame := _spot(at - 15.0 + 10.0 * i, 84.0 + 7.0 * (i % 2))
        var tall: float = [36.0, 48.0, 30.0, 41.0][i]
        _beam(frame.origin, frame * Vector3(0, tall, 0), 1.8, _tones[2], 0.7)
        for level in 3:
            var y := tall * (0.62 + 0.15 * level)
            var reach := 6.8 - 1.4 * level
            _beam(frame * Vector3(-reach, y, 0), frame * Vector3(reach, y, 0), 0.7, _tones[2])
            for side in [-1.0, 1.0]:
                _box(_at(frame, side * reach * 0.9, y - 1.7, 0), Vector3(0.6, 1.7, 0.6), _tones[3])
        tips.append(frame * Vector3(0, tall * 0.77, 0))
    for i in 3:
        _cable(tips[i], tips[i + 1])
