extends RefCounted
## NEXUS command room. The machines of the original hall are the core and are
## taken over whole; round them stand thicker deck plates, armoured walls,
## columns and rams. Front of the hall is +Z, up +Y, metres, world coordinates
## of command_nexus. Atlas rectangles are pixels of the original plate sheet.
# Tone of the door leaves; everything on the door is a share of it.
const DOOR: float = 1.62
const Sculpt = preload("res://tools/nexus_room/room_sculpt.gd")
const HUB := Vector3(0, 0, -4.75)
# Everything of the ramp mesh in front of this line is the row of path lamps.
const PATH_LAMPS_Z := -14.0
const GATE := Vector3(6.10, 0.80, -24.75)
const GATE_YAW := -16.0 * PI / 180.0
const DARK := "void"
const BLANK := Rect2(0, 0, 0, 0)
# Stamped art: hull plate, column faces, beams, module plates.
const HULL_PLATE := Rect2(518, 6, 500, 500)
const COL_LADDER := Rect2(1030, 1684, 116, 360)
const COL_VENT := Rect2(1158, 1684, 116, 360)
const COL_SLOT := Rect2(1286, 1684, 116, 360)
const COL_CELLS := Rect2(1418, 1684, 112, 360)
const BEAM_CELLS := Rect2(1028, 1540, 504, 56)
const BEAM_FINS := Rect2(1540, 1540, 248, 56)
const BEAM_BLANK := Rect2(1540, 1796, 248, 56)
const BEAM_SLATS := Rect2(1540, 1732, 248, 56)
const HVAC := Rect2(518, 1538, 246, 506)
const VENT_BLOCK := Rect2(1796, 1796, 120, 120)
const MODULE_LINES := Rect2(1796, 1540, 120, 120)
const MODULE_SLOT := Rect2(1924, 1540, 120, 120)
const DIAL_PLATE := Rect2(900, 1924, 120, 120)
const SCREW_PLATE := Rect2(772, 1924, 116, 120)
# Original ramp mesh, set by bake.gd: the floor takes the path lamps from it.
static var ramp: Mesh = null


static func build(b: Sculpt, kind: String, original: Mesh) -> bool:
    match kind:
        "Floor": _floor(b)
        "Bulkhead": _bulkhead(b)
        "Wall":
            _wall(b, -1.0)
            _wall(b, 1.0)
        "Vent": _pipes(b)
        "Truss": _truss(b, original)
        "Light": _light(b, original)
        "Bus": _banner(b, original)
        "Pad": _pad(b)
        "Clamp": _clamp(b, original)
        "Head": _head(b, original)
        "Lift": _lift(b, original)
        "Optic", "Bearing", "Tool", "Optics", "Scanner": _moving(b, kind, original)
        "Stairs": _stairs(b, original)
        "Memory": _memory(b, original)
        "Archive": _archive(b, original)
        "Portal": _portal(b, original)
        "Surround": _surround(b)
        "Ramp": _ramp(b, original)
        "Socket": b.adopt(original)
        "Kiosk": _kiosk(b, original)
        "System": _system(b, original)
        "SystemKeys":
            b.world = _system_pose()
            b.adopt(original, [0.55, 0.98, true])
        "Training": _training(b, original)
        "TrainingStick":
            b.world = _training_pose()
            b.adopt(original, [0.55, 0.98, true])
        "Mast": _mast(b, original)
        "Tracker":
            b.world = _training_pose()
            b.adopt(original, [0.55, 0.96, true])
        "Fan":
            b.world = _training_pose()
            b.adopt(original, [0.90, 1.05])
        _:
            return false
    return true


# Faces no view of the hall can reach: tops of the ceiling gear, undersides on
# the deck, backs against the rear wall.
static func _over(_p: Vector3, n: Vector3) -> bool:
    return n.y > 0.72


static func _under(_p: Vector3, n: Vector3) -> bool:
    return n.y < -0.72


static func _behind(_p: Vector3, n: Vector3) -> bool:
    return n.z < -0.72 or n.y < -0.9


static func _pick(cell: Vector2) -> float:
    return fposmod(sin(cell.dot(Vector2(41.3, 289.1))) * 43758.5453, 1.0)


# ---- deck ------------------------------------------------------------------
# One steel plate laid on the frames: stamped top, wide chamfer, dark side.
# Vertex alpha 0 on the top hands it to the deck shader for the lamp pools.
static func _plate(b: Sculpt, x0: float, x1: float, z0: float, z1: float, rect: Rect2, y: float = 0.168, tone: float = 1.0, turn: bool = false) -> void:
    var e: float = 0.055
    var low: float = y - 0.050
    var a := Vector3(x0 + e, y, z1 - e)
    var c := Vector3(x1 - e, y, z1 - e)
    var d := Vector3(x1 - e, y, z0 + e)
    var f := Vector3(x0 + e, y, z0 + e)
    var paint := Color(tone, tone, tone, 0.0)
    if turn:
        b.image(c, d, f, a, rect, paint)
    else:
        b.image(a, c, d, f, rect, paint)
    var o: Array = [Vector3(x0, low, z1), Vector3(x1, low, z1), Vector3(x1, low, z0), Vector3(x0, low, z0)]
    var i: Array = [a, c, d, f]
    for k in range(4):
        var m: int = (k + 1) % 4
        if k == 2 and z1 < -8.0:
            continue
        b.quad(o[k], o[m], i[m], i[k], [Vector3(0, 1, 1), Vector3(1, 1, 0), Vector3(0, 1, -1), Vector3(-1, 1, 0)][k], "iron", tone * [1.12, 0.72, 0.50, 0.72][k])
    b.quad(o[0], o[1], o[1] - Vector3(0, 0.12, 0), o[0] - Vector3(0, 0.12, 0), Vector3.BACK, "iron_bk", 1.0)


