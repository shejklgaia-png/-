extends RefCounted
## Shared freight family of all worksites: tracked carrier, transport case,
## overhead crane on two cantilever columns, and the operator terminal.
const BOX := Vector3(2.78, 1.55, 3.50)
const CASES: Array = [["hull_hi", "hull_lo"], ["hull", "bone"], ["hull_lo", "hull_hi"], ["crate", "joint"]]


static func build(b: Variant, kind: String, parameters: Variant) -> bool:
    match kind:
        "carrier": _carrier(b)
        "case_open": _case(b, "hull", "joint", false, false)
        "case_gate_body": _case(b, "hull", "joint", false, true)
        "case_gate": _case_gate(b)
        "case_closed": _case(b, CASES[int(parameters) % CASES.size()][0], CASES[int(parameters) % CASES.size()][1], true, false)
        "crane": _crane(b, parameters)
        "trolley": _trolley(b, false)
        "ram": _ram(b)
        "sleeve": _sleeve(b)
        "crossbar": _crossbar(b)
        "jaw": _jaw(b)
        "raw_material": _raw_material(b)
        "terminal": _terminal(b)
        _: return false
    return true


# Deck height 1.17, 2.9 wide, 3.9 long, drives towards local +Z.
static func _carrier(b: Variant) -> void:
    b.box(Vector3(0, 0.92, 0), Vector3(2.60, 0.40, 3.80), "hull", 0.05, 0.36, "hull_lo")
    b.box(Vector3(0, 0.52, 0), Vector3(1.50, 0.50, 3.40), "dark")
    for s in [-1.0, 1.0]:
        b.push(Vector3(s * 1.08, 0, 0), Vector3(0, PI * 0.5, 0))
        # Track pod: one rounded crawler loop with a side frame.
        b.prism([Vector2(-1.45, 0.0), Vector2(1.45, 0.0), Vector2(1.86, 0.34), Vector2(1.86, 0.52), Vector2(1.50, 0.80),
            Vector2(-1.50, 0.80), Vector2(-1.86, 0.52), Vector2(-1.86, 0.34)], -0.37, 0.37, "rubber", "rubber", 1.0, 0.0)
        b.pop()
        b.push(Vector3(s * 1.452, 0, 0), Vector3(0, s * PI * 0.5, 0))
        b.panel(Vector3(0, 0.42, 0), Vector2(2.7, 0.44), 0.09, 0.05, "hull_lo", "dark", 0.18)
        for x in [-1.02, -0.34, 0.34, 1.02]:
            b.push(Vector3(x, 0.40, 0.03), Vector3(PI * 0.5, 0, 0))
            b.lathe(Vector3.ZERO, [[0.17, 0], [0.17, 0.05, "steel"]], 8, "steel")
            b.pop()
        b.pop()
        b.box(Vector3(s * 1.20, 1.03, 0), Vector3(0.24, 0.28, 3.4), "joint", 0.04)
        b.decal(Vector3(s * 0.88, 0.92, 1.905), Vector2(0.42, 0.18), "white_lamp")
        b.push(Vector3(s * 0.88, 0.92, -1.905), Vector3(0, PI, 0))
        b.decal(Vector3.ZERO, Vector2(0.42, 0.16), "red_lamp")
        b.pop()
    b.push(Vector3(0, 0.78, 1.90))
    b.panel(Vector3.ZERO, Vector2(0.92, 0.42), 0.09, 0.10, "hull_hi", "dark", 0.10)
    b.decal(Vector3(0, 0, 0.03), Vector2(0.46, 0.12), "cyan_lamp")
    b.pop()


# 2.78 x 1.55 x 3.50 on y=0. Ribs and labels are part of the shell, so a
# full rack stays a colour pattern and not a grid of ink.
static func _case(b: Variant, body: String, cap: String, closed: bool, gate: bool) -> void:
    var hx: float = BOX.x * 0.5
    var hz: float = BOX.z * 0.5
    b.box(Vector3(0, 0.05, 0), Vector3(BOX.x - 0.04, 0.10, BOX.z - 0.04), "hull_lo", 0.0, 0.0, "dark", 1.0, 0.0, true)
    for s in [-1.0, 1.0]:
        b.box(Vector3(s * (hx - 0.05), 0.80, 0), Vector3(0.10, 1.46, BOX.z), body)
        if not (gate and s < 0.0):
            b.box(Vector3(0, 0.80, s * (hz - 0.05)), Vector3(BOX.x - 0.20, 1.46, 0.10), body)
        b.push(Vector3(s * (hx + 0.002), 0, 0), Vector3(0, s * PI * 0.5, 0))
        for x in [-1.12, 0.0, 1.12]:
            b.box(Vector3(x, 0.78, 0.005), Vector3(0.34, 1.16, 0.05), body, 0.0, 0.0, "", 1.22)
        b.pop()
        for z in [-1.0, 1.0]:
            b.box(Vector3(s * (hx - 0.10), 0.78, z * (hz - 0.10)), Vector3(0.22, 1.54, 0.22), cap)
        b.box(Vector3(s * (hx - 0.08), 1.49, 0), Vector3(0.18, 0.13, BOX.z), cap)
        if gate and s < 0.0:
            continue
        b.box(Vector3(0, 1.49, s * (hz - 0.08)), Vector3(BOX.x - 0.3, 0.13, 0.18), cap)
        b.push(Vector3(0, 0, s * (hz + 0.003)), Vector3(0, 0.0 if s > 0.0 else PI, 0))
        for x in [-0.78, 0.78]:
            b.decal(Vector3(x, 0.78, 0), Vector2(0.46, 1.10), body, 1.22)
        b.decal(Vector3(0, 0.88, 0.004), Vector2(0.86, 0.60), "dark")
        b.decal(Vector3(0, 0.98, 0.008), Vector2(0.60, 0.16), "cyan_lamp" if not closed else "bone")
        b.decal(Vector3(0, 0.74, 0.008), Vector2(0.60, 0.08), cap)
        b.pop()
    if closed:
        b.box(Vector3(0, 1.63, 0), Vector3(BOX.x, 0.16, BOX.z), body, 0.05, 0.10, "", 1.18)
        for z in [-1.0, 1.0]:
            b.box(Vector3(0, 1.70, z), Vector3(2.2, 0.08, 0.30), cap)


