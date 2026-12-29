extends MeshInstance3D
## 機体1体の、部品の置き場所を毎コマ1つの表にして、まとめた形(works_mesh_book.gd)へ渡す。渡す先は2つ。
##  見た目   : 同じ塗りの部品をまとめた groups。部品ごとに1枚ずつ描くと、セラとボスで94回になる物を、13回で描く
##  輪郭線   : この節そのもの。番号の絵を機体1体につき1枚で描くための形(book.ink)。画面には描かない(layers = 0)。
##             輪郭線の処理(sera_scene_id_outlines.gd)が、これを1つの部品として写しを作る
const PAINT := preload("res://works_gate/works_ink.gdshader")
const NAME := "ViewWorks"      # View で始まる名前は、カメラの枠を測る時に数えない

var _parts: Array = []            # 部品の番号順の、置き場所の印(1枚ずつ描く部品は、その部品)。無い所は null
var _boxes: Array[AABB] = []
var _rows := PackedVector4Array()
var _paint := ShaderMaterial.new()
var _lead: Node3D                 # 機体の根元の、物理の刻みの間をなめらかにつなぐ基準
var _own := PackedByteArray()     # 1 = 根元とは別に、自分の関節でつないでいる部品(ボスの全部)
var _groups: Array[MeshInstance3D] = []
var _ends := PackedInt32Array()   # まとまりごとの、最後の部品の次の番号


## under = 機体の根元。parts = book.names と同じ並び。paints = book.groups と同じ並びの塗り
static func join(under: Node3D, book: Resource, parts: Array, paints: Array) -> void:
    var ink: MeshInstance3D = load("res://works_gate/works_ink.gd").new()
    ink.name = "ViewInk"
    ink.mesh = book.ink
    ink.layers = 0
    ink._parts = parts
    ink._boxes = book.boxes
    var count := 0
    for number: int in book.parts:
        count += number
    ink._rows.resize(288)      # 96部品ぶん。塗りの表と同じ大きさ
    ink._paint.shader = PAINT
    ink.set_meta(&"sera_id_parts", count)
    ink.set_meta(&"sera_id_paint", ink._paint)
    ink.set_meta(&"sera_id_live_box", true)
    under.add_child(ink)
    var end := 0
    for g in book.groups.size():
        end += int(book.group_sizes[g])
        var whole := MeshInstance3D.new()
        whole.name = "ViewJoined_" + str(book.group_names[g])
        whole.mesh = book.groups[g]
        whole.material_override = paints[g]
        whole.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        whole.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF      # 表が、もうつないだ位置になっている
        whole.set_meta(&"sera_welded", true)      # 輪郭線の写しは作らせない
        under.add_child(whole)
        ink._groups.append(whole)
        ink._ends.append(end)


## 1枚ずつ描かない部品の置き場所の印。影、輪郭線、飛ぶ板が使う
static func mark(book: Resource, i: int) -> Node3D:
    var out := Node3D.new() if i < _joined(book) else MeshInstance3D.new()
    out.name = NAME
    if out is MeshInstance3D:
        out.mesh = book.meshes[i]
        out.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        out.set_meta(&"sera_welded", true)      # 部品ごとの写しは作らせない
    out.set_meta(&"works_box", book.boxes[i])
    return out


static func _joined(book: Resource) -> int:
    var count := 0
    for size: int in book.group_sizes:
        count += size
    return count


## 何番目の部品が、どのまとまりか。1枚ずつ描く部品は ""
static func group_of(book: Resource, i: int) -> String:
    for g in book.group_sizes.size():
        i -= int(book.group_sizes[g])
        if i < 0:
            return book.group_names[g]
    return ""


func _init() -> void:
    process_priority = 990      # 全部の関節とカメラが決まった後、輪郭線の処理(1000 か 10000)の前
    process_mode = Node.PROCESS_MODE_ALWAYS      # 調整の画面で止まっている間も、置き場所は表が決める
    physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
    cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _process(_delta: float) -> void:
    var camera := get_viewport().get_camera_3d()
    if camera == null:
        return
    # カメラと同じ向きに置く。まとまりを囲む箱が、画面にぴったり沿う
    var here := Transform3D(camera.global_basis.orthonormalized(), (get_parent() as Node3D).global_position)
    if _own.is_empty():
        _find_leads()
    # 画面に出る位置(刻みの間をつないだ位置)で表を作る。根元の分は、描く時に親の側で掛かる分と打ち消す
    var step := Transform3D.IDENTITY if _lead == null else _lead.get_global_transform_interpolated() * _lead.global_transform.affine_inverse()
    var seat := step.affine_inverse() * here
    global_transform = seat
    var back := here.affine_inverse()
    var led := back * step
    var whole := AABB()
    var first := true
    var from := 0
    for g in _ends.size() + 1:
        var end := _ends[g] if g < _ends.size() else _parts.size()
        var around := AABB()
        var shown := false
        for i in range(from, end):
            var part: Node3D = _parts[i]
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
            around = around.merge(box) if shown else box
            shown = true
        if g < _groups.size():
            var drawn := _groups[g]
            drawn.visible = shown
            if shown:
                drawn.global_transform = seat
                drawn.custom_aabb = around
                (drawn.material_override as ShaderMaterial).set_shader_parameter("joint_rows", _rows.slice(from * 3, end * 3))
        if shown:
            whole = around if first else whole.merge(around)
            first = false
        from = end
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
