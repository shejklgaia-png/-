extends RefCounted
## Castings for everything between the facilities: logistics machines, power
## substations, workshop props and salvage. Floor level is y = 0, +Z faces
## the operator. At 34px per metre a prop has room for one silhouette and one
## colour cue, so every casting is built from a single recognisable machine.


static func build(b: Variant, kind: String) -> bool:
    if kind.begins_with("rf_heap_"):
        _heap(b, kind.trim_prefix("rf_heap_").to_int())
        return true
    if kind.begins_with("rf_y_plates_"):
        var parts: PackedStringArray = kind.trim_prefix("rf_y_plates_").split("_")
        _plates(b, parts[0].to_int(), parts[1].to_int())
        return true
    if kind.begins_with("rf_y_pipes_"):
        _pipes(b, kind.trim_prefix("rf_y_pipes_").to_int())
        return true
    if kind.begins_with("rf_y_ingots_"):
        _ingots(b, kind.trim_prefix("rf_y_ingots_").to_int())
        return true
    match kind:
        # Unit boxes: scaled to the size of the authored container plan.
        "rf_y_crate": _unit_crate(b)
        "rf_y_power": _unit_power(b, "blue")
        "rf_y_battery": _unit_power(b, "caution")
        "rf_y_bin": _unit_bin(b)
        # One item props.
        "rf_y_tripod": _tripod(b)
        "rf_y_console": _console(b)
        "rf_y_reel": _reel(b, "rubber", "gold")
        "rf_y_coil": _reel(b, "gold", "edge")
        "rf_y_wheel": _wheel(b)
        "rf_y_roller": _roller(b)
        "rf_y_cart": _cart(b)
        "rf_y_cabinet": _cabinet(b)
        "rf_y_transformer": _transformer(b)
        "rf_y_tray": _tray(b)
        "rf_y_hydraulic": _hydraulic(b)
        "rf_y_arm": _arm(b)
        "rf_y_frame": _frame(b)
        "rf_y_valve": _valve(b)
        "rf_y_insulator": _insulator(b)
        "rf_y_scrapbin": _bin(b, "slate", "caution", 0)
        "rf_y_slagbin": _bin(b, "rust", "edge", 1)
        "rf_y_crusherbin": _bin(b, "armor", "edge", 2)
        "rf_y_mold": _mold(b)
        "rf_y_tank": _tank(b)
        "rf_y_gears": _gears(b)
        "rf_y_pallet": _pallet(b, 0.0)
        "rf_y_strapped": _strapped(b)
        # Small satellites, 0.44m.
        "rf_s_canister": _s_canister(b)
        "rf_s_beacon": _s_beacon(b)
        "rf_s_motor": _s_motor(b)
        "rf_s_mask": _s_mask(b)
        "rf_s_ingots": _s_ingots(b)
        "rf_s_shield": _s_shield(b)
        "rf_s_gear": _s_gear(b)
        "rf_s_cutter": _s_cutter(b)
        "rf_s_claw": _s_claw(b)
        "rf_s_chocks": _s_chocks(b)
        "rf_s_tarp": _s_tarp(b)
        "rf_s_fuse": _s_fuse(b)
        "rf_s_busbar": _s_busbar(b)
        "rf_s_tubes": _s_tubes(b)
        "rf_s_toolbox": _s_toolbox(b)
        "rf_s_probe": _s_probe(b)
        # Logistics.
        "rf_lg_chassis": _lg_chassis(b)
        "rf_lg_buffer": _lg_buffer(b)
        "rf_lg_hatch": _lg_hatch(b)
        "rf_lg_post": _lg_post(b)
        "rf_lg_link_a": _lg_link(b, 0.115, "caution")
        "rf_lg_link_b": _lg_link(b, 0.095, "edge")
        "rf_lg_wrist": b.lathe(Vector3.ZERO, [[0.05, -0.5], [0.05, 0.5, "edge"]], 6, "edge", true, true)
        "rf_lg_elbow": b.lathe(Vector3.ZERO, [[0.14, -0.11, "slate"], [0.14, 0.11, "slate"], [0.08, 0.13, "caution"]], 8, "caution", true, true)
        "rf_lg_grip": _lg_grip(b)
        "rf_lg_jaw": b.prism([Vector2(-0.045, 0.02), Vector2(0.045, 0.02), Vector2(0.045, -0.25), Vector2(-0.045, -0.25)], -0.14, 0.14, "armor_light", "", 1.0, 0.02)
        "rf_lg_salvage0": _lg_salvage_gearbox(b)
        "rf_lg_salvage1": _lg_salvage_motor(b)
        "rf_lg_raw0": _lg_raw(b, "rust", 0)
        "rf_lg_raw1": _lg_raw(b, "edge", 1)
        "rf_lg_empty": _lg_bin(b)
        "rf_lg_ingots": _lg_ingots(b)
        "rf_lg_recovered": _lg_recovered(b)
        "rf_lg_pallet": _lg_pallet(b)
        "rf_lg_trolley": _lg_trolley(b)
        "rf_lg_hook": _lg_hook(b)
        # Power and yard buildings.
        "rf_pw_substation": _pw_substation(b)
        "rf_pw_socket": _pw_socket(b)
        "rf_yd_shelter": _yd_shelter(b)
        "rf_yd_lamp": _yd_lamp(b)
        _: return false
    return true


# ---- containers in a unit cube --------------------------------------------
static func _unit_crate(b: Variant) -> void:
    b.box(Vector3(0, -0.06, 0), Vector3(0.94, 0.88, 0.94), "crate")
    b.box(Vector3(0, 0.44, 0), Vector3(1.0, 0.12, 1.0), "armor_light", 0.04)
    for s in [-1.0, 1.0]:
        for z in [-1.0, 1.0]:
            b.box(Vector3(s * 0.44, -0.06, z * 0.44), Vector3(0.12, 0.88, 0.12), "armor_light")
    b.decal(Vector3(0, 0.02, 0.474), Vector2(0.44, 0.28), "caution", 0.95)
    b.quad(Vector3(-0.10, 0.504, 0.46), Vector3(0.10, 0.504, 0.46), Vector3(0.10, 0.504, -0.46), Vector3(-0.10, 0.504, -0.46), Vector3.UP, "trim")
    b.push(Vector3(0.474, -0.02, 0), Vector3(0, PI * 0.5, 0))
    b.decal(Vector3.ZERO, Vector2(0.40, 0.20), "void")
    b.pop()


static func _unit_power(b: Variant, accent: String) -> void:
    b.box(Vector3(0, -0.04, 0), Vector3(0.92, 0.92, 0.88), "slate", 0.05, 0.08, "armor_light")
    b.louver(Vector3(0, -0.20, 0.445), Vector2(0.66, 0.36), 3, 0.05, "edge")
    b.decal(Vector3(0, 0.22, 0.446), Vector2(0.66, 0.20), accent)
    for x in [-0.24, 0.24]:
        b.lathe(Vector3(x, 0.42, -0.08), [[0.13, 0.0], [0.13, 0.07, "gold"]], 7, "gold")
    b.push(Vector3(0.465, -0.04, 0), Vector3(0, PI * 0.5, 0))
    b.decal(Vector3.ZERO, Vector2(0.52, 0.60), "trim")
    b.pop()


