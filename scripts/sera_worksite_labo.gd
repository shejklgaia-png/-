extends RefCounted
## LABO worksite: a bright circular print bed, three thick articulated arms
## and one ring lamp in front of a quiet, dark service wall.
## Machine parts use the unscaled model units of labo_rebuilt_scenes (the
## room applies 1.30); kinds marked "metres" are authored in final metres.
const BED := Vector3(1.10, 0, 2.0)


static func build(b: Variant, kind: String) -> bool:
    match kind:
        "labo_deck": _deck(b)
        "labo_cell": _cell(b)
        "labo_arm_mount": _arm_mount(b)
        "labo_arm_swivel": _arm_swivel(b)
        "labo_arm_shoulder": _arm_joint(b, 0.50, 0.74)
        "labo_arm_upper": _arm_link(b, 2.65, Vector2(0.62, 0.94), Vector2(0.52, 0.70), 0.44, 0.36)
        "labo_arm_elbow": _arm_joint(b, 0.41, 0.62)
        "labo_arm_fore": _arm_link(b, 2.55, Vector2(0.50, 0.70), Vector2(0.38, 0.44), 0.36, 0.22)
        "labo_arm_wrist": _arm_joint(b, 0.27, 0.42)
        "labo_arm_tool": _arm_tool(b)
        "labo_rail": _rail(b)
        "labo_tray": _tray(b)
        "labo_shuttle": _shuttle(b)
        "labo_product0": _product_actuator(b)
        "labo_product1": _product_gearbox(b)
        "labo_product2": _product_yoke(b)
        "labo_product3": _product_valve(b)
        "labo_wall": _wall(b)
        "labo_tanks": _tanks(b)
        "labo_lamp": _lamp(b)
        "labo_rack": _rack(b)
        "labo_spools": _spools(b)
        "labo_hopper": _hopper(b)
        "labo_scrubber": _scrubber(b)
        "labo_power": _power(b)
        "labo_yard": _yard(b)
        _: return false
    return true


# ------------------------------------------------------------ work level ----
static func _deck(b: Variant) -> void:
    b.deck(Vector2(-0.7, 1.1), Vector2(29.0, 24.0), 6, 5, 0.32, 1)
    # Access ramp in line with the operator terminal.
    b.push(Vector3(2.8, 0, 13.1), Vector3(0, PI * 0.5, 0))
    b.prism([Vector2(0, 0), Vector2(-2.1, -0.31), Vector2(0, -0.31)], -2.5, 2.5, "hull_lo", "groove")
    b.pop()
    for s in [-1.0, 1.0]:
        b.quad(Vector3(2.8 + s * 2.2 - 0.13, 0.008, 13.1), Vector3(2.8 + s * 2.2 + 0.13, 0.008, 13.1),
            Vector3(2.8 + s * 2.2 + 0.13, -0.30, 15.2), Vector3(2.8 + s * 2.2 - 0.13, -0.30, 15.2), Vector3.UP, "caution")
    # Keep-clear band on the open operator side of the cell.
    b.kerb(Vector3(-8.0, 0.014, 11.9), 10.6, 0.42, 18)
    b.kerb(Vector3(9.6, 0.014, 11.9), 6.4, 0.42, 11)
    for x in [-9.9, 9.9]:
        b.stripe(Vector2(x, -8.0), Vector2(x, 9.8), 0.16, "mark", 0.012, 0.75)


