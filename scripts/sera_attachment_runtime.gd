extends RefCounted
## AP V4 native mount adapter. Never writes animation rotations or save data.
const Fit = preload("res://scripts/sera_attachment_fit.gd")
const HandRules = preload("res://scripts/sera_hand_equipment_rules.gd")
const KEYS = ["torso","legs","head","arms_l","arms_r","booster","weapon_l","weapon_r"]
const PATHS = {
    "torso":"Waist/Torso", "legs":"Waist", "head":"Waist/Torso/Chest/Neck",
    "arms_l":"Waist/Torso/Chest/Shoulder_L/UpperArm_L",
    "arms_r":"Waist/Torso/Chest/Shoulder_R/UpperArm_R",
    "weapon_l":"Waist/Torso/Chest/Shoulder_L/UpperArm_L/Forearm_L/Hand_L",
    "weapon_r":"Waist/Torso/Chest/Shoulder_R/UpperArm_R/Forearm_R/Hand_R"
}
var originals: Dictionary = {}
var frames: Dictionary = {}
# Nonpersistent size witness bindings, captured in the neutral pose before
# authoring mesh scaling. Runtime game rigs leave this dictionary empty.
var geometry_bindings: Dictionary = {}
# Resolved uniform lower-body translation in rig space for visual grounding.
var leg_shift: Vector3 = Vector3.ZERO

func restore() -> void:
    for node in originals:
        if is_instance_valid(node):
            node.position = originals[node]
    originals.clear()
    frames.clear()
    leg_shift = Vector3.ZERO

# Keep model-specific fitting in the same restore pass as other attachments.
func translate_local(node: Node3D, delta: Vector3) -> void:
    if delta.is_zero_approx():
        return
    if not originals.has(node):
        originals[node] = node.position
    node.position += delta


func source_position(node: Node3D) -> Vector3:
    return originals.get(node,node.position)

func _node(rig: Node3D, path: String) -> Node3D:
    var exact := rig.get_node_or_null(path) as Node3D
    if exact != null:
        return exact
    var found: Node3D
    for raw in (rig.get("bones") as Dictionary).values():
        var bone := raw as Node3D
        if is_instance_valid(bone) and str(bone.name) == path.get_file():
            if found != null:
                return null
            found = bone
    return found

func _anchor(rig: Node3D, handler: RefCounted, key: String) -> Node3D:
    if key == "booster":
        var variant: String = str(handler.call("current_for",key))
        if variant == "C":
            return handler.get("bst_anchor") as Node3D
        return rig.get_node_or_null("Waist/Torso/Chest/BOOSTER_" + variant) as Node3D
    return _node(rig,PATHS[key])

func _owner(key: String) -> String:
    return "arms" if key.begins_with("arms_") else key

func _offset(owners: Dictionary, owner: String, key: String) -> Vector3:
    var values: Dictionary = owners.get(owner,{})
    return values.get(key,Vector3.ZERO)

# Select one neutral-geometry witness per connector side. The original local
# mesh transform is retained, so the affine size deformation can be carried
# through its animated parent without treating animation as a new size edit.
func _bind_geometry(handler: RefCounted, selection: Dictionary, id: String, slot: String, anchor: Node3D, scope: Node3D = null) -> void:
    if not is_instance_valid(anchor):
        return
    var variant: String = str(selection.get(slot,"A"))
    if variant == "C" and slot in ["torso","arms","booster"]:
        return # Dedicated actual model socket/plug controllers own these fits.
    var available: Dictionary = handler.get("available")
    var best: MeshInstance3D
    var distance: float = INF
    for raw in (available.get(variant,{}) as Dictionary).get(slot,[]):
        var mesh := raw as MeshInstance3D
        if not is_instance_valid(mesh) or mesh.mesh == null:
            continue
        if is_instance_valid(scope) and not scope.is_ancestor_of(mesh):
            continue
        var d: float = mesh.to_global(mesh.mesh.get_aabb().get_center()).distance_squared_to(anchor.global_position)
        if d < distance:
            best = mesh
            distance = d
    if is_instance_valid(best):
        geometry_bindings[id] = {"mesh":best,"before":best.transform}