static func _unit_bin(b: Variant) -> void:
    # Open parts bin with visible bright fasteners.
    b.box(Vector3(0, -0.10, 0), Vector3(0.94, 0.80, 0.90), "blue", 0.0, 0.0, "void", 0.9)
    for q in [[Vector3(0, 0.33, 0.43), Vector3(1.0, 0.12, 0.10)], [Vector3(0, 0.33, -0.43), Vector3(1.0, 0.12, 0.10)],
            [Vector3(0.45, 0.33, 0), Vector3(0.10, 0.12, 0.78)], [Vector3(-0.45, 0.33, 0), Vector3(0.10, 0.12, 0.78)]]:
        b.box(q[0], q[1], "edge")
    for i in range(3):
        b.lathe(Vector3(-0.24 + float(i) * 0.24, 0.28, -0.16 + float(i % 2) * 0.30), [[0.15, 0.0], [0.15, 0.13, "edge"], [0.07, 0.13, "edge"], [0.07, 0.22, "gold"]], 6, "gold")
    b.decal(Vector3(0, -0.06, 0.455), Vector2(0.40, 0.26), "white", 0.8)


# ---- props ----------------------------------------------------------------
static func _legs(b: Variant, top: Vector3, reach: float, tint: String, radius: float = 0.032) -> void:
    for i in range(3):
        var a: float = TAU * float(i) / 3.0 + PI / 6.0
        b.tube([top, Vector3(cos(a) * reach, 0.02, sin(a) * reach)], radius, tint, 4)


static func _tripod(b: Variant) -> void:
    # Site lamp / sensor head on a tripod. The lens is a separate light.
    _legs(b, Vector3(0, 1.10, 0), 0.32, "edge")
    b.shaft(Vector3(0, 0.95, 0), Vector3(0, 1.46, 0), 0.045, "trim", 5)
    b.box(Vector3(0, 1.60, 0), Vector3(0.46, 0.30, 0.22), "caution", 0.04, 0.0, "gold")
    b.decal(Vector3(0, 1.60, 0.112), Vector2(0.40, 0.24), "void")
    b.box(Vector3(0, 0.16, 0), Vector3(0.24, 0.26, 0.24), "slate", 0.03)


static func _console(b: Variant) -> void:
    b.push(Vector3.ZERO, Vector3(0, PI * 0.5, 0))
    b.prism([Vector2(-0.26, 0.0), Vector2(-0.20, 0.62), Vector2(-0.30, 0.74), Vector2(0.02, 1.18), Vector2(0.16, 1.14),
        Vector2(0.20, 0.0)], -0.31, 0.31, "armor_light", "slate", 1.0, 0.03)
    b.pop()
    # Sloped screen bay.
    b.quad(Vector3(-0.25, 0.795, 0.275), Vector3(0.25, 0.795, 0.275), Vector3(0.25, 1.125, 0.033), Vector3(-0.25, 1.125, 0.033), Vector3(0, 0.6, 0.8), "void", 0.8)
    b.decal(Vector3(0, 0.36, 0.236), Vector2(0.36, 0.30), "trim")
    b.tube([Vector3(0.24, 1.10, -0.10), Vector3(0.24, 1.46, -0.12)], 0.025, "edge", 4)


static func _reel(b: Variant, winding: String, rim: String) -> void:
    # Cable drum standing on its flanges, axle along Z.
    b.push(Vector3(0, 0.43, 0), Vector3(PI * 0.5, 0, 0))
    b.lathe(Vector3.ZERO, [[0.43, -0.32, rim], [0.43, -0.23, rim], [0.31, -0.23, winding, 0.8], [0.31, 0.23, winding, 1.4], [0.43, 0.23, rim],
        [0.43, 0.32, rim], [0.17, 0.32, rim, 0.92], [0.15, 0.24, "void"]], 12, rim, false, true)
    b.face(b._outline(0.15, 0.15, 0.05, Vector3(0, 0.24, 0)), Vector3.UP, "void")
    b.pop()
    for i in range(4):
        b.push(Vector3(0, 0.43, 0.324), Vector3(0, 0, TAU * float(i) / 4.0 + 0.3))
        b.decal(Vector3(0.29, 0, 0), Vector2(0.17, 0.09), "trim")
        b.pop()
    for s in [-1.0, 1.0]:
        b.box(Vector3(s * 0.27, 0.05, 0), Vector3(0.10, 0.10, 0.70), "rust")


static func _wheel(b: Variant) -> void:
    # Heavy loader tyre leaning on its spare hub.
    b.push(Vector3(0, 0.37, 0.04), Vector3(PI * 0.5 - 0.42, 0, 0))
    b.lathe(Vector3.ZERO, [[0.32, -0.15, "rubber"], [0.39, -0.09, "rubber", 1.5], [0.39, 0.09, "rubber", 1.9], [0.32, 0.15, "rubber", 1.6],
        [0.22, 0.15, "rubber", 1.4], [0.20, 0.08, "caution"], [0.09, 0.08, "caution"], [0.07, 0.16, "edge"]], 12, "edge", true, true)
    b.pop()
    b.box(Vector3(0, 0.08, -0.22), Vector3(0.60, 0.16, 0.20), "rust")


static func _roller(b: Variant) -> void:
    for z in [-0.30, 0.30]:
        b.prism([Vector2(-0.34, 0.0), Vector2(-0.10, 0.34), Vector2(0.10, 0.34), Vector2(0.34, 0.0)], z - 0.05, z + 0.05, "slate")
    b.push(Vector3(0, 0.46, 0), Vector3(PI * 0.5, 0, 0))
    b.lathe(Vector3.ZERO, [[0.07, -0.38, "edge"], [0.07, -0.26, "edge"], [0.24, -0.26, "armor_light"], [0.24, 0.26, "armor_light"], [0.07, 0.26, "edge"], [0.07, 0.38, "gold"]], 10, "gold", true, true)
    b.pop()


static func _cart(b: Variant) -> void:
    # Two-deck tool trolley with push bar and four castors.
    for y in [0.24, 0.72]:
        b.box(Vector3(0, y, 0), Vector3(0.86, 0.10, 0.56), "caution", 0.02, 0.0, "slate")
    for x in [-0.38, 0.38]:
        for z in [-0.23, 0.23]:
            b.box(Vector3(x, 0.47, z), Vector3(0.06, 0.42, 0.06), "edge")
            b.shaft(Vector3(x, 0.09, z - 0.04), Vector3(x, 0.09, z + 0.04), 0.09, "rubber", 6)
    b.tube([Vector3(0.40, 0.76, -0.22), Vector3(0.56, 0.98, -0.22), Vector3(0.56, 0.98, 0.22), Vector3(0.40, 0.76, 0.22)], 0.03, "edge", 4)
    b.box(Vector3(-0.20, 0.87, -0.02), Vector3(0.34, 0.20, 0.32), "blue", 0.03)
    b.shaft(Vector3(0.08, 0.80, 0.16), Vector3(0.30, 0.80, -0.16), 0.045, "white", 5)
    b.box(Vector3(0.0, 0.38, 0), Vector3(0.56, 0.18, 0.40), "crate", 0.03)


static func _cabinet(b: Variant) -> void:
    # Red-brown drawer cabinet, a vice on top.
    b.box(Vector3(0, 0.48, 0), Vector3(0.72, 0.92, 0.56), "rust", 0.03)
    for i in range(4):
        b.decal(Vector3(0, 0.20 + float(i) * 0.20, 0.284), Vector2(0.62, 0.15), "rust", 1.35)
        b.decal(Vector3(0, 0.245 + float(i) * 0.20, 0.290), Vector2(0.34, 0.035), "white", 0.9)
    b.box(Vector3(0.14, 1.02, 0.02), Vector3(0.26, 0.16, 0.18), "edge", 0.02)
    b.box(Vector3(-0.08, 1.02, 0.02), Vector3(0.08, 0.16, 0.18), "edge", 0.02)


