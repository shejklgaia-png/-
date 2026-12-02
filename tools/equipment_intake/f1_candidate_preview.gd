extends RefCounted
## Intake-only candidate. Never persisted by the game catalog.
const SOURCE = "res://tools/modeling_studio/f1_mechanical_r31_bilateral.json"
var rig: Node3D
var nodes: Dictionary = {}
var rest: Dictionary = {}
var bones: Dictionary = {}
var meshes: Array = []
var valid: bool = false
var scale_percent: float = 1.0

func _v(raw: Array) -> Vector3:
    return Vector3(float(raw[0]),float(raw[1]),float(raw[2]))

func setup(target: Node3D, handler: RefCounted) -> void:
    rig = target
    if not FileAccess.file_exists(SOURCE):
        push_warning("A03 bundled source missing: " + SOURCE)
        return
    var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(SOURCE))
    if not data is Dictionary:
        return
    for bone in (rig.get("bones") as Dictionary).values():
        bones[str(bone.name)] = bone
    for side in ["R","L"]:
        if not bones.has("UpperArm_" + side) or not bones.has("Forearm_" + side):
            return
    var available: Dictionary = handler.get("available")
    var set_c: Dictionary = available.get("C",{})
    if not (set_c.get("arms",[]) as Array).is_empty():
        push_error("F1 intake: arms/C already occupied")
        return
    var mats: Dictionary = {}
    for key in data["materials"]:
        var spec: Dictionary = data["materials"][key]
        var rgb: Array = spec["rgb"]
        var mat := StandardMaterial3D.new()
        mat.albedo_color = Color(float(rgb[0]),float(rgb[1]),float(rgb[2]))
        mat.metallic = float(spec.get("metallic",0.0))
        mat.roughness = float(spec.get("roughness",0.5))
        mats[key] = mat
    for raw in data["parts"]:
        var p: Dictionary = raw
        var id: String = p["name"]
        if id == "F1_Pair_Root":
            continue
        var side: String = id.left(1)
        var node: Node3D
        if p.get("shape") == "mesh":
            var surface := SurfaceTool.new()
            surface.begin(Mesh.PRIMITIVE_TRIANGLES)
            surface.set_smooth_group(-1)
            var verts: Array = p["vertices"]
            for face in p["faces"]:
                # Godot uses clockwise front faces; source faces are CCW.
                for idx in [face[0],face[2],face[1],face[0],face[3],face[2]]:
                    surface.add_vertex(_v(verts[int(idx)]))
            surface.generate_normals()
            var mesh := MeshInstance3D.new()
            mesh.mesh = surface.commit()
            mesh.material_override = mats.get(p.get("material","frame"))
            mesh.visible = false
            node = mesh
            meshes.append(mesh)
        else:
            node = Node3D.new()
        node.name = id
        if id.ends_with("__F1_Root"):
            (bones["UpperArm_" + side] as Node3D).add_child(node)
            # Map native arm -Z to the stock bind arm direction (±X).
            # Native +Y maps to game +Z, preserving the mirrored handedness.
            var sign_x: float = 1.0 if side == "R" else -1.0
            node.basis = Basis(Vector3(0,-sign_x,0),Vector3(0,0,1),Vector3(-sign_x,0,0))
        else:
            var parent: Node3D = nodes.get(p["parent"])
            if parent == null:
                return
            parent.add_child(node)
            node.position = _v(p.get("location",[0,0,0]))
            node.basis = Basis.from_euler(_v(p.get("rotation_deg",[0,0,0])) * PI / 180.0, EULER_ORDER_ZYX)
        nodes[id] = node
        rest[id] = node.basis
    if meshes.is_empty():
        return
    set_c["arms"] = meshes
    available["C"] = set_c
    valid = true

func set_size(value: float) -> void:
    scale_percent = clampf(value,0.25,4.0)
    if not valid:
        return
    for side in ["R","L"]:
        var root: Node3D = nodes[side+"__F1_Root"]
        root.basis = (rest[side+"__F1_Root"] as Basis).scaled(Vector3.ONE*scale_percent)

func sample_pose(active: bool) -> void:
    if not valid or not active:
        return
    for side in ["R","L"]:
        var root: Node3D = nodes[side+"__F1_Root"]
        var stock_upper: Node3D = bones["UpperArm_" + side]
        var stock_fore: Node3D = bones["Forearm_" + side]
        var sign_x: float = 1.0 if side == "R" else -1.0
        var direction: Vector3 = stock_fore.global_basis.orthonormalized() * Vector3(sign_x,0,0)
        var local_dir: Vector3 = root.global_basis.orthonormalized().inverse() * direction
        # Extract the flexion in the authored hinge plane; other forearm
        # axes and hand/weapon retargeting are not certified by this preview.
        var flex: float = clampf(rad_to_deg(atan2(-local_dir.y,-local_dir.z)),0.0,144.0)
        var proximal: Node3D = nodes[side+"__Elbow_central_link_R"]
        var distal: Node3D = nodes[side+"__Forearm_R"]
        proximal.basis = (rest[side+"__Elbow_central_link_R"] as Basis) * Basis(Vector3.RIGHT,deg_to_rad(-flex*80.0/144.0))
        distal.basis = (rest[side+"__Forearm_R"] as Basis) * Basis(Vector3.RIGHT,deg_to_rad(-flex*64.0/144.0))

