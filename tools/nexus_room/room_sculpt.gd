extends "res://scripts/sera_worksite_sculpt.gd"
## Builder for the NEXUS command room. The room is unlit at run time: every
## face receives the light of the room's own lamps here, once, from its place
## in the hall. The original machines are taken over whole (`adopt`) and
## heavier ironwork is added round them. Stamped plates, signs and displays
## come from the original atlas; plain paint samples its white swatch, so one
## material serves all.
const ATLAS := 2048.0
const SWATCH := Vector2(1568.0, 336.0) / ATLAS
const ROOM_LAMPS := {
    "sys_lamp": "#58e6cf", "arc_lamp": "#7ff0ac", "trn_lamp": "#ffc46e", "gate_lamp": "#8fe0ff", "ice_lamp": "#cfeefa",
}
# Iron of the original hall: navy steel, kept close to its first saturation.
const IRON := {
    "iron_bk": "#0f1823", "iron_dk": "#1a2938", "iron_lo": "#293c50", "iron": "#3b536b", "iron_hi": "#567390", "iron_ed": "#7893ab",
    "ochre": "#a5854f", "frost": "#86a0a6", "frost_dk": "#5b757c", "sand": "#a3988a", "sand_dk": "#756a5e", "moss": "#4f6f6a",
}
# Lens blocks of the atlas, tinted by vertex colour.
const LENS := Rect2(1536, 1856, 256, 64)
# at, reach, colour, strength. World coordinates of command_nexus.
const LIGHTS: Array = [
    [Vector3(0, 6.9, -4.75), 8.5, "#a9dcf0", 0.95],
    [Vector3(0, 0.6, -4.75), 4.6, "#7fdcf5", 0.55],
    [Vector3(4.2, 9.2, -8.5), 9.0, "#c3dbe6", 0.45], [Vector3(-4.2, 9.2, -8.5), 9.0, "#c3dbe6", 0.45],
    [Vector3(4.2, 9.2, -16.0), 9.0, "#c3dbe6", 0.42], [Vector3(-4.2, 9.2, -16.0), 9.0, "#c3dbe6", 0.42],
    [Vector3(4.2, 9.2, -0.5), 10.0, "#c3dbe6", 0.50], [Vector3(-4.2, 9.2, -0.5), 10.0, "#c3dbe6", 0.50],
    [Vector3(5.6, 4.4, -21.6), 5.6, "#8fe0ff", 0.70],
    [Vector3(-4.95, 5.0, -10.4), 3.6, "#9ff2c4", 0.55],
    # Key from behind the visitor: fronts of the two near terminals.
    [Vector3(-0.4, 6.8, 11.0), 13.0, "#d6e4ea", 0.55],
    # Screens onto their own desks. These poses travel with the piece.
    [Vector3(-1.10, 1.62, 5.34), 1.45, "#58e6cf", 0.62],
    [Vector3(0.82, 2.10, 5.55), 1.55, "#ffc46e", 0.66],
    [Vector3(-4.95, 4.35, -11.2), 1.9, "#7ff0ac", 0.60],
    # Light coming up the launch tube onto its frames.
    [Vector3(6.75, 4.2, -27.0), 3.2, "#5fb8ee", 0.85],
]
# Paint of every machine and frame: the navy of the original hall is brought to
# this steel: x hue, y saturation. Lamps are not touched.
static var steel := Vector2(0.575, 0.21)
# Hue where the navy of this piece begins; lower takes in its blue-greens.
var navy_from: float = 0.545
var steel_share: float = 1.0
# Beside strong cyan lamps their light is held to the same steel. 0: as it falls.
var calm: float = 0.0
# Set for a piece that is all lamp: its paint stays as it was.
var lamps: bool = false
# Pose of the piece being cast, for lighting only.
var world := Transform3D.IDENTITY
# 1 near the visitor, falling with depth, so the hall recedes.
var depth_floor: float = 0.70
var _at := Vector3.ZERO
var _uvs := PackedVector2Array()
var _marks := PackedInt32Array([0])
# Selection clusters that came with adopted parts, and the mark spans they fill.
var _groups: Array = []
var _taken: Array = []


