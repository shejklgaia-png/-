extends Node3D
## Ground, rain, tracks and wreckage of the starter base. Everything here is
## either one draw per shape (MultiMesh) or one shader-computed surface.
const Kit = preload("res://scrap_yard/world/yard_kit.gd")
const Ground = preload("res://scrap_yard/world/yard_ground.gdshader")
const Rain = preload("res://scrap_yard/world/rain_for_scrap.gdshader")
const YARD_GROUND_Y := -0.038
# Front is LABO-local +Z. Keep the +Z entrance and both sides of its lane free.
const WORKSHOP_STOCK_SIDE := Vector3(2.24, 0.0, 1.22)
const WORKSHOP_STOCK_YAW := 0.20
# Reach and strength of the light in front of each door: garage first.
const POOLS: Array = [[4.2, 1.0], [2.3, 0.66], [2.0, 0.50]]
# Way out to the wasteland: two lamp posts at the near edge of the overview.
const GATE := Vector3(-5.7, 0.0, 12.0)
const GATE_YAW := -0.60
# Overview-frame placement: portrait uv, size, turn, silhouette.
const HEAPS: Array = [
    # far belt
    [-0.05, 0.235, 5.0, 0.4, "wreck_hull"], [0.21, 0.205, 4.6, -0.5, "wreck_crane"], [0.45, 0.225, 4.4, 0.9, "wreck_press"],
    [0.69, 0.195, 5.2, -0.2, "wreck_hull"], [0.95, 0.230, 4.8, 0.5, "wreck_crane"],
    # near belt
    [0.04, 0.325, 3.3, 1.0, "wreck_press"], [0.15, 0.290, 3.5, -0.3, "wreck_wheel"], [0.33, 0.275, 3.2, 0.3, "wreck_press"],
    [0.80, 0.285, 3.6, 0.2, "wreck_wheel"], [0.97, 0.335, 3.4, -0.6, "wreck_press"], [0.62, 0.262, 3.0, 1.7, "wreck_wheel"],
    # foreground corners
    [0.035, 0.770, 1.5, 0.4, "wreck_press"], [0.965, 0.745, 1.7, -0.5, "wreck_wheel"]]
var _rain: ShaderMaterial
var _weather_clock := 2.5
var _ground: ShaderMaterial
var _stock: MeshInstance3D
var _points: Array[Dictionary] = []


func _ground_at(camera: Camera3D, uv: Vector2) -> Vector3:
    var viewport_size: Vector2 = camera.get_viewport().get_visible_rect().size
    var screen := viewport_size * .5 + (uv - Vector2(.5, .5)) * Vector2(viewport_size.x, viewport_size.x * 960. / 540.)
    var from := camera.project_ray_origin(screen)
    var ray := camera.project_ray_normal(screen)
    return from + ray * (-from.y / ray.y)


func setup(camera: Camera3D) -> void:
    var ground := MeshInstance3D.new()
    ground.name = "RainSlickTerrain3D"
    var plane := PlaneMesh.new()
    plane.size = Vector2(140, 140)
    ground.mesh = plane
    _ground = ShaderMaterial.new()
    _ground.shader = Ground
    var flat := camera.global_basis.z
    _ground.set_shader_parameter("toward_camera", Vector2(flat.x, flat.z).normalized())
    ground.material_override = _ground
    ground.position.y = YARD_GROUND_Y
    # The building lamps cast no shadows; keep them off the ground behind walls.
    ground.layers = 2
    add_child(ground)
    _scatter(camera)
    var gate := MeshInstance3D.new()
    gate.name = "WastelandGate"
    gate.mesh = Kit.make("exit_gate")
    gate.material_override = Kit.material({"glow_a": Vector4(0.0, 2.3, 0.4, 2.2), "glow_strength": 0.8, "exposure": 0.80})
    gate.position = GATE + Vector3(0, YARD_GROUND_Y, 0)
    gate.rotation.y = GATE_YAW
    add_child(gate)
    _stock = MeshInstance3D.new()
    _stock.name = "WorkshopStock"
    _stock.mesh = Kit.make("offcut_stock")
    _stock.material_override = Kit.material({"exposure": 0.78})
    add_child(_stock)
    _start_rain()


