extends RefCounted
## Wreckage around the starter base. Shapes are about one metre wide and are
## placed at 2-5x scale. Quiet greys: they are the backdrop, not the subject.
const Sculpt = preload("res://scripts/sera_worksite_sculpt.gd")


static func build(b: Sculpt, kind: String) -> bool:
    match kind:
        "wreck_hull": _hull(b)
        "wreck_crane": _crane(b)
        "wreck_press": _press(b)
        "wreck_wheel": _wheel(b)
        "wreck_skyline": _skyline(b)
        "exit_gate": _gate(b)
        "offcut_stock": _offcuts(b)
        _: return false
    return true


# Sliced fuselage, frames bare on one side, sunk in the mud.
static func _hull(b: Sculpt) -> void:
    b.push(Vector3(0, 0.10, 0), Vector3(0, 0, -0.16))
    b.push(Vector3(-0.62, 0.0, 0), Vector3(0, 0, -PI * 0.5))
    for i in range(4):
        var y: float = 0.02 + 0.36 * float(i)
        b.lathe(Vector3.ZERO, [[0.34, y], [0.40, y], [0.40, y + 0.06], [0.34, y + 0.06], [0.34, y]], 12, "hull_lo", false, false, -1.0, 1 if i < 3 else 3, 9)
    b.lathe(Vector3.ZERO, [[0.375, 0.02], [0.375, 0.76]], 12, "blue", false, false, -1.0, 4, 9)
    b.lathe(Vector3.ZERO, [[0.355, 0.76], [0.355, 0.02]], 12, "dark", false, false, -1.0, 4, 9)
    b.lathe(Vector3.ZERO, [[0.375, 0.76], [0.375, 1.10]], 12, "hull_lo", false, false, -1.0, 6, 9)
    b.pop()
    b.pop()
    b.push(Vector3(0.30, 0.05, 0.34), Vector3(0.2, 0.5, 0.1))
    b.box(Vector3.ZERO, Vector3(0.42, 0.07, 0.30), "wall_hi", 0.0, 0.05)
    b.pop()


# Broken jib crane: lattice boom, cab, dropped hook.
static func _crane(b: Sculpt) -> void:
    b.push(Vector3(-0.28, 0.0, 0), Vector3(0.0, 0.0, 0.10))
    b.box(Vector3(0, 0.13, 0), Vector3(0.44, 0.30, 0.36), "hull_lo", 0.03, 0.05, "", 0.86)
    b.box(Vector3(-0.02, 0.36, 0), Vector3(0.24, 0.20, 0.24), "blue", 0.02, 0.0, "", 0.9)
    b.pop()
    var a := Vector3(-0.16, 0.28, 0.0)
    var tip := Vector3(0.52, 0.92, 0.04)
    for s in [-1.0, 1.0]:
        b.girder(a + Vector3(0, 0, s * 0.08), tip + Vector3(0, 0, s * 0.05), Vector2(0.05, 0.06), Vector2(0.04, 0.05), "hull_lo")
        b.girder(a + Vector3(0.09, -0.12, s * 0.08), tip + Vector3(0.03, -0.09, s * 0.05), Vector2(0.05, 0.05), Vector2(0.04, 0.04), "blue")
    for i in range(5):
        var k: float = (float(i) + 0.4) / 5.0
        b.shaft(a.lerp(tip, k), (a + Vector3(0.09, -0.12, 0)).lerp(tip + Vector3(0.03, -0.09, 0), k + 0.10), 0.022, "hull_lo", 4, false)
    b.girder(tip, Vector3(0.70, 0.52, 0.10), Vector2(0.06, 0.07), Vector2(0.05, 0.05), "blue")
    b.shaft(tip + Vector3(-0.10, -0.12, 0), Vector3(0.38, 0.34, 0.02), 0.012, "trim", 4, false)
    b.lathe(Vector3(0.38, 0.22, 0.02), [[0.02, 0.0], [0.07, 0.03], [0.07, 0.11], [0.02, 0.14]], 6, "hull_lo", true)
    b.push(Vector3(0.36, 0.05, -0.14), Vector3(0, 0.6, 0.12))
    b.box(Vector3.ZERO, Vector3(0.46, 0.16, 0.26), "wall_hi", 0.02)
    b.pop()


