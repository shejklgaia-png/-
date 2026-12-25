extends RefCounted
## Refinery worksite: one round furnace with an arched mouth, warm light on
## the deck, side charging on the left and the casting line on the right.
## All kinds are authored in final metres.


static func build(b: Variant, kind: String) -> bool:
    match kind:
        "sm_deck": _deck(b)
        "sm_furnace": _furnace(b)
        "sm_band": _band(b)
        "sm_mouth": _mouth(b)
        "sm_bottles": _bottles(b)
        "sm_stack0": _stack(b, 1.45, 18.6, "hull_lo")
        "sm_stack1": _stack(b, 1.05, 13.8, "hull")
        "sm_hopper": _hopper(b)
        "sm_ladle": _ladle(b)
        "sm_cradle_support": _cradle_support(b)
        "sm_cradle": _cradle(b)
        "sm_discharge": _discharge(b)
        "sm_hatch": _hatch(b)
        "sm_drawer": _drawer(b)
        "sm_bed": _bed(b)
        "sm_ingot": _ingot(b)
        "sm_chunk0": _chunk(b, 0)
        "sm_chunk1": _chunk(b, 1)
        "sm_chunk2": _chunk(b, 2)
        "sm_slide": _slide(b)
        "sm_yard": _yard(b)
        _: return false
    return true


static func _deck(b: Variant) -> void:
    b.deck(Vector2(-0.5, 5.0), Vector2(36.0, 36.0), 6, 6, 0.10, 2)
    # Heat line around the mouth and the two traffic bays.
    b.kerb(Vector3(0, 0.014, 6.9), 8.6, 0.50, 15)
    for s in [-1.0, 1.0]:
        b.stripe(Vector2(s * 4.3, 2.8), Vector2(s * 4.3, 7.1), 0.22, "caution")
    for x in [-8.58, 9.6]:
        for s in [-1.0, 1.0]:
            b.stripe(Vector2(x + s * 1.95, 12.6), Vector2(x + s * 1.95, 22.2), 0.18, "mark", 0.012, 0.8)
        b.stripe(Vector2(x - 1.95, 12.7), Vector2(x + 1.95, 12.7), 0.30, "caution")


# Furnace node stands at (0, 0, -2.6); vessel axis is z=-3.5.
const AXIS := Vector3(0, 0, -0.9)


static func _furnace(b: Variant) -> void:
    b.lathe(AXIS, [[5.35, 0.0], [5.35, 0.62, "hull_lo"], [5.05, 0.80, "hull_lo"], [4.72, 0.90, "dark"], [4.72, 1.30, "dark"],
        [4.86, 1.36, "hull_lo"], [4.92, 4.4, "hull"], [4.80, 7.3, "hull"], [5.02, 7.42, "joint"], [5.02, 7.92, "joint"],
        [4.72, 8.06, "joint", 0.8], [4.46, 8.12, "dark"], [4.46, 9.06, "dark"], [4.78, 9.12, "hull_lo"], [4.78, 9.50, "hull_hi"],
        [3.70, 10.70, "hull_hi"], [2.05, 11.50, "hull_hi"], [1.95, 11.56, "joint"], [1.95, 12.06, "joint"], [1.30, 12.30, "hull_lo"]], 16, "hull_lo")
    # Shell staves: broad vertical ribs, equal pitch, none behind the mouth.
    for i in [-7, -6, -5, -4, -3, 3, 4, 5, 6, 7, 8]:
        b.push(AXIS, Vector3(0, float(i) * TAU / 16.0, 0))
        b.box(Vector3(0, 4.35, 4.80), Vector3(0.56, 5.8, 0.34), "hull_lo", 0.0)
        b.pop()
    # Round inspection hatches on the shoulders of the mouth.
    for i in [-2.6, 2.6]:
        b.push(AXIS, Vector3(0, i * TAU / 16.0, 0))
        b.push(Vector3(0, 5.6, 4.72), Vector3(PI * 0.5, 0, 0))
        b.lathe(Vector3.ZERO, [[0.62, 0.0], [0.62, 0.20, "joint"], [0.40, 0.20, "joint"], [0.36, 0.10, "melt_lamp"]], 10, "melt_lamp")
        b.pop()
        b.pop()
    # Dome ribs carry the eye from the ring to the cap.
    for i in range(8):
        b.push(AXIS, Vector3(0, TAU * (float(i) + 0.5) / 8.0, 0))
        b.quad(Vector3(-0.16, 9.54, 4.76), Vector3(0.16, 9.54, 4.76), Vector3(0.16, 10.74, 3.70), Vector3(-0.16, 10.74, 3.70), Vector3(0, 1, 1), "hull")
        b.pop()
    # Twin flue necks to the free-standing stacks behind.
    for s in [-1.0, 1.0]:
        b.tube([AXIS + Vector3(s * 1.4, 10.6, -2.2), AXIS + Vector3(s * 2.0, 11.0, -3.0), Vector3(s * 2.73, 10.2, -3.5)], 0.62, "hull_lo", 8)