# ----------------------------------------------------------- printer cell ----
static func _cell(b: Variant) -> void:
    b.box(Vector3(0, 0.26, 0), Vector3(13.6, 0.52, 12.2), "hull_lo", 0.07, 1.3, "hull")
    b.box(Vector3(0, 0.70, 0.45), Vector3(12.7, 0.36, 10.9), "hull", 0.07, 1.6, "plate_b", 1.0)
    # Recessed service bays on the camera side.
    b.push(Vector3(6.365, 0.69, 0.6), Vector3(0, PI * 0.5, 0))
    for x in [-2.6, 0.0, 2.6]:
        b.decal(Vector3(x, 0, 0), Vector2(1.7, 0.20), "dark")
    b.pop()
    for x in [-4.0, 4.4]:
        b.decal(Vector3(x, 0.70, 5.915), Vector2(1.9, 0.20), "dark")
    # Floor path to each arm: painted sector tells the arm's own territory.
    for d in [Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD]:
        var at: Vector3 = BED + d * 3.75
        b.push(Vector3(at.x, 0.884, at.z), Vector3(0, atan2(d.x, d.z), 0))
        b.quad(Vector3(-1.05, 0, -0.55), Vector3(1.05, 0, -0.55), Vector3(1.05, 0, 1.45), Vector3(-1.05, 0, 1.45), Vector3.UP, "hull")
        b.box(Vector3(0, 0.10, -0.25), Vector3(0.62, 0.22, 0.75), "hull_lo", 0.04)
        b.pop()
    # Round bed: base, light ring, bright table.
    b.lathe(BED, [[3.36, 0.86], [3.30, 1.10, "hull_lo"], [3.06, 1.14, "dark"], [3.06, 1.30, "cyan_lamp", 0.86],
        [3.26, 1.34, "hull"], [3.26, 1.58, "bone"], [3.10, 1.74, "bone", 1.08], [2.66, 1.74, "bone"],
        [2.62, 1.70, "blue"], [2.50, 1.70, "blue"], [2.46, 1.74, "bone"]], 20, "bone")
    for a in [0.0, PI * 0.5]:
        b.push(BED + Vector3(0, 1.744, 0), Vector3(0, a, 0))
        b.quad(Vector3(-0.045, 0, -2.4), Vector3(0.045, 0, -2.4), Vector3(0.045, 0, 2.4), Vector3(-0.045, 0, 2.4), Vector3.UP, "hull_hi", 0.8)
        b.pop()
    # Cooling manifold and valve box on the open left corner.
    b.box(Vector3(-4.7, 1.32, 4.1), Vector3(1.5, 0.92, 1.1), "hull", 0.09, 0.14, "hull_hi")
    b.decal(Vector3(-4.7, 1.36, 4.655), Vector2(0.92, 0.42), "dark")
    b.decal(Vector3(-4.95, 1.40, 4.66), Vector2(0.24, 0.13), "cyan_lamp")
    b.tube([Vector3(-4.0, 1.18, 3.8), Vector3(-3.0, 1.06, 3.5), Vector3(-2.1, 1.06, 2.9)], 0.13, "blue", 6)


static func _arm_mount(b: Variant) -> void:
    b.box(Vector3(0, 1.00, 0), Vector3(1.62, 0.26, 1.62), "hull_lo", 0.06, 0.30, "hull")
    b.lathe(Vector3.ZERO, [[0.70, 1.12], [0.62, 1.34, "hull_lo"], [0.66, 1.38, "joint"], [0.66, 1.52, "joint"],
        [0.54, 1.58, "joint", 0.8], [0.54, 1.72, "dark"]], 10, "hull_lo")


static func _arm_swivel(b: Variant) -> void:
    b.spinning = true
    b.lathe(Vector3.ZERO, [[0.60, 1.66], [0.60, 1.82, "hull"], [0.44, 1.92, "hull"]], 10, "hull")
    for s in [-1.0, 1.0]:
        b.push(Vector3(s * 0.46, 0, 0), Vector3(0, PI * 0.5, 0))
        b.prism([Vector2(-0.42, 1.78), Vector2(0.42, 1.78), Vector2(0.34, 2.40), Vector2(0.18, 2.58),
            Vector2(-0.18, 2.58), Vector2(-0.34, 2.40)], -0.09, 0.09, "hull", "", 0.94)
        b.pop()


# Barrel joint. The hinge is local X, so the golden drum is what the camera
# reads as "this bends here".
static func _arm_joint(b: Variant, r: float, w: float) -> void:
    b.spinning = true
    var h: float = w * 0.5
    b.shaft(Vector3(-h, 0, 0), Vector3(h, 0, 0), r, "joint", 10, false)
    for s in [-1.0, 1.0]:
        b.push(Vector3(s * h, 0, 0), Vector3(0, 0, -s * PI * 0.5))
        b.lathe(Vector3.ZERO, [[r, 0.0], [r * 0.96, 0.05, "joint", 1.15], [r * 0.66, 0.05, "joint"],
            [r * 0.62, 0.02, "dark"], [r * 0.34, 0.02, "dark"], [r * 0.34, 0.12, "hull_hi"]], 10, "hull_hi")
        b.pop()


