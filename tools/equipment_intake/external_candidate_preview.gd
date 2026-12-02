extends RefCounted
## External, preview-only rigid meshes. All model-specific mounts and hinges
## arrive as declarative data; no imported script, scene or executable code.
const MAX_PARTS: int = 1000
const MAX_FACES: int = 60000
var nodes: Dictionary = {}
var rest: Dictionary = {}
var bones: Dictionary = {}
var meshes: Array = []
var roots: Array = []
var hinges: Array = []
var valid: bool = false
var slot: String = ""
var variant: String = ""
var digest: String = ""
var default_scale: float = 1.0
var root_nodes: Array[Node3D] = []

func _v(raw: Array) -> Vector3:
    return Vector3(float(raw[0]),float(raw[1]),float(raw[2]))

func _vec_ok(raw: Variant) -> bool:
    if not raw is Array or raw.size() != 3:
        return false
    for x in raw:
        if not (x is float or x is int) or not is_finite(float(x)) or absf(float(x)) > 10000:
            return false
    return true

func _validate(data: Dictionary, fit: Dictionary) -> bool:
    var parts: Variant = data.get("parts")
    var materials: Variant = data.get("materials")
    if not parts is Array or parts.is_empty() or parts.size() > MAX_PARTS or not materials is Dictionary or materials.is_empty():
        return false
    var ignored: Variant = fit.get("ignore_nodes",[])
    var rs: Variant = fit.get("roots",[])
    var hs: Variant = fit.get("hinges",[])
    if not ignored is Array or not rs is Array or rs.is_empty() or not hs is Array:
        return false
    var root_ids: Dictionary = {}
    var root_keys: Dictionary = {}
    for r in rs:
        if not r is Dictionary or not r.has("node") or not bones.has(str(r.get("bone",""))):
            return false
        var id: String = str(r["node"])
        var key: String = str(r.get("attachment_key",""))
        var allowed_keys: Array = ["arms_l","arms_r"] if slot == "arms" else [slot]
        if not allowed_keys.has(key):
            return false
        if root_ids.has(id) or root_keys.has(key):
            return false
        var basis: Variant = r.get("basis")
        if not basis is Array or basis.size() != 3 or not _vec_ok(r.get("position",[0,0,0])):
            return false
        for axis in basis:
            if not _vec_ok(axis):
                return false
        var b := Basis(_v(basis[0]),_v(basis[1]),_v(basis[2]))
        if absf(b.determinant()-1.0) > 0.001 or not b.is_equal_approx(b.orthonormalized()):
            return false
        root_ids[id] = true
        root_keys[key] = true
    if slot == "arms" and (not root_keys.has("arms_l") or not root_keys.has("arms_r")):
        return false
    for spec in materials.values():
        if not spec is Dictionary or not _vec_ok(spec.get("rgb")):
            return false
        if str(spec.get("paint_texture_mode","solid")) != "solid":
            return false
    var seen: Dictionary = {}
    var count: int = 0
    for p in parts:
        if not p is Dictionary or not p.has("name"):
            return false
        var id: String = str(p["name"])
        if id.is_empty() or seen.has(id):
            return false
        if ignored.has(id):
            continue
        if not root_ids.has(id) and not seen.has(str(p.get("parent",""))):
            return false
        if not _vec_ok(p.get("location",[0,0,0])) or not _vec_ok(p.get("rotation_deg",[0,0,0])):
            return false
        if p.get("shape") == "mesh":
            if root_ids.has(id) or not materials.has(p.get("material","frame")):
                return false
            var vs: Variant = p.get("vertices")
            var faces: Variant = p.get("faces")
            if not vs is Array or not faces is Array or vs.size() > MAX_FACES * 4 or faces.is_empty():
                return false
            count += faces.size()
            if count > MAX_FACES:
                return false
            for v in vs:
                if not _vec_ok(v):
                    return false
            for f in faces:
                if not f is Array or f.size() not in [3,4]:
                    return false
                for i in f:
                    if not (i is float or i is int) or float(i) != floorf(float(i)) or int(i) < 0 or int(i) >= vs.size():
                        return false
        seen[id] = true
    if count == 0:
        return false
    for id in root_ids:
        if not seen.has(id):
            return false
    for h in hs:
        if not h is Dictionary or not root_ids.has(str(h.get("root",""))) or not bones.has(str(h.get("driver_bone",""))) or not _vec_ok(h.get("driver_vector")):
            return false
        var chain: Variant = h.get("chain")
        if not chain is Array or chain.is_empty() or chain.size() > 8:
            return false
        var total: float = 0.0
        for j in chain:
            if not j is Dictionary or not seen.has(str(j.get("node",""))) or not _vec_ok(j.get("axis")):
                return false
            var ratio: float = float(j.get("ratio",-1.0))
            if not is_finite(ratio) or ratio < 0.0 or ratio > 1.0 or _v(j["axis"]).length() < 0.001:
                return false
            total += ratio
        if absf(total-1.0) > 0.001:
            return false
    return true

