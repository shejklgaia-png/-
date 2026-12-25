extends RefCounted
## Separation line of the refinery tab: scrap climbs a roller ramp, drops
## between two counter-rotating rows of steel cutters and leaves sorted.
## Machine kinds use model units (the room applies 1.30); deck and yard are
## authored in final metres.
const SHAFT_Y := 3.60


static func build(b: Variant, kind: String) -> bool:
    match kind:
        "rc_deck": _deck(b)
        "rc_housing": _housing(b)
        "rc_hopper": _hopper(b)
        "rc_chute": _chute(b)
        "rc_drive": _drive(b)
        "rc_cyclone": _cyclone(b)
        "rc_rotor0": _rotor(b, 0)
        "rc_rotor1": _rotor(b, 1)
        "rc_ramp": _ramp(b)
        "rc_line_in": _line(b, 4.5, 4.1)
        "rc_line_out": _line(b, 3.8, 5.0)
        "rc_scrap": _scrap(b)
        "rc_sorted": _sorted(b)
        "rc_yard": _yard(b)
        _: return false
    return true


static func _deck(b: Variant) -> void:
    b.deck(Vector2(0, -2.5), Vector2(28.0, 34.0), 5, 6, 0.10, 4)
    for s in [-1.0, 1.0]:
        b.stripe(Vector2(s * 1.95, 10.2), Vector2(s * 1.95, 13.9), 0.18, "mark", 0.012, 0.8)
        b.stripe(Vector2(s * 8.6, -9.0), Vector2(s * 8.6, 9.8), 0.18, "caution", 0.012)
    b.kerb(Vector3(-5.6, 0.014, 9.8), 5.8, 0.44, 10)
    b.kerb(Vector3(5.6, 0.014, 9.8), 5.8, 0.44, 10)


static func _housing(b: Variant) -> void:
    b.box(Vector3(0, 0.40, 0), Vector3(10.4, 0.80, 7.0), "hull_lo", 0.08, 0.7, "hull")
    for s in [-1.0, 1.0]:
        # Thick side casting carries both shafts; profile is depth x height.
        b.push(Vector3(s * 3.85, 0, 0), Vector3(0, PI * 0.5, 0))
        b.prism([Vector2(-3.0, 0.8), Vector2(3.1, 0.8), Vector2(3.1, 3.4), Vector2(2.3, 5.0), Vector2(-2.2, 5.0), Vector2(-3.0, 4.2)],
            -0.68, 0.68, "hull", "hull", 1.0, 0.0)
        b.pop()
        b.push(Vector3(s * 4.535, 0, 0), Vector3(0, s * PI * 0.5, 0))
        var d: float = -s
        for z in [-1.15, 1.15]:
            b.push(Vector3(d * z, SHAFT_Y, 0), Vector3(PI * 0.5, 0, 0))
            b.lathe(Vector3.ZERO, [[1.00, 0.0], [1.00, 0.16, "joint"], [0.72, 0.22, "joint"], [0.66, 0.16, "dark"], [0.34, 0.16, "dark"], [0.34, 0.36, "steel"]], 12, "steel")
            b.pop()
        b.panel(Vector3(0, 1.70, 0), Vector2(4.6, 1.1), 0.16, 0.10, "hull_hi", "dark", 0.2)
        b.louver(Vector3(0, 1.70, 0.05), Vector2(4.1, 0.72), 3, 0.12, "hull_lo")
        b.pop()
        # Nose of the casting, seen from the front.
        b.push(Vector3(s * 3.85, 2.1, 3.105))
        b.panel(Vector3.ZERO, Vector2(1.06, 2.1), 0.12, 0.08, "hull_hi", "hull_lo", 0.16)
        b.decal(Vector3(0, 0.55, 0.03), Vector2(0.50, 0.28), "amber_lamp")
        b.pop()
    # Closed rear wall and the dark cutting chamber.
    b.box(Vector3(0, 2.75, -2.75), Vector3(6.4, 3.9, 0.40), "hull_lo")
    b.quad(Vector3(-3.17, 0.84, 2.0), Vector3(3.17, 0.84, 2.0), Vector3(3.17, 0.84, -2.55), Vector3(-3.17, 0.84, -2.55), Vector3.UP, "void")
    b.decal(Vector3(0, 2.7, -2.54), Vector2(6.3, 3.7), "void", 1.4)


