extends RefCounted
## NEXUS command room, cast shapes. Front of the hall is +Z, up +Y, metres,
## world coordinates of command_nexus. Three signs return from the starter
## garage: the five-sided arch, the lifting ring and the round stand.
const Sculpt = preload("res://tools/nexus_room/room_sculpt.gd")
const HUB := Vector3(0, 0, -4.75)
const GATE := Vector3(6.10, 0.80, -24.75)
const GATE_YAW := -16.0 * PI / 180.0
const ARCHES: Array = [3.25, -4.75, -12.5, -20.0, -26.6]
const DARK := "void"


static func build(b: Sculpt, kind: String) -> bool:
    match kind:
        "Floor": _floor(b)
        "Bulkhead": _bulkhead(b)
        "Walls":
            _wall(b, -1.0)
            _wall(b, 1.0)
        # Neighbouring arches stay separate meshes: their contours are what
        # makes the hall read as a row of frames.
        "ArchesOdd":
            for i in [0, 2, 4]:
                _arch(b, i)
        "ArchesEven":
            for i in [1, 3]:
                _arch(b, i)
        "Ceiling": _ceiling(b)
        "Rail": _rail(b)
        "Light": _light(b)
        "Bus": _banner(b)
        "Pad": _pad(b)
        "Clamp": _clamp(b)
        "Head": _head(b)
        "Lift":
            _lift(b)
            # The ring always lies between the two on screen: one draw serves both.
            _optic(b)
        "Bearing": _bearing(b)
        "Tool": _tool(b)
        "Optics": _optics(b)
        "Scanner": _scanner(b)
        "Stairs": _stairs(b)
        "Platform": _platform(b)
        "Memory": _memory(b)
        "Archive": _archive(b)
        "Portal": _portal(b)
        "Ramp": _ramp(b)
        "Kiosk": _kiosk(b)
        "System": _system(b)
        "Training": _training(b)
        "Mast": _mast(b)
        "Tracker": _tracker(b)
        _:
            return false
    return true


# ---- hall ------------------------------------------------------------------
static func _flat(b: Sculpt, x0: float, x1: float, z0: float, z1: float, y: float) -> void:
    # Vertex alpha 0 hands the surface to the deck shader.
    for t in [[Vector3(x0, y, z1), Vector3(x1, y, z1), Vector3(x1, y, z0)], [Vector3(x0, y, z1), Vector3(x1, y, z0), Vector3(x0, y, z0)]]:
        b._tri(t, [Vector2(1568, 336), Vector2(1568, 336), Vector2(1568, 336)], Color(0.3, 0.35, 0.4, 0.0))


static func _floor(b: Sculpt) -> void:
    _flat(b, -10.0, 10.0, -27.3, 12.6, 0.165)
    # Lettering in the same mesh as the deck, so no contour is drawn round it.
    _word(b)


static func _word(b: Sculpt) -> void:
    # NEXUS on the walkway, sized to stand between the two near terminals.
    var h: float = 0.52
    var w: float = 0.175
    var t: float = 0.054
    var pitch: float = 0.24
    var y: float = 0.172
    var z: float = 2.05
    var strokes: Dictionary = {
        "N": [[-1, -1, -1, 1], [-1, 1, 1, -1], [1, -1, 1, 1]], "E": [[-1, -1, -1, 1], [-1, 1, 1, 1], [-1, 0, 0.7, 0], [-1, -1, 1, -1]],
        "X": [[-1, -1, 1, 1], [-1, 1, 1, -1]], "U": [[-1, 1, -1, -1], [-1, -1, 1, -1], [1, -1, 1, 1]],
        "S": [[1, 1, -1, 1], [-1, 1, -1, 0], [-1, 0, 1, 0], [1, 0, 1, -1], [1, -1, -1, -1]]}
    var word := "NEXUS"
    for i in range(word.length()):
        var x: float = (float(i) - 2.0) * pitch
        for s: Array in strokes[word[i]]:
            var a := Vector2(x + float(s[0]) * (w - t) * 0.5, z - float(s[1]) * (h - t) * 0.5)
            var c := Vector2(x + float(s[2]) * (w - t) * 0.5, z - float(s[3]) * (h - t) * 0.5)
            var along: Vector2 = (c - a).normalized() * t * 0.5
            b.stripe(a - along, c + along, t, "mark", y, 1.42)
    b.stripe(Vector2(-0.58, z + 0.42), Vector2(0.58, z + 0.42), 0.04, "joint", y, 1.35)


static func _section(low: bool, grow: float) -> Array:
    # Near arches carry a low shoulder; the two far ones stay clear of the gate.
    var knee := Vector2(9.15, 6.40) if low else Vector2(9.15, 7.40)
    var crown := Vector2(5.80, 9.20) if low else Vector2(7.00, 9.20)
    if grow <= 0.0:
        return [Vector2(-knee.x, 0.10), Vector2(-knee.x, knee.y), Vector2(-crown.x, crown.y), Vector2(crown.x, crown.y), Vector2(knee.x, knee.y), Vector2(knee.x, 0.10)]
    return [Vector2(-9.88, 0.10), Vector2(-9.88, knee.y + 0.42), Vector2(-crown.x - 0.28, 9.82), Vector2(crown.x + 0.28, 9.82), Vector2(9.88, knee.y + 0.42), Vector2(9.88, 0.10)]


static func _arch(b: Sculpt, index: int) -> void:
    var z: float = ARCHES[index]
    var low: bool = index < 3
    var tones: Array = [0.98, 1.04, 0.92, 1.04, 0.98]
    b.frame(_section(low, 0.0), _section(low, 1.0), z - 0.42, z + 0.42, "hull_lo", "trim", tones)
    # Splice plates on the four knuckles, as on the garage arch.
    var inner: Array = _section(low, 0.0)
    var outer: Array = _section(low, 1.0)
    for i in range(1, 5):
        var at: Vector2 = (inner[i] + outer[i]) * 0.5
        b.push(Vector3(at.x, at.y, z + 0.42), Vector3(PI * 0.5, 0, 0))
        b.lathe(Vector3.ZERO, [[0.50, 0.0], [0.50, 0.09], [0.42, 0.13]], 6, "hull", true)
        b.lathe(Vector3.ZERO, [[0.15, 0.13], [0.15, 0.20, "trim"]], 6, "trim", true)
        b.pop()
    for s in [-1.0, 1.0]:
        # Foot and one brass collar per column.
        b.box(Vector3(s * 9.40, 0.42, z), Vector3(1.10, 0.62, 1.20), "hull_lo", 0.10, 0.16, "hull")
        b.box(Vector3(s * 9.48, 2.10, z), Vector3(0.80, 0.20, 0.96), "joint", 0.0, 0.0, "", 0.9)
        b.push(Vector3(s * 9.50, 4.05, z + 0.43))
        b.decal(Vector3.ZERO, Vector2(0.34, 2.60), "trim", 0.9)
        b.pop()