# Navy to steel at the same brightness, all of it to one even saturation.
# Pale cyan housings, other hues and lamps stay. from: where the navy begins;
# iron: known not to be a lamp.
static func temper(c: Color, share: float = 1.0, from: float = 0.545, iron: bool = false) -> Color:
    var h: float = c.h
    var w: float = smoothstep(from, from + 0.02, h) * (1.0 - smoothstep(0.68, 0.73, h))
    if not iron:
        w *= 1.0 - smoothstep(0.42, 0.58, c.s) * smoothstep(0.55, 0.70, c.v)
    if w <= 0.0 or c.s < 0.02:
        return c
    var s: float = lerpf(c.s, steel.y, smoothstep(0.03, 0.20, c.s)) * share
    var to := Color.from_hsv(steel.x, minf(s, c.s), c.v, c.a)
    var k: float = c.get_luminance() / maxf(to.get_luminance(), 0.001)
    to = Color(minf(to.r * k, 1), minf(to.g * k, 1), minf(to.b * k, 1), c.a)
    return c.lerp(to, w)


func face(points: Array, outward: Vector3, tint: String, tone: float = 1.0) -> void:
    var middle := Vector3.ZERO
    for p in points:
        middle += _frame * (p as Vector3)
    _at = world * (middle / float(points.size()))
    super.face(points, outward, tint, tone)
    while _uvs.size() < _points.size():
        _uvs.append(SWATCH)


func _paint(tint: String, tone: float, normal: Vector3) -> Color:
    if ROOM_LAMPS.has(tint) or LAMPS.has(tint):
        var glow := Color(str(ROOM_LAMPS.get(tint, LAMPS.get(tint, "#ffffff"))))
        return Color(minf(glow.r * tone, 1), minf(glow.g * tone, 1), minf(glow.b * tone, 1), 1.0)
    var c: Color = temper(Color(str(IRON[tint])) if IRON.has(tint) else paint_of(tint), steel_share, navy_from)
    var total: Vector3 = _light(normal, _at) * tone
    return _calmed(c, Color(clampf(c.r * total.x, 0, 1), clampf(c.g * total.y, 0, 1), clampf(c.b * total.z, 0, 1), 1.0))


# Dark iron only: lenses, glass and pale plates take the lamp light as it is.
func _calmed(paint: Color, lit: Color) -> Color:
    return temper(lit, calm, 0.49, true) if calm > 0.0 and paint.v < 0.72 and paint.s > 0.05 else lit


# Light of the hall on one face. at is in world coordinates.
func _light(normal: Vector3, at: Vector3) -> Vector3:
    var n: Vector3 = (world.basis * normal).normalized()
    var k: float = 0.50 + 0.15 * maxf(n.y, 0.0) - 0.16 * maxf(-n.y, 0.0) + 0.09 * maxf(n.z, 0.0) - 0.07 * absf(n.x)
    k *= lerpf(1.0, depth_floor, smoothstep(2.0, -24.0, at.z))
    var total := Vector3(k, k * 1.01, k * 1.03)
    for row: Array in LIGHTS:
        var to: Vector3 = (row[0] as Vector3) - at
        var span: float = to.length()
        if span >= float(row[1]):
            continue
        var fall: float = 1.0 - span / float(row[1])
        var level: float = maxf(n.dot(to / maxf(span, 0.01)) * 0.8 + 0.2, 0.0) * fall * float(row[3])
        var l := Color(str(row[2]))
        total += Vector3(l.r, l.g, l.b) * level
    return total