static func _hopper(b: Variant) -> void:
    # Rear-fed funnel. Its cheeks stop behind the front rotor, so the open
    # side always shows both rows of teeth.
    for s in [-1.0, 1.0]:
        var t := Vector3(s * 0.26, 0, 0)
        var ring: Array = [Vector3(s * 3.18, 5.0, -2.7), Vector3(s * 3.18, 5.0, 0.55), Vector3(s * 4.10, 7.25, -0.20), Vector3(s * 4.10, 7.25, -3.55)]
        b.face(ring, Vector3(-s, 0.4, 0), "hull_hi")
        b.face([ring[0] + t, ring[1] + t, ring[2] + t, ring[3] + t], Vector3(s, -0.3, 0), "hull_lo")
        b.quad(ring[1], ring[1] + t, ring[2] + t, ring[2], Vector3(0, 0.2, 1), "hull")
        b.quad(ring[3], ring[3] + t, ring[0] + t, ring[0], Vector3(0, 0, -1), "hull")
        b.box(Vector3(s * 4.23, 7.30, -1.90), Vector3(0.50, 0.30, 3.60), "caution", 0.05)
    # Gravity slope: same plane as the moving scrap already follows.
    b.quad(Vector3(-3.15, 6.22, -3.10), Vector3(3.15, 6.22, -3.10), Vector3(3.15, 5.10, -1.46), Vector3(-3.15, 5.10, -1.46), Vector3(0, 1, 0.7), "steel")
    b.quad(Vector3(-3.15, 6.00, -3.18), Vector3(3.15, 6.00, -3.18), Vector3(3.15, 4.85, -1.50), Vector3(-3.15, 4.85, -1.50), Vector3(0, -1, -0.7), "hull_lo")
    b.quad(Vector3(-3.15, 5.10, -1.46), Vector3(3.15, 5.10, -1.46), Vector3(3.15, 4.85, -1.50), Vector3(-3.15, 4.85, -1.50), Vector3.BACK, "caution")
    for x in [-1.05, 1.05]:
        b.quad(Vector3(x - 0.07, 6.23, -3.08), Vector3(x + 0.07, 6.23, -3.08), Vector3(x + 0.07, 5.12, -1.46), Vector3(x - 0.07, 5.12, -1.46), Vector3(0, 1, 0.7), "hull_lo")


static func _chute(b: Variant) -> void:
    # Discharge apron under the front rotor, down to the sorting line.
    var a := Vector3(0, 2.24, 1.10)
    var c := Vector3(0, 1.33, 4.45)
    b.quad(a + Vector3(-2.75, 0, 0), a + Vector3(2.75, 0, 0), c + Vector3(2.0, 0, 0), c + Vector3(-2.0, 0, 0), Vector3(0, 1, 0.3), "steel")
    for u in [-0.34, 0.34]:
        b.quad(a + Vector3(2.75 * u - 0.06, 0.01, 0), a + Vector3(2.75 * u + 0.06, 0.01, 0), c + Vector3(2.0 * u + 0.05, 0.01, 0), c + Vector3(2.0 * u - 0.05, 0.01, 0), Vector3(0, 1, 0.3), "hull_lo")
    # Two arrows on the apron: sorted metal leaves towards the player.
    for i in range(2):
        for s in [-1.0, 1.0]:
            var tip: Vector3 = a.lerp(c, 0.52 + 0.30 * float(i)) + Vector3(0, 0.02, 0)
            var wing: Vector3 = a.lerp(c, 0.30 + 0.30 * float(i)) + Vector3(s * 0.62, 0.02, 0)
            var back: Vector3 = (a - c) * 0.10
            b.quad(tip, tip + back, wing + back, wing, Vector3(0, 1, 0.3), "crane")
    for s in [-1.0, 1.0]:
        var p := a + Vector3(s * 2.75, 0.42, 0)
        var q := c + Vector3(s * 2.0, 0.42, 0)
        var w := Vector3(s * 0.28, 0, 0)
        var h := Vector3(0, -0.92, 0)
        b.quad(p, q, q + w, p + w, Vector3.UP, "joint")
        b.quad(p, q, q + h, p + h, Vector3(-s, 0, 0), "hull_lo")
        b.quad(p + w, q + w, q + w + h, p + w + h, Vector3(s, 0, 0), "hull")
        b.quad(q, q + w, q + w + h, q + h, Vector3.BACK, "hull")
        b.box(Vector3(s * 2.15, 0.45, 3.95), Vector3(0.40, 0.90, 0.50), "hull_lo")
    b.quad(c + Vector3(-2, 0, 0), c + Vector3(2, 0, 0), c + Vector3(2, -0.24, 0.02), c + Vector3(-2, -0.24, 0.02), Vector3.BACK, "caution")


