extends RefCounted
## 画面の表示の1枚分。線、円、面を1つの形に集めて、1回で描く。
## 元の書き方(draw_arc、draw_polyline など)は、1本ごとに置き場を作って1〜3回ずつ描き、1か所でも変わると全部作り直す。
## こちらは、形が変わった時だけ作り直し、動くだけの時は置き場所だけを変える。
## 頂点の計算は、同じ絵になるように Godot の canvas_item_add_polyline / add_line / add_circle と同じ式にしてある。
const FEATHER := 1.25      # 線の縁をぼかす幅

static var _circle := PackedVector2Array()
static var _ring_order := PackedInt32Array()

var item := RenderingServer.canvas_item_create()
var _key: Variant = null
var _shown := true
var _seat := Transform2D.IDENTITY
var _spots := PackedVector2Array()
var _tints := PackedColorArray()
var _order := PackedInt32Array()


## parent = 表示の持ち主。order = 重なりの順。behind = 持ち主が自分で描く物より下に敷く
func _init(parent: CanvasItem, order: int, behind := false) -> void:
    RenderingServer.canvas_item_set_parent(item, parent.get_canvas_item())
    RenderingServer.canvas_item_set_draw_index(item, order)
    RenderingServer.canvas_item_set_draw_behind_parent(item, behind)
    RenderingServer.canvas_item_set_interpolated(item, false)      # 照準は、このコマの場所へすぐ置く


func _notification(what: int) -> void:
    if what == NOTIFICATION_PREDELETE:
        RenderingServer.free_rid(item)


func show(value: bool) -> void:
    if _shown != value:
        _shown = value
        RenderingServer.canvas_item_set_visible(item, value)


func place(seat: Transform2D) -> void:
    if _seat != seat:
        _seat = seat
        RenderingServer.canvas_item_set_transform(item, seat)


## 絵を決める値が前と違えば、消して真を返す。続けて描き、最後に done を呼ぶ
func changed(key: Variant) -> bool:
    if _key == key:
        return false
    _key = key
    RenderingServer.canvas_item_clear(item)
    return true


func done() -> void:
    if not _order.is_empty():
        RenderingServer.canvas_item_add_triangle_array(item, _order, _spots, _tints)
    _spots = PackedVector2Array()
    _tints = PackedColorArray()
    _order = PackedInt32Array()


func fill(points: PackedVector2Array, tint: Color) -> void:
    _add(points, Geometry2D.triangulate_polygon(points), tint)


func disc(center: Vector2, radius: float, tint: Color) -> void:
    var points := PackedVector2Array()
    var order := PackedInt32Array()
    for i in 65:
        var a := i * TAU / 64.0
        points.append(center + Vector2(cos(a), sin(a)) * radius)
        if i < 64:
            order.append_array([65, i, i + 1])
    points.append(center)
    _add(points, order, tint)


func arc(center: Vector2, radius: float, from: float, to: float, count: int, tint: Color, width: float) -> void:
    var points := PackedVector2Array()
    for i in count:
        var a := i / (count - 1.0) * (to - from) + from
        points.append(center + Vector2(cos(a), sin(a)) * radius)
    stroke(points, tint, width)


## 縁をぼかさない太い線
func bar(from: Vector2, to: Vector2, tint: Color, width: float) -> void:
    var side := (from - to).orthogonal().normalized() * width * 0.5
    _add(PackedVector2Array([from + side, from - side, to - side, to + side]), PackedInt32Array([0, 1, 2, 0, 2, 3]), tint)


## 縁をぼかした、まっすぐな線
func line(from: Vector2, to: Vector2, tint: Color, width: float) -> void:
    width = _soft_width(width)
    var along := (from - to).normalized()
    var side := (from - to).orthogonal().normalized()
    var soft := FEATHER * minf(width, 1.0)
    var a := along * soft
    var b := side * soft
    side *= width * 0.5
    var p := [from + side, from - side, to - side, to + side]      # 芯の4隅
    var clear := Color(tint, 0.0)
    _add(PackedVector2Array(p), PackedInt32Array([0, 1, 2, 0, 2, 3]), tint)
    for edge: Array in [[p[0], b, p[3]], [p[1], -b, p[2]], [p[0], a, p[1]], [p[3], -a, p[2]]]:
        _quad(edge[0], edge[0] + edge[1], edge[2] + edge[1], edge[2], [tint, clear, clear, tint])
    for corner: Array in [[p[0], b, a], [p[1], -b, a], [p[3], b, -a], [p[2], -b, -a]]:
        _quad(corner[0], corner[0] + corner[2], corner[0] + corner[1] + corner[2], corner[0] + corner[1], [tint, clear, clear, clear])


