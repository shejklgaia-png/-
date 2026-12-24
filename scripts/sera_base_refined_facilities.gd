extends RefCounted
## Castings for the eight BASE facilities, in facility-local metres.
## +Z is the operating face. Positions of screens, lamps, flames, smoke,
## intakes and moving joints follow the existing BASE anchors.

const TAN := 0.5095  # tangent of the 27 degree camera pitch


static func build(b: Variant, kind: String) -> bool:
    match kind:
        "rf_pad_labo": _pad(b, 4.16, 4.25, "edge")
        "rf_pad_collector": _pad(b, 2.33, 2.24, "caution", true)
        "rf_pad_smelter": _pad(b, 2.48, 2.50, "rust")
        "rf_pad_recycler": _pad(b, 2.50, 2.45, "caution", true)
        "rf_pad_generator": _pad(b, 2.55, 2.38, "blue")
        "rf_pad_storage": _pad(b, 2.61, 2.36, "gold")
        "rf_pad_terminal": _pad(b, 2.16, 2.12, "blue")
        "rf_labo_bed": _labo_bed(b)
        "rf_labo_rack": _labo_rack(b)
        "rf_labo_spool": _labo_spool(b)
        "rf_labo_tower": _labo_tower(b)
        "rf_labo_duct": _labo_duct(b)
        "rf_labo_tanks": _labo_tanks(b)
        "rf_labo_shield": _labo_shield(b)
        "rf_labo_hopper": _labo_hopper(b)
        "rf_labo_console": _labo_console(b)
        "rf_labo_column": _labo_column(b)
        "rf_labo_stock": _labo_stock(b)
        "rf_labo_gripper": _labo_gripper(b)
        "rf_labo_jaw": _labo_jaw(b)
        "rf_labo_shutter": _labo_shutter(b)
        "rf_link_tube": _link_tube(b, "caution")
        "rf_link_tube_b": _link_tube(b, "edge")
        "rf_joint_hub": _joint_hub(b)
        "rf_print_mount": _print_mount(b)
        "rf_print_turret": _print_turret(b)
        "rf_print_upper": _print_link(b, 0.88, 0.25, 0.20, 0.17)
        "rf_print_fore": _print_link(b, 0.86, 0.20, 0.14, 0.135)
        "rf_print_tool": _print_tool(b)
        "rf_part_shell": _part_shell(b)
        "rf_part_gear": _part_gear(b)
        "rf_part_armor": _part_armor(b)
        "rf_part_joint": _part_joint(b)
        "rf_col_pedestal": _col_pedestal(b)
        "rf_col_house": _col_house(b)
        "rf_col_boom": _col_boom(b)
        "rf_col_stick": _col_stick(b)
        "rf_col_claw_head": _col_claw_head(b)
        "rf_col_finger": _col_finger(b)
        "rf_col_hopper": _col_hopper(b)
        "rf_col_lamps": _col_lamps(b)
        "rf_col_heap": _col_heap(b)
        "rf_col_conveyor": _col_conveyor(b)
        "rf_col_parcel": _col_parcel(b)
        "rf_sm_furnace": _sm_furnace(b)
        "rf_sm_coil": b.lathe(Vector3(0, 0, -0.23), [[0.78, 2.545], [0.865, 2.56], [0.865, 2.635], [0.78, 2.65]], 12, "blue_light", false)
        "rf_sm_mouth": _sm_mouth(b)
        "rf_sm_stack": _sm_stack(b)
        "rf_sm_tank": _sm_tank(b)
        "rf_sm_charge": _sm_charge(b)
        "rf_sm_gate": b.box(Vector3.ZERO, Vector3(0.62, 0.075, 0.62), "edge", 0.02)
        "rf_sm_cast": _sm_cast(b)
        "rf_ingot": _ingot(b)
        "rf_chunk": _chunk(b)
        "rf_rc_frame": _rc_frame(b)
        "rf_rc_hopper": _rc_hopper(b)
        "rf_rc_cutter": _rc_cutter(b)
        "rf_rc_chute": _rc_chute(b)
        "rf_rc_drive": _rc_drive(b)
        "rf_rc_control": _rc_control(b)
        "rf_gn_cradle": _gn_cradle(b)
        "rf_gn_rotor": _gn_rotor(b)
        "rf_gn_rotor_glow": _gn_rotor_glow(b)
        "rf_gn_grille": _gn_grille(b)
        "rf_gn_transformer": _gn_transformer(b)
        "rf_gn_cabinet": _gn_cabinet(b)
        "rf_gn_cooler": _gn_cooler(b)
        "rf_st_rack": _st_rack(b)
        "rf_st_apron": _st_apron(b)
        "rf_st_mast": _st_mast(b)
        "rf_st_tray": _st_tray(b)
        "rf_case_grey": _case(b, "crate", "edge", "caution")
        "rf_case_olive": _case(b, "cloth", "edge", "blue")
        "rf_case_steel": _case(b, "armor_light", "gold", "blue")
        "rf_case_drums": _case_drums(b)
        "rf_tm_frame": _tm_frame(b)
        "rf_tm_crane": _tm_crane(b)
        "rf_tm_jig": _tm_jig(b)
        "rf_tm_module": _tm_module(b)
        "rf_tm_module_cap": _tm_module_cap(b)
        "rf_tm_arm_base": _tm_arm_base(b)
        "rf_tm_arm_fore": _tm_arm_fore(b)
        "rf_beacon": b.lathe(Vector3.ZERO, [[0.12, -0.12], [0.12, 0.04, "amber_light"], [0.07, 0.10, "amber_light"]], 8, "amber_light")
        "rf_nx_core": _nx_core(b)
        "rf_nx_wing": _nx_wing(b)
        "rf_nx_buttress": _nx_buttress(b)
        "rf_nx_side": _nx_side(b)
        "rf_nx_lintel": _nx_lintel(b)
        "rf_nx_portal": _nx_portal(b)
        "rf_nx_roof": _nx_roof(b)
        "rf_nx_hvac": _nx_hvac(b)
        "rf_nx_blade": b.quad(Vector3(-0.15, -0.03, -0.07), Vector3(0.15, -0.02, -0.10), Vector3(0.15, 0.03, 0.10), Vector3(-0.15, 0.03, 0.05), Vector3.UP, "edge", 1.1)
        "rf_nx_plenum": _nx_plenum(b)
        "rf_nx_exhaust": _nx_exhaust(b)
        "rf_nx_hatch": _nx_hatch(b)
        "rf_nx_cabinet": _nx_cabinet(b)
        "rf_nx_mast": _nx_mast(b)
        "rf_nx_dish": _nx_dish(b)
        "rf_nx_dish_base": _nx_dish_base(b)
        "rf_nx_yagi": _nx_yagi(b)
        "rf_nx_awning_frame": _nx_awning_frame(b)
        "rf_nx_workbench": _nx_workbench(b)
        "rf_nx_drawer": _nx_drawer(b)
        "rf_nx_drawer_bay": _nx_drawer_bay(b)
        _: return false
    return true


# Machine plinth: chamfered slab, sunken tread plate, coloured front lip.
# Height, footprint and top level equal the former black foundation block.
static func _pad(b: Variant, w: float, d: float, accent: String, striped: bool = false) -> void:
    b.box(Vector3(0, 0.255, 0), Vector3(w, 0.33, d), "slate", 0.055, 0.20, "armor", 0.92)
    var x: float = w * 0.5 - 0.20
    var z: float = d * 0.5 - 0.20
    b.face([Vector3(-x, 0.424, z), Vector3(x, 0.424, z), Vector3(x, 0.424, -z), Vector3(-x, 0.424, -z)],
        Vector3.UP, "trim", 0.95)
    for i in range(1, 3):
        var sx: float = lerpf(-x, x, float(i) / 3.0)
        b.quad(Vector3(sx - 0.018, 0.428, z), Vector3(sx + 0.018, 0.428, z),
            Vector3(sx + 0.018, 0.428, -z), Vector3(sx - 0.018, 0.428, -z), Vector3.UP, "void", 0.8)
    if striped:
        b.hazard(Vector3(0, 0.265, d * 0.5 + 0.005), Vector2(w - 0.62, 0.15), 9, accent)
    else:
        b.decal(Vector3(0, 0.285, d * 0.5 + 0.005), Vector2(w - 0.62, 0.075), accent, 1.05)
    for s in [-1.0, 1.0]:
        # Lifting pockets show thickness on both visible flanks.
        b.push(Vector3(s * (w * 0.5 + 0.004), 0.25, 0), Vector3(0, s * PI * 0.5, 0))
        for k in [-1.0, 1.0]:
            b.decal(Vector3(k * d * 0.24, 0, 0), Vector2(0.44, 0.13), "void", 0.8)
        b.pop()


# ---------------------------------------------------------------- LABO -----
static func _labo_bed(b: Variant) -> void:
    # Build plate is exactly y=0.86: every printed part rests on it.
    b.box(Vector3(0.10, 0.52, 1.13), Vector3(1.50, 0.22, 0.98), "trim", 0.0, 0.16)
    b.box(Vector3(0.10, 0.74, 1.13), Vector3(2.11, 0.22, 1.41), "armor_light", 0.0, 0.22, "edge", 1.05, -0.0)
    var o: Array = b._outline(0.93, 0.585, 0.17, Vector3(0.10, 0.862, 1.13))
    b.face(o, Vector3.UP, "armor_light", 1.0)
    # Raised rim on the back and sides; the operator edge stays low.
    b.box(Vector3(0.10, 0.90, 0.475), Vector3(1.70, 0.13, 0.10), "edge", 0.02)
    for s in [-1.0, 1.0]:
        b.box(Vector3(0.10 + s * 1.00, 0.89, 1.10), Vector3(0.10, 0.10, 0.96), "edge", 0.02)
        b.quad(Vector3(0.10 + s * 0.31 - 0.012, 0.866, 0.56), Vector3(0.10 + s * 0.31 + 0.012, 0.866, 0.56),
            Vector3(0.10 + s * 0.31 + 0.012, 0.866, 1.70), Vector3(0.10 + s * 0.31 - 0.012, 0.866, 1.70),
            Vector3.UP, "blue", 1.0)
    for z in [0.86, 1.40]:
        b.quad(Vector3(-0.80, 0.866, z - 0.014), Vector3(1.00, 0.866, z - 0.014),
            Vector3(1.00, 0.866, z + 0.014), Vector3(-0.80, 0.866, z + 0.014), Vector3.UP, "blue", 1.0)
    b.decal(Vector3(0.10, 0.74, 1.841), Vector2(1.50, 0.11), "trim", 0.9)


static func _labo_rack(b: Variant) -> void:
    # Stock rack: two ladder frames and two shelves, one welded assembly.
    for x in [-1.90, -0.72]:
        for z in [-1.18, -0.52]:
            b.box(Vector3(x, 1.52, z), Vector3(0.11, 2.20, 0.11), "edge", 0.0)
        b.tube([Vector3(x, 0.55, -0.52), Vector3(x, 1.95, -1.18)], 0.04, "trim", 4)
    for y in [1.02, 1.98]:
        b.box(Vector3(-1.31, y, -0.85), Vector3(1.28, 0.08, 0.76), "slate", 0.0)
        b.box(Vector3(-1.31, y + 0.03, -0.46), Vector3(1.28, 0.16, 0.05), "gold", 0.015)
    # Sealed raw-stock cassette on the lower shelf.
    b.box(Vector3(-1.31, 1.28, -0.84), Vector3(0.92, 0.42, 0.54), "crate", 0.05, 0.06, "armor_light")
    b.decal(Vector3(-1.31, 1.28, -0.565), Vector2(0.36, 0.14), "caution")
    # Resin cartridge beside the turning feed spool.
    b.lathe(Vector3(-0.95, 0, -0.84), [[0.20, 2.02], [0.20, 2.42, "blue"], [0.13, 2.48, "blue"],
        [0.13, 2.58, "armor_light"]], 8, "blue")
    b.tube([Vector3(-1.62, 2.34, -0.55), Vector3(-1.45, 2.66, -0.10), Vector3(-1.27, 2.30, 0.55)], 0.035, "edge", 5)