static func _transformer(b: Variant) -> void:
    b.box(Vector3(0, 0.38, 0), Vector3(0.56, 0.70, 0.46), "slate", 0.04, 0.0, "armor_light")
    for i in range(5):
        b.box(Vector3(-0.24 + float(i) * 0.12, 0.36, 0), Vector3(0.05, 0.54, 0.66), "edge")
    for x in [-0.16, 0.0, 0.16]:
        b.lathe(Vector3(x, 0, 0), [[0.07, 0.72], [0.09, 0.78, "white"], [0.05, 0.82, "white", 0.7], [0.08, 0.87, "white"], [0.03, 0.92, "gold"]], 6, "white")


static func _tray(b: Variant) -> void:
    # Low parts table: gears, bearing and a shaft laid out for assembly.
    b.box(Vector3(0, 0.36, 0), Vector3(0.90, 0.10, 0.64), "edge", 0.02, 0.0, "slate")
    for x in [-0.38, 0.38]:
        b.prism([Vector2(x - 0.05, 0), Vector2(x - 0.05, 0.32), Vector2(x + 0.05, 0.32), Vector2(x + 0.05, 0)], -0.26, 0.26, "trim")
    b.lathe(Vector3(-0.24, 0, 0.02), [[0.17, 0.41], [0.17, 0.51, "gold"], [0.08, 0.51, "gold"], [0.08, 0.60, "edge"]], 9, "edge")
    b.shaft(Vector3(-0.02, 0.47, 0.20), Vector3(0.36, 0.47, 0.06), 0.06, "white", 7)
    b.box(Vector3(0.18, 0.49, -0.15), Vector3(0.28, 0.16, 0.20), "blue", 0.03)


static func _hydraulic(b: Variant) -> void:
    # Spare actuator resting in two saddles.
    for x in [-0.26, 0.22]:
        b.prism([Vector2(x - 0.09, 0), Vector2(x - 0.06, 0.22), Vector2(x + 0.06, 0.22), Vector2(x + 0.09, 0)], -0.24, 0.24, "slate")
    b.shaft(Vector3(-0.42, 0.34, 0), Vector3(0.18, 0.34, 0), 0.15, "caution", 9)
    b.shaft(Vector3(0.16, 0.34, 0), Vector3(0.22, 0.34, 0), 0.17, "trim", 9)
    b.shaft(Vector3(0.20, 0.34, 0), Vector3(0.44, 0.34, 0), 0.07, "white", 7)
    b.tube([Vector3(-0.30, 0.46, 0.06), Vector3(-0.24, 0.62, 0.12), Vector3(0.10, 0.62, 0.12), Vector3(0.14, 0.46, 0.06)], 0.03, "rubber", 4)


static func _arm(b: Variant) -> void:
    # Spare robot arm on a transport stand, folded elbow, gold joint caps.
    b.box(Vector3(0, 0.09, 0), Vector3(0.80, 0.16, 0.62), "slate", 0.03, 0.08)
    b.lathe(Vector3(-0.20, 0, 0), [[0.17, 0.16], [0.17, 0.30, "trim"], [0.13, 0.40, "armor"]], 8, "trim")
    b.girder(Vector3(-0.20, 0.42, 0), Vector3(-0.04, 1.04, 0), Vector2(0.16, 0.20), Vector2(0.13, 0.15), "white", Vector3.RIGHT, 0.2, "trim", 0.85)
    b.girder(Vector3(-0.04, 1.04, 0), Vector3(0.36, 0.66, 0), Vector2(0.13, 0.15), Vector2(0.10, 0.11), "white", Vector3.UP, 0.2, "trim", 0.85)
    for q in [[Vector3(-0.20, 0.42, 0), 0.13], [Vector3(-0.04, 1.04, 0), 0.115]]:
        b.shaft(q[0] - Vector3(0, 0, 0.12), q[0] + Vector3(0, 0, 0.12), q[1], "gold", 8)
    b.box(Vector3(0.38, 0.52, 0), Vector3(0.09, 0.24, 0.20), "trim")


static func _frame(b: Variant) -> void:
    # Prefabricated wall module clamped upright. The infill is closed: an
    # open frame let the white facility contour shine through as a cross.
    b.box(Vector3(0, 0.67, -0.01), Vector3(0.66, 0.76, 0.06), "armor")
    b.box(Vector3(0, 0.07, 0), Vector3(0.92, 0.12, 0.56), "slate")
    for x in [-0.38, 0.38]:
        b.box(Vector3(x, 0.62, 0), Vector3(0.12, 1.00, 0.12), "white", 0.0, 0.0, "", 0.9)
    for y in [0.24, 1.10]:
        b.box(Vector3(0, y, 0), Vector3(0.88, 0.12, 0.12), "white", 0.0, 0.0, "", 0.95)
    b.tube([Vector3(-0.32, 0.32, 0.03), Vector3(0.32, 1.02, 0.03)], 0.045, "caution", 4)
    for x in [-0.38, 0.38]:
        b.tube([Vector3(x, 0.70, 0), Vector3(x, 0.12, 0.24)], 0.04, "edge", 4)


static func _valve(b: Variant) -> void:
    b.shaft(Vector3(-0.36, 0.34, 0), Vector3(0.36, 0.34, 0), 0.14, "slate", 8)
    for x in [-0.36, 0.28]:
        b.shaft(Vector3(x, 0.34, 0), Vector3(x + 0.08, 0.34, 0), 0.22, "edge", 8)
    b.lathe(Vector3.ZERO, [[0.18, 0.24], [0.18, 0.50, "armor_light"], [0.06, 0.58, "armor_light"], [0.06, 0.90, "edge"]], 8, "slate")
    # Handwheel: bright open ring.
    for i in range(8):
        var a: float = TAU * float(i) / 8.0
        var c: float = TAU * float(i + 1) / 8.0
        b.shaft(Vector3(cos(a) * 0.27, 0.92, sin(a) * 0.27), Vector3(cos(c) * 0.27, 0.92, sin(c) * 0.27), 0.045, "rust", 4, false, -1.0, 1.6)
    b.box(Vector3(0, 0.92, 0), Vector3(0.50, 0.05, 0.07), "rust", 0.0, 0.0, "", 1.4)
    for x in [-0.28, 0.28]:
        b.box(Vector3(x, 0.09, 0), Vector3(0.12, 0.18, 0.34), "trim")


static func _insulator(b: Variant) -> void:
    b.box(Vector3(0, 0.08, 0), Vector3(0.66, 0.14, 0.52), "slate", 0.02)
    for x in [-0.19, 0.19]:
        b.lathe(Vector3(x, 0, 0), [[0.19, 0.14], [0.17, 0.30, "white"], [0.09, 0.38, "white", 0.65], [0.17, 0.50, "white"], [0.09, 0.60, "white", 0.65],
            [0.08, 0.84, "gold"]], 7, "white")


static func _open_box(b: Variant, y0: float, y1: float, low: Vector2, high: Vector2, wall: float, tint: String, rim: String) -> void:
    var l: Array = b._outline(low.x, low.y, 0.0, Vector3(0, y0, 0))
    var h: Array = b._outline(high.x, high.y, 0.0, Vector3(0, y1, 0))
    var i: Array = b._outline(high.x - wall, high.y - wall, 0.0, Vector3(0, y1, 0))
    var d: Array = b._outline(high.x - wall, high.y - wall, 0.0, Vector3(0, y1 - (y1 - y0) * 0.42, 0))
    for j in range(4):
        var k: int = (j + 1) % 4
        var out: Vector3 = (h[j] + h[k]) * 0.5
        out.y = 0.0
        b.quad(l[j], l[k], h[k], h[j], out, tint)
        b.quad(h[j], h[k], i[k], i[j], Vector3.UP, rim, 1.15)
        b.quad(i[j], i[k], d[k], d[j], -out, "void", 1.2)
    b.face(d, Vector3.UP, "void")