static func _case_gate(b: Variant) -> void:
    b.box(Vector3(0, 0.66, 0), Vector3(2.52, 1.32, 0.10), "hull", 0.0, 0.0, "", 1.0, 0.0, true)
    b.box(Vector3(0, 1.28, 0), Vector3(2.56, 0.14, 0.16), "joint", 0.0, 0.0, "", 1.0, 0.0, true)
    b.shaft(Vector3(-1.28, 0, 0), Vector3(1.28, 0, 0), 0.09, "joint", 6)


# p = [rail_x, z_start, z_end, trolley_height, side(+-1), [post z...], [floor y...]]
# One box girder over the trolley, carried by columns on ONE side only.
static func _crane(b: Variant, p: Array) -> void:
    var x: float = p[0]
    var z0: float = minf(p[1], p[2])
    var z1: float = maxf(p[1], p[2])
    var h: float = p[3]
    var side: float = p[4]
    var y0: float = h + 0.42
    var y1: float = h + 1.32
    var mid: float = (z0 + z1) * 0.5
    b.box(Vector3(x, (y0 + y1) * 0.5, mid), Vector3(0.62, y1 - y0, z1 - z0), "hull_lo", 0.0, 0.0, "hull_lo", 1.0, 0.0, true)
    b.box(Vector3(x, y0 + 0.07, mid), Vector3(1.10, 0.16, z1 - z0), "steel", 0.0, 0.0, "", 1.0, 0.0, true)
    b.box(Vector3(x, y1 - 0.05, mid), Vector3(0.94, 0.16, z1 - z0 + 0.1), "hull", 0.0, 0.0, "", 1.0, 0.0, true)
    for s in [-1.0, 1.0]:
        b.push(Vector3(x + s * 0.313, (y0 + y1) * 0.5, mid), Vector3(0, s * PI * 0.5, 0))
        # Steel web with one thin safety line: cranes serve, machines lead.
        b.decal(Vector3(0, 0.05, 0), Vector2(z1 - z0 - 0.5, 0.17), "crane")
        b.pop()
    for z in [z0, z1]:
        b.box(Vector3(x, (y0 + y1) * 0.5, z), Vector3(1.10, 1.04, 0.42), "hull_lo", 0.0, 0.0, "hull", 1.0, 0.0, true)
        if z == z1:
            b.push(Vector3(x, (y0 + y1) * 0.5, z + 0.214))
            b.hazard(Vector3.ZERO, Vector2(0.86, 0.50), 4, "caution", "dark")
            b.pop()
    for i in range((p[5] as Array).size()):
        var z: float = p[5][i]
        var floor_y: float = p[6][i]
        var foot := Vector3(x + side * 2.6, floor_y, z)
        b.box(foot + Vector3(0, 0.30, 0), Vector3(1.02, 0.60, 1.02), "hull_lo", 0.07, 0.16, "hull")
        b.box(foot + Vector3(0, 0.84, 0), Vector3(0.82, 0.48, 0.82), "caution", 0.0, 0.12)
        b.girder(foot + Vector3(0, 1.05, 0), Vector3(foot.x, y1 + 0.62, z), Vector2(0.62, 0.70), Vector2(0.50, 0.60), "hull_lo", Vector3.RIGHT, 0.20, "trim")
        # Cantilever arm tapers towards the rail and grips the top flange.
        b.girder(Vector3(foot.x + side * 0.30, y1 + 0.34, z), Vector3(x - side * 0.42, y1 + 0.24, z), Vector2(0.62, 0.86), Vector2(0.54, 0.44), "hull_lo", Vector3.UP, 0.22, "trim")
        b.girder(Vector3(foot.x, y1 - 1.6, z), Vector3(x + side * 1.10, y1 + 0.02, z), Vector2(0.34, 0.40), Vector2(0.30, 0.34), "hull_lo")
        if (p[5] as Array).size() == 1:
            # A lone column carries the beam through a long saddle.
            b.box(Vector3(x, y1 + 0.20, z), Vector3(0.80, 0.34, 3.4), "hull_lo", 0.06, 0.0, "hull")