# Baled scrap: flat-sided pressed blocks with torn sheet edges, and beams.
static func _press(b: Sculpt) -> void:
    for row: Array in [[-0.25, 0.16, 0.06, 0.42, 0.32, 0.12, "hull_lo", 0.80], [0.17, 0.14, 0.12, 0.36, 0.28, -0.30, "blue", 0.84], [-0.12, 0.44, 0.02, 0.38, 0.25, 0.42, "hull_lo", 0.92], [0.16, 0.13, -0.28, 0.40, 0.26, 0.2, "wall_hi", 0.9]]:
        var h: float = row[4]
        var w: float = row[3]
        b.push(Vector3(row[0], row[1], row[2]), Vector3(0.05, row[5], 0.06))
        for i in range(3):
            var y: float = h * (float(i) - 1.0) / 3.0
            var slip: float = [0.0, 0.03, -0.02][i]
            b.box(Vector3(slip, y, -slip), Vector3(w - 0.04 * float(i % 2), h / 3.0 - 0.012, w * [0.96, 0.88, 1.0][i]), row[6], 0.0, 0.0, "", float(row[7]) * [0.86, 1.0, 1.08][i])
        b.push(Vector3(w * 0.42, h * 0.28, w * 0.18), Vector3(0.3, 0.2, 0.7))
        b.box(Vector3.ZERO, Vector3(0.20, 0.025, 0.24), "hull_lo", 0.0, 0.0, "", 1.0, 0.0, true)
        b.pop()
        b.pop()
    for i in range(4):
        var z: float = -0.10 + 0.09 * float(i)
        b.girder(Vector3(0.16, 0.05 + 0.04 * float(i % 2), z + 0.06), Vector3(0.66 + 0.05 * float(i % 3), 0.42 + 0.05 * float(i % 2), z * 1.5), Vector2(0.06, 0.07), Vector2(0.06, 0.07), "hull_lo" if i % 2 == 0 else "blue", Vector3.UP, 0.1)


# Mill gear leaning on a heap, wheel lying in front.
static func _wheel(b: Sculpt) -> void:
    b.push(Vector3(-0.06, 0.34, -0.04), Vector3(PI * 0.5 - 0.42, 0.3, 0.0))
    b.lathe(Vector3.ZERO, [[0.36, 0.0], [0.36, 0.12], [0.27, 0.12, "hull_lo", 1.1], [0.25, 0.05, "dark"], [0.11, 0.05, "wall"], [0.11, 0.15, "blue"]], 14, "hull_lo", true, true)
    for i in range(10):
        var a: float = TAU * float(i) / 10.0
        b.push(Vector3(sin(a) * 0.40, 0.06, cos(a) * 0.40), Vector3(0, a, 0))
        b.box(Vector3.ZERO, Vector3(0.11, 0.11, 0.10), "hull_lo")
        b.pop()
    for i in range(3):
        var a: float = TAU * float(i) / 3.0
        b.girder(Vector3(sin(a) * 0.10, 0.07, cos(a) * 0.10), Vector3(sin(a) * 0.27, 0.07, cos(a) * 0.27), Vector2(0.07, 0.07), Vector2(0.06, 0.06), "blue")
    b.pop()
    b.lathe(Vector3(0.34, 0.0, 0.22), [[0.24, 0.0], [0.25, 0.11, "rubber", 1.4], [0.21, 0.16, "rubber", 1.8], [0.13, 0.15, "rubber", 1.4], [0.12, 0.04, "void"]], 10, "rubber", false)
    b.push(Vector3(-0.36, 0.09, 0.14), Vector3(0.1, 0.5, 0.1))
    b.box(Vector3.ZERO, Vector3(0.38, 0.22, 0.34), "wall_hi", 0.02, 0.04)
    b.pop()


