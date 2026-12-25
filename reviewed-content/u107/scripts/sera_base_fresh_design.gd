extends RefCounted
const LabPrintArms = preload("res://scripts/sera_base_labo_print_arms.gd")
const CollectorCrane = preload("res://scripts/sera_base_collector_crane.gd")
const CollectorConveyor = preload("res://scripts/sera_base_collector_conveyor.gd")
## Assembly of the seven outdoor BASE facilities (refined 2026-12-24).
## Every kind starting with "rf_" is one authored casting from
## sera_base_refined_facilities.gd, in facility-local metres with its paint
## inside the mesh. Only moving parts and self-luminous faces are separate
## instances. Design intent: docs/SERA_BASE_REFINE_20261224_ja.md
## The active camera sees the working front on +Z from ~27 degrees above.


static func _labo(g: Variant) -> void:
    # Open fabrication cell: three print arms finish one frame part, the
    # overhead arm stores it. No wall or roof hides the bed from the camera.
    g.solid("FreshFoundation", "rf_pad_labo")
    g.solid("LabRearServiceShield", "rf_labo_shield")
    g.solid("LabExtractionTower", "rf_labo_tower")
    g.solid("LabFumeHood", "rf_labo_duct")
    g.solid("LabStockRetentionTray", "rf_labo_rack")
    g.solid("LabMetalFeedSpool", "rf_labo_spool", Vector3(-1.58, 2.35, -0.80))
    g.solid("LabCoolantReservoir", "rf_labo_tanks")
    g.solid("LabMaterialHopper", "rf_labo_hopper")
    g.solid("LabInputPellet", "rf_chunk", Vector3(-2.05, 1.24, 1.45))
    g.solid("FreshLabFabricationBed", "rf_labo_bed")
    LabPrintArms.build(g)
    # One of these four parts is shown per production batch.
    g.solid("FreshLabPrintedShell", "rf_part_shell", Vector3(0.10, 1.06, 1.13))
    g.solid("LabPrintedGear", "rf_part_gear", Vector3(0.10, 1.06, 1.13))
    g.solid("LabPrintedArmor", "rf_part_armor", Vector3(0.10, 1.06, 1.13))
    g.solid("LabPrintedJoint", "rf_part_joint", Vector3(0.10, 1.06, 1.13))
    # Operator stand around the existing world monitor position.
    g.solid("FreshLabServiceConsole", "rf_labo_console")
    g.box("FreshLabServiceScreen", Vector3(1.46, 1.37, 1.63),
        Vector3(0.44, 0.40, 0.06), "glass")
    g.box("FreshLabWarmWorkLight", Vector3(0, 3.12, -0.05),
        Vector3(0.56, 0.12, 0.29), "amber_light")
    # Overhead two-link arm. Links are unit castings along +Y because the
    # motion sampler writes their width, length and depth every tick.
    g.solid("LabArmColumn", "rf_labo_column")
    g.solid("LabArmShoulder", "rf_joint_hub", Vector3(-0.43, 3.60, -0.10))
    g.poly("LabArmLinkA", "rf_link_tube", Vector3(-0.9, 3.60, 0.30),
        Vector3(0.28, 1.30, 0.28), "paint")
    g.poly("LabArmLinkB", "rf_link_tube_b", Vector3(-0.9, 3.60, 0.60),
        Vector3(0.25, 1.30, 0.25), "paint")
    g.solid("LabArmElbow", "rf_joint_hub", Vector3(-1.25, 3.60, 0.40))
    g.solid("LabArmWristHub", "rf_joint_hub", Vector3(-0.55, 3.60, 0.64), 0.0, 0.82)
    g.poly("LabArmWristShaft", "rf_link_tube_b", Vector3(-0.55, 2.60, 0.64),
        Vector3(0.15, 1.70, 0.15), "paint")
    g.solid("LabArmGripBody", "rf_labo_gripper", Vector3(-0.55, 2.24, 0.30))
    for side in [-1.0, 1.0]:
        g.solid("LabArmGripJaw", "rf_labo_jaw", Vector3(-0.55 + side * 0.56, 1.98, 0.30))
    # Finished stock: open pocket, lift plate and two hinged covers.
    g.solid("LabOutputPartsTray", "rf_labo_stock")
    g.box("LabStockLift", Vector3(-1.55, 0.69, 0.02), Vector3(0.79, 0.10, 0.70), "slate")
    for side in [-1.0, 1.0]:
        g.solid("LabStockShutter", "rf_labo_shutter", Vector3(-1.55, 1.20, 0.02 + side * 0.235))
    g.box("LabStockStatus", Vector3(-1.55, 0.81, 0.545), Vector3(0.40, 0.07, 0.03), "lab_cyan")


