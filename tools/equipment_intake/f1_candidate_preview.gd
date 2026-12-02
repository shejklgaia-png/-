extends RefCounted
## Shared A03 runtime and equipment-intake articulation adapter.
const SOURCE = "res://tools/modeling_studio/f1_mechanical_r31_bilateral.json"
var rig: Node3D
var equipment: RefCounted
var plugs: Dictionary = {}
var nodes: Dictionary = {}
var rest: Dictionary = {}
var bones: Dictionary = {}
var meshes: Array = []
var valid: bool = false
var scale_percent: float = 1.20
# Source is Z-up and front -Y; game is Y-up and front -Z.
# The proper basis changes handed side labels, so use the opposite source
# half on each game bone, not a negative scale or a second mesh reflection.
const MOUNT_BASIS = Basis(Vector3.LEFT, Vector3.BACK, Vector3.UP)

func _source_side(game_side: String) -> String:
    return "L" if game_side == "R" else "R"

func _arm_basis(game_side: String) -> Basis:
    var sign_x: float = 1.0 if game_side == "R" else -1.0
    return Basis(Vector3(0,-sign_x,0),Vector3.BACK,Vector3(-sign_x,0,0))

func _v(raw: Array) -> Vector3:
    return Vector3(float(raw[0]),float(raw[1]),float(raw[2]))

func setup(target: Node3D, handler: RefCounted) -> void:
    rig = target
    equipment = handler
    if not FileAccess.file_exists(SOURCE):
        push_warning("A03 bundled source missing: " + SOURCE)
        return
    if FileAccess.get_sha256(SOURCE) != "312830c8ab7c49bc60aa11dccf7317b7996e087d172d57dbac486643fc069309":
        push_error("A03 source fingerprint mismatch")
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
        var source_side: String = id.left(1)
        var side: String = _source_side(source_side)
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
            mesh.set_meta("sera_equipment_set", "C")
            mesh.set_meta("sera_paint_region_id", id)
            mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
            node = mesh
            meshes.append(mesh)
        else:
            node = Node3D.new()
        node.name = id
        if id.ends_with("__F1_Root"):
            var upper: Node3D = bones["UpperArm_" + side]
            # Keep the actual socket at the game shoulder pivot, with its
            # inward axis facing the torso rather than rolling with the arm.
            node.name = side + "__F1_Root"
            upper.add_child(node)
            node.basis = upper.basis.orthonormalized().inverse() * MOUNT_BASIS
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
    # Mating plane of the source shoulder socket lip: x=-137 mm for
    # source R and +137 mm for its reflected half. Keep the model intact.
    for side in ["R","L"]:
        var prefix: String = _source_side(side) + "__"
        var root: Node3D = nodes[prefix+"F1_Root"]
        var plug := Node3D.new()
        plug.name = "A03_MatingFace_" + side
        root.add_child(plug)
        plug.position = Vector3(0.137 if side == "R" else -0.137,0,0)
        plugs[side] = plug
    valid = true
    handler.set("preview_arm_adapter",self)

func plug_for(key: String) -> Node3D:
    return plugs.get(key.right(1).to_upper()) as Node3D

func set_size(value: float) -> void:
    scale_percent = clampf(value,0.25,4.0)
    if valid:
        sample_pose(true)

func sample_pose(active: bool) -> void:
    if not valid or not active:
        return
    for side in ["R","L"]:
        var prefix: String = _source_side(side) + "__"
        var root: Node3D = nodes[prefix+"F1_Root"]
        var shoulder: Node3D = nodes[prefix+"Shoulder_R"]
        var stock_upper: Node3D = bones["UpperArm_" + side]
        var stock_fore: Node3D = bones["Forearm_" + side]
        var upper_basis: Basis = (rig.global_basis.inverse() * stock_upper.global_basis).orthonormalized()
        var parent: Node3D = stock_upper.get_parent_node_3d()
        var mount_rotation: Basis = (rig.global_basis.inverse() * parent.global_basis).orthonormalized()
        if bool(equipment.get("r24_motion_active")):
            mount_rotation = equipment.call("get_r24_shoulder_rotation","arms_"+side.to_lower())
        var mount_basis: Basis = mount_rotation * MOUNT_BASIS
        # Rigid mounting ring follows the actual torso socket. The plug at
        # the lip end, not the internal shoulder pivot, mates with the socket.
        # Solve the full parent-relative transform, including any animated
        # parent scale. The authored mating plane stays at the native pivot.
        var upper_in_rig: Transform3D = rig.global_transform.affine_inverse() * stock_upper.global_transform
        var root_in_rig := Transform3D(mount_basis.scaled(Vector3.ONE * scale_percent), upper_in_rig.origin)
        var plug: Node3D = plugs[side]
        root_in_rig.origin -= root_in_rig.basis * plug.position
        root.transform = upper_in_rig.affine_inverse() * root_in_rig
        # Resolve the animated upper arm into the authored mechanical chain:
        # pitch about the fixed shaft X, swing about Y, then axial roll Z.
        var target: Basis = mount_basis.inverse() * upper_basis * _arm_basis(side)
        var angles: Vector3 = target.orthonormalized().get_euler(EULER_ORDER_XYZ)
        var swing: Node3D = nodes[prefix+"ShoulderSwing_R"]
        var upper: Node3D = nodes[prefix+"UpperArm_R"]
        shoulder.basis = Basis(Vector3.RIGHT,angles.x)
        swing.basis = Basis(Vector3.UP,angles.y)
        upper.basis = Basis(Vector3.BACK,angles.z)
        var sign_x: float = 1.0 if side == "R" else -1.0
        var direction: Vector3 = stock_fore.global_basis.orthonormalized() * Vector3(sign_x,0,0)
        var local_dir: Vector3 = upper.global_basis.orthonormalized().inverse() * direction
        # The authored elbow folds toward source -Y (game forward); retain
        # the accepted 80/64 split and the central-link armor.
        var flex: float = clampf(rad_to_deg(atan2(-local_dir.y,-local_dir.z)),0.0,144.0)
        var proximal: Node3D = nodes[prefix+"Elbow_central_link_R"]
        var distal: Node3D = nodes[prefix+"Forearm_R"]
        proximal.basis = (rest[prefix+"Elbow_central_link_R"] as Basis) * Basis(Vector3.RIGHT,deg_to_rad(-flex*80.0/144.0))
        distal.basis = (rest[prefix+"Forearm_R"] as Basis) * Basis(Vector3.RIGHT,deg_to_rad(-flex*64.0/144.0))