static func _bin(b: Variant, tint: String, rim: String, content: int) -> void:
    # Tipping skip with fork pockets; the content tells the user's task.
    _open_box(b, 0.10, 0.58, Vector2(0.34, 0.27), Vector2(0.45, 0.37), 0.06, tint, rim)
    for x in [-0.20, 0.20]:
        b.box(Vector3(x, 0.05, 0), Vector3(0.16, 0.10, 0.60), "trim")
    for x in [-0.22, 0.22]:
        b.quad(Vector3(x - 0.035, 0.12, 0.282), Vector3(x + 0.035, 0.12, 0.282), Vector3(x + 0.035, 0.54, 0.372), Vector3(x - 0.035, 0.54, 0.372), Vector3.BACK, rim, 0.85)
    match content:
        0:  # sorted machine parts
            _lump(b, Vector3(0, 0.46, 0), Vector2(0.36, 0.28), 0.12, "rust", 0.7)
            _part_plate(b, Vector3(-0.16, 0.62, 0.02), 0.24, 0.5)
            _part_wheel(b, Vector3(0.17, 0.64, 0.05), 0.15)
            b.shaft(Vector3(-0.12, 0.62, -0.22), Vector3(0.26, 0.76, -0.12), 0.05, "gold", 6)
        1:  # cooled slag, still dark orange inside
            _lump(b, Vector3(0, 0.44, 0), Vector2(0.37, 0.29), 0.24, "trim", 1.1)
            _lump(b, Vector3(0.10, 0.58, 0.06), Vector2(0.17, 0.13), 0.10, "amber", 0.8)
        2:  # bright shredded chips
            _lump(b, Vector3(0, 0.44, 0), Vector2(0.37, 0.29), 0.20, "edge", 0.8)
            for i in range(5):
                b.push(Vector3(-0.22 + float(i) * 0.11, 0.62 + float(i % 2) * 0.05, -0.10 + float((i * 2) % 3) * 0.10), Vector3(0.5, float(i) * 1.1, 0.4))
                b.box(Vector3.ZERO, Vector3(0.16, 0.035, 0.09), "white", 0.0, 0.0, "", 1.0, 0.0, true)
                b.pop()


static func _lump(b: Variant, at: Vector3, r: Vector2, h: float, tint: String, tone: float) -> void:
    var low: Array = b._outline(r.x, r.y, minf(r.x, r.y) * 0.5, at)
    var mid: Array = b._outline(r.x * 0.62, r.y * 0.60, minf(r.x, r.y) * 0.3, at + Vector3(0.04, h * 0.74, -0.03))
    var top: Array = b._outline(r.x * 0.26, r.y * 0.24, minf(r.x, r.y) * 0.1, at + Vector3(-0.03, h, 0.02))
    b.loft([low, mid, top], tint, tone)


static func _mold(b: Variant) -> void:
    _open_box(b, 0.0, 0.42, Vector2(0.44, 0.33), Vector2(0.44, 0.33), 0.10, "rust", "rust")
    b.box(Vector3(0, 0.34, 0), Vector3(0.62, 0.05, 0.40), "trim")
    b.lathe(Vector3.ZERO, [[0.15, 0.36], [0.15, 0.44, "edge"], [0.07, 0.44, "edge"]], 8, "edge")
    for s in [-1.0, 1.0]:
        b.tube([Vector3(s * 0.44, 0.22, -0.14), Vector3(s * 0.55, 0.28, -0.14), Vector3(s * 0.55, 0.28, 0.14), Vector3(s * 0.44, 0.22, 0.14)], 0.03, "edge", 4)


static func _tank(b: Variant) -> void:
    b.lathe(Vector3.ZERO, [[0.31, 0.0], [0.31, 0.12, "trim"], [0.27, 0.16, "trim"], [0.27, 0.86, "blue"], [0.31, 0.88, "edge"], [0.31, 0.98, "edge"],
        [0.13, 1.14, "blue"], [0.13, 1.24, "gold"]], 10, "blue")
    b.tube([Vector3(0.10, 1.18, 0.05), Vector3(0.36, 1.14, 0.18), Vector3(0.38, 0.30, 0.20)], 0.045, "rubber", 5)
    b.decal(Vector3(0, 0.54, 0.268), Vector2(0.14, 0.30), "white", 0.85)


static func _gears(b: Variant) -> void:
    b.box(Vector3(0, 0.06, 0), Vector3(0.86, 0.10, 0.66), "rust")
    _gear(b, Vector3(-0.16, 0.12, 0.05), 0.30, 0.15, Vector3.ZERO)
    _gear(b, Vector3(0.22, 0.34, -0.06), 0.24, 0.13, Vector3(0.0, 0.3, -0.62))


static func _gear(b: Variant, at: Vector3, r: float, h: float, tilt: Vector3, tint: String = "edge") -> void:
    # Six broad teeth; more of them merge into a plain disc on a phone.
    b.push(at, tilt)
    b.push(Vector3.ZERO, Vector3(-PI * 0.5, 0, 0))
    var points: Array = []
    for i in range(6):
        for q in [[0.76, -0.30], [1.0, -0.17], [1.0, 0.17], [0.76, 0.30]]:
            var a: float = TAU * (float(i) + float(q[1])) / 6.0
            points.append(Vector2(sin(a), cos(a)) * float(q[0]) * r)
    b.prism(points, 0.0, h, tint, "", 1.0, 0.0, false)
    b.pop()
    b.lathe(Vector3.ZERO, [[r * 0.46, h], [r * 0.42, h + 0.05, "gold"]], 6, "gold")
    b.face(b._outline(r * 0.20, r * 0.20, 0.0, Vector3(0, h + 0.054, 0)), Vector3.UP, "void")
    b.pop()


static func _pallet(b: Variant, y: float) -> void:
    for z in [-0.30, 0.0, 0.30]:
        b.box(Vector3(0, y + 0.05, z), Vector3(0.96, 0.10, 0.10), "rust", 0.0, 0.0, "", 0.8)
    for i in range(5):
        b.box(Vector3(-0.40 + float(i) * 0.20, y + 0.12, 0), Vector3(0.15, 0.05, 0.74), "rust", 0.0, 0.0, "", 1.25)


static func _strapped(b: Variant) -> void:
    _pallet(b, 0.0)
    b.box(Vector3(0, 0.38, 0), Vector3(0.80, 0.46, 0.62), "cloth", 0.09, 0.10)
    for x in [-0.20, 0.20]:
        b.box(Vector3(x, 0.386, 0), Vector3(0.09, 0.47, 0.64), "caution", 0.085)


static func _ingots(b: Variant, count: int) -> void:
    _pallet(b, 0.0)
    for i in range(count):
        var layer: int = 0 if i < 4 else 1
        var column: float = (float(i) - 1.5) if layer == 0 else (float(i - 4) - float(mini(count - 5, 2)) * 0.5)
        b.push(Vector3(column * 0.22, 0.24 + float(layer) * 0.19, 0))
        b.box(Vector3.ZERO, Vector3(0.20, 0.18, 0.60), "edge", 0.0, 0.0, "white", 1.0, 0.035)
        b.pop()