static func _band(b: Variant) -> void:
    # The refinery's signature ring, glowing in a dark recess.
    b.lathe(AXIS, [[4.52, 8.24], [4.62, 8.30, "cyan_lamp"], [4.62, 8.88, "cyan_lamp"], [4.52, 8.94, "cyan_lamp"]], 16, "cyan_lamp", false)
    for i in range(16):
        b.push(AXIS, Vector3(0, TAU * float(i) / 16.0, 0))
        b.box(Vector3(0, 8.59, 4.60), Vector3(0.26, 0.96, 0.26), "hull_lo")
        b.pop()


# Mouth plate in furnace coordinates: front plane z=+6.0 is stage z=3.4.
static func _arch(half: float, low: float, spring: float, top: float) -> Array:
    var points: Array = [Vector2(-half, low), Vector2(half, low), Vector2(half, spring)]
    for i in range(1, 6):
        var a: float = PI * float(i) / 6.0
        points.append(Vector2(cos(a) * half, spring + sin(a) * (top - spring)))
    points.append(Vector2(-half, spring))
    return points


static func _mouth(b: Variant) -> void:
    var outer: Array = _arch(3.70, 0.62, 4.35, 7.35)
    var inner: Array = _arch(2.66, 1.46, 3.85, 6.12)
    var z0: float = 2.4
    var z1: float = 6.0
    var lip: float = 0.18
    for j in range(outer.size()):
        var k: int = (j + 1) % outer.size()
        var a: Vector2 = outer[j]
        var c: Vector2 = outer[k]
        var p: Vector2 = inner[j]
        var q: Vector2 = inner[k]
        var n := Vector3(c.y - a.y, a.x - c.x, 0)
        var stone: String = "stone" if j % 2 == 0 else "bone"
        b.quad(Vector3(a.x, a.y, z0), Vector3(c.x, c.y, z0), Vector3(c.x, c.y, z1 - 0.8), Vector3(a.x, a.y, z1 - 0.8), n, "hull")
        b.quad(Vector3(a.x, a.y, z1 - 0.8), Vector3(c.x, c.y, z1 - 0.8), Vector3(c.x, c.y, z1 - 0.10), Vector3(a.x, a.y, z1 - 0.10), n, "stone_lo")
        var a1: Vector2 = a.lerp(p, lip)
        var c1: Vector2 = c.lerp(q, lip)
        b.quad(Vector3(a.x, a.y, z1 - 0.10), Vector3(c.x, c.y, z1 - 0.10), Vector3(c1.x, c1.y, z1), Vector3(a1.x, a1.y, z1), n + Vector3(0, 0, 1), "stone_lo", 1.15)
        # Voussoir blocks separated by one dark joint.
        var a2: Vector2 = a1.lerp(c1, 0.035)
        var c2: Vector2 = a1.lerp(c1, 0.965)
        var p2: Vector2 = p.lerp(q, 0.035)
        var q2: Vector2 = p.lerp(q, 0.965)
        b.quad(Vector3(a1.x, a1.y, z1), Vector3(c1.x, c1.y, z1), Vector3(q.x, q.y, z1), Vector3(p.x, p.y, z1), Vector3.BACK, "dark")
        b.quad(Vector3(a2.x, a2.y, z1 + 0.05), Vector3(c2.x, c2.y, z1 + 0.05), Vector3(q2.x, q2.y, z1 + 0.05), Vector3(p2.x, p2.y, z1 + 0.05), Vector3.BACK, stone)
        # Glowing refractory reveal. It hides the edge of the flame sheet.
        b.quad(Vector3(p.x, p.y, z1), Vector3(q.x, q.y, z1), Vector3(q.x, q.y, 5.72), Vector3(p.x, p.y, 5.72), -n, "brick", 1.35)
        b.quad(Vector3(p.x, p.y, 5.72), Vector3(q.x, q.y, 5.72), Vector3(q.x, q.y, 4.7), Vector3(p.x, p.y, 4.7), -n, "melt_lamp", 0.55)
    # Hearth back: dim ember colour behind the alpha flame.
    b.decal(Vector3(0, 3.8, 4.72), Vector2(5.4, 5.0), "rust", 0.55)
    # Cast sill, tap notch and spout towards the ladle.
    b.box(Vector3(0, 1.10, 6.12), Vector3(7.2, 0.72, 0.90), "hull_lo", 0.10, 0.0, "hull")
    b.box(Vector3(2.6, 1.42, 6.20), Vector3(1.10, 0.30, 0.96), "brick", 0.06)
    b.push(Vector3(2.95, 1.60, 6.40), Vector3(0.10, 0.75, 0))
    b.box(Vector3(0, 0, 0.42), Vector3(0.70, 0.22, 1.15), "brick", 0.0, 0.0, "melt_lamp", 1.0, 0.0, true)
    for s in [-1.0, 1.0]:
        b.box(Vector3(s * 0.40, 0.06, 0.42), Vector3(0.18, 0.34, 1.18), "stone_lo", 0.03, 0.0, "", 1.0, 0.0, true)
    b.pop()