static func _floor(b: Sculpt) -> void:
    # Dark bed under the plates; the gaps show it.
    b.quad(Vector3(-10, -0.02, 15.0), Vector3(10, -0.02, 15.0), Vector3(10, -0.02, -27.3), Vector3(-10, -0.02, -27.3), Vector3.UP, "iron_bk", 0.34)
    var service := Rect2(4, 4, 504, 326)
    var hatch := Rect2(4, 340, 504, 168)
    var access := Rect2(4, 1540, 504, 248)
    var square_a := Rect2(4, 1796, 244, 248)
    var square_b := Rect2(260, 1796, 246, 248)
    var tread := Rect2(1538, 818, 508, 168)
    # Lettering of the name plate alone. It lies where no terminal covers it.
    var name := Rect2(1108, 840, 344, 98)
    # Centre lane, entrance to exhibit.
    var z: float = 10.60
    for row: Array in [[1.98, service], [1.80, access], [0.62, tread], [1.66, hatch], [0.62, tread], [1.40, hatch], [1.78, square_b], [1.60, name]]:
        var span: float = row[0]
        _plate(b, -1.50, 1.50, z - span, z, tread if row[1] == name else row[1], 0.172, 0.70)
        if row[1] == name:
            b.quad(Vector3(-1.12, 0.176, z - 0.14), Vector3(1.12, 0.176, z - 0.14), Vector3(1.12, 0.176, z - span + 0.14), Vector3(-1.12, 0.176, z - span + 0.14), Vector3.UP, "iron_dk", 0.80)
            b.image(Vector3(-1.0, 0.180, z - 0.20), Vector3(1.0, 0.180, z - 0.20), Vector3(1.0, 0.180, z - span + 0.20), Vector3(-1.0, 0.180, z - span + 0.20), name, Color(1.05, 1.05, 1.05, 0.0))
        if row[1] == hatch or row[1] == service:
            # Drain slots along both edges of the lane.
            for s in [-1.0, 1.0]:
                b.quad(Vector3(s * 1.16 - 0.045, 0.176, z - 0.20), Vector3(s * 1.16 + 0.045, 0.176, z - 0.20), Vector3(s * 1.16 + 0.045, 0.176, z - span + 0.20), Vector3(s * 1.16 - 0.045, 0.176, z - span + 0.20), Vector3.UP, "iron_bk", 0.40)
        z -= span + 0.15
    # Behind the exhibit the plates are large and plain.
    var back: float = -7.25
    for i in range(6):
        _plate(b, -1.50, 1.50, back - 3.1, back, square_b, 0.168, 0.74)
        back -= 3.26
    # Service trenches on both sides of the lane. Rungs only where they are
    # near enough to be seen.
    for s in [-1.0, 1.0]:
        b.tube([Vector3(s * 1.78, 0.09, 14.8), Vector3(s * 1.78, 0.09, -2.2)], 0.055, "iron_lo", 5)
        for i in range(9):
            b.box(Vector3(s * 1.74, 0.13, 8.4 - 0.62 * float(i)), Vector3(0.42, 0.05, 0.09), "iron_lo", 0.0, 0.0, "iron", 0.9)
    # Side fields. Every column has its own rhythm and its own plates.
    for s in [-1.0, 1.0]:
        for column in range(3):
            var x0: float = [2.00, 5.12, 8.24][column]
            var x1: float = [4.96, 8.06, 9.72][column]
            var at: float = 12.2 - 0.7 * float(column) - (0.45 if s > 0.0 else 0.0)
            var i: int = 0
            while at > -26.6:
                var roll: float = _pick(Vector2(float(i) + s * 3.7, float(column) * 5.1 + s))
                var far: bool = at < -8.0
                var art: Rect2 = square_a
                var span: float = 2.96
                if column == 2:
                    art = HVAC
                    span = 3.1
                elif not far and roll < 0.26:
                    art = service
                    span = 1.96
                elif not far and roll < 0.44:
                    art = hatch
                    span = 1.02
                elif roll < 0.62:
                    art = access
                    span = 1.48
                elif roll < 0.72 and not far:
                    art = tread
                    span = 1.02
                elif roll < 0.86:
                    art = square_b
                var middle := Vector2(s * (x0 + x1) * 0.5, at - span * 0.5)
                if absf(middle.x) > 2.4 or absf(middle.y + 4.75) > 2.2:
                    _plate(b, minf(s * x0, s * x1), maxf(s * x0, s * x1), at - span, at, art, 0.160 + 0.012 * _pick(Vector2(roll, 7.0)), 0.72 + 0.20 * _pick(Vector2(roll, 3.0)))
                else:
                    _plate(b, minf(s * x0, s * x1), maxf(s * x0, s * x1), at - span, at, art, 0.158, 0.74)
                at -= span + 0.16
                i += 1
    # Lamps of the path to the gate. Part of the deck, so that no contour
    # closes over them.
    if ramp != null:
        b.adopt(ramp, [0.92, 1.35], true, func(p: Vector3, _n: Vector3) -> bool: return p.z <= PATH_LAMPS_Z)
    # Floor markers let into the deck, as in the original hall.
    for row: Array in [[-3.4, 5.9], [3.5, 1.3], [-3.6, -1.4], [6.5, -9.8], [-6.7, 2.2]]:
        b.push(Vector3(row[0], 0.174, row[1]))
        b.box(Vector3.ZERO, Vector3(0.74, 0.03, 0.34), "iron_dk", 0.0, 0.05)
        b.box(Vector3(0, 0.012, 0), Vector3(0.52, 0.03, 0.16), "gate_lamp", 0.0, 0.0, "", 0.50)
        b.pop()


# ---- shell -----------------------------------------------------------------
static func _bulkhead(b: Sculpt) -> void:
    var z: float = -27.20
    # Rear wall, open behind the gate for the launch tunnel.
    b.quad(Vector3(-9.95, 0, z), Vector3(3.6, 0, z), Vector3(3.6, 9.85, z), Vector3(-9.95, 9.85, z), Vector3.BACK, "iron_dk", 0.86)
    b.quad(Vector3(8.6, 0, z), Vector3(9.95, 0, z), Vector3(9.95, 9.85, z), Vector3(8.6, 9.85, z), Vector3.BACK, "iron_dk", 0.86)
    b.quad(Vector3(3.6, 7.2, z), Vector3(8.6, 7.2, z), Vector3(8.6, 9.85, z), Vector3(3.6, 9.85, z), Vector3.BACK, "iron_dk", 0.86)
    _bay_door(b, z + 0.30)
    b.box(Vector3(-4.15, 2.9, z + 0.50), Vector3(1.20, 5.8, 1.0), "iron_lo", 0.0, 0.0, "", 1.2)
    b.slab(Vector3(-4.15, 2.75, z + 1.0), Vector2(1.06, 4.9), 0.10, COL_CELLS, "iron", "iron_hi", 1.15)
    b.box(Vector3(-0.2, 5.62, z + 0.60), Vector3(9.0, 0.62, 1.2), "iron_lo", 0.0, 0.0, "", 1.2)
    # Armour over the door: three plates of different width, one of them a
    # louvred block.
    b.slab(Vector3(-3.05, 7.80, z + 0.20), Vector2(3.0, 3.5), 0.40, HULL_PLATE, "iron_lo", "iron", 1.66, 0.14)
    b.slab(Vector3(-0.35, 7.80, z + 0.10), Vector2(2.2, 3.5), 0.34, BLANK, "iron_lo", "iron", 1.56, 0.14)
    b.slab(Vector3(-0.35, 7.70, z + 0.44), Vector2(1.6, 1.5), 0.14, BEAM_FINS, "iron", "iron", 1.05, 0.06)
    b.slab(Vector3(2.30, 7.80, z + 0.20), Vector2(2.9, 3.5), 0.40, HULL_PLATE, "iron_lo", "iron", 1.66, 0.14)
    b.slab(Vector3(6.10, 8.55, z + 0.20), Vector2(4.5, 2.2), 0.40, HULL_PLATE, "iron_lo", "iron", 1.56, 0.14)
    # Rear of the archive bay.
    b.slab(Vector3(-7.30, 2.70, z + 0.15), Vector2(4.8, 4.7), 0.35, HULL_PLATE, "iron_lo", "iron", 1.66, 0.16)
    b.slab(Vector3(-7.30, 7.50, z + 0.15), Vector2(4.8, 4.2), 0.35, HULL_PLATE, "iron_lo", "iron", 1.56, 0.16)
    b.quad(Vector3(-9.95, 0, z + 1.4), Vector3(-9.95, 0, z), Vector3(-9.95, 9.85, z), Vector3(-9.95, 9.85, z + 1.4), Vector3.RIGHT, "iron_dk", 0.8)
    # Ceiling skin and the wall behind the visitor. The near views stand as far
    # back as z 12.4, so that wall keeps clear of them.
    b.quad(Vector3(-9.95, 9.84, 15.0), Vector3(9.95, 9.84, 15.0), Vector3(9.95, 9.84, -27.2), Vector3(-9.95, 9.84, -27.2), Vector3.DOWN, "iron_dk", 0.72)
    b.quad(Vector3(-9.95, 0, 15.0), Vector3(9.95, 0, 15.0), Vector3(9.95, 9.85, 15.0), Vector3(-9.95, 9.85, 15.0), Vector3.FORWARD, "iron_dk", 1.0)
    for x in [-7.0, -2.4, 2.4, 7.0]:
        b.push(Vector3(x, 0, 14.98), Vector3(0, PI, 0))
        b.slab(Vector3(0, 2.75, 0), Vector2(4.3, 4.7), 0.28, HULL_PLATE, "iron_lo", "iron", 1.0, 0.14)
        b.slab(Vector3(0, 7.45, 0), Vector2(4.3, 4.4), 0.20, HULL_PLATE, "iron_lo", "iron", 0.86, 0.14)
        b.pop()


