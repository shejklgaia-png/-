extends RefCounted
## Independent salvage heaps between the facilities. Each heap is one casting:
## a low rubble mound carrying as many recognisable machine parts as the
## authored stack count (gearbox, torn plate, tyre, drum, frame rail, gear).

const SCRAP_PROFILES = 5
const MAX_PIECES = 8
# Real BASE deck: panels are centered at Y=-0.18 with 0.30 thickness.
const BASE_DECK_SURFACE_Y: float = -0.03


static func scrap_heap(g: Variant, origin: Vector3, index: int,
        stack_count: int = -1, _pattern: int = -1) -> void:
    var count: int = 1 + posmod(index, MAX_PIECES) if stack_count < 1 else (
        clampi(stack_count, 1, MAX_PIECES))
    g.solid("Salvage_%d" % index, "rf_heap_%d" % count,
        Vector3(origin.x, BASE_DECK_SURFACE_Y, origin.z))
