extends RefCounted
## The three buildings of the starter base. Front is +Z, up is +Y, metres.
## Sizes follow the fixed overview (46 px per metre): nothing smaller than
## 0.15 m is modelled on its own, and what a building is for stands clear of
## the 46 px map pin in front of its door.
const Sculpt = preload("res://scripts/sera_worksite_sculpt.gd")
# Section of the salvaged airlifter hull: two legs and five facets.
const HULL: Array = [Vector2(-2.95, 0.0), Vector2(-2.95, 1.45), Vector2(-2.45, 2.80), Vector2(-1.10, 3.86),
    Vector2(1.10, 3.86), Vector2(2.45, 2.80), Vector2(2.95, 1.45), Vector2(2.95, 0.0)]


static func build(b: Sculpt, kind: String) -> bool:
    match kind:
        "garage_shell": _garage_shell(b)
        "garage_leanto": _garage_leanto(b)
        "garage_bay": _garage_bay(b)
        "garage_leg": _garage_leg(b)
        "garage_arm": _garage_arm(b)
        "garage_hoist": _garage_hoist(b)
        "workshop_frame": _workshop_frame(b)
        "workshop_processor": _workshop_processor(b)
        "workshop_bench": _workshop_bench(b)
        "store_shell": _store_shell(b)
        "store_stock": _store_stock(b)
        "store_crates": _store_crates(b)
        _: return false
    return true


# ---- shared shapes ---------------------------------------------------------
static func _grown(path: Array, d: float) -> Array:
    var result: Array = []
    var last: int = path.size() - 1
    for i in range(path.size()):
        var before: Vector2 = (path[i] - path[maxi(i - 1, 0)]).normalized() if i > 0 else (path[1] - path[0]).normalized()
        var after: Vector2 = (path[mini(i + 1, last)] - path[i]).normalized() if i < last else before
        var n0 := Vector2(-before.y, before.x)
        var n1 := Vector2(-after.y, after.x)
        var p: Vector2 = path[i] + (n0 + n1) * d / maxf(0.35, 1.0 + n0.dot(n1))
        if i == 0 or i == last:
            p.y = path[i].y
        result.append(p)
    return result


# Arched solid between two offsets of the hull section.
static func _arch(b: Sculpt, path: Array, inner: float, outer: float, z0: float, z1: float,
        tint: String, bore: String, front: String, tones: Array = []) -> void:
    var low: Array = _grown(path, inner)
    var top: Array = _grown(path, outer)
    for i in range(path.size() - 1):
        var tone: float = float(tones[i]) if i < tones.size() else 1.0
        var n: Vector2 = top[i + 1] - top[i]
        var out := Vector3(-n.y, n.x, 0)
        b.quad(_v(top[i], z0), _v(top[i + 1], z0), _v(top[i + 1], z1), _v(top[i], z1), out, tint, tone)
        b.quad(_v(low[i], z0), _v(low[i + 1], z0), _v(low[i + 1], z1), _v(low[i], z1), -out, bore)
        b.quad(_v(low[i], z1), _v(low[i + 1], z1), _v(top[i + 1], z1), _v(top[i], z1), Vector3.BACK, front, tone)
        b.quad(_v(low[i], z0), _v(low[i + 1], z0), _v(top[i + 1], z0), _v(top[i], z0), Vector3.FORWARD, front, tone * 0.9)


static func _v(p: Vector2, z: float) -> Vector3:
    return Vector3(p.x, p.y, z)


# Corrugated sheet laid over the parallelogram a, a+along, a+along+down.
# Crest and valley both face outwards, so the ribs read from any side.
static func _ribbed(b: Sculpt, a: Vector3, along: Vector3, down: Vector3, count: int, depth: float,
        out: Vector3, tint: String, tone: float = 1.0) -> void:
    var step: Vector3 = along / float(count)
    var side: Vector3 = step.normalized()
    var lift: Vector3 = out.normalized() * depth
    for i in range(count):
        var p0: Vector3 = a + step * float(i)
        var p1: Vector3 = p0 + step * 0.40
        var p2: Vector3 = p0 + step * 0.50 + lift
        var p3: Vector3 = p0 + step * 0.90 + lift
        var p4: Vector3 = p0 + step
        b.quad(p0, p1, p1 + down, p0 + down, out, tint, tone * 0.70)
        b.quad(p1, p2, p2 + down, p1 + down, out - side, tint, tone * 0.86)
        b.quad(p2, p3, p3 + down, p2 + down, out, tint, tone * 1.10)
        b.quad(p3, p4, p4 + down, p3 + down, out + side, tint, tone * 0.92)
        for e in [Vector3.ZERO, down]:
            b.quad(p1 + e, p2 + e, p3 + e, p4 + e, -down if e == Vector3.ZERO else down, tint, tone * 0.62)
    b.quad(a, a + along, a + along - lift * 0.6, a - lift * 0.6, -down, tint, tone * 0.6)
    b.quad(a + down, a + along + down, a + along + down - lift * 0.6, a + down - lift * 0.6, down, tint, tone * 0.6)


static func _gear(b: Sculpt, at: Vector3, radius: float, teeth: int, thick: float, tint: String, hub: String) -> void:
    b.push(at, Vector3(PI * 0.5, 0, 0))
    b.lathe(Vector3.ZERO, [[radius * 0.82, 0.0], [radius * 0.82, thick], [radius * 0.60, thick, tint, 1.15],
        [radius * 0.52, thick * 0.55, "groove"], [radius * 0.30, thick * 0.55, "trim"], [radius * 0.30, thick * 1.35, hub]], 14, tint, true)
    for i in range(teeth):
        var a: float = TAU * float(i) / float(teeth)
        b.push(Vector3(sin(a), 0, cos(a)) * radius * 0.90 + Vector3(0, thick * 0.5, 0), Vector3(0, a, 0))
        b.box(Vector3.ZERO, Vector3(radius * 0.26, thick, radius * 0.24), tint, 0.0, 0.0, "", 1.08)
        b.pop()
    b.pop()


