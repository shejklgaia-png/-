extends RefCounted
## V3: part-relative connector coordinates. Confirmed mode fits meshes using
## committed offsets, while the selected draft point moves independently.
## Never write animation bones, source meshes or save profiles.
const KEYS = ["torso", "arms_l", "arms_r", "legs", "booster", "head", "weapon_r", "weapon_l"]
const LABELS = {"torso":"T", "arms_l":"L ARM", "arms_r":"R ARM",
    "legs":"HIP", "booster":"BST", "head":"HEAD", "weapon_r":"R WPN", "weapon_l":"L WPN"}
const BONE_PATHS = {
    "torso":"Waist/Torso", "legs":"Waist", "head":"Waist/Torso/Chest/Neck",
    "arms_l":"Waist/Torso/Chest/Shoulder_L/UpperArm_L",
    "arms_r":"Waist/Torso/Chest/Shoulder_R/UpperArm_R",
    "weapon_l":"Waist/Torso/Chest/Shoulder_L/UpperArm_L/Forearm_L/Hand_L",
    "weapon_r":"Waist/Torso/Chest/Shoulder_R/UpperArm_R/Forearm_R/Hand_R"
}
var rig: Node3D
var handler: RefCounted
var offsets: Dictionary = {}
var owner_offsets: Dictionary = {}
var owner_slot: String = "head"
var point_mode: bool = true
var confirmed_mode: bool = false
var confirmed_revision: int = -1
var draft_offset: Vector3 = Vector3.ZERO
var local_contract: bool = false
var fit_shifts: Dictionary = {}
const PART_KEYS = {"torso":KEYS,"head":["head"],"arms":["arms_l","arms_r"],"legs":["legs"],"booster":["booster"],"weapon_r":["weapon_r"],"weapon_l":["weapon_l"]}
var markers: Dictionary = {}
var reference_marker: Label3D
var marker_report: Dictionary = {}
var original_positions: Dictionary = {}
var active: bool = false
var show_markers: bool = true
var focus: String = "torso"
var input_limit: float = 500.0

func setup(target: Node3D, equipment: RefCounted) -> void:
    rig = target
    handler = equipment

func configure(raw: Variant, enabled: bool) -> void:
    restore()
    active = enabled and raw is Dictionary and int(raw.get("version",0)) in [1,2,3]
    local_contract = active and int(raw.get("version",0)) == 3
    owner_offsets.clear()
    fit_shifts.clear()
    point_mode = true
    confirmed_mode = false
    confirmed_revision = -1
    draft_offset = Vector3.ZERO
    input_limit = 1000.0 if active and int(raw.get("version",0)) == 2 else 500.0
    offsets.clear()
    if active:
        var values: Variant = raw.get("offsets_mm",{})
        if values is Dictionary:
            for key in KEYS:
                var value: Variant = values.get(key,{})
                if value is Dictionary:
                    offsets[key] = Vector3(_axis(value.get("x",0)),_axis(value.get("y",0)),-_axis(value.get("z",0))) / 1000.0
        if local_contract:
            owner_slot = str(raw.get("owner_slot","head"))
            if not PART_KEYS.has(owner_slot):
                owner_slot = "head"
            var mode: String = str(raw.get("preview_mode","point"))
            confirmed_mode = mode == "confirmed"
            if confirmed_mode:
                confirmed_revision = int(raw.get("confirmed_revision",-1))
            point_mode = mode == "point"
            var draft: Variant = raw.get("draft_offset_mm",{})
            if confirmed_mode and draft is Dictionary:
                draft_offset = Vector3(_axis(draft.get("x",0)),_axis(draft.get("y",0)),-_axis(draft.get("z",0))) / 1000.0
            var owners: Variant = raw.get("owner_offsets_mm",{})
            if owners is Dictionary:
                for owner in PART_KEYS:
                    var entries: Variant = owners.get(owner,{})
                    var parsed: Dictionary = {}
                    if entries is Dictionary:
                        for key in PART_KEYS[owner]:
                            var value: Variant = entries.get(key,{})
                            if value is Dictionary:
                                parsed[key] = Vector3(_axis(value.get("x",0)),_axis(value.get("y",0)),-_axis(value.get("z",0))) / 1000.0
                    owner_offsets[owner] = parsed
        focus = str(raw.get("focus","torso"))
        show_markers = bool(raw.get("show_markers",true))
    marker_report.clear()
    _hide_markers()

func _axis(value: Variant) -> float:
    if not (value is float or value is int) or not is_finite(float(value)):
        return 0.0
    return clampf(float(value),-input_limit,input_limit)

func _offset(key: String) -> Vector3:
    return offsets.get(key,Vector3.ZERO)

