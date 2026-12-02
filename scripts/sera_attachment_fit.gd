extends RefCounted
## AP V4 shared data and fitted-frame translation math.
## Values are absolute local millimetres, not additional changes to a saved fit.
const REGISTERED_MM: Dictionary = {
    "torso": {
        "C": {
            "arms_l": {"x": 58, "y": -97, "z": 10},
            "arms_r": {"x": -34, "y": -126, "z": -7}
        }
    },
    "arms": {
        "C": {
            "arms_l": {"x": 38, "y": 0, "z": 0},
            "arms_r": {"x": -38, "y": 0, "z": 0}
        }
    }
}
const R24_FRAME_REVISION = "r24_shoulder_socket_v1"

static func registered_mm(slot: String, variant: String) -> Dictionary:
    return REGISTERED_MM.get(slot, {}).get(variant, {}).duplicate(true)

static func _axis(value: Variant) -> float:
    if not (value is int or value is float) or not is_finite(float(value)):
        return 0.0
    return clampf(float(value), -500.0, 500.0)

static func local_metres(value: Dictionary) -> Vector3:
    return Vector3(_axis(value.get("x", 0)), _axis(value.get("y", 0)), -_axis(value.get("z", 0))) / 1000.0

static func registered_local(slot: String, variant: String) -> Dictionary:
    var result: Dictionary = {}
    for key in registered_mm(slot, variant):
        result[key] = local_metres(REGISTERED_MM[slot][variant][key])
    return result

static func fitted_frame(rig: Node3D, origin_world: Vector3, basis_world: Basis) -> Transform3D:
    return Transform3D((rig.global_basis.inverse() * basis_world).orthonormalized(), rig.to_local(origin_world))

static func point(frame: Transform3D, local_offset: Vector3) -> Vector3:
    return frame * local_offset

static func translation(socket_point: Vector3, plug_point: Vector3, inherited: Vector3 = Vector3.ZERO) -> Vector3:
    return inherited + socket_point - plug_point
