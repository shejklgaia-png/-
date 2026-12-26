extends RefCounted
## What the original yard lacked: work in progress in the garage, a mouth for
## scrap at the workbench, goods in the store, and salvage leaning on the
## walls. Every function works in the frame of its building, front +Z.
const Junk = preload("res://scrap_yard/scripts/sera_base_junk_geometry.gd")
const Heap = preload("res://tools/starter_yard/heap.gd")
const BULB := Vector3(-0.30, 2.55, 0.80)


# ---- garage ----------------------------------------------------------------
static func _on_roof(b: RefCounted, x: float, z: float, turn: float) -> void:
    # Bearing plane from the crests around the spot, not from one corrugation.
    var crest := func(cx: float, cz: float) -> Vector3:
        var best := Vector3(cx, -INF, cz)
        for i in range(6):
            var p: Vector3 = b.land(cx + 0.03 * float(i % 3 - 1), cz + 0.05 * float(i) - 0.125).origin
            if p.y > best.y:
                best = Vector3(cx, p.y, cz)
        return best
    var e: Vector3 = crest.call(x + 0.26, z)
    var w: Vector3 = crest.call(x - 0.26, z)
    var n: Vector3 = crest.call(x, z - 0.24)
    var s: Vector3 = crest.call(x, z + 0.24)
    var up: Vector3 = (s - n).cross(e - w).normalized()
    b.push_axis((e + w + n + s) * 0.25 + up * 0.01, up)
    b.push(Vector3.ZERO, Vector3(0, turn, 0))


static func _off(b: RefCounted) -> void:
    b.pop()
    b.pop()


# Weights against the wind: a tyre, two blocks, and one sheet torn loose.
static func garage_roof(b: RefCounted) -> void:
    _on_roof(b, 0.05, 0.30, 0.3)
    b.tyre(Vector3.ZERO, 0.42)
    _off(b)
    _on_roof(b, 1.42, 0.80, 0.5)
    b.box(Vector3(0, 0.13, 0), Vector3(0.52, 0.26, 0.28), "concrete", 0.0, 0.04)
    _off(b)
    _on_roof(b, -1.75, -0.70, -0.4)
    b.box(Vector3(0, 0.12, 0), Vector3(0.48, 0.24, 0.30), "concrete", 0.0, 0.05, "", 0.92)
    _off(b)
    _on_roof(b, 1.60, -1.45, 0.0)
    b.corrugated(Vector3(-0.45, 0.02, -0.50), Vector3(0.0, 0.0, 1.10), Vector3(0.95, 0.03, 0.0), "rust", 5, 0.05, 0.10, 0.42)
    _off(b)