static func _labo_spool(b: Variant) -> void:
    # Feed reel, axle along Z. Two flanges and copper-coloured winding.
    b.spinning = true
    b.push(Vector3.ZERO, Vector3(PI * 0.5, 0, 0))
    b.lathe(Vector3.ZERO, [[0.31, -0.19, "edge"], [0.31, -0.13, "edge"], [0.24, -0.13, "gold", 0.8],
        [0.24, 0.13, "gold"], [0.31, 0.13, "edge"], [0.31, 0.19, "edge"], [0.12, 0.19, "edge", 1.15],
        [0.10, 0.12, "void"]], 10, "edge")
    b.face([Vector3(-0.10, 0.12, 0.10), Vector3(0.10, 0.12, 0.10), Vector3(0.10, 0.12, -0.10), Vector3(-0.10, 0.12, -0.10)], Vector3.UP, "void")
    for i in range(3):
        b.push(Vector3.ZERO, Vector3(0, TAU * float(i) / 3.0, 0))
        b.quad(Vector3(0.14, 0.194, -0.03), Vector3(0.28, 0.194, -0.045), Vector3(0.28, 0.194, 0.045),
            Vector3(0.14, 0.194, 0.03), Vector3.UP, "trim")
        b.pop()
    b.pop()


static func _labo_tower(b: Variant) -> void:
    # Fume scrubber: filter box at the foot, octagonal flue above it.
    b.box(Vector3(1.29, 0.92, -1.47), Vector3(1.02, 1.00, 0.94), "slate", 0.07, 0.10, "armor_light")
    b.push(Vector3(1.29, 0.95, -0.995))
    b.louver(Vector3.ZERO, Vector2(0.72, 0.60), 4, 0.05, "edge")
    b.pop()
    b.lathe(Vector3(1.29, 0, -1.49), [[0.36, 1.40], [0.27, 1.56, "slate"], [0.27, 2.52, "armor"],
        [0.38, 2.58, "edge"], [0.38, 2.78, "edge"], [0.27, 2.84, "edge"], [0.27, 3.34, "armor"],
        [0.35, 3.40, "trim"], [0.35, 3.56, "trim"], [0.23, 3.56, "edge"], [0.21, 3.20, "void"]], 8, "armor", false)
    b.decal(Vector3(1.29, 1.95, -1.236), Vector2(0.10, 0.62), "white", 0.8)


static func _labo_duct(b: Variant) -> void:
    # The task lamp hangs from one bent extraction arm, not from a slab.
    b.tube([Vector3(1.29, 2.98, -1.40), Vector3(1.06, 3.40, -1.10), Vector3(0.62, 3.46, -0.62),
        Vector3(0.22, 3.42, -0.26)], 0.115, "edge", 6)
    b.push(Vector3(0.10, 3.28, -0.14), Vector3(0.42, -0.78, 0))
    b.lathe(Vector3.ZERO, [[0.30, -0.14, "armor_light"], [0.13, 0.16, "armor_light"]], 6, "armor_light")
    b.pop()


static func _labo_tanks(b: Variant) -> void:
    # Coolant pair moved into the rear service row, clear of the arms.
    for i in range(2):
        var x: float = -0.02 + float(i) * 0.50
        b.lathe(Vector3(x, 0, -1.40), [[0.21, 0.60], [0.21, 0.72, "trim"], [0.19, 0.74, "trim"], [0.19, 1.58, "blue"],
            [0.21, 1.60, "edge"], [0.21, 1.70, "edge"], [0.10, 1.80, "armor_light"], [0.10, 1.90, "gold"]], 8, "blue")
    b.tube([Vector3(-0.02, 1.86, -1.40), Vector3(-0.02, 1.98, -1.40), Vector3(0.48, 1.98, -1.40), Vector3(0.48, 1.86, -1.40)], 0.035, "gold", 4)


static func _labo_shield(b: Variant) -> void:
    # Rear cell wall. Arms, hood and spool are read against this one calm
    # field; without it every gap between them became a white contour hole.
    # It stands behind the machine and never hides the bed from the camera.
    b.box(Vector3(-0.40, 1.92, -1.82), Vector3(3.16, 2.86, 0.14), "armor_light", 0.0, 0.0, "edge", 1.0)
    for x in [-1.90, -0.98, -0.06, 0.84]:
        b.box(Vector3(x, 1.92, -1.76), Vector3(0.14, 2.86, 0.16), "slate")
    b.box(Vector3(-0.40, 3.34, -1.78), Vector3(3.22, 0.16, 0.26), "armor_light")
    b.box(Vector3(-0.40, 2.52, -1.735), Vector3(3.10, 0.10, 0.06), "slate")
    for i in range(3):
        b.panel(Vector3(-1.44 + float(i) * 0.92, 0.98, -1.745), Vector2(0.74, 0.70), 0.07, 0.03, "armor_light", "trim")


static func _labo_hopper(b: Variant) -> void:
    # Hoisted raw stock drops here, then a covered screw feeds the rack.
    _open_hopper(b, Vector3(-2.05, 0.98, 1.45), Vector2(0.37, 0.375), Vector2(0.17, 0.17), 0.56, 0.05, "armor", "caution")
    for s in [-1.0, 1.0]:
        b.tube([Vector3(-2.05 + s * 0.27, 0.92, 1.70), Vector3(-2.05 + s * 0.30, 0.06, 1.76)], 0.045, "trim", 4)
    b.tube([Vector3(-2.05, 0.68, 1.45), Vector3(-1.84, 0.62, 0.96), Vector3(-1.82, 0.62, -0.60)], 0.12, "slate", 6, true)


# Open four-sided chute with thickness, dark throat and a painted lip.
static func _open_hopper(b: Variant, at: Vector3, top: Vector2, low: Vector2, h: float,
        wall: float, tint: String, lip: String) -> void:
    var y1: float = h * 0.5
    var t: Array = b._outline(top.x, top.y, 0.0, at + Vector3(0, y1, 0))
    var l: Array = b._outline(low.x, low.y, 0.0, at + Vector3(0, -y1, 0))
    var it: Array = b._outline(top.x - wall, top.y - wall, 0.0, at + Vector3(0, y1, 0))
    var ib: Array = b._outline(low.x * 0.9, low.y * 0.9, 0.0, at + Vector3(0, -y1 * 0.45, 0))
    for j in range(4):
        var k: int = (j + 1) % 4
        var out: Vector3 = (t[j] + t[k]) * 0.5 - at
        out.y = -0.1
        b.quad(l[j], l[k], t[k], t[j], out, tint)
        b.quad(t[j], t[k], it[k], it[j], Vector3.UP, lip, 1.1)
        b.quad(it[j], it[k], ib[k], ib[j], -out + Vector3(0, 0.4, 0), "trim", 0.72)
    b.face(ib, Vector3.UP, "void", 0.6)


static func _labo_console(b: Variant) -> void:
    # Operator stand around the existing world monitor (1.46,1.37,1.63).
    b.box(Vector3(1.46, 0.60, 1.30), Vector3(0.62, 0.34, 0.60), "trim", 0.05, 0.08)
    b.push(Vector3(1.46, 0, 0), Vector3(0, PI * 0.5, 0))
    b.prism([Vector2(-1.62, 0.95), Vector2(-1.62, 1.68), Vector2(-1.50, 1.78), Vector2(-1.22, 1.66),
        Vector2(-1.06, 1.10), Vector2(-1.10, 0.76), Vector2(-1.45, 0.76)], -0.34, 0.34, "armor_light", "", 1.0, 0.03)
    b.pop()
    b.decal(Vector3(1.46, 1.37, 1.625), Vector2(0.56, 0.52), "void", 0.9)


static func _labo_column(b: Variant) -> void:
    b.lathe(Vector3(-0.43, 0, -0.10), [[0.30, 0.58], [0.30, 0.72, "trim"], [0.17, 0.86, "slate"],
        [0.13, 1.10, "armor_light"], [0.13, 3.30, "armor_light"], [0.20, 3.36, "edge"], [0.20, 3.44, "edge"]], 8, "slate")
    b.decal(Vector3(-0.43, 2.05, 0.028), Vector2(0.075, 0.90), "caution", 0.95)


static func _labo_stock(b: Variant) -> void:
    # Lift pocket for finished parts. The mouth is open, walls are thin.
    var c := Vector3(-1.55, 0.86, 0.02)
    var o: Array = b._outline(0.52, 0.47, 0.0, c)
    var i: Array = b._outline(0.43, 0.38, 0.0, c)
    for j in range(4):
        var k: int = (j + 1) % 4
        var out: Vector3 = (o[j] + o[k]) * 0.5 - c
        var up := Vector3(0, 0.30, 0)
        b.quad(o[j] - up, o[k] - up, o[k] + up, o[j] + up, out, "crate")
        b.quad(o[j] + up, o[k] + up, i[k] + up, i[j] + up, Vector3.UP, "caution", 0.95)
        b.quad(i[j] + up, i[k] + up, i[k] - up, i[j] - up, -out, "void", 1.1)
    b.panel(c + Vector3(0, -0.05, 0.471), Vector2(0.86, 0.42), 0.06, 0.03, "armor", "trim")


static func _labo_gripper(b: Variant) -> void:
    b.girder(Vector3(-0.56, 0, 0), Vector3(0.56, 0, 0), Vector2(0.20, 0.15), Vector2(0.20, 0.15), "caution")
    # Offset block reaches back to the telescopic wrist at z = +0.34.
    b.box(Vector3(0, 0.02, 0.22), Vector3(0.24, 0.20, 0.42), "trim", 0.03)


static func _labo_jaw(b: Variant) -> void:
    b.box(Vector3.ZERO, Vector3(0.10, 0.36, 0.32), "edge", 0.03)


static func _labo_shutter(b: Variant) -> void:
    b.box(Vector3.ZERO, Vector3(1.02, 0.06, 0.45), "armor_light", 0.02, 0.0, "", 1.0, 0.0, true)
    for s in [-1.0, 1.0]:
        b.quad(Vector3(s * 0.26 - 0.03, 0.034, -0.18), Vector3(s * 0.26 + 0.03, 0.034, -0.18),
            Vector3(s * 0.26 + 0.03, 0.034, 0.18), Vector3(s * 0.26 - 0.03, 0.034, 0.18), Vector3.UP, "trim")


# Unit link along Y; the motion sampler supplies width, length and depth.
static func _link_tube(b: Variant, tint: String) -> void:
    b.lathe(Vector3.ZERO, [[0.46, -0.5, "trim"], [0.46, -0.43, "trim"], [0.30, -0.40, tint], [0.27, 0.40, tint],
        [0.42, 0.43, "trim"], [0.42, 0.5, "trim"]], 6, tint, true, true)


static func _joint_hub(b: Variant) -> void:
    b.lathe(Vector3.ZERO, [[0.15, -0.17, "trim"], [0.21, -0.11, "slate"], [0.21, 0.11, "armor_light"],
        [0.13, 0.17, "armor_light"], [0.10, 0.17, "caution"]], 8, "caution", true, true)


static func _print_mount(b: Variant) -> void:
    b.box(Vector3(0, 0.665, 0), Vector3(0.50, 0.17, 0.50), "trim", 0.04, 0.09)
    b.lathe(Vector3.ZERO, [[0.21, 0.74], [0.21, 0.84, "edge"], [0.14, 0.90, "slate"], [0.14, 1.03, "armor_light"]], 8, "slate")


static func _print_turret(b: Variant) -> void:
    b.box(Vector3(0, -0.11, 0), Vector3(0.24, 0.26, 0.24), "slate", 0.03)


# One tapered arm casting including its lower joint barrel. Local +Y runs
# to the next joint; the hinge axis is local X.
static func _print_link(b: Variant, length: float, w0: float, w1: float, r: float) -> void:
    b.girder(Vector3(0, r * 0.55, 0), Vector3(0, length - r * 0.6, 0), Vector2(w0 * 0.80, w0), Vector2(w1 * 0.80, w1),
        "white", Vector3.BACK, 0.20, "trim", 0.86)
    b.shaft(Vector3(-w0 * 0.62, 0, 0), Vector3(w0 * 0.62, 0, 0), r, "slate", 8)
    for s in [-1.0, 1.0]:
        b.push(Vector3(s * (w0 * 0.62 + 0.004), 0, 0), Vector3(0, s * PI * 0.5, 0))
        b.face(b._rect(Vector3.ZERO, Vector2(r * 0.52, r * 0.52), r * 0.28), Vector3.BACK, "caution")
        b.pop()


