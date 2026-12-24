extends RefCounted
## Facet-by-facet solid builder for BASE equipment.
##
## A BASE facility draws a 3px black seam wherever two mesh instances meet.
## Small stacked boxes therefore collapse into black clots at 33.7px/m. This
## builder keeps one mechanical casting in ONE mesh: chamfers, recesses,
## steps and painted panels live inside the mesh and create no extra seam.
##
## Coordinates are BASE local metres, +Z is the operating face, +Y is up.
## Paint comes from the established BASE palette. Vertex colours are linear
## light values divided by GAIN; the "paint" material multiplies GAIN back.
const GAIN := 0.80

static var _swatches: Dictionary = {}
static var _neutrals: Dictionary = {}

var _st := SurfaceTool.new()
var _stack: Array[Transform3D] = []
var _frame := Transform3D.IDENTITY
var triangles: int = 0
var _points := PackedVector3Array()
# Rotating parts must not carry a painted light direction.
var spinning: bool = false
# Value separation between site layers: facilities stand out from the dark
# deck, small yard props step back. Only paint strength changes, not hue.
var neutral_gain: float = 1.0
var accent_gain: float = 1.0


func _init() -> void:
    _st.begin(Mesh.PRIMITIVE_TRIANGLES)


func finish() -> ArrayMesh:
    _st.index()
    var mesh: ArrayMesh = _st.commit()
    mesh.set_meta("rf_boxes", _cell_boxes())
    return mesh


# One casting replaces many small parts, so its single AABB contains large
# empty corners. The facility name layout projects these cells instead.
func _cell_boxes() -> Array:
    var whole := AABB(_points[0], Vector3.ZERO)
    for p in _points:
        whole = whole.expand(p)
    var cells: Dictionary = {}
    var size: Vector3 = whole.size.max(Vector3.ONE * 0.001)
    for p in _points:
        var u: Vector3 = (p - whole.position) / size
        var key := Vector3i(mini(int(u.x * 3.0), 2), mini(int(u.y * 4.0), 3), mini(int(u.z * 3.0), 2))
        cells[key] = (cells[key] as AABB).expand(p) if cells.has(key) else AABB(p, Vector3.ZERO)
    return cells.values()


# ---- local frames ---------------------------------------------------------
func push(at: Vector3, angles: Vector3 = Vector3.ZERO, stretch: Vector3 = Vector3.ONE) -> void:
    _stack.append(_frame)
    _frame = _frame * Transform3D(Basis.from_euler(angles) * Basis.from_scale(stretch), at)


func push_axis(at: Vector3, y_axis: Vector3) -> void:
    # The new local +Y follows y_axis. Used for shafts, booms and pipes.
    _stack.append(_frame)
    _frame = _frame * Transform3D(Basis(Quaternion(Vector3.UP, y_axis.normalized())), at)


func pop() -> void:
    _frame = _stack.pop_back()


# ---- paint ----------------------------------------------------------------
static func swatch(tint: String) -> Color:
    if not _swatches.has(tint):
        var source: Dictionary = load("res://scripts/sera_base_architecture.gd").COLORS
        # Seams between castings are gone, so large dark faces meet without
        # an ink line. Lift the neutrals towards the established blue-grey
        # and keep coloured paint saturated.
        var c := Color(str(source.get(tint, "#9ba8b1")))
        _neutrals[tint] = c.v < 0.70 and (c.s < 0.42 or c.v < 0.25)
        c = c.lerp(Color("#8fa0b0"), 0.05 if tint == "void" else 0.13) if c.s < 0.42 and c.v < 0.62 else c
        _swatches[tint] = c.srgb_to_linear() * (1.36 if tint != "void" else 1.0)
    return _swatches[tint]