static func _pipes(b: Variant, count: int) -> void:
    # Strapped tube bundle; "count" tubes, open ends face the operator.
    for z in [-0.26, 0.26]:
        b.box(Vector3(0, 0.05, z), Vector3(0.90, 0.10, 0.10), "rust")
    var base: int = 4 if count > 4 else 3
    for i in range(count):
        var layer: int = 0 if i < base else 1
        var n: int = base if layer == 0 else mini(count - base, base - 1)
        var x: float = (float(i if layer == 0 else i - base) - float(n - 1) * 0.5) * 0.21
        var y: float = 0.20 + float(layer) * 0.175
        b.push(Vector3(x, y, 0), Vector3(PI * 0.5, 0, 0))
        b.lathe(Vector3.ZERO, [[0.10, -0.38], [0.10, 0.38, "edge" if i % 3 else "gold"], [0.066, 0.38, "white"], [0.06, 0.28, "void"]], 7, "edge", false)
        b.face(b._outline(0.055, 0.055, 0.02, Vector3(0, 0.29, 0)), Vector3.UP, "void")
        b.pop()
    for z in [-0.20, 0.20]:
        b.box(Vector3(0, 0.36 if count > 4 else 0.31, z), Vector3(float(base) * 0.17, 0.10 if count <= 4 else 0.30, 0.06), "caution")


# Salvaged plates in the authored count, each with its own outline and lean.
static func _plates(b: Variant, count: int, style: int) -> void:
    b.box(Vector3(0, 0.05, 0), Vector3(0.94, 0.10, 0.66), "trim")
    var tints := ["armor_light", "slate", "edge", "rust", "armor_light", "blue", "edge", "slate"]
    for i in range(count):
        var t: float = float(i)
        var turn: float = sin(t * 2.4 + float(style)) * 0.26
        var w: float = 0.44 - 0.022 * t
        var d: float = 0.31 - 0.012 * t
        b.push(Vector3(sin(t * 1.7 + float(style)) * 0.05, 0.135 + t * 0.072, cos(t * 2.1) * 0.03), Vector3(0.05 * sin(t * 3.0), turn, 0.055 * cos(t * 2.3)))
        var c: float = 0.10 + 0.05 * float((i + style) % 3)
        b.push(Vector3.ZERO, Vector3(-PI * 0.5, 0, 0))
        b.prism([Vector2(-w + c, -d), Vector2(w, -d), Vector2(w, d - c), Vector2(w - c, d), Vector2(-w, d), Vector2(-w, -d + c)],
            -0.028, 0.028, tints[(i + style) % tints.size()], "", 1.0, 0.012, false)
        b.pop()
        if i == count - 1:
            # Top sheet: a fold and two bolt holes read as torn armour.
            b.box(Vector3(-0.16, 0.05, 0), Vector3(0.08, 0.05, d * 1.7), "edge")
            for x in [0.10, 0.28]:
                b.face(b._outline(0.045, 0.045, 0.015, Vector3(x, 0.031, 0.10)), Vector3.UP, "void")
        b.pop()


# ---- small satellites -----------------------------------------------------
static func _s_canister(b: Variant) -> void:
    for q in [[-0.10, "caution"], [0.11, "blue"]]:
        b.lathe(Vector3(q[0], 0, 0.02), [[0.10, 0.0], [0.10, 0.34, q[1]], [0.04, 0.42, q[1]], [0.04, 0.50, "edge"]], 8, "edge")


static func _s_beacon(b: Variant) -> void:
    b.lathe(Vector3.ZERO, [[0.20, 0.0], [0.20, 0.07, "trim"], [0.16, 0.10, "trim"], [0.09, 0.36, "caution"], [0.09, 0.42, "white"]], 8, "caution")


static func _s_motor(b: Variant) -> void:
    b.box(Vector3(0, 0.04, 0), Vector3(0.38, 0.08, 0.26), "slate")
    b.push(Vector3(-0.17, 0.20, 0), Vector3(0, 0, -PI * 0.5))
    b.lathe(Vector3.ZERO, [[0.13, 0.0, "blue"], [0.13, 0.09, "blue"], [0.10, 0.10, "trim"], [0.10, 0.13, "trim"], [0.13, 0.14, "blue"], [0.13, 0.24, "blue"],
        [0.05, 0.27, "edge"], [0.05, 0.38, "white"]], 8, "white", true, true)
    b.pop()


static func _s_mask(b: Variant) -> void:
    # Welder's visor lying on its rim.
    b.lathe(Vector3(0, 0, -0.02), [[0.19, 0.0], [0.20, 0.14, "slate"], [0.16, 0.30, "slate"], [0.07, 0.38, "armor_light"]], 8, "slate")
    b.box(Vector3(0, 0.21, 0.17), Vector3(0.26, 0.14, 0.06), "caution", 0.0, 0.0, "", 1.0, 0.0)
    b.decal(Vector3(0, 0.21, 0.203), Vector2(0.19, 0.08), "void")


static func _s_ingots(b: Variant) -> void:
    b.box(Vector3(0, 0.035, 0), Vector3(0.42, 0.07, 0.36), "trim")
    for q in [Vector3(-0.10, 0.12, 0), Vector3(0.10, 0.12, 0), Vector3(0, 0.23, 0)]:
        b.box(q, Vector3(0.17, 0.10, 0.30), "gold", 0.0, 0.0, "", 1.15, 0.025)


static func _s_shield(b: Variant) -> void:
    b.box(Vector3(0, 0.05, 0), Vector3(0.34, 0.10, 0.30), "trim")
    for i in range(3):
        b.push(Vector3(0, 0.27, 0.08 - float(i) * 0.09), Vector3(-0.24, 0, 0))
        b.box(Vector3.ZERO, Vector3(0.36, 0.40, 0.035), ["rust", "edge", "slate"][i], 0.0, 0.0, "", 1.1)
        b.pop()


static func _s_gear(b: Variant) -> void:
    _gear(b, Vector3(-0.02, 0.0, 0.02), 0.20, 0.10, Vector3.ZERO)
    b.shaft(Vector3(0.08, 0.17, -0.16), Vector3(0.14, 0.17, 0.12), 0.06, "gold", 7)


static func _s_cutter(b: Variant) -> void:
    b.push(Vector3(0, 0.21, 0), Vector3(-0.35, 0.35, 0))
    var points: Array = []
    for i in range(5):
        var a: float = TAU * float(i) / 5.0
        points.append(Vector2(cos(a), sin(a)) * 0.13)
        points.append(Vector2(cos(a + 0.20), sin(a + 0.20)) * 0.22)
        points.append(Vector2(cos(a + 0.62), sin(a + 0.62)) * 0.18)
    b.prism(points, -0.05, 0.05, "white", "edge")
    b.face(b._rect(Vector3(0, 0, 0.054), Vector2(0.06, 0.06), 0.02), Vector3.BACK, "void")
    b.pop()
    b.box(Vector3(0, 0.03, -0.04), Vector3(0.32, 0.06, 0.26), "rust")


static func _s_claw(b: Variant) -> void:
    b.lathe(Vector3.ZERO, [[0.13, 0.26], [0.13, 0.38, "caution"], [0.05, 0.42, "trim"]], 6, "caution")
    for i in range(3):
        b.push(Vector3.ZERO, Vector3(0, TAU * float(i) / 3.0 + 0.5, 0))
        b.prism([Vector2(0.06, 0.34), Vector2(0.20, 0.24), Vector2(0.18, 0.0), Vector2(0.12, 0.20)], -0.04, 0.04, "white", "edge")
        b.pop()


static func _s_chocks(b: Variant) -> void:
    for q in [[-0.10, 0.06], [0.11, -0.06]]:
        b.prism([Vector2(q[0] - 0.10, 0), Vector2(q[0] - 0.08, 0.05), Vector2(q[0] + 0.05, 0.24), Vector2(q[0] + 0.10, 0.24), Vector2(q[0] + 0.10, 0)],
            q[1] - 0.12, q[1] + 0.12, "caution", "gold")


