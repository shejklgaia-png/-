extends RefCounted
## R6 is authored in the world coordinates of command_nexus. Only the native
## PackedScene is reusable. Its materials are local to each scene instance.
const ROOM := "res://assets/nexus/r7/interior.scn"
const MonitorDriver = preload("res://scripts/sera_monitor_24fps_driver.gd")
const ANCHORS := {
    "SYSTEM": "System", "TRAINING": "Training",
    "DATA ARCHIVE": "Archive", "DEPLOYMENT": "Kiosk"
}
const SHAPES := {
    "SYSTEM": ["System/Housing", "System/Keys", "System/SysDisplay"],
    "TRAINING": ["Training/Housing", "Training/Stick", "Training/Mast",
        "Training/TrainDisplay", "Training/Tracker"],
    "DATA ARCHIVE": ["Archive/Housing"],
    "GATE_ARCH": ["Fixed/Portal"],
    "DEPLOYMENT": ["Kiosk/Housing"]
}

# Only the portal and movable leaves use this variant of the R6 atlas
# shader. Keep the original baked lighting, trim, LAUNCH / BAY and bolts.
const GATE_SURFACE := """
shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;
uniform sampler2D albedo_image : source_color, filter_linear_mipmap, repeat_enable;
uniform float brightness = 1.0;
void fragment() {
    vec2 px = UV * 2048.0;
    vec2 sample_uv = UV;
    // Centre the original DEPLOYMENT lettering inside its frame.
    if (px.x > 1545.0 && px.x < 2021.0 && px.y > 9.0 && px.y < 87.0) {
        sample_uv.x = clamp(px.x + 38.0, 1629.0, 2029.0) / 2048.0;
    }
    vec3 paint = texture(albedo_image, sample_uv).rgb;
    float aa = max(1.0, fwidth(px.y) * 0.55);
    float side = px.x < 1280.0 ? -1.0 : 1.0;
    vec2 local_px = px - vec2(1280.0 + side * 128.0, 539.0);
    if (abs(local_px.x) < 59.0 && abs(local_px.y) < 60.0) {
        // Paired outward chevrons travel with the two door leaves.
        float d = abs(abs(side * local_px.x + abs(local_px.y) * 0.55 - 13.0) - 19.0);
        float edge = max(d - 8.0, abs(local_px.y) - 46.0);
        vec3 steel = vec3(0.075, 0.153, 0.214);
        vec3 amber = vec3(1.0, 0.774, 0.382);
        if (!OUTPUT_IS_SRGB) {
            steel = vec3(0.0066, 0.0203, 0.0376);
            amber = vec3(1.0, 0.561, 0.121);
        }
        paint = mix(amber, steel, smoothstep(-aa, aa, edge));
    }
    vec3 tint = COLOR.rgb;
    if (!OUTPUT_IS_SRGB) {
        tint = mix(tint / 12.92, pow((tint + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), tint));
    }
    ALBEDO = paint * tint * brightness;
}
"""

static var _packed: PackedScene
var root: Node3D
var load_failure := ""
var _feed_sources: Dictionary = {}
# Only room devices are owned here. Shared room/background geometry stays live.
const FOCUS_DEVICE_PATHS := {
    "SYSTEM": ["System", "Feeds/System"],
    "TRAINING": ["Training", "Feeds/Training"],
    "DATA ARCHIVE": ["Archive", "Feeds/Archive"],
    "DEPLOYMENT": ["Kiosk", "Feeds/Deployment", "Fixed/Portal", "DeploymentSlidingArmor"],
}
const FOCUS_EDGE_MARGIN := 0.18
var _focus_devices: Dictionary = {}
var _hidden_focus_devices: Dictionary = {}


# Start only on actual entry. The shutter and camera can keep animating
# while the self-contained native scene is read. Both textures and the
# shader are subresources, so running a checkout needs no editor import.
static func begin_prefetch() -> bool:
    if _packed != null or not ResourceLoader.exists(ROOM):
        return false
    var status := ResourceLoader.load_threaded_get_status(ROOM)
    if status in [ResourceLoader.THREAD_LOAD_IN_PROGRESS, ResourceLoader.THREAD_LOAD_LOADED]:
        return true
    return ResourceLoader.load_threaded_request(ROOM, "PackedScene") == OK


static func finish_prefetch(tree: SceneTree, deadline_ms: int) -> bool:
    var status := ResourceLoader.load_threaded_get_status(ROOM)
    while status == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
        if Time.get_ticks_msec() >= deadline_ms:
            return false
        await tree.process_frame
        status = ResourceLoader.load_threaded_get_status(ROOM)
    if status != ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
        _packed = ResourceLoader.load_threaded_get(ROOM) as PackedScene
    return true


