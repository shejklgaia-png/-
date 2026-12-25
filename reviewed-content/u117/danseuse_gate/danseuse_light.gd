extends Node3D
## 指先から伸びる光。薙ぎの帯、突きの槍、踵落としが床を走らせる波。
## 形と当たりは同じ点から作るので、見えている所だけが当たる。
const CORE := Color(1.0, 0.95, 0.80, 0.96)
const RIM := Color(1.0, 0.66, 0.26, 0.80)
const BANDS := 22
const BAND_WIDTH := 0.34
const LANCE_WIDTH := 0.15
const WAVE_HALF := 0.95
const WAVE_HEIGHT := 1.05
var _drawing := ImmediateMesh.new()
var _tint := StandardMaterial3D.new()
var _sheet := MeshInstance3D.new()


func _init() -> void:
    name = "DanseuseLight"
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


## 帯。1本の線に沿って、ねじれながら流れる薄い布。
func band(line: PackedVector3Array, time: float) -> void:
    _drawing.clear_surfaces()
    _drawing.surface_begin(Mesh.PRIMITIVE_TRIANGLES, _tint)
    var last := line.size() - 1
    var edge := PackedVector3Array()
    for i in line.size():
        var along := (line[mini(i + 1, last)] - line[maxi(i - 1, 0)]).normalized()
        var u := float(i) / last
        var wide := BAND_WIDTH * (0.35 + 0.65 * smoothstep(0.0, 0.2, u)) * (1.0 - 0.75 * smoothstep(0.8, 1.0, u))
        edge.append(Vector3.UP.rotated(along, 0.75 * sin(u * 8.0 - time * 16.0)) * wide)
    for i in last:
        var a := float(i) / last
        var b := float(i + 1) / last
        for part: Array in [[1.0, RIM], [0.42, CORE]]:
            _quad(line[i] - edge[i] * part[0], line[i] + edge[i] * part[0], line[i + 1] + edge[i + 1] * part[0],
                line[i + 1] - edge[i + 1] * part[0], Color(part[1], part[1].a * (1.0 - 0.5 * a)), Color(part[1], part[1].a * (1.0 - 0.5 * b)))
    _drawing.surface_end()
    show()


## 槍。根元が太く、先が尖る四角錐を2重にする。
func lance(from: Vector3, to: Vector3) -> void:
    _drawing.clear_surfaces()
    if from.distance_squared_to(to) < 0.01:
        hide()
        return
    _drawing.surface_begin(Mesh.PRIMITIVE_TRIANGLES, _tint)
    var side := (to - from).cross(Vector3.UP).normalized()
    var up := side.cross(to - from).normalized()
    var bulge := from.lerp(to, 0.16)
    for part: Array in [[1.0, RIM], [0.5, CORE]]:
        var ring: Array[Vector3] = []
        for k in 4:
            ring.append((side * cos(k * PI * 0.5) + up * sin(k * PI * 0.5)) * LANCE_WIDTH * part[0])
        for k in 4:
            var a := ring[k]
            var b := ring[(k + 1) % 4]
            _quad(from, from, bulge + b, bulge + a, part[1], part[1])
            _quad(bulge + a, bulge + b, to, to, part[1], Color(part[1], 0.35))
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
    for layer: Array in [[0.0, 1.0, RIM], [0.10, 0.6, CORE], [-0.55, 0.55, RIM]]:
        for i in 12:
            var a := lerpf(-1.0, 1.0, i / 12.0)
            var b := lerpf(-1.0, 1.0, (i + 1) / 12.0)
            var foot := func(x: float) -> Vector3: return at + side * x * WAVE_HALF + forward * (float(layer[0]) - 0.55 * x * x)
            var tall := func(x: float) -> Vector3: return Vector3.UP * WAVE_HEIGHT * float(layer[1]) * fade * (1.0 - x * x) - forward * 0.22 * (1.0 - x * x)
            var p: Vector3 = foot.call(a)
            var q: Vector3 = foot.call(b)
            var low := Color(layer[2], layer[2].a * fade)
            _quad(p, q, q + tall.call(b), p + tall.call(a), low, Color(low, 0.12 * fade))
    _drawing.surface_end()
    show()