static func _s_tarp(b: Variant) -> void:
    # Three rolled canvases tied together.
    for q in [Vector3(-0.10, 0.10, 0), Vector3(0.10, 0.10, 0), Vector3(0, 0.26, 0)]:
        b.shaft(q - Vector3(0, 0, 0.20), q + Vector3(0, 0, 0.20), 0.10, "cloth", 7, true, -1.0, 1.15)
        b.shaft(q + Vector3(0, 0, 0.02), q + Vector3(0, 0, 0.07), 0.106, "gold", 7, false)


static func _s_fuse(b: Variant) -> void:
    b.box(Vector3(0, 0.04, 0), Vector3(0.36, 0.08, 0.26), "slate")
    b.lathe(Vector3.ZERO, [[0.06, 0.08], [0.15, 0.15, "white"], [0.07, 0.20, "white", 0.65], [0.14, 0.27, "white"], [0.06, 0.32, "white", 0.65], [0.06, 0.40, "gold"]], 8, "white")


static func _s_busbar(b: Variant) -> void:
    for i in range(3):
        b.tube([Vector3(-0.12 + float(i) * 0.12, 0.05, 0.19), Vector3(-0.12 + float(i) * 0.12, 0.05, 0.0), Vector3(-0.12 + float(i) * 0.12, 0.28, -0.12)], 0.042, "gold", 4, true, 1.15)
    b.box(Vector3(0, 0.12, -0.03), Vector3(0.38, 0.09, 0.08), "white")


static func _s_tubes(b: Variant) -> void:
    # Drawing tubes standing in an open quiver.
    b.box(Vector3(0, 0.12, 0), Vector3(0.30, 0.24, 0.24), "blue", 0.0, 0.0, "void")
    for q in [[-0.08, 0.44, 0.03, "white"], [0.02, 0.54, -0.05, "gold"], [0.09, 0.40, 0.05, "white"]]:
        b.shaft(Vector3(q[0], 0.10, q[2]), Vector3(q[0] * 1.7, q[1], q[2] * 1.7), 0.042, q[3], 6)


static func _s_toolbox(b: Variant) -> void:
    b.box(Vector3(0, 0.12, 0), Vector3(0.42, 0.22, 0.24), "rust", 0.05, 0.0, "", 1.25)
    b.tube([Vector3(-0.12, 0.22, 0), Vector3(-0.12, 0.31, 0), Vector3(0.12, 0.31, 0), Vector3(0.12, 0.22, 0)], 0.022, "white", 4)
    b.decal(Vector3(0, 0.13, 0.124), Vector2(0.11, 0.07), "white")


static func _s_probe(b: Variant) -> void:
    _legs(b, Vector3(0, 0.42, 0), 0.20, "edge", 0.022)
    b.box(Vector3(0, 0.49, 0), Vector3(0.20, 0.14, 0.14), "caution", 0.02)
    b.decal(Vector3(0, 0.49, 0.073), Vector2(0.12, 0.08), "void")


# ---- salvage heaps --------------------------------------------------------
static func _part_plate(b: Variant, at: Vector3, r: float, lean: float, tint: String = "armor_light") -> void:
    b.push(at, Vector3(lean, r * 7.0, 0.22))
    b.push(Vector3.ZERO, Vector3(-PI * 0.5, 0, 0))
    b.prism([Vector2(-r, -r * 0.62), Vector2(r * 0.6, -r * 0.62), Vector2(r, -r * 0.2), Vector2(r, r * 0.62), Vector2(-r * 0.7, r * 0.62), Vector2(-r, r * 0.2)],
        -0.022, 0.022, tint)
    b.pop()
    b.pop()


static func _part_wheel(b: Variant, at: Vector3, r: float) -> void:
    b.push(at, Vector3(0.75, 0.35, -0.2))
    b.lathe(Vector3.ZERO, [[r, -r * 0.30, "rubber"], [r, r * 0.24, "rubber", 1.8], [r * 0.56, r * 0.34, "rubber", 1.4],
        [r * 0.48, r * 0.10, "edge"]], 8, "edge")
    b.face(b._outline(r * 0.22, r * 0.22, r * 0.07, Vector3(0, r * 0.13, 0)), Vector3.UP, "gold")
    b.pop()


# "count" major pieces lean on one low rubble mound, 1.0m across.
static func _heap(b: Variant, count: int) -> void:
    _lump(b, Vector3(0, 0, 0), Vector2(0.44, 0.34), 0.09 + 0.018 * float(count), "slate", 1.0)
    # Broken sheet edges around the mound keep the outline ragged.
    for i in range(3):
        var a: float = float(count) * 1.3 + float(i) * 2.1
        _part_plate(b, Vector3(cos(a) * 0.34, 0.08, sin(a) * 0.27), 0.22, 0.35 - 0.3 * float(i), "edge" if i % 2 else "rust")
    var spin: float = float(count) * 0.9
    for i in range(count):
        var a: float = spin + float(i) * 2.4
        var r: float = 0.10 + 0.21 * float((i * 5) % 3) * 0.5
        var at := Vector3(cos(a) * r * 1.2, 0.15 + 0.045 * float(i), sin(a) * r)
        match (i * 3 + count + 1) % 8:
            0:  # gearbox housing with a flange
                b.push(at, Vector3(0.3, a, 0.25))
                b.box(Vector3.ZERO, Vector3(0.34, 0.26, 0.28), "rust", 0.04, 0.05, "", 1.1, 0.0, true)
                b.shaft(Vector3(0, 0.02, 0.10), Vector3(0, 0.02, 0.24), 0.10, "edge", 8)
                b.pop()
            1: _part_plate(b, at + Vector3(0, 0.08, 0), 0.29, 0.62)
            2:  # cut length of H-section steel
                b.push(at + Vector3(0, 0.10, 0), Vector3(-0.85, a, 0.30))
                for s in [-1.0, 1.0]:
                    b.box(Vector3(0, s * 0.10, 0), Vector3(0.20, 0.045, 0.56), "rust", 0.0, 0.0, "", 1.3, 0.0, true)
                b.box(Vector3.ZERO, Vector3(0.05, 0.18, 0.56), "rust")
                b.pop()
            3:  # crushed drum, same blue as the stored drums
                b.push(at + Vector3(0, 0.08, 0), Vector3(0, a, 0.62))
                b.lathe(Vector3.ZERO, [[0.16, -0.22], [0.13, -0.03, "blue", 1.2], [0.15, 0.02, "edge"], [0.13, 0.06, "blue", 1.2], [0.17, 0.22, "blue", 1.2], [0.13, 0.22, "edge"], [0.13, 0.19, "slate"]], 7, "blue", true, true)
                b.pop()
            4:  # bent frame rail
                b.tube([at + Vector3(-0.40, -0.02, 0.10), at + Vector3(-0.04, 0.24, 0.02), at + Vector3(0.36, 0.08, -0.12)], 0.05, "caution", 4, true)
            5: _part_plate(b, at + Vector3(0, 0.10, -0.03), 0.25, -0.5, "edge")
            6: _gear(b, at + Vector3(0, 0.06, 0), 0.19, 0.08, Vector3(0.6, a, 0.0))
            _:  # hose and pipe stub
                b.shaft(at + Vector3(-0.20, 0.0, 0.12), at + Vector3(0.18, 0.20, 0.0), 0.075, "edge", 7)


