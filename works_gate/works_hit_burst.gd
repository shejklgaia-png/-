extends Node3D
## 白色工廠の、剣の当たり。白〜淡い黄の硬い破片、装甲の欠片、斬れ目の光。白い装甲の上でも見えるよう、暗い縁を付ける。
## 出る時、所、続く長さ、広がりは hit_burst.gd と同じ。形は初めに作り置き、当たった時は向きと時間だけを渡す。
const RENDER_ORDER := preload("res://scripts/render_order_policy.gd")
const PAINT := preload("res://works_gate/works_hit.gdshader")
const DURATION := 0.380
const FRONT_OFFSET := 0.06
const KINDS := 5
const INK := Color("#1a2430")
const LIGHT := [Color("#fffef6"), Color("#fff6dc"), Color("#f0dca0")]
const ARMOR := [Color("#dfe3e6"), Color("#9aa4aa"), Color("#4a525a")]

var view_camera: Camera3D
var target_node: Node3D
var origin := Vector3.ZERO
var elapsed := DURATION
var _paint: ShaderMaterial
var _shapes: Array[ArrayMesh] = []
var _drawn: MeshInstance3D
var _axis := Vector2(0.91, 0.42)
var _dice := RandomNumberGenerator.new()


func _ready() -> void:
    _paint = ShaderMaterial.new()
    _paint.shader = PAINT
    _paint.render_priority = RENDER_ORDER.HIT_SPARKS
    for i in KINDS:
        _shapes.append(_make(41 + i * 13))
    _drawn = MeshInstance3D.new()
    _drawn.name = "WorksHitShards"
    _drawn.top_level = true
    _drawn.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
    _drawn.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    _drawn.material_override = _paint
    _drawn.custom_aabb = AABB(Vector3.ONE * -3.0, Vector3.ONE * 6.0)
    _drawn.visible = false
    _drawn.set_meta(&"works_warm", _shapes[0])
    add_child(_drawn)
    _dice.randomize()


func _make(seed_value: int) -> ArrayMesh:
    var dice := RandomNumberGenerator.new()
    dice.seed = seed_value
    var kit := SurfaceTool.new()
    kit.begin(Mesh.PRIMITIVE_TRIANGLES)
    kit.set_custom_format(0, SurfaceTool.CUSTOM_RGBA_FLOAT)
    kit.set_custom_format(1, SurfaceTool.CUSTOM_RGBA_FLOAT)
    # にじむ光と、広がる輪(1枚の四角。中の形は陰影の側で描く)
    for glow: Array in [[0.80, 0.16, 4.0, Color("#ffe9b8")], [0.62, 0.24, 5.0, Color("#fff6dc")]]:
        kit.set_custom(0, Color(1.0, 0.0, 0.0, glow[1]))
        kit.set_custom(1, Color(glow[0], 0.0, 0.0, glow[2]))
        for p: Vector2 in [Vector2(-1, -1), Vector2(1, 1), Vector2(1, -1), Vector2(-1, -1), Vector2(-1, 1), Vector2(1, 1)]:
            kit.set_uv(p * 0.5 + Vector2(0.5, 0.5))
            _point(kit, Vector3(p.x, p.y, 0.0), glow[3], 0.0)
    kit.set_uv(Vector2(0.5, 0.5))
    # 斬れ目: 刃の向きに長い1本と、そこから分かれる短い3本
    for i in 4:
        var way := Vector2.RIGHT.rotated(0.0 if i == 0 else dice.randf_range(-0.55, 0.55) + (PI if i == 2 else 0.0))
        kit.set_custom(0, Color(way.x, way.y, 0.0 if i == 0 else dice.randf_range(0.25, 0.45), 0.13 if i == 0 else 0.20))
        var size := Vector2(0.088, 1.25) if i == 0 else Vector2(0.050, dice.randf_range(0.34, 0.58))
        _lens(kit, size, 2.0, 1.55, INK, 0.0)
        _lens(kit, size, 2.0, 1.0, LIGHT[0], 1.0)
    for i in 26:
        var armor := i >= 18
        var angle := dice.randf_range(-1.65, 1.65)
        if i % 4 == 0:
            angle = dice.randf_range(-PI, PI)
        elif i % 7 == 0:
            angle += PI
        var way := Vector2.RIGHT.rotated(angle)
        kit.set_custom(0, Color(way.x, way.y, dice.randf_range(1.27, 3.47) * (0.62 if armor else 1.0), dice.randf_range(0.18, DURATION) if not armor else dice.randf_range(0.28, DURATION)))
        var wide := dice.randf_range(0.034, 0.060) if not armor else dice.randf_range(0.036, 0.066)
        var tall := dice.randf_range(0.15, 0.36) if not armor else wide * dice.randf_range(0.8, 1.5)
        kit.set_custom(1, Color(wide, tall, dice.randf_range(0.63, 1.63) * (2.2 if armor else 1.0), 1.0 if armor else 0.0))
        _shard(kit, LIGHT if not armor else ARMOR, dice.randi() % 2, 0.011 / wide, 0.011 / tall)
    # 当たった所の小さな光
    kit.set_custom(0, Color(1.0, 0.0, 0.0, 0.075))
    kit.set_custom(1, Color(0.115, 0.0, 0.0, 3.0))
    for layer: Array in [[1.0, LIGHT[2], 2.0], [0.62, LIGHT[0], 3.0]]:
        for i in 6:
            for a: float in [-1.0, i + 1.0, float(i)]:
                _point(kit, Vector3.ZERO if a < 0.0 else Vector3(cos(TAU * a / 6.0), sin(TAU * a / 6.0), 0.0) * float(layer[0]), layer[1], layer[2])
    return kit.commit()