# A leg cut from a wreck, laid on two blocks across the turntable, toe up,
# with its shin open. Low, so the bay behind it stays in view.
static func garage_leg(b: RefCounted) -> void:
    for x in [-0.42, -1.18]:
        b.box(Vector3(x, 0.32, 0.42), Vector3(0.20, 0.20, 0.86), "iron_dk", 0.0, 0.04)
    b.push(Vector3(0.10, 0.62, 0.42), Basis(Vector3(0, 0, -1), Vector3(-1, 0, 0), Vector3(0, 1, 0)).get_euler(), Vector3.ONE * 1.10)
    var toe: Array = [Vector2(-0.34, 0.0), Vector2(0.56, 0.0), Vector2(0.56, 0.12), Vector2(0.18, 0.30), Vector2(-0.24, 0.30), Vector2(-0.34, 0.16)]
    b.push(Vector3.ZERO, Vector3(0, -PI * 0.5, 0))
    b.prism(toe, -0.24, 0.24, "iron", "iron", 1.0, 0.05)
    b.pop()
    b.shaft(Vector3(-0.21, 0.36, 0.0), Vector3(0.21, 0.36, 0.0), 0.13, "rust", 8)
    var ring := func(y: float, x: float, z0: float, z1: float) -> Array:
        return [Vector3(-x, y, z1 - 0.06), Vector3(-x + 0.07, y, z1), Vector3(x - 0.07, y, z1), Vector3(x, y, z1 - 0.06), Vector3(x, y, z0), Vector3(-x, y, z0)]
    # Bare calf: two struts and a ram; one shin plate is off.
    b.box(Vector3(0, 0.72, -0.12), Vector3(0.34, 0.74, 0.16), "iron_dk")
    b.shaft(Vector3(-0.12, 0.38, 0.06), Vector3(-0.10, 1.12, 0.06), 0.055, "iron_hi", 7)
    b.shaft(Vector3(0.12, 0.38, 0.06), Vector3(0.10, 1.12, 0.06), 0.045, "rust", 7)
    b.push(Vector3(0.0, 0.80, 0.17), Vector3(0.06, 0.0, 0.0))
    b.loft([[Vector3(-0.10, -0.32, -0.10), Vector3(-0.10, -0.32, 0.04), Vector3(0.18, -0.32, 0.06), Vector3(0.25, -0.32, -0.10)], [Vector3(-0.10, 0.14, -0.12), Vector3(-0.10, 0.14, 0.09), Vector3(0.21, 0.14, 0.10), Vector3(0.30, 0.14, -0.12)], [Vector3(-0.02, 0.32, -0.10), Vector3(-0.02, 0.32, 0.05), Vector3(0.18, 0.32, 0.05), Vector3(0.24, 0.32, -0.10)]], "petrol", 1.0, true, true)
    b.pop()
    b.shaft(Vector3(-0.27, 1.18, 0.0), Vector3(0.27, 1.18, 0.0), 0.17, "iron_hi", 10)
    b.shaft(Vector3(-0.31, 1.18, 0.0), Vector3(0.31, 1.18, 0.0), 0.10, "rust", 8)
    b.loft([ring.call(1.28, 0.17, -0.15, 0.15), ring.call(1.40, 0.24, -0.20, 0.22), ring.call(1.64, 0.22, -0.18, 0.20)], "rust", 1.05, true, true, "iron_dk")
    b.lathe(Vector3(0, 1.64, 0), [[0.13, 0.0], [0.13, 0.12, "iron_hi"], [0.07, 0.16, "iron_hi"]], 8, "iron_hi", true)
    b.pop()
    # The plate that came off, and a tray of parts.
    b.push(Vector3(-0.62, 0.45, 0.96), Vector3(-0.42, 0.25, 0.0))
    b.box(Vector3.ZERO, Vector3(0.34, 0.50, 0.06), "petrol")
    b.pop()
    b.box(Vector3(0.78, 0.28, 0.98), Vector3(0.52, 0.12, 0.34), "iron_hi", 0.0, 0.04, "iron_dk")
    for i in range(3):
        b.shaft(Vector3(0.62 + 0.13 * float(i), 0.37, 0.90), Vector3(0.68 + 0.12 * float(i), 0.40, 1.08), 0.045, ["rust", "zinc", "ochre"][i], 6)


# Chain block on a beam between the arches, and a bare bulb on its cable.
static func garage_hoist(b: RefCounted) -> void:
    var top := Vector3(-0.42, 3.42, 0.34)
    b.girder(Vector3(-0.42, 3.50, -1.9), Vector3(-0.42, 3.50, 1.9), Vector2(0.16, 0.24), Vector2(0.16, 0.24), "rust", Vector3.UP, 0.08)
    b.box(top, Vector3(0.34, 0.26, 0.30), "ochre", 0.03, 0.05)
    b.shaft(top + Vector3(-0.22, 0, 0), top + Vector3(0.22, 0, 0), 0.12, "iron", 8)
    for i in range(11):
        var y: float = 3.24 - 0.17 * float(i)
        b.push(Vector3(-0.42, y, 0.34), Vector3(0, PI * 0.5 * float(i % 2), 0))
        b.box(Vector3.ZERO, Vector3(0.10, 0.15, 0.035), "iron_hi", 0.0, 0.0, "", 1.0, 0.0, true)
        b.pop()
    # Hook, and the sling round the leg.
    b.box(Vector3(-0.42, 1.36, 0.34), Vector3(0.16, 0.20, 0.10), "ochre", 0.0, 0.03)
    for x in [-0.22, -0.92]:
        b.tube([Vector3(-0.42, 1.30, 0.34), Vector3(x, 0.78, 0.42)], 0.028, "black", 4)
    b.tube([BULB + Vector3(0.10, 1.10, 0.05), BULB + Vector3(0.02, 0.55, 0.0), BULB + Vector3(0, 0.12, 0)], 0.022, "black", 4)
    b.lathe(BULB, [[0.24, 0.02], [0.10, 0.16, "rust"], [0.05, 0.20, "iron"]], 8, "rust", true)
    b.lathe(BULB + Vector3(0, -0.10, 0), [[0.04, 0.0], [0.09, 0.05, "bulb"], [0.08, 0.12, "bulb"]], 8, "bulb", true, true)