static func _bulkhead(b: Sculpt) -> void:
    var z: float = -27.20
    # Rear wall, open behind the gate for the launch tunnel.
    b.quad(Vector3(-9.9, 0, z), Vector3(3.6, 0, z), Vector3(3.6, 9.85, z), Vector3(-9.9, 9.85, z), Vector3.BACK, "dark", 0.80)
    b.quad(Vector3(8.6, 0, z), Vector3(9.9, 0, z), Vector3(9.9, 9.85, z), Vector3(8.6, 9.85, z), Vector3.BACK, "dark", 0.80)
    b.quad(Vector3(3.6, 7.2, z), Vector3(8.6, 7.2, z), Vector3(8.6, 9.85, z), Vector3(3.6, 9.85, z), Vector3.BACK, "dark", 0.80)
    # One blast door behind the exhibit: a single quiet field. Its only seam
    # lies well left of SERA; no line stands behind the head.
    b.quad(Vector3(-4.6, 0.15, z + 0.20), Vector3(3.4, 0.15, z + 0.20), Vector3(3.4, 5.2, z + 0.20), Vector3(-4.6, 5.2, z + 0.20), Vector3.BACK, "dark", 1.32)
    b.box(Vector3(-3.50, 2.66, z + 0.23), Vector3(0.14, 5.0, 0.08), "void", 0.0, 0.0, "", 1.0)
    b.box(Vector3(-4.75, 2.70, z + 0.26), Vector3(0.36, 5.2, 0.44), "wall", 0.0, 0.0, "", 0.9)
    b.box(Vector3(-0.65, 5.36, z + 0.26), Vector3(8.5, 0.36, 0.44), "wall", 0.0, 0.0, "", 0.9)
    # Behind the visitor.
    b.quad(Vector3(-9.9, 0, 12.55), Vector3(9.9, 0, 12.55), Vector3(9.9, 9.85, 12.55), Vector3(-9.9, 9.85, 12.55), Vector3.FORWARD, "wall", 0.8)
    b.box(Vector3(0, 2.6, 12.45), Vector3(5.2, 5.0, 0.3), "hull_lo", 0.0, 0.0, "", 0.8)


static func _wall(b: Sculpt, s: float) -> void:
    b.quad(Vector3(s * 9.86, 0, 12.55), Vector3(s * 9.86, 0, -27.25), Vector3(s * 9.86, 9.85, -27.25), Vector3(s * 9.86, 9.85, 12.55), Vector3(-s, 0, 0), "wall", 1.22)
    b.box(Vector3(s * 9.74, 0.45, -7.3), Vector3(0.30, 0.62, 39.6), "wall_hi", 0.0, 0.0, "", 0.80)
    for i in range(4):
        var z0: float = ARCHES[i] - 0.42
        var z1: float = ARCHES[i + 1] + 0.42
        var mid: float = (z0 + z1) * 0.5
        var w: float = z0 - z1 - 1.5
        b.push(Vector3(s * 9.84, 0, mid), Vector3(0, -s * PI * 0.5, 0))
        # One large recess per bay; what it holds differs, plain wall remains.
        b.panel(Vector3(0, 3.55, 0.0), Vector2(w, 4.9), 0.34, 0.30, "wall_hi", "dark", 0.60, 1.0)
        if s > 0.0 and i >= 2:
            if i == 2:
                # Air plant: one bank of blades, one duct.
                b.louver(Vector3(-0.85, 3.7, 0.06), Vector2(3.1, 3.3), 6, 0.20, "wall_hi", "void")
                b.shaft(Vector3(1.75, 0.4, 0.42), Vector3(1.75, 8.6, 0.42), 0.36, "hull_lo", 8, false)
                for y in [2.0, 5.2]:
                    b.lathe(Vector3(1.75, y, 0.42), [[0.36, -0.14], [0.46, -0.14], [0.46, 0.14], [0.36, 0.14]], 8, "joint", false)
            else:
                # Spare limb plates, three large blanks in a rack.
                for x in [-1.35, 0.0, 1.35]:
                    b.box(Vector3(x, 3.1, 0.30), Vector3(1.02, 3.2, 0.26), "hull_lo", 0.06, 0.0, "", 0.95 + 0.06 * x)
                b.box(Vector3(0, 2.2, 0.46), Vector3(4.2, 0.22, 0.16), "joint", 0.0, 0.0, "", 0.9)
        elif s > 0.0:
            b.box(Vector3(0, 3.55, 0.16), Vector3(w - 2.2, 3.2, 0.20), "wall", 0.0, 0.0, "", 1.0)
            b.box(Vector3(0, 1.75, 0.30), Vector3(w - 1.8, 0.20, 0.30), "hull_lo", 0.0)
        else:
            b.box(Vector3(0, 3.0, 0.14), Vector3(w - 1.8, 0.22, 0.18), "wall_hi", 0.0)
        b.pop()


static func _ceiling(b: Sculpt) -> void:
    b.quad(Vector3(-9.9, 9.84, 12.5), Vector3(9.9, 9.84, 12.5), Vector3(9.9, 9.84, -27.2), Vector3(-9.9, 9.84, -27.2), Vector3.DOWN, "void", 1.0)
    # Two broad trays per bay, darker than the arches that carry them.
    var ends: Array = [12.0] + ARCHES
    for i in range(5):
        var z0: float = ends[i] - 0.75
        var z1: float = ends[i + 1] + 0.75
        for s in [-1.0, 1.0]:
            b.push(Vector3(s * 4.05, 9.80, (z0 + z1) * 0.5), Vector3(PI * 0.5, 0, 0))
            b.panel(Vector3.ZERO, Vector2(4.5, z0 - z1), 0.30, 0.16, "wall", "dark", 0.40, 0.8)
            b.pop()


static func _rail(b: Sculpt) -> void:
    # Twin runway: leads the eye to the inspection ring it serves.
    for s in [-1.0, 1.0]:
        b.box(Vector3(s * 1.40, 9.06, 3.4), Vector3(0.34, 0.16, 17.6), "hull_lo", 0.0, 0.0, "", 1.0, 0.0, true)
        b.box(Vector3(s * 1.40, 8.92, 3.4), Vector3(0.62, 0.12, 17.6), "hull", 0.0, 0.0, "", 1.0, 0.0, true)
        b.box(Vector3(s * 1.40, 8.90, -5.35), Vector3(0.80, 0.42, 0.22), "joint", 0.0, 0.0, "", 1.0, 0.0, true)


static func _light(b: Sculpt) -> void:
    # Ceiling rows. They dim with distance, so depth is stated by light alone.
    for i in range(4):
        var z0: float = ARCHES[i] - 1.45
        var z1: float = ARCHES[i + 1] + 1.45
        for s in [-1.0, 1.0]:
            b.box(Vector3(s * 4.05, 9.60, (z0 + z1) * 0.5), Vector3(0.46, 0.10, z0 - z1), "ice_lamp", 0.0, 0.0, "", [0.80, 0.66, 0.46, 0.34][i], 0.0, true)


static func _banner(b: Sculpt) -> void:
    b.box(Vector3(-3.30, 6.22, -19.62), Vector3(11.8, 1.06, 0.72), "hull_lo", 0.0, 0.0, "", 0.72, 0.0, true)
    b.box(Vector3(-3.30, 6.80, -19.62), Vector3(11.8, 0.12, 0.90), "hull", 0.0, 0.0, "", 0.72, 0.0, true)
    b.box(Vector3(-0.92, 6.19, -19.06), Vector3(6.74, 1.16, 0.40), "hull_lo", 0.0, 0.0, "", 0.86, 0.0, true)
    b.image(Vector3(-4.16, 5.711, -18.84), Vector3(2.32, 5.711, -18.84), Vector3(2.32, 6.669, -18.84), Vector3(-4.16, 6.669, -18.84), Rect2(1027, 163, 1017, 137), Color(0.62, 0.64, 0.66))
    for x in [-7.6, 2.0]:
        b.box(Vector3(x, 8.32, -19.62), Vector3(0.34, 3.0, 0.34), "hull_lo", 0.0, 0.0, "", 0.8)


# ---- exhibit ----------------------------------------------------------------
static func _pad(b: Sculpt) -> void:
    # Two-step stand. Top at 0.41: the soles of the exhibit are baked there.
    b.lathe(HUB, [[2.30, 0.16], [2.30, 0.25, "hull_lo", 1.0], [2.24, 0.28, "hull", 1.1], [2.12, 0.28, "trim"], [2.10, 0.34, "joint", 1.0], [2.06, 0.36, "joint", 1.1]], 48, "hull_lo", false)
    # Light rim. The far arc runs behind the ankles and is kept low.
    for i in range(48):
        var a0: float = TAU * float(i) / 48.0
        var a1: float = TAU * float(i + 1) / 48.0
        var toward: float = cos((a0 + a1) * 0.5)
        var tone: float = lerpf(0.36, 1.0, smoothstep(-0.45, 0.10, toward))
        var u0 := Vector3(sin(a0), 0, cos(a0))
        var u1 := Vector3(sin(a1), 0, cos(a1))
        b.quad(HUB + u0 * 2.075 + Vector3(0, 0.369, 0), HUB + u1 * 2.075 + Vector3(0, 0.369, 0), HUB + u1 * 1.93 + Vector3(0, 0.395, 0), HUB + u0 * 1.93 + Vector3(0, 0.395, 0), Vector3.UP, "gate_lamp", tone)
    # Overlaps the light rim: the two rings turn on different phases and would
    # leave hairline gaps edge to edge.
    b.lathe(HUB, [[1.955, 0.380], [1.950, 0.396], [1.87, 0.408, "hull_hi", 0.9]], 48, "hull_hi", false)
    b.dial(HUB + Vector3(0, 0.409, 0), 1.88, 48, Vector2(1792, 560), 231.0, Color(1.0, 0.93, 0.86))