static func _drive(b: Variant) -> void:
    # Finned motor and gear case on the camera side: what turns the shafts.
    b.box(Vector3(5.75, 0.55, -0.85), Vector3(1.9, 1.10, 4.0), "hull_lo", 0.07, 0.2, "hull")
    b.push(Vector3(5.80, 1.98, -2.6), Vector3(PI * 0.5, 0, 0))
    var fins: Array = [[0.62, 0.0], [0.90, 0.06, "blue"]]
    for i in range(4):
        var y: float = 0.10 + float(i) * 0.50
        fins.append_array([[0.90, y + 0.26, "blue"], [0.72, y + 0.28, "blue", 0.7], [0.72, y + 0.46, "trim"], [0.90, y + 0.48, "blue", 1.2]])
    fins.append_array([[0.90, 2.34, "blue"], [0.98, 2.36, "steel"], [0.98, 2.60, "steel"], [0.40, 2.76, "steel"], [0.34, 3.10, "joint"]])
    b.lathe(Vector3.ZERO, fins, 12, "joint")
    b.pop()
    b.box(Vector3(5.62, 2.35, 0.90), Vector3(1.30, 2.60, 1.10), "hull", 0.14, 0.2, "hull_hi")
    b.push(Vector3(6.275, 2.5, 0.90), Vector3(0, PI * 0.5, 0))
    b.decal(Vector3.ZERO, Vector2(0.62, 1.30), "dark")
    b.pop()
    b.push(Vector3(5.62, 2.7, 1.455))
    b.hazard(Vector3.ZERO, Vector2(0.86, 0.60), 4, "caution", "dark")
    b.pop()


static func _cyclone(b: Variant) -> void:
    # Dust collector, tall accent behind the left casting.
    var at := Vector3(-6.0, 0, -2.2)
    for x in [-0.72, 0.72]:
        for z in [-0.72, 0.72]:
            b.box(at + Vector3(x, 1.5, z), Vector3(0.24, 3.0, 0.24), "hull_lo")
    b.box(at + Vector3(0, 0.15, 0), Vector3(2.2, 0.30, 2.2), "hull_lo")
    b.lathe(at, [[0.26, 0.9], [0.30, 1.3, "joint"], [1.05, 3.3, "hull"], [1.12, 3.36, "steel"], [1.12, 3.62, "steel"], [1.05, 3.68, "hull"], [1.05, 6.4, "hull_hi"],
        [1.12, 6.46, "steel"], [1.12, 6.7, "steel"], [0.46, 7.1, "hull"], [0.46, 8.3, "hull_hi"], [0.60, 8.36, "hull_lo"], [0.60, 8.7, "hull_lo"], [0.40, 8.7, "hull"], [0.38, 8.2, "void"]], 12, "hull", false)
    b.tube([at + Vector3(0.7, 5.6, 0.6), at + Vector3(1.7, 5.6, 0.7), at + Vector3(2.2, 5.0, 0.8)], 0.40, "hull_lo", 8)


