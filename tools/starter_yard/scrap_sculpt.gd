extends "res://scripts/sera_worksite_sculpt.gd"
## Builder for salvage. A tint picks one of the yard's own paints (a layer of
## the paint array) and a brightness; the rust comes with the paint. The
## original facilities are taken over triangle by triangle with `adopt`.
const STOCK := {
    "zinc": [0, 1.0], "petrol": [1, 1.0], "ochre": [2, 1.0], "rust": [3, 1.0], "chalk": [4, 1.0], "iron": [5, 1.0], "iron_hi": [5, 1.35], "iron_dk": [5, 0.62],
    "ply": [6, 0.9], "ply_gold": [7, 0.9], "timber": [8, 1.0], "concrete": [9, 1.0], "tarp": [10, 1.0], "rubber": [5, 0.42], "black": [5, 0.16],
    # tints asked for by the junk generator
    "plywood": [6, 0.8], "slate": [5, 1.0], "armor_light": [0, 0.62], "edge": [5, 0.72], "trim": [2, 0.5], "dark": [5, 0.4],
}
const GLOW := {"bulb": "#ffd9a0", "lens": "#a0efe3"}


func _paint(tint: String, tone: float, normal: Vector3) -> Color:
    # y = 1 marks planar mapping in metres, x the paint layer.
    if GLOW.has(tint):
        _st.set_uv2(Vector2(11, 0))
        var g := Color(str(GLOW[tint]))
        return Color(minf(g.r * tone, 1), minf(g.g * tone, 1), minf(g.b * tone, 1), 0.0)
    var row: Array = STOCK[tint]
    _st.set_uv2(Vector2(row[0], 1))
    var v: float = clampf(float(row[1]) * tone * (0.94 + 0.10 * normal.y) / 1.5, 0.0, 1.0)
    return Color(v, v, v, 1.0)


# keep: one byte per triangle, from cull.py; first: index of the first one.
func adopt(row: Dictionary, layer: int, keep: PackedByteArray, first: int, move: Callable = Callable()) -> void:
    var points: PackedVector3Array = row.points
    var marks: PackedVector2Array = row.uv
    var code: String = row.code
    var lamp: bool = code == "14" or code == "15"
    var c := Color(1, 1, 1)
    if layer == 11:
        c = row.colour
        if code == "16":
            c = Color("#9a9684")
    if not lamp:
        c = Color(c.r / 1.5, c.g / 1.5, c.b / 1.5, 1.0)
    else:
        c.a = 0.0
    for t in range(points.size() / 3):
        if keep[first + t] == 0:
            continue
        var p: Array = [points[t * 3], points[t * 3 + 1], points[t * 3 + 2]]
        if move.is_valid():
            var shift: Variant = move.call((p[0] + p[1] + p[2]) / 3.0)
            if shift == null:
                continue
            for k in range(3):
                p[k] += shift
        var n: Vector3 = ((p[2] - p[0]) as Vector3).cross(p[1] - p[0])
        if n.length_squared() < 1e-14:
            continue
        n = n.normalized()
        for k in range(3):
            _st.set_normal(n)
            _st.set_uv(marks[t * 3 + k])
            _st.set_uv2(Vector2(layer, 0))
            _st.set_color(c)
            _st.add_vertex(p[k])
            _points.append(p[k])
        triangles += 1


func soup() -> PackedByteArray:
    return _points.to_byte_array() if _points is PackedVector3Array else PackedVector3Array(_points).to_byte_array()


# Same casting without the triangles whose byte is 0.
func sifted(keep: PackedByteArray) -> RefCounted:
    var out: RefCounted = get_script().new()
    var arrays: Array = _st.commit_to_arrays()
    for t in range(keep.size()):
        if keep[t] == 0:
            continue
        for k in range(t * 3, t * 3 + 3):
            out._st.set_normal(arrays[Mesh.ARRAY_NORMAL][k])
            out._st.set_uv(arrays[Mesh.ARRAY_TEX_UV][k])
            out._st.set_uv2(arrays[Mesh.ARRAY_TEX_UV2][k])
            out._st.set_color(arrays[Mesh.ARRAY_COLOR][k])
            out._st.add_vertex(arrays[Mesh.ARRAY_VERTEX][k])
            out._points.append(arrays[Mesh.ARRAY_VERTEX][k])
        out.triangles += 1
    return out