func setup(target: Node3D, entry: Dictionary, raw: String) -> bool:
    slot = str(entry.get("slot",""))
    variant = str(entry.get("rig_set",""))
    digest = str(entry.get("sha256",""))
    if raw.sha256_text() != digest or str(entry.get("schema","")) != "SERA_MESH_CANDIDATE_V1":
        return false
    var data: Variant = JSON.parse_string(raw)
    var fit: Variant = entry.get("fit")
    if not data is Dictionary or not fit is Dictionary:
        return false
    for bone in (target.get("bones") as Dictionary).values():
        bones[str(bone.name)] = bone
    if not _validate(data,fit):
        return false
    roots = fit["roots"]
    hinges = fit.get("hinges",[])
    default_scale = clampf(float(fit.get("default_scale",1.0)),0.25,4.0)
    var root_defs: Dictionary = {}
    for r in roots:
        root_defs[r["node"]] = r
    var mats: Dictionary = {}
    for key in data["materials"]:
        var spec: Dictionary = data["materials"][key]
        var rgb: Array = spec["rgb"]
        var mat := StandardMaterial3D.new()
        mat.albedo_color = Color(float(rgb[0]),float(rgb[1]),float(rgb[2]))
        mat.metallic = clampf(float(spec.get("metallic",0.0)),0.0,1.0)
        mat.roughness = clampf(float(spec.get("roughness",0.5)),0.0,1.0)
        mats[key] = mat
    for p in data["parts"]:
        var id: String = p["name"]
        if fit.get("ignore_nodes",[]).has(id):
            continue
        var node: Node3D
        if p.get("shape") == "mesh":
            var surface := SurfaceTool.new()
            surface.begin(Mesh.PRIMITIVE_TRIANGLES)
            surface.set_smooth_group(-1)
            var verts: Array = p["vertices"]
            for face in p["faces"]:
                for i in range(1,face.size()-1):
                    for idx in [face[0],face[i+1],face[i]]:
                        surface.add_vertex(_v(verts[int(idx)]))
            surface.generate_normals()
            var mesh := MeshInstance3D.new()
            mesh.mesh = surface.commit()
            mesh.material_override = mats[p.get("material","frame")]
            mesh.visible = false
            node = mesh
            meshes.append(mesh)
        else:
            node = Node3D.new()
        node.name = id
        if root_defs.has(id):
            var r: Dictionary = root_defs[id]
            node.name = "Candidate_"+slot+"_"+variant+"_"+str(r["attachment_key"])
            (bones[r["bone"]] as Node3D).add_child(node)
            var b: Array = r["basis"]
            node.basis = Basis(_v(b[0]),_v(b[1]),_v(b[2]))
            node.position = _v(r.get("position",[0,0,0]))
            root_nodes.append(node)
        else:
            (nodes[p["parent"]] as Node3D).add_child(node)
            node.position = _v(p.get("location",[0,0,0]))
            node.basis = Basis.from_euler(_v(p.get("rotation_deg",[0,0,0])) * PI / 180.0, EULER_ORDER_ZYX)
        nodes[id] = node
        rest[id] = node.basis
    valid = true
    return true

func dispose() -> void:
    for node in root_nodes:
        if is_instance_valid(node):
            node.free()
    root_nodes.clear()
    nodes.clear()
    meshes.clear()
    valid = false

func set_size(value: float) -> void:
    for r in roots:
        var id: String = r["node"]
        (nodes[id] as Node3D).basis = (rest[id] as Basis).scaled(Vector3.ONE*clampf(value,0.25,4.0)*default_scale)

func sample_pose() -> void:
    for h in hinges:
        var root: Node3D = nodes[h["root"]]
        var driver: Node3D = bones[h["driver_bone"]]
        var direction: Vector3 = driver.global_basis.orthonormalized() * _v(h["driver_vector"])
        var local_dir: Vector3 = root.global_basis.orthonormalized().inverse() * direction
        var flex: float = clampf(rad_to_deg(atan2(-local_dir.y,-local_dir.z)),0.0,clampf(float(h.get("max_deg",144.0)),0.0,180.0))
        for j in h["chain"]:
            var id: String = j["node"]
            (nodes[id] as Node3D).basis = (rest[id] as Basis) * Basis(_v(j["axis"]).normalized(),deg_to_rad(flex*float(j["ratio"])))
