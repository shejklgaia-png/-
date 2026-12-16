extends RefCounted
## The rigid approved geometry is not altered. The original opaque material is
## the RGB visible-ID witness; a single visible color coat replaces it.
const Profile = preload("res://scripts/sera_neon_profile.gd")
const RENDER_ORDER = preload("res://scripts/render_order_policy.gd")
const COAT = preload("res://shaders/sera_neon_armor.gdshader")
const SET := Profile.SET
const CHEST := "Waist/Torso/Chest"
# Chest-local deltas from each existing shoulder bind (right side).
# Move the socket, not the shell alone: carry upper arm, elbow and hand as one.
# S04 uses _fit_s04; the R07 collar and NEON's own native bind stay separate.
const SOCKET_ON_NEON := {
    "WHT": Vector3(-0.071, 0.004, -0.048),
    "D02": Vector3(-0.071, 0.004, -0.048),
    "ARIA": Vector3(-0.069, 0.008, -0.045),
    "VSP": Vector3(-0.082, 0.007, -0.047),
}
const NEON_SOCKET_ON := {
    "WHT": Vector3(-0.073, 0.003, -0.038),
    "D02": Vector3(-0.073, 0.003, -0.038),
    "ARIA": Vector3(-0.024, 0.000, -0.036),
    "VSP": Vector3(-0.055, 0.001, -0.026),
}
const SWORD_CONTACT := Vector3(0.108, -0.045, 0.0)
const OPTICAL := &"sera_neon_optical_native_tint"
const COAT_NODE := &"NEON_OpticalColor"
static var _materials: Dictionary = {}


static func with_aux_axes(bones: Dictionary) -> Dictionary:
    var result := bones.duplicate()
    for name in Profile.AUX_AXES:
        var spec: Array = Profile.AUX_AXES[name]
        var parent: Node3D = result.get(spec[0])
        if not is_instance_valid(parent):
            return {}
        var axis := Node3D.new()
        axis.name = "NEON_" + name
        axis.position = spec[1]
        parent.add_child(axis)
        result[name] = axis
    return result


static func tag_panel(piece: MeshInstance3D, label: String, material: StandardMaterial3D) -> void:
    # Rigid frame to palm coupling. Extend only the inner rail through the
    # wrist socket, not the visible armor, hand pivot or equipment anchor.
    if label in ["arms__Forearm_R__Forearm_R_Frame09_SteelCold",
            "arms__Forearm_L__Forearm_L_Frame09_SteelCold"]:
        piece.scale.x = 1.055
        piece.position.y = -0.009
    if Profile.OPTICAL_PIECES.has(label):
        piece.set_meta(OPTICAL, material.albedo_color)


static func _tint(piece: MeshInstance3D) -> Color:
    var material: Material = piece.material_override
    if material is BaseMaterial3D:
        return (material as BaseMaterial3D).albedo_color
    if material is ShaderMaterial:
        var shader := material as ShaderMaterial
        var painted: Variant = shader.get_shader_parameter("paint_all")
        var original: Variant = shader.get_shader_parameter("source_tint")
        if painted is Color and painted.a > 0.0:
            return painted
        if original is Color:
            return original
    return piece.get_meta(OPTICAL, Color.WHITE)


static func _visual_material(tint: Color) -> ShaderMaterial:
    tint.a = 1.0
    if _materials.has(tint):
        return _materials[tint] as ShaderMaterial
    var coating := ShaderMaterial.new()
    coating.shader = COAT
    coating.render_priority = RENDER_ORDER.PHYSICAL_TINTED_ARMOR
    coating.set_shader_parameter("shell_tint", tint)
    # Hot authored pigment cache, bounded for users who make many paint swatches.
    if _materials.size() < 48:
        _materials[tint] = coating
    return coating


static func refresh_coat(piece: MeshInstance3D) -> void:
    if not piece.has_meta(OPTICAL) or not piece.visible:
        return
    var coating := piece.get_node_or_null(NodePath(COAT_NODE)) as MeshInstance3D
    if coating == null:
        coating = MeshInstance3D.new()
        coating.name = COAT_NODE
        coating.mesh = piece.mesh
        coating.layers = piece.layers
        coating.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        coating.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
        coating.sorting_use_aabb_center = true
        coating.set_meta("sera_skip_common_id_outline", true)
        coating.set_meta("FX_NO_OUTLINE", true)
        piece.add_child(coating)
        piece.layers = 0
    var tint := _tint(piece)
    if not coating.has_meta(&"sera_neon_tint") or coating.get_meta(&"sera_neon_tint") != tint:
        coating.material_override = _visual_material(tint)
        coating.set_meta(&"sera_neon_tint", tint)


