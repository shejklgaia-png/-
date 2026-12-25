extends "res://scripts/sera_worksite_sculpt.gd"
## Casting builder for the NEXUS command room. The room is unlit at run time:
## every face receives the light of the room's own lamps here, once, from its
## place in the hall. Signs and displays reuse the approved R6 atlas; plain
## paint samples the white swatch of the same atlas, so one material serves all.
const ATLAS := 2048.0
const SWATCH := Vector2(1568.0, 336.0) / ATLAS
const ROOM_LAMPS := {
    "sys_lamp": "#58e6cf", "arc_lamp": "#7ff0ac", "trn_lamp": "#ffc46e", "gate_lamp": "#8fe0ff", "ice_lamp": "#cfeefa",
}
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
# Pose of the piece being cast, for lighting only.
var world := Transform3D.IDENTITY
# 1 near the visitor, falling with depth, so the hall recedes.
var depth_floor: float = 0.70
var _at := Vector3.ZERO
var _uvs := PackedVector2Array()
var _marks := PackedInt32Array([0])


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
    var c: Color = paint_of(tint)
    var n: Vector3 = (world.basis * normal).normalized()
    var k: float = 0.50 + 0.15 * maxf(n.y, 0.0) - 0.16 * maxf(-n.y, 0.0) + 0.09 * maxf(n.z, 0.0) - 0.07 * absf(n.x)
    k *= lerpf(1.0, depth_floor, smoothstep(2.0, -24.0, _at.z))
    var total := Vector3(k, k * 1.01, k * 1.03)
    for row: Array in LIGHTS:
        var to: Vector3 = (row[0] as Vector3) - _at
        var span: float = to.length()
        if span >= float(row[1]):
            continue
        var fall: float = 1.0 - span / float(row[1])
        var level: float = maxf(n.dot(to / maxf(span, 0.01)) * 0.8 + 0.2, 0.0) * fall * float(row[3])
        var l := Color(str(row[2]))
        total += Vector3(l.r, l.g, l.b) * level
    total *= tone
    return Color(clampf(c.r * total.x, 0, 1), clampf(c.g * total.y, 0, 1), clampf(c.b * total.z, 0, 1), 1.0)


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
    var groups: Array = []
    for i in range(_marks.size() - 1):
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