static func _clamp(b: Sculpt) -> void:
    # Deck sockets of the four leads. They share this draw: they never meet
    # the stand on screen.
    for at: Vector3 in [Vector3(-3.72, 0, 0.30), Vector3(3.76, 0, 0.08), Vector3(-7.24, 0, -13.66), Vector3(8.56, 0, -16.92)]:
        b.box(at + Vector3(0, 0.26, 0), Vector3(0.44, 0.22, 0.54), "hull_lo", 0.04, 0.05, "hull")
        b.box(at + Vector3(0, 0.385, 0), Vector3(0.18, 0.05, 0.30), "joint", 0.0)
    for i in range(8):
        var a: float = TAU * (float(i) + 0.5) / 8.0
        b.push(HUB, Vector3(0, a, 0))
        b.box(Vector3(0, 0.27, 2.20), Vector3(0.62, 0.20, 0.34), "hull", 0.04, 0.05, "hull_hi")
        b.box(Vector3(0, 0.385, 2.16), Vector3(0.26, 0.05, 0.22), "joint", 0.0, 0.0, "", 1.1)
        b.pop()


static func _head(b: Sculpt) -> void:
    var at := HUB + Vector3(0, 7.10, 0)
    b.lathe(at, [[1.52, 0.42, "trim"], [1.52, 0.10, "trim"], [1.60, 0.02, "hull"], [1.68, 0.02, "hull"], [1.70, 0.10, "trim"], [1.98, 0.10, "trim"],
        [2.00, 0.0, "trim"], [2.10, 0.0, "joint", 1.1], [2.16, 0.05, "joint", 1.2], [2.26, 0.14, "hull_hi"], [2.26, 0.52, "hull_hi"], [2.12, 0.66, "hull_hi", 1.1], [1.60, 0.71, "hull_lo"], [1.52, 0.60, "trim"]], 12, "hull", false)
    var apothem: float = 2.26 * cos(PI / 12.0)
    for i in range(12):
        if i == 0:
            continue
        b.push(at, Vector3(0, TAU * float(i) / 12.0, 0))
        if i % 3 == 0:
            b.box(Vector3(0, 0.33, apothem + 0.04), Vector3(0.40, 0.46, 0.16), "joint", 0.0, 0.0, "", 1.0, 0.0, true)
        else:
            b.panel(Vector3(0, 0.33, apothem), Vector2(0.86, 0.30), 0.06, 0.05, "bone", "hull_lo", 0.07)
        b.pop()
    # Name plate faces the entrance.
    b.box(Vector3(0, 7.414, -2.53), Vector3(1.60, 0.44, 0.17), "hull_lo", 0.0, 0.0, "", 1.0, 0.0, true)
    b.image(Vector3(-0.71, 7.265, -2.432), Vector3(0.71, 7.265, -2.432), Vector3(0.71, 7.563, -2.432), Vector3(-0.71, 7.563, -2.432), Rect2(1539, 99, 313, 57), Color(0.92, 0.96, 1.0))


static func _lift(b: Sculpt) -> void:
    b.box(HUB + Vector3(0, 9.52, 0), Vector3(3.3, 0.56, 1.9), "hull_lo", 0.0, 0.3, "", 0.95, 0.0, true)
    b.lathe(HUB, [[0.52, 7.50], [0.52, 8.10, "hull_lo"], [0.66, 8.16, "joint"], [0.66, 8.40, "joint"], [0.52, 8.46, "hull_lo"], [0.52, 9.10, "hull_lo"], [0.80, 9.26, "hull"]], 8, "hull_lo", false, true)
    for i in range(3):
        var a: float = TAU * float(i) / 3.0 + PI
        var way := Vector3(sin(a), 0, cos(a))
        b.girder(HUB + way * 0.46 + Vector3(0, 8.62, 0), HUB + way * 1.88 + Vector3(0, 7.86, 0), Vector2(0.34, 0.46), Vector2(0.28, 0.34), "hull", Vector3.UP, 0.2)
        b.box(HUB + way * 1.88 + Vector3(0, 7.86, 0), Vector3(0.50, 0.26, 0.50), "joint", 0.0, 0.1)


static func _optic(b: Sculpt) -> void:
    var at := HUB + Vector3(0, 6.54, 0)
    # Lens hub, fixed. The bearing turns round it.
    b.lathe(at, [[0.30, 0.0, "ice_lamp", 1.0], [0.32, 0.0, "ice_lamp"], [0.42, -0.01, "trim"], [0.54, 0.08, "hull_hi"], [0.60, 0.26, "hull"], [0.44, 0.36, "trim"], [0.44, 1.0, "hull_lo"]], 12, "hull", false, true)


static func _bearing(b: Sculpt) -> void:
    b.world = Transform3D(Basis.IDENTITY, Vector3(0, 6.92, -4.75))
    b.lathe(Vector3.ZERO, [[1.06, 0.12, "trim"], [1.06, -0.06, "trim"], [1.12, -0.12, "hull"], [1.34, -0.12, "hull"], [1.42, -0.04, "hull_hi"], [1.42, 0.14, "hull"], [1.06, 0.18, "hull_lo"]], 24, "hull", false)
    for i in range(3):
        b.push(Vector3.ZERO, Vector3(0, TAU * (float(i) + 0.5) / 3.0, 0))
        b.box(Vector3(0, 0.02, 0.82), Vector3(0.24, 0.16, 0.66), "hull_lo", 0.0, 0.0, "", 1.0, 0.0, true)
        b.pop()
        b.push(Vector3.ZERO, Vector3(0, TAU * float(i) / 3.0, 0))
        b.box(Vector3(0, 0.0, 1.19), Vector3(0.36, 0.30, 0.40), "joint", 0.0, 0.05, "", 1.0, 0.0, true)
        b.pop()


static func _tool(b: Sculpt) -> void:
    b.world = Transform3D(Basis.IDENTITY, Vector3(0, 6.82, -3.56))
    b.box(Vector3(0, 0.02, 0), Vector3(0.18, 0.26, 0.20), "hull_hi", 0.0, 0.0, "", 1.0, 0.0, true)
    b.box(Vector3(0, -0.14, 0), Vector3(0.10, 0.07, 0.12), "gate_lamp", 0.0, 0.0, "", 1.0, 0.0, true)


static func _optics(b: Sculpt) -> void:
    for i in range(6):
        var a0: float = TAU * float(i) / 6.0 + 0.07
        var a1: float = TAU * float(i + 1) / 6.0 - 0.07
        for j in range(4):
            var t0: float = lerpf(a0, a1, float(j) / 4.0)
            var t1: float = lerpf(a0, a1, float(j + 1) / 4.0)
            var u0 := Vector3(sin(t0), 0, cos(t0))
            var u1 := Vector3(sin(t1), 0, cos(t1))
            b.quad(u0 * 1.73 + Vector3(0, -0.02, 0), u1 * 1.73 + Vector3(0, -0.02, 0), u1 * 1.95 + Vector3(0, -0.02, 0), u0 * 1.95 + Vector3(0, -0.02, 0), Vector3.DOWN, "gate_lamp", 1.0)
            b.quad(u0 * 1.95 + Vector3(0, -0.02, 0), u1 * 1.95 + Vector3(0, -0.02, 0), u1 * 1.95 + Vector3(0, 0.06, 0), u0 * 1.95 + Vector3(0, 0.06, 0), u0, "gate_lamp", 0.8)


