extends MeshInstance3D
## 刃の残光。刃の線を数コマ分つないだ帯を、1つの描画でまとめて出す。
const KEEP := 7
const TINT := Color(0.96, 0.90, 0.78)
const STRONG := 0.40
## 帯をつなぐコマ数。速く長く振る刃では短くし、帯が輪に見えないようにする
var keep := KEEP
## 帯の一番新しい所の濃さ
var strong := STRONG
var _drawing := ImmediateMesh.new()
var _tint := StandardMaterial3D.new()
## 1コマ分は、刃ごとの [根元, 先]
var _trail: Array[PackedVector3Array] = []


func _init() -> void:
    name = "QuartetSlash"
    _tint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    _tint.cull_mode = BaseMaterial3D.CULL_DISABLED
    _tint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    _tint.vertex_color_use_as_albedo = true
    cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    mesh = _drawing
    top_level = true
    hide()


func clear() -> void:
    _trail.clear()
    _drawing.clear_surfaces()
    hide()


func add(edges: Array[Vector3]) -> void:
    _trail.append(PackedVector3Array(edges))
    if _trail.size() > keep:
        _trail.pop_front()
    _draw()


## 払い終わった後に、残った帯を短くして消す。
func fade() -> void:
    if _trail.is_empty():
        return
    _trail.pop_front()
    _draw()


func _draw() -> void:
    _drawing.clear_surfaces()
    visible = _trail.size() > 1
    if not visible:
        return
    _drawing.surface_begin(Mesh.PRIMITIVE_TRIANGLES, _tint)
    for i in range(1, _trail.size()):
        var a := _trail[i - 1]
        var b := _trail[i]
        var old := Color(TINT, strong * float(i - 1) / _trail.size())
        var now := Color(TINT, strong * float(i) / _trail.size())
        for k in range(0, b.size(), 2):
            for corner: Array in [[a[k], old], [a[k + 1], old], [b[k + 1], now], [b[k + 1], now], [b[k], now], [a[k], old]]:
                _drawing.surface_set_color(corner[1])
                _drawing.surface_add_vertex(corner[0])
    _drawing.surface_end()