static func fit_seats(rig: Node3D, runtime: RefCounted, head: String,
        torso: String, arms: String, common_head: Vector3,
        common_shoulders: Dictionary) -> void:
    if torso != SET and arms != SET:
        return
    var chest := rig.get_node_or_null(CHEST) as Node3D
    if chest == null:
        return
    if torso == SET and head == SET:
        var joint := chest.get_node_or_null("Neck/Head") as Node3D
        if joint != null:
            runtime.call("translate_local", joint, Profile.HEAD_BIND["Head"] - common_head)
    var delta := Vector3.ZERO
    if torso == SET:
        delta = SOCKET_ON_NEON.get(arms, Vector3.ZERO)
    elif arms == SET:
        delta = NEON_SOCKET_ON.get(torso, Vector3.ZERO)
    for side: String in ["L", "R"]:
        var key := "Shoulder_" + side
        var shoulder := chest.get_node_or_null(key) as Node3D
        if shoulder == null:
            continue
        var sign_x := -1.0 if side == "L" else 1.0
        if not delta.is_zero_approx():
            runtime.call("translate_local", shoulder, Vector3(sign_x * delta.x, delta.y, delta.z))
        elif torso == SET and arms == "R07":
            var desired: Vector3 = Profile.SHOULDER_BIND[key] + Vector3(sign_x * 0.042, 0.018, 0.015)
            runtime.call("translate_local", shoulder, desired - common_shoulders[key])


static func pose_hands(rig: Node3D, right: bool, left: bool) -> void:
    for side: String in ["L", "R"]:
        var s := "_" + side
        var hand := rig.get_node_or_null(CHEST + "/Shoulder" + s +
            "/UpperArm" + s + "/Forearm" + s + "/Hand" + s) as Node3D
        if hand == null:
            continue
        var closed := right if side == "R" else left
        if hand.has_meta(&"sera_neon_grip_closed") and bool(hand.get_meta(&"sera_neon_grip_closed")) == closed:
            continue
        var sign_x := 1.0 if side == "R" else -1.0
        for i in range(1, 5):
            var digit := "Digit%s_%d" % [s, i]
            var axis := hand.get_node_or_null("NEON_" + digit) as Node3D
            if axis == null:
                continue
            axis.rotation_degrees.z = -sign_x * (47.0 + 4.0 * i) if closed else 0.0
            var tip := axis.get_node_or_null("NEON_" + digit + "_tip") as Node3D
            if tip != null:
                tip.rotation_degrees.z = -sign_x * (60.0 + 3.0 * i) if closed else 0.0
        var thumb := hand.get_node_or_null("NEON_Thumb" + s) as Node3D
        if thumb != null:
            thumb.rotation_degrees = Vector3(0.0, -sign_x * 27.0, -sign_x * 10.0) if closed else Vector3.ZERO
            var tip := thumb.get_node_or_null("NEON_ThumbTip" + s) as Node3D
            if tip != null:
                tip.rotation_degrees.z = -sign_x * 38.0 if closed else 0.0
        hand.set_meta(&"sera_neon_grip_closed", closed)


static func level_exhibit_soles(rig: Node3D) -> void:
    # One update per NEXUS pose/equipment event, boots only.
    for leg: String in ["L", "R"]:
        var ankle := rig.get_node_or_null("Waist/Thigh_%s/LowerLeg_%s/Foot_%s" %
            [leg, leg, leg]) as Node3D
        if ankle == null:
            continue
        var yaw_basis := rig.global_basis.orthonormalized()
        var in_rig := yaw_basis.inverse() * ankle.global_basis.orthonormalized()
        var forward := Vector3(in_rig.z.x, 0.0, in_rig.z.z).normalized()
        if forward.length_squared() < 0.9:
            continue
        var flat := Basis(Vector3.UP.cross(forward), Vector3.UP, forward)
        var parent_world := ankle.get_parent_node_3d().global_basis.orthonormalized()
        ankle.quaternion = (parent_world.inverse() * yaw_basis * flat).get_rotation_quaternion()
