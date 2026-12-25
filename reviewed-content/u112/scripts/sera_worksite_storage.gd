extends RefCounted
## Storage worksite: a gold-beamed wall of colour-coded cases, one bright
## yellow stacker in front of it and warm loading light. Final metres.


static func build(b: Variant, kind: String) -> bool:
    match kind:
        "st_deck": _deck(b)
        "st_rack": _rack(b)
        "st_roof": _roof(b)
        "st_towers": _towers(b)
        "st_rail": _rail(b)
        "st_mast": _mast(b)
        "st_carriage": _carriage(b)
        "st_fork": _fork(b)
        "st_station": _station(b)
        "st_yard": _yard(b)
        _: return false
    return true


static func _deck(b: Variant) -> void:
    b.deck(Vector2(-0.4, 2.5), Vector2(30.0, 25.0), 6, 5, 0.32, 3)
    for x in [5.3, -10.0]:
        b.push(Vector3(x, 0, 15.0), Vector3(0, PI * 0.5, 0))
        b.prism([Vector2(0, 0), Vector2(-2.1, -0.31), Vector2(0, -0.31)], -2.5, 2.5, "hull_lo", "groove")
        b.pop()
    # Stacker corridor: the only zone CRATE never enters.
    for z in [-1.7, 3.3]:
        b.kerb(Vector3(0, 0.014, z), 21.4, 0.42, 34)
    for x in [-9.0, 8.8]:
        for s in [-1.0, 1.0]:
            b.stripe(Vector2(x + s * 1.95, 10.2), Vector2(x + s * 1.95, 14.4), 0.18, "mark", 0.012, 0.8)


# Six bays x four levels. Post pitch 3.10, clear bay 2.86, beam underside
# never enters the fork or cargo envelope.
static func _rack(b: Variant) -> void:
    # Quiet corrugated back with a lit upper edge per level.
    b.box(Vector3(0, 6.3, -7.62), Vector3(19.0, 12.6, 0.16), "wall")
    for i in range(24):
        b.box(Vector3(-8.91 + 0.775 * float(i), 6.3, -7.50), Vector3(0.34, 12.4, 0.10), "wall_hi", 0.0, 0.0, "", 0.85)
    # Outer face: ribs and two girts, seen once the player orbits behind it.
    for i in range(9):
        b.box(Vector3(-9.2 + 2.30 * float(i), 6.3, -7.79), Vector3(0.34, 12.4, 0.18), "hull_lo", 0.0, 0.0, "hull")
    for y in [3.2, 9.4]:
        b.box(Vector3(0, y, -7.80), Vector3(18.9, 0.42, 0.20), "hull", 0.0)
    b.box(Vector3(0, 0.45, -7.80), Vector3(18.9, 0.70, 0.22), "crane", 0.0)
    for s in [-1.0, 1.0]:
        # Closed end walls make the rack one object at any angle.
        b.box(Vector3(s * 9.52, 6.4, -5.45), Vector3(0.24, 12.8, 4.30), "hull_lo", 0.0, 0.0, "hull")
        b.box(Vector3(s * 9.56, 6.4, -3.34), Vector3(0.52, 12.8, 0.30), "hull", 0.0)
        b.push(Vector3(s * 9.645, 6.4, -5.45), Vector3(0, s * PI * 0.5, 0))
        for y in [-4.4, -1.5, 1.5, 4.4]:
            b.decal(Vector3(0, y, 0), Vector2(3.2, 2.2), "wall_hi")
        b.pop()
    for i in range(7):
        var x: float = -9.3 + 3.10 * float(i)
        b.box(Vector3(x, 6.25, -3.60), Vector3(0.24, 12.5, 0.36), "hull_lo")
        b.box(Vector3(x, 6.25, -7.20), Vector3(0.24, 12.5, 0.30), "hull_lo")
        b.box(Vector3(x, 0.15, -3.60), Vector3(0.24, 0.30, 0.70), "hull_lo")
    for level in range(4):
        var y: float = 0.65 + 2.85 * float(level)
        b.box(Vector3(0, y - 0.20, -3.44), Vector3(18.7, 0.36, 0.20), "hull_hi", 0.0)
        # Warm strip under each beam lights the case below it.
        b.decal(Vector3(0, y - 0.335, -3.335), Vector2(18.2, 0.09), "amber_lamp")
        b.box(Vector3(0, y - 0.20, -7.2), Vector3(18.6, 0.30, 0.20), "hull_lo")
        # Stepped warm wash of the strip above, painted on the back sheet.
        for q in [[1.96, 0.62, "glow_hi"], [1.40, 0.50, "glow_lo"]]:
            b.box(Vector3(0, y + float(q[0]) + 0.12, -7.44), Vector3(18.5, float(q[1]), 0.05), q[2])
        for col in range(6):
            var c: float = -7.75 + 3.10 * float(col)
            for s in [-1.0, 1.0]:
                b.box(Vector3(c + s * 1.18, y, -5.4), Vector3(0.30, 0.24, 3.65), "hull_lo", 0.0, 0.0, "hull")
    b.box(Vector3(0, 12.42, -3.44), Vector3(18.7, 0.30, 0.24), "hull")
    b.box(Vector3(0, 12.60, -5.5), Vector3(19.2, 0.20, 4.3), "hull_lo")
    # Bay column numbers would repeat noise; only level tags on the left post.
    for level in range(3):
        b.digits(Vector3(-9.56, 1.75 + 2.85 * float(level), -3.185), 0.86, str(level + 1), "void")


