extends RefCounted
## The wreck field round the base, in world coordinates. Same generator and
## same layout as the original yard, with a second, higher row behind it.
const Junk = preload("res://scrap_yard/scripts/sera_base_junk_geometry.gd")
const Heap = preload("res://tools/starter_yard/heap.gd")
const GROUND := -0.038
const GATE := Vector3(-5.7, 0.0, 12.0)
const GATE_YAW := -0.60
# Overview position (portrait uv), size, turn.
const ORIGINAL: Array[Vector4] = [
    Vector4(-.12, .287, 3.8, .34), Vector4(.076, .318, 3.2, -.45), Vector4(.216, .255, 4.5, .20),
    Vector4(.384, .312, 3.0, 1.10), Vector4(.524, .274, 3.8, .21), Vector4(.686, .23, 4.7, -.80),
    Vector4(.822, .304, 4.0, 1.35), Vector4(.963, .271, 4.5, -.26), Vector4(1.10, .346, 3.2, .54),
    Vector4(.02, .36, 2.4, -.52), Vector4(.26, .372, 1.6, .58), Vector4(.42, .353, 2.5, -.54),
    Vector4(.63, .341, 2.1, .91), Vector4(.93, .347, 2.85, .51),
    Vector4(-.04, .70, 1.65, -.15), Vector4(.045, .765, 1.1, .70),
    Vector4(.93, .737, 1.5, .26), Vector4(1.019, .648, 2.1, -.73)]
const BACK_ROW: Array[Vector4] = [
    Vector4(.02, .215, 5.0, .9), Vector4(.36, .200, 4.8, -.4), Vector4(.56, .190, 5.2, 1.3), Vector4(.86, .205, 5.0, .3), Vector4(1.04, .195, 4.6, -.9)]
# Long pipes and beams standing out of the heaps: uv, height reached, lean.
const SPARS: Array = [
    [.10, .262, 4.2, .52, -.50, .30], [.30, .245, 5.0, -.36, .20, .26], [.46, .262, 4.4, .60, .35, .24], [.60, .222, 3.7, -.50, -.10, .34],
    [.74, .252, 4.6, .30, .44, .22], [.90, .238, 5.2, -.62, .10, .30], [.17, .315, 3.0, -.55, .30, .20], [.98, .310, 3.2, .52, .28, .20]]


# Point of the ground under a spot of the overview (camera of
# scrapyard_placement.gd: orthographic, 15.65 m wide).
static func spot(u: float, v: float) -> Vector3:
    var az: float = deg_to_rad(37.67)
    var el: float = deg_to_rad(26.86)
    var target := Vector3(4.02, 0.65, 0.83)
    var back := Vector3(-sin(az), tan(el), cos(az)).normalized()
    var right: Vector3 = Vector3.UP.cross(back).normalized()
    var up: Vector3 = back.cross(right)
    var from: Vector3 = target + back * 20.0 - right * 0.55 + right * (u - 0.5) * 15.65 + up * (0.5 - v) * 15.65 * 960.0 / 540.0
    return from - back * (from.y / back.y)


static func _heap(b: RefCounted, p: Vector4, i: int, count: int) -> void:
    b.push(spot(p.x, p.y) + Vector3(0, GROUND + 0.03, 0), Vector3(0, p.w, 0), Vector3(p.z * (1.06 if i % 3 == 0 else 1.0), p.z * (1.44 if i % 4 == 2 else 1.24), p.z * 0.88))
    var g := Heap.new(b)
    Junk.scrap_heap(g, Vector3.ZERO, i, count)
    if i % 3 == 0:
        Junk.scrap_heap(g, Vector3(.52, .035, .13), i + 3, 4)
    if i == 2 or i == 5 or i == 8:
        Junk.panel_stack(g, Vector2(-.66, .21), 1.08, i + 2, 3)
    b.pop()


static func belt(b: RefCounted) -> void:
    for i in range(14):
        _heap(b, ORIGINAL[i], i, 5)
    for i in range(BACK_ROW.size()):
        _heap(b, BACK_ROW[i], i * 3 + 20, 5)
    for i in range(SPARS.size()):
        var row: Array = SPARS[i]
        var at: Vector3 = spot(row[0], row[1])
        var tip: Vector3 = at + Vector3(float(row[3]), 1.0, float(row[4])).normalized() * float(row[2])
        if i % 3 == 1:
            b.girder(at, tip, Vector2(0.34, 0.42), Vector2(0.30, 0.36), "rust" if i == 4 else "iron", Vector3.RIGHT, 0.12)
        else:
            b.shaft(at, tip, row[5], "rust" if i == 3 else ("iron_dk" if i % 2 == 0 else "iron"), 8, true)


# Eight low groups on the open ground, clear of doors and tracks. Each is a
# small heap of unlike pieces, not single things laid out.
static func islands(b: RefCounted) -> void:
    for i in range(14, 18):
        _heap(b, ORIGINAL[i], i, 5)
    b.push(spot(.055, .39) + Vector3(0, GROUND, 0), Vector3(0, -.52, 0))
    for j in range(3):
        var c := Vector3(.16 * j, .10 + j * .20, .28 * j)
        for y in [0.0, .19]:
            b.box(c + Vector3(0, y, 0), Vector3(1.7, .035, .22), "rust")
        b.box(c + Vector3.UP * .095, Vector3(1.7, .18, .038), "iron_dk")
    b.pop()
    _sheets(b, spot(.72, .345), -.29, "zinc")
    # Right edge, below the store.
    b.rubble(spot(.955, .600) + Vector3(0, GROUND, 0), 1.10, 0.8, 3)
    b.rubble(spot(.915, .632) + Vector3(0, GROUND, 0), 0.70, 2.1, 2)
    b.shaft(spot(.875, .612) + Vector3(0, .06, 0), spot(.935, .650) + Vector3(0, .10, 0), 0.10, "iron", 8)
    _sheets(b, spot(.90, .775), -.95, "petrol")
    b.rubble(spot(.985, .790) + Vector3(0, GROUND, 0), 0.90, 0.2, 2)
    # Left edge, below the workbench.
    _sheets(b, spot(.115, .800), -.40, "rust")
    b.rubble(spot(.040, .815) + Vector3(0, GROUND, 0), 1.0, 1.4, 3)
    b.push(spot(.165, .835) + Vector3(0, GROUND, 0), Vector3(0, -.4, 0))
    b.tyre(Vector3.ZERO, 0.38)
    b.push(Vector3(.18, .16, .04), Vector3(.10, .3, -.10))
    b.tyre(Vector3.ZERO, 0.35)
    b.pop()
    b.shaft(Vector3(-.95, .10, .75), Vector3(.95, .16, .45), 0.11, "iron", 8)
    b.pop()


# Two torn roof sheets, one across the other, a beam under them.
static func _sheets(b: RefCounted, at: Vector3, turn: float, tint: String) -> void:
    b.push(at + Vector3(0, GROUND, 0), Vector3(0, turn, 0))
    b.box(Vector3(.05, .20, -.22), Vector3(1.7, .40, .20), "iron_dk")
    b.corrugated(Vector3(-.60, .66, -.42), Vector3(1.3, .06, 0), Vector3(0, -.58, .78), tint, 6)
    b.corrugated(Vector3(-1.10, .46, -.12), Vector3(1.0, .10, .22), Vector3(-.12, -.38, .74), "rust" if tint != "rust" else "iron", 5)
    b.pop()