static func _rotor(b: Variant, row: int) -> void:
    b.spinning = true
    b.shaft(Vector3(-3.15, 0, 0), Vector3(3.15, 0, 0), 0.40, "hull_lo", 10, false)
    # Six thick wheels per row, the second row standing in the gaps of the
    # first. Fewer and wider teeth stay legible at 100px.
    for i in range(6):
        var x: float = -2.70 + float(i) * 1.04 + float(row) * 0.52
        if x > 2.95:
            continue
        # Hooked teeth; turning direction differs between the two rows.
        var points: Array = []
        var way: float = 1.0 if row == 0 else -1.0
        for tooth in range(6):
            var a: float = TAU * float(tooth) / 6.0 + float(i) * 0.35
            for q in [[0.72, 0.0], [1.06, 0.20], [1.02, 0.46], [0.74, 0.62]]:
                var h: float = way * (a + float(q[1]))
                points.append(Vector2(cos(h), sin(h)) * float(q[0]))
        b.push(Vector3(x, 0, 0), Vector3(0, PI * 0.5, 0))
        b.prism(points, -0.19, 0.19, "hull_hi", "hull_lo", 1.12, 0.0, true, 0.85)
        for s in [-1.0, 1.0]:
            b.push(Vector3(0, 0, s * 0.194), Vector3(0, 0.0 if s > 0.0 else PI, 0))
            b.face(_ngon(0.50, 8), Vector3.BACK, "hull_hi")
            b.pop()
        b.pop()


static func _ngon(r: float, n: int) -> Array:
    var ring: Array = []
    for i in range(n):
        ring.append(Vector3(cos(TAU * float(i) / float(n)) * r, sin(TAU * float(i) / float(n)) * r, 0))
    return ring


static func _ramp(b: Variant) -> void:
    var start := Vector3(0, 0.99, -8.4)
    var finish := Vector3(0, 6.10, -3.1)
    for s in [-1.0, 1.0]:
        var x := Vector3(s * 2.24, 0, 0)
        b.girder(start + x + Vector3(0, -0.05, 0), finish + x + Vector3(0, -0.05, 0), Vector2(0.30, 0.62), Vector2(0.30, 0.62), "joint", Vector3.UP, 0.12, "gold_dim")
        b.girder(Vector3(s * 2.24, 0, -6.3), Vector3(s * 2.24, 2.75, -6.3), Vector2(0.44, 0.50), Vector2(0.38, 0.44), "hull_lo", Vector3.BACK)
        b.girder(Vector3(s * 2.24, 0, -4.3), Vector3(s * 2.24, 4.65, -4.3), Vector2(0.44, 0.50), Vector2(0.38, 0.44), "hull_lo", Vector3.BACK)
    for j in range(15):
        var at: Vector3 = start.lerp(finish, float(j) / 14.0)
        b.shaft(at + Vector3(-2.1, 0, 0), at + Vector3(2.1, 0, 0), 0.11, "steel", 6, false)
    b.quad(start + Vector3(-2.1, -0.16, 0), start + Vector3(2.1, -0.16, 0), finish + Vector3(2.1, -0.16, 0), finish + Vector3(-2.1, -0.16, 0), Vector3(0, 1, -1), "dark")
    b.quad(start + Vector3(-2.1, -0.20, 0), start + Vector3(2.1, -0.20, 0), finish + Vector3(2.1, -0.20, 0), finish + Vector3(-2.1, -0.20, 0), Vector3(0, -1, 1), "hull_lo")


static func _line(b: Variant, width: float, length: float) -> void:
    b.box(Vector3(0, 0.74, 0), Vector3(width - 0.2, 0.28, length), "dark")
    for s in [-1.0, 1.0]:
        b.box(Vector3(s * width * 0.5, 0.98, 0), Vector3(0.26, 0.46, length), "joint", 0.05)
        for z in [-0.36, 0.36]:
            b.box(Vector3(s * width * 0.46, 0.38, z * length), Vector3(0.40, 0.76, 0.62), "hull_lo", 0.0, 0.0, "", 1.0, 0.05)
    var count: int = int(length / 0.42)
    for i in range(count):
        var z: float = (float(i) + 0.5 - float(count) * 0.5) * 0.42
        b.shaft(Vector3(-width * 0.46, 0.98, z), Vector3(width * 0.46, 0.98, z), 0.10, "steel", 6, false)