# Original part, taken over triangle by triangle: shape and stamped art stay,
# paint loses saturation, every face gets the light of the hall. Lamps keep
# their colour. grade: [saturation, value]; amber true keeps amber as a lamp.
func adopt(mesh: Mesh, grade: Array = [0.90, 1.0], amber: bool = true, drop: Callable = Callable()) -> void:
    var arrays: Array = mesh.surface_get_arrays(0)
    var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
    var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
    var paint: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
    var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
    if mesh.has_meta("nexus_selection_local_groups"):
        _groups.append_array(mesh.get_meta("nexus_selection_local_groups"))
    for i in range(0, index.size(), 3):
        var p: Array = [_frame * v[index[i]], _frame * v[index[i + 1]], _frame * v[index[i + 2]]]
        var middle: Vector3 = (p[0] + p[1] + p[2]) / 3.0
        var n: Vector3 = ((p[2] - p[0]) as Vector3).cross(p[1] - p[0]).normalized()
        if drop.is_valid() and drop.call(middle, n):
            continue
        var light: Vector3 = Vector3.ONE.lerp(_light(n, world * middle) / 0.68, 0.62)
        for k in range(3):
            var c: Color = paint[index[i + k]]
            var spot: Vector2 = uv[index[i + k]] * ATLAS
            _st.set_normal(n)
            _st.set_uv(uv[index[i + k]])
            _st.set_color(_regrade(c, light, spot, grade, amber))
            _st.add_vertex(p[k])
            _points.append(p[k])
            _uvs.append(uv[index[i + k]])
        triangles += 1
    _marks.append(_points.size())
    _taken.append(_marks.size() - 2)


func _regrade(c: Color, light: Vector3, spot: Vector2, grade: Array, amber: bool) -> Color:
    var art: bool = c.s < 0.02 and c.v > 0.98
    if art and Rect2(0, 512, 512, 512).has_point(spot) or art and Rect2(1024, 0, 1024, 306).has_point(spot):
        return c
    var warm: bool = c.h < 0.16
    var lamp: bool = c.s >= 0.28 and c.v >= 0.78 or c.s >= 0.50 and c.v >= 0.62 and c.h > 0.38 and c.h < 0.58
    if LENS.has_point(spot) and c.v > 0.6:
        lamp = true
    if lamp and (amber or not warm):
        return c
    var navy: bool = grade.size() > 2 and bool(grade[2]) and c.h > 0.545 and c.h < 0.66 and c.v < 0.60
    var s: float = c.s * (0.92 if navy else float(grade[0]))
    var out := Color.from_hsv(c.h, s, c.v * (0.74 if lamp else 1.0) * float(grade[1]))
    if not lamps:
        out = temper(out, steel_share, navy_from)
    return _calmed(c, Color(clampf(out.r * light.x, 0, 1), clampf(out.g * light.y, 0, 1), clampf(out.b * light.z, 0, 1), 1.0))


# A convex cluster for the tap area and the selection outline.
func cluster() -> void:
    if _marks[-1] != _points.size():
        _marks.append(_points.size())


# Picture from the atlas, corners: bottom left, bottom right, top right, top
# left. rect is in atlas pixels.
func image(a: Vector3, b: Vector3, c: Vector3, d: Vector3, rect: Rect2, paint: Color = Color.WHITE) -> void:
    var uv: Array = [Vector2(rect.position.x, rect.end.y), rect.end, Vector2(rect.end.x, rect.position.y), rect.position]
    var p: Array = [a, b, c, d]
    _tri([p[0], p[1], p[2]], [uv[0], uv[1], uv[2]], paint)
    _tri([p[0], p[2], p[3]], [uv[0], uv[2], uv[3]], paint)


func _tri(p: Array, uv: Array, paint: Color) -> void:
    var q: Array = [_frame * (p[0] as Vector3), _frame * (p[1] as Vector3), _frame * (p[2] as Vector3)]
    var n: Vector3 = ((q[1] - q[0]) as Vector3).cross(q[2] - q[0]).normalized()
    for i in [0, 2, 1]:
        _st.set_normal(n)
        _st.set_uv(uv[i] / ATLAS)
        _st.set_color(paint)
        _st.add_vertex(q[i])
        _points.append(q[i])
        _uvs.append(uv[i] / ATLAS)
    triangles += 1