static func _scanner(b: Sculpt) -> void:
    b.world = Transform3D(Basis.IDENTITY, Vector3(0, 6.61, -4.75))
    b.lathe(Vector3.ZERO, [[1.34, 0.08, "hull_lo"], [1.34, -0.04, "gate_lamp", 0.8], [1.38, -0.07, "hull"], [1.50, -0.07, "hull"], [1.55, -0.02, "hull_hi"], [1.55, 0.07, "hull_hi"], [1.50, 0.11, "hull_hi"], [1.34, 0.08, "hull_hi"]], 32, "hull", false)
    for i in range(4):
        b.push(Vector3.ZERO, Vector3(0, TAU * (float(i) + 0.5) / 4.0, 0))
        b.box(Vector3(0, 0.02, 1.47), Vector3(0.34, 0.16, 0.16), "joint", 0.0, 0.0, "", 1.0, 0.0, true)
        b.pop()


# ---- data archive ------------------------------------------------------------
static func _stairs(b: Sculpt) -> void:
    var steps: int = 8
    var z0: float = -4.80
    var z1: float = -10.10
    var run: float = (z0 - z1) / float(steps)
    var rise: float = (2.36 - 0.16) / float(steps)
    for i in range(steps):
        var y: float = 0.16 + rise * float(i + 1)
        var z: float = z0 - run * (float(i) + 0.5)
        b.box(Vector3(-4.95, y - 0.09, z), Vector3(1.90, 0.18, run), "hull_lo", 0.0, 0.0, "hull_lo", 1.34)
        b.box(Vector3(-4.95, y - 0.05, z + run * 0.5 + 0.01), Vector3(1.90, 0.10, 0.06), "joint", 0.0, 0.0, "", 1.1)
        b.quad(Vector3(-5.88, y - rise, z + run * 0.42), Vector3(-4.02, y - rise, z + run * 0.42), Vector3(-4.02, y - 0.1, z + run * 0.42), Vector3(-5.88, y - 0.1, z + run * 0.42), Vector3.BACK, "dark", 1.0)
    # Stringers and rails. The rail stays below the two archive screens.
    for s in [-1.0, 1.0]:
        var x: float = -4.95 + s * 1.05
        b.push(Vector3(x, 0, 0), Vector3(0, -PI * 0.5, 0))
        # Local X runs up the flight: world -Z.
        b.prism([Vector2(4.55, 0.16), Vector2(5.30, 0.16), Vector2(10.45, 2.16), Vector2(10.45, 2.62), Vector2(9.95, 2.62), Vector2(4.55, 0.52)], -0.09, 0.09, "hull", "hull", 0.95)
        b.pop()
        for z in [-5.2, -7.6, -10.0]:
            var ground: float = 0.36 + (z0 - z) / (z0 - z1) * 2.2
            b.box(Vector3(x, ground + 0.34, z), Vector3(0.13, 0.80, 0.13), "hull_lo")
        b.girder(Vector3(x, 1.24, -5.05), Vector3(x, 3.30, -10.05), Vector2(0.15, 0.15), Vector2(0.15, 0.15), "hull", Vector3.UP, 0.2)


static func _platform(b: Sculpt) -> void:
    b.box(Vector3(-4.95, 2.18, -11.75), Vector3(3.5, 0.36, 3.4), "hull_lo", 0.0, 0.0, "plate")
    b.box(Vector3(-4.95, 2.28, -10.04), Vector3(3.6, 0.20, 0.10), "joint", 0.0, 0.0, "", 1.0)
    # Record drawers under the deck.
    for x in [-3.95, -5.95]:
        b.box(Vector3(x, 1.06, -11.25), Vector3(1.30, 1.90, 2.0), "wall_hi", 0.0, 0.0, "", 1.0)
        for y in [0.62, 1.12, 1.62]:
            b.box(Vector3(x, y, -10.22), Vector3(1.10, 0.38, 0.10), "hull_lo", 0.0, 0.0, "", 1.05)
            b.box(Vector3(x, y + 0.04, -10.16), Vector3(0.34, 0.09, 0.05), "joint")
    b.box(Vector3(-3.32, 1.10, -13.20), Vector3(0.26, 2.0, 0.26), "hull_lo")
    # Short guard on the open side only.
    b.box(Vector3(-3.26, 2.86, -11.9), Vector3(0.12, 0.12, 2.6), "hull")
    for z in [-10.7, -13.1]:
        b.box(Vector3(-3.26, 2.60, z), Vector3(0.12, 0.60, 0.12), "hull_lo")


static func _memory(b: Sculpt) -> void:
    # Record towers of unequal height; their heads stand above the name board.
    var rows: Array = [[-6.35, 5.95, 1.0], [-5.35, 6.75, 0.90], [-4.35, 6.35, 1.06], [-3.40, 5.75, 0.94]]
    for i in range(rows.size()):
        var x: float = rows[i][0]
        var top: float = rows[i][1]
        var tone: float = rows[i][2]
        b.box(Vector3(x, (top + 0.16) * 0.5, -14.20), Vector3(0.90, top - 0.16, 1.30), "wall_hi", 0.10, 0.0, "hull_lo", tone)
        b.decal(Vector3(x, (top + 2.5) * 0.5, -13.54), Vector2(0.66, top - 3.0), "dark", 1.0)
        var y: float = top - 0.42
        var n: int = 0
        while y > 3.0:
            b.box(Vector3(x, y, -13.50), Vector3(0.62, 0.20, 0.10), "hull_lo", 0.0, 0.0, "", tone)
            b.decal(Vector3(x - 0.18 + 0.12 * float((n * 5 + i * 3) % 4), y, -13.44), Vector2(0.09, 0.10), "arc_lamp", 0.85)
            y -= 0.34
            n += 1
        b.box(Vector3(x, top + 0.02, -13.90), Vector3(0.50, 0.12, 0.50), "joint", 0.0, 0.0, "", 0.9)


static func _archive(b: Sculpt) -> void:
    b.world = Transform3D(Basis.IDENTITY, Vector3(-4.95, 2.48, -12.10))
    b.box(Vector3(0, 0.36, -0.05), Vector3(2.70, 0.96, 0.92), "hull_lo", 0.0, 0.14, "", 1.05)
    for x in [-0.72, 0.72]:
        b.panel(Vector3(x, 0.36, 0.41), Vector2(1.04, 0.62), 0.09, 0.05, "hull", "hull_lo", 0.08)
    b.cluster()
    # Desk: one sloped slab for both screens.
    b.push(Vector3.ZERO, Vector3(0, PI * 0.5, 0))
    b.prism([Vector2(-0.80, 0.86), Vector2(-0.72, 0.78), Vector2(0.30, 0.94), Vector2(0.30, 1.20), Vector2(0.10, 1.20), Vector2(-0.80, 0.96)], -1.48, 1.48, "hull_hi", "hull", 1.0)
    b.pop()
    for x in [-0.72, 0.72]:
        b.quad(Vector3(x - 0.50, 0.975, 0.76), Vector3(x + 0.50, 0.975, 0.76), Vector3(x + 0.50, 1.155, 0.20), Vector3(x - 0.50, 1.155, 0.20), Vector3(0, 1, 0.3), "trim", 1.0)
        for i in range(4):
            b.quad(Vector3(x - 0.42 + 0.22 * float(i), 1.005, 0.68), Vector3(x - 0.26 + 0.22 * float(i), 1.005, 0.68), Vector3(x - 0.26 + 0.22 * float(i), 1.045, 0.56), Vector3(x - 0.42 + 0.22 * float(i), 1.045, 0.56), Vector3(0, 1, 0.3), "arc_lamp" if (i + int(x > 0.0)) % 3 == 0 else "hull_hi", 0.9)
    b.cluster()
    # Twin screens in one yoke.
    b.push(Vector3(0, 1.602, 0.0855), Vector3(-0.140, 0, 0))
    b.box(Vector3(0, 0, -0.14), Vector3(2.62, 0.98, 0.24), "hull", 0.0, 0.0, "hull_hi")
    for x in [-0.67, 0.67]:
        b.panel(Vector3(x, 0, -0.02), Vector2(1.10, 0.90), 0.07, 0.05, "hull_hi", "void", 0.05)
    b.pop()
    var white := Color(0.96, 1.0, 0.98)
    b.image(Vector3(-1.14, 1.236, 0.137), Vector3(-0.20, 1.236, 0.137), Vector3(-0.20, 1.969, 0.034), Vector3(-1.14, 1.969, 0.034), Rect2(3, 771, 250, 250), white)
    b.image(Vector3(0.20, 1.236, 0.137), Vector3(1.14, 1.236, 0.137), Vector3(1.14, 1.969, 0.034), Vector3(0.20, 1.969, 0.034), Rect2(259, 771, 250, 250), white)
    b.cluster()
    # Name board with its own light line below.
    b.box(Vector3(0, 2.46, -0.15), Vector3(3.10, 0.70, 0.26), "hull", 0.0, 0.0, "hull_hi")
    b.box(Vector3(0, 2.12, -0.06), Vector3(2.60, 0.05, 0.10), "arc_lamp", 0.0, 0.0, "", 0.95, 0.0, true)
    b.image(Vector3(-1.455, 2.191, -0.013), Vector3(1.455, 2.191, -0.013), Vector3(1.455, 2.729, -0.013), Vector3(-1.455, 2.729, -0.013), Rect2(1027, 3, 505, 89), white)
    b.cluster()