static func _print_tool(b: Variant) -> void:
    b.shaft(Vector3(-0.09, 0, 0), Vector3(0.09, 0, 0), 0.095, "slate", 8)
    b.lathe(Vector3.ZERO, [[0.085, 0.02], [0.085, 0.12, "armor_light"], [0.028, 0.21, "caution"]], 6, "armor_light")


# Finished parts: every one stands on y=-0.20 and is 0.40 tall.
static func _part_shell(b: Variant) -> void:
    # Hollow shoulder shell of a SERA frame.
    b.push(Vector3.ZERO, Vector3.ZERO, Vector3(1.10, 1, 1))
    b.lathe(Vector3.ZERO, [[0.32, -0.20], [0.34, -0.10, "armor_light"], [0.30, 0.10, "white", 0.9],
        [0.21, 0.20, "white"], [0.15, 0.20, "edge"], [0.17, -0.02, "void"]], 8, "armor_light", false)
    b.pop()
    b.face(b._outline(0.17, 0.16, 0.05, Vector3(0, -0.02, 0)), Vector3.UP, "void")


static func _part_gear(b: Variant) -> void:
    b.push(Vector3.ZERO, Vector3(-PI * 0.5, 0, 0))
    var points: Array = []
    for i in range(8):
        for q in [[0.25, -0.36], [0.33, -0.20], [0.33, 0.20], [0.25, 0.36]]:
            var a: float = TAU * (float(i) + float(q[1])) / 8.0
            points.append(Vector2(sin(a), cos(a)) * float(q[0]))
    b.prism(points, -0.20, 0.02, "edge", "", 1.0, 0.02, false)
    b.pop()
    b.lathe(Vector3.ZERO, [[0.15, 0.02], [0.15, 0.20, "gold"], [0.08, 0.20, "gold"], [0.08, 0.04, "void"]], 8, "gold", false)


static func _part_armor(b: Variant) -> void:
    # Curved shin plate standing on edge.
    b.push(Vector3(0, -0.20, 0.02))
    var rings: Array = []
    for y in [0.0, 0.26, 0.40]:
        var k: float = 1.0 - y * 0.62
        rings.append([Vector3(-0.35 * k, y, -0.14), Vector3(-0.20 * k, y, 0.13), Vector3(0.20 * k, y, 0.13),
            Vector3(0.35 * k, y, -0.14), Vector3(0.16 * k, y, -0.02), Vector3(-0.16 * k, y, -0.02)])
    b.loft(rings, "white", 0.86)
    b.pop()


static func _part_joint(b: Variant) -> void:
    b.shaft(Vector3(-0.30, 0, 0), Vector3(0.30, 0, 0), 0.20, "gold", 8)
    b.shaft(Vector3(-0.36, 0, 0), Vector3(-0.24, 0, 0), 0.12, "edge", 8)
    b.shaft(Vector3(0.24, 0, 0), Vector3(0.36, 0, 0), 0.12, "edge", 8)
    b.box(Vector3(0, -0.12, 0), Vector3(0.34, 0.16, 0.46), "slate", 0.03)


# ------------------------------------------------------ SCRAP_COLLECTOR ----
# Crane parts use a crane frame: origin at the slewing axis on y=0, +Z runs
# toward the hook. The caller turns the whole frame by 45 degrees.
static func _col_pedestal(b: Variant) -> void:
    b.lathe(Vector3.ZERO, [[0.44, 0.42], [0.44, 0.54, "trim"], [0.31, 0.62, "slate"], [0.29, 0.86, "slate"],
        [0.38, 0.92, "edge"], [0.38, 1.00, "edge"]], 10, "slate")


static func _col_house(b: Variant) -> void:
    # Machine house behind the boom foot, cab glass on the left flank.
    b.box(Vector3(0, 1.08, 0), Vector3(0.72, 0.14, 0.80), "trim", 0.0, 0.14)
    b.push(Vector3.ZERO, Vector3(0, PI * 0.5, 0))
    b.prism([Vector2(0.46, 1.14), Vector2(0.52, 1.30), Vector2(0.46, 1.66), Vector2(0.02, 1.70),
        Vector2(-0.12, 1.50), Vector2(-0.16, 1.14)], -0.36, 0.36, "caution", "", 1.0, 0.045)
    b.pop()
    for s in [-1.0, 1.0]:
        b.push(Vector3(s * 0.366, 1.40, -0.17), Vector3(0, s * PI * 0.5, 0))
        b.decal(Vector3.ZERO, Vector2(0.40, 0.26), "void", 0.9)
        b.pop()
        # Boom foot cheeks.
        b.box(Vector3(s * 0.24, 1.36, 0.16), Vector3(0.08, 0.46, 0.34), "slate", 0.04)
    b.shaft(Vector3(-0.30, 1.42, 0.16), Vector3(0.30, 1.42, 0.16), 0.11, "edge", 8)
    b.box(Vector3(0, 1.36, -0.50), Vector3(0.60, 0.40, 0.16), "trim", 0.05)


static func _col_boom(b: Variant) -> void:
    var foot := Vector3(0, 1.42, 0.16)
    var elbow := Vector3(0, 2.80, 0.62)
    b.girder(foot, elbow, Vector2(0.30, 0.40), Vector2(0.25, 0.30), "caution", Vector3.BACK, 0.16, "gold")
    # One lift ram in front of the boom.
    var low := Vector3(0, 1.24, 0.42)
    var high := Vector3(0, 2.22, 0.66)
    b.shaft(low, low.lerp(high, 0.62), 0.085, "trim", 6)
    b.shaft(low.lerp(high, 0.60), high, 0.05, "white", 6)


static func _col_stick(b: Variant) -> void:
    var elbow := Vector3(0, 2.80, 0.62)
    var tip := Vector3(0, 2.62, 2.10)
    var heel := Vector3(0, 2.86, 0.36)
    b.shaft(elbow - Vector3(0.24, 0, 0), elbow + Vector3(0.24, 0, 0), 0.17, "edge", 8)
    b.shaft(elbow - Vector3(0.27, 0, 0), elbow + Vector3(0.27, 0, 0), 0.08, "trim", 6)
    b.girder(heel, tip, Vector2(0.22, 0.30), Vector2(0.15, 0.17), "caution", Vector3.UP, 0.16, "gold")
    # Stick ram runs along the top flange.
    b.shaft(Vector3(0, 3.06, 0.60), Vector3(0, 2.94, 1.24), 0.065, "trim", 6)
    b.shaft(Vector3(0, 2.94, 1.22), Vector3(0, 2.80, 1.72), 0.038, "white", 5)
    # Sheave at the hook end.
    b.shaft(Vector3(-0.07, 2.60, 2.12), Vector3(0.07, 2.60, 2.12), 0.17, "edge", 10)
    b.shaft(Vector3(-0.12, 2.60, 2.12), Vector3(0.12, 2.60, 2.12), 0.07, "trim", 6)


static func _col_claw_head(b: Variant) -> void:
    b.lathe(Vector3.ZERO, [[0.10, 0.02], [0.10, 0.18, "trim"], [0.05, 0.24, "trim"]], 6, "trim")
    b.box(Vector3(0, -0.05, 0), Vector3(0.58, 0.20, 0.50), "caution", 0.06, 0.12)
    b.lathe(Vector3.ZERO, [[0.16, -0.24], [0.19, -0.15, "slate"]], 8, "slate", false, true)


static func _col_finger(b: Variant) -> void:
    # Origin is the jaw pin, the tine curves out (+X) and back to the tip.
    b.prism([Vector2(-0.06, 0.05), Vector2(0.07, 0.08), Vector2(0.27, -0.16), Vector2(0.27, -0.32),
        Vector2(0.02, -0.58), Vector2(0.13, -0.32), Vector2(0.12, -0.20), Vector2(-0.05, -0.05)],
        -0.075, 0.075, "white", "edge", 0.95, 0.0)


static func _col_hopper(b: Variant) -> void:
    _open_hopper(b, Vector3(0.36, 0.76, 0.68), Vector2(0.89, 0.68), Vector2(0.62, 0.44), 0.68, 0.09, "armor", "caution")
    # Welded ribs on the two visible faces.
    for x in [-0.12, 0.84]:
        b.face([Vector3(x - 0.05, 0.42, 1.14), Vector3(x + 0.05, 0.42, 1.14), Vector3(x + 0.05, 1.06, 1.375),
            Vector3(x - 0.05, 1.06, 1.375)], Vector3(0, 0, 1), "edge")


static func _col_heap(b: Variant) -> void:
    # Sorted scrap in the hopper: readable machine pieces over a dark bulk.
    var at := Vector3(0.36, 0.0, 0.68)
    b.loft([b._outline(0.72, 0.52, 0.12, at + Vector3(0, 0.84, 0)), b._outline(0.52, 0.34, 0.16, at + Vector3(0.03, 1.02, -0.05)),
        b._outline(0.20, 0.14, 0.05, at + Vector3(-0.04, 1.12, -0.08))], "rust", 0.62)
    b.push(at + Vector3(-0.34, 1.02, 0.16), Vector3(0.55, 0.4, 0.25))
    b.lathe(Vector3.ZERO, [[0.22, -0.05], [0.22, 0.05, "edge"], [0.08, 0.05, "edge", 1.1]], 9, "edge", true)
    b.pop()
    b.push(at + Vector3(0.32, 1.04, 0.06), Vector3(0.35, -0.5, -0.30))
    b.box(Vector3.ZERO, Vector3(0.44, 0.16, 0.30), "blue", 0.03, 0.0, "", 1.0, 0.0, true)
    b.pop()
    b.shaft(at + Vector3(-0.22, 1.00, -0.28), at + Vector3(0.34, 1.24, -0.18), 0.075, "armor_light", 7)
    b.push(at + Vector3(0.05, 1.05, 0.30), Vector3(0.62, 0.15, -0.15))
    b.box(Vector3.ZERO, Vector3(0.38, 0.05, 0.28), "armor_light", 0.0, 0.05, "", 1.0, 0.0, true)
    b.pop()


static func _col_lamps(b: Variant) -> void:
    # Both existing projectors get a real post and swan neck.
    # They stand outside the swept circle of the machine house and claw.
    # Broad posts: the 3px white facility contour needs a core to surround.
    b.box(Vector3(0.05, 1.86, -1.02), Vector3(0.25, 2.88, 0.22), "slate", 0.0, 0.05, "edge")
    b.tube([Vector3(0.05, 3.26, -1.02), Vector3(-0.38, 3.38, -0.22)], 0.085, "edge", 5, true)
    b.box(Vector3(1.10, 1.68, 1.07), Vector3(0.25, 2.52, 0.22), "slate", 0.0, 0.05, "edge")
    b.tube([Vector3(1.10, 2.90, 1.07), Vector3(0.92, 3.08, 1.40)], 0.085, "edge", 5, true)
    for q in [Vector3(0.05, 2.75, -0.905), Vector3(1.10, 2.45, 1.185)]:
        b.hazard(q, Vector2(0.14, 0.34), 1)
    b.box(Vector3(0.05, 0.46, -1.02), Vector3(0.20, 0.08, 0.18), "trim", 0.02)
    b.box(Vector3(1.06, 0.46, 1.02), Vector3(0.20, 0.08, 0.18), "trim", 0.02)


