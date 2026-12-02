extends RefCounted
## R02 geometry shared by game and Equipment Intake. Only exact known owner
## frames are accepted; an unexpected source shape leaves the original intact.
const Data = preload("res://assets/sera_common_connector_data.gd")
const REVISION = Data.REVISION
const EPS: float = 0.003
var bindings: Array = []
var last_fit: float = -1.0
var active: bool = false

static func _v(a: Array) -> Vector3:
    return Vector3(float(a[0]),float(a[1]),float(a[2]))

static func _expected(b: Array) -> AABB:
    var lo := Vector3(float(b[0][0]),float(b[1][0]),float(b[2][0]))
    var hi := Vector3(float(b[0][1]),float(b[1][1]),float(b[2][1]))
    return AABB(lo,hi-lo)

static func _matches(piece: MeshInstance3D, owner: Node3D, bounds: Array) -> bool:
    if not is_instance_valid(piece) or piece.mesh == null or not is_instance_valid(owner) or piece.get_parent() != owner:
        return false
    var actual: AABB = piece.transform * piece.mesh.get_aabb()
    var expected := _expected(bounds)
    return actual.position.distance_to(expected.position) <= EPS and actual.end.distance_to(expected.end) <= EPS

static func _material(id: String) -> StandardMaterial3D:
    var row: Dictionary = Data.MATERIALS[id]
    var rgb: Array = row["rgb"]
    var result := StandardMaterial3D.new()
    result.resource_name = "R02_" + id
    result.albedo_color = Color(float(rgb[0]),float(rgb[1]),float(rgb[2]))
    result.roughness = float(row.get("roughness",0.55))
    result.metallic = 0.25
    return result

# The source vertices are expressed in the unchanged parent frame. Compensate
# the uniform equipment fit around the mating plane, not the parent origin.
# Narrow backing joins to the original inner face; it never acts as a plug.
static func _surface(out: ArrayMesh, geo: Dictionary, row: Dictionary,
        owner_to_mesh: Transform3D, fit: float, support: bool) -> void:
    var plane := _v(row["plane"])
    var axis := _v(row["axis"])
    var vertices: Array[Vector3] = []
    for raw in geo["vertices"]:
        var delta: Vector3 = _v(raw) - plane
        if support:
            var distance: float = delta.dot(axis)
            var near: float = float(row["near"])
            var old_near: float = float(row.get("support_source_near",near))
            var far: float = float(row["far"])
            var fraction: float = clampf((distance-old_near)/(far-old_near),0.0,1.0)
            var fitted: float = lerpf(near/fit,far,fraction)
            delta = (delta-axis*distance)*minf(1.0,1.0/fit)+axis*fitted
        else:
            delta /= fit
        vertices.append(owner_to_mesh * (plane+delta))
    var surface := SurfaceTool.new()
    surface.begin(Mesh.PRIMITIVE_TRIANGLES)
    surface.set_smooth_group(-1)
    surface.set_material(_material(str(geo["material"])))
    for face in geo["faces"]:
        for i in [face[0],face[2],face[1],face[0],face[3],face[2]]:
            surface.add_vertex(vertices[int(i)])
    surface.generate_normals()
    surface.commit(out)

static func _entry(piece: MeshInstance3D, row: Dictionary, support_only: bool = false, combined: bool = false) -> Dictionary:
    return {"piece":piece,"row":row,"inverse":piece.transform.affine_inverse(),
        "original":piece.mesh,"support_only":support_only,"combined":combined}

func setup_torso(model: Node3D, fit: float) -> bool:
    var pending: Array = []
    for key in Data.TORSO:
        var row: Dictionary = Data.TORSO[key]
        var piece := model.find_child(str(key),true,false) as MeshInstance3D
        var owner := model.find_child(str(row["owner"]),true,false) as Node3D
        if not _matches(piece,owner,row["original_bounds"]):
            push_warning("R02 torso: original ring frame mismatch "+str(key))
            return false
        pending.append(_entry(piece,row,false,true))
    bindings = pending
    return update_fit(fit)

func setup_arms(nodes: Dictionary, fit: float) -> bool:
    var pending: Array = []
    for key in Data.ARMS:
        var row: Dictionary = Data.ARMS[key]
        var owner := nodes.get(row["owner"]) as Node3D
        var lip := nodes.get(row["lip"]) as MeshInstance3D
        var ring := nodes.get(row["ring"]) as MeshInstance3D
        if not _matches(lip,owner,row["lip_bounds"]) or not _matches(ring,owner,row["ring_bounds"]):
            push_warning("R02 arms: original ring frame mismatch "+str(key))
            return false
        pending.append(_entry(lip,row))
        pending.append(_entry(ring,row,true))
    bindings = pending
    return update_fit(fit)

# Material override arrays may contain live flat shader or paint state.
# Keep them across size changes. A03's original node overrides are retained.
func _restore_originals(fit: float) -> void:
    for binding in bindings:
        var piece: MeshInstance3D = binding["piece"]
        if not is_instance_valid(piece):
            continue
        piece.mesh = binding["original"]
        piece.remove_meta("sera_common_connector_revision")
        piece.remove_meta("sera_common_connector_spec")
    active = false
    last_fit = fit

func update_fit(fit: float) -> bool:
    if bindings.is_empty() or fit <= 0.0:
        return false
    if is_equal_approx(last_fit,fit):
        return active
    for binding in bindings:
        var row: Dictionary = binding["row"]
        var near: float = float(row["near"])
        var far: float = float(row["far"])
        if (far-near)*(far-near/fit) <= 0.000001:
            # Extremely small authoring sizes cannot fit the fixed connector.
            # Restore the original meshes as one group, not a partial swap.
            _restore_originals(fit)
            return false
        var piece: MeshInstance3D = binding["piece"]
        if not is_instance_valid(piece):
            return false
    var pending: Array = []
    for binding in bindings:
        var mesh := ArrayMesh.new()
        var row: Dictionary = binding["row"]
        if not bool(binding["support_only"]):
            _surface(mesh,row["connector"],row,binding["inverse"],fit,false)
        if bool(binding["support_only"]) or bool(binding["combined"]):
            _surface(mesh,row["support"],row,binding["inverse"],fit,true)
        if mesh.get_surface_count() != (2 if bool(binding["combined"]) else 1):
            return false
        pending.append(mesh)
    for i in range(bindings.size()):
        var piece: MeshInstance3D = bindings[i]["piece"]
        var overrides: Array[Material] = []
        if active:
            for s in range(piece.mesh.get_surface_count()):
                overrides.append(piece.get_surface_override_material(s))
        piece.mesh = pending[i]
        for s in range(mini(overrides.size(),piece.mesh.get_surface_count())):
            piece.set_surface_override_material(s,overrides[s])
        piece.set_meta("sera_common_connector_revision",REVISION)
        piece.set_meta("sera_common_connector_spec",str(bindings[i]["row"].get("spec","SHOULDER")))
    active = true
    last_fit = fit
    return true