static func _collector(g: Variant) -> void:
    # Reclaimer crane: takes one salvaged part off the belt, drops it in the
    # sorting hopper. The crane, claw and belt keep the published timing.
    g.solid("FreshFoundation", "rf_pad_collector")
    g.solid("FreshCollectorSortPan", "rf_col_hopper")
    g.solid("FreshCollectorLooseScrap", "rf_col_heap")
    g.solid("FreshCollectorLampPosts", "rf_col_lamps")
    CollectorConveyor.build(g)
    CollectorCrane.build(g)


static func _smelter(g: Variant) -> void:
    # Thermal refinery: side charge -> arched hearth -> tap spout -> mould.
    # Flame, smoke, intake and casting anchors are unchanged.
    g.solid("FreshFoundation", "rf_pad_smelter")
    g.solid("FreshSmelterBlastJacket", "rf_sm_furnace")
    g.poly("FreshSmelterMagneticConfinementCoil", "rf_sm_coil",
        Vector3.ZERO, Vector3.ONE, "blue_light")
    g.solid("FreshSmelterPortal", "rf_sm_mouth")
    g.box("FreshSmelterIncandescentFuelBed",
        Vector3(0, 1.015, 1.02), Vector3(1.12, 0.03, 0.40), "amber")
    for side in [-1.0, 1.0]:
        g.solid("FreshSmelterTwinStacks", "rf_sm_stack", Vector3(side * 0.81, 0, -0.84))
        g.solid("FreshSmelterCoolantReservoir", "rf_sm_tank",
            Vector3(side * 1.02, 0, -0.10), 0.0 if side > 0.0 else PI)
    g.solid("SmelterChargeRail", "rf_sm_charge")
    g.box("FreshSmelterControllerLamp", Vector3(-1.10, 0.68, 0.965),
        Vector3(0.14, 0.09, 0.03), "blue_light")
    g.solid("SmelterChargeGate", "rf_sm_gate", Vector3(-1.66, 1.48, 0.86))
    g.solid("SmelterCastingMould", "rf_sm_cast")
    for i in range(3):
        g.solid("SmelterFeedScrap", "rf_chunk",
            Vector3(-1.66 + float(i - 1) * 0.14, 1.51, 0.86), float(i) * 1.9)
    g.box("SmelterMoltenPour", Vector3(0.39, 0.945, 1.62),
        Vector3(0.44, 0.05, 0.46), "amber")
    for i in range(2):
        g.solid("SmelterCastIngot", "rf_ingot", Vector3(0.39, 1.03, 1.50 + float(i) * 0.23))


static func _recycler(g: Variant) -> void:
    # Open gravity feed -> two meshing hook cutters -> low discharge chute.
    g.solid("FreshFoundation", "rf_pad_recycler")
    g.solid("FreshRecyclerCastBearingHousing", "rf_rc_frame")
    g.solid("FreshRecyclerHopperWall", "rf_rc_hopper")
    # Same casting turned half round: discs interleave, hooks face each other.
    g.solid("FreshRecyclerRoller", "rf_rc_cutter", Vector3(0, 1.37, 0.61))
    g.solid("FreshRecyclerRoller", "rf_rc_cutter", Vector3(0, 1.37, -0.17), PI)
    g.solid("FreshRecyclerDischargeChute", "rf_rc_chute")
    g.solid("FreshRecyclerDrive", "rf_rc_drive")
    g.solid("FreshRecyclerControlInterlock", "rf_rc_control")
    g.box("FreshRecyclerInterlockLamp", Vector3(1.13, 1.06, 1.345),
        Vector3(0.17, 0.10, 0.03), "amber_light")
    # Recovered parts leave one after another over the wear strips.
    g.solid("RecyclerRecoveredPart", "rf_part_gear", Vector3(-0.43, 0.97, 0.77), 0.0, 0.46)
    g.solid("RecyclerRecoveredPart", "rf_ingot", Vector3(0, 0.97, 0.72), 0.4, 0.75)
    g.solid("RecyclerRecoveredPart", "rf_part_joint", Vector3(0.40, 1.01, 0.64), 0.0, 0.44)