func _paint(tint: String, tone: float, normal: Vector3) -> Color:
    var c: Color = swatch(tint)
    # Broad, quiet facet separation. Real lamps and the sun still light it.
    var light: float = 1.0 if spinning else (0.90 + 0.26 * maxf(normal.y, 0.0)
        - 0.26 * maxf(-normal.y, 0.0) + 0.06 * maxf(normal.z, 0.0)
        - 0.10 * maxf(normal.x, 0.0) - 0.02 * maxf(-normal.x, 0.0))
    var k: float = tone * light / GAIN * (neutral_gain if _neutrals[tint] else accent_gain)
    return Color(clampf(c.r * k, 0.0, 1.0), clampf(c.g * k, 0.0, 1.0),
        clampf(c.b * k, 0.0, 1.0), 1.0)


# ---- faces ----------------------------------------------------------------
func face(points: Array, outward: Vector3, tint: String, tone: float = 1.0) -> void:
    # Convex polygon. Winding is derived from the outward hint, so mirrored
    # frames remain correct.
    var p: Array[Vector3] = []
    for raw in points:
        p.append(_frame * (raw as Vector3))
    var hint: Vector3 = _frame.basis * outward
    var normal := Vector3.ZERO
    for i in range(1, p.size() - 1):
        normal += (p[i] - p[0]).cross(p[i + 1] - p[0])
    if normal.length_squared() < 1e-14:
        return
    normal = normal.normalized()
    var flipped: bool = normal.dot(hint) < 0.0
    if flipped:
        normal = -normal
    var paint: Color = _paint(tint, tone, normal)
    for i in range(1, p.size() - 1):
        var a: Vector3 = p[0]
        var b: Vector3 = p[i + 1] if flipped else p[i]
        var c: Vector3 = p[i] if flipped else p[i + 1]
        if (b - a).cross(c - a).length_squared() < 1e-14:
            continue
        # Godot treats clockwise winding as front-facing.
        for v in [a, c, b]:
            var q: Vector3 = v
            var uv: Vector2
            if absf(normal.y) > 0.55:
                uv = Vector2(q.x, q.z)
            elif absf(normal.x) > absf(normal.z):
                uv = Vector2(q.z, -q.y)
            else:
                uv = Vector2(q.x, -q.y)
            _st.set_normal(normal)
            _st.set_uv(uv * 0.42 + Vector2(0.37, 0.61))
            _st.set_color(paint)
            _st.add_vertex(q)
            _points.append(q)
        triangles += 1


func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, outward: Vector3,
        tint: String, tone: float = 1.0) -> void:
    face([a, b, c, d], outward, tint, tone)


# Loft through rings of equal size, listed from start to finish.
func loft(rings: Array, tint: String, tone: float = 1.0, cap_start: bool = false,
        cap_end: bool = true, cap_tint: String = "", cap_tone: float = 1.0) -> void:
    for i in range(rings.size() - 1):
        var lower: Array = rings[i]
        var upper: Array = rings[i + 1]
        var middle: Vector3 = (_center(lower) + _center(upper)) * 0.5
        for j in range(lower.size()):
            var k: int = (j + 1) % lower.size()
            var patch: Vector3 = (lower[j] + lower[k] + upper[j] + upper[k]) * 0.25
            face([lower[j], lower[k], upper[k], upper[j]], patch - middle, tint, tone)
    var end_tint: String = tint if cap_tint.is_empty() else cap_tint
    var along: Vector3 = _center(rings[-1]) - _center(rings[0])
    if cap_start:
        face(rings[0], -along, end_tint, cap_tone)
    if cap_end:
        face(rings[-1], along, end_tint, cap_tone)


static func _center(ring: Array) -> Vector3:
    var total := Vector3.ZERO
    for p in ring:
        total += p
    return total / float(ring.size())