# Door of bay 02, behind the exhibit: two heavy leaves, shut and barred. Same
# number as the stand and the crane. Tone only, no lines: it lies behind SERA.
# All of it stays in one mesh with the wall, so no ink runs across it.
static func _bay_door(b: Sculpt, z: float) -> void:
    var y0: float = 0.15
    var y1: float = 5.30
    # Lit jamb, then the dark gap all round, then the leaves.
    b.quad(Vector3(-3.5, y0, z), Vector3(3.4, y0, z), Vector3(3.4, y1, z), Vector3(-3.5, y1, z), Vector3.BACK, "iron_lo", DOOR * 1.12)
    b.quad(Vector3(-3.38, y0, z + 0.03), Vector3(3.28, y0, z + 0.03), Vector3(3.28, y1 - 0.11, z + 0.03), Vector3(-3.38, y1 - 0.11, z + 0.03), Vector3.BACK, "iron_lo", DOOR * 0.40)
    # Meeting edge with a step, shown above the bar only: below it one skirt
    # covers both leaves, so that no line runs into SERA's head.
    var seam: Array = [[y0, 0.0], [3.20, 0.0], [3.98, 0.0], [4.20, 0.30], [4.66, 0.30], [4.88, 0.0], [y1 - 0.25, 0.0]]
    for s: float in [-1.0, 1.0]:
        var far: float = -3.24 if s < 0.0 else 3.14
        for i in range(seam.size() - 1):
            var a: Array = seam[i]
            var c: Array = seam[i + 1]
            var gap: float = 0.0 if i == 0 else 0.055
            b.quad(Vector3(far, a[0], z + 0.10), Vector3(float(a[1]) + s * gap, a[0], z + 0.10), Vector3(float(c[1]) + s * gap, c[0], z + 0.10), Vector3(far, c[0], z + 0.10), Vector3.BACK, "iron_lo", DOOR)
        # Outer stile, skirt and the two ribs that tie skirt and bar.
        b.box(Vector3(far - s * 0.14, 2.60, z + 0.18), Vector3(0.28, 4.88, 0.16), "iron_lo", 0.0, 0.0, "", DOOR * 1.14)
        b.box(Vector3((far - s * 0.28) * 0.5, 0.36, z + 0.17), Vector3(absf(far) - 0.28, 0.42, 0.14), "iron_lo", 0.0, 0.0, "", DOOR * 1.10)
        for k in range(2):
            b.box(Vector3(far - s * (0.74 + 0.62 * float(k)), 1.86, z + 0.15), Vector3(0.28, 2.60, 0.10), "iron_lo", 0.0, 0.0, "", DOOR * 1.10)
        # Bar across the leaf, its shadow below.
        b.box(Vector3((far - s * 0.28) * 0.5, 3.46, z + 0.21), Vector3(absf(far) - 0.28, 0.26, 0.22), "iron_lo", 0.0, 0.0, "", DOOR * 1.14)
        b.quad(Vector3(far - s * 0.28, 3.17, z + 0.11), Vector3(0, 3.17, z + 0.11), Vector3(0, 3.33, z + 0.11), Vector3(far - s * 0.28, 3.33, z + 0.11), Vector3.BACK, "iron_lo", DOOR * 0.60)
    # Clamp where the bars meet, in a dark seat.
    b.box(Vector3(0, 3.44, z + 0.28), Vector3(1.06, 0.54, 0.16), "iron_lo", 0.0, 0.0, "", DOOR * 0.60)
    b.box(Vector3(0, 3.44, z + 0.34), Vector3(0.88, 0.40, 0.16), "iron_lo", 0.0, 0.0, "", DOOR * 1.17)
    b.quad(Vector3(-0.20, 3.38, z + 0.44), Vector3(0.20, 3.38, z + 0.44), Vector3(0.20, 3.50, z + 0.44), Vector3(-0.20, 3.50, z + 0.44), Vector3.BACK, "iron_lo", DOOR * 0.60)
    # Stencilled number, one figure to a leaf, clear of pillar and head.
    var zero: Array = [Vector2(-0.09, 0.61), Vector2(-0.17, 0.61), Vector2(-0.33, 0.45), Vector2(-0.33, -0.45), Vector2(-0.17, -0.61), Vector2(-0.09, -0.61)]
    var left := Vector3(-1.32, 4.44, z + 0.13)
    var right := Vector3(1.20, 4.44, z + 0.13)
    _stroke(b, zero, left, 0.19)
    _stroke(b, zero.map(func(p: Vector2) -> Vector2: return Vector2(-p.x, p.y)), left, 0.19)
    _stroke(b, [Vector2(-0.33, 0.30), Vector2(-0.33, 0.45), Vector2(-0.17, 0.61), Vector2(0.17, 0.61), Vector2(0.33, 0.45), Vector2(0.33, 0.16), Vector2(0.08, -0.14)], right, 0.19)
    _stroke(b, [Vector2(0.01, -0.23), Vector2(-0.33, -0.61), Vector2(0.37, -0.61)], right, 0.19)


# Flat line of even width through points of one plane, mitred at the bends.
static func _stroke(b: Sculpt, line: Array, at: Vector3, width: float) -> void:
    var left: Array = []
    var right: Array = []
    for i in range(line.size()):
        var before: Vector2 = ((line[i] as Vector2) - (line[maxi(i - 1, 0)] as Vector2)).normalized()
        var after: Vector2 = ((line[mini(i + 1, line.size() - 1)] as Vector2) - (line[i] as Vector2)).normalized()
        if i == 0:
            before = after
        elif i == line.size() - 1:
            after = before
        var side := Vector2(-(before + after).y, (before + after).x).normalized()
        side *= width * 0.5 / maxf(side.dot(Vector2(-after.y, after.x)), 0.4)
        left.append((line[i] as Vector2) + side)
        right.append((line[i] as Vector2) - side)
    for i in range(line.size() - 1):
        var q: Array = [right[i], right[i + 1], left[i + 1], left[i]].map(func(p: Vector2) -> Vector3: return at + Vector3(p.x, p.y, 0))
        b.quad(q[0], q[1], q[2], q[3], Vector3.BACK, "iron_lo", DOOR * 1.62)


