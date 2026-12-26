extends RefCounted
## Receiver for the original junk generator (sera_base_junk_geometry.gd): the
## same calls, cut as salvage in the yard's own paints. Every eighth piece is
## rusted through; a few sheets keep old enamel.
var b: RefCounted
var pieces: int = 0


func _init(sculpt: RefCounted) -> void:
    b = sculpt


func _tint(asked: String, sheet: bool) -> String:
    pieces += 1
    if pieces % 8 == 3:
        return "rust"
    if sheet and pieces % 11 == 5:
        return "petrol"
    if sheet and pieces % 13 == 7:
        return "zinc"
    if asked == "rust":
        return "iron_dk"
    return asked


func box(_label: String, at: Vector3, extent: Vector3, tint: String, yaw: float = 0.0) -> void:
    box_tilt(_label, at, extent, tint, Vector3(0, yaw, 0))


func box_tilt(_label: String, at: Vector3, extent: Vector3, tint: String, euler: Vector3) -> void:
    b.push(at, euler)
    b.box(Vector3.ZERO, extent, _tint(tint, true), 0.0, 0.0, "", 1.0, 0.0, true)
    b.pop()


func rod(_label: String, p: Vector3, q: Vector3, radius: float, tint: String) -> void:
    if (q - p).length_squared() > 1e-6:
        b.shaft(p, q, radius, _tint(tint, false), 6, true)


func ring(_label: String, at: Vector3, r: float, tint: String, ax: String = "y") -> void:
    b.push_axis(at, Vector3.RIGHT if ax == "x" else (Vector3.BACK if ax == "z" else Vector3.UP))
    b.lathe(Vector3(0, -r * 0.2, 0), [[r * 0.60, 0.06 * r], [r * 0.80, 0.0], [r, r * 0.2], [r * 0.80, r * 0.4], [r * 0.60, r * 0.34], [r * 0.60, 0.06 * r]], 8, _tint(tint, false), false)
    b.pop()