static func _arm_link(b: Variant, length: float, w0: Vector2, w1: Vector2, r0: float, r1: float) -> void:
    b.spinning = true
    # Two-part casting: clevis at the driven end, tapered shell, dark web.
    b.girder(Vector3(0, r0 * 0.55, 0), Vector3(0, length - r1 * 0.50, 0), w0, w1, "bone", Vector3.BACK, 0.24, "hull_lo", 0.94)
    var y0: float = length * 0.24
    var y1: float = length * 0.80
    # Back spine: hydraulic line under a guard, one silhouette step.
    b.box(Vector3(0, (y0 + y1) * 0.5, -w0.y * 0.46), Vector3(w1.x * 0.66, y1 - y0, 0.20), "hull", 0.05, 0.0, "hull", 1.0, 0.0, true)
    b.quad(Vector3(-w1.x * 0.16, y0, w0.y * 0.492), Vector3(w1.x * 0.16, y0, w0.y * 0.492),
        Vector3(w1.x * 0.16, y1, w1.y * 0.56), Vector3(-w1.x * 0.16, y1, w1.y * 0.56), Vector3.BACK, "blue")


static func _arm_tool(b: Variant) -> void:
    b.spinning = true
    b.lathe(Vector3.ZERO, [[0.20, -0.06], [0.30, 0.06, "hull"], [0.30, 0.26, "hull"], [0.34, 0.29, "joint"],
        [0.34, 0.38, "joint"], [0.18, 0.46, "hull_lo"], [0.07, 0.58, "bone"], [0.05, 0.62, "white_lamp"]], 8, "white_lamp")
    b.box(Vector3(0.36, 0.17, 0), Vector3(0.20, 0.24, 0.24), "joint", 0.03, 0.0, "", 1.0, 0.0, true)


# ------------------------------------------------------- straight out-feed ----
static func _rail(b: Variant) -> void:
    for x in [-0.92, 0.92]:
        b.box(Vector3(x, 1.82, 1.85), Vector3(0.20, 0.14, 5.65), "steel", 0.03)
        for z in [3.5, 4.4]:
            b.box(Vector3(x, 1.30, z), Vector3(0.30, 0.98, 0.50), "hull_lo", 0.0, 0.0, "", 1.0, 0.05)


static func _tray(b: Variant) -> void:
    # Roller table that takes the finished part to the crane.
    for s in [-1.0, 1.0]:
        b.box(Vector3(s * 1.42, 1.88, 1.55), Vector3(0.22, 0.30, 4.50), "joint", 0.04, 0.0, "", 1.0)
        for z in [-0.35, 1.55, 3.45]:
            b.box(Vector3(s * 1.42, 0.90, z), Vector3(0.34, 1.80, 0.50), "hull_lo", 0.0, 0.0, "", 1.0, 0.05)
        b.box(Vector3(s * 1.42, 2.12, 3.62), Vector3(0.24, 0.20, 0.24), "cyan_lamp", 0.0)
    b.box(Vector3(0, 0.55, 1.55), Vector3(2.60, 0.18, 0.40), "hull_lo")
    for j in range(8):
        var z: float = 1.38 + float(j) * 0.325
        b.shaft(Vector3(-1.32, 2.02, z), Vector3(1.32, 2.02, z), 0.10, "steel", 6, false)
    b.box(Vector3(0, 1.86, 2.52), Vector3(2.62, 0.10, 2.70), "dark")


static func _shuttle(b: Variant) -> void:
    b.box(Vector3(0, 2.03, 0), Vector3(2.50, 0.18, 2.30), "bone", 0.05, 0.22, "", 1.0, 0.0, true)
    for x in [-0.92, 0.92]:
        b.box(Vector3(x, 1.92, 0), Vector3(0.34, 0.10, 1.80), "joint", 0.0, 0.0, "", 1.0, 0.0, true)
    for a in [0.0, PI * 0.5]:
        b.push(Vector3(0, 2.124, 0), Vector3(0, a, 0))
        for x in [-0.62, 0.62]:
            b.quad(Vector3(x - 0.03, 0, -1.0), Vector3(x + 0.03, 0, -1.0), Vector3(x + 0.03, 0, 1.0), Vector3(x - 0.03, 0, 1.0), Vector3.UP, "hull_hi", 0.85)
        b.pop()