func _total(key: String, side: String = "") -> Vector3:
    if local_contract:
        return Vector3.ZERO if point_mode else fit_shifts.get(key,Vector3.ZERO)
    if key == "legs":
        return _offset("legs")
    var delta: Vector3 = _offset("torso")
    if key == "torso":
        return delta
    if key == "weapon_r" or key == "weapon_l":
        delta += _offset("arms_" + (side if not side.is_empty() else key.right(1)))
    return delta + _offset(key)

func _part_owner(key: String) -> String:
    return "arms" if key.begins_with("arms_") else key

func _owner_basis(owner: String, key: String) -> Basis:
    var node: Node3D = _anchor(key)
    if owner == "torso":
        # Torso owns its root plug and sockets; routed weapon sockets follow
        # the hand frame of the corresponding arm, not a stationary torso.
        if key == "torso" or key == "legs":
            node = rig.get_node_or_null("Waist/Torso") as Node3D
        elif not key.begins_with("weapon_"):
            node = rig.get_node_or_null("Waist/Torso/Chest") as Node3D
    elif owner == "head":
        var head: Node3D = rig.get_node_or_null("Waist/Torso/Chest/Neck/Head") as Node3D
        if str(handler.call("current_for","head")) == "C":
            var proxy := rig.get("head_c_proxy") as Node3D
            if is_instance_valid(proxy):
                head = proxy
        if is_instance_valid(head):
            node = head
    if not is_instance_valid(node):
        return Basis.IDENTITY
    # Cancel orbit/camera scaling; mm refer to the fitted owner, not screen pixels.
    return (rig.global_basis.inverse() * node.global_basis).orthonormalized()

func _owner_delta(owner: String, key: String) -> Vector3:
    var values: Dictionary = owner_offsets.get(owner,{})
    var local: Vector3 = values.get(key,Vector3.ZERO)
    return _owner_basis(owner,key) * local

func _calculate_fit() -> void:
    fit_shifts.clear()
    # The root mount remains fixed. A positive plug shift moves its mesh in
    # the opposite direction; a positive socket shift moves its child with it.
    var torso_shift: Vector3 = -_owner_delta("torso","torso")
    fit_shifts["torso"] = torso_shift
    for key in ["legs","head","arms_l","arms_r","booster"]:
        fit_shifts[key] = torso_shift + _owner_delta("torso",key) - _owner_delta(_part_owner(key),key)
    for key in ["weapon_l","weapon_r"]:
        var arm: String = "arms_" + key.right(1)
        fit_shifts[key] = (fit_shifts[arm] as Vector3) + _owner_delta("torso",key) - _owner_delta(key,key)

func _marker_owner(key: String) -> String:
    if key == "torso" or owner_slot == "torso":
        return "torso"
    return _part_owner(key)

func _marker_owner_shift(owner: String, key: String) -> Vector3:
    if point_mode:
        return Vector3.ZERO
    if owner == "torso":
        if key.begins_with("weapon_"):
            return fit_shifts.get("arms_" + key.right(1),Vector3.ZERO)
        return fit_shifts.get("torso",Vector3.ZERO)
    return fit_shifts.get(key,Vector3.ZERO)

func _side(piece: Node) -> String:
    var node: Node = piece
    while node != null and node != rig:
        var label: String = str(node.name).to_lower()
        if label.begins_with("shoulder_l") or label.begins_with("upperarm_l") or label.begins_with("forearm_l") or label.begins_with("hand_l"):
            return "l"
        if label.begins_with("shoulder_r") or label.begins_with("upperarm_r") or label.begins_with("forearm_r") or label.begins_with("hand_r"):
            return "r"
        node = node.get_parent()
    return ""

func restore() -> void:
    # Positions are local to the immediate parent; restoring is order-independent.
    for piece in original_positions:
        if is_instance_valid(piece):
            piece.position = original_positions[piece]
    original_positions.clear()

func _anchor(key: String) -> Node3D:
    if key == "booster":
        var set_id: String = str(handler.call("current_for","booster"))
        if set_id == "C":
            return handler.get("bst_anchor") as Node3D
        return rig.get_node_or_null("Waist/Torso/Chest/BOOSTER_" + set_id) as Node3D
    var path: String = str(BONE_PATHS.get(key,""))
    if path.is_empty():
        return null
    var exact := rig.get_node_or_null(NodePath(path)) as Node3D
    if exact != null:
        return exact
    # Runtime rigs can introduce intermediate groups; use the actual unique bone.
    var wanted: String = path.get_file()
    var bones: Dictionary = rig.get("bones")
    var found: Node3D
    for raw in bones.values():
        var bone := raw as Node3D
        if is_instance_valid(bone) and str(bone.name) == wanted:
            if found != null:
                return null
            found = bone
    return found

func _reserved(key: String) -> bool:
    return (key == "weapon_l" or key == "weapon_r") and not (handler.call("two_handed_blocker",key) as Dictionary).is_empty()