static func _col_conveyor(b: Variant) -> void:
    # Belt from beyond the left screen edge. Belt level and pickup plate
    # keep the exact heights used by the travelling parcel.
    var x0: float = -5.80
    var x1: float = -1.24
    var z: float = 1.28
    b.box(Vector3((x0 + x1) * 0.5, 0.80, z), Vector3(x1 - x0, 0.15, 1.70), "rubber", 0.0, 0.0, "void", 1.35)
    for s in [-1.0, 1.0]:
        var rz: float = z + s * 0.92
        b.box(Vector3((x0 + x1) * 0.5, 0.85, rz), Vector3(x1 - x0 + 0.08, 0.32, 0.13), "armor_light", 0.0, 0.0, "caution")
        for i in range(3):
            var x: float = -5.05 + float(i) * 1.62
            b.prism([Vector2(x - 0.24, -0.02), Vector2(x - 0.10, 0.68), Vector2(x + 0.10, 0.68), Vector2(x + 0.24, -0.02),
                Vector2(x + 0.11, -0.02), Vector2(x, 0.46), Vector2(x - 0.11, -0.02)], rz - 0.05, rz + 0.05, "slate", "", 1.0, 0.0)
    # Drive drum and geared motor at the pickup end.
    b.shaft(Vector3(x1 - 0.02, 0.76, z - 0.80), Vector3(x1 - 0.02, 0.76, z + 0.80), 0.115, "edge", 8)
    b.box(Vector3(-1.52, 0.62, z + 1.08), Vector3(0.46, 0.34, 0.22), "slate", 0.04)
    # Rising lip and raised loading plate.
    b.quad(Vector3(-1.66, 0.89, z + 0.61), Vector3(-1.66, 0.89, z - 0.61), Vector3(-1.332, 0.985, z - 0.61),
        Vector3(-1.332, 0.985, z + 0.61), Vector3(-0.35, 1, 0), "edge", 1.1)
    b.box(Vector3(-1.11, 0.86, z), Vector3(0.44, 0.32, 1.22), "slate", 0.03, 0.0, "armor_light")
    b.hazard(Vector3(-1.11, 0.88, z + 0.614), Vector2(0.40, 0.16), 2)


static func _col_parcel(b: Variant) -> void:
    # Broken gearbox: rusted housing with an exposed bright gear.
    b.box(Vector3(0, -0.01, 0), Vector3(0.44, 0.24, 0.40), "rust", 0.05, 0.10)
    b.push(Vector3(0.02, 0.10, 0.03), Vector3(0.30, 0, -0.35))
    b.lathe(Vector3.ZERO, [[0.17, 0.0], [0.17, 0.09, "edge"], [0.06, 0.09, "edge"], [0.06, 0.16, "gold"]], 7, "edge")
    b.pop()
    b.shaft(Vector3(-0.30, 0.0, -0.08), Vector3(0.05, 0.06, -0.05), 0.05, "edge", 5)


# -------------------------------------------------------------- SMELTER ----
static func _sm_furnace(b: Variant) -> void:
    b.lathe(Vector3(0, 0, -0.23), [[1.02, 0.42], [1.02, 0.60, "trim"], [0.88, 0.80, "slate"], [0.95, 0.84, "edge"],
        [0.95, 0.96, "edge"], [0.88, 1.00, "edge"], [0.90, 1.62, "armor"], [0.86, 2.12, "armor"],
        [0.97, 2.18, "edge"], [0.97, 2.36, "edge"], [0.86, 2.42, "edge"], [0.80, 2.46, "trim"], [0.80, 2.68, "void"],
        [0.87, 2.72, "slate"], [0.87, 2.84, "armor_light"], [0.50, 3.12, "armor_light"], [0.44, 3.12, "edge"],
        [0.44, 3.26, "trim"], [0.32, 3.30, "edge"]], 12, "armor")
    # Vertical shell staves break the plain barrel into readable plates.
    for i in [-3, -2, 2, 3]:
        b.push(Vector3(0, 0, -0.23), Vector3(0, float(i) * TAU / 12.0, 0))
        b.quad(Vector3(-0.055, 1.02, 0.872), Vector3(0.055, 1.02, 0.872), Vector3(0.055, 2.12, 0.842), Vector3(-0.055, 2.12, 0.842), Vector3.BACK, "trim")
        b.pop()


static func _sm_mouth(b: Variant) -> void:
    # Thick refractory arch. The roof of the opening is raised so the
    # downward camera still sees the whole flame.
    var outer: Array = _arch(0.96, 0.70, 2.40, 0.30)
    var inner: Array = _arch(0.63, 1.00, 2.10, 0.20)
    var z0: float = 0.52
    var z1: float = 1.20
    for j in range(outer.size()):
        var k: int = (j + 1) % outer.size()
        var a: Vector2 = outer[j]
        var c: Vector2 = outer[k]
        var n := Vector3(c.y - a.y, a.x - c.x, 0)
        var p: Vector2 = inner[j]
        var q: Vector2 = inner[k]
        b.quad(Vector3(a.x, a.y, z0), Vector3(c.x, c.y, z0), Vector3(c.x, c.y, z1 - 0.06), Vector3(a.x, a.y, z1 - 0.06), n, "slate")
        b.quad(Vector3(a.x, a.y, z1 - 0.06), Vector3(c.x, c.y, z1 - 0.06), Vector3(lerpf(c.x, q.x, 0.2), lerpf(c.y, q.y, 0.2), z1),
            Vector3(lerpf(a.x, p.x, 0.2), lerpf(a.y, p.y, 0.2), z1), n + Vector3(0, 0, 1), "edge", 1.1)
        b.quad(Vector3(lerpf(a.x, p.x, 0.2), lerpf(a.y, p.y, 0.2), z1), Vector3(lerpf(c.x, q.x, 0.2), lerpf(c.y, q.y, 0.2), z1),
            Vector3(q.x, q.y, z1), Vector3(p.x, p.y, z1), Vector3.BACK, "armor_light")
        b.quad(Vector3(p.x, p.y, z1), Vector3(q.x, q.y, z1), Vector3(q.x, q.y, 0.80), Vector3(p.x, p.y, 0.80), -n, "rust", 0.95)
    # Joint lines between the refractory blocks.
    for q in [[-0.80, 1.36, 0.0], [0.80, 1.36, 0.0], [-0.80, 1.86, 0.0], [0.80, 1.86, 0.0], [0.0, 2.25, PI * 0.5]]:
        b.push(Vector3(q[0], q[1], z1 + 0.004), Vector3(0, 0, q[2]))
        b.decal(Vector3.ZERO, Vector2(0.30, 0.035), "void")
        b.pop()
    b.decal(Vector3(0, 1.50, 0.80), Vector2(1.26, 1.30), "void", 0.7)
    # Hearth lip and tap spout, feeding the casting mould below.
    b.box(Vector3(0, 0.93, 1.16), Vector3(1.36, 0.14, 0.34), "rust", 0.03)
    # Bracket of the existing service projector (-0.86, 2.73, 0.92).
    b.tube([Vector3(-0.76, 2.26, 0.34), Vector3(-0.98, 2.58, 0.60), Vector3(-0.98, 2.92, 0.86), Vector3(-0.87, 2.92, 0.96)], 0.045, "edge", 5)
    b.tube([Vector3(0.39, 0.97, 1.20), Vector3(0.39, 0.93, 1.44)], 0.09, "rust", 5, true)


static func _arch(half: float, low: float, high: float, clip: float) -> Array:
    return [Vector2(-half, low), Vector2(half, low), Vector2(half, high - clip), Vector2(half - clip * 0.42, high - clip * 0.36),
        Vector2(half - clip * 1.2, high), Vector2(-half + clip * 1.2, high), Vector2(-half + clip * 0.42, high - clip * 0.36), Vector2(-half, high - clip)]


static func _sm_stack(b: Variant) -> void:
    # Free-standing flue; its collars match the furnace pressure bands.
    b.lathe(Vector3.ZERO, [[0.30, 0.42], [0.30, 0.60, "trim"], [0.23, 0.66, "slate"], [0.23, 2.60, "slate"],
        [0.32, 2.68, "rust"], [0.32, 2.88, "rust"], [0.23, 2.96, "rust"], [0.23, 3.66, "armor"],
        [0.33, 3.72, "edge"], [0.33, 3.84, "edge"], [0.23, 3.90, "edge"], [0.22, 4.12, "armor"],
        [0.29, 4.18, "trim"], [0.29, 4.40, "slate"], [0.20, 4.40, "edge", 1.1], [0.18, 4.05, "void"]], 8, "slate", false)


static func _sm_tank(b: Variant) -> void:
    # Coolant bottle with its return pipe up to the pressure cap.
    b.lathe(Vector3.ZERO, [[0.24, 0.42], [0.24, 0.56, "trim"], [0.21, 0.60, "trim"], [0.21, 1.50, "blue"], [0.24, 1.54, "edge"],
        [0.24, 1.66, "edge"], [0.12, 1.80, "blue"], [0.12, 1.88, "gold"]], 8, "blue")
    b.tube([Vector3(0, 1.84, 0), Vector3(0, 2.12, 0), Vector3(-0.22, 2.32, -0.02)], 0.055, "gold", 5)


static func _sm_charge(b: Variant) -> void:
    # Side charging: hopper, inclined throat and the arm carrying the hoist.
    _open_hopper(b, Vector3(-1.66, 1.17, 0.86), Vector2(0.35, 0.365), Vector2(0.18, 0.18), 0.54, 0.05, "armor", "caution")
    b.tube([Vector3(-1.66, 1.02, 0.80), Vector3(-1.42, 0.92, 0.60), Vector3(-0.72, 1.14, 0.22)], 0.16, "slate", 6)
    b.tube([Vector3(-1.66, 0.92, 0.92), Vector3(-1.50, 0.30, 0.86), Vector3(-1.10, 0.30, 0.76)], 0.06, "edge", 5)
    b.box(Vector3(-1.10, 0.62, 0.82), Vector3(0.24, 0.42, 0.26), "slate", 0.03, 0.0, "edge")


static func _sm_cast(b: Variant) -> void:
    # Casting trolley parked under the tap spout.
    var c := Vector3(0.39, 0, 1.62)
    b.box(c + Vector3(0, 0.62, 0), Vector3(0.62, 0.10, 0.62), "edge", 0.0)
    # Closed plinth: open legs in front of the fire glow became a scribble.
    # Its foot stays behind the ladle rim: the free strip in front of this
    # site is where the name plate of the storage bay is laid out.
    b.box(c + Vector3(0, 0.31, -0.13), Vector3(0.50, 0.54, 0.40), "slate")
    b.decal(c + Vector3(0, 0.34, 0.074), Vector2(0.34, 0.26), "void")
    for x in [-0.20, 0.20]:
        b.shaft(c + Vector3(x - 0.05, 0.10, 0.02), c + Vector3(x + 0.05, 0.10, 0.02), 0.10, "trim", 6)
    var o: Array = b._outline(0.31, 0.33, 0.0, c + Vector3(0, 0.98, 0))
    var i: Array = b._outline(0.235, 0.245, 0.0, c + Vector3(0, 0.98, 0))
    for j in range(4):
        var k: int = (j + 1) % 4
        var out: Vector3 = (o[j] + o[k]) * 0.5 - c
        out.y = 0.0
        var down := Vector3(0, -0.31, 0)
        b.quad(o[j] + down, o[k] + down, o[k], o[j], out, "rust")
        b.quad(o[j], o[k], i[k], i[j], Vector3.UP, "rust", 1.25)
        b.quad(i[j], i[k], i[k] + Vector3(0, -0.08, 0), i[j] + Vector3(0, -0.08, 0), -out, "void")
    b.face(b._outline(0.235, 0.245, 0.0, c + Vector3(0, 0.90, 0)), Vector3.UP, "void")


static func _ingot(b: Variant) -> void:
    b.box(Vector3.ZERO, Vector3(0.43, 0.14, 0.18), "edge", 0.0, 0.0, "white", 1.0, 0.035)


static func _chunk(b: Variant) -> void:
    b.push(Vector3.ZERO, Vector3(0.3, 0.5, 0.2))
    b.box(Vector3.ZERO, Vector3(0.20, 0.17, 0.26), "rust", 0.04, 0.05, "edge", 1.0, 0.0, true)
    b.pop()


