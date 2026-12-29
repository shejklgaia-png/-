extends Node3D
## レールガンの光線、溜めの球、床の着弾の見た目。撃つ時、向き、太さ、当たりは bittaran_railgun.gd のまま。
## 元の部品(光線の筒、球)の形と材質を差し替え、足りない物(吸い込む筋、床の飛沫)だけを足す。
const BEAM := preload("res://works_gate/works_beam.gdshader")
const BITS := preload("res://works_gate/works_beam_bits.gdshader")
const RENDER_ORDER := preload("res://scripts/render_order_policy.gd")

var _gun: Node3D
var _pull: MeshInstance3D
var _splash: MeshInstance3D


static func dress(gun: Node3D) -> void:
    if gun == null:
        return
    _fit(load("res://works_gate/works_railgun_look.gd").new(), gun)


static func _fit(look: Node3D, gun: Node3D) -> void:
    look.name = "WorksRailgunLook"
    look.set("_gun", gun)
    look.process_priority = 60
    gun.add_child(look)


func _ready() -> void:
    set_meta(&"sera_no_view_edges", true)
    var fx: Node3D = _gun.get("energy_fx")
    var length := float(_gun.get("beam_local_length"))
    _swap(_gun.get("inner_beam"), _rod(0.20, 12, 40), 0, length)
    _swap(_gun.get("outer_beam"), _rod(0.35, 16, 1), 1, length)
    _swap(fx.get("beam_flow"), _bands(3, 90), 2, length)
    _swap(_gun.get("muzzle_flash"), _ball(20, 10), 3, 1.0)
    _pull = _bits(0, 34)
    (fx as Node3D).add_child(_pull)
    _splash = _bits(1, 48)
    _splash.top_level = true
    add_child(_splash)


func _ball(sides: int, rings: int) -> Mesh:
    var ball := SphereMesh.new()
    ball.radius = 0.58
    ball.height = 1.16
    ball.radial_segments = sides
    ball.rings = rings
    return ball


func _swap(part: MeshInstance3D, shape: Mesh, kind: int, length: float) -> void:
    var paint := ShaderMaterial.new()
    paint.shader = BEAM
    paint.set_shader_parameter("part", kind)
    paint.set_shader_parameter("span", length)
    paint.render_priority = RENDER_ORDER.DEPTH_TESTED_EMISSIVE
    part.mesh = shape
    part.material_override = paint
    part.extra_cull_margin = 1.0
    part.sorting_offset = [4.0, 0.0, 6.0, 0.0][kind]      # 外側→白い芯→巻き付く帯の順に描く


## 長さ1(-0.5〜0.5)の筒。UV.y は撃った口からの割合
func _rod(wide: float, sides: int, rings: int) -> ArrayMesh:
    var spots := PackedVector3Array()
    var outward := PackedVector3Array()
    var around := PackedVector2Array()
    var order := PackedInt32Array()
    for r in rings + 1:
        for i in sides + 1:
            var a := TAU * i / sides
            var out := Vector3(cos(a), 0.0, sin(a))
            spots.append(out * wide + Vector3.UP * (float(r) / rings - 0.5))
            outward.append(out)
            around.append(Vector2(float(i) / sides, float(r) / rings))
            if r < rings and i < sides:
                var k := r * (sides + 1) + i
                order.append_array([k, k + 1, k + sides + 1, k + 1, k + sides + 2, k + sides + 1])
    return _pack(spots, outward, around, order)


## 巻き付く帯。形は陰影の側で巻くので、ここでは番号と進んだ割合だけを持たせる。前半の濃い所へ段を多く割く
func _bands(count: int, steps: int) -> ArrayMesh:
    var spots := PackedVector3Array()
    var outward := PackedVector3Array()
    var around := PackedVector2Array()
    var order := PackedInt32Array()
    for b in count:
        var first := spots.size()
        for s in steps + 1:
            var f := pow(float(s) / steps, 1.6)
            for side: float in [0.0, 0.5]:
                spots.append(Vector3(0.0, f - 0.5, 0.0))
                outward.append(Vector3.RIGHT)
                around.append(Vector2(b + side, f))
            if s < steps:
                var k := first + s * 2
                order.append_array([k, k + 2, k + 1, k + 1, k + 2, k + 3])
    # 帯は両側から見えるので、裏向きの面も入れる
    var back := PackedInt32Array()
    for i in range(0, order.size(), 3):
        back.append_array([order[i], order[i + 2], order[i + 1]])
    order.append_array(back)
    return _pack(spots, outward, around, order)