# ---- logistics ------------------------------------------------------------
static func _lg_chassis(b: Variant) -> void:
    # Crawler carrier: two track pods, low flatbed, sensor nose at +Z.
    for s in [-1.0, 1.0]:
        b.push(Vector3(s * 0.34, 0, 0), Vector3(0, PI * 0.5, 0))
        b.prism([Vector2(-0.44, 0.0), Vector2(-0.60, 0.12), Vector2(-0.60, 0.20), Vector2(-0.50, 0.275), Vector2(0.50, 0.275),
            Vector2(0.60, 0.20), Vector2(0.60, 0.12), Vector2(0.44, 0.0)], -0.12, 0.12, "rubber", "trim", 1.7)
        for k in range(3):
            for f in [-1.0, 1.0]:
                b.push(Vector3(-0.36 + float(k) * 0.36, 0.13, f * 0.121), Vector3(0, 0.0 if f > 0.0 else PI, 0))
                b.face(b._rect(Vector3(0, 0, 0.002), Vector2(0.10, 0.10), 0.055), Vector3.BACK, "edge", 1.1)
                b.pop()
        b.pop()
    b.box(Vector3(0, 0.335, 0.0), Vector3(0.94, 0.11, 1.30), "armor_light", 0.0, 0.10, "slate", 1.05)
    # Load frame: two receiver pads and side stakes.
    for z in [-0.32, 0.32]:
        b.quad(Vector3(-0.29, 0.394, z + 0.26), Vector3(0.29, 0.394, z + 0.26), Vector3(0.29, 0.394, z - 0.26), Vector3(-0.29, 0.394, z - 0.26), Vector3.UP, "trim")
    for s in [-1.0, 1.0]:
        b.box(Vector3(s * 0.43, 0.42, 0), Vector3(0.05, 0.07, 1.10), "caution")
    b.box(Vector3(0, 0.24, 0.67), Vector3(0.34, 0.20, 0.14), "slate", 0.03, 0.04, "armor_light")
    b.hazard(Vector3(0, 0.335, 0.653), Vector2(0.42, 0.08), 4)


static func _lg_buffer(b: Variant) -> void:
    # Dock stock buffer, 0.76 x 1.45, two lift pockets, hatch rails outside.
    var h: float = 0.60
    b.box(Vector3(0, 0.05, 0), Vector3(0.84, 0.10, 1.52), "trim", 0.0, 0.06)
    for s in [-1.0, 1.0]:
        b.box(Vector3(s * 0.365, 0.35, 0), Vector3(0.09, 0.52, 1.46), "armor", 0.0, 0.0, "caution")
        b.box(Vector3(0, 0.35, s * 0.695), Vector3(0.66, 0.52, 0.08), "armor", 0.0, 0.0, "caution")
        b.push(Vector3(s * 0.412, 0.34, 0), Vector3(0, s * PI * 0.5, 0))
        b.panel(Vector3.ZERO, Vector2(1.30, 0.40), 0.05, 0.025, "armor_light", "slate")
        b.decal(Vector3(0, 0, 0.027), Vector2(0.06, 0.32), "armor_light")
        b.pop()
        b.push(Vector3(0, 0.34, s * 0.737), Vector3(0, 0.0 if s > 0.0 else PI, 0))
        b.panel(Vector3.ZERO, Vector2(0.60, 0.40), 0.05, 0.025, "armor_light", "slate")
        b.pop()
    b.box(Vector3(0, 0.32, 0), Vector3(0.64, 0.46, 0.06), "slate")


static func _lg_hatch(b: Variant) -> void:
    b.box(Vector3.ZERO, Vector3(0.68, 0.065, 0.65), "armor_light", 0.015, 0.0, "", 1.0, 0.0, true)
    for z in [-0.18, 0.18]:
        b.quad(Vector3(-0.27, 0.034, z + 0.05), Vector3(0.27, 0.034, z + 0.05), Vector3(0.27, 0.034, z - 0.05), Vector3(-0.27, 0.034, z - 0.05), Vector3.UP, "slate")


static func _lg_post(b: Variant) -> void:
    b.lathe(Vector3.ZERO, [[0.25, 0.0], [0.25, 0.10, "trim"], [0.17, 0.18, "slate"], [0.12, 0.30, "armor_light"], [0.12, 1.42, "armor_light"], [0.18, 1.47, "trim"],
        [0.18, 1.70, "caution"], [0.10, 1.74, "gold"]], 8, "trim")


static func _lg_link(b: Variant, r: float, tint: String) -> void:
    b.lathe(Vector3.ZERO, [[r, -0.5, "trim"], [r, -0.44, tint], [r * 0.78, 0.44, tint], [r * 0.78, 0.5, "trim"]], 6, tint, true, true)


static func _lg_grip(b: Variant) -> void:
    b.box(Vector3(0, 0, 0), Vector3(0.80, 0.11, 0.17), "caution", 0.02, 0.0, "", 1.0, 0.0, true)
    b.box(Vector3(0, 0.07, 0), Vector3(0.20, 0.12, 0.22), "slate", 0.02)


# Payloads: grip width x = +-0.27, bottom y = 0, height about 0.35.
static func _lg_salvage_gearbox(b: Variant) -> void:
    b.box(Vector3(0, 0.13, 0), Vector3(0.52, 0.25, 0.44), "slate", 0.04, 0.10, "armor_light")
    _gear(b, Vector3(0, 0.25, 0), 0.20, 0.07, Vector3.ZERO)


static func _lg_salvage_motor(b: Variant) -> void:
    b.box(Vector3(0, 0.04, 0), Vector3(0.54, 0.08, 0.46), "rust")
    b.push(Vector3(0, 0.20, -0.25), Vector3(PI * 0.5, 0, 0))
    b.lathe(Vector3.ZERO, [[0.17, 0.0, "blue"], [0.17, 0.12, "blue"], [0.14, 0.13, "trim"], [0.14, 0.18, "trim"], [0.17, 0.19, "blue"], [0.17, 0.36, "blue"], [0.07, 0.40, "edge"], [0.07, 0.52, "white"]], 9, "white", true, true)
    b.pop()
    for s in [-1.0, 1.0]:
        b.box(Vector3(s * 0.23, 0.18, 0), Vector3(0.09, 0.22, 0.30), "rust")


static func _lg_bin(b: Variant) -> void:
    _open_box(b, 0.0, 0.24, Vector2(0.27, 0.25), Vector2(0.29, 0.27), 0.045, "armor", "caution")


static func _lg_raw(b: Variant, tint: String, variant: int) -> void:
    _lg_bin(b)
    _lump(b, Vector3(0, 0.17, 0), Vector2(0.23, 0.21), 0.09, tint, 0.75)
    if variant == 0:
        _part_plate(b, Vector3(-0.05, 0.27, 0.02), 0.16, 0.45, "edge")
        b.shaft(Vector3(0.02, 0.24, -0.14), Vector3(0.20, 0.32, 0.06), 0.045, "caution", 6)
    else:
        _part_wheel(b, Vector3(-0.06, 0.27, 0.0), 0.12)
        b.box(Vector3(0.13, 0.26, 0.04), Vector3(0.14, 0.12, 0.18), "blue", 0.02)


static func _lg_pallet(b: Variant) -> void:
    b.box(Vector3(0, 0.04, 0), Vector3(0.58, 0.08, 0.56), "slate", 0.0, 0.0, "trim")
    for s in [-1.0, 1.0]:
        b.box(Vector3(s * 0.27, 0.13, 0), Vector3(0.045, 0.16, 0.50), "caution")


static func _lg_ingots(b: Variant) -> void:
    _lg_pallet(b)
    for q in [Vector3(-0.12, 0.14, 0), Vector3(0.12, 0.14, 0), Vector3(0, 0.26, 0)]:
        b.box(q, Vector3(0.20, 0.12, 0.46), "edge", 0.0, 0.0, "white", 1.05, 0.03)


