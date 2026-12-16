extends RefCounted
const StaticBake = preload("res://scripts/sera_static_bake.gd")
## SERA BASE / Ver.2.11 initial GRID layout preview.
## Drawn off the overview at camera-right, not an independent scene.
## Economy and electrical simulation remain separate from the board.
const FixedLayout = preload("res://scripts/sera_base_authored_layout.gd")
const GRID_SIDE: int = 10
const BOARD_SIDES = [10, 12, 14, 16, 18]
const MAX_SIDE: int = 18
const CELL_PITCH: float = 1.024
const TILE_WIDTH: float = 0.936
const BOARD_CENTER: Vector3 = Vector3(35.5, 0.0, -20.0)
const GENERATOR_ORIGIN: Vector3 = Vector3(8.85, 0.0, -1.65)
# Electrical clearance and placement use the original uniform path samples.
const CABLE_SEGMENTS: int = 48
# Four pieces of FixedLayout.board_point. The straight ramp needs just
# its endpoints. Keep all three joins at the exact authored positions.
const CABLE_STEPS := [5, 1, 9, 9]
const TUBE_SIDES: int = 4
const CAMERA_SIZE: float = 33.0


static func board_focus() -> Vector3:
    return BOARD_CENTER + Vector3(0.0, 0.4, 0.0)


static func cable_point(t: float) -> Vector3:
    return FixedLayout.board_point(clampf(t,0.0,1.0))


static func _metal(color: Color, glow: bool = false) -> StandardMaterial3D:
    var mat := StandardMaterial3D.new()
    mat.albedo_color = color
    mat.metallic = 0.22 if not glow else 0.08
    mat.roughness = 0.67
    if glow:
        mat.emission_enabled = true
        mat.emission = color
        mat.emission_energy_multiplier = 1.35
    return mat


static func _box(parent: Node3D, name: String, at: Vector3,
        size: Vector3, color: Color, luminous: bool = false) -> void:
    var item := MeshInstance3D.new()
    item.name = name
    if name == "GridFoundation":
        item.mesh = preload("res://scripts/sera_base_polygon_meshes.gd").box_faces("shell")
        item.scale = size
    else:
        var box := BoxMesh.new()
        box.size = size
        item.mesh = box
    item.material_override = _metal(color, luminous)
    item.position = at
    parent.add_child(item)


static func _tube(parent: Node3D, name: String, radius: float,
        color: Color, y_offset: float = 0.0, luminous: bool = false) -> void:
    # Only the upper half of each run is visible from BASE and GRID.
    var vertices := PackedVector3Array()
    var normals := PackedVector3Array()
    var indices := PackedInt32Array()
    var samples := PackedFloat32Array([0.0])
    for piece in range(CABLE_STEPS.size()):
        var steps: int = CABLE_STEPS[piece]
        for i in range(1, steps + 1):
            samples.append((float(piece) + float(i) / steps) / CABLE_STEPS.size())
    var stride := (TUBE_SIDES >> 1) + 1
    for t in samples:
        var point: Vector3 = cable_point(t) + Vector3.UP * y_offset
        var before: Vector3 = cable_point(maxf(0.0, t - 0.005))
        var after: Vector3 = cable_point(minf(1.0, t + 0.005))
        var tangent: Vector3 = (after - before).normalized()
        var across: Vector3 = tangent.cross(Vector3.UP).normalized()
        for side in range(stride):
            var theta: float = float(side) / float(TUBE_SIDES) * TAU
            var normal: Vector3 = across * cos(theta) + Vector3.UP * sin(theta)
            vertices.append(point + normal * radius)
            normals.append(normal)
    for row in range(samples.size() - 1):
        for side in range(stride - 1):
            var a: int = row * stride + side
            var b: int = a + 1
            var c: int = a + stride
            var d: int = b + stride
            indices.append_array(PackedInt32Array([a, b, c, b, d, c]))
    var arrays: Array = []
    arrays.resize(Mesh.ARRAY_MAX)
    arrays[Mesh.ARRAY_VERTEX] = vertices
    arrays[Mesh.ARRAY_NORMAL] = normals
    arrays[Mesh.ARRAY_INDEX] = indices
    var mesh := ArrayMesh.new()
    mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
    var item := MeshInstance3D.new()
    item.name = name
    item.mesh = mesh
    item.material_override = _metal(color, luminous)
    parent.add_child(item)


static func pitch_for(side: int) -> float:
    return CELL_PITCH * float(GRID_SIDE) / float(side)


static func tile_width_for(side: int) -> float:
    return TILE_WIDTH * float(GRID_SIDE) / float(side)