func _unavailable(reason: String) -> bool:
    load_failure = reason
    if is_instance_valid(root):
        root.free()
        root = null
    # A failed instance must not pin an incomplete scene across visits.
    _packed = null
    return false


func mount(host: Node3D, parts: Dictionary, materials: Array[ShaderMaterial]) -> bool:
    if _packed == null:
        if not ResourceLoader.exists(ROOM):
            return _unavailable("interior.scn missing")
        _packed = ResourceLoader.load(ROOM, "PackedScene") as PackedScene
    if _packed == null:
        return _unavailable("interior.scn load failed")
    root = _packed.instantiate() as Node3D
    if root == null:
        return _unavailable("interior.scn instance failed")
    # Check both material families before attaching anything to the live HUD.
    var surfaces: Array[ShaderMaterial] = []
    for path in ["Fixed/Pad", "Fixed/Bulkhead"]:
        var draw := root.get_node_or_null(path) as MeshInstance3D
        if draw == null or draw.mesh == null:
            return _unavailable(path + " missing mesh")
        var mat := draw.material_override as ShaderMaterial
        if mat == null or mat.shader == null:
            return _unavailable(path + " missing material")
        var albedo := mat.get_shader_parameter("albedo_image") as Texture2D
        if albedo == null or albedo.get_width() == 0 or albedo.get_height() == 0:
            return _unavailable(path + " missing texture")
        surfaces.append(mat)
    # Reuse the embedded atlas. Only these three meshes carry the six displays.
    # Archive combines the two screens and their housing in a single surface.
    var atlas := surfaces[0].get_shader_parameter("albedo_image") as Texture2D
    var gate_shader := Shader.new()
    gate_shader.code = GATE_SURFACE
    var gate_material := ShaderMaterial.new()
    gate_material.shader = gate_shader
    gate_material.set_shader_parameter("albedo_image", atlas)
    for gate_path in ["Fixed/Portal", "DeploymentSlidingArmor/Left", "DeploymentSlidingArmor/Right"]:
        var gate_piece := root.get_node_or_null(gate_path) as MeshInstance3D
        if gate_piece != null:
            gate_piece.material_override = gate_material
    surfaces.append(gate_material)
    var playback := MonitorDriver.nexus_playback(atlas)
    for path in ["System/SysDisplay", "Training/TrainDisplay", "Archive/Housing"]:
        var panel := root.get_node_or_null(path) as MeshInstance3D
        if panel == null or panel.mesh == null:
            return _unavailable(path + " missing display")
        panel.material_override = playback
    surfaces.append(playback)
    # Leave room for the floor rack. Keep the placement anchor rigid and
    # compress all three console layers together before capturing hit shapes.
    var screen := root.get_node("System/SysDisplay") as MeshInstance3D
    var bounds: AABB = screen.transform * screen.mesh.get_aabb()
    var pivot := bounds.position.x + bounds.size.x * 0.32
    var compact := Transform3D(Basis.IDENTITY.scaled(Vector3(0.70, 1, 1)),
        Vector3.RIGHT * pivot * 0.30)
    for path in SHAPES["SYSTEM"]:
        var layer := root.get_node(path) as Node3D
        layer.transform = compact * layer.transform
    host.add_child(root)
    _register_focus_devices()
    materials.append_array(surfaces)
    for key in ["SYSTEM", "TRAINING", "DATA ARCHIVE"]:
        parts[key] = _world_groups(key)

    # Both placement editors reserve precisely the last DEPLOYMENT cluster
    # for the movable kiosk. The portal and closed-door hit area never follow it.
    var portal := _world_groups("GATE_ARCH")
    for side in ["Left", "Right"]:
        var leaf := root.get_node("DeploymentSlidingArmor/" + side) as MeshInstance3D
        var corners := PackedVector3Array()
        for i in range(8):
            corners.append(leaf.global_transform * leaf.mesh.get_aabb().get_endpoint(i))
        portal.append(corners)
    var kiosk := PackedVector3Array()
    for cluster in _world_groups("DEPLOYMENT"):
        kiosk.append_array(cluster)
    portal.append(kiosk)
    parts["DEPLOYMENT"] = portal
    return true


func _world_groups(key: String) -> Array:
    var result: Array = []
    for path in SHAPES[key]:
        var draw := root.get_node(path) as MeshInstance3D
        var groups: Array = draw.mesh.get_meta("nexus_selection_local_groups")
        var pose := draw.global_transform
        for points: PackedVector3Array in groups:
            result.append(pose * points)
    return result