# Far silhouettes in the rain: a leaning tower and the ribs of a carrier.
static func _skyline(b: Sculpt) -> void:
    b.push(Vector3(-5.6, -0.4, 0.0), Vector3(0, 0.3, -0.16))
    for s in [-1.0, 1.0]:
        for t in [-1.0, 1.0]:
            b.girder(Vector3(s * 0.85, 0, t * 0.85), Vector3(s * 0.42, 5.4, t * 0.42), Vector2(0.24, 0.24), Vector2(0.18, 0.18), "wall_hi")
    for y in [1.3, 2.7, 4.0]:
        b.box(Vector3(0, y, 0), Vector3(1.7 - y * 0.14, 0.18, 1.7 - y * 0.14), "wall_hi")
    b.box(Vector3(0, 5.6, 0), Vector3(1.6, 0.7, 1.6), "wall_hi", 0.1, 0.2)
    b.pop()
    for i in range(5):
        b.push(Vector3(2.0 + 1.25 * float(i), -0.6, -0.5 * float(i)), Vector3(PI * 0.5, 0.35, 0))
        var r: float = 3.3 - 0.32 * absf(float(i) - 1.5)
        b.lathe(Vector3.ZERO, [[r - 0.32, 0.0], [r, 0.0], [r, 0.30], [r - 0.32, 0.30], [r - 0.32, 0.0]], 14, "wall_hi", false, false, -1.0, 4 + i % 2, 11 if i != 3 else 8)
        b.pop()
    # Broken fuselage side below the ribs: a sloping, torn edge, not a slab.
    var torn: Array = [Vector2(1.6, -0.6), Vector2(1.6, 0.5), Vector2(2.7, 0.9), Vector2(3.3, 0.45), Vector2(4.4, 0.75), Vector2(5.2, 0.15), Vector2(6.4, 0.35), Vector2(7.2, -0.6)]
    b.push(Vector3(0, 0, -1.4))
    b.prism(torn, -0.2, 0.2, "wall_hi")
    b.pop()


# Way out to the wasteland: two unequal posts and a crossbeam cut from a wing.
static func _gate(b: Sculpt) -> void:
    for s in [-1.0, 1.0]:
        b.push(Vector3(s * 1.55, 0, 0), Vector3(0, 0, -s * 0.03))
        b.box(Vector3(0, 0.13, 0), Vector3(0.70, 0.30, 0.70), "stone_lo", 0.06, 0.12, "", 0.74)
        b.girder(Vector3(0, 0.2, 0), Vector3(0, 2.05, 0), Vector2(0.28, 0.28), Vector2(0.24, 0.24), "hull_lo", Vector3.BACK)
        b.box(Vector3(0, 0.86, 0), Vector3(0.36, 0.18, 0.36), "joint", 0.0, 0.0, "", 0.92)
        b.box(Vector3(0, 1.46, 0.16), Vector3(0.18, 0.34, 0.12), "trim")
        b.box(Vector3(0, 1.46, 0.215), Vector3(0.11, 0.24, 0.04), "amber_lamp")
        b.pop()
    var wing: Array = [Vector2(-2.10, 2.02), Vector2(1.95, 2.10), Vector2(2.20, 2.24), Vector2(1.90, 2.44), Vector2(-1.80, 2.40), Vector2(-2.10, 2.30)]
    b.prism(wing, -0.16, 0.16, "hull_lo", "hull", 0.96, 0.03)
    b.stripe(Vector2(-1.6, 0.0), Vector2(1.6, 0.0), 0.10, "hull_hi", 2.436, 0.9)
    b.push(Vector3(0.0, 2.22, 0.17))
    for i in range(3):
        var x: float = -0.34 + 0.34 * float(i)
        b.face([Vector3(x - 0.12, 0.13, 0), Vector3(x, 0.13, 0), Vector3(x + 0.10, 0.0, 0), Vector3(x - 0.02, 0.0, 0)], Vector3.BACK, "joint", 1.1)
        b.face([Vector3(x - 0.12, -0.13, 0), Vector3(x, -0.13, 0), Vector3(x + 0.10, 0.0, 0), Vector3(x - 0.02, 0.0, 0)], Vector3.BACK, "joint", 1.1)
    b.pop()


static func _offcuts(b: Sculpt) -> void:
    # Three sheets leaning in a low cradle.
    b.box(Vector3(0, 0.08, 0), Vector3(1.10, 0.18, 0.60), "hull_lo", 0.0, 0.06)
    for i in range(3):
        b.push(Vector3(-0.05 + 0.06 * float(i), 0.52, -0.16 + 0.15 * float(i)), Vector3(-0.24, 0.05 * float(i), 0.05 * float(1 - i)))
        b.box(Vector3.ZERO, Vector3(0.96 - 0.16 * float(i), 0.80 - 0.14 * float(i), 0.06), ["hull_lo", "hull", "steel"][i], 0.0, 0.0, "hull_hi", 0.92)
        b.pop()