# ---- deployment gate ----------------------------------------------------------
static func _portal(b: Sculpt) -> void:
    b.push(GATE, Vector3(0, GATE_YAW, 0))
    # Two cheeks. The leaves slide behind them, out to 2.81.
    for s in [-1.0, 1.0]:
        var foot: Array = [Vector3(s * 1.72, -0.64, 0.75), Vector3(s * 2.10, -0.64, 1.30), Vector3(s * 3.12, -0.64, 1.30), Vector3(s * 3.12, -0.64, -0.75), Vector3(s * 1.72, -0.64, -0.75)]
        var head: Array = []
        for p in foot:
            head.append(p + Vector3(0, 7.70, 0))
        b.loft([foot, head], "hull", 1.28, false, true)
        b.box(Vector3(s * 2.62, -0.20, 0.45), Vector3(1.24, 0.90, 2.0), "hull_lo", 0.10, 0.14, "hull")
        b.push(Vector3(s * 2.62, 3.10, 1.30))
        b.panel(Vector3(0, 0, 0), Vector2(0.86, 3.9), 0.12, 0.10, "hull_hi", "hull_lo", 0.14)
        b.box(Vector3(0, 0.0, 0.06), Vector3(0.40, 0.30, 0.14), "joint", 0.0)
        for y in [-1.25, 1.25]:
            b.box(Vector3(0, y, 0.05), Vector3(0.44, 0.80, 0.10), "hull", 0.0)
        b.pop()
        b.cluster()
    # Guide lamps on both splays. The left one is dimmer: it stands beside
    # SERA's arm in the equipment view.
    for s in [-1.0, 1.0]:
        b.quad(Vector3(s * 1.80, 0.55, 0.88), Vector3(s * 2.02, 0.55, 1.19), Vector3(s * 2.02, 5.30, 1.19), Vector3(s * 1.80, 5.30, 0.88), Vector3(-s * 0.8, 0, 0.6), "gate_lamp", 1.0 if s > 0.0 else 0.78)
    # Lintel with cut corners: the five-sided opening of the garage arch.
    b.box(Vector3(0, 6.62, 0.27), Vector3(4.24, 1.40, 2.06), "hull", 0.0, 0.0, "hull_hi", 1.24, 0.0, true)
    for s in [-1.0, 1.0]:
        b.push(Vector3(s * 1.72, 5.95, 0), Vector3(0, 0, 0), Vector3(s, 1, 1))
        b.prism([Vector2(0.0, 0.0), Vector2(0.0, -0.80), Vector2(-0.72, 0.0)], -0.75, 1.0, "hull_lo", "hull", 1.0)
        b.pop()
        b.box(Vector3(s * 2.80, 6.90, 0.35), Vector3(0.90, 0.70, 2.10), "joint", 0.0, 0.0, "", 0.95)
    b.box(Vector3(0, 7.38, 0.35), Vector3(5.0, 0.16, 2.0), "hull_lo", 0.0, 0.0, "hull")
    b.push(Vector3(0, 7.17, 1.32))
    b.hazard(Vector3.ZERO, Vector2(4.5, 0.20), 9, "caution", "dark")
    b.pop()
    b.cluster()
    b.box(Vector3(0, 6.69, 1.60), Vector3(3.26, 0.74, 0.62), "hull_lo", 0.0, 0.0, "hull", 1.0, 0.0, true)
    b.box(Vector3(0, 6.28, 1.72), Vector3(2.10, 0.06, 0.34), "gate_lamp", 0.0, 0.0, "", 1.0, 0.0, true)
    b.image(Vector3(-1.453, 6.435, 1.93), Vector3(1.453, 6.435, 1.93), Vector3(1.453, 6.94, 1.93), Vector3(-1.453, 6.94, 1.93), Rect2(1539, 3, 505, 89), Color(1, 0.98, 0.94))
    b.cluster()
    # Sill, with low guides that hold the lit lane.
    b.box(Vector3(0, -0.20, 0.25), Vector3(3.44, 0.88, 3.06), "hull_lo", 0.0, 0.0, "plate_b")
    b.box(Vector3(0, 0.20, 1.74), Vector3(3.10, 0.10, 0.10), "joint", 0.0, 0.0, "", 1.1)
    for s in [-1.0, 1.0]:
        b.box(Vector3(s * 1.28, 0.30, 0.30), Vector3(0.16, 0.12, 2.70), "hull", 0.0, 0.0, "", 1.0)
        b.quad(Vector3(s * 1.70, -0.6, -1.35), Vector3(s * 3.12, -0.6, -1.35), Vector3(s * 3.12, 7.0, -1.35), Vector3(s * 1.70, 7.0, -1.35), Vector3.BACK, "dark", 0.8)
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
        b.quad(Vector3(p.x, p.y, -1.35), Vector3(q.x, q.y, -1.35), Vector3(q.x, q.y, -11.0), Vector3(p.x, p.y, -11.0), Vector3(-middle.x, -middle.y, 0), "wall", [0.95, 0.80, 0.66, 0.80, 0.95][i])
    # Catapult: flat at the leaves, a climb, then level into the light.
    var slope: Array = [Vector2(-1.20, 0.22), Vector2(-1.52, 0.22), Vector2(-2.92, deck), Vector2(-11.0, deck)]
    for i in range(3):
        var p: Vector2 = slope[i]
        var q: Vector2 = slope[i + 1]
        var up := Vector3(0, p.x - q.x, q.y - p.y)
        b.quad(Vector3(-1.74, p.y, p.x), Vector3(1.74, p.y, p.x), Vector3(1.74, q.y, q.x), Vector3(-1.74, q.y, q.x), up, "plate_b", [1.0, 1.18, 1.0][i])
        for s in [-1.0, 1.0]:
            var lift := up.normalized()
            b.quad(Vector3(s * 0.98, p.y, p.x) + lift * 0.012, Vector3(s * 1.08, p.y, p.x) + lift * 0.012, Vector3(s * 1.08, q.y, q.x) + lift * 0.012, Vector3(s * 0.98, q.y, q.x) + lift * 0.012, up, "gate_lamp", 0.95)
            # Raised rail with a light top.
            b.quad(Vector3(s * 0.53, p.y, p.x) + lift * 0.09, Vector3(s * 0.69, p.y, p.x) + lift * 0.09, Vector3(s * 0.69, q.y, q.x) + lift * 0.09, Vector3(s * 0.53, q.y, q.x) + lift * 0.09, up, "hull_hi", 1.05)
            for x in [0.53, 0.69]:
                b.quad(Vector3(s * x, p.y, p.x), Vector3(s * x, p.y, p.x) + lift * 0.09, Vector3(s * x, q.y, q.x) + lift * 0.09, Vector3(s * x, q.y, q.x), Vector3(s * (x - 0.61), 0, 0), "hull_lo", 0.9)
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
        b.quad(Vector3(row[0], deck, -10.90), Vector3(row[1], deck, -10.90), Vector3(row[1], deck + float(row[2]) * 0.82, -10.90), Vector3(row[0], deck + float(row[2]), -10.90), Vector3.BACK, "wall_hi", 0.9)
    # Frames, tighter spacing near the visitor. Each carries lamps on its cut
    # corners and a dark inner edge, since one mesh gets no contour of its own.
    var depths: Array = [-1.62, -2.78, -4.30, -6.00, -8.00]
    for i in range(depths.size()):
        var z: float = depths[i]
        var narrow: float = 1.30 if i == 1 else 1.46
        var high: float = 5.55 if i == 1 else 5.80
        var low: float = 0.30 if i == 0 else deck - 0.05
        var inner: Array = section.call(narrow, low, high, 0.90)
        b.frame(inner, section.call(1.76, low, 6.14, 0.95), z - 0.17, z + 0.17, "hull", "hull_lo", [1.0, 1.08, 0.9, 1.08, 1.0])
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