func capture(sources: Dictionary, leaves: Array[MeshInstance3D]) -> void:
    for key in SHAPES:
        sources[key] = []
        for path in SHAPES[key]:
            sources[key].append({"node": root.get_node(path), "exact_faces": true})
    for side in ["Left", "Right"]:
        leaves.append(root.get_node("DeploymentSlidingArmor/" + side) as MeshInstance3D)


func anchor(key: String) -> Node3D:
    return root.get_node(ANCHORS[key]) as Node3D


func _register_focus_devices() -> void:
    _focus_devices.clear()
    for target in FOCUS_DEVICE_PATHS:
        var devices: Array[Node3D] = []
        for path in FOCUS_DEVICE_PATHS[target]:
            var device := root.get_node_or_null(path) as Node3D
            if device == null:
                continue
            # The RGB-ID pass observes this subtree's visibility on the same
            # frame, including children under the architecture's static root.
            device.set_meta("sera_id_visibility_group", true)
            devices.append(device)
        _focus_devices[target] = devices


func set_focus_exhibit(stand: Node3D, rack: Node3D) -> void:
    # These remain part of the original rig and equipment hierarchy.
    _focus_devices["CUSTOMIZE"] = [stand, rack]


func restore_focus_devices() -> void:
    for device in _hidden_focus_devices:
        if is_instance_valid(device):
            device.visible = bool(_hidden_focus_devices[device])
    _hidden_focus_devices.clear()


func cull_focus_devices(camera: Camera3D, selected: String) -> void:
    restore_focus_devices()
    if not is_instance_valid(camera) or selected.is_empty():
        return
    var viewport_size := camera.get_viewport().get_visible_rect().size
    if viewport_size.x <= 0.0 or viewport_size.y <= 0.0:
        return
    var inside := camera.project_position(viewport_size * 0.5, (camera.near + camera.far) * 0.5)
    var planes := camera.get_frustum()
    for target in _focus_devices:
        if target == selected:
            continue
        for device: Node3D in _focus_devices[target]:
            if is_instance_valid(device) and device.visible and (
                    _device_is_outside(device, planes, inside)):
                _hidden_focus_devices[device] = device.visible
                device.hide()


func _device_is_outside(device: Node3D, planes: Array[Plane], inside: Vector3) -> bool:
    # Projecting only the center (or asking if any corner is inside) would
    # incorrectly hide large objects crossing the frame. Require a single
    # plane separating all geometry from the camera, with some extra margin.
    var points := PackedVector3Array()
    var nodes := device.find_children("*", "GeometryInstance3D", true, false)
    if device is GeometryInstance3D:
        nodes.push_front(device)
    for node in nodes:
        var draw := node as GeometryInstance3D
        if not draw.is_visible_in_tree():
            continue
        var bounds := draw.custom_aabb
        if not bounds.has_surface():
            bounds = draw.get_aabb()
        bounds = bounds.grow(draw.extra_cull_margin)
        if not bounds.has_surface():
            continue
        for i in range(8):
            points.append(draw.global_transform * bounds.get_endpoint(i))
    if points.is_empty():
        return false
    for plane in planes:
        var direction := signf(plane.distance_to(inside))
        if direction == 0.0:
            continue
        var fully_outside := true
        for point in points:
            if direction * plane.distance_to(point) >= -FOCUS_EDGE_MARGIN:
                fully_outside = false
                break
        if fully_outside:
            return true
    return false


func move_feed(key: String, delta: Transform3D) -> void:
    # A placement event alone can deform a lead. Always start at the R6 pose
    # so repeated edits and saved restores cannot accumulate numerical drift.
    var label: String = "Deployment" if key == "DEPLOYMENT" else ANCHORS[key]
    var feed := root.get_node("Feeds/" + label) as MeshInstance3D
    if not _feed_sources.has(key):
        _feed_sources[key] = feed.mesh
    var source: ArrayMesh = _feed_sources[key]
    if delta.is_equal_approx(Transform3D.IDENTITY):
        feed.mesh = source
        return
    var arrays := source.surface_get_arrays(0)
    var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
    var weights: PackedFloat32Array = source.get_meta("terminal_weights")
    for i in range(vertices.size()):
        vertices[i] = vertices[i].lerp(delta * vertices[i], weights[i])
    arrays[Mesh.ARRAY_VERTEX] = vertices
    var mesh := ArrayMesh.new()
    mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
    feed.mesh = mesh