func _scatter(camera: Camera3D) -> void:
    var by_shape: Dictionary = {}
    # Three depth steps: the farther the wreck, the closer to the rain haze.
    var origin := camera.global_position
    var axis := -camera.global_basis.z
    for i in HEAPS.size():
        var row: Array = HEAPS[i]
        var at := _ground_at(camera, Vector2(row[0], row[1]))
        var xf := Transform3D(Basis(Vector3.UP, float(row[3])).scaled_local(Vector3.ONE * float(row[2])), at + Vector3(0, YARD_GROUND_Y, 0))
        var kind: String = row[4]
        if not by_shape.has(kind):
            by_shape[kind] = []
        by_shape[kind].append(xf)
        _points.append({"p": at, "kind": i, "scale": row[2]})
    var near := axis.dot(_ground_at(camera, Vector2(0.5, 0.36)) - origin)
    var far := axis.dot(_ground_at(camera, Vector2(0.5, 0.06)) - origin)
    var haze := Kit.material({"haze_range": Vector2(near, far), "exposure": 0.62})
    for kind: String in by_shape:
        var mm := MultiMesh.new()
        mm.transform_format = MultiMesh.TRANSFORM_3D
        mm.mesh = Kit.make(kind)
        mm.instance_count = by_shape[kind].size()
        for i in mm.instance_count:
            mm.set_instance_transform(i, by_shape[kind][i])
        var draw := MultiMeshInstance3D.new()
        draw.name = "Wreckage_" + kind
        draw.multimesh = mm
        draw.material_override = haze
        add_child(draw)
    var skyline := MeshInstance3D.new()
    skyline.name = "WreckSkyline"
    skyline.mesh = Kit.make("wreck_skyline")
    skyline.material_override = haze
    skyline.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    var back := _ground_at(camera, Vector2(0.5, 0.115))
    skyline.global_transform = Transform3D(Basis(Vector3.UP, atan2(-axis.x, -axis.z)), back + Vector3(0, YARD_GROUND_Y, 0))
    add_child(skyline)


# Follows every move of a building: tyre tracks from each door to one crossing
# and on to the way out, and the lamp light lying on the wet ground.
func follow_layout(doors: Array[Transform3D]) -> void:
    var crossing := Vector3.ZERO
    for door in doors:
        crossing += door.origin + door.basis.z * 1.8
    crossing = (crossing / float(doors.size())).lerp(GATE, 0.12)
    var trails := PackedVector4Array()
    var pools := PackedVector4Array()
    var tints := PackedVector4Array()
    for i in doors.size():
        var door := doors[i]
        var out := Vector3(door.basis.z.x, 0, door.basis.z.z).normalized()
        var start := door.origin + out * 0.9
        trails.append(Vector4(start.x, start.z, crossing.x, crossing.z))
        var lit: Vector3 = door.origin + out * (float(POOLS[i][0]) * 0.50)
        pools.append(Vector4(lit.x, lit.z, POOLS[i][0], POOLS[i][1]))
        tints.append(Vector4(1.0, 0.72, 0.42, 1.0))
    trails.append(Vector4(crossing.x, crossing.z, GATE.x, GATE.z))
    pools.append(Vector4(GATE.x, GATE.z, 1.0, 0.30))
    tints.append(Vector4(1.0, 0.72, 0.42, 1.0))
    _ground.set_shader_parameter("trails", trails)
    _ground.set_shader_parameter("pools", pools)
    _ground.set_shader_parameter("pool_tint", tints)


func _start_rain() -> void:
    var batch := MultiMeshInstance3D.new()
    batch.name = "ReusedWeatherRain"
    var mm := MultiMesh.new()
    mm.transform_format = MultiMesh.TRANSFORM_3D
    mm.mesh = QuadMesh.new()
    mm.instance_count = 704
    for i in mm.instance_count:
        mm.set_instance_transform(i, Transform3D.IDENTITY)
    mm.custom_aabb = AABB(Vector3(-45, -1, -45), Vector3(90, 20, 90))
    batch.multimesh = mm
    _rain = ShaderMaterial.new()
    _rain.shader = Rain
    _rain.set_shader_parameter("weather_time", _weather_clock)
    _rain.set_shader_parameter("rain", .93)
    _rain.set_shader_parameter("refuge", 1.)
    _rain.set_shader_parameter("dry_box", Vector4(-2.85, -1.68, 2.85, 1.59))
    _rain.set_shader_parameter("roof_y", 3.06)
    batch.material_override = _rain
    batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    add_child(batch)


func _process(delta: float) -> void:
    if _rain != null:
        _weather_clock += delta
        _rain.set_shader_parameter("weather_time", _weather_clock)


func shape_metrics() -> Dictionary:
    var groups: Dictionary = {}
    for n in get_children():
        if n is MultiMeshInstance3D:
            var mm := n.multimesh as MultiMesh
            groups[n.name] = {"triangles": mm.mesh.get_faces().size() / 3 * mm.instance_count, "instances": mm.instance_count}
    return {"terrain_triangles": 2, "debris_zones": _points.size(), "batches": groups}


func follow_shelter(t: Transform3D) -> void:
    if _rain:
        _rain.set_shader_parameter("shelter_inverse", t.affine_inverse())


# The plywood-sized offcuts lie beside the workbench, never on its doorstep.
func place_workshop_stock(labo: Node3D, _use_reviewed_layout: bool) -> void:
    var target := labo.to_global(WORKSHOP_STOCK_SIDE)
    target.y = YARD_GROUND_Y
    _stock.global_transform = Transform3D(Basis(Vector3.UP, labo.global_rotation.y + WORKSHOP_STOCK_YAW), target)
