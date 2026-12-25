extends Node3D
## 剣と翼から出る光。薙ぎで剣先に伸びる刃、叩きつけが床を走らせる波、翼が広げる衝撃の輪。
## 形と当たりは同じ点から作るので、見えている所だけが当たる。
const CORE := Color(1.0, 0.95, 0.80, 0.96)
const RIM := Color(1.0, 0.62, 0.20, 0.80)
const BLADE_WIDTH := 0.30
const WAVE_HALF := 1.2
const WAVE_HEIGHT := 1.5
const RING_HEIGHT := 1.7
const RING_STEPS := 48
var _drawing := ImmediateMesh.new()
var _tint := StandardMaterial3D.new()
var _sheet := MeshInstance3D.new()


func _init() -> void:
    name = "PaladinLight"
    top_level = true
    _tint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    _tint.cull_mode = BaseMaterial3D.CULL_DISABLED
    _tint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    _tint.vertex_color_use_as_albedo = true
    _tint.vertex_color_is_srgb = true
    _sheet.mesh = _drawing
    _sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    add_child(_sheet)
    hide()


func clear() -> void:
    _drawing.clear_surfaces()
    hide()


func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, first: Color, last: Color) -> void:
    for corner: Array in [[a, first], [b, first], [c, last], [c, last], [d, last], [a, first]]:
        _drawing.surface_set_color(corner[1])
        _drawing.surface_add_vertex(corner[0])


## 剣を包み、先へ伸びる光の刃。折れ線 [元, 剣先, 光の先] に沿って細くなる。
func blade(line: PackedVector3Array) -> void:
    _drawing.clear_surfaces()
    _drawing.surface_begin(Mesh.PRIMITIVE_TRIANGLES, _tint)
    var wide := [0.35, 1.0, 0.04]
    for part: Array in [[1.0, RIM], [0.42, CORE]]:
        for turn in 2:
            for i in line.size() - 1:
                var side := (line[i + 1] - line[i]).cross(Vector3.UP).normalized()
                if turn == 1:
                    side = side.cross(line[i + 1] - line[i]).normalized()
                var a := side * BLADE_WIDTH * float(wide[i]) * float(part[0])
                var b := side * BLADE_WIDTH * float(wide[i + 1]) * float(part[0])
                _quad(line[i] - a, line[i] + a, line[i + 1] + b, line[i + 1] - b, part[1], part[1])
    _drawing.surface_end()
    show()


## 床を走る波。前へふくらむ低い三日月。fade は 1 で濃く、0 で消える。
func wave(at: Vector3, forward: Vector3, fade: float) -> void:
    _drawing.clear_surfaces()
    if fade <= 0.0:
        hide()
        return
    _drawing.surface_begin(Mesh.PRIMITIVE_TRIANGLES, _tint)
    var side := Vector3.UP.cross(forward)
    for layer: Array in [[0.0, 1.0, RIM], [0.12, 0.6, CORE], [-0.65, 0.55, RIM]]:
        for i in 12:
            var a := lerpf(-1.0, 1.0, i / 12.0)
            var b := lerpf(-1.0, 1.0, (i + 1) / 12.0)
            var foot := func(x: float) -> Vector3: return at + side * x * WAVE_HALF + forward * (float(layer[0]) - 0.6 * x * x)
            var tall := func(x: float) -> Vector3: return Vector3.UP * WAVE_HEIGHT * float(layer[1]) * fade * (1.0 - x * x) - forward * 0.3 * (1.0 - x * x)
            var p: Vector3 = foot.call(a)
            var q: Vector3 = foot.call(b)
            var low := Color(layer[2], layer[2].a * fade)
            _quad(p, q, q + tall.call(b), p + tall.call(a), low, Color(low, 0.12 * fade))
    _drawing.surface_end()
    show()


## 翼から広がる衝撃の輪。床に立つ光の壁が、外へ倒れながら広がる。
func ring(at: Vector3, radius: float, fade: float) -> void:
    _drawing.clear_surfaces()
    if fade <= 0.0:
        hide()
        return
    _drawing.surface_begin(Mesh.PRIMITIVE_TRIANGLES, _tint)
    for layer: Array in [[0.0, 1.0, RIM], [-0.18, 0.55, CORE], [-0.9, 0.6, RIM]]:
        var low := Color(layer[2], layer[2].a * fade)
        for i in RING_STEPS:
            var a := Vector3(sin(TAU * i / RING_STEPS), 0.0, cos(TAU * i / RING_STEPS))
            var b := Vector3(sin(TAU * (i + 1) / RING_STEPS), 0.0, cos(TAU * (i + 1) / RING_STEPS))
            var inner := maxf(0.05, radius + float(layer[0]))
            var tall := RING_HEIGHT * float(layer[1]) * fade
            _quad(at + a * inner, at + b * inner, at + b * (inner - 0.35) + Vector3.UP * tall,
                at + a * (inner - 0.35) + Vector3.UP * tall, low, Color(low, 0.08 * fade))
    _drawing.surface_end()
    show()