# ------------------------------------------------------------- RECYCLER ----
static func _rc_frame(b: Variant) -> void:
    # Two side castings carrying both cutter shafts. Local X of the profile
    # is depth, so the plates run front to back.
    for s in [-1.0, 1.0]:
        b.push(Vector3(s * 0.97, 0, 0), Vector3(0, s * PI * 0.5, 0))
        var d: float = -s
        b.prism([Vector2(d * -1.02, 0.42), Vector2(d * -1.02, 1.50), Vector2(d * -0.80, 1.80), Vector2(d * 0.86, 1.80),
            Vector2(d * 1.04, 1.58), Vector2(d * 1.04, 0.90), Vector2(d * 1.14, 0.70), Vector2(d * 1.14, 0.42)],
            0.0, 0.27, "armor", "armor", 1.0, 0.06, true)
        for z in [-0.17, 0.61]:
            b.push(Vector3(d * z, 1.37, 0.27), Vector3(PI * 0.5, 0, 0))
            b.lathe(Vector3.ZERO, [[0.30, 0.0], [0.27, 0.09, "edge"], [0.13, 0.09, "edge", 1.1], [0.13, 0.15, "trim"]], 8, "edge")
            b.pop()
        b.panel(Vector3(d * 0.15, 0.72, 0.27), Vector2(1.30, 0.34), 0.05, 0.03, "edge", "trim")
        b.pop()
    # Rear cross wall closes the cutting chamber.
    b.box(Vector3(0, 1.00, -0.78), Vector3(1.96, 1.16, 0.30), "slate", 0.0)
    b.quad(Vector3(-0.97, 0.90, 0.34), Vector3(0.97, 0.90, 0.34), Vector3(0.97, 0.90, -0.63), Vector3(-0.97, 0.90, -0.63), Vector3.UP, "void", 0.7)


static func _rc_hopper(b: Variant) -> void:
    # Open-front funnel: flared cheeks and the rear gravity slope.
    for s in [-1.0, 1.0]:
        var lo_b := Vector3(s * 0.96, 1.80, -0.55)
        var lo_f := Vector3(s * 0.96, 1.80, 0.92)
        var hi_b := Vector3(s * 1.22, 2.46, -1.16)
        var hi_f := Vector3(s * 1.22, 2.46, 1.10)
        var t := Vector3(s * 0.09, 0, 0)
        b.quad(lo_b, lo_f, hi_f, hi_b, Vector3(-s, 0.4, 0), "armor_light", 0.86)
        b.quad(lo_b + t, lo_f + t, hi_f + t, hi_b + t, Vector3(s, -0.3, 0), "armor")
        b.quad(lo_f, lo_f + t, hi_f + t, hi_f, Vector3(0, 0, 1), "edge")
        # Wear stripe polished by falling scrap.
        b.quad(lo_b.lerp(hi_b, 0.08) - t * 0.06, lo_f.lerp(hi_f, 0.08) - t * 0.06, lo_f.lerp(hi_f, 0.26) - t * 0.06,
            lo_b.lerp(hi_b, 0.26) - t * 0.06, Vector3(-s, 0.4, 0), "edge", 1.1)
    b.quad(Vector3(-0.96, 1.66, -0.45), Vector3(0.96, 1.66, -0.45), Vector3(1.22, 2.46, -1.16), Vector3(-1.22, 2.46, -1.16), Vector3(0, 1, 1), "armor_light", 0.72)
    b.quad(Vector3(-0.96, 1.60, -0.62), Vector3(0.96, 1.60, -0.62), Vector3(1.22, 2.40, -1.24), Vector3(-1.22, 2.40, -1.24), Vector3(0, -0.4, -1), "slate")
    for i in range(4):
        var u: float = -0.72 + float(i) * 0.48
        b.quad(Vector3(u - 0.025, 1.70, -0.475), Vector3(u + 0.025, 1.70, -0.475), Vector3(u * 1.2 + 0.03, 2.42, -1.115), Vector3(u * 1.2 - 0.03, 2.42, -1.115), Vector3(0, 1, 1), "trim")
    b.tube([Vector3(-1.27, 2.47, 1.12), Vector3(-1.27, 2.47, -1.20), Vector3(1.27, 2.47, -1.20), Vector3(1.27, 2.47, 1.12)], 0.085, "caution", 4, true)
    # Bracket for the two existing jaw projectors.
    for s in [-1.0, 1.0]:
        b.tube([Vector3(s * 1.24, 2.50, 1.02), Vector3(s * 1.12, 2.74, 1.22), Vector3(s * 0.92, 2.70, 1.36)], 0.04, "edge", 5)


# One cutter shaft with four hooked discs. Origin on the shaft axis.
static func _rc_cutter(b: Variant) -> void:
    b.spinning = true
    b.shaft(Vector3(-0.98, 0, 0), Vector3(0.98, 0, 0), 0.17, "trim", 8, false)
    for i in range(4):
        var x: float = -0.80 + float(i) * 0.46
        b.push(Vector3(x, 0, 0), Vector3(0, PI * 0.5, 0))
        # Red-oxide saw wheel with seven steel teeth and a bright hub. The
        # broad coloured face is what identifies a cutter at 30px.
        var points: Array = []
        for tooth in range(7):
            var a: float = TAU * float(tooth) / 7.0 + float(i) * 0.42
            for q in [[0.35, 0.0], [0.47, 0.30], [0.36, 0.46]]:
                points.append(Vector2(cos(a + float(q[1])), sin(a + float(q[1]))) * float(q[0]))
        b.prism(points, -0.06, 0.06, "edge", "rust", 0.9, 0.0, true, 1.9)
        # Collar between neighbouring discs.
        b.pop()
        b.shaft(Vector3(x - 0.12, 0, 0), Vector3(x + 0.12, 0, 0), 0.20, "edge", 8, true, -1.0, 0.8)


static func _rc_chute(b: Variant) -> void:
    # Discharge apron, same slope as the recovered parts already use.
    var y0: float = 1.045
    var y1: float = 0.625
    var z0: float = 0.36
    var z1: float = 1.52
    b.quad(Vector3(-0.74, y0, z0), Vector3(0.74, y0, z0), Vector3(0.74, y1, z1), Vector3(-0.74, y1, z1), Vector3(0, 1, 0.4), "edge", 0.95)
    for u in [-0.37, 0.0, 0.37]:
        b.quad(Vector3(u - 0.03, y0 + 0.005, z0), Vector3(u + 0.03, y0 + 0.005, z0), Vector3(u + 0.03, y1 + 0.005, z1), Vector3(u - 0.03, y1 + 0.005, z1), Vector3(0, 1, 0.4), "slate")
    for s in [-1.0, 1.0]:
        var x: float = s * 0.74
        var w: float = s * 0.12
        var a := Vector3(x, y0 + 0.16, z0)
        var c := Vector3(x, y1 + 0.16, z1)
        var o := Vector3(w, 0, 0)
        var foot := Vector3(0, -0.30, 0)
        b.quad(a, c, c + o, a + o, Vector3.UP, "armor_light", 1.1)
        b.quad(a, c, c + foot, a + foot, Vector3(-s, 0, 0), "slate")
        b.quad(a + o, c + o, c + o + foot, a + o + foot, Vector3(s, 0, 0), "armor")
        b.quad(c, c + o, c + o + foot, c + foot, Vector3.BACK, "armor_light")
    b.quad(Vector3(-0.74, y1, z1), Vector3(0.74, y1, z1), Vector3(0.74, y1 - 0.14, z1 + 0.01), Vector3(-0.74, y1 - 0.14, z1 + 0.01), Vector3.BACK, "caution")
    b.quad(Vector3(-0.86, y1 - 0.14, z1 - 0.04), Vector3(0.86, y1 - 0.14, z1 - 0.04), Vector3(0.86, 0.40, 1.15), Vector3(-0.86, 0.40, 1.15), Vector3(0, -0.2, 1), "trim")


static func _rc_drive(b: Variant) -> void:
    # Finned motor on the outer flank with its gear case to the shafts.
    b.box(Vector3(1.40, 0.36, -0.18), Vector3(0.40, 0.42, 1.02), "trim", 0.0)
    b.push(Vector3(1.42, 0.80, -0.72), Vector3(PI * 0.5, 0, 0))
    var fins: Array = [[0.17, 0.0], [0.24, 0.02, "slate"]]
    for i in range(5):
        var y: float = 0.06 + float(i) * 0.15
        fins.append_array([[0.24, y + 0.07, "blue"], [0.19, y + 0.08, "blue"], [0.19, y + 0.14, "trim"], [0.24, y + 0.15, "blue"]])
    fins.append_array([[0.24, 0.86, "edge"], [0.15, 0.94, "edge"]])
    b.lathe(Vector3.ZERO, fins, 8, "blue")
    b.pop()


static func _rc_control(b: Variant) -> void:
    b.box(Vector3(1.13, 0.82, 1.20), Vector3(0.30, 0.84, 0.26), "slate", 0.05, 0.0, "armor_light")


# ------------------------------------------------------------ GENERATOR ----
static func _gn_cradle(b: Variant) -> void:
    # Bed, two bearing stands and the rear half of the stator shell.
    b.box(Vector3(-0.25, 0.56, 0.26), Vector3(2.18, 0.30, 1.56), "slate", 0.05, 0.08, "armor")
    for x in [-1.23, 0.50]:
        b.push(Vector3(x, 0, 0), Vector3(0, PI * 0.5, 0))
        b.prism([Vector2(-1.03, 0.68), Vector2(-0.97, 1.62), Vector2(-0.70, 2.00), Vector2(-0.29, 2.13), Vector2(0.12, 2.00),
            Vector2(0.38, 1.66), Vector2(0.46, 0.68)], 0.0, 0.23, "armor_light", "", 1.0, 0.045)
        b.pop()
    for q in [[0.73, 1.0], [-1.23, -1.0]]:
        b.push(Vector3(q[0], 1.43, 0.29), Vector3(0, 0, -PI * 0.5 * float(q[1])))
        b.lathe(Vector3.ZERO, [[0.34, 0.0], [0.30, 0.10, "edge"], [0.15, 0.10, "edge", 1.1], [0.13, 0.20, "gold"]], 10, "edge")
        b.pop()
    b.shaft(Vector3(0.84, 1.43, 0.29), Vector3(0.90, 1.43, 0.29), 0.12, "gold", 8)
    # Stator: a segmented trough behind and below the turning core.
    for i in range(5):
        var a0: float = deg_to_rad(150.0 + float(i) * 30.0)
        var a1: float = a0 + deg_to_rad(30.0)
        var r := 0.70
        var p := Vector3(0, 1.43 + cos(a0) * -r, 0.29 + sin(a0) * r)
        var q2 := Vector3(0, 1.43 + cos(a1) * -r, 0.29 + sin(a1) * r)
        b.quad(Vector3(-1.02, p.y, p.z), Vector3(0.52, p.y, p.z), Vector3(0.52, q2.y, q2.z), Vector3(-1.02, q2.y, q2.z),
            Vector3(0, 1.43 - (p.y + q2.y) * 0.5, 0.29 - (p.z + q2.z) * 0.5), "slate")


static func _gn_rotor(b: Variant) -> void:
    # Six salient poles, copper and blue in turn, wound on a steel core.
    b.spinning = true
    b.shaft(Vector3(-0.73, 0, 0), Vector3(0.73, 0, 0), 0.40, "trim", 6, false)
    for i in range(6):
        b.push(Vector3.ZERO, Vector3(TAU * float(i) / 6.0, 0, 0))
        b.box(Vector3(0, 0.47, 0), Vector3(1.40, 0.20, 0.34), "gold" if i % 2 == 0 else "blue", 0.045, 0.0, "", 1.25)
        for x in [-0.36, 0.0, 0.36]:
            b.quad(Vector3(x - 0.03, 0.574, -0.12), Vector3(x + 0.03, 0.574, -0.12), Vector3(x + 0.03, 0.574, 0.12), Vector3(x - 0.03, 0.574, 0.12), Vector3.UP, "trim")
        b.pop()
    for x in [-0.72, 0.66]:
        b.push(Vector3(x, 0, 0), Vector3(0, 0, -PI * 0.5))
        b.lathe(Vector3.ZERO, [[0.60, 0.0, "edge"], [0.60, 0.06, "edge"]], 12, "edge", true, true)
        b.pop()


static func _gn_rotor_glow(b: Variant) -> void:
    # Thin charge line in every second slot; it travels with the rotor.
    for i in range(3):
        b.push(Vector3.ZERO, Vector3(TAU * (float(i) + 0.25) / 3.0, 0, 0))
        b.box(Vector3(0, 0.43, 0), Vector3(1.30, 0.06, 0.055), "blue_light")
        b.pop()


