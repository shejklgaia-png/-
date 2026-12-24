extends RefCounted
## Reclaimer crane of the BASE SCRAP_COLLECTOR (refined 2026-12-24).
## Pedestal, machine house, boom and stick are four single castings authored
## in a crane frame: origin on the slewing axis at ground level, +Z toward
## the hook. The hoist, claw and slewing timing remain unchanged.

const CollectorConveyor = preload("res://scripts/sera_base_collector_conveyor.gd")
# The hook hangs 1.50m right and 1.50m in front of the slewing axis.
const REST_HEADING: float = PI * 0.25


static func build(g: Variant) -> void:
    var axis := Vector3(CollectorConveyor.CRANE_PIVOT.x, 0.0, CollectorConveyor.CRANE_PIVOT.z)
    var heading := Basis(Vector3.UP, REST_HEADING)
    g.solid("CollectorCraneSlewRace", "rf_col_pedestal", axis)
    g.solid("CollectorCraneTurntableSkirt", "rf_col_house", axis, REST_HEADING)
    g.solid("CollectorCranePrimaryCasting", "rf_col_boom", axis, REST_HEADING)
    g.solid("CollectorCraneSecondaryCasting", "rf_col_stick", axis, REST_HEADING)
    g.poly("FreshCollectorMotorGlow", "rf_beacon",
        axis + heading * Vector3(0.20, 1.76, -0.28), Vector3.ONE * 0.8, "amber_light")

    # Exact 0.70m rest length: the sampler only squashes this cable.
    var tip := Vector3(CollectorConveyor.CRANE_TIP_X, 0.0,
        CollectorConveyor.CRANE_TIP_Z) + CollectorConveyor.CRANE_OFFSET
    g.rod("FreshCollectorSuspendedCable", tip + Vector3(0, 2.54, 0),
        tip + Vector3(0, 1.84, 0), 0.075, "dark")
    g.solid("FreshCollectorClawHead", "rf_col_claw_head", tip + Vector3(0, 1.80, 0))
    # One casting per finger, origin on its pin. Order (row, then side) is
    # the order expected by the jaw driver.
    for row in [-1.0, 1.0]:
        for side in [-1.0, 1.0]:
            g.solid("FreshCollectorOpenGrip", "rf_col_finger",
                tip + Vector3(side * 0.24, 1.72, row * 0.21), PI if side < 0.0 else 0.0)
