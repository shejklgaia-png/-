extends RefCounted
## V3: part-relative connector coordinates. Confirmed mode fits meshes using
## committed offsets, while the selected draft point moves independently.
## Generic preview shifts remain mesh-only; T03 registered shoulder fit is applied by the shared game controller.
const AttachmentFit = preload("res://scripts/sera_attachment_fit.gd")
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
var paired_draft_offsets: Dictionary = {}
var local_contract: bool = false
var actual_contract: bool = false
var fit_shifts: Dictionary = {}
const PART_KEYS = {"torso":KEYS,"head":["head"],"arms":["arms_l","arms_r"],"legs":["legs"],"booster":["booster"],"weapon_r":["weapon_r"],"weapon_l":["weapon_l"]}
var markers: Dictionary = {}
var reference_marker: Label3D
var marker_report: Dictionary = {}
var original_positions: Dictionary = {}
# The frame is parented to a real equipped mesh (not the camera or a label).
# Capture once after equipment fitting; subsequently it follows the same pose.
var connector_frames: Dictionary = {}
var connector_kinds: Dictionary = {}
var point_visuals: Dictionary = {}
var socket_visual: Node3D
var draft_axes: Node3D
var active: bool = false
var show_markers: bool = true
var focus: String = "torso"
var input_limit: float = 500.0

func setup(target: Node3D, equipment: RefCounted) -> void:
    rig = target
    handler = equipment

func configure(raw: Variant, enabled: bool) -> void:
    restore()
    active = enabled and raw is Dictionary and int(raw.get("version",0)) in [1,2,3,4]
    local_contract = active and int(raw.get("version",0)) in [3,4]
    actual_contract = active and int(raw.get("version",0)) == 4
    owner_offsets.clear()
    fit_shifts.clear()
    point_mode = true
    confirmed_mode = false
    confirmed_revision = -1
    draft_offset = Vector3.ZERO
    paired_draft_offsets.clear()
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
            var drafts: Variant = raw.get("draft_offsets_mm",{})
            if confirmed_mode and drafts is Dictionary and owner_slot in ["torso","arms"]:
                for key in ["arms_l","arms_r"]:
                    var value: Variant = drafts.get(key)
                    if value is Dictionary:
                        paired_draft_offsets[key] = Vector3(_axis(value.get("x",0)),_axis(value.get("y",0)),-_axis(value.get("z",0))) / 1000.0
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

func _selected_meshes(slot: String, side: String = "") -> Array:
    var available: Dictionary = handler.get("available")
    var set_id: String = str(handler.call("current_for",slot))
    var result: Array = []
    for raw in (available.get(set_id,{}) as Dictionary).get(slot,[]):
        var piece := raw as MeshInstance3D
        if is_instance_valid(piece) and piece.mesh != null and (side.is_empty() or _side(piece) == side):
            result.append(piece)
    return result

func _witness(slot: String, side: String, origin: Vector3) -> MeshInstance3D:
    var best: MeshInstance3D
    var distance: float = INF
    for raw in _selected_meshes(slot,side):
        var mesh := raw as MeshInstance3D
        var center: Vector3 = rig.to_local(mesh.to_global(mesh.mesh.get_aabb().get_center()))
        var d: float = center.distance_squared_to(origin)
        if d < distance:
            distance = d
            best = mesh
    return best

func _mount(key: String) -> Node3D:
    if key == "head":
        var head := rig.get_node_or_null("Waist/Torso/Chest/Neck/Head") as Node3D
        if is_instance_valid(head):
            return head
    return _anchor(key)

func _source_mount(key: String) -> Node3D:
    if key.begins_with("arms_") and str(handler.call("current_for","arms")) == "C":
        var f1_root := rig.find_child(key.right(1).to_upper() + "__F1_Root",true,false) as Node3D
        if is_instance_valid(f1_root):
            return f1_root
    if key == "head":
        var set_id: String = str(handler.call("current_for","head"))
        if set_id == "E":
            var pieces: Array = _selected_meshes("head")
            if not pieces.is_empty():
                var pivot := (pieces[0] as MeshInstance3D).get_parent() as Node3D
                if is_instance_valid(pivot) and str(pivot.name) == "GraveHeadE":
                    return pivot
        if set_id == "C":
            var proxy := rig.get("head_c_proxy") as Node3D
            if is_instance_valid(proxy):
                return proxy
    return _mount(key)