func capture_geometry(rig: Node3D, handler: RefCounted, selection: Dictionary) -> void:
    geometry_bindings.clear()
    for key in KEYS:
        var anchor := _anchor(rig,handler,key)
        if not is_instance_valid(anchor):
            continue
        if key == "weapon_r" and HandRules.is_katana(str(selection.get(key,"A"))):
            var drawn := rig.get("katana_drawn_bone") as Node3D
            var sheath := _node(rig,"Waist/Torso/Chest/Shoulder_L/UpperArm_L/Forearm_L/Katana_l")
            var left_fore := _node(rig,"Waist/Torso/Chest/Shoulder_L/UpperArm_L/Forearm_L")
            for side in ["l","r"]:
                var root: Node3D = drawn if side == "r" else sheath
                var carrier: Node3D = anchor if side == "r" else left_fore
                _bind_geometry(handler,selection,"child/katana_"+side,key,root,root)
                _bind_geometry(handler,selection,"parent/katana_"+side,"arms",root,carrier)
            continue
        var side_scope: Node3D = anchor.get_parent_node_3d() if key.begins_with("arms_") else null
        _bind_geometry(handler,selection,"child/"+key,_owner(key),anchor,side_scope)
        if key != "torso":
            var parent_slot: String = "arms" if key.begins_with("weapon_") else "torso"
            var parent_scope: Node3D = anchor.get_parent_node_3d() if key.begins_with("weapon_") else null
            _bind_geometry(handler,selection,"parent/"+key,parent_slot,anchor,parent_scope)

func _geometry_frame(rig: Node3D, id: String, frame: Transform3D) -> Transform3D:
    if not geometry_bindings.has(id):
        return frame
    var binding: Dictionary = geometry_bindings[id]
    var mesh := binding["mesh"] as MeshInstance3D
    if not is_instance_valid(mesh):
        return frame
    var before: Transform3D = binding["before"]
    if mesh.transform.is_equal_approx(before):
        return frame
    var parent := mesh.get_parent_node_3d()
    if not is_instance_valid(parent) or is_zero_approx(before.basis.determinant()):
        return frame
    var parent_in_rig: Transform3D = rig.global_transform.affine_inverse() * parent.global_transform
    var deformation: Transform3D = parent_in_rig * mesh.transform * before.affine_inverse() * parent_in_rig.affine_inverse()
    var moved: Transform3D = deformation * frame
    # AP V4 is fitted millimetres, not a scaled authoring-unit vector.
    return Transform3D(moved.basis.orthonormalized(),moved.origin)

func _targets(rig: Node3D, handler: RefCounted, key: String, anchor: Node3D) -> Array[Node3D]:
    var result: Array[Node3D] = []
    if key == "torso":
        result.append(anchor)
        if bool(handler.get("r24_motion_active")):
            var controller: RefCounted = handler.get("r24_motion")
            var model := controller.get("model") as Node3D
            if is_instance_valid(model):
                result.append(model)
    elif key == "legs":
        # Waist itself owns the torso: do not translate it. Move leg roots
        # and waist-only leg armour independently, preserving thigh link lengths.
        for side in ["L","R"]:
            for prefix in ["Thigh_","Bird_Thigh_"]:
                var thigh := _node(rig,"Waist/" + prefix + side)
                if is_instance_valid(thigh):
                    result.append(thigh)
        for raw in handler.call("visible_meshes_for","legs"):
            var piece := raw as Node3D
            var covered := false
            for root in result:
                if root == piece or root.is_ancestor_of(piece):
                    covered = true
                    break
            if not covered:
                result.append(piece)
    elif key.begins_with("arms_"):
        var shoulder := anchor.get_parent_node_3d()
        if is_instance_valid(shoulder):
            result.append(shoulder)
    elif key.begins_with("weapon_"):
        # The actual weapon subtree (not the entire hand) includes authored FX.
        # The special two-root Katana adapter is resolved separately.
        for raw in handler.call("visible_meshes_for",key):
            var root := raw as Node3D
            while is_instance_valid(root) and root.get_parent() != anchor and anchor.is_ancestor_of(root):
                root = root.get_parent_node_3d()
            if is_instance_valid(root) and root.get_parent() == anchor and not result.has(root):
                result.append(root)
        if key == "weapon_r":
            for prop in ["sword_bone","sword_effect_bone"]:
                var root := rig.get(prop) as Node3D
                if is_instance_valid(root) and anchor.is_ancestor_of(root):
                    var covered := false
                    for other in result:
                        if other == root or other.is_ancestor_of(root):
                            covered = true
                    if not covered:
                        result.append(root)
    else:
        result.append(anchor)
    return result

