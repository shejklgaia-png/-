extends RefCounted
## The rigid approved geometry is not altered. The original opaque material is
## the RGB visible-ID witness; a single visible color coat replaces it.
const Profile = preload("res://scripts/sera_neon_profile.gd")
const RENDER_ORDER = preload("res://scripts/render_order_policy.gd")
const COAT = preload("res://shaders/sera_neon_armor.gdshader")
const WALL = preload("res://shaders/sera_neon_wall.gdshader")
const BONE = preload("res://shaders/sera_neon_bone.gdshader")
const SOLID = preload("res://shaders/sera_neon_solid.gdshader")
const ENAMEL = preload("res://shaders/sera_neon_enamel.gdshader")
const VISOR = preload("res://shaders/sera_neon_visor.gdshader")
const GLASS = preload("res://assets/neon_glass.png")
const SET := Profile.SET
const CHEST := "Waist/Torso/Chest"
# Chest-local deltas from each existing shoulder bind (right side).
# Move the socket, not the shell alone: carry upper arm, elbow and hand as one.
# S04 uses _fit_s04; the R07 collar and NEON's own native bind stay separate.
const SOCKET_ON_NEON := {
    "WHT": Vector3(-0.076, 0.004, -0.048),
    "D02": Vector3(-0.076, 0.004, -0.048),
    "ARIA": Vector3(-0.094, 0.008, -0.045),
    "VSP": Vector3(-0.112, 0.007, -0.047),
    "S01": Vector3(-0.070, 0.004, -0.048),
    "FIN": Vector3(-0.100, 0.004, -0.048),
    "ORG": Vector3(-0.040, 0, 0),
    "PAK": Vector3(-0.017, 0, 0),
    "C": Vector3(-0.068, 0, 0),
}
# The torn left arm of D02 hangs from the chest itself, so the shoulder shift does not reach it.
const D02_STUMP_ON_NEON := Vector3(0.034, 0.004, -0.048)
const NEON_SOCKET_ON := {
    "WHT": Vector3(-0.073, 0.003, -0.038),
    "D02": Vector3(-0.073, 0.003, -0.038),
    "ARIA": Vector3(-0.024, 0.000, -0.036),
    "VSP": Vector3(-0.055, 0.001, -0.026),
    "S01": Vector3(-0.040, 0.000, -0.036),
    "FIN": Vector3(-0.050, 0.000, -0.036),
    "C": Vector3(-0.030, 0.099, -0.039),
}
const SWORD_CONTACT := Vector3(0.108, -0.045, 0.0)
const OPTICAL := &"sera_neon_optical_native_tint"
const BONE_TAG := &"sera_neon_bone_native_tint"
const SOLID_TAG := &"sera_neon_solid_native_tint"
const LOOK := &"sera_neon_solid_look"
const SOLID_NODE := &"NEON_SolidGlass"
const DENSITY := &"sera_neon_shell_density"
const ACROSS := &"sera_neon_bone_across"
const COAT_NODE := &"NEON_OpticalColor"
const BONE_NODE := &"NEON_BoneDepth"
const WALL_NODE := &"NEON_InnerWall"
static var _materials: Dictionary = {}
static var _walls: Dictionary = {}
static var _solids: Dictionary = {}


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


## GLBの節の名（装備枠__関節__部品_材質）から、部品の名だけを取り出す。
static func _panel_name(label: String) -> String:
    return label.get_slice("__", label.get_slice_count("__") - 1).get_slice("_", 0)


static func tag_panel(piece: MeshInstance3D, label: String, material: StandardMaterial3D) -> void:
    for suffix: String in Profile.OPTICAL_MATERIALS:
        if label.ends_with(suffix):
            piece.set_meta(OPTICAL, material.albedo_color)
            if Profile.SHELL_DENSITY.has(_panel_name(label)):
                piece.set_meta(DENSITY, Profile.SHELL_DENSITY[_panel_name(label)])
    for suffix: String in Profile.SOLID_GLASS:
        if label.ends_with(suffix):
            piece.set_meta(SOLID_TAG, material.albedo_color)
    for suffix: String in Profile.ENAMEL:
        if label.ends_with(suffix):
            piece.set_meta(SOLID_TAG, material.albedo_color)
            piece.set_meta(LOOK, VISOR if suffix == "_Visor" else ENAMEL)
    for suffix: String in Profile.BONE_MATERIALS:
        if label.ends_with(suffix):
            piece.set_meta(BONE_TAG, material.albedo_color)
            piece.set_meta(ACROSS, Profile.BONE_ACROSS.get(
                _panel_name(label), Vector3.ONE))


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
    return piece.get_meta(OPTICAL, piece.get_meta(SOLID_TAG, piece.get_meta(BONE_TAG, Color.WHITE)))


