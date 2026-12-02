extends RefCounted
## AP V4 native mount adapter. Never writes animation rotations or save data.
const Fit = preload("res://scripts/sera_attachment_fit.gd")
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

func restore() -> void:
    for node in originals:
        if is_instance_valid(node):
            node.position = originals[node]
    originals.clear()
    frames.clear()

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
        # Katana has a separate opposite-arm sheath; direct AP is not enabled.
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

func apply(rig: Node3D, handler: RefCounted, owners: Dictionary, report_frames: bool = false) -> void:
    restore()
    var shifts: Dictionary = {}
    var desired: Dictionary = {}
    var measurements: Dictionary = {}
    var r24: bool = bool(handler.get("r24_motion_active"))
    for key in KEYS:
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
        var plug := Fit.fitted_frame(rig,anchor.global_position,anchor.global_basis)
        var socket := Fit.fitted_frame(rig,anchor.global_position,parent_axis.global_basis)
        var parent_offset: Vector3 = Vector3.ZERO if key == "torso" else _offset(owners,"torso",key)
        var child_offset := _offset(owners,_owner(key),key)
        if r24 and key.begins_with("arms_"):
            # R24 has already applied its registered torso socket correction.
            # Compare against that actual fitted socket; never add it twice.
            socket = handler.call("get_r24_shoulder_frame",key)
        var delta := Fit.translation(Fit.point(socket,parent_offset),Fit.point(plug,child_offset),inherited)
        if r24 and key.begins_with("arms_") and child_offset.is_zero_approx():
            # Preserve the existing approved shoulder pose exactly.
            delta = inherited
        var targets: Array[Node3D] = []
        if not delta.is_zero_approx() or not inherited.is_zero_approx() or report_frames:
            targets = _targets(rig,handler,key,anchor)
        # Two-handed Katana requires a distinct drawn/sheath contract.
        var unsupported: bool = key.begins_with("weapon_") and str(handler.call("current_for",key)) == "K"
        if unsupported:
            delta = inherited
            targets.clear()
        if targets.is_empty() and not delta.is_zero_approx() and not unsupported:
            # No physical binding: do not pretend a correction was applied.
            delta = inherited if key.begins_with("weapon_") else Vector3.ZERO
        shifts[key] = delta
        if report_frames and not unsupported and not targets.is_empty():
            measurements[key] = {"socket":socket,"plug":plug,"parent_offset":parent_offset,"child_offset":child_offset,
                "inherited":inherited,"target":targets[0],"before":rig.to_local(targets[0].global_position)}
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
            "plug":Fit.point(plug,m["child_offset"]),"source_kind":"native_mount_v1"}
