extends Node3D
## Two diegetic screens; the command room owns camera timing and UI input.
const DISPLAY_SURFACE := preload("res://shaders/nexus_customize_display.gdshader")
## A modest distance behind the camera is important during the long dolly:
## an almost lens-mounted plane grows abruptly in the last frames.
const STATUS_DEPTH := 6.10
const EQUIPMENT_DEPTH := 4.35
const CLOSED_ANGLE := deg_to_rad(89.5)

class Monitor:
    var hinge: Node3D
    var shell: MeshInstance3D
    var screen: MeshInstance3D
    var screen_mat: ShaderMaterial
    var meters: Vector2
    var rim: float
    var world_hinge := Vector3.ZERO
    var closed := Quaternion.IDENTITY
    var open := Quaternion.IDENTITY
    var top_hinge: bool
    var support := Vector3.ZERO
    var parked_tip := Vector3.ZERO
    var swing_hint := Vector3.ZERO
    var link_length := Vector2.ONE
    var base_cap: MeshInstance3D
    var elbow_cap: MeshInstance3D
    var terminal_cap: MeshInstance3D
    var upper: MeshInstance3D
    var lower: MeshInstance3D
    var upper_inset: MeshInstance3D
    var lower_inset: MeshInstance3D

var _camera: Camera3D
var _overview := Transform3D.IDENTITY
var _monitors: Array[Monitor] = []
var _shell_mat: StandardMaterial3D
var _arm_metal: StandardMaterial3D
var _arm_trim: StandardMaterial3D
var _arm_insert: StandardMaterial3D
var _transition := 0.0


## Call once with the camera in its overview pose. The controller stays in
## the room tree; it is not a child of the moving camera.
func configure(camera: Camera3D, room: Transform3D) -> void:
    _camera = camera
    _overview = camera.get_camera_transform()
    if not _monitors.is_empty():
        return
    _shell_mat = StandardMaterial3D.new()
    _shell_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    _shell_mat.vertex_color_use_as_albedo = true
    _shell_mat.vertex_color_is_srgb = true
    _arm_metal = _arm_material(Color("#465c6b"), 0.48)
    _arm_trim = _arm_material(Color("#83939a"), 0.58)
    _arm_insert = _arm_material(Color("#9f783e"), 0.35)
    _monitors = [_make_monitor("Status", true), _make_monitor("Equipment", false)]
    # On the fixed rim of the overhead Scanner and the exterior edging
    # of Fixed/Pad; do not attach a monitor to one of the spinning optics.
    _seat_arm(_monitors[0], room, Vector3(-1.12, 6.57, -3.69),
        Vector3(-0.20, -0.76, 0.23), Vector3(-0.95, 0.45, -0.22))
    _seat_arm(_monitors[1], room, Vector3(1.63, 0.424, -3.43),
        Vector3(0.44, 1.02, 0.28), Vector3(0.97, -0.20, 0.42))


## The rects are the active glass area, in the logical pixels of the
## destination camera viewport. A rect with no area disables that panel.
## The screen's face, not the back of its housing, projects to each rect.
func layout(camera_pose: Transform3D, vertical_fov: float, view: Vector2,
        status_rect: Rect2, equipment_rect: Rect2) -> void:
    if not is_instance_valid(_camera) or _monitors.is_empty() or minf(view.x, view.y) < 2.0:
        return
    var pose := camera_pose.orthonormalized()
    pose.origin += pose.basis.x * _camera.h_offset + pose.basis.y * _camera.v_offset
    _layout_monitor(_monitors[0], pose, view, status_rect, STATUS_DEPTH, vertical_fov)
    _layout_monitor(_monitors[1], pose, view, equipment_rect, EQUIPMENT_DEPTH, vertical_fov)
    _apply_transition()


## One caller-owned SubViewport texture; top-left UV origin. The two crops
## do not create two render targets and never read back GPU pixels.
func set_content(texture: Texture2D, status_uv: Rect2, equipment_uv: Rect2) -> void:
    if _monitors.is_empty():
        return
    _map_content(_monitors[0], texture, status_uv)
    _map_content(_monitors[1], texture, equipment_uv)