static func _gn_grille(b: Variant) -> void:
    # Low terminal housing in front of the bed. It ends below the rotor, so
    # copper and blue poles stay open; light escapes only from three slots
    # at y = 0.68 + 0.105 i (matched by the FX strips).
    b.box(Vector3(-0.27, 0.76, 1.01), Vector3(1.86, 0.50, 0.26), "armor", 0.05, 0.06, "armor_light")
    for i in range(3):
        b.decal(Vector3(-0.27, 0.68 + float(i) * 0.105, 1.143), Vector2(1.52, 0.062), "void", 0.7)


static func _gn_transformer(b: Variant) -> void:
    # Oil tank behind the rotor; three porcelain bushings on top.
    # No bus wire between them: its loops became white contour holes.
    b.box(Vector3(-0.14, 1.27, -0.74), Vector3(1.66, 1.70, 0.56), "slate", 0.06, 0.06, "armor")
    for x in [-0.76, -0.14, 0.48]:
        b.lathe(Vector3(x, 0, -0.70), [[0.24, 2.10], [0.24, 2.18, "trim"], [0.23, 2.30, "white"],
            [0.12, 2.36, "white", 0.7], [0.19, 2.48, "white"], [0.10, 2.54, "white", 0.7], [0.10, 2.66, "gold"]], 6, "white")


static func _gn_cabinet(b: Variant) -> void:
    # Switchgear cabinet: framed gauge, cooling intake, side access doors.
    b.box(Vector3(1.22, 1.56, -0.29), Vector3(0.78, 2.24, 1.31), "armor", 0.08, 0.07, "armor_light")
    b.panel(Vector3(1.22, 1.88, 0.368), Vector2(0.70, 0.74), 0.07, 0.10, "armor_light", "void")
    # Load meter field: three travelling bars sit on this dark plate.
    b.panel(Vector3(1.22, 1.13, 0.368), Vector2(0.62, 0.56), 0.05, 0.05, "armor_light", "void")
    b.hazard(Vector3(1.22, 0.66, 0.372), Vector2(0.60, 0.12), 4)
    b.push(Vector3(1.612, 0, -0.29), Vector3(0, PI * 0.5, 0))
    for s in [-1.0, 1.0]:
        b.panel(Vector3(s * 0.30, 1.52, 0), Vector2(0.52, 1.78), 0.06, 0.03, "armor_light", "slate")
        b.decal(Vector3(s * 0.12, 1.50, 0.012), Vector2(0.05, 0.26), "gold")
    b.pop()
    b.lathe(Vector3(1.22, 0, -0.61), [[0.17, 2.64], [0.17, 2.74, "trim"], [0.10, 2.78, "white"]], 7, "trim")
    b.tube([Vector3(1.40, 0.60, 0.36), Vector3(1.40, 0.49, 0.62), Vector3(1.40, 0.49, 0.96), Vector3(1.40, 0.36, 1.08)], 0.065, "rubber", 5, true)


static func _gn_cooler(b: Variant) -> void:
    # Coolant tower. Fin gaps at y=2.98/3.14 stay open for the light strips.
    b.lathe(Vector3(-1.20, 0, -0.62), [[0.26, 0.42], [0.26, 0.80, "trim"], [0.17, 0.90, "slate"], [0.17, 2.30, "armor"], [0.24, 2.36, "edge"], [0.24, 2.82, "slate"]], 8, "slate")
    for i in range(3):
        b.box(Vector3(-1.20, 2.90 + float(i) * 0.16, -0.57), Vector3(0.66, 0.085, 0.68), "edge", 0.0, 0.12, "white", 0.9, 0.0, true)
    b.box(Vector3(-1.20, 3.04, -0.57), Vector3(0.44, 0.40, 0.44), "trim")
    b.tube([Vector3(-1.20, 2.10, -0.50), Vector3(-1.20, 2.10, -0.20), Vector3(-1.20, 1.70, 0.12)], 0.06, "gold", 5)


# -------------------------------------------------------------- STORAGE ----
static func _st_rack(b: Variant) -> void:
    for s in [-1.0, 1.0]:
        for z in [-1.00, 0.22]:
            b.box(Vector3(s * 1.13, 1.55, z), Vector3(0.14, 2.28, 0.14), "edge")
        # Closed side sheets: open bracing turned into white contour noise.
        b.box(Vector3(s * 1.13, 1.62, -0.39), Vector3(0.07, 2.02, 1.10), "armor")
        for z in [-0.70, -0.39, -0.08]:
            b.box(Vector3(s * 1.13, 1.62, z), Vector3(0.11, 1.90, 0.08), "slate")
        b.box(Vector3(s * 1.13, 2.66, -0.39), Vector3(0.14, 0.10, 1.36), "edge")
        # Lamp arms end inside the two existing loading projectors.
        b.tube([Vector3(s * 1.13, 2.62, 0.22), Vector3(s * 1.12, 2.98, 0.50), Vector3(s * 1.11, 2.98, 1.02)], 0.075, "edge", 5)
    # Folded sheet back wall: gives the stored cases one quiet ground.
    for i in range(8):
        var x: float = -0.94 + float(i) * 0.27
        b.quad(Vector3(x - 0.135, 0.66, -0.98), Vector3(x - 0.05, 0.66, -0.93), Vector3(x - 0.05, 2.58, -0.93), Vector3(x - 0.135, 2.58, -0.98), Vector3.BACK, "armor", 0.95)
        b.quad(Vector3(x - 0.05, 0.66, -0.93), Vector3(x + 0.05, 0.66, -0.93), Vector3(x + 0.05, 2.58, -0.93), Vector3(x - 0.05, 2.58, -0.93), Vector3.BACK, "armor", 1.2)
        b.quad(Vector3(x + 0.05, 0.66, -0.93), Vector3(x + 0.135, 0.66, -0.98), Vector3(x + 0.135, 2.58, -0.98), Vector3(x + 0.05, 2.58, -0.93), Vector3.BACK, "armor", 0.8)
    for y in [0.68, 1.59]:
        b.box(Vector3(0, y, -0.39), Vector3(2.30, 0.14, 1.20), "slate", 0.0, 0.0, "trim")
        b.box(Vector3(0, y, 0.27), Vector3(2.40, 0.17, 0.09), "caution", 0.025)
    b.box(Vector3(0, 2.63, -0.97), Vector3(2.30, 0.16, 0.14), "edge")


static func _st_apron(b: Variant) -> void:
    # Roller table: shows where a delivered case is pushed into the bay.
    b.box(Vector3(0.22, 0.52, 0.76), Vector3(1.90, 0.20, 0.72), "slate", 0.03, 0.0, "void")
    for i in range(7):
        var x: float = -0.59 + float(i) * 0.27
        b.shaft(Vector3(x, 0.63, 0.46), Vector3(x, 0.63, 1.06), 0.10, "trim", 8, false)
    for z in [0.42, 1.10]:
        b.box(Vector3(0.22, 0.66, z), Vector3(1.94, 0.14, 0.07), "caution", 0.02)


static func _st_mast(b: Variant) -> void:
    # Single lift mast BEHIND the platform, so it never crosses the stock.
    b.box(Vector3(-1.20, 1.36, 0.74), Vector3(0.24, 1.90, 0.13), "armor_light", 0.0)
    b.decal(Vector3(-1.20, 1.36, 0.808), Vector2(0.10, 1.80), "void")
    b.box(Vector3(-1.20, 2.40, 0.82), Vector3(0.36, 0.24, 0.40), "slate", 0.05, 0.05, "armor_light")
    b.shaft(Vector3(-1.34, 2.38, 1.02), Vector3(-1.06, 2.38, 1.02), 0.10, "caution", 8)


static func _st_tray(b: Variant) -> void:
    b.box(Vector3(0, 0, 0), Vector3(0.62, 0.14, 0.66), "caution", 0.03, 0.0, "gold", 1.0, 0.0, true)
    b.box(Vector3(0, 0.20, -0.31), Vector3(0.40, 0.44, 0.06), "slate")


# Transport case 0.94 x 0.58 x 0.90, resting on y = -0.29.
static func _case(b: Variant, body: String, cap: String, label: String) -> void:
    b.box(Vector3(0, -0.055, 0), Vector3(0.88, 0.47, 0.84), body, 0.0, 0.0)
    b.box(Vector3(0, 0.235, 0), Vector3(0.94, 0.11, 0.90), body, 0.045, 0.06, "", 1.2)
    # Corner posts, forklift feet and a central strap give it scale.
    for s in [-1.0, 1.0]:
        b.box(Vector3(s * 0.415, -0.055, 0.405), Vector3(0.11, 0.47, 0.09), cap)
        b.box(Vector3(s * 0.415, -0.055, -0.405), Vector3(0.11, 0.47, 0.09), cap)
        b.box(Vector3(s * 0.24, -0.265, 0.40), Vector3(0.20, 0.05, 0.10), "void")
    b.decal(Vector3(0.0, 0.10, 0.424), Vector2(0.16, 0.16), "edge", 1.1)
    b.decal(Vector3(-0.17, -0.10, 0.424), Vector2(0.26, 0.17), label)
    b.quad(Vector3(-0.09, 0.2925, 0.41), Vector3(0.09, 0.2925, 0.41), Vector3(0.09, 0.2925, -0.41), Vector3(-0.09, 0.2925, -0.41), Vector3.UP, cap)
    for s in [-1.0, 1.0]:
        b.push(Vector3(s * 0.444, -0.04, 0), Vector3(0, s * PI * 0.5, 0))
        b.decal(Vector3.ZERO, Vector2(0.34, 0.15), "void", 1.1)
        b.pop()


static func _case_drums(b: Variant) -> void:
    # Two sealed drums strapped to a pallet, same envelope as a case.
    b.box(Vector3(0, -0.245, 0), Vector3(0.92, 0.09, 0.80), "rust")
    for s in [-1.0, 1.0]:
        b.lathe(Vector3(s * 0.23, 0, 0), [[0.21, -0.20], [0.22, -0.18, "blue"], [0.21, -0.03, "blue"], [0.23, 0.0, "edge"], [0.21, 0.03, "blue"],
            [0.21, 0.22, "blue"], [0.225, 0.24, "edge"], [0.225, 0.29, "edge"], [0.18, 0.29, "edge"], [0.18, 0.26, "trim"]], 9, "trim")


# ------------------------------------------------------- BUILD_TERMINAL ----
static func _tm_frame(b: Variant) -> void:
    for s in [-1.0, 1.0]:
        b.box(Vector3(s * 0.86, 1.72, -0.56), Vector3(0.40, 2.60, 0.62), "slate", 0.05, 0.05, "armor_light", 1.0, 0.03)
        b.box(Vector3(s * 0.87, 0.58, -0.28), Vector3(0.42, 0.32, 1.10), "slate", 0.06, 0.06, "armor")
    b.box(Vector3(0, 1.94, -0.10), Vector3(1.90, 1.52, 0.50), "armor", 0.05)
    # Deep bezel around the unchanged live display (front plane z=0.58).
    b.panel(Vector3(0, 1.94, 0.15), Vector2(1.94, 1.44), 0.205, 0.42, "armor_light", "void", 0.14)
    # Short visor, raised enough not to cut the display from above.
    b.push(Vector3.ZERO, Vector3(0, PI * 0.5, 0))
    b.prism([Vector2(-0.72, 2.74), Vector2(-0.68, 2.84), Vector2(0.14, 2.96), Vector2(0.14, 2.68), Vector2(-0.50, 2.66)], -0.99, 0.99, "armor_light", "slate", 1.0, 0.03)
    b.pop()
    # Visor top: two seams, exhaust slots and a survey stripe at the lip.
    for x in [-0.50, 0.50]:
        b.quad(Vector3(x - 0.02, 2.85, 0.64), Vector3(x + 0.02, 2.85, 0.64), Vector3(x + 0.02, 2.957, -0.08), Vector3(x - 0.02, 2.957, -0.08), Vector3.UP, "trim")
    for i in range(3):
        var z: float = 0.42 - float(i) * 0.17
        var y: float = 2.846 + (0.68 - z) * 0.1463
        b.quad(Vector3(-0.34, y, z), Vector3(0.34, y, z), Vector3(0.34, y + 0.012, z - 0.085), Vector3(-0.34, y + 0.012, z - 0.085), Vector3.UP, "void")
    for s in [-1.0, 1.0]:
        b.quad(Vector3(s * 0.75 - 0.20, 2.850, 0.655), Vector3(s * 0.75 + 0.20, 2.850, 0.655), Vector3(s * 0.75 + 0.20, 2.866, 0.545), Vector3(s * 0.75 - 0.20, 2.866, 0.545), Vector3.UP, "caution")
    # Right flank: cooling intake seen by the BASE camera.
    b.push(Vector3(1.062, 1.90, -0.56), Vector3(0, PI * 0.5, 0))
    b.louver(Vector3.ZERO, Vector2(0.44, 1.30), 6, 0.04, "edge")
    b.pop()