static func _lg_recovered(b: Variant) -> void:
    _lg_pallet(b)
    _gear(b, Vector3(-0.11, 0.08, -0.09), 0.13, 0.10, Vector3.ZERO)
    b.box(Vector3(0.11, 0.12, 0.10), Vector3(0.24, 0.08, 0.26), "blue", 0.015)
    b.quad(Vector3(0.03, 0.163, 0.20), Vector3(0.19, 0.163, 0.20), Vector3(0.19, 0.163, 0.15), Vector3(0.03, 0.163, 0.15), Vector3.UP, "gold")
    b.shaft(Vector3(0.02, 0.18, -0.15), Vector3(0.22, 0.18, -0.15), 0.09, "edge", 8)


static func _lg_trolley(b: Variant) -> void:
    # Two yellow cheeks embrace the steel beam and an open hook always hangs
    # below, so the rail reads as a hoist even while no load is moving.
    b.box(Vector3(0, -0.02, 0), Vector3(0.52, 0.14, 0.50), "caution", 0.0, 0.0, "", 1.15, 0.0, true)
    for s in [-1.0, 1.0]:
        b.box(Vector3(s * 0.23, 0.20, 0), Vector3(0.09, 0.36, 0.50), "caution", 0.0, 0.0, "", 1.15)
    b.shaft(Vector3(0.27, 0.14, 0), Vector3(0.50, 0.14, 0), 0.15, "slate", 8)
    b.box(Vector3(0, -0.20, 0), Vector3(0.09, 0.24, 0.09), "edge")
    b.box(Vector3(0, -0.38, 0), Vector3(0.26, 0.18, 0.20), "caution", 0.0, 0.0, "", 1.15, 0.0, true)
    b.tube([Vector3(0, -0.46, 0), Vector3(0, -0.60, 0.02), Vector3(0.10, -0.70, 0.02), Vector3(0.20, -0.62, 0.02), Vector3(0.19, -0.54, 0.02)], 0.045, "edge", 5)


static func _lg_hook(b: Variant) -> void:
    b.box(Vector3(0, 0.05, 0), Vector3(0.66, 0.10, 0.13), "caution", 0.015, 0.0, "", 1.0, 0.0, true)
    for s in [-1.0, 1.0]:
        b.box(Vector3(s * 0.30, -0.08, 0), Vector3(0.07, 0.24, 0.22), "armor_light")


# ---- power and yard -------------------------------------------------------
static func _pw_substation(b: Variant) -> void:
    # Floor transformer, same 1.16 x 0.96 x 0.95 envelope and two plug ports.
    b.box(Vector3(0, 0.05, 0), Vector3(1.16, 0.10, 0.96), "trim", 0.0, 0.10)
    b.box(Vector3(0, 0.44, -0.02), Vector3(0.72, 0.70, 0.66), "slate")
    # Radiator fins on both flanks.
    for s in [-1.0, 1.0]:
        for i in range(3):
            b.box(Vector3(s * 0.42, 0.42, -0.24 + float(i) * 0.20), Vector3(0.14, 0.54, 0.09), "edge", 0.0, 0.0, "", 0.95)
    b.box(Vector3(0, 0.815, -0.02), Vector3(0.84, 0.09, 0.76), "armor_light", 0.03, 0.08)
    # Front terminal board: both sockets and warning triangle field.
    b.box(Vector3(0, 0.40, 0.345), Vector3(1.00, 0.34, 0.09), "armor", 0.02, 0.0, "armor_light")
    b.decal(Vector3(0, 0.40, 0.392), Vector2(0.34, 0.16), "caution")
    b.decal(Vector3(0, 0.40, 0.395), Vector2(0.08, 0.11), "void")
    # Rear bushings.
    for x in [-0.22, 0.22]:
        b.lathe(Vector3(x, 0, -0.18), [[0.12, 0.85], [0.10, 0.95, "white"]], 6, "gold")


static func _pw_socket(b: Variant) -> void:
    # Facility inlet: angled steel housing with a hinged cover.
    b.box(Vector3(0, 0.0, -0.01), Vector3(0.34, 0.34, 0.16), "armor_light", 0.03, 0.03)
    b.decal(Vector3(0, -0.05, 0.073), Vector2(0.22, 0.16), "void")


static func _yd_lamp(b: Variant) -> void:
    # Searchlight body in a unit cube, light leaves along local -Z.
    b.push(Vector3.ZERO, Vector3(0, PI, 0))
    var rings: Array = []
    for q in [[-0.57, 0.26], [-0.40, 0.38], [0.10, 0.42], [0.36, 0.50]]:
        rings.append(b._rect(Vector3(0, 0, q[0]), Vector2(q[1], q[1]), q[1] * 0.36))
    b.loft(rings, "slate", 1.0, true, false)
    b.panel(Vector3(0, 0, 0.36), Vector2(1.0, 1.0), 0.11, 0.15, "armor_light", "void", 0.18)
    for z in [-0.30, -0.14, 0.02]:
        b.box(Vector3(0, 0.40, z), Vector3(0.62, 0.12, 0.07), "edge")
    b.pop()
    b.box(Vector3(0, 0.81, 0.15), Vector3(0.24, 0.67, 0.29), "edge")


static func _yd_shelter(b: Variant) -> void:
    # Lean-to repair shelter at the left screen edge: canvas on a steel
    # frame, one spare arm rack below. Replaces a ceiling module that used
    # to float at floor level. Footprint 3.2 x 2.0.
    b.box(Vector3(0, 0.05, 0), Vector3(3.2, 0.10, 2.0), "slate", 0.0, 0.14)
    for x in [-1.42, 1.42]:
        b.box(Vector3(x, 1.14, 0.82), Vector3(0.12, 2.10, 0.12), "edge")
        b.box(Vector3(x, 1.34, -0.82), Vector3(0.12, 2.50, 0.12), "edge")
        b.tube([Vector3(x, 2.16, 0.92), Vector3(x, 2.60, -0.92)], 0.05, "edge", 4)
    # Sagging canvas in four folds.
    for i in range(4):
        var x0: float = -1.56 + float(i) * 0.78
        var xm: float = x0 + 0.39
        var x1: float = x0 + 0.78
        for q in [[x0, 0.0, xm, -0.09], [xm, -0.09, x1, 0.0]]:
            b.quad(Vector3(q[0], 2.22 + q[1], 1.00), Vector3(q[2], 2.22 + q[3], 1.00), Vector3(q[2], 2.68 + q[3], -0.98), Vector3(q[0], 2.68 + q[1], -0.98), Vector3.UP, "cloth", 1.25 if q[1] < 0.0 else 1.05)
            b.quad(Vector3(q[0], 2.22 + q[1], 1.00), Vector3(q[2], 2.22 + q[3], 1.00), Vector3(q[2], 1.98, 1.04), Vector3(q[0], 1.98, 1.04), Vector3.BACK, "cloth", 0.9)
    # Work bench with drawers, vice and a hanging part.
    b.box(Vector3(-0.50, 0.86, -0.30), Vector3(1.60, 0.12, 0.80), "gold", 0.02, 0.0, "edge")
    b.box(Vector3(-0.95, 0.46, -0.30), Vector3(0.58, 0.70, 0.70), "rust", 0.0, 0.0, "", 1.2)
    b.box(Vector3(0.20, 0.46, -0.30), Vector3(0.10, 0.70, 0.66), "trim")
    b.push(Vector3(-0.62, 0.92, -0.26))
    _gear(b, Vector3.ZERO, 0.24, 0.12, Vector3.ZERO)
    b.pop()
    b.box(Vector3(-0.08, 1.02, -0.26), Vector3(0.34, 0.22, 0.30), "blue", 0.03)
    b.lathe(Vector3(0.92, 0, 0.10), [[0.24, 0.10], [0.24, 0.74, "caution"], [0.19, 0.78, "edge"]], 9, "caution")
