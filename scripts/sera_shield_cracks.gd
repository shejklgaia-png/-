extends RefCounted
## 盾の残りを、盾そのもののひびと、受けるたびに飛び散る破片で見せる。減るほどひびが増え、割れる手前は明滅し、割れて構えられない間は灰色に沈む。
## 今見えている左手の盾へ material_overlay で重ねるだけで、盾の強さや動きには触れない。
const RENDER_ORDER = preload("res://scripts/render_order_policy.gd")
const SHADER = preload("res://shaders/sera_shield_cracks.gdshader")
const DANGER := 0.45         # 残りがこれを下回ると明滅する(次の重い一撃で割れる目安)
const FLICKER := 3.2         # 1秒の回数
const BITS := 22             # 破片の数。1回の命令でまとめて描く
const FALL := 11.0

var _paint: ShaderMaterial
var _pieces: Array = []
var _look_in := 0.0
var _hit := 0.0
var _left := 1.0
var _clock := 0.0
var _cloud: MultiMeshInstance3D
var _bits: Array[Dictionary] = []


## left: 盾の残り(0〜1)  dead: 割れて構えられない
func advance(world: Node3D, rig: Node3D, left: float, dead: bool, delta: float) -> void:
    if rig == null:
        return
    if left < _left - 0.01:
        _hit = 1.0
        # 残りが少ないほど多く、割れた時は全部飛ぶ。軽い弾では少しだけ
        _burst(world, rig, BITS if dead else clampi(roundi((_left - left) * 14.0 + (1.0 - left) * 6.0), 1, 10))
    _left = left
    _fly(delta)
    _clock += delta
    _hit = maxf(0.0, _hit - delta * 5.0)
    if left >= 0.995 and not dead and _hit <= 0.0:
        clear()
        return
    if _paint == null:
        _paint = ShaderMaterial.new()
        _paint.shader = SHADER
        _paint.render_priority = RENDER_ORDER.PHYSICAL_TINTED_ARMOR
    _look_in -= delta
    if _look_in <= 0.0:                          # 装備が替わる事はまれなので、時々だけ探し直す
        _look_in = 0.5
        _pieces = rig.call("get_equipment_visible_meshes", "weapon_l")
    for piece in _pieces:
        if is_instance_valid(piece) and piece.material_overlay == null:       # EN切れの波が出ている間は、波にゆずる
            piece.material_overlay = _paint
    var blink := 0.0 if dead or left >= DANGER else 0.55 * maxf(0.0, sin(TAU * FLICKER * _clock))
    _paint.set_shader_parameter("worn", 1.0 if dead else 1.0 - left)
    _paint.set_shader_parameter("dead", 1.0 if dead else 0.0)
    _paint.set_shader_parameter("flash", maxf(blink, _hit))


func clear() -> void:
    if _pieces.is_empty():
        return
    for piece in _pieces:
        if is_instance_valid(piece) and piece.material_overlay == _paint:
            piece.material_overlay = null
    _pieces = []
    _look_in = 0.0


## 盾のかけら。体に隠れた盾の所から、自機の輪郭の外へ飛び出す
func _burst(world: Node3D, rig: Node3D, count: int) -> void:
    if _pieces.is_empty():
        _pieces = rig.call("get_equipment_visible_meshes", "weapon_l")
    if _pieces.is_empty() or not is_instance_valid(_pieces[0]):
        return
    if _cloud == null or not is_instance_valid(_cloud):
        var chip := PrismMesh.new()
        chip.size = Vector3(0.19, 0.24, 0.035)
        var paint := StandardMaterial3D.new()
        paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
        paint.vertex_color_use_as_albedo = true
        chip.material = paint
        var many := MultiMesh.new()
        many.transform_format = MultiMesh.TRANSFORM_3D
        many.use_colors = true
        many.mesh = chip
        many.instance_count = BITS
        many.visible_instance_count = 0
        _cloud = MultiMeshInstance3D.new()
        _cloud.name = "ShieldBits"
        _cloud.multimesh = many
        _cloud.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        _cloud.custom_aabb = AABB(Vector3(-60, -5, -60), Vector3(120, 30, 120))
        world.add_child(_cloud)
        _cloud.top_level = true
        _cloud.global_transform = Transform3D.IDENTITY
    var piece: MeshInstance3D = _pieces[0]
    var from := piece.global_transform * piece.get_aabb().get_center()
    var side := rig.global_basis.x.normalized()
    var back := rig.global_basis.z.normalized()      # 自機の後ろ(画面の手前)
    while _bits.size() > BITS - count:
        _bits.pop_front()
    for i in count:
        var a := TAU * (i + randf()) / count
        var out := (side * cos(a) + Vector3.UP * (0.35 + 0.75 * sin(a))).normalized()
        _bits.append({"at": from + out * 0.22, "go": out * randf_range(2.6, 5.2) + back * randf_range(0.3, 2.4), "spin": Vector3(randf_range(-9, 9), randf_range(-9, 9), randf_range(-9, 9)),
            "turn": Vector3(randf(), randf(), randf()) * TAU, "age": 0.0, "life": randf_range(0.38, 0.72), "size": randf_range(0.55, 1.25), "tint": [Color("#f4ead8"), Color("#cfd9e4"), Color("#5f6973")][randi() % 3]})


func _fly(delta: float) -> void:
    if _bits.is_empty():
        return
    var kept: Array[Dictionary] = []
    for b in _bits:
        b.age = float(b.age) + delta
        if float(b.age) >= float(b.life):
            continue
        b.go = (b.go as Vector3) + Vector3.DOWN * FALL * delta
        b.at = (b.at as Vector3) + (b.go as Vector3) * delta
        b.turn = (b.turn as Vector3) + (b.spin as Vector3) * delta
        kept.append(b)
    _bits = kept
    if _cloud == null or not is_instance_valid(_cloud):
        return
    var many := _cloud.multimesh
    many.visible_instance_count = _bits.size()
    _cloud.visible = not _bits.is_empty()
    for i in _bits.size():
        var b := _bits[i]
        var shrink := float(b.size) * minf(1.0, (float(b.life) - float(b.age)) / 0.16)
        many.set_instance_transform(i, Transform3D(Basis.from_euler(b.turn).scaled(Vector3.ONE * shrink), b.at))
        many.set_instance_color(i, b.tint)