## 0 = edge-on; 1 = facing the destination camera. Same pose in both
## directions, including during a reversed or interrupted camera motion.
func set_transition(progress: float) -> void:
    var next := clampf(progress, 0.0, 1.0)
    if is_equal_approx(next, _transition):
        return
    _transition = next
    _apply_transition()


func _make_monitor(label: String, top_hinge: bool) -> Monitor:
    var monitor := Monitor.new()
    monitor.top_hinge = top_hinge
    monitor.hinge = Node3D.new()
    monitor.hinge.name = label + "MonitorHinge"
    monitor.hinge.visible = false
    add_child(monitor.hinge)
    monitor.shell = _draw(monitor.hinge, "MachinedHousing", _shell_mat)
    monitor.screen_mat = ShaderMaterial.new()
    monitor.screen_mat.shader = DISPLAY_SURFACE
    monitor.screen = _draw(monitor.hinge, "DisplayGlass", monitor.screen_mat)
    monitor.screen.mesh = QuadMesh.new()
    var rig := Node3D.new()
    rig.name = label + "PhysicalSupport"
    add_child(rig)
    monitor.base_cap = _arm_pin(rig, "BoltedFoot", 0.118, 0.17, _arm_trim)
    monitor.elbow_cap = _arm_pin(rig, "ElbowJoint", 0.088, 0.20, _arm_trim)
    monitor.terminal_cap = _arm_pin(rig, "ScreenPin", 0.064, 0.15, _arm_trim)
    monitor.upper = _arm_bar(rig, "ProximalLink", _arm_metal)
    monitor.lower = _arm_bar(rig, "DistalLink", _arm_metal)
    monitor.upper_inset = _arm_bar(rig, "ProximalCasing", _arm_insert)
    monitor.lower_inset = _arm_bar(rig, "DistalCasing", _arm_insert)
    return monitor


func _draw(parent: Node3D, label: String, material: Material) -> MeshInstance3D:
    var draw := MeshInstance3D.new()
    draw.name = label
    draw.material_override = material
    draw.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    # Depth is real, but metal/glass UI should not pick up the room's ink.
    # The two panes also occlude ID ink from the room behind their glass.
    draw.set_meta("sera_outline_occluder_only", true)
    draw.set_meta("sera_preserve_authored_material", true)
    draw.set_meta("FX_NO_OUTLINE", true)
    parent.add_child(draw)
    return draw


func _layout_monitor(m: Monitor, camera_pose: Transform3D, view: Vector2,
        rect: Rect2, plane_depth: float, vertical_fov: float) -> void:
    m.hinge.visible = rect.has_area()
    if not rect.has_area():
        return
    var depth: float = maxf(_camera.near * 7.0, plane_depth)
    var units_per_pixel := 2.0 * depth * tan(deg_to_rad(vertical_fov) * 0.5) / view.y
    var dimensions := rect.size * units_per_pixel
    var rim := units_per_pixel * maxf(3.0, 7.0 * minf(view.x / 720.0, view.y / 1280.0))
    # Keep the hinge just outside the content rect instead of rotating the
    # pane through its centre (which occupies the adjacent useful space).
    var mount := Vector2(0.0, dimensions.y * 0.5 + rim * 0.63) if m.top_hinge else (
        Vector2(dimensions.x * 0.5 + rim * 0.63, 0.0))
    var from_center := (rect.get_center() - view * 0.5) * units_per_pixel
    m.world_hinge = camera_pose * Vector3(from_center.x + mount.x,
        -from_center.y + mount.y, -depth)
    m.open = camera_pose.basis.get_rotation_quaternion()
    # Closed orientation is evaluated once from the real overview, not by
    # a billboard that can flip when the camera crosses the hinge plane.
    var reach := maxf(m.support.distance_to(m.world_hinge),
        m.support.distance_to(m.parked_tip))
    m.link_length = Vector2(0.54, 0.54) * maxf(1.20, reach)
    var toward_eye := (_overview.origin - m.parked_tip).normalized()
    var up := _overview.basis.y
    if absf(toward_eye.dot(up)) > 0.995:
        up = camera_pose.basis.x
    if toward_eye.length_squared() < 0.5:
        toward_eye = camera_pose.basis.z
    var parked := Basis.looking_at(toward_eye, up, true)
    var spin := Basis(Vector3.RIGHT, CLOSED_ANGLE) if m.top_hinge else (
        Basis(Vector3.UP, -CLOSED_ANGLE))
    m.closed = (parked * spin).get_rotation_quaternion()
    m.screen.position = Vector3(-mount.x, -mount.y, 0.0)
    m.shell.position = m.screen.position
    if not dimensions.is_equal_approx(m.meters) or not is_equal_approx(rim, m.rim):
        m.meters = dimensions
        m.rim = rim
        (m.screen.mesh as QuadMesh).size = dimensions
        m.shell.mesh = _make_housing(dimensions, rim, m.top_hinge)