## 縁をぼかした折れ線。始まりと終わりが同じ点なら、輪としてつなぐ
func stroke(points: PackedVector2Array, tint: Color, width: float) -> void:
    width = _soft_width(width)
    var soft := FEATHER * minf(width, 1.0)
    var clear := Color(tint, 0.0)
    var last := points.size() - 1
    var loop := points[0].is_equal_approx(points[last])
    var ways := PackedVector2Array()
    for i in last:
        ways.append((points[i + 1] - points[i]).normalized())
    var core := PackedVector2Array()
    var left := PackedVector2Array()
    var right := PackedVector2Array()
    if not loop:
        _cap(core, left, right, points[0], ways[0].orthogonal(), -ways[0] * soft, width, soft)
    for i in last + 1:
        var out: Vector2
        if not loop and (i == 0 or i == last):
            out = ways[mini(i, last - 1)].orthogonal()
        else:
            out = _joint(ways[i % last], ways[(i + last - 1) % last])
        core.append_array([points[i] + out * width * 0.5, points[i] - out * width * 0.5])
        left.append_array([core[-2], core[-2] + out * soft])
        right.append_array([core[-1], core[-1] - out * soft])
    if not loop:
        var out := ways[last - 1].orthogonal()
        var ahead := ways[last - 1] * soft
        var one := points[last] + out * width * 0.5
        var two := points[last] - out * width * 0.5
        core.append_array([one + ahead, two + ahead])
        left.append_array([one, one + ahead + out * soft, one + ahead])      # 端の角だけ、三角形の向きを替える
        right.append_array([two, two + ahead - out * soft, two + ahead])
    var solid := PackedColorArray()
    solid.resize(core.size())
    solid.fill(tint)
    var fade := PackedColorArray()
    fade.resize(left.size())
    for i in fade.size():
        fade[i] = tint if i % 2 == 0 else clear
    if not loop:
        for k: int in [0, 1, -1, -2]:
            solid[k] = clear
            fade[k] = clear
        fade[-3] = tint
    _strip(core, solid)
    _strip(left, fade)
    _strip(right, fade)


## 波紋の輪だけの1枚。rings は [半径, 線の太さ, 色] の並び(3つまで)。毎コマ広がるので、円の点と三角形の並びは1回だけ計算して使い回す
func ripple(center: Vector2, rings: Array) -> void:
    if _circle.is_empty():
        for i in 64:
            var a := i / 63.0 * TAU
            _circle.append(Vector2(cos(a), sin(a)))
        for ring in 3:
            for pair: Vector2i in [Vector2i(0, 1), Vector2i(0, 2), Vector2i(1, 3)]:      # 芯、外のぼかし、内のぼかし
                for i in 63:
                    var a := (ring * 4 + pair.x) * 64 + i
                    var b := (ring * 4 + pair.y) * 64 + i
                    _ring_order.append_array([a, b, a + 1, b, a + 1, b + 1])
    for ring: Array in rings:
        var width := _soft_width(ring[1])
        var edge := width * 0.5 / cos(PI / 63.0)
        var soft := edge + FEATHER * minf(width, 1.0) / cos(PI / 63.0)
        for reach: float in [ring[0] + edge, ring[0] - edge, ring[0] + soft, ring[0] - soft]:
            _spots.append_array(Transform2D(Vector2(reach, 0.0), Vector2(0.0, reach), center) * _circle)
        var tints := PackedColorArray()
        tints.resize(128)
        tints.fill(ring[2])
        _tints.append_array(tints)
        tints.fill(Color(ring[2], 0.0))
        _tints.append_array(tints)
    _order = _ring_order.slice(0, rings.size() * 63 * 18)


static func _cap(core: PackedVector2Array, left: PackedVector2Array, right: PackedVector2Array, at: Vector2, out: Vector2, back: Vector2, width: float, soft: float) -> void:
    var one := at + out * width * 0.5 + back
    var two := at - out * width * 0.5 + back
    core.append_array([one, two])
    left.append_array([one, one + out * soft])
    right.append_array([two, two - out * soft])


## 折れ目で、線の外側へ向かう長さ1あたりのずれ
static func _joint(way: Vector2, before: Vector2) -> Vector2:
    var half := (before - way).normalized()
    var turn := atan2(half.cross(before), half.dot(before))
    var length := 1.0
    if not is_zero_approx(sin(turn)) and not way.is_equal_approx(before):
        length = clampf(1.0 / sin(turn), -3.0, 3.0)
    else:
        half = way.orthogonal()
    return (way.orthogonal() if half.is_zero_approx() else half) * length


static func _soft_width(width: float) -> float:
    if width <= FEATHER * 2.0 + 0.00001:
        return width * 0.5
    if width <= FEATHER * 4.0 + 0.00001:
        return remap(width, FEATHER * 2.0, FEATHER * 4.0, width * 0.5, width - FEATHER * 0.5)
    return width - FEATHER * 0.5


func _strip(points: PackedVector2Array, tints: PackedColorArray) -> void:
    var from := _spots.size()
    _spots.append_array(points)
    _tints.append_array(tints)
    for i in points.size() - 2:
        _order.append_array([from + i, from + i + 1, from + i + 2])


func _quad(a: Vector2, b: Vector2, c: Vector2, d: Vector2, tints: Array) -> void:
    var from := _spots.size()
    _spots.append_array([a, b, c, d])
    _tints.append_array(tints)
    _order.append_array([from, from + 1, from + 2, from, from + 2, from + 3])


func _add(points: PackedVector2Array, order: PackedInt32Array, tint: Color) -> void:
    var from := _spots.size()
    _spots.append_array(points)
    for k in order:
        _order.append(from + k)
    for i in points.size():
        _tints.append(tint)
