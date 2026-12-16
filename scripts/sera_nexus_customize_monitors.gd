extends Node3D
## Two diegetic screens; the command room owns camera timing and UI input.
const DISPLAY_SURFACE := preload("res://shaders/nexus_customize_display.gdshader")
## A modest distance behind the camera is important during the long dolly:
## an almost lens-mounted plane grows abruptly in the last frames.
const STATUS_DEPTH := 2.44
const EQUIPMENT_DEPTH := 2.36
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

var _camera: Camera3D
var _overview := Transform3D.IDENTITY
var _monitors: Array[Monitor] = []
var _shell_mat: StandardMaterial3D
var _transition := 0.0


## Call once with the camera in its overview pose. The controller stays in
## the room tree; it is not a child of the moving camera.
func configure(camera: Camera3D) -> void:
    _camera = camera
    _overview = camera.get_camera_transform()
    if not _monitors.is_empty():
        return
    _shell_mat = StandardMaterial3D.new()
    _shell_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    _shell_mat.vertex_color_use_as_albedo = true
    _shell_mat.vertex_color_is_srgb = true
    _monitors = [_make_monitor("Status", true), _make_monitor("Equipment", false)]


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
    var toward_eye := (_overview.origin - m.world_hinge).normalized()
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
        m.hinge.global_transform = Transform3D(Basis(facing), m.world_hinge)
        m.screen_mat.set_shader_parameter("boot", power)
        m.screen_mat.set_shader_parameter("feed", feed)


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