# ---- garage ----------------------------------------------------------------
static func _garage_shell(b: Sculpt) -> void:
    # Hull skin in three slices of different origin: only the value changes.
    var slices: Array = [[-2.30, -0.86, "trim", [1.05, 1.10, 1.25, 1.35, 1.20, 1.05, 1.0]],
        [-0.86, 0.56, "hull", [0.70, 0.76, 0.84, 0.90, 0.80, 0.70, 0.66]],
        [0.56, 1.95, "blue", [0.78, 0.82, 0.94, 1.02, 0.90, 0.78, 0.72]]]
    for s: Array in slices:
        _arch(b, HULL, -0.10, 0.0, s[0], s[1], s[2], "wall", "trim", s[3])
    # Frame rings between the slices.
    for z in [-2.30, -0.86, 0.56]:
        _arch(b, HULL, -0.26, 0.09, z - 0.09, z + 0.09, "hull_lo", "hull_lo", "hull_lo", [1.0, 1.05, 1.2, 1.3, 1.1, 0.95, 0.9])
    # Main arch: the one heavy frame, brass only on its inner lip.
    _arch(b, HULL, -0.32, 0.20, 1.92, 2.40, "hull", "trim", "hull", [0.70, 1.0, 1.12, 0.86, 1.10, 1.0, 0.72])
    _arch(b, HULL, -0.42, -0.32, 2.02, 2.46, "joint", "joint", "joint")
    # Splice plates where the arch was cut and joined.
    var knots: Array = _grown(HULL, -0.06)
    for i in range(1, 7):
        b.push(_v(knots[i], 2.40), Vector3(PI * 0.5, 0, 0))
        b.lathe(Vector3.ZERO, [[0.36, 0.0], [0.36, 0.07], [0.30, 0.10, "hull_hi", 0.98]], 6, "hull_hi", true)
        b.lathe(Vector3.ZERO, [[0.11, 0.10], [0.11, 0.16, "trim"]], 6, "trim", true)
        b.pop()
    for s in [-1.0, 1.0]:
        b.box(Vector3(s * 2.97, 0.17, 2.16), Vector3(1.02, 0.44, 0.96), "stone_lo", 0.08, 0.18, "stone_lo", 0.86)
        b.box(Vector3(s * 2.95, 0.12, -2.30), Vector3(0.62, 0.34, 0.50), "stone_lo", 0.06, 0.10, "", 0.7)
    # Rear bulkhead: airlifter skin with its frames and three ports.
    var rear: Array = _grown(HULL, -0.10)
    var wall: Array = []
    for p in rear:
        wall.append(_v(p, -2.18))
    b.face(wall, Vector3.BACK, "wall_hi", 0.92)
    var out_wall: Array = []
    for p in _grown(HULL, 0.0):
        out_wall.append(_v(p, -2.40))
    b.face(out_wall, Vector3.FORWARD, "blue", 1.15)
    # Rear service hatch and its two frames: seen when the building is turned.
    b.box(Vector3(0, 1.10, -2.44), Vector3(1.5, 2.2, 0.20), "hull", 0.0, 0.0, "", 1.1)
    b.box(Vector3(0, 1.10, -2.52), Vector3(1.14, 1.82, 0.10), "hull_lo", 0.0, 0.0, "", 1.0)
    for x in [-1.95, 1.95]:
        b.box(Vector3(x, 1.45, -2.44), Vector3(0.20, 2.9, 0.16), "hull", 0.0, 0.0, "", 1.0)
    for x in [-1.75, -0.05, 1.15, 2.30]:
        b.box(Vector3(x, 1.55, -2.10), Vector3(0.18, 3.10 - absf(x) * 0.55, 0.16), "hull_lo", 0.0, 0.0, "", 0.94)
    b.box(Vector3(0, 1.62, -2.08), Vector3(5.3, 0.16, 0.14), "hull_lo", 0.0, 0.0, "", 1.0)
    for x in [-0.90, 0.55, 1.72]:
        b.push(Vector3(x, 1.02, -2.17), Vector3(PI * 0.5, 0, 0))
        b.lathe(Vector3.ZERO, [[0.36, 0.0], [0.34, 0.10], [0.25, 0.10, "hull_hi"], [0.24, 0.03, "trim"]], 10, "hull", true)
        b.pop()
    # The missing hull panel is closed with one oversized corrugated sheet.
    var p0 := Vector3(-2.62, 2.66, 0.0)
    var p1 := Vector3(-0.98, 3.95, 0.0)
    var slope: Vector3 = (p1 - p0).normalized()
    var out := Vector3(-slope.y, slope.x, 0)
    _ribbed(b, Vector3(p1.x, p1.y, -1.10) + slope * 0.10 + out * 0.11, Vector3(0, 0, 2.02), p0 - p1 - slope * 0.32, 7, 0.09, out, "steel", 0.80)
    var side := Vector3(-3.02, 1.42, -2.10)
    _ribbed(b, side, Vector3(0, 0, 1.40), Vector3(0, -1.32, 0), 5, 0.08, Vector3.LEFT, "steel", 0.62)
    # Welded patches: plates off other machines, each at its own angle.
    var haunch: Vector3 = (Vector3(2.45, 2.80, 0) - Vector3(1.10, 3.86, 0)).normalized()
    for row: Array in [[Vector3(-2.74, 2.16, 1.18), Vector3(-0.35, 0.0, 0.0), Vector3(0, 0, 1.0), 0.92, 0.96, "hull_hi", 0.62, 0.16],
            [Vector3(1.86, 3.30, -0.20), haunch, Vector3(0, 0, 1.0), 1.05, 0.90, "wall_hi", 1.15, -0.20], [Vector3(-0.72, 3.88, 1.16), Vector3.RIGHT, Vector3(0, 0, 1.0), 0.62, 0.70, "hull", 0.92, 0.0]]:
        var x_axis: Vector3 = row[1].normalized() if row[1].y != 0.0 or row[1].x > 0.0 else (Vector3(-2.45, 2.80, 0) - Vector3(-2.95, 1.45, 0)).normalized()
        var up: Vector3 = Vector3(0, 0, 1).cross(x_axis)
        b.push(row[0])
        var turn := Basis(up, row[7])
        var ex: Vector3 = turn * x_axis * float(row[3]) * 0.5
        var ez: Vector3 = turn * (row[2] as Vector3) * float(row[4]) * 0.5
        var top: Array = [ex + ez + up * 0.055, ex - ez + up * 0.055, -ex - ez + up * 0.055, -ex + ez + up * 0.055]
        var foot: Array = [ex + ez, ex - ez, -ex - ez, -ex + ez]
        b.loft([foot, top], row[5], float(row[6]) * 0.8, false, true, row[5], row[6])
        b.pop()
    # Ridge light and flue.
    b.box(Vector3(0.10, 3.92, -0.40), Vector3(0.80, 0.18, 2.70), "hull_lo", 0.05, 0.0, "hull")
    for z in [-1.24, -0.40, 0.44]:
        b.box(Vector3(0.10, 4.02, z), Vector3(0.42, 0.04, 0.66), "amber_lamp", 0.0, 0.0, "", 0.98)
    b.lathe(Vector3(1.78, 2.90, -1.55), [[0.30, 0.0], [0.30, 0.42, "trim"], [0.21, 0.52, "hull"], [0.21, 1.62, "hull_lo"], [0.33, 1.70, "hull"], [0.33, 1.92, "hull_lo"], [0.16, 2.06, "hull"]], 8, "hull_lo", true)
    # Floor, ramp and the loose sheets that form the doorstep.
    b.box(Vector3(0, 0.06, -0.10), Vector3(5.72, 0.26, 4.56), "plate_c", 0.0, 0.0, "plate")
    for x in [-1.95, 1.95]:
        b.stripe(Vector2(x, -2.0), Vector2(x, 2.1), 0.07, "groove", 0.196)
    b.stripe(Vector2(-2.6, 1.98), Vector2(2.6, 1.98), 0.10, "joint", 0.198)
    b.quad(Vector3(-1.75, 0.19, 2.18), Vector3(1.75, 0.19, 2.18), Vector3(1.90, 0.045, 2.90), Vector3(-1.90, 0.045, 2.90), Vector3(0, 1, 0.3), "plate_b", 1.06)
    b.quad(Vector3(-1.90, 0.045, 2.90), Vector3(1.90, 0.045, 2.90), Vector3(1.90, -0.06, 2.92), Vector3(-1.90, -0.06, 2.92), Vector3.BACK, "groove", 1.0)
    for row: Array in [[-1.18, 3.60, 1.38, 0.98, 0.05, "plate_b"], [0.32, 3.66, 1.34, 1.06, -0.04, "plate"], [1.66, 3.52, 1.02, 0.82, 0.10, "plate_c"]]:
        b.push(Vector3(row[0], -0.02, row[1]), Vector3(0, row[4], 0))
        b.box(Vector3.ZERO, Vector3(row[2], 0.05, row[3]), "groove", 0.0, 0.12, row[5], 1.12)
        b.pop()