# Wreckage pushed against the two rear corners. Moves with the building.
static func garage_rubble(b: RefCounted) -> void:
    for row: Array in [[Vector3(-3.35, 0, -2.75), 2.5, 0.5, 21], [Vector3(-2.15, 0, -3.05), 1.9, -0.7, 9], [Vector3(3.75, 0, -2.70), 2.5, -0.4, 13], [Vector3(2.55, 0, -3.00), 1.8, 1.0, 27]]:
        b.push(row[0], Vector3(0, row[2], 0), Vector3(row[1], float(row[1]) * 1.2, float(row[1]) * 0.9))
        var g := Heap.new(b)
        Junk.scrap_heap(g, Vector3.ZERO, row[3], 5)
        b.pop()
    # Long stock leaning on the roof edge.
    b.shaft(Vector3(-4.0, 0.0, -2.75), Vector3(-2.55, 3.35, -2.45), 0.16, "iron", 8)
    b.shaft(Vector3(-3.1, 0.0, -3.2), Vector3(-2.25, 3.9, -2.50), 0.10, "rust", 7)
    b.girder(Vector3(4.35, 0.0, -2.9), Vector3(2.75, 3.10, -2.50), Vector2(0.20, 0.26), Vector2(0.18, 0.24), "iron", Vector3.BACK, 0.08)
    b.shaft(Vector3(3.55, 0.0, -3.3), Vector3(3.25, 3.05, -2.55), 0.13, "iron_dk", 8)
    b.corrugated(Vector3(-3.55, 1.95, -2.42), Vector3(1.15, 0.12, 0.0), Vector3(-0.05, -1.80, -0.62), "petrol", 5)
    b.corrugated(Vector3(2.35, 1.75, -2.42), Vector3(1.05, -0.10, 0.0), Vector3(0.10, -1.65, -0.55), "rust", 5)