static func _bottles(b: Variant) -> void:
    # One coolant pair on the right shoulder; feeds the glowing ring.
    for i in range(2):
        var at := Vector3(5.75 + 0.0 * float(i), 0, 0.2 - 1.9 * float(i))
        b.lathe(at, [[0.82, 0], [0.82, 0.5, "hull_lo"], [0.72, 0.58, "hull_lo"], [0.72, 4.6, "blue"], [0.80, 4.66, "steel"], [0.80, 5.06, "steel"],
            [0.72, 5.12, "steel"], [0.40, 5.6, "blue_hi"], [0.24, 5.62, "joint"], [0.24, 5.95, "joint"]], 10, "blue")
        b.tube([at + Vector3(0, 5.8, 0), at + Vector3(0, 7.9, 0), Vector3(4.4, 8.5, at.z - 0.2)], 0.20, "joint", 6)


static func _stack(b: Variant, r: float, h: float, tint: String) -> void:
    # Separate heights and girths: the pair never reads as a goal post.
    b.lathe(Vector3.ZERO, [[r * 1.5, 0], [r * 1.5, 1.2, "hull_lo"], [r, 2.2, "hull_lo"], [r, h * 0.52, tint], [r * 1.18, h * 0.525, "rust"],
        [r * 1.18, h * 0.575, "rust"], [r * 0.94, h * 0.585, "rust"], [r * 0.90, h * 0.80, tint], [r * 1.10, h * 0.805, "bone"], [r * 1.10, h * 0.84, "bone"],
        [r * 0.90, h * 0.85, "bone"], [r * 0.88, h * 0.95, "rust"], [r * 1.14, h * 0.965, "hull_lo"], [r * 1.14, h, "hull_lo"],
        [r * 0.80, h, "hull"], [r * 0.76, h * 0.94, "void"]], 12, tint, false)