# ---- solids ---------------------------------------------------------------
# Upright casting. "edge" chamfers the top rim and catches the highlight;
# "clip" cuts the four vertical corners. The hidden underside is omitted.
func box(at: Vector3, size: Vector3, tint: String, edge: float = 0.0,
        clip: float = 0.0, top: String = "", tone: float = 1.0,
        taper: float = 0.0, underside: bool = false) -> void:
    var h: Vector3 = size * 0.5
    var foot: Array = _outline(h.x, h.z, clip, at + Vector3(0, -h.y, 0))
    var shoulder: Array = _outline(h.x - taper, h.z - taper, clip, at + Vector3(0, h.y - edge, 0))
    for j in range(foot.size()):
        var k: int = (j + 1) % foot.size()
        var out: Vector3 = (foot[j] + foot[k]) * 0.5 - at
        out.y = 0.0
        face([foot[j], foot[k], shoulder[k], shoulder[j]], out, tint, tone)
    var crown: Array = shoulder
    if edge > 0.0:
        crown = _outline(h.x - taper - edge, h.z - taper - edge,
            maxf(0.0, clip - edge * 0.4), at + Vector3(0, h.y, 0))
        for j in range(shoulder.size()):
            var k: int = (j + 1) % shoulder.size()
            var out: Vector3 = (shoulder[j] + shoulder[k]) * 0.5 - at
            out.y = h.y
            face([shoulder[j], shoulder[k], crown[k], crown[j]], out,
                tint if top.is_empty() else top, tone * 1.32)
    face(crown, Vector3.UP, tint if top.is_empty() else top, tone)
    if underside:
        face(foot, Vector3.DOWN, tint, tone)


static func _outline(x: float, z: float, clip: float, at: Vector3) -> Array:
    if clip <= 0.0001:
        return [at + Vector3(-x, 0, z), at + Vector3(x, 0, z),
            at + Vector3(x, 0, -z), at + Vector3(-x, 0, -z)]
    return [at + Vector3(-x + clip, 0, z), at + Vector3(x - clip, 0, z),
        at + Vector3(x, 0, z - clip), at + Vector3(x, 0, -z + clip),
        at + Vector3(x - clip, 0, -z), at + Vector3(-x + clip, 0, -z),
        at + Vector3(-x, 0, -z + clip), at + Vector3(-x, 0, z - clip)]


# Extruded side profile. The polygon is drawn in local XY and runs along Z.
func prism(profile: Array, z0: float, z1: float, tint: String,
        cap: String = "", tone: float = 1.0, bevel: float = 0.0,
        both_caps: bool = true, cap_tone: float = 1.0) -> void:
    var points := PackedVector2Array()
    for raw in profile:
        points.append(raw as Vector2)
    var area: float = 0.0
    for i in range(points.size()):
        var n: Vector2 = points[(i + 1) % points.size()]
        area += points[i].x * n.y - n.x * points[i].y
    if area < 0.0:
        points.reverse()
    var count: int = points.size()
    var normals: Array[Vector2] = []
    for i in range(count):
        var d: Vector2 = (points[(i + 1) % count] - points[i]).normalized()
        normals.append(Vector2(d.y, -d.x))
    for i in range(count):
        var a: Vector2 = points[i]
        var b: Vector2 = points[(i + 1) % count]
        var n := Vector3(normals[i].x, normals[i].y, 0)
        quad(Vector3(a.x, a.y, z0), Vector3(b.x, b.y, z0),
            Vector3(b.x, b.y, z1 - bevel), Vector3(a.x, a.y, z1 - bevel), n, tint, tone)
    var front: PackedVector2Array = points
    if bevel > 0.0:
        front = PackedVector2Array()
        for i in range(count):
            var n0: Vector2 = normals[(i + count - 1) % count]
            var n1: Vector2 = normals[i]
            front.append(points[i] - (n0 + n1) * bevel / maxf(0.35, 1.0 + n0.dot(n1)))
        for i in range(count):
            var k: int = (i + 1) % count
            quad(Vector3(points[i].x, points[i].y, z1 - bevel),
                Vector3(points[k].x, points[k].y, z1 - bevel),
                Vector3(front[k].x, front[k].y, z1), Vector3(front[i].x, front[i].y, z1),
                Vector3(normals[i].x, normals[i].y, 1.0), tint, tone * 1.28)
    var cap_tint: String = tint if cap.is_empty() else cap
    var order := Geometry2D.triangulate_polygon(front)
    for i in range(0, order.size(), 3):
        face([Vector3(front[order[i]].x, front[order[i]].y, z1),
            Vector3(front[order[i + 1]].x, front[order[i + 1]].y, z1),
            Vector3(front[order[i + 2]].x, front[order[i + 2]].y, z1)],
            Vector3.BACK, cap_tint, cap_tone)
    if both_caps:
        order = Geometry2D.triangulate_polygon(points)
        for i in range(0, order.size(), 3):
            face([Vector3(points[order[i]].x, points[order[i]].y, z0),
                Vector3(points[order[i + 1]].x, points[order[i + 1]].y, z0),
                Vector3(points[order[i + 2]].x, points[order[i + 2]].y, z0)],
                Vector3.FORWARD, cap_tint, cap_tone)