static func _garage_leanto(b: Sculpt) -> void:
    # Left: tarpaulin on two unequal posts, sagging between its battens.
    var rows: Array = [[-2.98, 2.42], [-3.62, 2.20], [-4.22, 1.98], [-4.86, 1.92]]
    var zs: Array = [-1.42, -0.52, 0.38, 1.28]
    for i in range(3):
        for j in range(3):
            var sag: float = [0.0, 0.10, 0.0, 0.0][i]
            var sag2: float = [0.10, 0.0, 0.0][i]
            var a := Vector3(rows[i][0], rows[i][1] - sag * 0.6, zs[j])
            var c := Vector3(rows[i + 1][0], rows[i + 1][1] - sag2 * 0.6, zs[j + 1])
            b.quad(Vector3(a.x, a.y, a.z), Vector3(c.x, c.y, a.z), Vector3(c.x, c.y, c.z), Vector3(a.x, a.y, c.z),
                Vector3.UP, "stone_lo", [0.86, 0.98, 0.80][j])
            b.quad(Vector3(a.x, a.y - 0.05, a.z), Vector3(c.x, c.y - 0.05, a.z), Vector3(c.x, c.y - 0.05, c.z), Vector3(a.x, a.y - 0.05, c.z),
                Vector3.DOWN, "wall", 0.9)
    b.quad(Vector3(-4.86, 1.92, -1.42), Vector3(-4.86, 1.92, 1.28), Vector3(-4.92, 1.60, 1.28), Vector3(-4.92, 1.66, -1.42), Vector3.LEFT, "stone_lo", 0.74)
    b.quad(Vector3(-2.98, 2.42, 1.28), Vector3(-4.86, 1.92, 1.28), Vector3(-4.86, 1.66, 1.32), Vector3(-2.98, 2.16, 1.32), Vector3.BACK, "stone_lo", 0.90)
    b.girder(Vector3(-4.80, -0.05, 1.20), Vector3(-4.80, 1.92, 1.20), Vector2(0.17, 0.17), Vector2(0.17, 0.17), "hull_lo", Vector3.BACK)
    b.shaft(Vector3(-4.74, -0.05, -1.34), Vector3(-4.80, 1.94, -1.34), 0.13, "steel", 8, true, -1.0, 0.8)
    for z in [1.20, -1.34]:
        b.box(Vector3(-4.78, 0.06, z), Vector3(0.52, 0.24, 0.52), "stone_lo", 0.05, 0.10, "", 0.82)
    # Two fuel drums: the only thing stored here, large enough to read.
    for row: Array in [[-3.70, 0.42, 0.98], [-4.18, -0.34, 0.84]]:
        b.lathe(Vector3(row[0], -0.03, row[1]), [[0.31, 0.0], [0.31, 0.30, "hull_lo", row[2]], [0.34, 0.34, "hull"], [0.31, 0.38, "hull"], [0.31, 0.82, "hull_lo", row[2]], [0.34, 0.86, "hull_hi"], [0.27, 0.86, "hull"], [0.27, 0.81, "trim"]], 10, "hull_lo", true)
    # Right: a short corrugated wing, propped on one strut.
    _ribbed(b, Vector3(3.00, 2.30, -1.90), Vector3(0, 0, 2.70), Vector3(0.86, -0.62, 0), 9, 0.07, Vector3(0.58, 0.81, 0), "blue", 0.90)
    b.shaft(Vector3(3.70, -0.05, 0.62), Vector3(3.74, 1.72, 0.62), 0.10, "hull_lo", 6)
    b.shaft(Vector3(3.70, -0.05, -1.70), Vector3(3.74, 1.72, -1.70), 0.10, "hull_lo", 6)