# -------------------------------------------------- four finished products ----
# Heights 1.30 / 0.90 / 1.10 / 1.40, base on y=0; same envelopes as before.
static func _product_actuator(b: Variant) -> void:
    b.box(Vector3(0, 0.10, 0), Vector3(1.55, 0.20, 1.20), "hull", 0.04, 0.20)
    b.lathe(Vector3.ZERO, [[0.52, 0.18], [0.52, 0.30, "joint"], [0.42, 0.36, "bone"], [0.42, 0.90, "bone"],
        [0.50, 0.94, "joint"], [0.50, 1.06, "joint"], [0.20, 1.10, "steel"], [0.20, 1.30, "steel"]], 10, "steel")
    for s in [-1.0, 1.0]:
        b.box(Vector3(s * 0.60, 0.50, 0), Vector3(0.26, 0.66, 0.42), "hull_lo", 0.04)


static func _product_gearbox(b: Variant) -> void:
    b.box(Vector3(0, 0.30, 0), Vector3(1.70, 0.60, 1.30), "bone", 0.10, 0.26, "", 0.95)
    b.push(Vector3(-0.28, 0.58, 0))
    var teeth: Array = []
    for i in range(10):
        for q in [[0.42, -0.34], [0.54, -0.18], [0.54, 0.18], [0.42, 0.34]]:
            var a: float = TAU * (float(i) + float(q[1])) / 10.0
            teeth.append(Vector2(sin(a), cos(a)) * float(q[0]))
    b.push(Vector3.ZERO, Vector3(-PI * 0.5, 0, 0))
    b.prism(teeth, 0.0, 0.18, "joint", "", 1.0, 0.03, false)
    b.pop()
    b.lathe(Vector3.ZERO, [[0.18, 0.16], [0.18, 0.32, "steel"]], 8, "steel")
    b.pop()
    b.lathe(Vector3(0.52, 0, 0), [[0.24, 0.56], [0.24, 0.90, "hull"]], 8, "hull")


static func _product_yoke(b: Variant) -> void:
    b.box(Vector3(0, 0.12, 0), Vector3(1.80, 0.24, 1.10), "hull", 0.05, 0.16)
    for s in [-1.0, 1.0]:
        b.push(Vector3(s * 0.56, 0, 0), Vector3(0, PI * 0.5, 0))
        b.prism([Vector2(-0.46, 0.22), Vector2(0.46, 0.22), Vector2(0.32, 0.92), Vector2(0.16, 1.10), Vector2(-0.16, 1.10),
            Vector2(-0.32, 0.92)], -0.15, 0.15, "bone", "", 1.0, 0.03)
        b.pop()
    b.shaft(Vector3(-0.84, 0.78, 0), Vector3(0.84, 0.78, 0), 0.17, "joint", 8)


static func _product_valve(b: Variant) -> void:
    b.box(Vector3(0, 0.46, 0), Vector3(1.00, 0.92, 1.00), "blue", 0.08, 0.20)
    b.shaft(Vector3(-0.74, 0.46, 0), Vector3(0.74, 0.46, 0), 0.30, "steel", 8)
    b.lathe(Vector3.ZERO, [[0.20, 0.90], [0.20, 1.18, "steel"], [0.42, 1.20, "joint"], [0.42, 1.32, "joint"], [0.14, 1.40, "joint"]], 8, "joint")