# Turned part around local +Y. Profile entries are [radius, height, tint?,
# tone?]; walk up the outside, across the lip and down the bore. The colour
# of an entry paints the band that ENDS at it.
func lathe(at: Vector3, profile: Array, sides: int, tint: String,
        cap_top: bool = true, cap_bottom: bool = false, phase: float = -1.0,
        arc_from: int = 0, arc_to: int = -1) -> void:
    var turn: float = (PI / float(sides)) if phase < 0.0 else phase
    var last: int = sides if arc_to < 0 else arc_to
    for i in range(1, profile.size()):
        var low: Array = profile[i - 1]
        var high: Array = profile[i]
        var band: String = str(high[2]) if high.size() > 2 and str(high[2]) != "" else tint
        var tone: float = float(high[3]) if high.size() > 3 else 1.0
        for s in range(arc_from, last):
            var a0: float = turn + TAU * float(s) / float(sides)
            var a1: float = turn + TAU * float(s + 1) / float(sides)
            var u0 := Vector3(sin(a0), 0, cos(a0))
            var u1 := Vector3(sin(a1), 0, cos(a1))
            var out: Vector3 = (u0 + u1).normalized() * (float(high[1]) - float(low[1])) \
                + Vector3.UP * (float(low[0]) - float(high[0]))
            var ring: Array = [at + u0 * float(low[0]) + Vector3.UP * float(low[1]),
                at + u1 * float(low[0]) + Vector3.UP * float(low[1]),
                at + u1 * float(high[0]) + Vector3.UP * float(high[1]),
                at + u0 * float(high[0]) + Vector3.UP * float(high[1])]
            if float(low[0]) < 0.0005:
                ring.remove_at(1)
            elif float(high[0]) < 0.0005:
                ring.remove_at(3)
            face(ring, out, band, tone)
    if cap_top and float(profile[-1][0]) > 0.0005:
        _disc(at, profile[-1], sides, turn, Vector3.UP, tint)
    if cap_bottom and float(profile[0][0]) > 0.0005:
        _disc(at, profile[0], sides, turn, Vector3.DOWN, tint)


func _disc(at: Vector3, entry: Array, sides: int, turn: float, up: Vector3, tint: String) -> void:
    var rim: Array = []
    for s in range(sides):
        var a: float = turn + TAU * float(s) / float(sides)
        rim.append(at + Vector3(sin(a), 0, cos(a)) * float(entry[0]) + Vector3.UP * float(entry[1]))
    face(rim, up, str(entry[2]) if entry.size() > 2 and str(entry[2]) != "" else tint,
        float(entry[3]) if entry.size() > 3 else 1.0)


# Straight shaft or roller between two points.
func shaft(a: Vector3, b: Vector3, radius: float, tint: String, sides: int = 8,
        caps: bool = true, end_radius: float = -1.0, tone: float = 1.0) -> void:
    push_axis(a, b - a)
    var length: float = (b - a).length()
    var tip: float = radius if end_radius < 0.0 else end_radius
    lathe(Vector3.ZERO, [[radius, 0.0], [tip, length, tint, tone]], sides, tint, caps, caps)
    pop()