static func _tm_crane(b: Variant) -> void:
    # Light gantry above the screen: beam, trolley and survey camera.
    for s in [-1.0, 1.0]:
        b.box(Vector3(s * 0.86, 3.16, -0.56), Vector3(0.24, 0.34, 0.34), "trim", 0.04)
    b.box(Vector3(0, 2.96, -0.60), Vector3(1.60, 0.72, 0.12), "slate")
    for i in range(6):
        var x: float = -0.62 + float(i) * 0.25
        var lean: float = 0.09 if i % 2 == 0 else -0.09
        b.quad(Vector3(x - lean - 0.03, 2.94, -0.536), Vector3(x - lean + 0.03, 2.94, -0.536), Vector3(x + lean + 0.03, 3.28, -0.536), Vector3(x + lean - 0.03, 3.28, -0.536), Vector3.BACK, "caution")
    b.girder(Vector3(-1.06, 3.38, -0.56), Vector3(1.06, 3.38, -0.56), Vector2(0.22, 0.20), Vector2(0.22, 0.20), "caution", Vector3.UP, 0.2)
    b.box(Vector3(0.18, 3.38, -0.54), Vector3(0.44, 0.34, 0.42), "slate", 0.05, 0.05, "armor_light")
    b.tube([Vector3(-0.76, 3.30, -0.44), Vector3(-0.76, 3.12, -0.24), Vector3(-0.76, 2.98, -0.16)], 0.05, "edge", 5)


static func _tm_jig(b: Variant) -> void:
    # Welding table with T-slots, corner clamps and an operator lectern.
    b.box(Vector3(-0.02, 0.62, 0.54), Vector3(1.58, 0.38, 0.98), "slate", 0.045, 0.08, "edge")
    for x in [-0.55, -0.15, 0.25]:
        b.quad(Vector3(x - 0.022, 0.815, 0.12), Vector3(x + 0.022, 0.815, 0.12), Vector3(x + 0.022, 0.815, 0.96), Vector3(x - 0.022, 0.815, 0.96), Vector3.UP, "void")
    b.hazard(Vector3(-0.02, 0.63, 1.034), Vector2(1.30, 0.14), 6)
    b.push(Vector3(-0.88, 0, 0.44), Vector3(0, PI * 0.5, 0))
    b.prism([Vector2(-0.22, 0.42), Vector2(-0.22, 0.98), Vector2(0.16, 1.22), Vector2(0.20, 0.42)], -0.13, 0.13, "armor_light", "slate", 1.0, 0.02)
    b.pop()


static func _tm_module(b: Variant) -> void:
    # The workpiece: a building frame in progress. Four posts, one brace.
    b.box(Vector3(0, 0.86, 0), Vector3(0.84, 0.09, 0.70), "white", 0.02, 0.0, "edge", 0.9)
    for x in [-0.33, 0.33]:
        for z in [-0.26, 0.26]:
            b.box(Vector3(x, 0.99, z), Vector3(0.10, 0.20, 0.10), "white", 0.0, 0.0, "", 1.05)
    b.tube([Vector3(-0.33, 0.91, 0.26), Vector3(0.33, 1.07, 0.26)], 0.03, "caution", 4)


static func _tm_module_cap(b: Variant) -> void:
    # Descending roof frame with an open centre, lowered onto the posts.
    for s in [-1.0, 1.0]:
        b.box(Vector3(s * 0.33, 0, 0), Vector3(0.12, 0.10, 0.66), "caution", 0.015, 0.0, "", 1.0, 0.0, true)
        b.box(Vector3(0, 0, s * 0.27), Vector3(0.56, 0.10, 0.12), "caution", 0.015, 0.0, "", 1.0, 0.0, true)


static func _tm_arm_base(b: Variant) -> void:
    b.lathe(Vector3(0.79, 0, 0.37), [[0.25, 0.76], [0.25, 0.92, "trim"], [0.17, 1.00, "slate"], [0.17, 1.12, "armor_light"]], 8, "trim")
    b.shaft(Vector3(0.64, 1.16, 0.37), Vector3(0.94, 1.16, 0.37), 0.13, "slate", 8)
    b.girder(Vector3(0.79, 1.16, 0.37), Vector3(0.74, 1.41, 0.78), Vector2(0.19, 0.21), Vector2(0.16, 0.17), "white", Vector3.UP, 0.2, "", 0.9)


static func _tm_arm_fore(b: Variant) -> void:
    # Origin is the elbow pivot (0.74,1.41,0.78). Everything beyond it
    # turns as one rigid forearm with wrist and two gold jaws.
    b.push_axis(Vector3.ZERO, Vector3(0, 0, 1))
    b.lathe(Vector3.ZERO, [[0.14, -0.14, "slate"], [0.14, 0.14, "slate"], [0.08, 0.17, "caution"]], 8, "caution", true, true)
    b.pop()
    var hand := Vector3(-0.68, 0.0, -0.21)
    b.girder(Vector3(-0.06, 0, -0.02), hand, Vector2(0.15, 0.17), Vector2(0.12, 0.13), "white", Vector3.UP, 0.2, "", 0.9)
    b.lathe(hand, [[0.10, -0.12, "trim"], [0.12, -0.02, "trim"], [0.12, 0.09, "slate"]], 8, "slate", true, true)
    for s in [-1.0, 1.0]:
        b.box(hand + Vector3(s * 0.07, -0.19, 0), Vector3(0.045, 0.16, 0.10), "caution")


# ---------------------------------------------------------------- NEXUS ----
static func _nx_core(b: Variant) -> void:
    b.box(Vector3(0, 0.51, -0.02), Vector3(5.86, 0.26, 5.04), "slate", 0.05, 0.20, "armor")
    b.box(Vector3(0, 2.32, -0.87), Vector3(5.68, 3.60, 3.30), "armor", 0.0, 0.18)


static func _nx_wing(b: Variant) -> void:
    # Front wing as one armoured casting: two stacked cassettes with sunken
    # fields, a cable trench between them and a waist band. Built for +X;
    # the caller mirrors it by turning the frame, so it is symmetric.
    b.box(Vector3(0, 2.31, 1.65), Vector3(1.66, 3.42, 1.98), "armor", 0.0, 0.10)
    b.panel(Vector3(0, 3.02, 2.645), Vector2(1.16, 1.24), 0.13, 0.13, "armor_light", "armor", 0.16, 0.95)
    b.panel(Vector3(0, 1.46, 2.645), Vector2(1.16, 1.42), 0.13, 0.13, "armor_light", "armor", 0.16, 0.95)
    b.box(Vector3(0, 2.29, 2.70), Vector3(1.50, 0.12, 0.10), "edge")
    for x in [-0.26, 0.0, 0.26]:
        b.decal(Vector3(x, 1.22, 2.668), Vector2(0.12, 0.52), "trim")
    b.decal(Vector3(0, 1.84, 2.668), Vector2(0.72, 0.10), "caution", 0.9)


static func _nx_buttress(b: Variant) -> void:
    # Load path from roof to ground, widening at the foot. Local +X is the
    # outside; the mirrored side uses the mirrored kind frame.
    for s in [-1.0, 1.0]:
        b.push(Vector3.ZERO, Vector3.ZERO, Vector3(s, 1, 1))
        b.prism([Vector2(2.42, 0.42), Vector2(3.10, 0.42), Vector2(3.10, 0.86), Vector2(2.92, 1.12), Vector2(2.80, 3.40),
            Vector2(2.98, 3.70), Vector2(2.98, 4.06), Vector2(2.42, 4.06)], 1.98, 2.80, "slate", "slate", 1.0, 0.07)
        b.decal(Vector3(2.61, 2.30, 2.805), Vector2(0.13, 1.80), "armor_light")
        b.decal(Vector3(2.74, 0.64, 2.805), Vector2(0.42, 0.18), "caution", 0.9)
        b.pop()


static func _nx_side(b: Variant) -> void:
    # Both flanks: louvred cooling bay and a framed service door.
    for s in [-1.0, 1.0]:
        b.push(Vector3(s * 2.845, 0, 0), Vector3(0, s * PI * 0.5, 0))
        var d: float = -s
        b.panel(Vector3(d * 0.15, 2.52, 0), Vector2(1.96, 1.50), 0.13, 0.20, "armor_light", "void", 0.14)
        b.louver(Vector3(d * 0.15, 2.52, 0.04), Vector2(1.66, 1.20), 5, 0.13, "edge")
        b.panel(Vector3(d * -1.54, 1.62, 0), Vector2(1.04, 1.96), 0.11, 0.14, "armor_light", "slate", 0.12)
        b.decal(Vector3(d * -1.26, 1.60, 0.045), Vector2(0.09, 0.34), "gold")
        b.pop()


static func _nx_lintel(b: Variant) -> void:
    # Shutter cassette and insignia brow. Interior stays open for the
    # five stored shutter sections (y 2.98 to 3.60).
    b.box(Vector3(0, 3.98, 0.95), Vector3(2.74, 0.22, 1.60), "armor")
    b.panel(Vector3(0, 3.36, 3.03), Vector2(2.44, 0.74), 0.09, 0.10, "armor_light", "slate", 0.10)
    for s in [-1.0, 1.0]:
        b.box(Vector3(s * 1.20, 3.33, 2.36), Vector3(0.10, 0.74, 1.42), "slate")
        b.decal(Vector3(s * 0.86, 3.36, 3.05), Vector2(0.34, 0.10), "gold")
    b.box(Vector3(0, 3.72, 2.42), Vector3(2.50, 0.10, 1.44), "armor", 0.0, 0.0, "edge")
    # Insignia field leans forward beneath the roof edge.
    b.push(Vector3.ZERO, Vector3(0, PI * 0.5, 0))
    b.prism([Vector2(-2.80, 3.62), Vector2(-2.72, 4.10), Vector2(-2.30, 4.10), Vector2(-2.30, 3.62)], -0.66, 0.66, "trim", "slate", 1.0, 0.03)
    b.pop()


static func _nx_portal(b: Variant) -> void:
    # Continuous U-frame, chamfered on the outside, darker reveal inside.
    var out: Array = [Vector2(-1.47, 0.35), Vector2(-1.47, 3.04), Vector2(-1.15, 3.37), Vector2(1.15, 3.37), Vector2(1.47, 3.04), Vector2(1.47, 0.35)]
    var inn: Array = [Vector2(-1.10, 0.35), Vector2(-1.10, 2.76), Vector2(-0.92, 2.96), Vector2(0.92, 2.96), Vector2(1.10, 2.76), Vector2(1.10, 0.35)]
    var z0: float = 2.60
    var z1: float = 3.18
    for j in range(5):
        var a: Vector2 = out[j]
        var c: Vector2 = out[j + 1]
        var p: Vector2 = inn[j]
        var q: Vector2 = inn[j + 1]
        var n := Vector3(-(c.y - a.y), c.x - a.x, 0)
        var ab: Vector2 = a.lerp(p, 0.24)
        var cb: Vector2 = c.lerp(q, 0.24)
        b.quad(Vector3(a.x, a.y, z0), Vector3(c.x, c.y, z0), Vector3(c.x, c.y, z1 - 0.09), Vector3(a.x, a.y, z1 - 0.09), n, "slate")
        b.quad(Vector3(a.x, a.y, z1 - 0.09), Vector3(c.x, c.y, z1 - 0.09), Vector3(cb.x, cb.y, z1), Vector3(ab.x, ab.y, z1), n + Vector3(0, 0, 2), "edge", 1.1)
        b.quad(Vector3(ab.x, ab.y, z1), Vector3(cb.x, cb.y, z1), Vector3(q.x, q.y, z1), Vector3(p.x, p.y, z1), Vector3.BACK, "slate", 1.1)
        b.quad(Vector3(p.x, p.y, z1), Vector3(q.x, q.y, z1), Vector3(q.x, q.y, z0), Vector3(p.x, p.y, z0), -n, "trim", 0.8)
    for s in [-1.0, 1.0]:
        b.hazard(Vector3(s * 1.285, 0.55, z1 + 0.006), Vector2(0.30, 0.24), 2)
        b.decal(Vector3(s * 1.285, 1.68, z1 + 0.006), Vector2(0.19, 1.80), "void")


