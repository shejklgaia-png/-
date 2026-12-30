extends Node3D
## ビットタラン戦の土煙、破片、踏みつけの衝撃波。見せるだけで、当たりは持たない(当たりは bittaran_battle.gd)。
## 描く物は、土煙・破片・衝撃波・ひびの4つだけ。何も出ていない時は隠す。
## 白い衝撃波は「今そこに当たる」踏みつけだけに出す。歩き、蹴り、なぎ払い、車体の落下は、土煙と破片だけ。
## 斬り返す目印の橙の脚を隠さないよう、土煙は低く、外へ流す。色に赤と橙は使わない。
const RENDER_ORDER = preload("res://scripts/render_order_policy.gd")
const SHAPES = preload("res://assets/bittaran_fx/dust.png")
const CRACKS = preload("res://assets/bittaran_fx/cracks.png")
const DUST_SHADER = preload("res://shaders/bittaran_dust.gdshader")
const WRECK_SHADER = preload("res://shaders/bittaran_wreck_smoke.gdshader")
const WAVE_SHADER = preload("res://shaders/bittaran_shockwave.gdshader")
const CRACK_SHADER = preload("res://shaders/bittaran_floor_crack.gdshader")
const LIT := Color("#f4ead8")           # 衝撃波の縁。土煙より明るくして、見分けられるようにする
const DUST_LIT := Color("#d9c5ad")
const MID := Color("#b7a18b")
const DARK := Color("#8b7665")
const STONES := [Color("#5a4a43"), Color("#6d5a50"), Color("#4d3f3a")]
const CORNER := 0.29         # 衝撃波の角の丸み。自機の体の半径と同じ
const PUFFS := 128
const CHIPS := 80
const CLOCK_SPAN := 16.0     # シェーダーの時計はこの秒数で回る。長く戦っても細かさが落ちない
const SWEEP_STEP := 0.60     # なぎ払いで、足先がこの距離を進むごとに土煙を置く
const CHIP_FALL := 19.0

## 床を打つ物の底の半分(m)。初めの値はビットタランの足の裏(bittaran_r5_visual の SOLE_LOW / SOLE_HIGH の2倍)。
## ほかのボスで使う時は、add_child の前に入れ直す。
var sole := Vector2(1.02, 1.04)
## 実際に当たる所の半分(m)。足の裏に、自機の体の半径0.29を足した大きさ。衝撃波はここで止まる。
var reach := Vector2(1.31, 1.33)
var corner := CORNER         # 衝撃波の角の丸み。上の2つと同じく、add_child の前に入れ直せる
var dust_sprite_mesh: QuadMesh          # 壊れた脚の煙(bittaran_leg_wreck.gd)が使う絵
var kicked_this_attack := false
var sweep_active := false
var stomped_this_attack := false
var r5_kick_release_toe := Vector3.INF

var _dust: MultiMeshInstance3D
var _dust_paint: ShaderMaterial
var _dust_ends: PackedFloat32Array      # 粒が消える時刻(下の _now)。0 は空き
var _next := 0
var _live := 0
var _now := 0.0
var _chips: MultiMeshInstance3D
var _bits: Array[Dictionary] = []       # 飛ぶ破片
var _slabs: Array[Dictionary] = []      # めくれた床板
var _wave: MeshInstance3D
var _wave_paint: ShaderMaterial
var _crack: MeshInstance3D
var _crack_paint: ShaderMaterial
var _wave_age := 9.0
var _dice := RandomNumberGenerator.new()
var _last_kind := ""
var _sweep_from := Vector3.INF
var _sweep_owed := 0.0


func _ready() -> void:
    physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
    top_level = true
    global_transform = Transform3D.IDENTITY
    _dice.randomize()
    _build_dust()
    _build_chips()
    _build_wave()
    var wreck := _paint(WRECK_SHADER, RENDER_ORDER.DEPTH_TESTED_EMISSIVE, {"shapes": SHAPES})
    dust_sprite_mesh = QuadMesh.new()
    dust_sprite_mesh.size = Vector2(0.9, 0.9)
    dust_sprite_mesh.material = wreck


func _paint(shader: Shader, order: int, values: Dictionary) -> ShaderMaterial:
    var paint := ShaderMaterial.new()
    paint.shader = shader
    paint.render_priority = order
    for key in values:
        paint.set_shader_parameter(key, values[key])
    return paint


func _show_node(node: GeometryInstance3D, title: String, bounds: AABB) -> void:
    node.name = title
    node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    node.custom_aabb = bounds
    node.visible = false
    add_child(node)