static func _visual_material(tint: Color, density := 0.0) -> ShaderMaterial:
    # The alpha of the cache key carries the shell density (0 = shader default).
    tint.a = 1.0
    var key := Color(tint.r, tint.g, tint.b, density)
    if _materials.has(key):
        return _materials[key] as ShaderMaterial
    var coating := ShaderMaterial.new()
    coating.shader = COAT
    coating.render_priority = RENDER_ORDER.PHYSICAL_TINTED_ARMOR
    coating.set_shader_parameter("shell_tint", tint)
    coating.set_shader_parameter("inner_glass", GLASS)
    if density >= 1.0:
        coating.set_shader_parameter("backed", 1.0)
    elif density > 0.0:
        coating.set_shader_parameter("clear_alpha", density)
    # Hot authored pigment cache, bounded for users who make many paint swatches.
    if _materials.size() < 48:
        _materials[key] = coating
    return coating


static func _wall_material(tint: Color) -> ShaderMaterial:
    tint.a = 1.0
    if _walls.has(tint):
        return _walls[tint] as ShaderMaterial
    var wall := ShaderMaterial.new()
    wall.shader = WALL
    wall.set_shader_parameter("shell_tint", tint)
    if _walls.size() < 48:
        _walls[tint] = wall
    return wall


static func _layer(piece: MeshInstance3D, title: StringName) -> MeshInstance3D:
    var layer := MeshInstance3D.new()
    layer.name = title
    layer.mesh = piece.mesh
    layer.layers = piece.layers
    layer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    layer.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
    layer.set_meta("sera_skip_common_id_outline", true)
    layer.set_meta("FX_NO_OUTLINE", true)
    piece.add_child(layer)
    return layer


## 殻は2枚で描く。奥の壁（裏の面だけ、不透明の暗い色）→ 内部骨格 → 手前の色付きの殻（半透明）。
## 奥の壁があるので、背景の明るさに関係なく内部骨格が見える。
static func refresh_coat(piece: MeshInstance3D) -> void:
    if piece.has_meta(BONE_TAG) and piece.visible:
        _refresh_bone(piece)
        return
    if piece.has_meta(SOLID_TAG) and piece.visible:
        _refresh_solid(piece)
        return
    if not piece.has_meta(OPTICAL) or not piece.visible:
        return
    var coating := piece.get_node_or_null(NodePath(COAT_NODE)) as MeshInstance3D
    var wall := piece.get_node_or_null(NodePath(WALL_NODE)) as MeshInstance3D
    if coating == null:
        coating = _layer(piece, COAT_NODE)
        coating.sorting_use_aabb_center = true
        wall = _layer(piece, WALL_NODE)
        piece.layers = 0
    var tint := _tint(piece)
    if not coating.has_meta(&"sera_neon_tint") or coating.get_meta(&"sera_neon_tint") != tint:
        coating.material_override = _visual_material(tint, float(piece.get_meta(DENSITY, 0.0)))
        wall.material_override = _wall_material(tint)
        coating.set_meta(&"sera_neon_tint", tint)