# Armoured wall. Bays are 1.6, 2.4 or 3.2 m and never repeat in step; each
# holds one thing. s is the side, -1 left.
static func _wall(b: Sculpt, s: float) -> void:
    b.quad(Vector3(s * 9.95, 0, 15.0), Vector3(s * 9.95, 0, -27.25), Vector3(s * 9.95, 9.85, -27.25), Vector3(s * 9.95, 9.85, 15.0), Vector3(-s, 0, 0), "iron_bk", 1.4)
    var bays: Array = [[2.4, "blank"], [3.2, "plate"], [2.4, "stack"], [3.2, "plate"], [1.6, "duct"], [3.2, "plate"], [2.4, "cabinet"], [3.2, "blank"], [1.6, "vent"], [3.2, "plate"], [2.4, "stack"]]
    if s < 0.0:
        bays = [[2.4, "blank"], [2.4, "stack"], [3.2, "plate"], [1.6, "duct"], [3.2, "blank"], [2.4, "cabinet"], [3.2, "plate"], [1.6, "vent"], [2.4, "plate"], [3.2, "blank"], [3.2, "plate"]]
    # Kerb along the whole wall.
    b.box(Vector3(s * 9.62, 0.42, -6.1), Vector3(0.62, 0.60, 42.0), "iron_lo", 0.0, 0.0, "iron", 0.92)
    var z: float = 14.9
    for i in range(bays.size()):
        var w: float = bays[i][0]
        var near: bool = z > 5.0
        var kind: String = "bare" if near else bays[i][1]
        if z - 0.84 - w < -26.9:
            break
        # Column first: a thick box with a stamped face and gusset at the head.
        b.push(Vector3(s * 9.95, 0, z - 0.42), Vector3(0, -s * PI * 0.5, 0))
        for x in [-0.42, 0.42]:
            b.quad(Vector3(x, 0, 0), Vector3(x, 0, 0.72), Vector3(x, 9.8, 0.72), Vector3(x, 9.8, 0), Vector3(signf(x), 0, 0), "iron_lo", 0.96)
        b.quad(Vector3(-0.42, 0, 0.72), Vector3(0.42, 0, 0.72), Vector3(0.42, 9.8, 0.72), Vector3(-0.42, 9.8, 0.72), Vector3.BACK, "iron_lo", 0.96)
        b.slab(Vector3(0, 2.95, 0.72), Vector2(0.78, 3.7), 0.10, COL_LADDER if i % 3 != 1 else COL_SLOT, "iron_hi", "iron_hi", 0.80)
        if not near:
            b.slab(Vector3(0, 6.75, 0.72), Vector2(0.78, 2.5), 0.10, COL_CELLS, "iron_hi", "iron_hi", 0.70)
        b.box(Vector3(0, 0.62, 0.50), Vector3(1.16, 1.04, 1.10), "iron", 0.0, 0.0, "iron_hi", 0.92)
        for x in ([-0.36, 0.36] if z > -7.0 and z < 9.0 else []):
            b.screw(Vector3(x, 0.80, 1.05), Vector3.BACK, 0.10, "iron_ed", 0.5 + x)
        b.pop()
        z -= 0.84
        b.push(Vector3(s * 9.95, 0, z - w * 0.5), Vector3(0, -s * PI * 0.5, 0))
        match kind:
            "bare":
                b.slab(Vector3(0, 4.90, 0.06), Vector2(w - 0.10, 8.2), 0.30, HULL_PLATE, "iron", "iron_hi", 0.78, 0.14)
            "plate":
                b.slab(Vector3(0, 3.05, 0.06), Vector2(w - 0.10, 4.5), 0.30, HULL_PLATE, "iron", "iron_hi", 0.86, 0.12)
                b.slab(Vector3(0, 7.15, 0.02), Vector2(w - 0.10, 3.3), 0.22, HULL_PLATE, "iron_lo", "iron", 0.95, 0.10)
            "blank":
                b.slab(Vector3(0, 3.70, 0.04), Vector2(w - 0.10, 5.8), 0.34, BLANK, "iron_lo", "iron", 1.06, 0.14)
                b.slab(Vector3(0, 2.4, 0.38), Vector2(w - 0.9, 1.5), 0.12, BEAM_BLANK, "iron", "iron_hi", 0.86, 0.06)
                b.slab(Vector3(0, 7.9, 0.02), Vector2(w - 0.10, 1.9), 0.20, BEAM_CELLS, "iron_lo", "iron", 0.95, 0.08)
            "stack":
                for k in range(3):
                    b.slab(Vector3(0, 1.95 + 2.45 * float(k), 0.04 + 0.05 * float(k % 2)), Vector2(w - 0.10, 2.3), 0.28, [HULL_PLATE, BEAM_SLATS, HULL_PLATE][k], "iron_lo" if k == 1 else "iron", "iron_hi", 0.86 - 0.08 * float(k), 0.10)
            "duct":
                b.box(Vector3(0, 5.0, 0.34), Vector3(1.24, 9.4, 0.62), "iron_lo", 0.0, 0.0, "", 0.92)
                for y in [2.0, 4.5, 7.0]:
                    b.box(Vector3(0, y, 0.38), Vector3(1.42, 0.24, 0.72), "iron_hi", 0.0, 0.0, "", 0.80)
                b.slab(Vector3(0, 3.25, 0.65), Vector2(0.96, 1.9), 0.06, COL_VENT, "iron_hi", "iron_hi", 0.78)
            "vent":
                b.slab(Vector3(0, 2.2, 0.04), Vector2(w - 0.1, 2.9), 0.30, BLANK, "iron_lo", "iron", 1.0, 0.10)
                b.panel(Vector3(0, 5.1, 0.10), Vector2(w - 0.1, 2.5), 0.20, 0.24, "iron", "iron_bk", 0.12)
                b.louver(Vector3(0, 5.1, 0.12), Vector2(w - 0.52, 2.0), 5, 0.20, "iron", "iron_bk")
                b.slab(Vector3(0, 8.0, 0.02), Vector2(w - 0.1, 2.7), 0.20, HVAC, "", "iron", 0.90, 0.08)
            "cabinet":
                b.slab(Vector3(0, 7.2, 0.02), Vector2(w - 0.1, 3.1), 0.20, HULL_PLATE, "iron_lo", "iron", 0.92, 0.10)
                b.box(Vector3(0, 2.9, 0.42), Vector3(w - 0.30, 4.6, 0.84), "iron", 0.0, 0.0, "iron_hi", 0.80)
                b.slab(Vector3(-0.46, 3.0, 0.84), Vector2(0.92, 3.9), 0.10, COL_VENT, "iron_hi", "iron_hi", 0.84)
                b.slab(Vector3(0.50, 3.9, 0.84), Vector2(0.90, 0.90), 0.10, DIAL_PLATE, "iron_hi", "iron_hi", 0.90)
                b.slab(Vector3(0.50, 2.6, 0.84), Vector2(0.90, 1.5), 0.10, MODULE_LINES, "iron_hi", "iron_hi", 0.80)
                b.tube([Vector3(0.7, 5.2, 0.5), Vector3(0.7, 7.0, 0.5), Vector3(0.7, 8.2, 0.9), Vector3(0.7, 9.8, 0.9)], 0.13, "iron_lo", 6)
        b.pop()
        z -= w