static func _generator(g: Variant) -> void:
    # Power regulation: open horizontal rotor, transformer bank behind it,
    # switchgear on the right, coolant tower on the left.
    g.solid("FreshFoundation", "rf_pad_generator")
    g.solid("FreshGeneratorBearingPedestal", "rf_gn_cradle")
    g.solid("FreshGeneratorRotorBlade", "rf_gn_rotor", Vector3(-0.27, 1.43, 0.29))
    g.poly("FreshGeneratorRotorBlade", "rf_gn_rotor_glow",
        Vector3(-0.27, 1.43, 0.29), Vector3.ONE, "blue_light")
    g.solid("FreshGeneratorVentHousing", "rf_gn_grille")
    g.solid("FreshGeneratorRegulatorCore", "rf_gn_transformer")
    g.solid("FreshGeneratorPowerCabinet", "rf_gn_cabinet")
    for i in range(3):
        g.box("FreshGeneratorMeterRow", Vector3(1.22, 0.99 + i * 0.14, 0.395),
            Vector3(0.35, 0.055, 0.03), "blue_light")
    g.solid("FreshGeneratorCoolingPod", "rf_gn_cooler")


# Common physical packaging: warehouse shelves and moving logistics pallets.
static func storage_cargo(g: Variant, p: Vector3, factor: float, column: int, row: int) -> void:
    var kinds := ["rf_case_grey", "rf_case_olive", "rf_case_steel", "rf_case_drums"]
    g.solid("FreshStorageCargoCase", kinds[(row * 2 + column) % kinds.size()], p, 0.0, factor)


static func _storage(g: Variant) -> void:
    # Two-level rack, roller table and a lift that feeds the upper-left bay.
    g.solid("FreshFoundation", "rf_pad_storage")
    g.solid("FreshStorageRackColumn", "rf_st_rack")
    for row in range(2):
        for col in range(2):
            if row == 1 and col == 0:
                continue
            storage_cargo(g, Vector3(-0.55 + float(col) * 1.10,
                1.04 + float(row) * 0.91, -0.38), 1.0, col, row)
    g.solid("FreshStorageLoadingDeck", "rf_st_apron")
    g.solid("FreshStorageLiftGuide", "rf_st_mast")
    g.solid("FreshStorageLoadingLift", "rf_st_tray", Vector3(-1.20, 1.01, 1.18))
    g.solid("StorageMovingCase", "rf_case_grey", Vector3(-1.20, 1.27, 1.18), 0.0, 0.585)
    g.box("StorageTransferFork", Vector3(-1.20, 1.06, 1.18), Vector3(0.45, 0.06, 0.54), "edge")
    g.solid("StorageStoredCase", "rf_case_grey", Vector3(-0.55, 1.84, -0.38), 0.0, 0.585)


static func _terminal(g: Variant) -> void:
    # Construction commissioning cell. The mapped live display is unchanged;
    # a building frame is assembled on the jig in front of it.
    g.solid("FreshFoundation", "rf_pad_terminal")
    g.solid("FreshBuildRearTower", "rf_tm_frame")
    g.solid("FreshBuildCrownCrossmember", "rf_tm_crane")
    g.box("FreshTerminalLiveDisplay", Vector3(0, 1.94, 0.46),
        Vector3(1.49, 0.99, 0.09), "terminal_monitor")
    for side in [-1.0, 1.0]:
        g.box("FreshBuildScreenStatus", Vector3(side * 0.868, 1.94, 0.578),
            Vector3(0.060, 0.80, 0.025), "blue_light")
    g.poly("FreshBuildWorkBeacon", "rf_beacon", Vector3(0.86, 3.49, -0.56),
        Vector3.ONE, "amber_light")
    g.solid("FreshBuildJigDeck", "rf_tm_jig")
    g.solid("FreshBuildModuleBase", "rf_tm_module", Vector3(-0.15, 0, 0.53))
    g.solid("FreshBuildModuleLock", "rf_tm_module_cap", Vector3(-0.15, 1.14, 0.53))
    g.solid("FreshBuildArmTurret", "rf_tm_arm_base")
    g.solid("FreshBuildArmForelink", "rf_tm_arm_fore", Vector3(0.74, 1.41, 0.78))
    g.box("FreshBuildControlStatus", Vector3(-0.88, 1.14, 0.40),
        Vector3(0.19, 0.03, 0.15), "blue_light")


static func add_details(g: Variant, key: String) -> void:
    match key:
        "LABO": _labo(g)
        "SCRAP_COLLECTOR": _collector(g)
        "SMELTER": _smelter(g)
        "RECYCLER": _recycler(g)
        "GENERATOR": _generator(g)
        "STORAGE": _storage(g)
        "BUILD_TERMINAL": _terminal(g)