static func _garage_bay(b: Sculpt) -> void:
    # Turntable: the first NEXUS stage. Brightest metal in the yard.
    b.lathe(Vector3(0, 0.19, 0.25), [[1.62, 0.0], [1.62, 0.10, "trim"], [1.50, 0.16, "joint"], [1.46, 0.16, "trim"], [1.46, 0.24, "hull_hi"],
        [1.36, 0.27, "bone"], [1.02, 0.27, "bone", 0.96], [0.98, 0.25, "groove"], [0.92, 0.25, "groove"], [0.88, 0.27, "hull_hi"]], 24, "hull_hi", true)
    for i in range(8):
        var a: float = TAU * (float(i) + 0.5) / 8.0
        b.push(Vector3(sin(a) * 1.19, 0.463, 0.25 + cos(a) * 1.19), Vector3(0, a, 0))
        b.stripe(Vector2(0, -0.12), Vector2(0, 0.12), 0.13, "joint" if i % 2 == 0 else "hull", 0.002)
        b.pop()
    # Terminal on the right-hand side, turned towards the doorway.
    b.push(Vector3(2.12, 0.19, 1.12), Vector3(0, -0.62, 0))
    b.box(Vector3(0, 0.40, 0), Vector3(0.62, 0.80, 0.42), "hull_lo", 0.0, 0.08, "hull")
    b.push(Vector3(0, 0.98, 0.02), Vector3(-0.42, 0, 0))
    b.box(Vector3(0, 0, -0.03), Vector3(0.80, 0.56, 0.12), "trim", 0.0, 0.0, "hull")
    b.decal(Vector3(0, 0, 0.035), Vector2(0.66, 0.42), "cyan_lamp", 0.86)
    b.decal(Vector3(-0.10, 0.07, 0.040), Vector2(0.34, 0.07), "white_lamp", 0.95)
    b.decal(Vector3(0.06, -0.08, 0.040), Vector2(0.42, 0.06), "cyan_lamp", 0.45)
    b.pop()
    b.pop()
    # Tool trolley on the left, brass lid.
    b.push(Vector3(-1.98, 0.19, 1.22), Vector3(0, 0.30, 0))
    b.box(Vector3(0, 0.36, 0), Vector3(0.62, 0.52, 0.46), "hull_lo", 0.04, 0.0, "joint")
    b.box(Vector3(0, 0.44, 0.24), Vector3(0.50, 0.07, 0.03), "hull_hi")
    b.box(Vector3(0, 0.27, 0.24), Vector3(0.50, 0.07, 0.03), "hull_hi")
    for x in [-0.22, 0.22]:
        b.shaft(Vector3(x, 0.09, -0.20), Vector3(x, 0.09, 0.24), 0.09, "rubber", 8)
    b.pop()


# A walker leg on the stand: what the garage is for, legible at 60 pixels.
static func _garage_leg(b: Sculpt) -> void:
    b.push(Vector3(0.02, 0.46, 0.25), Vector3(0, -0.62, 0), Vector3.ONE * 1.12)
    var toe: Array = [Vector2(-0.34, 0.0), Vector2(0.56, 0.0), Vector2(0.56, 0.10), Vector2(0.18, 0.28), Vector2(-0.24, 0.28), Vector2(-0.34, 0.16)]
    b.push(Vector3.ZERO, Vector3(0, -PI * 0.5, 0))
    b.prism(toe, -0.23, 0.23, "bone", "stone", 1.0, 0.04)
    b.pop()
    b.shaft(Vector3(-0.20, 0.36, 0.0), Vector3(0.20, 0.36, 0.0), 0.13, "trim", 8)
    var ring := func(y: float, x: float, z0: float, z1: float) -> Array:
        return [Vector3(-x, y, z1 - 0.06), Vector3(-x + 0.07, y, z1), Vector3(x - 0.07, y, z1), Vector3(x, y, z1 - 0.06), Vector3(x, y, z0), Vector3(-x, y, z0)]
    b.loft([ring.call(0.36, 0.17, -0.15, 0.17), ring.call(0.62, 0.25, -0.27, 0.25), ring.call(1.00, 0.23, -0.20, 0.27), ring.call(1.08, 0.18, -0.14, 0.20)], "bone", 1.04, true, true, "trim")
    b.box(Vector3(0, 0.70, 0.27), Vector3(0.20, 0.42, 0.05), "joint", 0.0)
    b.shaft(Vector3(-0.27, 1.18, 0.0), Vector3(0.27, 1.18, 0.0), 0.17, "trim", 10)
    b.shaft(Vector3(-0.31, 1.18, 0.0), Vector3(0.31, 1.18, 0.0), 0.10, "joint", 8)
    b.box(Vector3(0, 1.20, 0.20), Vector3(0.32, 0.30, 0.12), "hull_hi", 0.04, 0.06)
    b.loft([ring.call(1.26, 0.18, -0.15, 0.15), ring.call(1.40, 0.24, -0.20, 0.22), ring.call(1.62, 0.23, -0.18, 0.20)], "bone", 0.98, true, true, "trim")
    b.lathe(Vector3(0, 1.62, 0), [[0.14, 0.0], [0.14, 0.12, "hull_lo"], [0.08, 0.16, "joint"]], 8, "hull_lo", true)
    b.pop()