# Left: charging hopper at (-8.58, 0, -0.78), rim height 7.6.
static func _hopper(b: Variant) -> void:
    var t := Vector2(2.42, 2.40)
    b.push(Vector3(0, 0, 0))
    preload("res://scripts/sera_worksite_labo.gd")._funnel(b, 4.10, 7.60, t, Vector2(0.95, 0.95), 0.20, "hull_hi", "joint")
    b.pop()
    b.box(Vector3(0, 0.35, 0), Vector3(4.9, 0.70, 4.7), "hull_lo", 0.08, 0.5, "hull")
    for x in [-1.85, 1.85]:
        for z in [-1.75, 1.75]:
            b.girder(Vector3(x, 0.60, z), Vector3(x * 1.08, 6.6, z * 1.10), Vector2(0.46, 0.50), Vector2(0.40, 0.40), "hull_lo")
    # Metering drum under the throat and one enclosed neck into the vessel.
    b.shaft(Vector3(-1.1, 3.72, 0), Vector3(1.1, 3.72, 0), 1.02, "blue", 10)
    for x in [-0.95, 0.95]:
        b.shaft(Vector3(x - 0.10, 3.72, 0), Vector3(x + 0.10, 3.72, 0), 1.14, "steel", 10)
    b.shaft(Vector3(1.1, 3.95, 0), Vector3(4.5, 3.95, 0), 0.82, "hull", 10)
    b.shaft(Vector3(1.9, 3.95, 0), Vector3(2.35, 3.95, 0), 1.00, "joint", 10)
    b.box(Vector3(0, 1.55, 0.3), Vector3(2.0, 1.8, 1.8), "hull", 0.12, 0.2, "hull_hi")
    b.decal(Vector3(0, 1.65, 1.206), Vector2(1.2, 0.72), "dark")
    b.decal(Vector3(0, 1.65, 1.210), Vector2(0.70, 0.18), "amber_lamp")
    b.push(Vector3(0, 7.24, 2.405))
    b.hazard(Vector3.ZERO, Vector2(4.3, 0.34), 9, "caution", "dark")
    b.pop()


static func _ladle(b: Variant) -> void:
    # Origin (4.0, 0, 4.3): tapped metal waits here, below the spout.
    b.box(Vector3(0, 0.28, 0), Vector3(1.9, 0.24, 1.6), "hull_lo", 0.04, 0.0, "hull")
    for x in [-0.62, 0.62]:
        b.shaft(Vector3(x, 0.17, -0.74), Vector3(x, 0.17, 0.74), 0.17, "dark", 8)
    # Steel crucible with a trunnion band; the glowing bath sits at the rim.
    b.lathe(Vector3.ZERO, [[0.58, 0.40], [0.80, 0.52, "hull_lo"], [0.84, 0.78, "hull_lo"], [0.92, 0.80, "joint"], [0.92, 0.98, "joint"],
        [0.84, 1.00, "hull_lo"], [0.86, 1.24, "hull_lo"], [0.72, 1.27, "stone_lo"], [0.70, 1.22, "melt_lamp"]], 12, "melt_lamp")
    for s in [-1.0, 1.0]:
        b.box(Vector3(s * 1.06, 0.68, 0), Vector3(0.20, 0.96, 0.46), "hull_lo", 0.05, 0.0, "hull")
    # Pouring stream from the furnace spout (top end meets the runner tip).
    b.tube([Vector3(-0.42, 1.60, -0.42), Vector3(-0.28, 1.50, -0.28), Vector3(-0.22, 1.20, -0.20)], 0.11, "melt_lamp", 5)


# Tilting cradle, origin at the pouring lip.
static func _cradle_support(b: Variant) -> void:
    for s in [-1.0, 1.0]:
        b.push(Vector3(s * 2.12, 0, 0), Vector3(0, PI * 0.5, 0))
        b.prism([Vector2(-0.62, -1.35), Vector2(0.62, -1.35), Vector2(0.30, 0.16), Vector2(0.12, 0.34), Vector2(-0.12, 0.34),
            Vector2(-0.30, 0.16)], -0.19, 0.19, "hull_lo", "hull", 1.0, 0.0)
        b.pop()
        b.shaft(Vector3(s * 2.38, -0.05, 0), Vector3(s * 1.44, -0.05, 0), 0.20, "joint", 8)