func _pack(spots: PackedVector3Array, outward: PackedVector3Array, around: PackedVector2Array, order: PackedInt32Array) -> ArrayMesh:
    var data := []
    data.resize(Mesh.ARRAY_MAX)
    data[Mesh.ARRAY_VERTEX] = spots
    data[Mesh.ARRAY_NORMAL] = outward
    data[Mesh.ARRAY_TEX_UV] = around
    data[Mesh.ARRAY_INDEX] = order
    var shape := ArrayMesh.new()
    shape.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data)
    return shape


func _bits(mode: int, count: int) -> MeshInstance3D:
    var dice := RandomNumberGenerator.new()
    dice.seed = 83 + mode
    var kit := SurfaceTool.new()
    kit.begin(Mesh.PRIMITIVE_TRIANGLES)
    kit.set_custom_format(0, SurfaceTool.CUSTOM_RGBA_FLOAT)
    var tones := [Color("#f6fcff"), Color("#94e4ff"), Color("#fff6dc")] if mode == 1 else [Color("#f6fcff"), Color("#94e4ff"), Color("#3f9dff")]
    for i in count:
        var way := Vector3(dice.randfn(), dice.randfn(), dice.randfn()).normalized()
        if mode == 1:
            way = Vector3(dice.randf_range(-0.8, 0.8), dice.randf_range(0.35, 1.0), dice.randf_range(-0.8, 0.8)) * dice.randf_range(0.6, 1.0)
        kit.set_custom(0, Color(way.x, way.y, way.z, dice.randf()))
        kit.set_color(tones[dice.randi() % 3])
        kit.set_uv(Vector2(dice.randf_range(0.018, 0.034), dice.randf_range(0.26, 0.52)) if mode == 0 else Vector2(dice.randf_range(0.05, 0.12), dice.randf_range(0.25, 0.60)))
        for p: Vector2 in [Vector2(0, -0.5), Vector2(-0.5, 0.2), Vector2(0.5, 0.2), Vector2(-0.5, 0.2), Vector2(0, 0.5), Vector2(0.5, 0.2)]:
            kit.add_vertex(Vector3(p.x, p.y, 0.0))
    var paint := ShaderMaterial.new()
    paint.shader = BITS
    paint.set_shader_parameter("mode", mode)
    var drawn := MeshInstance3D.new()
    drawn.name = "ChargePull" if mode == 0 else "BeamSplash"
    drawn.mesh = kit.commit()
    drawn.material_override = paint
    drawn.custom_aabb = AABB(Vector3.ONE * -3.5, Vector3.ONE * 7.0)
    drawn.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    drawn.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
    drawn.visible = false
    return drawn


func _process(_delta: float) -> void:
    var ball: MeshInstance3D = _gun.get("muzzle_flash")
    _pull.visible = ball.visible and ball.scale.x > 0.25
    _pull.position = ball.position
    var beam: MeshInstance3D = _gun.get("inner_beam")
    _splash.visible = false
    if not beam.is_visible_in_tree():
        return
    # 光線の中心が床に届く所
    var arm := (_gun.get("elevation") as Node3D).get_global_transform_interpolated()
    var mouth := arm * Vector3(0.0, 0.0, float(_gun.get("muzzle_local_z")))
    var way := -arm.basis.z.normalized()
    if way.y > -0.02:
        return
    var far := mouth.y / -way.y
    if far > 45.0:
        return
    _splash.visible = true
    _splash.global_position = mouth + way * far