# Mains on the left wall only: three pipes that climb into the ceiling.
static func _pipes(b: Sculpt) -> void:
    for row: Array in [[4.75, 0.30, -8.55, "iron", 2.6], [5.55, 0.22, -8.62, "iron_lo", 4.2], [6.12, 0.15, -8.60, "iron_hi", 5.4]]:
        var y: float = row[0]
        var r: float = row[1]
        var x: float = row[2]
        var up: float = row[4]
        b.tube([Vector3(x, y, 14.9), Vector3(x, y, up - 5.4), Vector3(x + 0.0, y + 0.5, up - 5.9), Vector3(x, 9.8, up - 5.9)], r, row[3], 8, false, 0.86)
        for z in [7.4, 2.9]:
            b.shaft(Vector3(x, y, z - 0.10), Vector3(x, y, z + 0.10), r * 1.42, "iron_hi", 8, true, -1.0, 0.86)
        b.shaft(Vector3(x, 7.6, up - 5.9), Vector3(x, 7.8, up - 5.9), r * 1.42, "iron_hi", 8, true, -1.0, 0.8)
    for z in [5.4, 0.4]:
        b.box(Vector3(-8.95, 5.3, z), Vector3(0.95, 2.2, 0.26), "iron_lo", 0.0, 0.0, "", 0.95)
    # Stop valve on the lowest main.
    b.box(Vector3(-8.40, 4.75, 1.7), Vector3(0.70, 0.84, 0.84), "iron", 0.08, 0.10, "", 0.92)
    b.shaft(Vector3(-8.10, 4.75, 1.7), Vector3(-7.72, 4.75, 1.7), 0.08, "iron_ed", 6)
    b.push(Vector3(-7.72, 4.75, 1.7), Vector3(0, 0, -PI * 0.5))
    b.lathe(Vector3.ZERO, [[0.30, 0.0], [0.38, 0.0], [0.40, 0.05], [0.38, 0.10], [0.30, 0.10], [0.30, 0.0]], 12, "iron_hi", false)
    for a in [0.0, PI * 0.5]:
        b.push(Vector3(0, 0.05, 0), Vector3(0, a, 0))
        b.box(Vector3.ZERO, Vector3(0.64, 0.05, 0.08), "iron_hi")
        b.pop()
    b.pop()


# ---- ceiling ----------------------------------------------------------------
static func _truss(b: Sculpt, original: Mesh) -> void:
    b.adopt(original, [0.92, 1.08], true, _over)
    _beams(b)
    # The curved ribs end on wall brackets instead of hanging free.
    for z in [-16.70, -10.20]:
        for s in [-1.0, 1.0]:
            b.box(Vector3(s * 9.05, 8.78, z), Vector3(1.9, 0.86, 0.86), "iron_lo", 0.0, 0.0, "", 0.92, 0.0, true)
            b.girder(Vector3(s * 9.5, 6.9, z), Vector3(s * 8.35, 8.45, z), Vector2(0.42, 0.42), Vector2(0.42, 0.42), "iron", Vector3.UP, 0.1)


# Two H girders behind the lamp rows, and the heavy wall plates that carry
# them. They close the gap between wall and ceiling. Cast with the ribs, so
# that no contour runs between them.
static func _beams(b: Sculpt) -> void:
    for z in [-9.0, -21.2]:
        b.box(Vector3(0, 9.70, z), Vector3(19.8, 0.20, 0.80), "iron_lo", 0.0, 0.0, "", 0.9, 0.0, true)
        b.box(Vector3(0, 9.42, z), Vector3(19.8, 0.50, 0.26), "iron_dk", 0.0, 0.0, "", 1.0)
        b.box(Vector3(0, 9.14, z), Vector3(19.8, 0.16, 0.80), "iron", 0.0, 0.0, "", 0.9, 0.0, true)
        for x in [-8.6, -6.4, -3.2, 3.2, 6.4, 8.6]:
            b.box(Vector3(x, 9.42, z), Vector3(0.12, 0.50, 0.70), "iron_lo", 0.0, 0.0, "", 0.9)
    for s in [-1.0, 1.0]:
        b.box(Vector3(s * 9.35, 9.44, -6.1), Vector3(1.2, 0.80, 42.0), "iron_lo", 0.0, 0.0, "", 0.86, 0.0, true)
        b.box(Vector3(s * 8.70, 9.12, -6.1), Vector3(0.22, 0.24, 42.0), "iron", 0.0, 0.0, "", 0.86, 0.0, true)


static func _light(b: Sculpt, original: Mesh) -> void:
    # Wall lamps of the old hall hung on boards that are gone: ceiling rows
    # and the archive's own lamps stay.
    b.adopt(original, [1.0, 1.0], true, func(p: Vector3, n: Vector3) -> bool: return n.y > 0.72 or absf(p.x) > 7.4 and p.y < 8.5 or p.y > 6.5 and p.y < 8.0 and p.z < -19.0)


static func _banner(b: Sculpt, original: Mesh) -> void:
    b.adopt(original, [0.92, 1.55], true, _behind)
    for x in [-7.9, 2.0]:
        b.box(Vector3(x, 8.2, -20.15), Vector3(0.42, 3.1, 0.30), "iron_lo", 0.0, 0.0, "", 0.86)


# ---- exhibit ----------------------------------------------------------------
static func _pad(b: Sculpt) -> void:
    # Two-step stand. Top at 0.41: the soles of the exhibit are baked there.
    b.lathe(HUB, [[2.34, 0.10], [2.34, 0.17, "iron_lo", 1.0], [2.10, 0.20, "iron_dk"], [2.10, 0.30, "iron_lo"]], 48, "iron_lo", false)
    # Outer ring cast in separate blocks with open joints.
    for i in range(24):
        if i % 3 == 1:
            continue
        var a: float = TAU * (float(i) - 1.0) / 24.0
        b.push(HUB, Vector3(0, a, 0))
        b.loft([[Vector3(-0.27, 0.16, 2.34), Vector3(0.27, 0.16, 2.34), Vector3(0.245, 0.16, 2.08), Vector3(-0.245, 0.16, 2.08)],
            [Vector3(-0.27, 0.29, 2.32), Vector3(0.27, 0.29, 2.32), Vector3(0.245, 0.34, 2.08), Vector3(-0.245, 0.34, 2.08)]], "iron", 0.96, false, true, "iron_hi", 0.92)
        b.pop()
    # Light rim. The far arc runs behind the ankles and is kept low.
    for i in range(48):
        var a0: float = TAU * float(i) / 48.0
        var a1: float = TAU * float(i + 1) / 48.0
        var toward: float = cos((a0 + a1) * 0.5)
        var tone: float = lerpf(0.36, 1.0, smoothstep(-0.45, 0.10, toward))
        var u0 := Vector3(sin(a0), 0, cos(a0))
        var u1 := Vector3(sin(a1), 0, cos(a1))
        b.quad(HUB + u0 * 2.075 + Vector3(0, 0.369, 0), HUB + u1 * 2.075 + Vector3(0, 0.369, 0), HUB + u1 * 1.93 + Vector3(0, 0.395, 0), HUB + u0 * 1.93 + Vector3(0, 0.395, 0), Vector3.UP, "gate_lamp", tone)
        if i % 6 == 0:
            # Bridges across the light, one per clamp gap.
            var m := Vector3(sin(a0 + 0.13), 0, cos(a0 + 0.13))
            b.push(HUB + m * 2.0 + Vector3(0, 0.392, 0), Vector3(0, a0 + 0.13, 0))
            b.box(Vector3.ZERO, Vector3(0.16, 0.03, 0.22), "iron_lo")
            b.pop()
    # Overlaps the light rim: the two rings turn on different phases and would
    # leave hairline gaps edge to edge.
    b.lathe(HUB, [[1.955, 0.380], [1.950, 0.396], [1.87, 0.408, "iron_hi", 0.9]], 48, "iron_hi", false)
    b.dial(HUB + Vector3(0, 0.409, 0), 1.88, 48, Vector2(1792, 560), 231.0, Color(0.96, 0.96, 0.96))