func _point(kit: SurfaceTool, at: Vector3, tone: Color, front: float) -> void:
    kit.set_color(tone)
    kit.add_vertex(Vector3(at.x, at.y, at.z + front))


func _lens(kit: SurfaceTool, size: Vector2, kind: float, grow: float, tone: Color, front: float) -> void:
    kit.set_custom(1, Color(size.x * grow + (0.012 if grow > 1.0 else 0.0), size.y * (1.0 + (grow - 1.0) * 0.12), 0.0, kind))
    for p: Vector2 in [Vector2(0, -0.5), Vector2(-0.5, 0.05), Vector2(0.5, 0.05), Vector2(-0.5, 0.05), Vector2(0, 0.5), Vector2(0.5, 0.05)]:
        _point(kit, Vector3(p.x, p.y, 0.0), tone, front)


## 両端のとがった四角の柱。前から見える4面と、暗い縁(ひと回り大きい裏の形)
func _shard(kit: SurfaceTool, tones: Array, turn: int, ink_x: float, ink_y: float) -> void:
    var head := Vector3(0.0, 0.5, 0.0)
    var tail := Vector3(0.0, -0.5, 0.0)
    var left := Vector3(-0.5, 0.12, 0.0)
    var right := Vector3(0.5, 0.12, 0.0)
    var ridge := Vector3(0.08, 0.10, 0.5)
    for v: Vector3 in [tail, left, right, left, head, right]:
        _point(kit, Vector3(v.x * (1.0 + ink_x * 2.0), v.y * (1.0 + ink_y * 2.0), -0.2), INK, 0.0)
    var faces := [[tail, left, ridge, tones[1]], [left, head, ridge, tones[0]], [head, right, ridge, tones[(1 + turn) % 3]], [right, tail, ridge, tones[2]]]
    for f: Array in faces:
        for k in 3:
            _point(kit, f[k], f[3], 0.0)


func start_burst(world_hit: Vector3, blade_sweep: Vector3) -> void:
    origin = world_hit
    elapsed = 0.0
    var right := view_camera.global_basis.x if view_camera != null else Vector3.RIGHT
    var up := view_camera.global_basis.y if view_camera != null else Vector3.UP
    _axis = Vector2(blade_sweep.dot(right), blade_sweep.dot(up))
    _axis = _axis.normalized() if _axis.length_squared() > 0.00001 else Vector2(0.91, 0.42)
    _paint.set_shader_parameter("down", Vector2(0.0, -1.0).rotated(-_axis.angle()))
    _drawn.mesh = _shapes[_dice.randi() % KINDS]
    _place()


func advance(delta: float) -> void:
    if elapsed >= DURATION:
        return
    elapsed = minf(DURATION, elapsed + delta)
    _place()


func _place() -> void:
    _drawn.visible = elapsed < DURATION and view_camera != null and not view_camera.is_position_behind(origin)
    if not _drawn.visible:
        return
    # 画面での大きさは、元の火花と同じ決め方(当たった所の遠さで決まり、上限と下限がある)
    var tall := maxf(view_camera.unproject_position(origin + Vector3.UP).distance_to(view_camera.unproject_position(origin - Vector3.UP)), 1.0)
    var size := clampf(tall / 300.0, 0.66, 1.55) * 300.0 / tall
    var look := view_camera.global_basis.orthonormalized()
    var turn := Basis(look.z, _axis.angle()) * look
    _drawn.global_transform = Transform3D(turn.scaled(Vector3.ONE * size), origin + look.z * FRONT_OFFSET)
    _paint.set_shader_parameter("age", elapsed)
