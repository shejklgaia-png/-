extends MeshInstance3D
## 輪郭線用の番号の絵を、機体1体につき1枚で描く。部品ごとに1枚ずつ描くと、セラとボスだけで110回になる。
## 形は book.ink(全部の関節の形をまとめた物)。毎コマ、関節の置き場所を表にして塗りへ渡す。
## 画面には描かない(layers = 0)。輪郭線の処理(sera_scene_id_outlines.gd)が、これを1つの部品として写しを作る。
const PAINT := preload("res://works_gate/works_ink.gdshader")

var _parts: Array = []            # 関節の番号順の、画面に描いている部品。無い所は null
var _boxes: Array[AABB] = []
var _rows := PackedVector4Array()
var _paint := ShaderMaterial.new()
var _lead: Node3D                 # 機体の根元の、物理の刻みの間をなめらかにつなぐ基準
var _own := PackedByteArray()     # 1 = 根元とは別に、自分の関節でつないでいる部品(ボスの全部)


## under = 機体の根元。drawn = book.meshes と同じ並び
static func join(under: Node3D, book: Resource, drawn: Array) -> void:
    var ink: MeshInstance3D = load("res://works_gate/works_ink.gd").new()
    ink.name = "ViewInk"
    ink.mesh = book.ink
    ink.layers = 0
    ink._parts = drawn
    var count := 0
    for i in drawn.size():
        count += int(book.parts[i])
        ink._boxes.append(book.meshes[i].get_aabb())
        if drawn[i] != null:
            drawn[i].set_meta(&"sera_welded", true)      # 部品ごとの写しは作らせない
    ink._rows.resize(288)      # 96関節ぶん。塗りの表と同じ大きさ
    ink._paint.shader = PAINT
    ink.set_meta(&"sera_id_parts", count)
    ink.set_meta(&"sera_id_paint", ink._paint)
    ink.set_meta(&"sera_id_live_box", true)
    under.add_child(ink)


func _init() -> void:
    process_priority = 990      # 全部の関節とカメラが決まった後、輪郭線の処理(1000 か 10000)の前
    physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
    cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _process(_delta: float) -> void:
    var camera := get_viewport().get_camera_3d()
    if camera == null:
        return
    # カメラと同じ向きに置く。全身を囲む箱が、画面にぴったり沿う
    var here := Transform3D(camera.global_basis.orthonormalized(), (get_parent() as Node3D).global_position)
    if _own.is_empty():
        _find_leads()
    # 画面に出る位置(刻みの間をつないだ位置)で表を作る。根元の分は、輪郭線の処理がこの部品に掛ける分と打ち消す
    var step := Transform3D.IDENTITY if _lead == null else _lead.get_global_transform_interpolated() * _lead.global_transform.affine_inverse()
    global_transform = step.affine_inverse() * here
    var back := here.affine_inverse()
    var led := back * step
    var whole := AABB()
    var first := true
    for i in _parts.size():
        var part: MeshInstance3D = _parts[i]
        var k := i * 3
        if part == null or not part.is_visible_in_tree():      # 隠れた部品は、1点につぶす
            _rows[k] = Vector4.ZERO
            _rows[k + 1] = Vector4.ZERO
            _rows[k + 2] = Vector4.ZERO
            continue
        var at: Transform3D = back * part.get_global_transform_interpolated() if _own[i] else led * part.global_transform
        var x := at.basis.x
        var y := at.basis.y
        var z := at.basis.z
        var o := at.origin
        _rows[k] = Vector4(x.x, y.x, z.x, o.x)
        _rows[k + 1] = Vector4(x.y, y.y, z.y, o.y)
        _rows[k + 2] = Vector4(x.z, y.z, z.z, o.z)
        var box: AABB = at * _boxes[i]
        whole = box if first else whole.merge(box)
        first = false
    custom_aabb = whole
    _paint.set_shader_parameter("joint_rows", _rows)


func _find_leads() -> void:
    _lead = _lead_of(get_parent())
    for part in _parts:
        _own.append(1 if part != null and _lead_of(part) != _lead else 0)


static func _lead_of(node: Node) -> Node3D:
    while node != null:
        if node is Node3D and node.physics_interpolation_mode == Node.PHYSICS_INTERPOLATION_MODE_ON:
            return node
        node = node.get_parent()
    return null