static func _garage_arm(b: Sculpt) -> void:
    b.lathe(Vector3(1.88, 0.19, -0.72), [[0.42, 0.0], [0.42, 0.16, "hull_lo"], [0.30, 0.26, "hull"], [0.27, 0.52, "hull"]], 10, "hull", true)
    var shoulder := Vector3(1.88, 0.86, -0.72)
    var elbow := Vector3(1.72, 1.86, -0.46)
    var wrist := Vector3(0.74, 1.40, 0.24)
    b.box(shoulder - Vector3(0, 0.16, 0), Vector3(0.44, 0.30, 0.36), "hull_lo")
    b.girder(shoulder, elbow, Vector2(0.24, 0.34), Vector2(0.20, 0.26), "hull_hi", Vector3.BACK, 0.22, "hull")
    b.girder(elbow, wrist, Vector2(0.20, 0.28), Vector2(0.15, 0.17), "hull_hi", Vector3.UP, 0.22, "hull")
    var axis := Vector3(0.55, 0, 0.83) * 0.21
    for row: Array in [[shoulder, 0.21], [elbow, 0.19]]:
        b.shaft(row[0] - axis, row[0] + axis, row[1], "joint", 10)
    b.shaft(wrist, wrist + Vector3(-0.26, -0.12, 0.05), 0.09, "trim", 8, true, 0.05)


static func _garage_hoist(b: Sculpt) -> void:
    # Lifting ring: the first inspection ring. Lamps face the turntable.
    var at := Vector3(0, 2.06, 0.34)
    b.lathe(at, [[0.70, 0.02], [0.72, -0.06, "amber_lamp", 1.0], [0.88, -0.06, "amber_lamp", 1.0], [0.94, 0.0, "hull"], [0.94, 0.14, "hull"], [0.90, 0.20, "hull_hi"],
        [0.74, 0.20, "hull_hi"], [0.70, 0.14, "joint"], [0.70, 0.02, "amber_lamp", 0.92]], 16, "hull", false)
    b.lathe(at + Vector3(0, 0.03, 0), [[0.945, 0.0], [0.945, 0.06, "amber_lamp", 1.0]], 16, "hull", false)
    for i in range(3):
        var a: float = TAU * float(i) / 3.0 + 0.30
        var p: Vector3 = at + Vector3(sin(a), 0, cos(a)) * 0.82
        b.box(p + Vector3(0, 0.22, 0), Vector3(0.20, 0.16, 0.20), "joint")
        b.shaft(p + Vector3(0, 0.26, 0), at + Vector3(sin(a) * 0.16, 1.02, cos(a) * 0.16), 0.045, "steel", 5)
    b.lathe(at + Vector3(0, 0.98, 0), [[0.24, 0.0], [0.24, 0.22, "hull_lo"], [0.12, 0.30, "hull"], [0.12, 0.50, "hull_lo"]], 8, "hull_lo", true, true)
    b.shaft(at + Vector3(0, 0.98, 0), at + Vector3(0, 0.02, -0.02), 0.05, "trim", 6)


# ---- scrap workbench -------------------------------------------------------
static func _workshop_frame(b: Sculpt) -> void:
    b.box(Vector3(0, 0.05, 0.02), Vector3(2.44, 0.26, 2.30), "plate_c", 0.04, 0.22, "plate")
    b.stripe(Vector2(-1.0, 1.08), Vector2(1.0, 1.08), 0.08, "joint", 0.184)
    # Roof: one airlifter cargo door over the bench side only, so the hopper
    # stands free in the outline.
    var pitch: float = 0.13
    b.push(Vector3(0.66, 2.30, -0.02), Vector3(pitch, 0, -0.10))
    var door: Array = [Vector3(-0.62, 0, 1.10), Vector3(0.62, 0, 1.10), Vector3(0.74, 0, 0.92), Vector3(0.74, 0, -0.96), Vector3(0.60, 0, -1.12), Vector3(-0.62, 0, -1.12)]
    var under: Array = []
    for p in door:
        under.append(p + Vector3(0, -0.12, 0))
    b.loft([under, door], "hull_lo", 0.9, true, true, "blue", 1.02)
    for z in [-0.62, 0.62]:
        b.box(Vector3(0.05, 0.03, z), Vector3(1.24, 0.08, 0.15), "hull_lo", 0.0, 0.0, "hull")
    b.box(Vector3(0.05, 0.02, 0.0), Vector3(0.62, 0.05, 0.62), "trim", 0.0, 0.14, "trim")
    b.pop()
    # Three posts and one salvaged pipe: nothing matches.
    b.girder(Vector3(1.12, 0.15, 0.98), Vector3(1.12, 2.12, 0.94), Vector2(0.17, 0.17), Vector2(0.17, 0.17), "hull", Vector3.BACK)
    b.box(Vector3(1.10, 0.22, 0.97), Vector3(0.26, 0.12, 0.26), "hull_lo", 0.0)
    # Knee brace instead of a fourth post: the chute needs that corner.
    b.girder(Vector3(1.08, 1.40, 0.95), Vector3(0.42, 2.18, 0.92), Vector2(0.11, 0.11), Vector2(0.11, 0.11), "joint", Vector3.BACK)
    b.girder(Vector3(1.10, 0.15, -0.94), Vector3(1.10, 2.34, -0.94), Vector2(0.17, 0.17), Vector2(0.17, 0.17), "hull_lo", Vector3.BACK)
    b.shaft(Vector3(0.18, 0.15, -0.94), Vector3(0.18, 2.44, -0.94), 0.15, "steel", 8, true, -1.0, 0.82)
    b.quad(Vector3(0.20, 0.18, -0.92), Vector3(1.10, 0.18, -0.92), Vector3(1.10, 2.05, -0.92), Vector3(0.20, 2.05, -0.92), Vector3.BACK, "wall", 1.1)
    b.quad(Vector3(0.20, 0.18, -0.97), Vector3(1.10, 0.18, -0.97), Vector3(1.10, 2.05, -0.97), Vector3(0.20, 2.05, -0.97), Vector3.FORWARD, "hull_lo", 0.7)
    b.box(Vector3(0.66, 2.08, 0.72), Vector3(0.72, 0.09, 0.16), "amber_lamp", 0.0, 0.0, "hull_lo", 1.0, 0.0, true)
    # Doorstep.
    for row: Array in [[-0.42, 1.76, 0.95, 0.82, 0.06, "plate_b"], [0.55, 1.70, 0.86, 0.70, -0.08, "plate"]]:
        b.push(Vector3(row[0], -0.02, row[1]), Vector3(0, row[4], 0))
        b.box(Vector3.ZERO, Vector3(row[2], 0.05, row[3]), "groove", 0.0, 0.10, row[5], 1.12)
        b.pop()