func _build_dust() -> void:
    _dust_paint = _paint(DUST_SHADER, RENDER_ORDER.DEPTH_TESTED_EMISSIVE, {"shapes": SHAPES, "lit": DUST_LIT, "mid": MID, "dark": DARK, "clock": 0.0})
    var card := QuadMesh.new()
    card.size = Vector2(2.0, 2.0)
    card.material = _dust_paint
    var many := MultiMesh.new()
    many.transform_format = MultiMesh.TRANSFORM_3D
    many.use_colors = true
    many.use_custom_data = true
    many.mesh = card
    many.instance_count = PUFFS
    _dust_ends.resize(PUFFS)
    for i in PUFFS:
        many.set_instance_custom_data(i, Color(0.0, 1.0, 0.0, 0.0))
    _dust = MultiMeshInstance3D.new()
    _dust.multimesh = many
    _show_node(_dust, "GroundDust", AABB(Vector3(-90, -5, -90), Vector3(180, 30, 180)))


func _build_chips() -> void:
    var stone := StandardMaterial3D.new()
    stone.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    stone.vertex_color_use_as_albedo = true
    stone.vertex_color_is_srgb = true
    var chip := PrismMesh.new()
    chip.size = Vector3(1.0, 0.7, 0.6)
    chip.material = stone
    var many := MultiMesh.new()
    many.transform_format = MultiMesh.TRANSFORM_3D
    many.use_colors = true
    many.mesh = chip
    many.instance_count = CHIPS
    many.visible_instance_count = 0
    _chips = MultiMeshInstance3D.new()
    _chips.multimesh = many
    _show_node(_chips, "GroundChips", AABB(Vector3(-90, -5, -90), Vector3(180, 30, 180)))


func _build_wave() -> void:
    const PARTS := 72
    var span := maxf(reach.x, reach.y) * 1.5
    var room := AABB(Vector3(-span, -1.0, -span), Vector3(span * 2.0, 3.0, span * 2.0))
    var spots := PackedVector3Array()
    var around := PackedVector2Array()
    var inner := PackedColorArray()
    var order := PackedInt32Array()
    for i in PARTS + 1:
        var u := float(i) / PARTS
        var edge := _rim(reach, corner, u)
        var start := _rim(sole, corner, u) * 0.96
        for high in 2:
            spots.append(Vector3(edge.x, 0.0, edge.y))
            around.append(Vector2(u, high))
            inner.append(Color(start.x / span * 0.5 + 0.5, start.y / span * 0.5 + 0.5, 0.0))
        if i < PARTS:
            var a := i * 2
            order.append_array([a, a + 1, a + 2, a + 2, a + 1, a + 3])
    var arrays := []
    arrays.resize(Mesh.ARRAY_MAX)
    arrays[Mesh.ARRAY_VERTEX] = spots
    arrays[Mesh.ARRAY_TEX_UV] = around
    arrays[Mesh.ARRAY_COLOR] = inner
    arrays[Mesh.ARRAY_INDEX] = order
    var band := ArrayMesh.new()
    band.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
    _wave_paint = _paint(WAVE_SHADER, RENDER_ORDER.DEPTH_TESTED_EMISSIVE, {"lit": LIT, "mid": MID, "span": span})
    band.surface_set_material(0, _wave_paint)
    _wave = MeshInstance3D.new()
    _wave.mesh = band
    _show_node(_wave, "StompShockwave", room)
    _crack_paint = _paint(CRACK_SHADER, RENDER_ORDER.PHYSICAL_TINTED_ARMOR, {"lines": CRACKS, "gap": Color("#120c0b"), "lip": Color("#7d6a5e")})
    var floor_card := PlaneMesh.new()
    floor_card.size = reach * 2.0
    floor_card.material = _crack_paint
    _crack = MeshInstance3D.new()
    _crack.mesh = floor_card
    _show_node(_crack, "StompCracks", room)


## 角の丸い四角の縁を、中心から見た向き u(0〜1)で取る。
static func _rim(half: Vector2, round_: float, u: float) -> Vector2:
    var corner := minf(round_, minf(half.x, half.y))
    var way := Vector2.from_angle(u * TAU)
    var near := 0.0
    var far := half.length()
    for i in 16:
        var t := (near + far) * 0.5
        var q := (way * t).abs() - (half - Vector2.ONE * corner)
        if q.max(Vector2.ZERO).length() + minf(maxf(q.x, q.y), 0.0) < corner:
            near = t
        else:
            far = t
    return way * near