# --------------------------------------------- rear service wall (metres) ----
# Origin (-0.7, 0, -10.1). Quiet value 20-25: everything in front reads.
static func _wall(b: Variant) -> void:
    b.box(Vector3(0, 3.75, 0), Vector3(26.3, 7.5, 0.50), "wall", 0.0)
    b.box(Vector3(0, 0.45, 0.30), Vector3(26.3, 0.90, 0.40), "dark", 0.06)
    b.box(Vector3(0, 7.55, 0.16), Vector3(27.0, 0.46, 1.05), "hull_lo", 0.08, 0.0, "hull")
    for i in range(8):
        var x: float = -12.95 + 3.70 * float(i)
        b.box(Vector3(x, 4.05, 0.40), Vector3(0.44, 6.60, 0.34), "wall_hi", 0.0)
    for i in range(7):
        var x: float = -11.10 + 3.70 * float(i)
        b.panel(Vector3(x, 2.55, 0.252), Vector2(2.80, 2.70), 0.14, 0.10, "wall_hi", "dark", 0.30, 1.0)
        if i % 3 == 0:
            b.push(Vector3(x, 2.55, 0.28))
            b.louver(Vector3.ZERO, Vector2(2.1, 2.0), 5, 0.14, "wall_hi")
            b.pop()
    # Outer face, seen once the player orbits behind the bay.
    for i in range(8):
        b.box(Vector3(-12.95 + 3.70 * float(i), 3.6, -0.32), Vector3(0.44, 7.2, 0.22), "hull_lo", 0.0, 0.0, "hull")
    for y in [0.40, 4.9]:
        b.box(Vector3(0, y, -0.34), Vector3(26.3, 0.46, 0.24), "hull", 0.0)
    # Main supply header feeding the cell: one horizontal rhythm line.
    b.tube([Vector3(-12.9, 5.35, 0.62), Vector3(12.9, 5.35, 0.62)], 0.20, "hull_lo", 6)
    b.tube([Vector3(-12.9, 6.05, 0.62), Vector3(12.9, 6.05, 0.62)], 0.14, "blue", 6)
    # Status bars; the only light on the wall.
    for x in [-9.25, 9.25]:
        b.box(Vector3(x, 5.70, 0.66), Vector3(0.22, 2.20, 0.12), "cyan_lamp")
    # Service door at the far left, for human scale.
    b.box(Vector3(-5.55, 1.30, 0.40), Vector3(1.30, 2.60, 0.20), "hull_lo", 0.04)
    b.decal(Vector3(-5.55, 1.75, 0.505), Vector2(0.60, 0.42), "amber_lamp", 0.75)


static func _tanks(b: Variant) -> void:
    # Three resin tanks between the left and rear arms (wall coordinates).
    for i in range(3):
        var at := Vector3(-5.6 + 1.9 * float(i), 0, 1.5)
        var h: float = [6.3, 5.7, 6.3][i]
        b.lathe(at, [[0.80, 0.0], [0.80, 0.40, "hull_lo"], [0.72, 0.46, "hull_lo"], [0.72, 1.60, "blue", 0.72], [0.78, 1.64, "steel"],
            [0.78, 1.90, "steel"], [0.72, 1.94, "steel"], [0.72, h - 1.10, "blue", 0.72], [0.78, h - 1.06, "steel"], [0.78, h - 0.80, "steel"],
            [0.70, h - 0.76, "steel"], [0.40, h - 0.30, "blue", 0.9], [0.22, h - 0.28, "joint"], [0.22, h, "joint"]], 10, "blue")
        b.push(at + Vector3(0, 0, 0.69))
        b.decal(Vector3(0, 3.0, 0.0), Vector2(0.36, 1.5), "bone", 0.8)
        b.pop()
    b.tube([Vector3(-5.6, 6.2, 1.5), Vector3(-5.6, 6.65, 1.2), Vector3(-1.8, 6.65, 1.2), Vector3(-1.8, 6.2, 1.5)], 0.13, "joint", 6)
    b.tube([Vector3(-3.7, 5.6, 1.5), Vector3(-3.7, 6.65, 1.2)], 0.13, "joint", 6)


# Rear column, forward boom and ring lamp. Underside stays above 8.0m.
static func _lamp(b: Variant) -> void:
    var x: float = 2.13
    b.box(Vector3(x, 0.45, 1.3), Vector3(1.60, 0.90, 1.40), "hull_lo", 0.08, 0.20, "hull")
    b.girder(Vector3(x, 0.80, 1.3), Vector3(x, 10.0, 1.3), Vector2(0.96, 1.05), Vector2(0.72, 0.80), "hull_lo", Vector3.BACK, 0.24, "wall")
    b.girder(Vector3(x, 9.70, 1.0), Vector3(x, 9.45, 11.4), Vector2(0.66, 0.96), Vector2(0.46, 0.50), "hull", Vector3.UP, 0.24, "wall_hi")
    b.tube([Vector3(x, 7.6, 1.5), Vector3(x, 9.3, 3.6)], 0.20, "hull_lo", 6)
    b.lathe(Vector3(x, 0, 11.4), [[0.46, 8.84], [0.46, 9.64, "joint"], [0.30, 9.80, "joint"]], 10, "joint", true, true)
    for i in range(3):
        b.push(Vector3(x, 9.02, 11.4), Vector3(0, TAU * float(i) / 3.0, 0))
        b.girder(Vector3(0, 0, 0.3), Vector3(0, -0.44, 1.86), Vector2(0.24, 0.34), Vector2(0.24, 0.30), "hull")
        b.pop()
    # Ring: housing outside, self-lit diffuser below.
    var ring: Array = [[1.72, 8.18, "hull"], [1.72, 8.62, "hull"], [1.80, 8.72, "hull_hi"], [2.12, 8.72, "hull_hi"], [2.20, 8.62, "hull_hi"],
        [2.20, 8.18, "hull"], [2.12, 8.08, "white_lamp"], [1.80, 8.08, "white_lamp"], [1.72, 8.18, "white_lamp"]]
    b.lathe(Vector3(x, 0, 11.4), ring, 16, "hull", false)
    b.lathe(Vector3(x, 0, 11.4), [[2.215, 8.26], [2.215, 8.40, "cyan_lamp"]], 16, "cyan_lamp", false)