static func _ramp(b: Sculpt) -> void:
    b.push(GATE, Vector3(0, GATE_YAW, 0))
    var top: float = 0.24
    var foot: float = -0.625
    var run := func(z: float) -> float: return lerpf(top, foot, (z - 1.78) / (7.02 - 1.78))
    b.quad(Vector3(-1.30, top, 1.78), Vector3(1.30, top, 1.78), Vector3(1.30, foot, 7.02), Vector3(-1.30, foot, 7.02), Vector3(0, 1, 0.15), "plate_b", 1.10)
    b.quad(Vector3(-0.82, top + 0.006, 1.80), Vector3(0.82, top + 0.006, 1.80), Vector3(0.82, foot + 0.006, 7.0), Vector3(-0.82, foot + 0.006, 7.0), Vector3(0, 1, 0.15), "plate", 1.0)
    for s in [-1.0, 1.0]:
        b.quad(Vector3(s * 0.82, top + 0.010, 1.80), Vector3(s * 0.88, top + 0.010, 1.80), Vector3(s * 0.88, foot + 0.010, 7.0), Vector3(s * 0.82, foot + 0.010, 7.0), Vector3(0, 1, 0.15), "joint", 0.9)
        b.quad(Vector3(s * 1.30, top + 0.09, 1.78), Vector3(s * 1.52, top + 0.09, 1.78), Vector3(s * 1.52, foot + 0.09, 7.02), Vector3(s * 1.30, foot + 0.09, 7.02), Vector3(0, 1, 0.15), "hull", 1.05)
        b.quad(Vector3(s * 1.52, top + 0.09, 1.78), Vector3(s * 1.52, -0.64, 1.78), Vector3(s * 1.52, -0.64, 7.02), Vector3(s * 1.52, foot + 0.09, 7.02), Vector3(s, 0, 0), "hull_lo", 1.0)
        b.quad(Vector3(s * 1.30, top + 0.09, 1.78), Vector3(s * 1.30, foot + 0.09, 7.02), Vector3(s * 1.30, foot, 7.02), Vector3(s * 1.30, top, 1.78), Vector3(-s, 0, 0), "hull_lo", 0.8)
        b.quad(Vector3(s * 1.36, top + 0.10, 2.0), Vector3(s * 1.44, top + 0.10, 2.0), Vector3(s * 1.44, foot + 0.12, 6.8), Vector3(s * 1.36, foot + 0.12, 6.8), Vector3(0, 1, 0.15), "gate_lamp", 0.85)
    # Three broad arrows uphill, brass paint.
    for i in range(3):
        var z: float = 2.9 + 1.35 * float(i)
        for s in [-1.0, 1.0]:
            b.face([Vector3(0, run.call(z - 0.36) + 0.012, z - 0.36), Vector3(s * 0.62, run.call(z + 0.16) + 0.012, z + 0.16), Vector3(s * 0.62, run.call(z + 0.42) + 0.012, z + 0.42), Vector3(0, run.call(z - 0.10) + 0.012, z - 0.10)], Vector3(0, 1, 0.15), "joint", 1.15)
    b.pop()


static func _kiosk(b: Sculpt) -> void:
    b.world = Transform3D(Basis.from_euler(Vector3(0, GATE_YAW, 0)), GATE)
    var z_at := func(y: float) -> float: return 6.62 - (y - 0.84) * 0.445
    b.box(Vector3(2.82, -0.55, 5.35), Vector3(1.24, 0.18, 1.30), "hull_lo", 0.04, 0.14, "hull")
    b.loft([[Vector3(2.46, -0.48, 5.62), Vector3(3.18, -0.48, 5.62), Vector3(3.18, -0.48, 5.00), Vector3(2.46, -0.48, 5.00)],
        [Vector3(2.54, 0.52, 5.86), Vector3(3.10, 0.52, 5.86), Vector3(3.10, 0.52, 5.30), Vector3(2.54, 0.52, 5.30)]], "hull", 1.0, false, true)
    b.cluster()
    # Slanted head with the brightest screen at this end of the hall.
    var back: Array = [Vector3(2.12, 0.50, z_at.call(0.50) - 0.40), Vector3(3.52, 0.50, z_at.call(0.50) - 0.40), Vector3(3.52, 1.78, z_at.call(1.78) - 0.40), Vector3(2.12, 1.78, z_at.call(1.78) - 0.40)]
    var front: Array = [Vector3(2.12, 0.56, z_at.call(0.56) - 0.02), Vector3(3.52, 0.56, z_at.call(0.56) - 0.02), Vector3(3.52, 1.78, z_at.call(1.78) - 0.02), Vector3(2.12, 1.78, z_at.call(1.78) - 0.02)]
    b.loft([back, front], "hull_hi", 1.05, true, true, "hull_hi", 1.0)
    var screen: Array = []
    for p in [Vector2(2.24, 0.84), Vector2(3.40, 0.84), Vector2(3.40, 1.68), Vector2(2.24, 1.68)]:
        screen.append(Vector3(p.x, p.y, z_at.call(p.y) + 0.01))
    b.face(screen, Vector3(0, 0.4, 1), "gate_lamp", 0.30)
    for row: Array in [[2.32, 2.74, 1.18, 1.46, 0.60], [2.86, 3.32, 1.02, 1.08, 0.95], [2.86, 3.20, 1.16, 1.22, 0.75], [2.86, 3.28, 1.30, 1.36, 0.55], [2.32, 2.74, 0.94, 1.08, 0.80]]:
        var bar: Array = []
        for p in [Vector2(row[0], row[2]), Vector2(row[1], row[2]), Vector2(row[1], row[3]), Vector2(row[0], row[3])]:
            bar.append(Vector3(p.x, p.y, z_at.call(p.y) + 0.02))
        b.face(bar, Vector3(0, 0.4, 1), "gate_lamp", row[4])
    b.box(Vector3(2.82, 0.66, z_at.call(0.66) + 0.02), Vector3(1.10, 0.10, 0.10), "joint", 0.0)
    for x in [2.06, 3.58]:
        b.box(Vector3(x, 1.18, 5.86), Vector3(0.12, 0.96, 0.44), "joint", 0.0, 0.0, "", 0.9)
    b.cluster()