# One continuous mitred pipe, hose or railing.
func tube(path: Array, radius: float, tint: String, sides: int = 6,
        caps: bool = false, tone: float = 1.0) -> void:
    var count: int = path.size()
    var rings: Array = []
    var side := Vector3.ZERO
    for i in range(count):
        var before: Vector3 = (path[i] - path[i - 1]).normalized() if i > 0 else (path[1] - path[0]).normalized()
        var after: Vector3 = (path[i + 1] - path[i]).normalized() if i < count - 1 else before
        var along: Vector3 = (before + after).normalized()
        if side == Vector3.ZERO:
            side = along.cross(Vector3.UP if absf(along.y) < 0.9 else Vector3.BACK).normalized()
        side = (side - along * side.dot(along)).normalized()
        var other: Vector3 = along.cross(side).normalized()
        var miter: float = 1.0 / maxf(0.55, along.dot(before))
        var bend: Vector3 = (after - before)
        bend = bend.normalized() if bend.length_squared() > 1e-6 else Vector3.ZERO
        var ring: Array = []
        for s in range(sides):
            var a: float = TAU * (float(s) + 0.5) / float(sides)
            var arm: Vector3 = side * cos(a) + other * sin(a)
            arm += bend * arm.dot(bend) * (miter - 1.0)
            ring.append(path[i] + arm * radius)
        rings.append(ring)
    for i in range(count - 1):
        for s in range(sides):
            var k: int = (s + 1) % sides
            var middle: Vector3 = (path[i] + path[i + 1]) * 0.5
            var patch: Vector3 = (rings[i][s] + rings[i][k] + rings[i + 1][s] + rings[i + 1][k]) * 0.25
            face([rings[i][s], rings[i][k], rings[i + 1][k], rings[i + 1][s]], patch - middle, tint, tone)
    if caps:
        face(rings[0], path[0] - path[1], tint, tone)
        face(rings[-1], path[-1] - path[-2], tint, tone)


# Tapered structural arm between two joints. "up" is the direction of its
# depth. Each long edge is chamfered so both web and flange stay readable.
func girder(a: Vector3, b: Vector3, start: Vector2, finish: Vector2, tint: String,
        up: Vector3 = Vector3.UP, bevel: float = 0.22, web: String = "",
        tone: float = 1.0) -> void:
    var along: Vector3 = (b - a).normalized()
    var side: Vector3 = along.cross(up).normalized()
    var top: Vector3 = side.cross(along).normalized()
    var rings: Array = []
    for end in [[a, start], [b, finish]]:
        var p: Vector3 = end[0]
        var half: Vector2 = (end[1] as Vector2) * 0.5
        var cut: float = minf(half.x, half.y) * bevel * 2.0
        var ring: Array = []
        for c in [Vector2(half.x, half.y - cut), Vector2(half.x - cut, half.y),
                Vector2(-half.x + cut, half.y), Vector2(-half.x, half.y - cut),
                Vector2(-half.x, -half.y + cut), Vector2(-half.x + cut, -half.y),
                Vector2(half.x - cut, -half.y), Vector2(half.x, -half.y + cut)]:
            ring.append(p + side * c.x + top * c.y)
        rings.append(ring)
    loft(rings, tint, tone, true, true)
    if web.is_empty():
        return
    # Sunken-looking web plate on both sides, painted a darker tone.
    for s in [-1.0, 1.0]:
        var w0: float = start.x * 0.5 + 0.004
        var w1: float = finish.x * 0.5 + 0.004
        var d0: float = start.y * (0.5 - bevel) * 0.78
        var d1: float = finish.y * (0.5 - bevel) * 0.78
        var p0: Vector3 = a.lerp(b, 0.20) + side * s * lerpf(w0, w1, 0.20)
        var p1: Vector3 = a.lerp(b, 0.82) + side * s * lerpf(w0, w1, 0.82)
        quad(p0 - top * d0, p1 - top * d1, p1 + top * d1, p0 + top * d0, side * s, web, 0.9)