# --------------------------------------------- left: feedstock (metres) ----
static func _rack(b: Variant) -> void:
    # Origin (-11.83, 0, -3.9). Heavy two-level frame with a sheet back.
    for x in [-2.15, 2.15]:
        for z in [-1.15, 1.15]:
            b.box(Vector3(x, 3.9, z), Vector3(0.36, 7.8, 0.36), "hull_lo")
        b.box(Vector3(x, 3.9, 0), Vector3(0.12, 7.4, 2.0), "wall_hi")
    b.box(Vector3(0, 4.0, -1.18), Vector3(4.2, 7.2, 0.14), "wall")
    for y in [0.42, 3.75]:
        b.box(Vector3(0, y, 0), Vector3(4.5, 0.30, 2.7), "hull_lo", 0.0, 0.0, "hull")
        b.box(Vector3(0, y, 1.38), Vector3(4.66, 0.40, 0.16), "joint", 0.04)
    b.box(Vector3(0, 7.86, 0), Vector3(4.9, 0.30, 3.0), "hull", 0.08, 0.0, "hull_hi")
    # Sealed resin cassettes wait above, the live reels run below.
    for i in range(2):
        var x: float = -1.02 + 2.04 * float(i)
        b.box(Vector3(x, 4.95, 0.05), Vector3(1.84, 2.08, 2.0), ["olive", "crate"][i], 0.12, 0.0, "", 1.0, 0.0)
        b.decal(Vector3(x, 5.08, 1.056), Vector2(1.0, 0.62), "dark")
        b.decal(Vector3(x, 5.08, 1.060), Vector2(0.62, 0.16), "bone")
        b.decal(Vector3(x, 4.25, 1.056), Vector2(1.5, 0.18), "caution")


static func _spools(b: Variant) -> void:
    # Two filament reels facing the operator, below the crane beam in view.
    for i in range(2):
        var x: float = -1.02 + 2.04 * float(i)
        b.push(Vector3(x, 1.86, 0.35), Vector3(PI * 0.5, 0, 0))
        b.lathe(Vector3.ZERO, [[0.98, -0.72], [0.98, -0.52, "bone"], [0.74, -0.50, "bone", 0.8], [0.74, 0.50, ["blue_hi", "joint"][i]],
            [0.98, 0.52, "bone"], [0.98, 0.72, "bone"], [0.90, 0.80, "bone", 1.1], [0.42, 0.80, "bone"], [0.36, 0.70, "dark"]], 14, "dark")
        for k in range(3):
            b.push(Vector3.ZERO, Vector3(0, TAU * float(k) / 3.0 + 0.4, 0))
            b.quad(Vector3(0.48, 0.806, -0.13), Vector3(0.82, 0.806, -0.20), Vector3(0.82, 0.806, 0.20), Vector3(0.48, 0.806, 0.13), Vector3.UP, "hull_lo")
            b.pop()
        b.pop()


