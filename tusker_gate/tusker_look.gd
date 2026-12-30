extends Node
## トラッキーの見た目。GLBから作った model へ1回だけ attach() する。輪郭線(ViewEdges)はその後に足す。
## 機体は1枚にまとめてあり、関節の置き場所を毎コマの表で塗りと輪郭線へ渡す(downburst_gate/downburst_look.gd と同じ考え)。
## 塗りはここで付くので、apply_imported_character_surfaces は掛けない(まとめた形の塗りが外れる)。
const PAINT = preload("res://tusker_gate/tusker_paint.gdshader")
const INK = preload("res://works_gate/works_ink.gdshader")
const WEAR = preload("res://tusker_gate/tusker_wear.png")
const GROOVE = preload("res://textures/sera_groove_normal.png")      # 分割線の溝のノーマルマップ。全機で同じ1枚
const ROWS := 288

var paint := ShaderMaterial.new()

var _draw: MeshInstance3D
var _ink: MeshInstance3D
var _joints: Array[Node3D] = []
var _boxes: Array[AABB] = []
var _rows := PackedVector4Array()
var _line := ShaderMaterial.new()


## 機体に付ける。形の決まりは、GLBの Joined の extras に入っている。読めなければ null。
static func attach(model: Node3D) -> Node:
    var whole := model.find_child("Joined", true, false) as MeshInstance3D
    var ink := model.find_child("Ink", true, false) as MeshInstance3D
    if whole == null or ink == null or not whole.has_meta("extras"):
        return null
    var info: Dictionary = JSON.parse_string(whole.get_meta("extras").join)
    var look: Node = load("res://tusker_gate/tusker_look.gd").new()
    look.name = "ViewLook"
    look._build(model, whole, ink, info)
    model.add_child(look)
    return look


func _init() -> void:
    process_priority = 990      # 関節が決まった後、輪郭線の処理の前


func _build(model: Node3D, whole: MeshInstance3D, ink: MeshInstance3D, info: Dictionary) -> void:
    _draw = whole
    _ink = ink
    for joint: String in info.joints:
        _joints.append(model.find_child(joint, true, false))
    for box: Array in info.boxes:
        var low := Vector3(box[0][0], box[0][1], box[0][2])
        _boxes.append(AABB(low, Vector3(box[1][0], box[1][1], box[1][2]) - low))
    _rows.resize(ROWS)
    paint.shader = PAINT
    paint.set_shader_parameter(&"wear_map", WEAR)
    paint.set_shader_parameter(&"groove_map", GROOVE)
    _line.shader = INK
    _draw.name = "ViewJoined"
    _draw.material_override = paint
    _draw.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    _draw.set_meta(&"sera_welded", true)      # 輪郭線の写しは作らせない
    _ink.name = "ViewInk"
    _ink.layers = 0      # 画面には描かない
    _ink.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    _ink.set_meta(&"sera_id_parts", int(info.parts))
    _ink.set_meta(&"sera_id_paint", _line)
    _ink.set_meta(&"sera_id_live_box", true)


## 被弾の色。濃さ0で元の塗り
func tint(color: Color) -> void:
    paint.set_shader_parameter("hit", Vector4(color.r, color.g, color.b, color.a))


func _process(_delta: float) -> void:
    # 画面に出る位置(物理の刻みの間をつないだ位置)で表を作る
    var back := _draw.get_global_transform_interpolated().affine_inverse()
    var whole := AABB()
    for i in _joints.size():
        var at := back * _joints[i].get_global_transform_interpolated()
        var x := at.basis.x
        var y := at.basis.y
        var z := at.basis.z
        var o := at.origin
        _rows[i * 3] = Vector4(x.x, y.x, z.x, o.x)
        _rows[i * 3 + 1] = Vector4(x.y, y.y, z.y, o.y)
        _rows[i * 3 + 2] = Vector4(x.z, y.z, z.z, o.z)
        var box := at * _boxes[i]
        whole = box if i == 0 else whole.merge(box)
    _draw.custom_aabb = whole
    _ink.custom_aabb = whole
    # 戦闘以外の場面の輪郭線は、置き場所が変わった物だけを描き直す。関節だけが動いた時も描き直させる
    _ink.position.x = 0.00002 if _ink.position.x == 0.0 else 0.0
    paint.set_shader_parameter("joint_rows", _rows)
    _line.set_shader_parameter("joint_rows", _rows)