static func rebuild_preview_cells(stage: Node3D, side: int) -> bool:
    var frame := stage.get_node_or_null("PowerGrid10x10") as Node3D
    if frame == null or not BOARD_SIDES.has(side):
        return false
    for shade in range(2):
        var old := frame.get_node_or_null("PowerTileShade%d" % shade)
        if old != null:
            frame.remove_child(old)
            old.queue_free()
    _cells(frame, side)
    return true


static func _cells(parent: Node3D, side: int = GRID_SIDE) -> void:
    var tile_mesh := PlaneMesh.new()
    var width := tile_width_for(side)
    var pitch := pitch_for(side)
    tile_mesh.size = Vector2(width, width)
    for shade in range(2):
        var groups := MultiMesh.new()
        groups.transform_format = MultiMesh.TRANSFORM_3D
        groups.mesh = tile_mesh
        groups.instance_count = int(side * side / 2)
        var index: int = 0
        for z in range(side):
            for x in range(side):
                if (x + z) % 2 != shade:
                    continue
                var offset := Vector3(
                    (float(x) - (side - 1) * 0.5) * pitch,
                    0.4225, (float(z) - (side - 1) * 0.5) * pitch)
                groups.set_instance_transform(index,
                    Transform3D(Basis.IDENTITY, BOARD_CENTER + offset))
                index += 1
        var node := MultiMeshInstance3D.new()
        node.name = "PowerTileShade%d" % shade
        node.multimesh = groups
        node.material_override = _metal(
            Color("#243948") if shade == 0 else Color("#304656"))
        parent.add_child(node)


static func build(parent: Node3D) -> Node3D:
    var bake_path := StaticBake.cache_path("gridboard", [
        "res://scripts/sera_base_power_board.gd", "res://scripts/sera_base_authored_layout.gd"])
    var baked := StaticBake.load_scene(bake_path, "PowerPuzzleZone")
    if baked != null:
        parent.add_child(baked)
        return baked
    var stage := Node3D.new()
    stage.name = "PowerPuzzleZone"
    stage.set_meta("sera_outline_role", "grid")
    parent.add_child(stage)

    var cable := Node3D.new()
    cable.name = "WindingPowerCable"
    # Cables/plugs use BASE clutter 3/0/1 + convex1, not the GRID
    # equipment's 4/0/3 + convex2 inherited from the board root.
    cable.set_meta("sera_outline_role", "clutter")
    stage.add_child(cable)
    _tube(cable, "PowerCableOuter", 0.145, Color("#161d28"))
    _tube(cable, "PowerCableSignalStripe", 0.034,
        Color("#5fabc4"), 0.137, true)
    _box(cable, "CableGeneratorPlug", cable_point(0.0),
        Vector3(0.42, 0.28, 0.40), Color("#45697b"))
    _box(cable, "CableBoardPlug", cable_point(1.0),
        Vector3(0.45, 0.34, 0.48), Color("#5a899e"))

    var frame := Node3D.new()
    frame.name = "PowerGrid10x10"
    stage.add_child(frame)
    # One continuous plinth under the 100 actual slot surfaces.
    _box(frame, "GridFoundation", BOARD_CENTER + Vector3(0, 0.12, 0),
        Vector3(11.75, 0.30, 11.75), Color("#1a252f"))
    _box(frame, "GridUnderframe", BOARD_CENTER + Vector3(0, 0.29, 0),
        Vector3(11.16, 0.10, 11.16), Color("#506879"))
    _cells(frame)
    for side in [-1.0, 1.0]:
        _box(frame, "GridEdgeEastWest", BOARD_CENTER +
            Vector3(0, 0.48, side * 5.40),
            Vector3(11.0, 0.19, 0.20), Color("#526e7e"))
        _box(frame, "GridEdgeNorthSouth", BOARD_CENTER +
            Vector3(side * 5.40, 0.48, 0),
            Vector3(0.20, 0.19, 11.0), Color("#526e7e"))
        _box(frame, "GridTraceEastWest", BOARD_CENTER +
            Vector3(0, 0.585, side * 5.40),
            Vector3(10.9, 0.019, 0.045), Color("#79b0c3"), true)
        _box(frame, "GridTraceNorthSouth", BOARD_CENTER +
            Vector3(side * 5.40, 0.585, 0),
            Vector3(0.045, 0.019, 10.9), Color("#79b0c3"), true)

    # No giant Label3D hovering over the playing surface. The BASE HUD
    # supplies the board title and instructions outside the slots.
    StaticBake.save_scene(bake_path, stage)
    return stage