static func _hopper(b: Variant) -> void:
    # Origin (-11.7, 0, 3.64). Mouth rim at y=4.72; the crane drops into it.
    _funnel(b, 2.55, 4.72, Vector2(1.82, 1.76), Vector2(0.62, 0.62), 0.16, "hull_hi", "joint")
    b.lathe(Vector3.ZERO, [[0.62, 1.70], [0.62, 2.60, "hull_lo"]], 8, "hull_lo", false, true)
    b.box(Vector3(0, 0.22, 0), Vector3(3.5, 0.44, 3.3), "hull_lo", 0.06, 0.3, "hull")
    for x in [-1.32, 1.32]:
        for z in [-1.20, 1.20]:
            b.girder(Vector3(x * 1.10, 0.40, z * 1.10), Vector3(x, 3.80, z), Vector2(0.36, 0.36), Vector2(0.30, 0.30), "hull_lo")
    b.box(Vector3(0, 1.10, 0), Vector3(1.50, 1.36, 1.50), "blue", 0.10, 0.22)
    b.decal(Vector3(0, 1.20, 0.756), Vector2(0.80, 0.50), "dark")
    b.decal(Vector3(0, 1.20, 0.760), Vector2(0.44, 0.14), "cyan_lamp")
    # Pneumatic feed line crosses above head height into the cell.
    b.tube([Vector3(0.6, 1.15, -0.3), Vector3(1.35, 1.15, -0.7), Vector3(1.75, 2.70, -0.9), Vector3(2.4, 3.05, -1.0),
        Vector3(3.5, 3.05, -1.2), Vector3(4.0, 2.4, -1.3), Vector3(4.0, 1.0, -1.3)], 0.24, "steel", 7)


static func _funnel(b: Variant, low: float, high: float, top: Vector2, foot: Vector2, wall: float, tint: String, lip: String) -> void:
    var t: Array = b._outline(top.x, top.y, 0.0, Vector3(0, high, 0))
    var l0: Array = b._outline(top.x, top.y, 0.0, Vector3(0, high - 0.52, 0))
    var f: Array = b._outline(foot.x, foot.y, 0.0, Vector3(0, low, 0))
    var it: Array = b._outline(top.x - wall, top.y - wall, 0.0, Vector3(0, high, 0))
    var ib: Array = b._outline(foot.x * 1.4, foot.y * 1.4, 0.0, Vector3(0, lerpf(low, high, 0.34), 0))
    for j in range(4):
        var k: int = (j + 1) % 4
        var out: Vector3 = (t[j] + t[k]) * 0.5
        out.y = 0.0
        b.quad(f[j], f[k], l0[k], l0[j], out + Vector3.DOWN, tint, 0.96)
        b.quad(l0[j], l0[k], t[k], t[j], out, lip)
        b.quad(t[j], t[k], it[k], it[j], Vector3.UP, lip, 1.2)
        b.quad(it[j], it[k], ib[k], ib[j], Vector3.UP * 0.5 - out, "trim", 0.9)
    b.face(ib, Vector3.UP, "void")


# ------------------------------------------------ right: extraction (metres) --
static func _scrubber(b: Variant) -> void:
    # Origin (10.725, 0, -5.85). Filter house carrying one fat flue.
    b.box(Vector3(0, 0.25, 0), Vector3(4.2, 0.50, 4.0), "hull_lo", 0.06, 0.4, "hull")
    b.box(Vector3(0, 2.35, 0), Vector3(3.6, 3.80, 3.4), "hull", 0.22, 0.36, "hull")
    b.push(Vector3(0, 2.35, 1.705))
    b.panel(Vector3.ZERO, Vector2(2.5, 2.7), 0.18, 0.12, "hull_hi", "dark", 0.2)
    b.louver(Vector3(0, 0, 0.05), Vector2(2.05, 2.2), 5, 0.16, "hull_lo")
    b.pop()
    b.push(Vector3(1.805, 2.35, 0), Vector3(0, PI * 0.5, 0))
    b.panel(Vector3.ZERO, Vector2(2.3, 2.5), 0.16, 0.10, "hull_hi", "hull_lo", 0.2)
    b.decal(Vector3(0, 0.72, 0.07), Vector2(1.2, 0.24), "caution")
    b.pop()
    b.lathe(Vector3.ZERO, [[1.45, 4.10], [1.10, 4.70, "hull_lo"], [1.10, 6.60, "hull"], [1.30, 6.68, "hull_lo"], [1.30, 7.10, "hull_lo"],
        [1.10, 7.18, "hull"], [1.10, 9.60, "hull"], [1.30, 9.68, "hull_lo"], [1.30, 10.05, "hull_lo"], [1.10, 10.12, "hull_lo"],
        [1.10, 11.40, "hull"], [1.36, 11.60, "hull_lo"], [1.36, 12.20, "hull_lo"], [1.05, 12.20, "hull"], [1.00, 11.40, "void"]], 12, "hull", false)
    b.tube([Vector3(-0.8, 8.3, 0), Vector3(-2.4, 8.3, -0.6), Vector3(-3.4, 7.6, -2.0), Vector3(-3.6, 6.4, -3.7)], 0.55, "hull_lo", 8)