# ---- workbench ---------------------------------------------------------------
# Funnel outside the left post: scrap goes in here and slides to the machine.
static func workshop_hopper(b: RefCounted) -> void:
    var c := Vector3(-1.52, 0.0, 0.22)
    var ring := func(y: float, h: float, cut: float, dx: float = 0.0) -> Array:
        var o: Vector3 = c + Vector3(dx, y, 0)
        return [o + Vector3(-h + cut, 0, h), o + Vector3(h - cut, 0, h), o + Vector3(h, 0, h - cut), o + Vector3(h, 0, -h + cut), o + Vector3(h - cut, 0, -h), o + Vector3(-h + cut, 0, -h), o + Vector3(-h, 0, -h + cut), o + Vector3(-h, 0, h - cut)]
    b.loft([ring.call(0.72, 0.22, 0.05, 0.10), ring.call(0.92, 0.24, 0.05, 0.06), ring.call(1.44, 0.50, 0.11)], "zinc", 0.92, true, false)
    b.loft([ring.call(1.40, 0.53, 0.12), ring.call(1.54, 0.53, 0.12)], "ochre", 1.0, false, false)
    var lip: Array = ring.call(1.54, 0.53, 0.12)
    var bore: Array = ring.call(1.54, 0.46, 0.10)
    var deep: Array = ring.call(1.26, 0.36, 0.08)
    for i in range(8):
        var k: int = (i + 1) % 8
        b.quad(lip[i], lip[k], bore[k], bore[i], Vector3.UP, "ochre", 1.1)
        b.quad(bore[i], bore[k], deep[k], deep[i], c + Vector3(0, 2.0, 0) - (bore[i] + bore[k]) * 0.5, "rust", 0.7)
    b.face(deep, Vector3.UP, "black")
    # Patch plate and round-head bolts on the front of the funnel.
    b.push(c + Vector3(0.05, 1.17, 0.375), Vector3(0.46, 0, 0.05))
    b.box(Vector3.ZERO, Vector3(0.44, 0.30, 0.04), "petrol")
    for p in [Vector2(-0.16, -0.09), Vector2(0.16, -0.09), Vector2(0.16, 0.09), Vector2(-0.16, 0.09)]:
        b.push_axis(Vector3(p.x, p.y, 0.02), Vector3.BACK)
        b.lathe(Vector3.ZERO, [[0.05, 0.0], [0.035, 0.03]], 6, "iron_hi", true)
        b.pop()
    b.pop()
    # Legs of two different kinds, on blocks.
    for row: Array in [[-0.36, 0.36, "rust", 0], [0.30, 0.38, "iron", 1], [-0.36, -0.36, "iron", 1], [0.30, -0.36, "petrol", 0]]:
        var foot := c + Vector3(float(row[0]) * 1.12, 0.10, float(row[1]) * 1.12)
        var head := c + Vector3(float(row[0]) * 0.92, 1.24, float(row[1]) * 0.92)
        if row[3] == 0:
            b.girder(foot, head, Vector2(0.10, 0.10), Vector2(0.10, 0.10), row[2], Vector3.BACK, 0.1)
        else:
            b.shaft(foot, head, 0.055, row[2], 7)
        b.box(foot - Vector3(0, 0.04, 0), Vector3(0.24, 0.14, 0.24), "concrete", 0.0, 0.04)
    # Chute through to the machine.
    b.girder(c + Vector3(0.14, 0.66, 0.0), Vector3(-0.50, 0.56, 0.12), Vector2(0.40, 0.34), Vector2(0.44, 0.30), "iron_hi", Vector3.UP, 0.06)
    # A heap of scrap above the rim.
    for row: Array in [[-0.16, 1.55, -0.08, 0.5, 0.3, 0.5, 0.42, 0.16, 0.30, "rust"], [0.18, 1.56, 0.10, -0.3, 0.8, -0.4, 0.36, 0.22, 0.24, "iron"], [0.02, 1.50, 0.24, 0.6, -0.4, 0.2, 0.44, 0.05, 0.34, "petrol"], [0.20, 1.52, -0.22, 0.2, 0.2, 0.6, 0.30, 0.20, 0.26, "iron_hi"]]:
        b.push(c + Vector3(row[0], row[1], row[2]), Vector3(row[3], row[4], row[5]))
        b.box(Vector3.ZERO, Vector3(row[6], row[7], row[8]), row[9], 0.0, 0.0, "", 1.0, 0.0, true)
        b.pop()
    b.shaft(c + Vector3(-0.30, 1.36, 0.16), c + Vector3(0.10, 2.06, -0.10), 0.055, "iron_hi", 7)
    b.shaft(c + Vector3(0.24, 1.36, 0.10), c + Vector3(-0.28, 1.86, -0.24), 0.075, "rust", 7)
    b.push(c + Vector3(-0.02, 1.68, -0.02), Vector3(0.9, 0.3, 0.2))
    b.gear(Vector3.ZERO, Vector3.UP, 0.20, 9, [2, 3], 0.07, "zinc")
    b.pop()
    # Drive: one big gear and its pinion, iron, worn.
    b.gear(Vector3(-0.66, 0.58, 0.84), Vector3.BACK, 0.29, 12, [4, 5], 0.09, "iron_hi")
    b.gear(Vector3(-0.98, 0.72, 0.85), Vector3.BACK, 0.13, 8, [], 0.09, "rust")
    b.shaft(Vector3(-0.66, 0.58, 0.40), Vector3(-0.66, 0.58, 0.86), 0.06, "iron", 7)
    # Catch box with sorted pieces.
    b.push(Vector3(0.62, 0.10, 1.02), Vector3(0, -0.12, 0))
    b.box(Vector3(0, 0.15, 0), Vector3(0.52, 0.30, 0.36), "petrol", 0.0, 0.0, "black", 0.92)
    for i in range(4):
        b.push(Vector3(-0.15 + 0.10 * float(i), 0.31 + 0.02 * float(i % 2), 0.02 * float(i % 3)), Vector3(0.3, float(i), 0.4))
        b.box(Vector3.ZERO, Vector3(0.14, 0.08, 0.18), ["ochre", "zinc", "rust", "zinc"][i], 0.0, 0.0, "", 1.0, 0.0, true)
        b.pop()
    b.pop()