func _puff(at: Vector3, speed: Vector3, rise: float, size: float, life: float, late: float = 0.0) -> void:
    var many := _dust.multimesh
    many.set_instance_transform(_next, Transform3D(Basis(), at))
    many.set_instance_color(_next, Color(speed.x, speed.y, speed.z, rise))
    many.set_instance_custom_data(_next, Color(fposmod(_now + late, CLOCK_SPAN), life, size, _dice.randf()))
    if _dust_ends[_next] <= 0.0:
        _live += 1
    _dust_ends[_next] = _now + late + life
    _next = (_next + 1) % PUFFS
    _dust.visible = true


func _chip(at: Vector3, speed: Vector3, size: float) -> void:
    if _bits.size() + _slabs.size() >= CHIPS:
        return
    _bits.append({"at": at, "speed": speed, "size": size, "age": 0.0, "turn": _dice.randf() * TAU,
        "axis": Vector3(_dice.randfn(), _dice.randfn(), _dice.randfn() + 0.01).normalized(), "tone": STONES[_dice.randi() % 3]})


## 踏みつけ。foot は足の裏の向きと中心、drift は足が落ちてきた側へ当たる範囲が広い分。
func emit_stomp(foot: Transform3D, drift: Vector3 = Vector3.ZERO) -> void:
    var turn := Basis(Vector3.UP, foot.basis.get_euler().y)
    var middle := Vector3(foot.origin.x, 0.0, foot.origin.z)
    var lean: Vector3 = turn.inverse() * Vector3(drift.x, 0.0, drift.z)
    _wave.global_transform = Transform3D(turn, middle)
    _wave_paint.set_shader_parameter("drift", Vector2(lean.x, lean.z))
    _crack.global_transform = Transform3D(turn, middle + Vector3.UP * 0.012)
    _wave_age = 0.0
    _wave_paint.set_shader_parameter("age", 0.0)
    _crack_paint.set_shader_parameter("age", 0.0)
    _wave.visible = true
    _crack.visible = true
    for i in 20:
        var edge := _rim(sole, corner, (i + _dice.randf() * 0.7) / 20.0)
        var way: Vector3 = turn * Vector3(edge.x, 0.0, edge.y)
        _puff(middle + way + Vector3.UP * 0.12, way.normalized() * _dice.randf_range(1.4, 3.8), 0.2,
            _dice.randf_range(0.26, 0.52), _dice.randf_range(0.40, 0.85), _dice.randf_range(0.0, 0.04))
    for i in 26:
        var edge := _rim(sole, corner, _dice.randf())
        var way: Vector3 = turn * Vector3(edge.x, 0.0, edge.y)
        _chip(middle + way + Vector3.UP * 0.08, way.normalized() * _dice.randf_range(0.8, 3.4)
            + Vector3.UP * _dice.randf_range(2.4, 6.0), _dice.randf_range(0.09, 0.24))
    for i in 13:
        if _bits.size() + _slabs.size() >= CHIPS:
            break
        var edge := _rim(reach * 0.93, corner, (i + _dice.randf() * 0.5) / 13.0)
        var way: Vector3 = turn * Vector3(edge.x, 0.0, edge.y)
        _slabs.append({"at": middle + way, "out": way.normalized(), "size": _dice.randf_range(0.30, 0.50),
            "lift": _dice.randf_range(0.45, 0.85), "age": 0.0, "tone": STONES[_dice.randi() % 3]})


## 足が床に着いた。half は足の裏の半分。
func emit_footstep(point: Vector3, half: Vector2 = Vector2(0.9, 0.9), weight: float = 1.0) -> void:
    var middle := Vector3(point.x, 0.0, point.z)
    for i in 9:
        var edge := _rim(half, 0.25, (i + _dice.randf() * 0.7) / 9.0)
        var way := Vector3(edge.x, 0.0, edge.y)
        _puff(middle + way + Vector3.UP * 0.08, way.normalized() * _dice.randf_range(0.7, 1.9) * weight, 0.12,
            _dice.randf_range(0.26, 0.46) * weight, _dice.randf_range(0.36, 0.66))
    for i in 4:
        var way := Vector3.FORWARD.rotated(Vector3.UP, _dice.randf() * TAU)
        _chip(middle + way * half.x + Vector3.UP * 0.05, way * _dice.randf_range(0.5, 1.6) + Vector3.UP * _dice.randf_range(1.2, 2.6),
            _dice.randf_range(0.05, 0.10))