static func _roof(b: Variant) -> void:
    # Single pitch, ends at z=-0.45 before the stacker's top rail.
    b.push(Vector3(0, 13.35, -4.4), Vector3(-0.10, 0, 0))
    b.box(Vector3(0, 0.22, 0), Vector3(21.6, 0.40, 7.7), "hull_lo", 0.0, 0.0, "hull", 1.0, 0.0, true)
    b.box(Vector3(0, 0.20, 3.90), Vector3(21.8, 0.62, 0.22), "hull", 0.0, 0.0, "", 1.0, 0.0, true)
    for i in range(6):
        b.box(Vector3(-9.0 + 3.6 * float(i), 0.46, 0), Vector3(0.22, 0.14, 7.5), "hull_lo")
    b.pop()
    for s in [-1.0, 1.0]:
        for z in [-7.4, -3.2]:
            b.box(Vector3(s * 9.55, 13.0, z), Vector3(0.36, 1.0, 0.36), "hull_lo")


static func _towers(b: Variant) -> void:
    # Two light masts frame the yard instead of a portal.
    for s in [-1.0, 1.0]:
        var x: float = s * 13.6 - 0.4
        b.box(Vector3(x, 0.45, -8.4), Vector3(1.6, 0.90, 1.6), "hull_lo", 0.08, 0.24, "hull")
        b.girder(Vector3(x, 0.8, -8.4), Vector3(x, 10.4, -8.4), Vector2(0.80, 0.80), Vector2(0.52, 0.52), "hull", Vector3.BACK, 0.24, "hull_lo")
        b.push(Vector3(x + s * 0.9, 10.9, -8.1), Vector3(0.24, -s * 0.30, 0))
        b.box(Vector3.ZERO, Vector3(2.7, 1.5, 0.46), "hull_lo", 0.0, 0.0, "", 1.0, 0.0, true)
        for i in range(2):
            for j in range(2):
                b.decal(Vector3(-0.64 + 1.28 * float(i), -0.35 + 0.70 * float(j), 0.235), Vector2(1.08, 0.54), "amber_lamp", 1.0)
        b.pop()
        b.box(Vector3(x, 2.1, -7.86), Vector3(0.9, 1.4, 0.44), "hull", 0.06, 0.0, "hull_hi")
        b.decal(Vector3(x, 2.3, -7.635), Vector2(0.5, 0.32), "cyan_lamp")


static func _rail(b: Variant) -> void:
    # aisle z = 0.8
    var z: float = 0.8
    for s in [-0.62, 0.62]:
        b.box(Vector3(0, 0.08, z + s), Vector3(25.0, 0.16, 0.18), "steel")
    b.box(Vector3(0, 12.94, z), Vector3(25.0, 0.44, 0.44), "hull_lo", 0.0, 0.0, "hull", 1.0, 0.0, true)
    for s in [-1.0, 1.0]:
        b.box(Vector3(s * 12.5, 6.4, z), Vector3(0.42, 12.8, 0.52), "hull_lo")
        b.box(Vector3(s * 12.5, 0.30, z), Vector3(1.0, 0.60, 1.5), "hull_lo", 0.06, 0.0, "hull")
        b.box(Vector3(s * 12.05, 0.42, z), Vector3(0.36, 0.44, 0.9), "caution")