static func _clamp(b: Sculpt, original: Mesh) -> void:
    b.push(HUB, Vector3.ZERO, Vector3(1.10, 1.0, 1.10))
    b.push(-HUB)
    b.adopt(original, [0.92, 1.0], true, _under)
    b.pop()
    b.pop()


static func _head(b: Sculpt, original: Mesh) -> void:
    # The amber lip is a warning stripe, not a lamp.
    b.adopt(original, [0.92, 1.06], false, _over)
    # Four jaws grip the ring from above.
    for i in range(4):
        b.push(HUB, Vector3(0, TAU * (float(i) + 0.5) / 4.0, 0))
        b.box(Vector3(0, 7.72, 2.06), Vector3(0.62, 0.30, 0.86), "iron", 0.05, 0.08, "iron_hi", 0.94)
        b.box(Vector3(0, 7.46, 2.40), Vector3(0.50, 0.62, 0.20), "iron", 0.04, 0.0, "", 0.98, 0.0, true)
        b.screw(Vector3(0, 7.50, 2.50), Vector3.BACK, 0.10)
        b.pop()


static func _lift(b: Sculpt, original: Mesh) -> void:
    b.adopt(original, [0.92, 1.06], true, _over)
    # The two rams, a third thicker than before, with collars and foot blocks.
    for s in [-1.0, 1.0]:
        var x: float = s * 1.17
        b.shaft(Vector3(x, 8.02, -4.75), Vector3(x, 8.34, -4.75), 0.20, "iron_ed", 10, false)
        b.shaft(Vector3(x, 8.30, -4.75), Vector3(x, 8.90, -4.75), 0.30, "iron", 10, false)
        b.shaft(Vector3(x, 8.28, -4.75), Vector3(x, 8.40, -4.75), 0.36, "iron_hi", 10)
        b.box(Vector3(x, 7.96, -4.75), Vector3(0.74, 0.22, 0.74), "iron", 0.04, 0.08, "iron_hi", 1.0, 0.0, true)


static func _moving(b: Sculpt, kind: String, original: Mesh) -> void:
    match kind:
        "Bearing": b.world = Transform3D(Basis.IDENTITY, Vector3(0, 6.92, -4.75))
        "Tool": b.world = Transform3D(Basis.IDENTITY, Vector3(0, 6.82, -3.56))
        "Optics": b.world = Transform3D(Basis.IDENTITY, Vector3(0, 7.07, -4.75))
        "Scanner": b.world = Transform3D(Basis.IDENTITY, Vector3(0, 6.61, -4.75))
    b.adopt(original, [0.92, 1.06], true, _over)


# ---- archive ------------------------------------------------------------------
static func _stairs(b: Sculpt, original: Mesh) -> void:
    b.adopt(original, [0.58, 0.96], true, func(_p: Vector3, n: Vector3) -> bool: return n.y < -0.9)


static func _memory(b: Sculpt, original: Mesh) -> void:
    # Without the rack that stood against the rear wall beside SERA's outline.
    b.adopt(original, [0.70, 1.0], true, func(p: Vector3, n: Vector3) -> bool: return p.z < -21.0 or _behind(p, n))


static func _archive(b: Sculpt, original: Mesh) -> void:
    b.world = Transform3D(Basis.IDENTITY, Vector3(-4.95, 2.48, -12.1))
    b.adopt(original, [0.55, 0.98])
    for s in [-1.0, 1.0]:
        b.box(Vector3(s * 1.50, 2.46, -0.10), Vector3(0.16, 0.66, 0.24), "moss", 0.0, 0.0, "", 0.92)
        for y in [2.28, 2.64]:
            b.screw(Vector3(s * 1.50, y, 0.02), Vector3.BACK, 0.055)
    b.cluster()


# ---- gate -----------------------------------------------------------------------
static func _local(p: Vector3) -> Vector3:
    return Transform3D(Basis.from_euler(Vector3(0, GATE_YAW, 0)), GATE).affine_inverse() * p


static func _portal(b: Sculpt, original: Mesh) -> void:
    # The blank board behind the leaves goes: the launch tunnel starts there.
    b.adopt(original, [0.92, 1.05], true, func(p: Vector3, n: Vector3) -> bool:
        var q: Vector3 = _local(p)
        if n.dot(Basis.from_euler(Vector3(0, GATE_YAW, 0)) * Vector3.BACK) < -0.80 or n.y < -0.9 and q.y < 0.3:
            return true
        return absf(q.x) < 1.70 and q.y > 0.27 and q.y < 6.0 and q.z < -1.20)


static func _surround(b: Sculpt) -> void:
    b.push(GATE, Vector3(0, GATE_YAW, 0))
    # One main ram on the outer left, outside the ladder.
    b.box(Vector3(-3.75, -0.15, -0.2), Vector3(1.10, 1.0, 1.7), "iron", 0.08, 0.12, "iron_hi", 1.0)
    b.shaft(Vector3(-3.75, 0.3, 0.0), Vector3(-3.75, 3.7, 0.0), 0.40, "iron", 10)
    b.shaft(Vector3(-3.75, 3.5, 0.0), Vector3(-3.75, 3.95, 0.0), 0.50, "iron_hi", 10)
    b.shaft(Vector3(-3.75, 3.9, 0.0), Vector3(-3.75, 6.3, 0.0), 0.22, "iron_ed", 10, false)
    b.box(Vector3(-3.62, 6.55, -0.1), Vector3(1.24, 0.62, 1.4), "iron", 0.06, 0.0, "iron_hi", 1.0, 0.0, true)
    for y in [1.2, 2.7]:
        b.box(Vector3(-3.55, y, -0.2), Vector3(1.10, 0.26, 1.06), "iron_lo", 0.0, 0.0, "", 1.0)
    for s in [-1.0, 1.0]:
        b.quad(Vector3(s * 1.70, -0.6, -1.35), Vector3(s * 4.4, -0.6, -1.35), Vector3(s * 4.4, 7.6, -1.35), Vector3(s * 1.70, 7.6, -1.35), Vector3.BACK, "iron_dk", 0.9)
    b.quad(Vector3(-4.4, 6.0, -1.35), Vector3(4.4, 6.0, -1.35), Vector3(4.4, 9.0, -1.35), Vector3(-4.4, 9.0, -1.35), Vector3.BACK, "iron_dk", 0.8)
    b.quad(Vector3(-1.75, 0.22, -0.9), Vector3(1.75, 0.22, -0.9), Vector3(1.75, 0.22, -1.36), Vector3(-1.75, 0.22, -1.36), Vector3.UP, "iron", 0.9)
    _launch_tunnel(b)
    b.pop()