# ---- surface work, drawn on the local XY plane and facing local +Z --------
# Raised frame around a sunken plate: hatch, armour cassette, service door.
func panel(at: Vector3, size: Vector2, rim: float, depth: float, tint: String,
        plate: String, clip: float = 0.0, plate_tone: float = 0.92) -> void:
    var outer: Array = _rect(at, size * 0.5, clip)
    var inner: Array = _rect(at, size * 0.5 - Vector2(rim, rim), maxf(0.0, clip - rim * 0.45))
    var lift := Vector3(0, 0, depth)
    for j in range(outer.size()):
        var k: int = (j + 1) % outer.size()
        var out: Vector3 = (outer[j] + outer[k]) * 0.5 - at
        quad(outer[j], outer[k], outer[k] + lift, outer[j] + lift, out, tint, 1.05)
        quad(outer[j] + lift, outer[k] + lift, inner[k] + lift, inner[j] + lift, Vector3.BACK, tint, 1.12)
        quad(inner[j] + lift, inner[k] + lift, inner[k] + lift * 0.15, inner[j] + lift * 0.15, -out, tint, 0.62)
    var floor: Array = []
    for p in inner:
        floor.append(p + lift * 0.15)
    face(floor, Vector3.BACK, plate, plate_tone)


static func _rect(at: Vector3, half: Vector2, clip: float) -> Array:
    if clip <= 0.0001:
        return [at + Vector3(-half.x, -half.y, 0), at + Vector3(half.x, -half.y, 0),
            at + Vector3(half.x, half.y, 0), at + Vector3(-half.x, half.y, 0)]
    return [at + Vector3(-half.x + clip, -half.y, 0), at + Vector3(half.x - clip, -half.y, 0),
        at + Vector3(half.x, -half.y + clip, 0), at + Vector3(half.x, half.y - clip, 0),
        at + Vector3(half.x - clip, half.y, 0), at + Vector3(-half.x + clip, half.y, 0),
        at + Vector3(-half.x, half.y - clip, 0), at + Vector3(-half.x, -half.y + clip, 0)]


func decal(at: Vector3, size: Vector2, tint: String, tone: float = 1.0) -> void:
    face(_rect(at, size * 0.5, 0.0), Vector3.BACK, tint, tone)


# Dark opening with sloped blades that catch the light on their upper face.
func louver(at: Vector3, size: Vector2, blades: int, depth: float, tint: String,
        gap: String = "void") -> void:
    decal(at, size, gap, 0.8)
    var pitch: float = size.y / float(blades)
    for i in range(blades):
        var y: float = -size.y * 0.5 + pitch * (float(i) + 0.42)
        var w: float = size.x * 0.5
        quad(at + Vector3(-w, y + pitch * 0.40, 0.005), at + Vector3(w, y + pitch * 0.40, 0.005),
            at + Vector3(w, y - pitch * 0.10, depth), at + Vector3(-w, y - pitch * 0.10, depth),
            Vector3(0, 0.8, 0.6), tint, 1.18)
        quad(at + Vector3(-w, y - pitch * 0.10, depth), at + Vector3(w, y - pitch * 0.10, depth),
            at + Vector3(w, y - pitch * 0.26, depth * 0.72), at + Vector3(-w, y - pitch * 0.26, depth * 0.72),
            Vector3(0, -0.3, 0.9), tint, 0.72)


# Warning chevrons for moving edges and vehicle lips only.
func hazard(at: Vector3, size: Vector2, count: int, light: String = "caution",
        dark: String = "void") -> void:
    decal(at, size, dark, 1.0)
    var step: float = size.x / float(count)
    var h: float = size.y * 0.5
    for i in range(count):
        var x: float = -size.x * 0.5 + step * (float(i) + 0.10)
        var w: float = step * 0.48
        var lean: float = minf(step * 0.40, size.y)
        face([at + Vector3(x, -h, 0.004), at + Vector3(x + w, -h, 0.004),
            at + Vector3(x + w + lean, h, 0.004), at + Vector3(x + lean, h, 0.004)],
            Vector3.BACK, light, 1.0)