# The single weapon_r registration is applied in each authored attachment
# frame, not copied as a world-space translation between opposite arms.
# Preserve the original grip and sheath positions at zero offset.
func _resolve_katana(rig: Node3D, handler: RefCounted, owners: Dictionary,
        shifts: Dictionary, desired: Dictionary, measurements: Dictionary, report_frames: bool) -> void:
    var drawn := rig.get("katana_drawn_bone") as Node3D
    var sheath := _node(rig,"Waist/Torso/Chest/Shoulder_L/UpperArm_L/Forearm_L/Katana_l")
    var right_hand := _node(rig,PATHS["weapon_r"])
    var left_forearm := _node(rig,"Waist/Torso/Chest/Shoulder_L/UpperArm_L/Forearm_L")
    # Do not partially apply an unrecognized weapon hierarchy.
    if not is_instance_valid(drawn) or not is_instance_valid(sheath) \
            or not is_instance_valid(right_hand) or not is_instance_valid(left_forearm):
        return
    if drawn.get_parent() != right_hand or sheath.get_parent() != left_forearm:
        return
    var parent_offset := _offset(owners,"torso","weapon_r")
    var child_offset := _offset(owners,"weapon_r","weapon_r")
    var show_drawn: bool = bool(handler.call("is_katana_drawn"))
    for side in ["l","r"]:
        var root: Node3D = drawn if side == "r" else sheath
        var mount: Node3D = right_hand if side == "r" else left_forearm
        var inherited: Vector3 = shifts.get("arms_" + side,Vector3.ZERO)
        var socket_basis: Basis = mount.global_basis
        var arm_adapter: RefCounted = handler.get("preview_arm_adapter")
        if side == "l" and str(handler.call("current_for","arms")) == "C" and arm_adapter != null:
            socket_basis = arm_adapter.call("forearm_mount_basis","L")
        var socket := _geometry_frame(rig,"parent/katana_"+side,Fit.fitted_frame(rig,root.global_position,socket_basis))
        var plug := _geometry_frame(rig,"child/katana_"+side,Fit.fitted_frame(rig,root.global_position,root.global_basis))
        var delta := Fit.translation(Fit.point(socket,parent_offset),Fit.point(plug,child_offset),inherited)
        # Both roots are always corrected, even when the blade mesh is hidden.
        # The stowed blade stays under the sheath and follows its correction.
        if not delta.is_zero_approx() or not inherited.is_zero_approx():
            desired[root] = root.global_position + rig.global_basis * delta
        if report_frames and ((side == "r") == show_drawn):
            measurements["weapon_r"] = {"socket":socket,"plug":plug,
                "parent_offset":parent_offset,"child_offset":child_offset,"inherited":inherited,
                "target":root,"before":rig.to_local(root.global_position),
                "source_kind":"katana_drawn_v1" if show_drawn else "katana_sheathed_v1"}