# The sortie camera flies in here with the interface hidden and stops at
# z -2.1. The existing light panel stands at z -3.04 (x +-1.52, y 1.38 to
# 6.71): the catapult climbs over its lower edge and the second frame covers
# the others, so it reads as lit haze in the tube.
static func _launch_tunnel(b: Sculpt) -> void:
    var deck: float = 1.44
    var section := func(w: float, low: float, h: float, cut: float) -> Array:
        return [Vector2(-w, low), Vector2(-w, h - cut), Vector2(-w + cut * 0.8, h), Vector2(w - cut * 0.8, h), Vector2(w, h - cut), Vector2(w, low)]
    var wall: Array = section.call(1.74, 0.22, 6.10, 0.95)
    # Tube skin: five flat sides, each its own tone.
    for i in range(5):
        var p: Vector2 = wall[i]
        var q: Vector2 = wall[i + 1]
        var middle: Vector2 = (p + q) * 0.5 - Vector2(0, 3.2)
        b.quad(Vector3(p.x, p.y, -1.35), Vector3(q.x, q.y, -1.35), Vector3(q.x, q.y, -11.0), Vector3(p.x, p.y, -11.0), Vector3(-middle.x, -middle.y, 0), "iron_lo", [0.95, 0.80, 0.66, 0.80, 0.95][i])
    # Catapult: flat at the leaves, a climb, then level into the light.
    var slope: Array = [Vector2(-1.20, 0.22), Vector2(-1.52, 0.22), Vector2(-2.92, deck), Vector2(-11.0, deck)]
    for i in range(3):
        var p: Vector2 = slope[i]
        var q: Vector2 = slope[i + 1]
        var up := Vector3(0, p.x - q.x, q.y - p.y)
        b.quad(Vector3(-1.74, p.y, p.x), Vector3(1.74, p.y, p.x), Vector3(1.74, q.y, q.x), Vector3(-1.74, q.y, q.x), up, "iron", [1.0, 1.18, 1.0][i])
        for s in [-1.0, 1.0]:
            var lift := up.normalized()
            b.quad(Vector3(s * 0.98, p.y, p.x) + lift * 0.012, Vector3(s * 1.08, p.y, p.x) + lift * 0.012, Vector3(s * 1.08, q.y, q.x) + lift * 0.012, Vector3(s * 0.98, q.y, q.x) + lift * 0.012, up, "gate_lamp", 0.95)
            # Raised rail with a light top.
            b.quad(Vector3(s * 0.53, p.y, p.x) + lift * 0.09, Vector3(s * 0.69, p.y, p.x) + lift * 0.09, Vector3(s * 0.69, q.y, q.x) + lift * 0.09, Vector3(s * 0.53, q.y, q.x) + lift * 0.09, up, "iron_ed", 1.05)
            for x in [0.53, 0.69]:
                b.quad(Vector3(s * x, p.y, p.x), Vector3(s * x, p.y, p.x) + lift * 0.09, Vector3(s * x, q.y, q.x) + lift * 0.09, Vector3(s * x, q.y, q.x), Vector3(s * (x - 0.61), 0, 0), "iron_lo", 0.9)
    # Arrows up the climb: this way out.
    var run := Vector3(0, deck - 0.22, -1.40).normalized()
    var lift := Vector3(0, 1.40, deck - 0.22).normalized()
    for t in [0.38, 0.92, 1.46]:
        var o: Vector3 = Vector3(0, 0.22, -1.52) + run * float(t) + lift * 0.014
        for s in [-1.0, 1.0]:
            b.face([o + run * 0.20, o + Vector3(s * 0.40, 0, 0) - run * 0.10, o + Vector3(s * 0.40, 0, 0) - run * 0.26, o + run * 0.04], lift, "joint", 1.3)
    # Far end: grey daylight over the wasteland, with the wreck line in front.
    b.quad(Vector3(-1.8, 0.2, -11.0), Vector3(1.8, 0.2, -11.0), Vector3(1.8, 6.2, -11.0), Vector3(-1.8, 6.2, -11.0), Vector3.BACK, "void", 1.0)
    for row: Array in [[1.36, 5.36, 0.86, 0.52, -10.97], [1.18, 5.10, 0.78, 0.78, -10.95], [1.00, 4.84, 0.70, 1.0, -10.93]]:
        var light: Array = []
        for p: Vector2 in section.call(row[0], deck, row[1], row[2]):
            light.append(Vector3(p.x, p.y, row[4]))
        b.face(light, Vector3.BACK, "ice_lamp", row[3])
    for row: Array in [[-0.98, -0.52, 0.62], [-0.52, -0.30, 0.34], [-0.30, 0.10, 0.20], [0.42, 0.62, 0.86], [0.62, 0.98, 0.44]]:
        b.quad(Vector3(row[0], deck, -10.90), Vector3(row[1], deck, -10.90), Vector3(row[1], deck + float(row[2]) * 0.82, -10.90), Vector3(row[0], deck + float(row[2]), -10.90), Vector3.BACK, "iron", 0.9)
    # Frames, tighter spacing near the visitor. Each carries lamps on its cut
    # corners and a dark inner edge, since one mesh gets no contour of its own.
    var depths: Array = [-1.62, -2.78, -4.30, -6.00, -8.00]
    for i in range(depths.size()):
        var z: float = depths[i]
        var narrow: float = 1.30 if i == 1 else 1.46
        var high: float = 5.55 if i == 1 else 5.80
        var low: float = 0.30 if i == 0 else deck - 0.05
        var inner: Array = section.call(narrow, low, high, 0.90)
        b.frame(inner, section.call(1.76, low, 6.14, 0.95), z - 0.17, z + 0.17, "iron_hi", "iron_lo", [1.0, 1.08, 0.9, 1.08, 1.0])
        var edge: Array = section.call(narrow + 0.035, low, high + 0.035, 0.92)
        for k in range(5):
            var p: Vector2 = inner[k]
            var q: Vector2 = inner[k + 1]
            var u: Vector2 = edge[k]
            var v: Vector2 = edge[k + 1]
            b.quad(Vector3(p.x, p.y, z + 0.173), Vector3(q.x, q.y, z + 0.173), Vector3(v.x, v.y, z + 0.173), Vector3(u.x, u.y, z + 0.173), Vector3.BACK, "void", 0.8)
        for s in [-1.0, 1.0]:
            var u := Vector2(narrow, high - 0.90)
            var v := Vector2(narrow - 0.72, high)
            var m: Vector2 = u.lerp(v, 0.18)
            var n: Vector2 = u.lerp(v, 0.82)
            var near := Vector2(0.07, 0.06)
            var out := Vector2(0.19, 0.16)
            b.quad(Vector3(s * (m.x + near.x), m.y + near.y, z + 0.18), Vector3(s * (n.x + near.x), n.y + near.y, z + 0.18), Vector3(s * (n.x + out.x), n.y + out.y, z + 0.18), Vector3(s * (m.x + out.x), m.y + out.y, z + 0.18), Vector3.BACK, "ice_lamp" if i > 1 else "gate_lamp", 1.0)
            b.box(Vector3(s * (narrow + 0.20), low + 0.90, z + 0.17), Vector3(0.22, 0.42, 0.06), "joint", 0.0, 0.0, "", 0.95)