func _apply_transition() -> void:
    var amount := smoothstep(0.0, 1.0, _transition)
    # Begin lit, then bring the actual UI up once some front is visible.
    var power := lerpf(0.20, 1.0, smoothstep(0.05, 0.78, _transition))
    var feed := smoothstep(0.16, 0.88, _transition)
    for m in _monitors:
        if not m.hinge.visible:
            continue
        var facing := m.closed.slerp(m.open, amount).normalized()
        var tip := m.parked_tip.lerp(m.world_hinge, amount)
        tip += m.swing_hint * (sin(PI * amount) * 0.19)
        m.hinge.global_transform = Transform3D(Basis(facing), tip)
        _pose_arm(m, tip)
        m.screen_mat.set_shader_parameter("boot", power)
        m.screen_mat.set_shader_parameter("feed", feed)


func _seat_arm(m: Monitor, room: Transform3D, anchor: Vector3,
        parked_offset: Vector3, swing: Vector3) -> void:
    m.support = room * anchor
    m.parked_tip = room * (anchor + parked_offset)
    m.swing_hint = (room.basis * swing).normalized()


func _arm_material(tint: Color, metal: float) -> StandardMaterial3D:
    var result := StandardMaterial3D.new()
    result.albedo_color = tint
    result.metallic = metal
    result.roughness = 0.72
    result.emission_enabled = true
    result.emission = tint
    result.emission_energy_multiplier = 0.20
    return result


func _arm_pin(parent: Node3D, label: String, radius: float, width: float,
        material: Material) -> MeshInstance3D:
    var draw := _draw(parent, label, material)
    var collar := CylinderMesh.new()
    collar.top_radius = radius
    collar.bottom_radius = radius * 1.06
    collar.height = width
    collar.radial_segments = 12
    collar.rings = 0
    draw.mesh = collar
    return draw


func _arm_bar(parent: Node3D, label: String, material: Material) -> MeshInstance3D:
    var draw := _draw(parent, label, material)
    draw.mesh = BoxMesh.new()
    return draw


func _link(draw: MeshInstance3D, a: Vector3, b: Vector3,
        across: Vector3, dimensions: Vector2, spacing: float = 0.0) -> void:
    var axis := (b - a).normalized()
    var side := axis.cross(across).normalized()
    draw.global_transform = Transform3D(Basis(side, axis, across).scaled_local(
        Vector3(dimensions.x, a.distance_to(b), dimensions.y)), (a + b) * 0.5 + across * spacing)


func _pose_arm(m: Monitor, tip: Vector3) -> void:
    # Closed-form two rigid links; the arms fold without changing their
    # lengths or allowing the monitor's mounting pin to leave the terminal.
    var delta := tip - m.support
    var span := maxf(delta.length(), 0.001)
    var heading := delta / span
    var bend := (m.swing_hint - heading * m.swing_hint.dot(heading)).normalized()
    if bend.length_squared() < 0.5:
        bend = heading.cross(Vector3.FORWARD).normalized()
    var cross_pin := bend.cross(heading).normalized()
    var longitudinal := (m.link_length.x * m.link_length.x - m.link_length.y * m.link_length.y +
        span * span) / (2.0 * span)
    var altitude := sqrt(maxf(0.0, m.link_length.x * m.link_length.x - longitudinal * longitudinal))
    var elbow := m.support + heading * longitudinal + bend * altitude
    var pin_basis := Basis(Quaternion(Vector3.UP, cross_pin))
    m.base_cap.global_transform = Transform3D(Basis.IDENTITY, m.support)
    m.elbow_cap.global_transform = Transform3D(pin_basis, elbow)
    m.terminal_cap.global_transform = Transform3D(pin_basis, tip)
    _link(m.upper, m.support, elbow, cross_pin, Vector2(0.104, 0.13))
    _link(m.lower, elbow, tip, cross_pin, Vector2(0.090, 0.11))
    _link(m.upper_inset, m.support.lerp(elbow, 0.21), m.support.lerp(elbow, 0.78),
        cross_pin, Vector2(0.030, 0.016), 0.067)
    _link(m.lower_inset, elbow.lerp(tip, 0.23), elbow.lerp(tip, 0.77),
        cross_pin, Vector2(0.028, 0.015), 0.059)