# ---- near terminals -------------------------------------------------------------
# Poses of the canonical placement; used for the baked light only.
static func _system_pose() -> Transform3D:
    return Transform3D(Basis.from_euler(Vector3(0, 0.576, 0)), Vector3(-1.7, 0.1, 4.4))


static func _training_pose() -> Transform3D:
    return Transform3D(Basis.from_euler(Vector3(0, -0.768, 0)), Vector3(1.55, 0.2, 4.9))


# Side section extruded across the console. Points are (depth, height), front
# is the larger depth.
static func _side(b: Sculpt, points: Array, x0: float, x1: float, tint: String, cap: String, bevel: float, tone: float = 1.0) -> void:
    b.push(Vector3.ZERO, Vector3(0, PI * 0.5, 0))
    var section: Array = []
    for p: Vector2 in points:
        section.append(Vector2(-p.x, p.y))
    # Bevel both flanks: two halves, mirrored about the middle.
    var mid: float = (x0 + x1) * 0.5
    b.prism(section, mid, x1, tint, cap, tone, bevel, false)
    b.pop()
    b.push(Vector3(mid * 2.0, 0, 0), Vector3(0, PI * 0.5, 0), Vector3(1, 1, -1))
    b.prism(section, mid, x1, tint, cap, tone, bevel, false)
    b.pop()


static func _fan_mouth(b: Sculpt, at: Vector3, radius: float, stretch: float) -> void:
    b.push(at, Vector3.ZERO, Vector3(stretch, 1, 1))
    b.push(Vector3.ZERO, Vector3(PI * 0.5, 0, 0))
    b.lathe(Vector3.ZERO, [[radius + 0.075, 0.0], [radius + 0.075, 0.08, "hull"], [radius + 0.055, 0.10, "hull_hi", 1.1], [radius + 0.02, 0.10, "hull_hi"], [radius, 0.01, "void"]], 12, "hull", true)
    b.pop()
    b.pop()


# SYSTEM is a low operator's desk: wide arms round the keyboard, the screen
# set back between dropped shoulders, a cooling stack on its right.
static func _system(b: Sculpt) -> void:
    b.world = _system_pose()
    b.box(Vector3(0.16, 0.22, 0.12), Vector3(2.02, 0.14, 1.42), "hull_lo", 0.03, 0.12, "hull_lo", 0.9)
    b.box(Vector3(-0.105, 0.238, 0.99), Vector3(1.14, 0.156, 0.36), "hull_lo", 0.0, 0.05, "trim")
    b.image(Vector3(-0.597, 0.322, 1.102), Vector3(0.388, 0.322, 1.102), Vector3(0.388, 0.322, 0.872), Vector3(-0.597, 0.322, 0.872), Rect2(1027, 99, 249, 57))
    b.cluster()
    # Plug of the deck lead.
    b.box(Vector3(-1.02, 0.29, -0.21), Vector3(0.50, 0.24, 0.34), "hull", 0.03, 0.04)
    # Pedestal with a toe recess. The loader squeezes this casting to 70 % in
    # X but not the fan, so its mouth is drawn wider here.
    _side(b, [Vector2(0.60, 0.28), Vector2(0.76, 0.42), Vector2(0.76, 0.74), Vector2(-0.44, 0.92), Vector2(-0.56, 0.28)], -0.78, 0.76, "hull_lo", "hull_lo", 0.04, 1.0)
    _fan_mouth(b, Vector3(-0.426, 0.548, 0.765), 0.150, 1.0 / 0.7)
    b.louver(Vector3(0.30, 0.55, 0.765), Vector2(0.62, 0.30), 4, 0.06, "hull", "void")
    b.cluster()
    # Pan under the keys, arms on both sides.
    _side(b, [Vector2(0.98, 0.69), Vector2(0.98, 0.76), Vector2(0.10, 1.17), Vector2(-0.06, 1.30), Vector2(-0.20, 1.30), Vector2(-0.20, 0.86), Vector2(0.84, 0.66)], -0.93, 0.93, "hull", "hull_lo", 0.0)
    b.box(Vector3(0.0, 0.725, 0.990), Vector3(1.70, 0.045, 0.03), "sys_lamp", 0.0, 0.0, "", 1.0)
    b.cluster()
    for s in [-1.0, 1.0]:
        var x0: float = 0.92 if s > 0.0 else -1.12
        _side(b, [Vector2(1.06, 0.62), Vector2(1.12, 0.70), Vector2(1.10, 0.82), Vector2(1.00, 0.90), Vector2(0.14, 1.33), Vector2(-0.14, 1.37), Vector2(-0.24, 0.84), Vector2(0.80, 0.56)], x0, x0 + 0.20, "hull_hi", "hull", 0.035, 0.86)
        b.box(Vector3(s * 1.02, 0.76, 1.115), Vector3(0.12, 0.09, 0.04), "joint", 0.0, 0.0, "", 1.1)
    b.cluster()
    # Screen casing: cut crown, dropped shoulders, round hinges in brass.
    b.push(Vector3(0, 1.7485, 0.181), Vector3(-0.2095, 0, 0))
    b.prism([Vector2(-0.92, -0.50), Vector2(0.92, -0.50), Vector2(1.03, -0.36), Vector2(1.03, -0.02), Vector2(0.94, 0.30), Vector2(0.70, 0.53), Vector2(-0.70, 0.53), Vector2(-0.94, 0.30), Vector2(-1.03, -0.02), Vector2(-1.03, -0.36)],
        -0.30, -0.035, "hull", "hull_hi", 1.0, 0.05, true, 1.0)
    b.panel(Vector3(0, 0, -0.03), Vector2(1.72, 0.86), 0.075, 0.045, "hull_lo", "void", 0.05)
    b.prism([Vector2(-0.70, -0.36), Vector2(0.70, -0.36), Vector2(0.58, 0.34), Vector2(-0.58, 0.34)], -0.46, -0.29, "hull_lo", "hull_lo", 0.9)
    b.push(Vector3(0, -0.02, -0.46), Vector3(0, PI, 0))
    b.louver(Vector3.ZERO, Vector2(0.86, 0.42), 4, 0.05, "hull", "void")
    b.pop()
    b.box(Vector3(0, 0.548, -0.17), Vector3(1.20, 0.05, 0.12), "sys_lamp", 0.0, 0.0, "", 0.92, 0.0, true)
    for s in [-1.0, 1.0]:
        b.box(Vector3(s * 0.915, -0.22, -0.03), Vector3(0.07, 0.24, 0.03), "hull_lo", 0.0)
        b.push(Vector3(s * 1.03, -0.36, -0.17), Vector3(0, 0, -s * PI * 0.5))
        b.lathe(Vector3.ZERO, [[0.17, 0.0], [0.17, 0.08, "joint"], [0.13, 0.12, "joint", 1.15], [0.07, 0.12, "hull_lo"], [0.06, 0.16, "hull_lo"]], 10, "joint", true)
        b.pop()
    b.pop()
    b.box(Vector3(0, 1.22, -0.16), Vector3(1.40, 0.34, 0.34), "hull_lo", 0.0)
    b.cluster()
    # Cooling stack with the LINK read-out.
    b.box(Vector3(1.134, 0.56, 0.16), Vector3(0.40, 0.80, 0.78), "hull_lo", 0.0, 0.0)
    b.louver(Vector3(1.150, 0.58, 0.555), Vector2(0.30, 0.44), 4, 0.05, "hull", "void")
    _side(b, [Vector2(0.60, 0.94), Vector2(0.68, 1.34), Vector2(0.60, 1.40), Vector2(0.02, 1.40), Vector2(-0.04, 0.94)], 0.88, 1.39, "hull", "hull", 0.03)
    b.quad(Vector3(0.916, 0.972, 0.632), Vector3(1.352, 0.972, 0.632), Vector3(1.352, 1.316, 0.697), Vector3(0.916, 1.316, 0.697), Vector3.BACK, "void", 1.0)
    for x in [1.02, 1.25]:
        b.lathe(Vector3(x, 1.39, 0.24), [[0.10, 0.0], [0.10, 0.07, "joint"], [0.07, 0.09, "void"]], 8, "joint", true)
    b.cluster()