func _hide_markers() -> void:
    for label in markers.values():
        if is_instance_valid(label):
            label.hide()
    if is_instance_valid(reference_marker):
        reference_marker.hide()

func _marker(key: String) -> Label3D:
    if not markers.has(key):
        var label := Label3D.new()
        label.name = "AttachmentHint_" + key
        label.text = "+ " + str(LABELS[key])
        label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
        label.no_depth_test = true
        label.font_size = 24
        label.outline_size = 6
        label.pixel_size = 0.0025
        label.outline_modulate = Color("#071521")
        label.render_priority = 100
        label.set_meta("sera_no_view_edges",true)
        rig.add_child(label)
        markers[key] = label
    return markers[key] as Label3D

func apply() -> void:
    restore()
    if not active:
        _hide_markers()
        return
    if local_contract:
        _calculate_fit()
    var available: Dictionary = handler.get("available")
    var desired: Dictionary = {}
    for slot in ["torso","arms","legs","booster","head","weapon_r","weapon_l"]:
        if _reserved(slot):
            continue
        var set_id: String = str(handler.call("current_for",slot))
        for raw in (available.get(set_id,{}) as Dictionary).get(slot,[]):
            var piece := raw as MeshInstance3D
            if not is_instance_valid(piece) or desired.has(piece):
                continue
            var side: String = _side(piece)
            var key: String = slot
            if slot == "arms":
                if side.is_empty():
                    continue
                key = "arms_" + side
            var delta: Vector3 = _total(key,side)
            if delta.is_zero_approx():
                continue
            original_positions[piece] = piece.position
            desired[piece] = piece.global_position + rig.global_basis * delta
    # Compute reference positions before moving any mesh. The marker and report
    # must use the exact same baseline and delta, even if an anchor is a child.
    marker_report.clear()
    for key in KEYS:
        var anchor := _anchor(key)
        if anchor == null or _reserved(key):
            continue
        var base: Vector3 = rig.to_local(anchor.global_position)
        if local_contract:
            var owner: String = _marker_owner(key)
            base += _marker_owner_shift(owner,key)
            var committed_point: Vector3 = base + _owner_delta(owner,key)
            if confirmed_mode:
                # Keep the confirmed assembly fixed while the selected point is
                # being edited. Only its draft marker moves on the fitted owner.
                var edited_point: Vector3 = committed_point
                if key == focus and PART_KEYS[owner_slot].has(key):
                    edited_point = base + _owner_basis(owner,key) * draft_offset
                marker_report[key] = {"base":committed_point,"position":edited_point}
            else:
                marker_report[key] = {"base":base,"position":committed_point}
        else:
            marker_report[key] = {"base":base,"position":base + _total(key)}
    # Apply parent meshes before descendant meshes, using the precomputed world positions.
    var pieces: Array = desired.keys()
    pieces.sort_custom(func(a,b): return a.get_path().get_name_count() < b.get_path().get_name_count())
    for piece in pieces:
        piece.global_position = desired[piece]
    _update_markers()

func _update_markers() -> void:
    if is_instance_valid(reference_marker):
        reference_marker.hide()
    for key in KEYS:
        if not marker_report.has(key) or not show_markers:
            if markers.has(key):
                markers[key].hide()
            continue
        var entry: Dictionary = marker_report[key]
        var label := _marker(key)
        label.position = entry["position"]
        label.modulate = Color("#54efff") if key == focus else Color("#a9b8c6")
        label.font_size = 36 if key == focus else 20
        label.text = "+ " + str(LABELS[key])
        label.show()
        if key == focus and not (entry["base"] as Vector3).is_equal_approx(entry["position"]):
            if not is_instance_valid(reference_marker):
                reference_marker = Label3D.new()
                reference_marker.name = "AttachmentReference"
                reference_marker.text = "○"
                reference_marker.billboard = BaseMaterial3D.BILLBOARD_ENABLED
                reference_marker.no_depth_test = true
                reference_marker.font_size = 26
                reference_marker.outline_size = 6
                reference_marker.pixel_size = 0.0025
                reference_marker.modulate = Color("#ffcc66")
                reference_marker.set_meta("sera_no_view_edges",true)
                rig.add_child(reference_marker)
            reference_marker.text = "○ 確定" if confirmed_mode else "○ 0"
            reference_marker.position = entry["base"]
            reference_marker.show()

func report() -> Dictionary:
    if not active:
        return {}
    var result: Dictionary = {}
    for key in marker_report:
        var entry: Dictionary = marker_report[key]
        result[key] = {"reference_mm":_to_input_mm(entry["base"]),"position_mm":_to_input_mm(entry["position"])}
    return result

func _to_input_mm(v: Vector3) -> Dictionary:
    return {"x":roundi(v.x*1000.0),"y":roundi(v.y*1000.0),"z":roundi(-v.z*1000.0)}