# Highest point of what is built so far under (x, z), with its slope.
func land(x: float, z: float) -> Transform3D:
    var best: float = -INF
    var n := Vector3.UP
    for t in range(_points.size() / 3):
        var a: Vector3 = _points[t * 3]
        var c: Vector3 = _points[t * 3 + 1]
        var d: Vector3 = _points[t * 3 + 2]
        var area: float = (c.x - a.x) * (d.z - a.z) - (c.z - a.z) * (d.x - a.x)
        if absf(area) < 1e-9:
            continue
        var u: float = ((c.x - x) * (d.z - z) - (c.z - z) * (d.x - x)) / area
        var v: float = ((d.x - x) * (a.z - z) - (d.z - z) * (a.x - x)) / area
        if u < 0.0 or v < 0.0 or u + v > 1.0:
            continue
        var y: float = u * a.y + v * c.y + (1.0 - u - v) * d.y
        if y > best:
            best = y
            n = (c - a).cross(d - a).normalized()
    if n.y < 0.0:
        n = -n
    return Transform3D(Basis(Quaternion(Vector3.UP, n)), Vector3(x, best, z))


# Corrugated sheet hanging from a to a+along, falling along down. The free
# edge is cut on a slant. Waves run down the slope.
func corrugated(a: Vector3, along: Vector3, down: Vector3, tint: String, waves: int, depth: float = 0.05, slant: float = 0.0, curl: float = 0.0) -> void:
    var up: Vector3 = down.cross(along).normalized()
    if up.y < 0.0:
        up = -up
    var count: int = waves * 2
    for i in range(count):
        var t0: float = float(i) / float(count)
        var t1: float = float(i + 1) / float(count)
        var h0: float = depth * float(i % 2)
        var h1: float = depth * float((i + 1) % 2)
        var p0: Vector3 = a + along * t0 + up * h0
        var p1: Vector3 = a + along * t1 + up * h1
        var q0: Vector3 = p0 + down * (1.0 + slant * t0)
        var q1: Vector3 = p1 + down * (1.0 + slant * t1)
        if curl != 0.0:
            var m0: Vector3 = p0 + down * 0.55
            var m1: Vector3 = p1 + down * 0.55
            quad(p0, p1, m1, m0, up, tint, 1.0 if i % 2 == 0 else 0.84)
            quad(p0, p1, m1, m0, -up, "iron_dk", 1.0)
            q0 += up * curl
            q1 += up * curl
            p0 = m0
            p1 = m1
        quad(p0, p1, q1, q0, up, tint, 1.0 if i % 2 == 0 else 0.84)
        quad(p0, p1, q1, q0, -up, "iron_dk", 1.0)


# Tyre lying or leaning: axis along +Y of the current frame.
func tyre(at: Vector3, radius: float, tint: String = "rubber") -> void:
    var w: float = radius * 0.42
    lathe(at, [[radius * 0.62, 0.0], [radius * 0.94, 0.0], [radius, w * 0.3, tint, 1.3], [radius, w * 0.7, tint, 1.0], [radius * 0.90, w, tint, 1.5], [radius * 0.60, w, tint, 1.3], [radius * 0.56, w * 0.5, "black", 1.0]], 10, tint, false)


# Gear with a hub and some teeth broken off.
func gear(at: Vector3, out: Vector3, radius: float, teeth: int, gone: Array, thick: float, tint: String) -> void:
    push_axis(at, out)
    lathe(Vector3.ZERO, [[radius * 0.84, 0.0], [radius * 0.84, thick], [radius * 0.62, thick, tint, 1.2], [radius * 0.56, thick * 0.5, "iron_dk"], [radius * 0.30, thick * 0.5, "iron_dk"], [radius * 0.30, thick * 1.3, "rust"]], 12, tint, true)
    for i in range(teeth):
        if gone.has(i):
            continue
        push(Vector3.ZERO, Vector3(0, TAU * float(i) / float(teeth), 0))
        box(Vector3(0, thick * 0.5, radius * 0.92), Vector3(radius * 0.26, thick * 0.94, radius * 0.24), tint)
        pop()
    pop()


# Broken concrete with bent bars.
func rubble(at: Vector3, size: float, turn: float, bars: int = 2) -> void:
    push(at, Vector3(0.12, turn, -0.10))
    var base: Array = [Vector2(-0.52, -0.30), Vector2(-0.10, -0.42), Vector2(0.48, -0.26), Vector2(0.40, 0.22), Vector2(0.02, 0.38), Vector2(-0.44, 0.20)]
    var low: Array = []
    var high: Array = []
    for i in range(base.size()):
        var p: Vector2 = base[i] * size
        low.append(Vector3(p.x, -0.06, p.y))
        high.append(Vector3(p.x * 0.90, size * [0.30, 0.42, 0.34, 0.20, 0.26, 0.22][i], p.y * 0.88))
    loft([low, high], "concrete", 0.92, false, true, "concrete", 1.08)
    for i in range(bars):
        var s: float = size * (0.18 + 0.16 * float(i))
        tube([Vector3(s, size * 0.24, -0.05), Vector3(s + size * 0.32, size * (0.34 + 0.16 * float(i)), 0.02), Vector3(s + size * 0.52, size * (0.60 + 0.1 * float(i)), size * 0.18)], 0.028, "rust", 4)
    pop()