# Stamped plate of the atlas under room light. Grey art takes the tint; the
# navy art passes "" and keeps its own colour.
func art(a: Vector3, b: Vector3, c: Vector3, d: Vector3, rect: Rect2, outward: Vector3, tint: String = "", tone: float = 1.0) -> void:
    var middle: Vector3 = world * (_frame * ((a + b + c + d) * 0.25))
    var n: Vector3 = (_frame.basis * outward).normalized()
    var l: Vector3 = _light(n, middle) * tone
    var p := Color(1.0, 1.0, 1.0)
    if tint != "":
        p = Color(str(IRON[tint])) if IRON.has(tint) else paint_of(tint)
        l *= 1.55
    else:
        l *= 1.35
    var lit := Color(clampf(p.r * l.x, 0, 1), clampf(p.g * l.y, 0, 1), clampf(p.b * l.z, 0, 1), 1.0)
    image(a, b, c, d, rect, lit)


# Thick plate standing in the XY plane, face to +Z: stamped field, broad
# chamfer, visible edge. at is the middle of the back.
func slab(at: Vector3, size: Vector2, depth: float, rect: Rect2, tint: String, edge: String = "iron_hi", tone: float = 1.0, rim: float = 0.06, sides: bool = true) -> void:
    var h: Vector2 = size * 0.5
    var f: Vector2 = h - Vector2(rim, rim)
    var z0: float = at.z
    var z1: float = at.z + depth - rim * 0.6
    var z2: float = at.z + depth
    var o: Array = [Vector2(-h.x, -h.y), Vector2(h.x, -h.y), Vector2(h.x, h.y), Vector2(-h.x, h.y)]
    var i: Array = [Vector2(-f.x, -f.y), Vector2(f.x, -f.y), Vector2(f.x, f.y), Vector2(-f.x, f.y)]
    var way: Array = [Vector3.DOWN, Vector3.RIGHT, Vector3.UP, Vector3.LEFT]
    var put := func(q: Vector2, z: float) -> Vector3: return Vector3(at.x + q.x, at.y + q.y, z)
    for k in range(4):
        var m: int = (k + 1) % 4
        quad(put.call(o[k], z1), put.call(o[m], z1), put.call(i[m], z2), put.call(i[k], z2), way[k] + Vector3.BACK, edge, tone * [0.80, 0.95, 1.12, 0.95][k])
        if sides:
            quad(put.call(o[k], z0), put.call(o[m], z0), put.call(o[m], z1), put.call(o[k], z1), way[k], "iron_lo", tone)
    if rect.size.x > 0.0:
        art(put.call(i[0], z2), put.call(i[1], z2), put.call(i[2], z2), put.call(i[3], z2), rect, Vector3.BACK, tint, tone)
    else:
        quad(put.call(i[0], z2), put.call(i[1], z2), put.call(i[2], z2), put.call(i[3], z2), Vector3.BACK, tint, tone)


# Slotted round-head screw, the fastener of the original art.
func screw(at: Vector3, out: Vector3, radius: float, tint: String = "iron_ed", turn: float = 0.6) -> void:
    push_axis(at, out)
    push(Vector3.ZERO, Vector3(0, turn, 0))
    lathe(Vector3.ZERO, [[radius, 0.0], [radius * 0.78, radius * 0.48]], 8, tint, true)
    face([Vector3(-radius * 0.66, radius * 0.50, -radius * 0.13), Vector3(radius * 0.66, radius * 0.50, -radius * 0.13), Vector3(radius * 0.66, radius * 0.50, radius * 0.13), Vector3(-radius * 0.66, radius * 0.50, radius * 0.13)], Vector3.UP, "iron_bk", 1.0)
    pop()
    pop()