func _map_content(m: Monitor, texture: Texture2D, rect: Rect2) -> void:
    var crop := rect.intersection(Rect2(Vector2.ZERO, Vector2.ONE))
    m.screen_mat.set_shader_parameter("use_content", texture != null and crop.has_area())
    m.screen_mat.set_shader_parameter("content_texture", texture)
    m.screen_mat.set_shader_parameter("content_crop",
        Vector4(crop.position.x, crop.position.y, crop.size.x, crop.size.y))


## Shell chassis plus the strips at the hinge in one mesh. Stable hard
## bevels, distinct side finish and no transparent/coplanar decorative coat.
func _make_housing(size: Vector2, rim: float, top_hinge: bool) -> ArrayMesh:
    var depth := 0.017 if top_hinge else 0.021
    var front := _ring(size * 0.5 + Vector2.ONE * rim * 0.67, rim * 0.64, -0.002)
    var bevel := _ring(size * 0.5 + Vector2.ONE * rim, rim * 0.82, -0.006)
    var back := _ring(size * 0.5 + Vector2.ONE * rim * 0.78, rim * 0.70, -depth)
    var tool := SurfaceTool.new()
    tool.begin(Mesh.PRIMITIVE_TRIANGLES)
    var face := Color("#243946")
    var return_fold := Color("#141f26")
    for index in range(front.size()):
        var next := (index + 1) % front.size()
        var accent := Color("#657c87") if index in [0, 1, 7] else Color("#374d58")
        _triangle(tool, Vector3(0.0, 0.0, -0.002), front[index], front[next], face)
        _quad(tool, front[next], front[index], bevel[index], bevel[next], accent)
        _quad(tool, bevel[next], bevel[index], back[index], back[next], return_fold)
        _triangle(tool, Vector3(0.0, 0.0, -depth), back[next], back[index], Color("#283942"))
    # A few contact markers at the powered hinge, outside the active glass.
    # Caps are raised on the bevel, separated from the active display.
    var front_marker := -0.001
    if top_hinge:
        var edge := size.y * 0.5
        _chip(tool, Rect2(-size.x * 0.11, edge + rim * 0.17, size.x * 0.22, rim * 0.34),
            front_marker, Color("#6ca2ac"))
    else:
        var edge := size.x * 0.5
        for center in [-0.29, 0.29]:
            _chip(tool, Rect2(edge + rim * 0.13, size.y * center - rim * 1.2,
                rim * 0.33, rim * 2.4), front_marker, Color("#7b9c9b"))
    return tool.commit()


func _ring(extent: Vector2, corner: float, z: float) -> PackedVector3Array:
    var c := minf(corner, minf(extent.x, extent.y) * 0.6)
    var x := extent.x
    var y := extent.y
    return PackedVector3Array([
        Vector3(-x + c, y, z), Vector3(x - c, y, z),
        Vector3(x, y - c, z), Vector3(x, -y + c, z),
        Vector3(x - c, -y, z), Vector3(-x + c, -y, z),
        Vector3(-x, -y + c, z), Vector3(-x, y - c, z)])


func _chip(tool: SurfaceTool, rect: Rect2, z: float, tint: Color) -> void:
    _quad(tool, Vector3(rect.position.x, rect.end.y, z), Vector3(rect.end.x, rect.end.y, z),
        Vector3(rect.end.x, rect.position.y, z), Vector3(rect.position.x, rect.position.y, z), tint)


func _quad(tool: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, tint: Color) -> void:
    _triangle(tool, a, b, c, tint)
    _triangle(tool, a, c, d, tint)


func _triangle(tool: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, tint: Color) -> void:
    var normal := (c - a).cross(b - a).normalized()
    for vertex in [a, b, c]:
        tool.set_color(tint)
        tool.set_normal(normal)
        tool.add_vertex(vertex)