static func _cradle(b: Variant) -> void:
    for x in [-1.45, 1.45]:
        b.box(Vector3(x, -0.13, 1.68), Vector3(0.24, 0.26, 3.42), "joint", 0.0, 0.0, "", 1.0, 0.0, true)
        b.box(Vector3(x, 0.18, 3.30), Vector3(0.24, 0.62, 0.22), "joint")
        b.shaft(Vector3(x - 0.14, 0, 0), Vector3(x + 0.14, 0, 0), 0.24, "hull_lo", 8)
    b.box(Vector3(0, -0.16, 3.16), Vector3(2.9, 0.18, 0.26), "hull_lo", 0.0, 0.0, "", 1.0, 0.0, true)


# Right: casting line. Drawer corridor x 8.76..10.44 stays empty.
static func _discharge(b: Variant) -> void:
    b.shaft(Vector3(3.6, 2.1, -1.4), Vector3(8.4, 2.1, -1.4), 0.70, "stone_lo", 10)
    for x in [5.15, 6.9]:
        b.shaft(Vector3(x, 2.1, -1.4), Vector3(x + 0.42, 2.1, -1.4), 0.90, "joint", 10)
    b.box(Vector3(9.6, 0.50, -1.05), Vector3(3.4, 1.00, 2.70), "hull_lo", 0.0, 0.0, "hull")
    for s in [-1.0, 1.0]:
        b.box(Vector3(9.6 + s * 1.32, 2.20, -1.05), Vector3(0.60, 2.60, 2.60), "hull", 0.0)
        b.push(Vector3(9.6 + s * 1.625, 2.2, -1.05), Vector3(0, s * PI * 0.5, 0))
        b.panel(Vector3.ZERO, Vector2(1.9, 1.8), 0.16, 0.08, "hull_hi", "hull_lo", 0.2)
        b.pop()
        # Hatch guides, one square section each.
        b.box(Vector3(9.6 + s * 1.20, 2.75, 0.36), Vector3(0.24, 5.10, 0.26), "joint")
        b.box(Vector3(9.6 + s * 0.84, 1.03, 0.95), Vector3(0.22, 0.22, 2.40), "steel")
        b.box(Vector3(9.6 + s * 0.84, 0.46, 1.55), Vector3(0.30, 0.92, 0.70), "hull_lo")
    b.box(Vector3(9.6, 3.66, -1.05), Vector3(3.5, 0.42, 2.9), "hull_lo", 0.10, 0.0, "hull_hi")
    b.box(Vector3(9.6, 5.36, 0.36), Vector3(2.9, 0.30, 0.42), "joint", 0.04)
    b.decal(Vector3(9.6, 2.2, -2.2), Vector2(2.1, 2.5), "melt_lamp", 0.50)


static func _hatch(b: Variant) -> void:
    b.box(Vector3.ZERO, Vector3(2.06, 1.94, 0.22), "brick", 0.0, 0.0, "", 1.0, 0.0, true)
    for y in [-0.62, 0.0, 0.62]:
        b.box(Vector3(0, y, 0.13), Vector3(1.86, 0.22, 0.10), "hull_lo", 0.0, 0.0, "", 1.0, 0.0, true)
    b.decal(Vector3(0, 0.31, 0.115), Vector2(0.80, 0.18), "amber_lamp")


static func _drawer(b: Variant) -> void:
    b.box(Vector3(0, -0.12, 0), Vector3(1.50, 0.24, 1.45), "hull_lo", 0.0, 0.0, "brick", 1.0, 0.0, true)
    for x in [-0.70, 0.70]:
        b.box(Vector3(x, -0.12, -0.8), Vector3(0.14, 0.15, 1.55), "joint", 0.0, 0.0, "", 1.0, 0.0, true)