static func _scrap(b: Variant) -> void:
    b.box(Vector3(0, 0.22, 0), Vector3(1.95, 0.44, 1.45), "crate", 0.07, 0.2, "", 1.0, 0.0, true)
    b.push(Vector3(-0.42, 0.55, 0.10), Vector3(0.32, 0.25, -0.14))
    b.box(Vector3.ZERO, Vector3(1.00, 0.22, 1.30), "rust", 0.0, 0.16, "", 1.0, 0.0, true)
    b.pop()
    b.push(Vector3(0.50, 0.56, -0.20), Vector3(0.2, 0, 0.5))
    b.lathe(Vector3(0, -0.2, 0), [[0.44, 0.0], [0.44, 0.40, "steel"], [0.20, 0.40, "steel"], [0.18, 0.2, "void"]], 9, "steel", true, true)
    b.pop()
    b.shaft(Vector3(-0.2, 0.52, 0.66), Vector3(0.80, 0.66, 0.30), 0.12, "blue", 6)


static func _sorted(b: Variant) -> void:
    # Three clean fractions on one tray, 0.42 high for the crane magnet.
    b.box(Vector3(0, 0.06, -0.10), Vector3(1.80, 0.12, 1.15), "hull_lo", 0.0, 0.0, "", 1.0, 0.0, true)
    for i in range(3):
        b.box(Vector3(-0.58 + 0.58 * float(i), 0.27, -0.10), Vector3(0.50, 0.30, 0.95), ["steel", "rust", "blue"][i], 0.05, 0.08)


# Middle distance: sorted scrap heaps with one grab crane. The gap around
# x=0 is the carrier road.
static func _yard(b: Variant) -> void:
    var heaps: Array = [[-44.0, -3.0, 8.5, "crate"], [-33.0, 1.0, 10.0, "rust"], [-21.5, -2.0, 11.5, "hull"], [-11.5, 1.5, 7.0, "crate"], [15.0, -1.0, 9.5, "rust"], [27.0, 0.0, 8.0, "hull"]]
    for h in range(heaps.size()):
        var q: Array = heaps[h]
        var r: float = q[2]
        var rings: Array = []
        for level in range(4):
            var ring: Array = []
            var k: float = [1.0, 0.74, 0.42, 0.10][level]
            for s in range(9):
                var a: float = TAU * float(s) / 9.0
                var rough: float = 0.86 + 0.14 * sin(float(s) * 2.3 + float(h) * 1.7 + float(level) * 2.9)
                ring.append(Vector3(float(q[0]) + sin(a) * r * k * rough, r * [0.0, 0.34, 0.66, 0.92][level] * (0.94 + 0.06 * sin(float(s) * 3.1)), float(q[1]) + cos(a) * r * k * rough * 0.8))
            rings.append(ring)
        b.loft(rings, q[3], 0.95)
        # A few slabs break the cone outline.
        for i in range(5):
            var a: float = 0.7 + float(i) * 1.23 + float(h)
            b.push(Vector3(float(q[0]) + sin(a) * r * 0.55, r * (0.34 + 0.09 * float(i)), float(q[1]) + absf(cos(a)) * r * 0.42), Vector3(0.5 * sin(a), a, 0.6))
            b.box(Vector3.ZERO, Vector3(3.2, 0.5, 1.8), ["steel", "rust", "blue", "hull_hi", "crate"][i], 0.0, 0.0, "", 1.0, 0.0, true)
            b.pop()
    b.lathe(Vector3(-27.0, 0, -6.0), [[2.6, 0], [1.6, 2.0, "hull_lo"], [1.2, 14.0, "hull_lo"], [1.9, 14.4, "joint"], [1.9, 15.6, "joint"]], 10, "joint")
    b.box(Vector3(-27.0, 17.2, -6.0), Vector3(4.4, 3.2, 3.8), "crane", 0.3)
    b.decal(Vector3(-25.6, 17.5, -4.08), Vector2(1.6, 1.2), "amber_lamp")
    b.girder(Vector3(-26.0, 17.6, -6.0), Vector3(-12.0, 24.0, -5.0), Vector2(1.2, 1.6), Vector2(0.8, 1.0), "crane")
    b.girder(Vector3(-12.0, 24.0, -5.0), Vector3(-9.0, 14.0, -4.0), Vector2(0.8, 1.1), Vector2(0.6, 0.8), "crane", Vector3.RIGHT)
    b.lathe(Vector3(-9.0, 0, -4.0), [[0.4, 14.0], [2.0, 12.6, "hull_lo"], [1.8, 11.0, "hull_lo"], [0.3, 9.8, "hull_lo"]], 8, "hull_lo", false)