static func _workshop_processor(b: Sculpt) -> void:
    # Scrap falls into the hopper, two toothed drums tear it, sorted parts
    # slide out to the right.
    var x: float = -0.52
    b.box(Vector3(x, 0.52, 0.02), Vector3(1.06, 0.72, 1.16), "hull", 0.06, 0.12, "hull_hi", 0.92)
    b.box(Vector3(x, 0.26, 0.02), Vector3(1.20, 0.18, 1.32), "hull_lo", 0.0, 0.14)
    b.box(Vector3(x, 1.06, -0.02), Vector3(0.90, 0.40, 0.94), "hull_lo", 0.0, 0.10)
    _gear(b, Vector3(x - 0.23, 0.98, 0.58), 0.32, 8, 0.13, "bone", "joint")
    _gear(b, Vector3(x + 0.29, 0.90, 0.60), 0.27, 7, 0.13, "stone", "joint")
    # Square funnel with a heavy brass lip; scrap stands above it.
    var ring := func(y: float, h: float, cut: float) -> Array:
        return [Vector3(x - h + cut, y, -0.04 + h), Vector3(x + h - cut, y, -0.04 + h), Vector3(x + h, y, -0.04 + h - cut), Vector3(x + h, y, -0.04 - h + cut),
            Vector3(x + h - cut, y, -0.04 - h), Vector3(x - h + cut, y, -0.04 - h), Vector3(x - h, y, -0.04 - h + cut), Vector3(x - h, y, -0.04 + h - cut)]
    b.loft([ring.call(1.22, 0.34, 0.08), ring.call(1.40, 0.36, 0.08), ring.call(1.92, 0.68, 0.16)], "hull_hi", 0.96, false, false)
    b.loft([ring.call(1.88, 0.72, 0.17), ring.call(2.04, 0.72, 0.17)], "joint", 1.08, false, false)
    var lip: Array = ring.call(2.04, 0.72, 0.17)
    var bore: Array = ring.call(2.04, 0.60, 0.14)
    var deep: Array = ring.call(1.72, 0.44, 0.10)
    for i in range(8):
        var k: int = (i + 1) % 8
        b.quad(lip[i], lip[k], bore[k], bore[i], Vector3.UP, "joint", 1.22)
        var mid: Vector3 = (bore[i] + bore[k]) * 0.5
        b.quad(bore[i], bore[k], deep[k], deep[i], Vector3(x, 2.4, -0.04) - mid, "hull_lo", 0.72)
    b.face(deep, Vector3.UP, "void")
    b.push(Vector3(x - 0.18, 1.96, -0.12), Vector3(0.34, 0.5, 0.42))
    b.box(Vector3.ZERO, Vector3(0.16, 0.90, 0.30), "hull_hi", 0.0, 0.0, "", 0.9)
    b.pop()
    b.push(Vector3(x + 0.22, 1.98, 0.06), Vector3(-0.28, 0.2, -0.46))
    b.box(Vector3.ZERO, Vector3(0.40, 0.62, 0.12), "stone_lo", 0.0, 0.08)
    b.pop()
    b.push(Vector3(x + 0.02, 1.98, 0.28), Vector3(0.9, 0.7, 0.2))
    b.shaft(Vector3(0, -0.34, 0), Vector3(0, 0.34, 0), 0.10, "hull_lo", 7)
    b.pop()
    b.push(Vector3(x + 0.10, 1.96, -0.36), Vector3(-0.2, 1.1, 0.3))
    b.box(Vector3.ZERO, Vector3(0.34, 0.44, 0.24), "hull", 0.0, 0.05)
    b.pop()


