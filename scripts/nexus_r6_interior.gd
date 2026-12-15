extends RefCounted
## R6 is authored in the world coordinates of command_nexus. Only the native
## PackedScene is reusable. Its materials are local to each scene instance.
const ROOM := "res://assets/nexus/r6/interior.scn"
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

static var _packed: PackedScene
var root: Node3D
var _feed_sources: Dictionary = {}


# Start only on actual entry. The shutter and camera can keep animating
# while the first native scene and its two imported textures are read.
static func begin_prefetch() -> bool:
    return _packed == null and ResourceLoader.load_threaded_request(ROOM, "PackedScene") == OK


static func finish_prefetch(tree: SceneTree) -> void:
    var status := ResourceLoader.load_threaded_get_status(ROOM)
    while status == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
        await tree.process_frame
        status = ResourceLoader.load_threaded_get_status(ROOM)
    if status != ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
        _packed = ResourceLoader.load_threaded_get(ROOM) as PackedScene


func mount(host: Node3D, parts: Dictionary, materials: Array[ShaderMaterial]) -> bool:
    if _packed == null:
        _packed = ResourceLoader.load(ROOM, "PackedScene") as PackedScene
    if _packed == null:
        return false
    root = _packed.instantiate() as Node3D
    if root == null:
        return false
    # Fail before modifying the live scene if an export lost an external texture.
    for path in ["Fixed/Pad", "Fixed/Bulkhead"]:
        var draw := root.get_node_or_null(path) as MeshInstance3D
        var mat := draw.material_override as ShaderMaterial if draw != null else null
        if mat == null or mat.shader == null or mat.get_shader_parameter("albedo_image") == null:
            root.free()
            return false
    host.add_child(root)
    for path in ["Fixed/Pad", "Fixed/Bulkhead"]:
        var draw := root.get_node(path) as MeshInstance3D
        materials.append(draw.material_override as ShaderMaterial)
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