## 厚い色ガラス(襟、円盤、髪の先)は、不透明の1枚で描く。
static func _refresh_solid(piece: MeshInstance3D) -> void:
    var solid := piece.get_node_or_null(NodePath(SOLID_NODE)) as MeshInstance3D
    if solid == null:
        solid = _layer(piece, SOLID_NODE)
        piece.layers = 0
    var tint := _tint(piece)
    tint.a = 1.0
    if solid.has_meta(&"sera_neon_tint") and solid.get_meta(&"sera_neon_tint") == tint:
        return
    var look: Shader = piece.get_meta(LOOK, SOLID)
    var key := [look, tint]
    if not _solids.has(key):
        var material := ShaderMaterial.new()
        material.shader = look
        material.set_shader_parameter("shell_tint" if look == SOLID else "body_tint", tint)
        if look == SOLID:
            material.set_shader_parameter("inner_glass", GLASS)
        if _solids.size() >= 64:
            _solids.clear()
        _solids[key] = material
    solid.material_override = _solids[key]
    solid.set_meta(&"sera_neon_tint", tint)


## 骨は1枚で描く。中心より手前を明るく、奥を暗くする。
static func _refresh_bone(piece: MeshInstance3D) -> void:
    var bone := piece.get_node_or_null(NodePath(BONE_NODE)) as MeshInstance3D
    if bone == null:
        bone = _layer(piece, BONE_NODE)
        var box := piece.mesh.get_aabb()
        var across: Vector3 = piece.get_meta(ACROSS, Vector3.ONE)
        var material := ShaderMaterial.new()
        material.shader = BONE
        material.set_shader_parameter("heart", box.get_center())
        material.set_shader_parameter("across", across)
        material.set_shader_parameter("span", maxf(0.02, (box.size * across).length() * 0.36))
        bone.material_override = material
        piece.layers = 0
    var tint := _tint(piece)
    tint.a = 1.0
    if not bone.has_meta(&"sera_neon_tint") or bone.get_meta(&"sera_neon_tint") != tint:
        (bone.material_override as ShaderMaterial).set_shader_parameter("bone_tint", tint)
        bone.set_meta(&"sera_neon_tint", tint)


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
    if torso == SET and arms == "D02":
        for part: Node in chest.get_children():
            if part is MeshInstance3D and str(part.get_meta("sera_equipment_slot", "")) == "arms" \
                    and str(part.get_meta("sera_equipment_set", "")) == "D02":
                runtime.call("translate_local", part, D02_STUMP_ON_NEON)
    for side: String in ["L", "R"]:
        var key := "Shoulder_" + side
        var shoulder := chest.get_node_or_null(key) as Node3D
        if shoulder == null:
            continue
        var sign_x := -1.0 if side == "L" else 1.0
        if not delta.is_zero_approx():
            runtime.call("translate_local", shoulder, Vector3(sign_x * delta.x, delta.y, delta.z))


static func pose_hands(rig: Node3D, right: bool, left_grasp: float) -> void:
    for side: String in ["L", "R"]:
        var s := "_" + side
        var hand := rig.get_node_or_null(CHEST + "/Shoulder" + s +
            "/UpperArm" + s + "/Forearm" + s + "/Hand" + s) as Node3D
        if hand == null:
            continue
        var closure := (1.0 if right else 0.0) if side == "R" else clampf(left_grasp,0.0,1.0)
        if is_equal_approx(float(hand.get_meta(&"sera_neon_grip_amount",-1.0)),closure):
            continue
        var sign_x := 1.0 if side == "R" else -1.0
        for i in range(1, 5):
            var digit := "Digit%s_%d" % [s, i]
            var axis := hand.get_node_or_null("NEON_" + digit) as Node3D
            if axis == null:
                continue
            axis.rotation_degrees.z = -sign_x * (47.0 + 4.0 * i) * closure
            var tip := axis.get_node_or_null("NEON_" + digit + "_tip") as Node3D
            if tip != null:
                tip.rotation_degrees.z = -sign_x * (60.0 + 3.0 * i) * closure
        var thumb := hand.get_node_or_null("NEON_Thumb" + s) as Node3D
        if thumb != null:
            thumb.rotation_degrees = Vector3(0.0, -sign_x * 27.0, -sign_x * 10.0) * closure
            var tip := thumb.get_node_or_null("NEON_ThumbTip" + s) as Node3D
            if tip != null:
                tip.rotation_degrees.z = -sign_x * 38.0 * closure
        hand.set_meta(&"sera_neon_grip_amount", closure)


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