static func _bed(b: Variant) -> void:
    # Origin (9.6, 1.25, 7.5): cooling table under both cranes.
    b.box(Vector3(0, -0.72, 0), Vector3(3.1, 1.06, 3.8), "hull_lo", 0.0, 0.24)
    b.box(Vector3(0, -0.10, 0), Vector3(3.15, 0.20, 3.85), "hull", 0.05, 0.20, "hull_hi", 0.9)
    for z in [-1.2, -0.4, 0.4, 1.2]:
        b.quad(Vector3(-1.4, 0.004, z - 0.06), Vector3(1.4, 0.004, z - 0.06), Vector3(1.4, 0.004, z + 0.06), Vector3(-1.4, 0.004, z + 0.06), Vector3.UP, "hull_lo")
    b.decal(Vector3(0, -0.72, 1.906), Vector2(2.2, 0.52), "dark")
    for i in range(3):
        b.decal(Vector3(-0.62 + 0.62 * float(i), -0.72, 1.910), Vector2(0.42, 0.24), "melt_lamp", 0.8)
    b.push(Vector3(-1.556, -0.72, 0), Vector3(0, -PI * 0.5, 0))
    b.louver(Vector3.ZERO, Vector2(2.4, 0.6), 3, 0.08, "hull")
    b.pop()


static func _ingot(b: Variant) -> void:
    # 1.10 x 0.64 x 0.96, standing on y=0. Tapered cast bar, still warm.
    b.box(Vector3(0, 0.32, 0), Vector3(1.10, 0.64, 0.96), "hull_hi", 0.06, 0.0, "bone", 1.0, 0.09, true)
    b.quad(Vector3(-0.30, 0.642, 0.16), Vector3(0.30, 0.642, 0.16), Vector3(0.30, 0.642, -0.16), Vector3(-0.30, 0.642, -0.16), Vector3.UP, "amber_lamp", 0.75)


static func _chunk(b: Variant, i: int) -> void:
    b.spinning = true
    var tint: String = ["rust", "steel", "hull_lo"][i]
    b.push(Vector3.ZERO, Vector3(0.3, 0.5 + float(i), 0.2))
    b.box(Vector3.ZERO, Vector3(0.38, 0.30, 0.42), tint, 0.07, 0.10, "", 1.0, 0.03, true)
    b.pop()


static func _slide(b: Variant) -> void:
    b.box(Vector3(0, -0.20, 0), Vector3(2.15, 0.20, 0.55), "hull_lo", 0.0, 0.0, "", 1.0, 0.0, true)


# Middle distance: ore bunkers with a conveyor and a warm loading light.
static func _yard(b: Variant) -> void:
    for i in range(4):
        var x: float = -21.0 + 8.2 * float(i)
        var h: float = [9.2, 9.2, 9.2, 9.2][i]
        for s in [-1.0, 1.0]:
            b.box(Vector3(x + s * 2.9, 2.6, 1.6), Vector3(0.8, 5.2, 0.8), "hull_lo")
        b.loft([b._outline(1.5, 1.5, 0.0, Vector3(x, 2.8, 0)), b._outline(3.5, 3.2, 0.0, Vector3(x, 5.6, 0)), b._outline(3.5, 3.2, 0.0, Vector3(x, h, 0))], "hull", 1.0, true, false)
        b.lathe(Vector3(x, 0, 0), [[3.3, h - 0.2], [1.6, h + 1.4, "rust"], [0.3, h + 2.2, "rust"]], 9, "rust")
        b.decal(Vector3(x, 6.9, 3.21), Vector2(2.6, 0.5), "caution")
        b.box(Vector3(x, 2.5, 0), Vector3(1.4, 0.7, 1.4), "melt_lamp", 0.0, 0.0, "", 0.8)
    b.girder(Vector3(-32.0, 4.0, -3.4), Vector3(9.0, 15.6, -3.4), Vector2(2.4, 1.6), Vector2(2.4, 1.6), "hull_lo", Vector3.UP, 0.1, "dark")
    b.box(Vector3(10.6, 8.6, -3.4), Vector3(4.6, 17.2, 4.6), "hull", 0.4, 0.0, "hull_hi")
    b.decal(Vector3(10.6, 13.0, -1.08), Vector2(2.4, 1.3), "amber_lamp")
    for i in range(2):
        b.lathe(Vector3(19.0 + 9.0 * float(i), 0, -2.0), [[3.8, 0], [3.2, 6.0, "hull"], [2.7, 11.0, "hull"], [2.9, 15.0, "hull_hi"], [2.5, 15.0, "hull"], [2.4, 13.0, "void"]], 12, "hull", false)