func _frame_id(side: String,key: String) -> String:
    return side + "/" + key

func _make_frame(id: String, witness: Node3D, transform_in_rig: Transform3D, kind: String) -> void:
    if not is_instance_valid(witness):
        return
    var frame := Node3D.new()
    frame.name = "AP_" + id.replace("/","_")
    witness.add_child(frame)
    # A fitted-mm frame has unit axes in rig space. The witness inherits
    # camera, animation and fitted geometry; its inverse handles scale.
    frame.global_transform = rig.global_transform * Transform3D(transform_in_rig.basis.orthonormalized(),transform_in_rig.origin)
    var point := Node3D.new()
    point.name = "Confirmed"
    frame.add_child(point)
    connector_frames[id] = frame
    connector_kinds[id] = kind

func capture_frames(edited_slot: String, fit: Transform3D) -> void:
    for raw in connector_frames.values():
        if is_instance_valid(raw):
            raw.free()
    connector_frames.clear()
    connector_kinds.clear()
    if not active or not actual_contract:
        return
    for key in KEYS:
        if _reserved(key):
            continue
        var mount: Node3D = _mount(key)
        var plug: Node3D = _source_mount(key)
        if not is_instance_valid(mount) or not is_instance_valid(plug):
            continue
        var inverse: Transform3D = rig.global_transform.affine_inverse()
        var child_t: Transform3D = inverse * plug.global_transform
        var parent_t: Transform3D = inverse * mount.global_transform
        var child_slot: String = _part_owner(key)
        var child_side: String = key.right(1) if key.begins_with("arms_") else ""
        if edited_slot == child_slot:
            child_t = fit * child_t
        var child_mesh: MeshInstance3D = _witness(child_slot,child_side,child_t.origin)
        var child_kind: String = "model_socket" if plug != mount else "native_mount"
        _make_frame(_frame_id("child",key),child_mesh,child_t,child_kind)
        if key == "torso":
            _make_frame(_frame_id("parent",key),mount,parent_t,"rig_root")
        else:
            var parent_slot: String = "arms" if key.begins_with("weapon_") else "torso"
            var parent_side: String = key.right(1) if parent_slot == "arms" else ""
            if edited_slot == parent_slot:
                parent_t = fit * parent_t
            var parent_mesh: MeshInstance3D = _witness(parent_slot,parent_side,parent_t.origin)
            _make_frame(_frame_id("parent",key),parent_mesh,parent_t,"native_mount")

# Refresh the shared shoulder socket frames after each pose / confirmed edit.
# Their witness still follows generic preview-only torso mesh shifts, if any.
func _sync_shared_shoulder_frames() -> void:
    if not bool(handler.get("r24_motion_active")):
        return
    for key in ["arms_l", "arms_r"]:
        var frame: Node3D = _frame("parent", key)
        if not is_instance_valid(frame):
            continue
        var fitted: Transform3D = handler.call("get_r24_shoulder_frame", key)
        frame.global_transform = rig.global_transform * fitted
        connector_kinds[_frame_id("parent", key)] = "model_socket"

func _frame(side: String,key: String) -> Node3D:
    return connector_frames.get(_frame_id(side,key)) as Node3D

func _frame_owner(side: String,key: String) -> String:
    if side == "child":
        return _part_owner(key)
    return "" if key == "torso" else "torso"

func _frame_offset(side: String,key: String) -> Vector3:
    var owner: String = _frame_owner(side,key)
    var values: Dictionary = owner_offsets.get(owner,{})
    return values.get(key,Vector3.ZERO)

func _frame_point(side: String,key: String) -> Node3D:
    var frame: Node3D = _frame(side,key)
    return frame.get_node_or_null("Confirmed") as Node3D if is_instance_valid(frame) else null

func _set_frame_points() -> void:
    for key in KEYS:
        for side in ["parent","child"]:
            var frame: Node3D = _frame(side,key)
            var point: Node3D = _frame_point(side,key)
            if is_instance_valid(frame) and is_instance_valid(point):
                point.position = _frame_offset(side,key)

func _position_of(point: Node3D) -> Vector3:
    return rig.to_local(point.global_position)