static func _trolley(b: Variant, _wide: bool) -> void:
    b.box(Vector3(0, 0.04, 0), Vector3(1.10, 0.62, 1.16), "hull", 0.0, 0.0, "hull_hi", 1.0, 0.0, true)
    for s in [-1.0, 1.0]:
        b.box(Vector3(s * 0.66, 0.34, 0), Vector3(0.18, 0.80, 0.96), "hull_lo", 0.0, 0.0, "hull", 1.0, 0.0, true)
        b.push(Vector3(0, 0.04, s * 0.584), Vector3(0, 0.0 if s > 0.0 else PI, 0))
        b.decal(Vector3.ZERO, Vector2(0.66, 0.24), "dark")
        b.decal(Vector3(0, 0, 0.004), Vector2(0.44, 0.10), "cyan_lamp")
        b.pop()


static func _ram(b: Variant) -> void:
    # Unit length, scaled along Y: therefore no detail along its axis.
    b.box(Vector3(0, -0.5, 0), Vector3(0.30, 1.0, 0.30), "steel", 0.0, 0.05, "", 1.0, 0.0, true)


static func _sleeve(b: Variant) -> void:
    b.box(Vector3(0, -0.40, 0), Vector3(0.52, 0.60, 0.52), "hull_lo", 0.0, 0.08, "", 1.0, 0.0, true)
    b.box(Vector3(0, -0.66, 0), Vector3(0.60, 0.14, 0.60), "joint", 0.0, 0.08, "", 1.0, 0.0, true)


static func _crossbar(b: Variant) -> void:
    b.box(Vector3(0, 0.17, 0), Vector3(0.95, 0.26, 0.50), "joint", 0.04, 0.0, "", 1.0, 0.0, true)
    b.box(Vector3(0, 0.03, 0), Vector3(0.70, 0.06, 0.40), "dark", 0.0, 0.0, "", 1.0, 0.0, true)


static func _jaw(b: Variant) -> void:
    b.box(Vector3(0, 0.25, 0), Vector3(0.16, 0.48, 0.52), "hull_lo", 0.0, 0.0, "hull", 1.0, 0.0, true)
    b.box(Vector3(0, 0.035, 0), Vector3(0.26, 0.07, 0.52), "steel", 0.0, 0.0, "", 1.0, 0.0, true)


static func _raw_material(b: Variant) -> void:
    # Baled feedstock, 0.62 high under the magnet.
    b.box(Vector3(0, 0.29, 0), Vector3(1.40, 0.58, 1.10), "crate", 0.08, 0.16, "", 1.0, 0.0, true)
    for x in [-0.38, 0.38]:
        b.box(Vector3(x, 0.30, 0), Vector3(0.16, 0.62, 1.14), "joint", 0.0, 0.0, "", 1.0, 0.0, true)
    b.box(Vector3(0, 0.605, 0), Vector3(0.40, 0.03, 0.50), "blue_hi")


# Same envelope as before: dock planning uses 1.15 x 1.55 x 0.95.
static func _terminal(b: Variant) -> void:
    b.box(Vector3(0, 0.10, 0), Vector3(1.15, 0.20, 0.95), "hull_lo", 0.04, 0.16, "hull")
    b.push(Vector3.ZERO, Vector3(0, -PI * 0.5, 0))
    b.prism([Vector2(-0.30, 0.18), Vector2(0.24, 0.18), Vector2(0.16, 0.86), Vector2(0.10, 0.98), Vector2(-0.20, 0.98)], -0.30, 0.30, "hull_lo", "trim", 1.0, 0.0)
    b.pop()
    b.box(Vector3(0, 1.23, -0.02), Vector3(1.18, 0.66, 0.30), "hull", 0.05, 0.05, "hull_hi")
    b.push(Vector3(0, 1.23, 0.132))
    b.panel(Vector3.ZERO, Vector2(1.10, 0.60), 0.065, 0.075, "bone", "void", 0.05)
    b.pop()
    b.push(Vector3(0, 0.95, 0.30), Vector3(0.22, 0, 0))
    b.box(Vector3.ZERO, Vector3(1.10, 0.09, 0.42), "hull_lo", 0.02, 0.0, "hull", 1.0, 0.0, true)
    b.quad(Vector3(-0.40, 0.048, 0.13), Vector3(0.12, 0.048, 0.13), Vector3(0.12, 0.048, -0.13), Vector3(-0.40, 0.048, -0.13), Vector3.UP, "dark")
    b.quad(Vector3(0.24, 0.049, 0.10), Vector3(0.42, 0.049, 0.10), Vector3(0.42, 0.049, -0.10), Vector3(0.24, 0.049, -0.10), Vector3.UP, "amber_lamp")
    b.pop()
    b.box(Vector3(0.50, 1.62, -0.06), Vector3(0.10, 0.14, 0.10), "cyan_lamp")