# TRAINING is an upright simulator: narrow, tall, hooded like a cockpit, one
# shoulder raised by the target mast.
static func _training(b: Sculpt) -> void:
    b.world = _training_pose()
    b.box(Vector3(0.06, 0.22, 0.04), Vector3(1.62, 0.14, 1.26), "hull_lo", 0.03, 0.12, "hull_lo", 0.9)
    b.box(Vector3(0.071, 0.238, 0.825), Vector3(1.14, 0.156, 0.36), "hull_lo", 0.0, 0.05, "trim")
    b.image(Vector3(-0.422, 0.322, 0.938), Vector3(0.564, 0.322, 0.938), Vector3(0.564, 0.322, 0.709), Vector3(-0.422, 0.322, 0.709), Rect2(1283, 99, 249, 57))
    b.cluster()
    _side(b, [Vector2(0.46, 0.28), Vector2(0.61, 0.42), Vector2(0.61, 0.94), Vector2(-0.44, 1.02), Vector2(-0.54, 0.28)], -0.60, 0.46, "hull_lo", "hull_lo", 0.04)
    _fan_mouth(b, Vector3(0.25, 0.63, 0.612), 0.165, 1.0)
    b.louver(Vector3(-0.30, 0.63, 0.612), Vector2(0.38, 0.40), 4, 0.06, "hull", "void")
    b.cluster()
    # Pan under the stick, arms on both sides.
    _side(b, [Vector2(0.82, 0.885), Vector2(0.82, 0.955), Vector2(0.08, 1.33), Vector2(-0.06, 1.44), Vector2(-0.22, 1.44), Vector2(-0.22, 0.98), Vector2(0.66, 0.84)], -0.66, 0.46, "hull", "hull_lo", 0.0)
    b.box(Vector3(-0.10, 0.920, 0.830), Vector3(1.02, 0.045, 0.03), "trn_lamp", 0.0, 0.0, "", 1.0)
    b.cluster()
    for x0 in [-0.80, 0.45]:
        _side(b, [Vector2(0.90, 0.80), Vector2(0.96, 0.88), Vector2(0.94, 1.02), Vector2(0.84, 1.10), Vector2(0.08, 1.50), Vector2(-0.14, 1.54), Vector2(-0.26, 0.98), Vector2(0.64, 0.74)], x0, x0 + 0.15, "hull_hi", "hull", 0.03, 0.86)
        b.box(Vector3(x0 + 0.075, 0.94, 0.955), Vector3(0.09, 0.09, 0.04), "joint", 0.0, 0.0, "", 1.1)
    b.cluster()
    # Tall casing round the target display, side blinders, carrying bar.
    b.push(Vector3(-0.15, 2.1145, 0.1805), Vector3(-0.297, 0, 0))
    b.prism([Vector2(-0.56, -0.60), Vector2(0.56, -0.60), Vector2(0.64, -0.48), Vector2(0.64, 0.42), Vector2(0.44, 0.64), Vector2(-0.44, 0.64), Vector2(-0.64, 0.42), Vector2(-0.64, -0.48)],
        -0.32, -0.035, "hull", "hull_hi", 1.0, 0.05, true, 1.0)
    b.panel(Vector3(0, 0, -0.03), Vector2(1.03, 1.07), 0.07, 0.045, "hull_lo", "void", 0.06)
    for s in [-1.0, 1.0]:
        b.push(Vector3(s * 0.665, -0.02, 0), Vector3(0, PI * 0.5, 0))
        b.prism([Vector2(0.24, -0.40), Vector2(-0.02, -0.40), Vector2(-0.13, -0.28), Vector2(-0.13, 0.26), Vector2(-0.02, 0.40), Vector2(0.24, 0.40)], -0.035, 0.035, "hull_lo", "hull_lo", 1.05)
        b.pop()
        # The right hinge is shallow: the TRACK read-out begins beside it.
        var deep: float = 1.0 if s < 0.0 else 0.35
        b.push(Vector3(s * (0.69 if s < 0.0 else 0.645), -0.46, -0.21), Vector3(0, 0, -s * PI * 0.5))
        b.lathe(Vector3.ZERO, [[0.16, -0.05], [0.16, 0.06 * deep, "joint"], [0.12, 0.10 * deep, "joint", 1.15], [0.07, 0.10 * deep, "hull_lo"], [0.06, 0.14 * deep, "hull_lo"]], 10, "joint", true)
        b.pop()
        b.box(Vector3(s * 0.30, 0.68, -0.18), Vector3(0.07, 0.14, 0.09), "hull_lo", 0.0)
    b.box(Vector3(0, 0.755, -0.18), Vector3(0.74, 0.06, 0.10), "joint", 0.0, 0.0, "", 1.1, 0.0, true)
    b.push(Vector3(0, 0.0, -0.32), Vector3(0, PI, 0))
    b.louver(Vector3.ZERO, Vector2(0.66, 0.60), 5, 0.05, "hull_lo", "void")
    b.pop()
    b.pop()
    b.box(Vector3(-0.12, 1.46, -0.26), Vector3(0.72, 1.10, 0.34), "hull_lo", 0.0, 0.06, "hull")
    b.cluster()


static func _mast(b: Sculpt) -> void:
    b.world = _training_pose()
    b.box(Vector3(0.82, 0.24, -0.14), Vector3(0.62, 0.16, 0.72), "hull_lo", 0.03, 0.08, "", 0.9)
    b.box(Vector3(1.14, 0.28, -0.29), Vector3(0.26, 0.22, 0.32), "hull", 0.03, 0.04)
    b.box(Vector3(0.82, 0.74, -0.14), Vector3(0.42, 0.88, 0.46), "hull_lo", 0.0, 0.05, "hull")
    b.louver(Vector3(0.82, 0.74, 0.095), Vector2(0.28, 0.50), 4, 0.05, "hull", "void")
    b.cluster()
    b.push(Vector3(0.81, 1.58, 0))
    b.prism([Vector2(-0.20, -0.40), Vector2(0.20, -0.40), Vector2(0.28, -0.32), Vector2(0.28, 0.32), Vector2(0.20, 0.40), Vector2(-0.20, 0.40), Vector2(-0.28, 0.32), Vector2(-0.28, -0.32)], -0.05, 0.145, "hull", "hull_hi", 1.0, 0.03, true, 1.0)
    b.decal(Vector3(0, 0, 0.147), Vector2(0.45, 0.61), "void", 1.0)
    b.box(Vector3(0, -0.352, 0.147), Vector3(0.34, 0.035, 0.03), "trn_lamp", 0.0, 0.0, "", 1.0)
    b.pop()
    b.cluster()
    # The mast carries the target sensor above the main display.
    b.girder(Vector3(0.80, 1.10, -0.26), Vector3(0.80, 2.76, -0.26), Vector2(0.20, 0.22), Vector2(0.15, 0.16), "hull_lo", Vector3.BACK)
    b.box(Vector3(0.80, 2.10, -0.26), Vector3(0.24, 0.10, 0.26), "joint", 0.0)
    b.box(Vector3(0.80, 2.80, -0.26), Vector3(0.30, 0.08, 0.30), "hull_hi", 0.0)
    b.cluster()


static func _tracker(b: Sculpt) -> void:
    b.world = Transform3D(Basis.from_euler(Vector3(0, -0.768, 0)), Vector3(2.3, 3.0, 5.2))
    b.box(Vector3(0, 0.13, 0.0), Vector3(0.34, 0.26, 0.30), "hull_hi", 0.04, 0.05, "", 1.05, 0.0, true)
    b.push(Vector3(0, 0.13, 0.15), Vector3(PI * 0.5, 0, 0))
    b.lathe(Vector3.ZERO, [[0.115, 0.0], [0.115, 0.06, "joint"], [0.080, 0.06, "joint"], [0.075, 0.03, "trn_lamp"]], 10, "joint", true)
    b.pop()
    b.cluster()