static func _mast(b: Variant) -> void:
    for s in [-1.0, 1.0]:
        b.box(Vector3(s * 1.76, 6.25, 0), Vector3(0.38, 12.0, 0.52), "mast", 0.0)
        b.push(Vector3(s * 1.76, 6.4, 0.265))
        b.decal(Vector3.ZERO, Vector2(0.16, 11.2), "dark")
        b.pop()
    b.box(Vector3(0, 0.42, 0), Vector3(4.3, 0.52, 1.50), "mast", 0.08, 0.16)
    b.push(Vector3(0, 0.42, 0.755))
    b.hazard(Vector3.ZERO, Vector2(3.6, 0.28), 9, "dark", "mast")
    b.pop()
    b.box(Vector3(0, 12.42, 0), Vector3(3.9, 0.50, 0.60), "mast", 0.0, 0.0, "", 1.0, 0.0, true)
    b.box(Vector3(2.35, 1.62, 0), Vector3(0.80, 1.90, 0.95), "hull_lo", 0.08, 0.0, "hull")
    b.decal(Vector3(2.35, 1.95, 0.480), Vector2(0.44, 0.34), "cyan_lamp")
    for s in [-1.34, 1.34]:
        b.shaft(Vector3(s, 0.20, -0.86), Vector3(s, 0.20, 0.86), 0.20, "hull_lo", 8)


static func _carriage(b: Variant) -> void:
    b.box(Vector3(0, -0.18, 0), Vector3(3.10, 0.30, 1.50), "hull_lo", 0.0, 0.0, "hull", 1.0, 0.0, true)
    for s in [-1.0, 1.0]:
        b.box(Vector3(s * 1.76, 0.10, 0), Vector3(0.62, 0.96, 0.86), "hull_lo", 0.06, 0.0, "hull", 1.0, 0.0, true)
        b.decal(Vector3(s * 1.76, 0.24, 0.434), Vector2(0.36, 0.18), "cyan_lamp")


static func _fork(b: Variant) -> void:
    for x in [-0.85, 0.85]:
        b.box(Vector3(x, -0.06, 0), Vector3(0.26, 0.12, 3.60), "steel", 0.0, 0.0, "", 1.0, 0.0, true)


static func _station(b: Variant) -> void:
    # Hand-over table: two pedestals, open channel for the fork.
    for s in [-1.0, 1.0]:
        b.box(Vector3(s * 1.24, 0.46, 0), Vector3(0.50, 0.92, 3.80), "hull_lo", 0.0, 0.0, "", 1.0, 0.03)
        b.box(Vector3(s * 1.20, 1.00, 0), Vector3(0.42, 0.20, 3.86), "mast", 0.0)
        b.push(Vector3(s * 1.494, 0.48, 0), Vector3(0, s * PI * 0.5, 0))
        for z in [-1.1, 0.0, 1.1]:
            b.decal(Vector3(z, 0, 0), Vector2(0.82, 0.46), "dark")
        b.pop()
        b.decal(Vector3(s * 1.24, 0.52, 1.906), Vector2(0.30, 0.44), "cyan_lamp")
    b.box(Vector3(0, 0.14, 0), Vector3(2.2, 0.28, 3.4), "dark")


# Middle distance: stacked cases of the same family and a yard crane.
static func _yard(b: Variant) -> void:
    var tints: Array = ["olive", "blue", "rust", "crate", "olive", "rust", "crate", "blue"]
    var rows: Array = [[-27.0, 3], [-20.4, 4], [-13.8, 2], [13.8, 3], [20.4, 4], [27.0, 2]]
    var n: int = 0
    for row in rows:
        for level in range(int(row[1])):
            var at := Vector3(float(row[0]) + (0.25 if level % 2 == 1 else 0.0), 1.45 + 2.9 * float(level), -1.0 if n % 3 == 0 else 0.0)
            b.box(at, Vector3(6.1, 2.75, 3.0), tints[n % tints.size()], 0.0, 0.0, "", 0.9)
            for i in range(5):
                b.box(at + Vector3(-2.3 + 1.15 * float(i), 0, 1.52), Vector3(0.42, 2.3, 0.12), tints[n % tints.size()], 0.0, 0.0, "", 1.15)
            n += 1
    for x in [-32.0, 33.0]:
        b.girder(Vector3(x, 0, -5), Vector3(x, 19.0, -5), Vector2(1.4, 1.4), Vector2(1.0, 1.0), "crane")
    b.girder(Vector3(-36.0, 19.4, -5), Vector3(37.0, 19.4, -5), Vector2(1.6, 1.7), Vector2(1.6, 1.7), "crane", Vector3.UP, 0.1, "gold_dim")
    b.box(Vector3(17.0, 18.0, -5), Vector3(3.0, 1.8, 2.6), "hull")
    b.box(Vector3(17.0, 15.2, -5), Vector3(0.3, 4.2, 0.3), "hull_lo")