static func _nx_roof(b: Variant) -> void:
    # Roof slab with one raised parapet and a sloping front fascia.
    b.box(Vector3(0, 4.22, -0.12), Vector3(6.10, 0.38, 5.20), "slate", 0.06, 0.26, "slate")
    b.face(b._outline(2.62, 2.18, 0.18, Vector3(0, 4.418, -0.16)), Vector3.UP, "trim", 1.05)
    b.push(Vector3.ZERO, Vector3(0, PI * 0.5, 0))
    b.prism([Vector2(-2.58, 4.18), Vector2(-2.62, 4.40), Vector2(-2.36, 4.66), Vector2(-2.12, 4.66), Vector2(-2.12, 4.18)], -2.88, 2.88, "armor_light", "armor", 1.0, 0.04)
    b.pop()
    # Fascia: three seams, two recessed drains and a short hazard bar each
    # side of the insignia, laid on the sloping front of the parapet.
    for s in [-1.0, 1.0]:
        for x in [0.96, 1.92]:
            b.box(Vector3(s * x, 4.30, 2.60), Vector3(0.05, 0.28, 0.06), "trim")
        b.box(Vector3(s * 1.44, 4.29, 2.605), Vector3(0.62, 0.13, 0.05), "slate")
        b.box(Vector3(s * 2.36, 4.29, 2.605), Vector3(0.58, 0.10, 0.05), "caution")
        b.quad(Vector3(s * 1.44 - 0.30, 4.455, 2.585), Vector3(s * 1.44 + 0.30, 4.455, 2.585), Vector3(s * 1.44 + 0.30, 4.605, 2.435), Vector3(s * 1.44 - 0.30, 4.605, 2.435), Vector3(0, 1, 1), "slate")
        b.box(Vector3(s * 2.90, 4.52, -0.20), Vector3(0.18, 0.26, 4.50), "armor_light", 0.04)
    b.box(Vector3(0, 4.50, -2.52), Vector3(5.80, 0.22, 0.18), "armor")
    b.box(Vector3(0, 4.50, -0.02), Vector3(2.30, 0.18, 4.20), "armor", 0.04, 0.10)


static func _nx_hvac(b: Variant) -> void:
    # Twin-fan cooler. Shrouds are open rings around the existing rotors.
    var c := Vector3(0, 0, 0.48)
    b.box(c + Vector3(0, 4.66, 0), Vector3(1.38, 0.50, 2.16), "armor", 0.07, 0.10, "armor_light")
    for row in range(2):
        var at := Vector3(0, 0, 0.04 + float(row) * 0.88)
        b.lathe(at, [[0.46, 4.90], [0.43, 5.04, "edge"], [0.35, 5.04, "edge", 1.1], [0.35, 4.915, "void"]], 10, "edge", false)
        b.lathe(at, [[0.35, 4.914, "void", 0.8], [0.0, 4.915, "void", 0.8]], 10, "void", false)
        b.lathe(at, [[0.11, 4.92], [0.11, 5.05, "caution"]], 6, "caution")
    b.decal(c + Vector3(0, 4.64, 1.085), Vector2(0.92, 0.20), "void")


static func _nx_plenum(b: Variant) -> void:
    # Air main: the two side ducts and the central plenum are one duct run.
    b.box(Vector3(0, 4.84, 0.32), Vector3(0.66, 0.50, 1.50), "slate", 0.05, 0.06, "armor_light")
    for s in [-1.0, 1.0]:
        var z: float = 0.72 if s < 0.0 else -0.24
        b.box(Vector3(s * 0.82, 4.80, z), Vector3(1.00, 0.30, 0.42), "armor_light", 0.03)
        b.box(Vector3(s * 0.82, 4.80, z), Vector3(0.09, 0.38, 0.50), "trim")
    b.decal(Vector3(0, 4.86, 1.075), Vector2(0.54, 0.34), "void")


static func _nx_exhaust(b: Variant) -> void:
    b.box(Vector3(-0.70, 4.76, -1.57), Vector3(0.94, 0.34, 0.80), "slate", 0.05, 0.06, "armor")
    for x in [-0.93, -0.47]:
        b.lathe(Vector3(x, 0, -1.57), [[0.21, 4.92], [0.21, 5.02, "trim"], [0.155, 5.06, "armor_light"], [0.155, 5.36, "armor_light"],
            [0.20, 5.40, "edge"], [0.20, 5.47, "edge"], [0.12, 5.47, "edge"], [0.11, 5.25, "void"]], 8, "trim", false)


static func _nx_hatch(b: Variant) -> void:
    b.box(Vector3(0.18, 4.64, 1.55), Vector3(0.92, 0.12, 0.74), "trim", 0.02)
    b.box(Vector3(0.18, 4.74, 1.55), Vector3(0.74, 0.10, 0.58), "armor_light", 0.03, 0.08)
    b.tube([Vector3(-0.02, 4.79, 1.72), Vector3(-0.02, 4.88, 1.72), Vector3(0.38, 4.88, 1.72), Vector3(0.38, 4.79, 1.72)], 0.03, "caution", 4)


static func _nx_cabinet(b: Variant) -> void:
    b.box(Vector3(0.62, 4.82, -1.58), Vector3(0.74, 0.50, 0.70), "armor", 0.05, 0.05, "armor_light")
    b.louver(Vector3(0.62, 4.82, -1.225), Vector2(0.52, 0.28), 3, 0.04, "edge")
    b.shaft(Vector3(0.62, 5.06, -1.58), Vector3(0.62, 5.78, -1.58), 0.055, "edge", 5)


static func _nx_mast(b: Variant) -> void:
    # Existing beacon remains at y=6.18. One tapered lattice-free mast and
    # one broad cross-arm survive at phone size; hair-thin rods do not.
    b.box(Vector3(2.42, 4.58, -1.78), Vector3(0.70, 0.42, 0.70), "armor_light", 0.06, 0.10)
    b.lathe(Vector3(2.42, 0, -1.78), [[0.13, 4.78], [0.07, 5.70, "slate"], [0.06, 6.12, "edge"]], 6, "slate")
    b.box(Vector3(2.42, 5.44, -1.78), Vector3(0.84, 0.11, 0.11), "edge")
    for s in [-1.0, 1.0]:
        b.box(Vector3(2.42 + s * 0.37, 5.62, -1.78), Vector3(0.10, 0.34, 0.10), "edge")
    b.lathe(Vector3(-2.05, 0, -1.82), [[0.19, 4.42], [0.19, 4.70, "trim"], [0.05, 4.80, "trim"], [0.035, 5.70, "edge"]], 6, "trim")


static func _nx_dish_base(b: Variant) -> void:
    # Rotates with azimuth only. Origin on the bearing axis.
    b.lathe(Vector3.ZERO, [[0.22, -0.82], [0.22, -0.62, "trim"], [0.15, -0.56, "slate"], [0.15, -0.36, "slate"]], 8, "trim")
    for s in [-1.0, 1.0]:
        b.box(Vector3(s * 0.23, -0.20, 0), Vector3(0.11, 0.56, 0.24), "slate", 0.03)


static func _nx_dish(b: Variant) -> void:
    # Faceted reflector with a bright rim, dark back ribs and one feed horn.
    b.spinning = true
    b.push(Vector3.ZERO, Vector3(PI * 0.5, 0, 0))
    b.lathe(Vector3.ZERO, [[0.0, -0.08], [0.14, -0.08, "slate"], [0.40, 0.04, "slate"], [0.70, 0.21, "slate"], [0.70, 0.27, "white"],
        [0.63, 0.25, "white"], [0.40, 0.12, "armor_light", 1.08], [0.0, 0.03, "armor_light", 0.9]], 12, "slate", false)
    b.pop()
    for i in range(3):
        var a: float = TAU * (float(i) + 0.25) / 3.0
        b.shaft(Vector3(cos(a) * 0.58, sin(a) * 0.58, 0.24), Vector3(0, 0, 0.64), 0.028, "trim", 4, false)
    b.push(Vector3(0, 0, 0.56), Vector3(PI * 0.5, 0, 0))
    b.lathe(Vector3.ZERO, [[0.11, 0.0, "caution"], [0.08, 0.18, "caution"]], 6, "caution", true, true)
    b.pop()


static func _nx_yagi(b: Variant) -> void:
    # Two thick elements only. Four thin rods used to merge into a white knot.
    b.box(Vector3(0, 0, 0), Vector3(0.08, 0.08, 0.86), "trim", 0.0, 0.0, "", 1.0, 0.0, true)
    b.box(Vector3(0, 0.03, -0.28), Vector3(0.84, 0.085, 0.085), "edge", 0.0, 0.0, "", 1.0, 0.0, true)
    b.box(Vector3(0, 0.03, 0.24), Vector3(0.60, 0.085, 0.085), "edge", 0.0, 0.0, "", 1.0, 0.0, true)


static func _nx_awning_frame(b: Variant) -> void:
    for s in [-1.0, 1.0]:
        var x: float = -2.76 + s * 0.90
        # Post and foot nearly share one width, so the foot stays attached
        # to its post once the facility contour runs along both sides.
        b.box(Vector3(x, 1.40, 3.95), Vector3(0.19, 2.76, 0.19), "edge")
        b.box(Vector3(x, 0.10, 3.95), Vector3(0.30, 0.16, 0.30), "slate")
        b.tube([Vector3(x, 2.79, 3.95), Vector3(x, 2.97, 2.52)], 0.065, "edge", 5)
    b.tube([Vector3(-3.66, 2.79, 3.95), Vector3(-1.86, 2.79, 3.95)], 0.06, "edge", 5)
    b.tube([Vector3(-3.66, 2.97, 2.54), Vector3(-1.86, 2.97, 2.54)], 0.06, "trim", 5)
    b.tube([Vector3(-2.76, 2.79, 3.95), Vector3(-2.76, 2.97, 2.52)], 0.045, "trim", 4)


static func _nx_workbench(b: Variant) -> void:
    # Maintenance bench under the canvas: vice, drawers and a parts bin.
    var c := Vector3(-2.72, 0, 3.22)
    b.box(c + Vector3(0, 0.94, 0), Vector3(1.40, 0.11, 0.62), "gold", 0.02, 0.0, "edge")
    b.box(c + Vector3(-0.42, 0.62, 0), Vector3(0.50, 0.54, 0.54), "crate", 0.0)
    for y in [0.50, 0.72]:
        b.decal(c + Vector3(-0.42, y, 0.274), Vector2(0.38, 0.035), "void")
    b.box(c + Vector3(0.62, 0.62, 0), Vector3(0.09, 0.54, 0.50), "trim")
    b.box(c + Vector3(0.30, 1.10, 0.02), Vector3(0.34, 0.22, 0.30), "blue", 0.03)
    b.box(c + Vector3(-0.34, 1.07, 0.06), Vector3(0.24, 0.16, 0.22), "trim", 0.03)


static func _nx_drawer_bay(b: Variant) -> void:
    # Open sleeve for the sliding supply drawer on the right flank.
    for s in [-1.0, 1.0]:
        b.box(Vector3(3.18, 0.98, -1.53 + s * 0.47), Vector3(0.52, 0.66, 0.09), "slate")
    b.box(Vector3(3.16, 1.34, -1.53), Vector3(0.56, 0.10, 1.06), "armor_light", 0.02)


static func _nx_drawer(b: Variant) -> void:
    b.box(Vector3(0, -0.02, 0), Vector3(0.62, 0.15, 0.78), "caution", 0.02, 0.0, "trim", 1.0, 0.0, true)