func _solve_actual_fit() -> void:
    fit_shifts.clear()
    _sync_shared_shoulder_frames()
    _set_frame_points()
    # Solve from root to children using independently transformed sockets.
    for key in ["torso","legs","head","arms_l","arms_r","booster","weapon_l","weapon_r"]:
        var parent_point: Node3D = _frame_point("parent",key)
        var child_point: Node3D = _frame_point("child",key)
        if not is_instance_valid(parent_point) or not is_instance_valid(child_point):
            continue
        var inherited: Vector3 = Vector3.ZERO
        if key.begins_with("weapon_"):
            inherited = fit_shifts.get("arms_" + key.right(1),Vector3.ZERO)
        elif key != "torso":
            inherited = fit_shifts.get("torso",Vector3.ZERO)
        fit_shifts[key] = AttachmentFit.translation(_position_of(parent_point), _position_of(child_point), inherited)

func _report_native_frames() -> void:
    marker_report.clear()
    var native: Dictionary = handler.call("attachment_frames")
    for key in native:
        var entry: Dictionary = native[key]
        var side: String = "parent" if owner_slot == "torso" and key != "torso" else "child"
        var frame: Transform3D = entry[side]
        var committed: Vector3 = entry["socket"] if side == "parent" else entry["plug"]
        var edited: Vector3 = committed
        if paired_draft_offsets.has(key):
            edited = AttachmentFit.point(frame,paired_draft_offsets[key])
        elif key == focus and PART_KEYS[owner_slot].has(key):
            edited = AttachmentFit.point(frame,draft_offset)
        var socket: Vector3 = entry["socket"]
        var plug: Vector3 = entry["plug"]
        marker_report[key] = {"base":committed,"position":edited,"socket":socket,"plug":plug,
            "error_mm":socket.distance_to(plug)*1000.0,"basis":Basis.IDENTITY,
            "edit_frame_world":{"origin":frame.origin,"basis":frame.basis},"source_kind":entry["source_kind"]}

func _report_actual_points() -> void:
    marker_report.clear()
    for key in KEYS:
        var parent_point: Node3D = _frame_point("parent",key)
        var child_point: Node3D = _frame_point("child",key)
        if not is_instance_valid(parent_point) or not is_instance_valid(child_point):
            continue
        var owner_side: String = "parent" if owner_slot == "torso" and key != "torso" else "child"
        var frame: Node3D = _frame(owner_side,key)
        var point: Node3D = _frame_point(owner_side,key)
        var committed: Vector3 = _position_of(point)
        var edited: Vector3 = committed
        if confirmed_mode and paired_draft_offsets.has(key):
            edited = rig.to_local(frame.to_global(paired_draft_offsets[key]))
        elif confirmed_mode and key == focus and PART_KEYS[owner_slot].has(key):
            edited = rig.to_local(frame.to_global(draft_offset))
        var socket: Vector3 = _position_of(parent_point)
        var plug: Vector3 = _position_of(child_point)
        var basis: Basis = (rig.global_basis.inverse() * frame.global_basis).orthonormalized()
        var world_origin: Vector3 = rig.to_local(frame.global_position)
        marker_report[key] = {"base":committed,"position":edited,"socket":socket,"plug":plug,
            "error_mm":socket.distance_to(plug)*1000.0,"basis":Basis.IDENTITY,
            "edit_frame_world":{"origin":world_origin,"basis":basis},
            "source_kind":str(connector_kinds.get(_frame_id(owner_side,key),"unknown"))}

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
    for raw in point_visuals.values():
        if is_instance_valid(raw):
            raw.hide()
    if is_instance_valid(socket_visual):
        socket_visual.hide()
    if is_instance_valid(draft_axes):
        draft_axes.hide()

func _visual_material(color: Color) -> StandardMaterial3D:
    var mat := StandardMaterial3D.new()
    mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    mat.albedo_color = color
    return mat

# Transparent pass + explicit priority ensures an edited point stays visible
# even through opaque armor. Never move its real 3D position toward the camera.
func _set_foreground(mat: StandardMaterial3D, enabled: bool, priority: int = 110) -> void:
    mat.no_depth_test = enabled
    mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA if enabled else BaseMaterial3D.TRANSPARENCY_DISABLED
    mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED if enabled else BaseMaterial3D.DEPTH_DRAW_OPAQUE_ONLY
    mat.render_priority = priority if enabled else 0

func _visual_sphere(node_name: String, color: Color, radius: float) -> MeshInstance3D:
    var node := MeshInstance3D.new()
    node.name = node_name
    var mesh := SphereMesh.new()
    mesh.radius = radius
    mesh.height = radius * 2.0
    mesh.radial_segments = 12
    mesh.rings = 6
    node.mesh = mesh
    node.material_override = _visual_material(color)
    node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    node.set_meta("sera_no_view_edges",true)
    rig.add_child(node)
    return node