# ---- store --------------------------------------------------------------------
static func store_roof(b: RefCounted) -> void:
    _on_roof(b, 0.30, -0.45, 0.2)
    b.tyre(Vector3.ZERO, 0.30)
    _off(b)
    _on_roof(b, -0.35, -0.80, 0.7)
    b.box(Vector3(0, 0.10, 0), Vector3(0.40, 0.20, 0.24), "concrete", 0.0, 0.04)
    _off(b)


# Unlike pieces, stacked as they came: crate, drum, sack, parts box.
static func store_stock(b: RefCounted) -> void:
    b.push(Vector3(-0.32, 0.52, 0.30), Vector3(0, 0.20, 0.0))
    b.box(Vector3.ZERO, Vector3(0.62, 0.54, 0.56), "ply", 0.0, 0.0, "", 1.0)
    for y in [-0.18, 0.18]:
        b.box(Vector3(0, y, 0.0), Vector3(0.66, 0.09, 0.60), "timber")
    b.pop()
    b.push(Vector3(-0.30, 0.96, 0.28), Vector3(0.05, -0.34, 0.07))
    b.box(Vector3.ZERO, Vector3(0.50, 0.32, 0.42), "zinc", 0.0, 0.0, "iron_hi")
    b.box(Vector3(0, 0.02, 0.21), Vector3(0.20, 0.08, 0.04), "rust")
    b.pop()
    b.lathe(Vector3(0.36, 0.24, 0.10), [[0.23, 0.0], [0.24, 0.03], [0.22, 0.06], [0.22, 0.30], [0.24, 0.33], [0.22, 0.36], [0.22, 0.62], [0.23, 0.66], [0.20, 0.66, "iron", 0.7]], 10, "rust", true)
    b.push(Vector3(0.30, 0.25, 0.68), Vector3(0, 0.5, 0.10))
    b.lathe(Vector3.ZERO, [[0.20, 0.0], [0.25, 0.09], [0.22, 0.24], [0.11, 0.34], [0.07, 0.38], [0.11, 0.44]], 8, "tarp", true)
    b.pop()
    b.push(Vector3(-0.16, 1.16, 0.34), Vector3(1.2, 0.3, 0.1))
    b.gear(Vector3.ZERO, Vector3.UP, 0.15, 8, [1], 0.07, "ochre")
    b.pop()


# ---- ground ---------------------------------------------------------------------
static func exit_ground(b: RefCounted) -> void:
    b.rubble(Vector3(-2.35, 0.0, 0.10), 0.62, 0.4, 2)
    b.push(Vector3(2.40, 0.0, -0.15), Vector3(0, 0.3, 0))
    b.tyre(Vector3.ZERO, 0.32)
    b.shaft(Vector3(-0.35, 0.06, 0.45), Vector3(0.65, 0.06, 0.20), 0.06, "rust", 7)
    b.pop()


# Sheets lying beside the workbench, and a hub.
static func offcuts(b: RefCounted) -> void:
    for j in range(3):
        b.push(Vector3(.05 * j, .045 + .075 * j, .05 * j), Vector3(0, .15 * j, 0))
        b.box(Vector3.ZERO, Vector3(1.05, .055, .62), ["ply", "timber", "ply_gold"][j])
        b.pop()
    b.corrugated(Vector3(-.40, .27, -.28), Vector3(.80, .02, .05), Vector3(.03, -.02, .55), "rust", 4, 0.04)
    b.push(Vector3(-.62, .0, .40), Vector3.ZERO)
    b.tyre(Vector3.ZERO, .24, "iron_dk")
    b.pop()