# Hydraulic ram: barrel, gland, bright rod, blocks at both ends.
func ram(a: Vector3, b: Vector3, radius: float, reach: float = 0.55, tint: String = "iron", sides: int = 8, ends: bool = true) -> void:
    var way: Vector3 = (b - a).normalized()
    var joint: Vector3 = a.lerp(b, reach)
    shaft(a, joint, radius, tint, sides, true)
    shaft(joint - way * radius * 0.9, joint + way * radius * 0.35, radius * 1.22, "iron_hi", sides, true)
    shaft(joint, b, radius * 0.52, "iron_ed", sides, false)
    if ends:
        for p: Vector3 in [a, b]:
            box(p, Vector3.ONE * radius * 2.3, "iron_lo", 0.0)


# Pipe with bolted flanges at the given fractions.
func pipe(a: Vector3, b: Vector3, radius: float, tint: String, flanges: Array, sides: int = 8, collar: String = "iron_hi") -> void:
    shaft(a, b, radius, tint, sides, false)
    var way: Vector3 = (b - a).normalized()
    for f: float in flanges:
        var p: Vector3 = a.lerp(b, f)
        shaft(p - way * radius * 0.28, p + way * radius * 0.28, radius * 1.38, collar, sides, true)


# Round picture laid flat, facing up.
func dial(at: Vector3, radius: float, sides: int, center: Vector2, pixels: float, paint: Color) -> void:
    for i in range(sides):
        var a0: float = TAU * float(i) / float(sides)
        var a1: float = TAU * float(i + 1) / float(sides)
        var u0 := Vector2(sin(a0), cos(a0))
        var u1 := Vector2(sin(a1), cos(a1))
        _tri([at, at + Vector3(u0.x, 0, u0.y) * radius, at + Vector3(u1.x, 0, u1.y) * radius],
            [center, center + u0 * pixels, center + u1 * pixels], paint)


func finish() -> ArrayMesh:
    var arrays: Array = _st.commit_to_arrays()
    arrays[Mesh.ARRAY_TEX_UV] = _uvs
    arrays[Mesh.ARRAY_INDEX] = null
    var tidy := SurfaceTool.new()
    tidy.create_from_arrays(arrays)
    tidy.index()
    var mesh: ArrayMesh = tidy.commit()
    cluster()
    var groups: Array = _groups.duplicate()
    for i in range(_marks.size() - 1):
        if _taken.has(i):
            continue
        var seen: Dictionary = {}
        for j in range(_marks[i], _marks[i + 1]):
            seen[_points[j].snapped(Vector3.ONE * 0.002)] = true
        groups.append(PackedVector3Array(seen.keys()))
    mesh.set_meta("nexus_selection_local_groups", groups)
    return mesh


# Structural frame between an inner and an outer section line.
func frame(inner: Array, outer: Array, z0: float, z1: float, tint: String, bore: String, tones: Array) -> void:
    for i in range(inner.size() - 1):
        var a: Vector2 = inner[i]
        var b: Vector2 = inner[i + 1]
        var c: Vector2 = outer[i + 1]
        var d: Vector2 = outer[i]
        var tone: float = tones[i]
        var way: Vector2 = (a + b) * 0.5 - (c + d) * 0.5
        quad(Vector3(a.x, a.y, z0), Vector3(b.x, b.y, z0), Vector3(b.x, b.y, z1), Vector3(a.x, a.y, z1), Vector3(way.x, way.y, 0), bore, tone)
        quad(Vector3(a.x, a.y, z1), Vector3(b.x, b.y, z1), Vector3(c.x, c.y, z1), Vector3(d.x, d.y, z1), Vector3.BACK, tint, tone)
        quad(Vector3(a.x, a.y, z0), Vector3(b.x, b.y, z0), Vector3(c.x, c.y, z0), Vector3(d.x, d.y, z0), Vector3.FORWARD, tint, tone)