## 車体が床へ落ちた。half は車体の縁より少し外。
func emit_body_fall(point: Vector3, half: Vector2, weight: float = 1.0) -> void:
    var middle := Vector3(point.x, 0.0, point.z)
    var count := roundi(lerpf(20.0, 54.0, weight))
    for i in count:
        var edge := _rim(half, minf(half.x, half.y) * 0.6, (i + _dice.randf() * 0.8) / count)
        var way := Vector3(edge.x, 0.0, edge.y)
        _puff(middle + way * _dice.randf_range(0.72, 1.0) + Vector3.UP * 0.18, way.normalized() * _dice.randf_range(1.6, 7.5) * weight,
            _dice.randf_range(0.15, 0.45), _dice.randf_range(0.50, 1.05) * lerpf(0.7, 1.0, weight), _dice.randf_range(0.65, 1.25), _dice.randf_range(0.0, 0.07))
    for i in roundi(30.0 * weight):
        var edge := _rim(half, minf(half.x, half.y) * 0.6, _dice.randf())
        var way := Vector3(edge.x, 0.0, edge.y)
        _chip(middle + way * 0.95 + Vector3.UP * 0.08, way.normalized() * _dice.randf_range(1.0, 4.4)
            + Vector3.UP * _dice.randf_range(2.2, 5.4), _dice.randf_range(0.08, 0.24))


## 蹴り。足が床を離れた所から、蹴った向きへ土を飛ばす。
func emit_kick(point: Vector3, outward: Vector3) -> void:
    var way := Vector3(outward.x, 0.0, outward.z)
    way = way.normalized() if way.length_squared() > 0.000001 else Vector3.FORWARD
    var side := way.cross(Vector3.UP)
    var from := Vector3(point.x, 0.0, point.z)
    for i in 24:
        var off := _dice.randf_range(-1.0, 1.0)
        _puff(from + side * off * 0.7 + Vector3.UP * 0.12, (way * _dice.randf_range(3.0, 19.0) + side * off * 2.6), _dice.randf_range(0.1, 0.4),
            _dice.randf_range(0.24, 0.50), _dice.randf_range(0.32, 0.70), _dice.randf_range(0.0, 0.05))
    for i in 18:
        var off := _dice.randf_range(-1.0, 1.0)
        _chip(from + side * off * 0.6 + Vector3.UP * 0.08, way * _dice.randf_range(3.0, 9.0) + side * off * 1.6
            + Vector3.UP * _dice.randf_range(1.6, 4.2), _dice.randf_range(0.07, 0.18))


## なぎ払い。前のコマから今までに足先が通った所へ、同じ間をあけて土煙を置く。
func _trace_sweep(point: Vector3) -> void:
    var at := Vector3(point.x, 0.0, point.z)
    if not sweep_active or not _sweep_from.is_finite():
        sweep_active = true
        _sweep_from = at
        _sweep_owed = SWEEP_STEP
    var path := at - _sweep_from
    var length := path.length()
    var way := path / length if length > 0.001 else Vector3.ZERO
    _sweep_owed += length
    while _sweep_owed >= SWEEP_STEP:
        _sweep_owed -= SWEEP_STEP
        var spot := at - way * minf(_sweep_owed, length)
        for i in 2:
            var stray := Vector3(_dice.randf_range(-0.45, 0.45), 0.0, _dice.randf_range(-0.45, 0.45))
            _puff(spot + stray + Vector3.UP * 0.10, way * _dice.randf_range(1.0, 5.0) + stray * 1.6, _dice.randf_range(0.1, 0.4),
                _dice.randf_range(0.34, 0.74) if i == 0 else _dice.randf_range(0.20, 0.40), _dice.randf_range(0.34, 0.78))
        _chip(spot + Vector3.UP * 0.08, way * _dice.randf_range(2.0, 7.0) + Vector3.UP * _dice.randf_range(1.6, 4.0), _dice.randf_range(0.07, 0.17))
    _sweep_from = at


func _end_sweep() -> void:
    sweep_active = false
    _sweep_from = Vector3.INF
    _sweep_owed = 0.0


## 古い機体の表示へ落ちた時の入口。今の土煙は、足先の通り道を先に焼いておく必要がない。
func configure_prebaked_sweeps(_tracks: Dictionary, _owner: Node3D) -> void:
    pass