static func _workshop_bench(b: Sculpt) -> void:
    # Chute and sorting tray, clear of the pin.
    b.quad(Vector3(0.02, 0.78, 0.18), Vector3(0.02, 0.78, 0.66), Vector3(0.56, 0.46, 0.96), Vector3(0.56, 0.46, 0.44), Vector3(0.4, 1, 0), "hull_hi", 1.0)
    b.quad(Vector3(0.02, 0.78, 0.66), Vector3(0.56, 0.46, 0.96), Vector3(0.56, 0.20, 0.96), Vector3(0.02, 0.50, 0.66), Vector3.BACK, "hull_lo")
    b.box(Vector3(0.76, 0.33, 0.73), Vector3(0.52, 0.32, 0.60), "hull", 0.0, 0.0, "void")
    for z in [0.45, 1.01]:
        b.box(Vector3(0.76, 0.52, z), Vector3(0.58, 0.09, 0.08), "joint", 0.0, 0.0, "", 1.15)
    for px in [0.51, 1.01]:
        b.box(Vector3(px, 0.52, 0.73), Vector3(0.08, 0.09, 0.64), "joint", 0.0, 0.0, "", 1.15)
    b.shaft(Vector3(0.62, 0.54, 0.58), Vector3(0.74, 0.60, 0.86), 0.09, "bone", 8)
    b.box(Vector3(0.88, 0.56, 0.62), Vector3(0.18, 0.18, 0.20), "stone", 0.03)
    b.lathe(Vector3(0.88, 0.48, 0.86), [[0.10, 0.0], [0.10, 0.12, "hull_hi"], [0.045, 0.12, "trim"]], 8, "hull_hi", true)
    # Bench at the back with the control board above it.
    b.box(Vector3(0.68, 0.60, -0.50), Vector3(0.94, 0.86, 0.66), "hull_lo", 0.0, 0.0, "stone_lo")
    b.box(Vector3(0.68, 1.06, -0.50), Vector3(1.02, 0.10, 0.76), "hull_hi", 0.0, 0.0, "stone")
    b.push(Vector3(0.66, 1.46, -0.70), Vector3(-0.22, -0.10, 0))
    b.box(Vector3(0, 0, -0.04), Vector3(0.78, 0.56, 0.12), "trim", 0.0, 0.0, "hull")
    b.decal(Vector3(0, 0.02, 0.03), Vector2(0.62, 0.38), "cyan_lamp", 0.78)
    b.decal(Vector3(-0.10, 0.09, 0.036), Vector2(0.32, 0.07), "white_lamp", 0.9)
    b.pop()


# ---- container store -------------------------------------------------------
static func _store_shell(b: Sculpt) -> void:
    var w: float = 0.92
    var z0: float = -1.24
    var z1: float = 1.10
    var top: float = 1.86
    b.box(Vector3(0, 0.12, -0.07), Vector3(w * 2.0, 0.34, z1 - z0), "hull_lo", 0.0, 0.0, "plate")
    # Side walls: 0.4 m corrugation. The rear right corner is crushed in.
    _ribbed(b, Vector3(w - 0.03, top - 0.10, z0 + 0.10), Vector3(0, 0, z1 - z0 - 0.20), Vector3(0, -1.50, 0), 6, 0.07, Vector3.RIGHT, "steel", 0.80)
    _ribbed(b, Vector3(-w + 0.03, top - 0.10, z0 + 0.10), Vector3(0, 0, z1 - z0 - 0.20), Vector3(0, -1.50, 0), 6, 0.07, Vector3.LEFT, "steel", 0.66)
    b.quad(Vector3(-w, 0.2, z0 + 0.03), Vector3(w, 0.2, z0 + 0.03), Vector3(w, top - 0.1, z0 + 0.03), Vector3(-w, top - 0.1, z0 + 0.03), Vector3.FORWARD, "steel", 0.95)
    for x in [-0.45, 0.0, 0.45]:
        b.box(Vector3(x, 0.98, z0 + 0.03), Vector3(0.16, 1.50, 0.10), "steel", 0.0, 0.0, "", 1.05)
    # Inside
    b.quad(Vector3(-w + 0.08, 0.29, z0 + 0.12), Vector3(w - 0.08, 0.29, z0 + 0.12), Vector3(w - 0.08, top - 0.12, z0 + 0.12), Vector3(-w + 0.08, top - 0.12, z0 + 0.12), Vector3.BACK, "wall_hi", 0.9)
    for s in [-1.0, 1.0]:
        b.quad(Vector3(s * (w - 0.06), 0.29, z0 + 0.1), Vector3(s * (w - 0.06), 0.29, z1), Vector3(s * (w - 0.06), top - 0.12, z1), Vector3(s * (w - 0.06), top - 0.12, z0 + 0.1), Vector3(-s, 0, 0), "wall_hi")
    b.quad(Vector3(-w, top - 0.12, z0), Vector3(w, top - 0.12, z0), Vector3(w, top - 0.12, z1), Vector3(-w, top - 0.12, z1), Vector3.DOWN, "wall")
    # Frame: corner posts, sills and headers.
    for sx in [-1.0, 1.0]:
        for z in [z0 + 0.07, z1 - 0.07]:
            b.box(Vector3(sx * (w - 0.02), 0.98, z), Vector3(0.20, 1.76, 0.18), "hull", 0.0)
        b.box(Vector3(sx * (w - 0.01), top - 0.07, -0.07), Vector3(0.18, 0.16, z1 - z0), "hull", 0.0, 0.0, "hull_hi")
        b.box(Vector3(sx * (w - 0.01), 0.30, -0.07), Vector3(0.18, 0.18, z1 - z0), "hull_lo")
    b.box(Vector3(0, top - 0.07, z1 - 0.07), Vector3(w * 2.0, 0.20, 0.20), "joint", 0.0, 0.0, "joint", 1.1)
    b.box(Vector3(0, top - 0.07, z0 + 0.07), Vector3(w * 2.0, 0.18, 0.18), "hull", 0.0)
    b.box(Vector3(0, 0.25, z1 - 0.05), Vector3(w * 2.0, 0.14, 0.20), "joint", 0.0, 0.0, "", 0.9)
    for sx in [-1.0, 1.0]:
        for y in [0.32, top - 0.02]:
            for z in [z0 + 0.09, z1 - 0.09]:
                b.box(Vector3(sx * (w - 0.02), y, z), Vector3(0.28, 0.22, 0.28), "hull_hi", 0.0, 0.0, "stone")
    # Roof
    b.quad(Vector3(-w, top - 0.04, z0), Vector3(w, top - 0.04, z0), Vector3(w, top - 0.04, z1), Vector3(-w, top - 0.04, z1), Vector3.UP, "blue", 0.94)
    for z in [-0.78, -0.30, 0.18, 0.66]:
        b.box(Vector3(0, top - 0.01, z), Vector3(w * 1.76, 0.07, 0.16), "blue", 0.0, 0.0, "blue_hi", 0.8)
    # Tarpaulin with a tyre holding it down.
    var cloth: Array = [Vector3(-0.98, top + 0.09, -1.00), Vector3(0.34, top + 0.09, -1.14), Vector3(0.46, top + 0.09, 0.14), Vector3(-0.98, top + 0.09, 0.32)]
    b.face(cloth, Vector3.UP, "stone_lo", 0.86)
    b.quad(cloth[3], cloth[0], cloth[0] + Vector3(-0.06, -0.52, 0.02), cloth[3] + Vector3(-0.06, -0.66, -0.04), Vector3.LEFT, "stone_lo", 0.72)
    b.quad(cloth[2], cloth[3], cloth[3] + Vector3(0, -0.10, 0.05), cloth[2] + Vector3(0, -0.12, 0.05), Vector3.BACK, "stone_lo", 0.66)
    b.quad(cloth[1], cloth[2], cloth[2] + Vector3(0.06, -0.12, 0), cloth[1] + Vector3(0.06, -0.10, 0), Vector3.RIGHT, "stone_lo", 0.60)
    b.lathe(Vector3(-0.32, top + 0.09, -0.40), [[0.24, 0.0], [0.42, 0.03], [0.44, 0.14, "rubber", 1.5], [0.38, 0.22, "rubber", 1.9], [0.24, 0.20, "rubber", 1.3], [0.22, 0.05, "void"]], 12, "rubber", false)
    b.face([Vector3(-0.32 - 0.2, top + 0.10, -0.6), Vector3(-0.12, top + 0.10, -0.6), Vector3(-0.12, top + 0.10, -0.2), Vector3(-0.52, top + 0.10, -0.2)], Vector3.UP, "stone_lo", 0.6)
    # Doors folded back flat against both sides.
    for sx in [-1.0, 1.0]:
        b.push(Vector3(sx * (w + 0.10), 1.02, z1 - 0.52), Vector3(0, sx * PI * 0.5, 0))
        b.panel(Vector3(0, 0, -0.03), Vector2(0.86, 1.50), 0.11, 0.09, "hull", "hull_lo")
        for bx in [-0.15, 0.15]:
            b.box(Vector3(bx, 0, 0.06), Vector3(0.07, 1.34, 0.06), "hull_hi")
        b.box(Vector3(0, -0.12, 0.09), Vector3(0.52, 0.09, 0.05), "joint")
        b.pop()
    # Heavy patch where the wall was torn, and the bay number.
    b.push(Vector3(w + 0.05, 1.04, -0.66), Vector3(0, PI * 0.5, 0.03))
    b.box(Vector3.ZERO, Vector3(0.96, 0.92, 0.07), "hull_lo", 0.0, 0.0, "hull")
    b.digits(Vector3(0, 0, 0.040), 0.66, "03", "bone", 0.92)
    b.pop()
    b.push(Vector3(w - 0.02, 0.0, z0 + 0.02), Vector3(0, 0.5, 0.12))
    b.box(Vector3(0.02, 1.40, 0), Vector3(0.30, 0.44, 0.30), "hull_lo", 0.0, 0.08, "hull_hi", 0.8)
    b.pop()
    # Interior lamp under the header, doorstep plate.
    b.box(Vector3(0, top - 0.21, z1 - 0.18), Vector3(1.20, 0.08, 0.10), "amber_lamp", 0.0, 0.0, "", 1.0, 0.0, true)
    b.push(Vector3(-0.05, 0.215, 1.62), Vector3(0, 0.05, 0))
    b.box(Vector3(0, -0.02, 0), Vector3(1.30, 0.06, 0.86), "groove", 0.0, 0.10, "plate_b", 1.10)
    b.pop()
    b.quad(Vector3(-0.7, 0.30, 1.10), Vector3(0.7, 0.30, 1.10), Vector3(0.62, 0.21, 1.34), Vector3(-0.72, 0.21, 1.34), Vector3.UP, "plate", 1.1)