static func _ramp(b: Sculpt, original: Mesh) -> void:
    b.adopt(original, [0.92, 1.0], true, func(p: Vector3, _n: Vector3) -> bool: return p.z > PATH_LAMPS_Z)


static func _kiosk(b: Sculpt, original: Mesh) -> void:
    b.world = Transform3D(Basis.from_euler(Vector3(0, GATE_YAW, 0)), GATE)
    b.adopt(original, [0.92, 1.10])


# ---- near terminals -------------------------------------------------------------
# Poses of the canonical placement; used for the baked light only.
static func _system_pose() -> Transform3D:
    return Transform3D(Basis.from_euler(Vector3(0, 0.576, 0)), Vector3(-1.7, 0.1, 4.4))


static func _training_pose() -> Transform3D:
    return Transform3D(Basis.from_euler(Vector3(0, -0.768, 0)), Vector3(1.55, 0.2, 4.9))


# Doubler plate welded over a corner of the screen box: L-shaped, same paint,
# 0.04 proud, two screws. way is the sign of the corner.
static func _doubler(b: Sculpt, half: Vector2, way: Vector2, z: float, tint: String, stretch: float) -> void:
    var leg := Vector2(0.34 * stretch, 0.30)
    var t := Vector2(0.105 * stretch, 0.085)
    b.push(Vector3(way.x * half.x, way.y * half.y, 0), Vector3.ZERO, Vector3(way.x, way.y, 1))
    b.box(Vector3(-leg.x * 0.5 + 0.03, -t.y * 0.5 + 0.03, z), Vector3(leg.x, t.y, 0.06), tint, 0.0, 0.0, "", 1.06, 0.0, true)
    b.box(Vector3(-t.x * 0.5 + 0.03, -leg.y * 0.5 - t.y * 0.5 + 0.03, z), Vector3(t.x, leg.y - t.y, 0.06), tint, 0.0, 0.0, "", 1.0, 0.0, true)
    # Return on the outer side of the box.
    b.box(Vector3(0.045, -leg.y * 0.5 + 0.03, z - 0.16), Vector3(0.05, leg.y, 0.36), tint, 0.0, 0.0, "", 0.94)
    for p in [Vector2(-leg.x + 0.10, -t.y * 0.5 + 0.03), Vector2(-t.x * 0.5 + 0.03, -leg.y + 0.07)]:
        b.push(Vector3(p.x, p.y, z + 0.03), Vector3.ZERO, Vector3(stretch, 1, 1))
        b.screw(Vector3.ZERO, Vector3.BACK, 0.034, "iron_ed", 0.4 + p.x)
        b.pop()
    b.pop()


# The loader squeezes SYSTEM to 70 % in X; round pieces are drawn wider.
static func _system(b: Sculpt, original: Mesh) -> void:
    b.world = _system_pose()
    b.adopt(original, [0.52, 0.96, true])
    var wide: float = 1.0 / 0.7
    # Steel shoes under the plinth: it stands on the deck like a machine.
    for s in [-1.0, 1.0]:
        b.box(Vector3(s * 0.70, 0.115, -0.02), Vector3(0.34, 0.12, 1.50), "iron", 0.0, 0.0, "iron_hi", 0.90)
        b.push(Vector3(s * 0.70, 0.175, 0.64), Vector3.ZERO, Vector3(wide, 1, 1))
        b.screw(Vector3.ZERO, Vector3.UP, 0.055)
        b.pop()
    b.cluster()
    b.push(Vector3(0, 1.7485, 0.181), Vector3(-0.2095, 0, 0))
    _doubler(b, Vector2(0.84, 0.44), Vector2(-1, 1), -0.02, "frost", wide)
    _doubler(b, Vector2(0.84, 0.44), Vector2(1, -1), -0.02, "frost", wide)
    # Radiator fins stand out of both flanks of the box.
    for s in [-1.0, 1.0]:
        for i in range(4):
            b.box(Vector3(s * 0.94, 0.06 - 0.13 * float(i) + (0.10 if s < 0.0 else 0.22), -0.24), Vector3(0.20, 0.055, 0.30), "iron_lo", 0.0, 0.0, "iron_hi", 1.0)
    b.pop()
    b.cluster()
    # One strut under the key tray, away from the fan.
    b.push(Vector3(0.66, 0, 0), Vector3.ZERO, Vector3(wide, 1, 1))
    b.ram(Vector3(0, 0.34, 0.62), Vector3(0, 0.86, 0.94), 0.050, 0.55, "iron")
    b.pop()
    # Feed from the deck lead up the back of the box.
    b.box(Vector3(-1.02, 0.29, -0.21), Vector3(0.44, 0.24, 0.34), "iron", 0.03, 0.04, "iron_hi")
    b.tube([Vector3(-1.0, 0.38, -0.26), Vector3(-1.02, 0.80, -0.36), Vector3(-0.92, 1.30, -0.36), Vector3(-0.60, 1.62, -0.20)], 0.055, "iron_dk", 6, false, 1.2)
    b.cluster()


static func _training(b: Sculpt, original: Mesh) -> void:
    b.world = _training_pose()
    b.adopt(original, [0.52, 0.94, true])
    for s in [-1.0, 1.0]:
        b.box(Vector3(s * 0.58, 0.02, 0.0), Vector3(0.26, 0.14, 1.36), "iron", 0.0, 0.0, "iron_hi", 0.90)
        b.screw(Vector3(s * 0.58, 0.09, 0.62), Vector3.UP, 0.05)
    b.cluster()
    b.push(Vector3(-0.15, 2.1145, 0.1805), Vector3(-0.2968, 0, 0))
    _doubler(b, Vector2(0.50, 0.52), Vector2(1, 1), -0.02, "sand", 1.0)
    _doubler(b, Vector2(0.50, 0.52), Vector2(-1, -1), -0.02, "sand", 1.0)
    for s in [-1.0, 1.0]:
        for i in range(4):
            b.box(Vector3(s * 0.57, 0.30 - 0.12 * float(i) - (0.12 if s < 0.0 else 0.0), -0.26), Vector3(0.16, 0.05, 0.28), "iron_lo", 0.0, 0.0, "iron_hi", 1.0)
    b.pop()
    b.cluster()
    b.ram(Vector3(-0.50, 0.44, 0.46), Vector3(-0.50, 1.02, 0.80), 0.050, 0.55, "iron")
    b.cluster()


static func _mast(b: Sculpt, original: Mesh) -> void:
    b.world = _training_pose()
    b.adopt(original, [0.52, 0.94, true])
    b.box(Vector3(1.20, 0.29, -0.29), Vector3(0.24, 0.22, 0.34), "iron", 0.03, 0.04, "iron_hi")
    b.cluster()