static func _power(b: Variant) -> void:
    # Origin (10.01, 0, 3.25). Cabinet, operator shelf and one lamp post.
    b.box(Vector3(0, 0.16, 0), Vector3(2.5, 0.32, 2.1), "hull_lo", 0.05, 0.2)
    b.box(Vector3(0, 1.70, -0.1), Vector3(2.1, 2.90, 1.50), "hull", 0.14, 0.16, "hull_hi")
    b.panel(Vector3(-0.1, 2.10, 0.655), Vector2(1.5, 1.15), 0.12, 0.08, "hull_hi", "dark", 0.12)
    for i in range(3):
        b.decal(Vector3(-0.50 + 0.40 * float(i), 2.26, 0.690), Vector2(0.26, 0.34), ["cyan_lamp", "cyan_lamp", "amber_lamp"][i], 0.9)
    b.decal(Vector3(-0.1, 1.82, 0.690), Vector2(1.1, 0.10), "hull_hi")
    b.decal(Vector3(0, 0.86, 0.656), Vector2(1.5, 0.50), "hull_lo")
    b.push(Vector3(1.055, 1.6, -0.1), Vector3(0, PI * 0.5, 0))
    b.louver(Vector3.ZERO, Vector2(1.0, 1.7), 5, 0.10, "hull_lo")
    b.pop()
    b.girder(Vector3(0.55, 3.0, -0.4), Vector3(0.55, 7.7, -0.4), Vector2(0.34, 0.34), Vector2(0.26, 0.26), "hull_lo")
    b.tube([Vector3(0.55, 7.6, -0.4), Vector3(-0.4, 7.95, -0.45), Vector3(-2.1, 7.85, -0.52)], 0.15, "hull_lo", 6)
    b.box(Vector3(-2.47, 7.72, -0.52), Vector3(1.5, 0.40, 1.0), "hull", 0.12, 0.12, "hull_hi")
    b.push(Vector3(-2.47, 7.515, -0.52), Vector3(PI * 0.5, 0, 0))
    b.decal(Vector3.ZERO, Vector2(1.2, 0.72), "amber_lamp")
    b.pop()


# ------------------------------- middle distance: pipe bridge and tanks -----
static func _yard(b: Variant) -> void:
    for i in range(5):
        var x: float = -23.0 + 10.5 * float(i)
        for s in [-1.0, 1.0]:
            b.box(Vector3(x, 5.2, s * 1.4), Vector3(0.62, 10.4, 0.62), "hull_lo")
        b.box(Vector3(x, 10.3, 0), Vector3(0.8, 0.7, 4.0), "hull_lo")
        b.box(Vector3(x, 7.4, 0), Vector3(0.6, 0.5, 3.4), "hull_lo")
    for q in [[11.2, -0.9, 0.62, "hull_hi"], [11.0, 0.7, 0.44, "blue_hi"], [8.1, 0.0, 0.50, "hull"]]:
        b.tube([Vector3(-30, q[0], q[1]), Vector3(26, q[0], q[1])], q[2], q[3], 8, true)
    for i in range(3):
        var at := Vector3(-19.0 + 8.6 * float(i), 0, -7.0)
        var r: float = [3.6, 3.0, 3.6][i]
        var h: float = [13.5, 11.0, 15.0][i]
        b.lathe(at, [[r, 0], [r, h * 0.42, "hull"], [r * 1.05, h * 0.43, "hull_lo"], [r * 1.05, h * 0.47, "hull_lo"], [r, h * 0.48, "hull"],
            [r, h * 0.92, "hull_hi"], [r * 0.55, h, "hull_hi"], [r * 0.18, h * 1.02, "hull"]], 12, "hull")
    b.box(Vector3(20.0, 5.0, -5.0), Vector3(11.0, 10.0, 8.0), "hull", 0.4)
    for i in range(3):
        b.decal(Vector3(17.0 + 3.0 * float(i), 6.6, -0.98), Vector2(1.7, 1.0), "amber_lamp", 0.9)