# Two rows of crates on racks: only the upper row clears the pin.
static func _store_stock(b: Sculpt) -> void:
    b.box(Vector3(0, 0.96, 0.36), Vector3(1.62, 0.08, 0.92), "joint", 0.0, 0.0, "hull_lo")
    for row: Array in [[-0.42, 1.27, 0.52, 0.56, "bone"], [0.32, 1.24, 0.46, 0.50, "hull_hi"], [-0.40, 0.58, 0.40, 0.54, "hull"], [0.36, 0.60, 0.44, 0.58, "hull_hi"]]:
        b.box(Vector3(row[0], row[1], row[2]), Vector3(0.64, row[3], 0.60), row[4], 0.05, 0.0, "", 0.98)
        b.box(Vector3(row[0], row[1], row[2] + 0.31), Vector3(0.30, 0.15, 0.03), "trim")


static func _store_crates(b: Sculpt) -> void:
    b.push(Vector3(-1.46, 0.0, 1.02), Vector3(0, 0.22, 0))
    for row: Array in [[0.0, 0.26, 0.0, 0.70, 0.60, "hull", "hull_hi"], [0.04, 0.84, -0.03, 0.58, 0.52, "hull_hi", "bone"]]:
        b.box(Vector3(row[0], row[1], row[2]), Vector3(row[3], row[4], row[3]), row[5], 0.05, 0.05, row[6])
        b.box(Vector3(row[0], row[1], row[2] + row[3] * 0.5), Vector3(row[3] * 0.94, 0.09, 0.05), "joint")
        b.push(Vector3(row[0] + row[3] * 0.5, row[1], row[2]), Vector3(0, PI * 0.5, 0))
        b.box(Vector3.ZERO, Vector3(row[3] * 0.94, 0.09, 0.05), "joint")
        b.pop()
    b.pop()