func apply(rig: Node3D, handler: RefCounted, owners: Dictionary, report_frames: bool = false) -> void:
    restore()
    var shifts: Dictionary = {}
    var desired: Dictionary = {}
    var measurements: Dictionary = {}
    var r24: bool = bool(handler.get("r24_motion_active"))
    for key in KEYS:
        if key == "weapon_r" and HandRules.is_katana(str(handler.call("current_for",key))):
            _resolve_katana(rig,handler,owners,shifts,desired,measurements,report_frames)
            continue
        var anchor := _anchor(rig,handler,key)
        if not is_instance_valid(anchor):
            continue
        if key.begins_with("weapon_") and not (handler.call("two_handed_blocker",key) as Dictionary).is_empty():
            continue
        var inherited: Vector3 = Vector3.ZERO
        if key.begins_with("weapon_"):
            inherited = shifts.get("arms_" + key.right(1),Vector3.ZERO)
        elif key != "torso":
            inherited = shifts.get("torso",Vector3.ZERO)
        var parent_axis := _node(rig,"Waist/Torso/Chest")
        if key in ["torso","legs"]:
            parent_axis = _node(rig,"Waist" if key == "torso" else "Waist/Torso")
        elif key.begins_with("weapon_"):
            parent_axis = anchor
        if not is_instance_valid(parent_axis):
            continue
        var actual_arm_plug: Node3D = null
        if key.begins_with("arms_") and handler.has_method("preview_arm_plug"):
            actual_arm_plug = handler.call("preview_arm_plug",key) as Node3D
        var plug := Fit.fitted_frame(rig,anchor.global_position,anchor.global_basis)
        if is_instance_valid(actual_arm_plug):
            plug = Fit.fitted_frame(rig,actual_arm_plug.global_position,actual_arm_plug.global_basis)
        var socket_basis: Basis = parent_axis.global_basis
        if key.begins_with("arms_") and not r24:
            # The native shoulder carrier is the socket's moving parent.
            # Preserve the neutral chest axes used by V4 offsets while
            # following the shoulder's own articulation in every pose.
            var shoulder := anchor.get_parent_node_3d()
            if is_instance_valid(shoulder):
                var bones: Dictionary = rig.get("bones")
                var bind: Dictionary = rig.get("bind_rotations")
                for uid in bones:
                    if bones[uid] == shoulder and bind.has(uid):
                        socket_basis = shoulder.global_basis * Basis(bind[uid]).inverse()
                        break
        var socket := Fit.fitted_frame(rig,anchor.global_position,socket_basis)
        var parent_offset: Vector3 = Vector3.ZERO if key == "torso" else _offset(owners,"torso",key)
        var child_offset := _offset(owners,_owner(key),key)
        if r24 and key.begins_with("arms_"):
            # R24 has already applied its registered torso socket correction.
            # Compare against that actual fitted socket; never add it twice.
            socket = handler.call("get_r24_shoulder_frame",key)
        socket = _geometry_frame(rig,"parent/"+key,socket)
        var native_plug: Transform3D = plug
        plug = _geometry_frame(rig,"child/"+key,plug)
        var delta := Fit.translation(Fit.point(socket,parent_offset),Fit.point(plug,child_offset),inherited)
        if r24 and key.begins_with("arms_") and child_offset.is_zero_approx() and not is_instance_valid(actual_arm_plug) and plug.is_equal_approx(native_plug):
            # Preserve the existing approved shoulder pose exactly.
            delta = inherited
        var targets: Array[Node3D] = []
        if not delta.is_zero_approx() or not inherited.is_zero_approx() or report_frames:
            targets = _targets(rig,handler,key,anchor)
        if targets.is_empty() and not delta.is_zero_approx():
            # No physical binding: do not pretend a correction was applied.
            delta = inherited if key.begins_with("weapon_") else Vector3.ZERO
        shifts[key] = delta
        if key == "legs" and not targets.is_empty():
            leg_shift = delta
        if report_frames and not targets.is_empty():
            measurements[key] = {"socket":socket,"plug":plug,"parent_offset":parent_offset,"child_offset":child_offset,
                "inherited":inherited,"target":targets[0],"before":rig.to_local(targets[0].global_position),
                "source_kind":"model_socket" if is_instance_valid(actual_arm_plug) else "native_mount_v1"}
        for target in targets:
            if not is_instance_valid(target):
                continue
            # Store global goals BEFORE any parent moves. A child receives
            # only the residual after its parent inherits the correction.
            if not delta.is_zero_approx() or not inherited.is_zero_approx():
                desired[target] = target.global_position + rig.global_basis * delta
    var nodes: Array = desired.keys()
    nodes.sort_custom(func(a,b): return a.get_path().get_name_count() < b.get_path().get_name_count())
    for node in nodes:
        if is_instance_valid(node) and not node.global_position.is_equal_approx(desired[node]):
            originals[node] = node.position
            node.global_position = desired[node]
    for key in measurements:
        var m: Dictionary = measurements[key]
        var socket: Transform3D = m["socket"]
        var plug: Transform3D = m["plug"]
        socket.origin += m["inherited"] as Vector3
        var target: Node3D = m["target"]
        plug.origin += rig.to_local(target.global_position) - (m["before"] as Vector3)
        frames[key] = {"parent":socket,"child":plug,"socket":Fit.point(socket,m["parent_offset"]),
            "plug":Fit.point(plug,m["child_offset"]),"source_kind":m.get("source_kind","native_mount_v1")}