## 毎コマ、攻撃の様子を受け取る。踏みつけは、着地した時に emit_stomp が直接呼ばれる。
func advance_attack(frame: Dictionary, point: Vector3, previous_point: Vector3, _delta: float,
        foot_grounded: bool = false, player_direction: Vector3 = Vector3.ZERO) -> void:
    var kind := str(frame.get("kind", ""))
    if kind != _last_kind or frame.is_empty():
        _end_sweep()
        kicked_this_attack = false
        stomped_this_attack = false
        r5_kick_release_toe = Vector3.INF
        _last_kind = kind
    if frame.is_empty():
        return
    if kind == "kick" and foot_grounded and not kicked_this_attack:
        # 足が床を離れた所を覚え、足先が動いた向きへ飛ばす。
        if not r5_kick_release_toe.is_finite():
            r5_kick_release_toe = point if frame.has("r5") else previous_point
            if frame.has("r5"):
                return
        var gone := point - r5_kick_release_toe
        gone.y = 0.0
        if gone.length_squared() < 0.0004:
            if frame.has("r5"):
                return
            gone = player_direction
        emit_kick(r5_kick_release_toe, gone)
        kicked_this_attack = true
    elif kind == "sweep":
        if foot_grounded and str(frame.get("phase", "strike")) == "strike" and bool(
                frame.get("sweep_fx_window", frame.get("hit_window", false))):
            _trace_sweep(point)
        else:
            _end_sweep()


func reset() -> void:
    _end_sweep()
    kicked_this_attack = false
    stomped_this_attack = false
    r5_kick_release_toe = Vector3.INF
    _last_kind = ""
    _bits.clear()
    _slabs.clear()
    _draw_chips()
    for i in PUFFS:
        _empty(i)
    _dust.visible = false
    _wave_age = 9.0
    _wave.visible = false
    _crack.visible = false


func _empty(i: int) -> void:
    if _dust_ends[i] > 0.0:
        _dust_ends[i] = 0.0
        _live -= 1
        _dust.multimesh.set_instance_custom_data(i, Color(0.0, 1.0, 0.0, 0.0))


func _process(delta: float) -> void:
    _now += delta
    if _live > 0:
        _dust_paint.set_shader_parameter("clock", fposmod(_now, CLOCK_SPAN))
        for i in PUFFS:
            if _dust_ends[i] > 0.0 and _dust_ends[i] <= _now:
                _empty(i)
    elif _dust.visible:
        _dust.visible = false
    if _crack.visible:
        _wave_age += delta
        _wave_paint.set_shader_parameter("age", _wave_age)
        _crack_paint.set_shader_parameter("age", _wave_age)
        _wave.visible = _wave_age < 0.45
        _crack.visible = _wave_age < 2.1
    if not _bits.is_empty() or not _slabs.is_empty():
        _move_chips(delta)
        _draw_chips()


func _move_chips(delta: float) -> void:
    for i in range(_bits.size() - 1, -1, -1):
        var bit := _bits[i]
        bit["age"] += delta
        if bit["age"] >= 1.0:
            _bits.remove_at(i)
            continue
        var speed: Vector3 = bit["speed"] + Vector3.DOWN * CHIP_FALL * delta
        var at: Vector3 = bit["at"] + speed * delta
        if at.y < 0.03 and speed.y < 0.0:
            at.y = 0.03
            speed = Vector3(speed.x * 0.35, -speed.y * 0.2, speed.z * 0.35)
        bit["speed"] = speed
        bit["at"] = at
    for i in range(_slabs.size() - 1, -1, -1):
        _slabs[i]["age"] += delta
        if _slabs[i]["age"] >= 1.9:
            _slabs.remove_at(i)


func _draw_chips() -> void:
    var many := _chips.multimesh
    var n := 0
    for bit in _bits:
        var age: float = bit["age"]
        var size: float = bit["size"] * clampf((1.0 - age) / 0.25, 0.01, 1.0)
        many.set_instance_transform(n, Transform3D(Basis(bit["axis"], bit["turn"] + age * 9.0).scaled(Vector3.ONE * size), bit["at"]))
        many.set_instance_color(n, bit["tone"])
        n += 1
    for slab in _slabs:
        var age: float = slab["age"]
        var up := (1.0 - pow(1.0 - clampf(age / 0.10, 0.0, 1.0), 3.0)) * (1.0 - smoothstep(1.2, 1.9, age))
        var out: Vector3 = slab["out"]
        var size: float = slab["size"]
        var tilt := Basis(out.cross(Vector3.UP), up * float(slab["lift"])) * Basis(Vector3.UP, atan2(out.x, out.z))
        many.set_instance_transform(n, Transform3D(tilt * Basis.from_scale(Vector3(size * 1.5, 0.16, size * 1.3) * maxf(up, 0.01)),
            slab["at"] + Vector3.UP * 0.10 * up))
        many.set_instance_color(n, slab["tone"])
        n += 1
    many.visible_instance_count = n
    _chips.visible = n > 0