func _axis_visual() -> Node3D:
    var axes := Node3D.new()
    axes.name = "AP_ExactAxes"
    rig.add_child(axes)
    for i in range(3):
        var node := MeshInstance3D.new()
        var box := BoxMesh.new()
        var dimensions := Vector3.ONE * 0.004
        dimensions[i] = 0.065
        box.size = dimensions
        node.mesh = box
        var colors: Array[Color] = [Color("#ff6666"),Color("#60eb8e"),Color("#649bff")]
        var material := _visual_material(colors[i])
        _set_foreground(material,true,111)
        node.material_override = material
        var p := Vector3.ZERO
        p[i] = -0.0325 if i == 2 else 0.0325
        node.position = p
        node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        node.set_meta("sera_no_view_edges",true)
        axes.add_child(node)
    return axes

func _update_actual_visuals() -> void:
    _hide_markers()
    if not show_markers:
        return
    for key in KEYS:
        if not marker_report.has(key):
            continue
        var entry: Dictionary = marker_report[key]
        if not point_visuals.has(key):
            point_visuals[key] = _visual_sphere("AP_Exact_" + key,Color.WHITE,0.012)
        var sphere: MeshInstance3D = point_visuals[key]
        sphere.position = entry["position"]
        var editing: bool = key == focus or paired_draft_offsets.has(key)
        sphere.scale = Vector3.ONE * (1.3 if editing else 0.75)
        var mat := sphere.material_override as StandardMaterial3D
        mat.albedo_color = Color("#54efff") if editing else Color("#a9b8c6")
        _set_foreground(mat,editing,112)
        sphere.show()
        if editing:
            var label := _marker(key)
            label.no_depth_test = true
            label.render_priority = 113
            label.outline_render_priority = 114
            label.position = (entry["position"] as Vector3) + Vector3(0,0.05,0)
            label.text = str(LABELS[key])
            label.modulate = Color("#54efff")
            label.font_size = 22
            label.show()
        if key != focus:
            continue
        if not is_instance_valid(draft_axes):
            draft_axes = _axis_visual()
        draft_axes.transform = Transform3D(entry["basis"],entry["position"])
        draft_axes.show()
        if not is_instance_valid(socket_visual):
            socket_visual = _visual_sphere("AP_MatingSocket",Color("#ffcc66"),0.014)
        socket_visual.position = entry["socket"]
        socket_visual.visible = (entry["socket"] as Vector3).distance_to(entry["position"]) > 0.0005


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
    var actual: bool = actual_contract and confirmed_mode
    if actual and handler.has_method("set_preview_attachment_owners"):
        handler.call("set_preview_attachment_owners",owner_offsets)
        _report_native_frames()
        _update_markers()
        return
    if actual:
        _solve_actual_fit()
    elif local_contract:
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
        if actual:
            break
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
    if actual:
        _report_actual_points()
    _update_markers()

func _update_markers() -> void:
    if actual_contract and confirmed_mode:
        _update_actual_visuals()
        return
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
        if entry.has("error_mm"):
            result[key]["socket_mm"] = _to_input_mm(entry["socket"])
            result[key]["plug_mm"] = _to_input_mm(entry["plug"])
            result[key]["error_mm"] = snappedf(float(entry["error_mm"]),0.01)
            result[key]["source_kind"] = entry["source_kind"]
            if entry.has("edit_frame_world"):
                var ef: Dictionary = entry["edit_frame_world"]
                var b: Basis = ef["basis"]
                var o: Vector3 = ef["origin"]
                # Input convention has +Z forward (-Godot Z), both ends.
                result[key]["edit_frame_world"] = {"origin_mm":{"x":o.x*1000.0,"y":o.y*1000.0,"z":-o.z*1000.0},
                    "columns":[{"x":b.x.x,"y":b.x.y,"z":-b.x.z},{"x":b.y.x,"y":b.y.y,"z":-b.y.z},{"x":-b.z.x,"y":-b.z.y,"z":b.z.z}]}
    return result

func _to_input_mm(v: Vector3) -> Dictionary:
    return {"x":roundi(v.x*1000.0),"y":roundi(v.y*1000.0),"z":roundi(-v.z*1000.0)}
