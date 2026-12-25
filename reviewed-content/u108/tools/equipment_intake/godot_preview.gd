extends Node3D
## SERA equipment authoring viewer. Runs unchanged in Android GL Compatibility
## and Godot WebGL2. The same SeraRig, SeraEquipment, materials, ViewEdges and
## stage lighting as the game are used: NO Blockbench-to-WebGL reconstruction.
const PrototypeCatalog = preload("res://scripts/sera_prototype_catalog.gd")
const F1Candidate = preload("res://tools/equipment_intake/f1_candidate_preview.gd")
var f1: F1Candidate
var f1_size: float = 1.20
const R24Candidate = preload("res://tools/equipment_intake/r24_candidate_preview.gd")
const AttachmentPreview = preload("res://tools/equipment_intake/attachment_preview.gd")
var attachments := AttachmentPreview.new()
var r24: R24Candidate
var bst_offset_mm: Vector3 = Vector3(0, 156, 68)
var bst_size_percent: float = 172.0

func _apply_bst_candidate() -> void:
    if str(selected.get("booster", "A")) == "C":
        handler.call("set_bst_fit", bst_size_percent, bst_offset_mm)

var r24_size: float = 105.0
var r24_neck: float = 120.0
var r24_shoulder_mm: Vector3 = Vector3.ZERO
var r24_waist_mm: Vector3 = Vector3.ZERO
var r24_motion_clip: String = ""
var r24_motion_phase: float = 0.0
var r24_motion_playing: bool = false
var r24_motion_loop: bool = true
var r24_motion_speed: float = 1.0
var r24_motion_visible: bool = true
var r24_motion_hold: float = 0.0
var r24_motion_report_clock: float = 0.0
var r24_motion_generation: int = 0
var move_direction_deg: float = 0.0
var move_sweep: bool = false
var move_speed: float = 4.0625
var motion_frame_valid: bool = false
var motion_frame_bounds: AABB
const R24_MOTION_CLIPS: Array[String] = ["Wait_motion", "run_front_original", "Boost_front", "melee1", "Melee2", "Melee3", "Melee_katana", "Melee_katana2", "Guard", "Damageknock", "Step_R", "Jump"]
const RigScript = preload("res://scripts/sera_rig.gd")
const PartStats = preload("res://scripts/sera_part_stats.gd")
const IconBackdrop = preload("res://scripts/sera_icon_background.gd")
const PreviewLighting = preload("res://scripts/sera_part_preview_lighting.gd")
const NexusArmClearance = preload("res://scripts/sera_nexus_arm_clearance.gd")
const HandRules = preload("res://scripts/sera_hand_equipment_rules.gd")
const SLOT_ORDER = [
    "head", "torso", "arms", "legs", "booster", "weapon_r", "weapon_l"
]
const PORTRAIT_SIZE: float = 2.0
# The canonical NEXUS exhibition pose names, as used by command_nexus.gd.
const NEXUS_POSE_NAMES: Array[String] = ["NEXUS_pose", "NEXUSpose"]
const MIN_ZOOM: float = 0.25
const MAX_ZOOM: float = 4.0

var camera: Camera3D
var orbit: Node3D
var center: Node3D
var rig: Node3D
var handler: RefCounted
var ready_for_commands: bool = false
var view_mode: String = "body"
var icon_idle_clip: String = ""
var active_full_body_pose: String = ""
var editing_slot: String = "head"
var selected: Dictionary = {}
var rig_base_transforms: Dictionary = {}
var edit_fit_transform: Transform3D = Transform3D.IDENTITY
var camera_yaw: float = 160.0
var camera_pitch: float = -18.0
var camera_roll: float = 0.0
var camera_zoom: float = 1.0
var camera_pan: Vector2 = Vector2.ZERO
var current_target_scale: float = 1.0
var keep_aspect: bool = false
var assembly_sizes: Dictionary = {}
var body_frame_signature: Array = []
var _listeners: Array = []
var _touches: Dictionary = {}
var _gesture_anchor: Dictionary = {}
var _mouse_drag: bool = false
var background_mode: String = "grid"
var nexus_brighter_backdrop: bool = false
var background_quad: MeshInstance3D
var _js_callback: JavaScriptObject
var _last_request_seq: int = -1

func _ready() -> void:
    # Reuse the gameplay rig lighting while applying the brighter preview-only backdrop.
    PreviewLighting.install(self, nexus_brighter_backdrop)

    camera = Camera3D.new()
    camera.name = "SeraIntakeOrthoCamera"
    camera.projection = Camera3D.PROJECTION_ORTHOGONAL
    camera.size = PORTRAIT_SIZE
    camera.near = 0.01
    camera.far = 40.0
    camera.position = Vector3(0.0, 0.0, 8.0)
    add_child(camera)
    camera.make_current()
    background_quad = MeshInstance3D.new()
    background_quad.name = "EquipmentPortraitGridBackdrop"
    var quad := QuadMesh.new()
    quad.size = Vector2(PORTRAIT_SIZE, PORTRAIT_SIZE)
    background_quad.mesh = quad
    var backdrop_material := StandardMaterial3D.new()
    backdrop_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    backdrop_material.albedo_texture = (
        IconBackdrop.nexus_preview_texture(512, "grid")
        if nexus_brighter_backdrop else IconBackdrop.texture(512, "grid"))
    backdrop_material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
    backdrop_material.cull_mode = BaseMaterial3D.CULL_DISABLED
    background_quad.material_override = backdrop_material
    background_quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    background_quad.position = Vector3(0.0, 0.0, -10.0)
    add_child(background_quad)
    # Keep the GRID background edge-to-edge when a live part preview uses
    # a wide chamfer frame rather than the square native icon capture.
    get_viewport().size_changed.connect(_sync_preview_backdrop_aspect)
    _sync_preview_backdrop_aspect()
    # GRID is an optional overlay on the shared light blue-grey backdrop.
    background_quad.visible = false

    orbit = Node3D.new()
    orbit.name = "IntakeCameraOrientation"
    add_child(orbit)
    center = Node3D.new()
    center.name = "IntakeCenteredModel"
    orbit.add_child(center)
    rig = RigScript.new()
    rig.name = "SeraRig"
    center.add_child(rig)
    await get_tree().process_frame
    if not bool(rig.get("loading_ok")):
        push_error("SERA_INTAKE_PREVIEW: game SeraRig did not load")
        _post({"type":"SERA_PREVIEW_ERROR","message":"SERA game rig failed to initialize"})
        return
    rig.call("set_exhibition_mode", true)
    # SeraRig's default is a combat WAIT. NEXUS explicitly samples the
    # authored NEXUS_pose before disabling processing; match that on BODY.
    icon_idle_clip = str(rig.get("current_clip"))
    rig.set_process(false)
    rig.set_physics_process(false)
    handler = rig.get("equipment_handler") as RefCounted
    if handler == null:
        push_error("SERA_INTAKE_PREVIEW: equipment handler missing")
        _post({"type":"SERA_PREVIEW_ERROR","message":"SERA equipment handler missing"})
        return
    for slot in SLOT_ORDER:
        selected[slot] = PrototypeCatalog.default_rig_set(slot)
    f1 = handler.call("get_f1_arm_controller") as F1Candidate
    if f1 == null or not f1.valid:
        push_warning("A03 bundled model unavailable; other equipment remains available")
        # Invalid no-op controller keeps non-A03 preview paths functional.
        f1 = F1Candidate.new()
    attachments.setup(rig,handler)
    # Defer the motion bank until a motion is requested; startup remains a standing pose.
    r24 = handler.call("get_r24_motion_controller") as R24Candidate
    if r24 == null or not r24.valid:
        push_warning("R24 candidate unavailable; do not advertise it")
    _apply_preview_standing_pose()
    _cache_native_transforms()
    _fit_full_body_clearance()
    _apply_frame()
    ready_for_commands = true
    if OS.has_feature("web"):
        _js_callback = JavaScriptBridge.create_callback(_on_browser_message)
        var window: JavaScriptObject = JavaScriptBridge.get_interface("window")
        window.addEventListener("message", _js_callback)
    _announce_ready()

func _announce_ready() -> void:
    _post({"type":"SERA_PREVIEW_READY","renderer":"Godot 4.7 GL Compatibility",
        "slots":_supported_options(), "version":1, "attachment_points_version":4,"full_body_motion_version":1,"attachment_live_version":4,"bootstrap_version":1})

func _exit_tree() -> void:
    if OS.has_feature("web") and _js_callback != null:
        JavaScriptBridge.get_interface("window").removeEventListener("message",_js_callback)

func _supported_options() -> Dictionary:
    var output: Dictionary = {}
    for slot in SLOT_ORDER:
        output[slot] = handler.call("options_for",slot)
    return output

func _cache_native_transforms() -> void:
    var available: Dictionary = handler.get("available")
    for set_data in available.values():
        for pieces in (set_data as Dictionary).values():
            for piece in pieces:
                if piece is MeshInstance3D:
                    rig_base_transforms[piece.get_instance_id()] = piece.transform

func _restore_transforms() -> void:
    var available: Dictionary = handler.get("available")
    for set_data in available.values():
        for pieces in (set_data as Dictionary).values():
            for piece in pieces:
                if piece is MeshInstance3D and rig_base_transforms.has(piece.get_instance_id()):
                    piece.transform = rig_base_transforms[piece.get_instance_id()]

func _mesh_in_slot(slot: String, set_id: String) -> Array:
    var available: Dictionary = handler.get("available")
    return (available.get(set_id, {}) as Dictionary).get(slot, [])

func _bounds_of(parts: Array) -> AABB:
    var lo := Vector3(INF,INF,INF)
    var hi := Vector3(-INF,-INF,-INF)
    var inv: Transform3D = rig.global_transform.affine_inverse()
    for piece in parts:
        if not piece is MeshInstance3D or piece.mesh == null:
            continue
        var transform_to_rig: Transform3D = inv * piece.global_transform
        var aabb: AABB = piece.mesh.get_aabb()
        for i in range(8):
            var point: Vector3 = transform_to_rig * aabb.get_endpoint(i)
            lo = lo.min(point)
            hi = hi.max(point)
    if is_inf(lo.x):
        return AABB(Vector3.ZERO,Vector3.ONE)
    return AABB(lo,hi-lo)

func _visible_mesh_bounds() -> AABB:
    var parts: Array = []
    var available: Dictionary = handler.get("available")
    for set_key in available:
        for slot_key in (available[set_key] as Dictionary):
            for piece in (available[set_key] as Dictionary)[slot_key]:
                if piece is MeshInstance3D and piece.visible:
                    if view_mode == "body" or str(slot_key) == editing_slot:
                        parts.append(piece)
    return _bounds_of(parts)

func _size_state(slot: String) -> Dictionary:
    var value: Variant = assembly_sizes.get(slot,{})
    if value is Dictionary and str(value.get("variant","")) == str(selected.get(slot,"A")):
        return value
    # Legacy requests (comparison thumbnails) contain only the target size.
    return {"size":current_target_scale if slot == editing_slot else 1.0,
        "keep_aspect":keep_aspect if slot == editing_slot else true}

func _apply_assembly_sizes() -> void:
    edit_fit_transform = Transform3D.IDENTITY
    _restore_transforms()
    # All bounding boxes are measured in the same neutral bind pose BEFORE
    # any mesh is changed. Local mesh transforms then follow animation bones.
    var fits: Dictionary = {}
    var inv: Transform3D = rig.global_transform.affine_inverse()
    for slot in SLOT_ORDER:
        if view_mode == "icon" and slot != editing_slot:
            continue
        var variant: String = str(selected.get(slot,"A"))
        if variant == "C" and slot in ["arms","torso","booster"]:
            continue # Dedicated model fitting owns these three scales.
        if slot == "weapon_r" and HandRules.is_claw(variant):
            continue # 左右1組は原寸のまま、_apply_equipment が並べる。
        var target: Array = _mesh_in_slot(slot,variant)
        var standard: Array = _mesh_in_slot(slot,"A")
        if target.is_empty() or standard.is_empty():
            continue
        var ref_box: AABB = _bounds_of(standard)
        var model_box: AABB = _bounds_of(target)
        var state: Dictionary = _size_state(slot)
        var ratios := Vector3(
            ref_box.size.x / maxf(model_box.size.x,0.00001),
            ref_box.size.y / maxf(model_box.size.y,0.00001),
            ref_box.size.z / maxf(model_box.size.z,0.00001))
        if bool(state.get("keep_aspect",true)):
            ratios = Vector3.ONE * minf(ratios.x,minf(ratios.y,ratios.z))
        ratios *= clampf(float(state.get("size",1.0)),MIN_ZOOM,MAX_ZOOM)
        var scale_basis := Basis.IDENTITY.scaled(ratios)
        var fit_transform := Transform3D(scale_basis,ref_box.get_center()-scale_basis*model_box.get_center())
        if slot == editing_slot:
            edit_fit_transform = fit_transform
        for piece in target:
            if piece is MeshInstance3D and not fits.has(piece):
                fits[piece] = rig.global_transform * fit_transform * inv * piece.global_transform
    # Apply parent first so a descendant retains the precomputed global goal.
    var pieces: Array = fits.keys()
    pieces.sort_custom(func(x,y): return x.get_path().get_name_count() < y.get_path().get_name_count())
    for piece in pieces:
        piece.global_transform = fits[piece]


func _sync_preview_backdrop_aspect() -> void:
    if background_quad == null:
        return
    var viewport_size: Vector2 = get_viewport().get_visible_rect().size
    if viewport_size.y <= 0.0:
        return
    var aspect: float = viewport_size.x / viewport_size.y
    var quad: QuadMesh = background_quad.mesh as QuadMesh
    quad.size = Vector2(PORTRAIT_SIZE * aspect, PORTRAIT_SIZE)
    var backdrop_material: StandardMaterial3D = (
        background_quad.material_override as StandardMaterial3D)
    if backdrop_material != null:
        backdrop_material.uv1_scale = Vector3(aspect, 1.0, 1.0)

func _restore_bind_geometry_pose() -> void:
    # Stable per-slot fit reference, independent of the selected motion.
    var bones: Dictionary = rig.get("bones")
    var bind_positions: Dictionary = rig.get("bind_positions")
    var bind_rotations: Dictionary = rig.get("bind_rotations")
    var bind_scales: Dictionary = rig.get("bind_scales")
    for uid in bones:
        var bone: Node3D = bones[uid]
        bone.position = bind_positions[uid]
        bone.quaternion = bind_rotations[uid]
        bone.scale = bind_scales.get(uid,Vector3.ONE)

func _apply_t_pose() -> void:
    handler.call("restore_r24_pose_offsets")
    _restore_bind_geometry_pose()
    r24_motion_playing = false
    active_full_body_pose = "T_POSE"

func _apply_preview_standing_pose() -> void:
    if rig == null:
        return
    var animations: Dictionary = rig.get("animations")
    # Mirror command_nexus.gd:_apply_nexus_pose exactly: use the authored
    # SeraRig clip, including the animation tracks merged for bird legs.
    for pose_name in NEXUS_POSE_NAMES:
        if not animations.has(pose_name):
            continue
        var clip: Dictionary = animations[pose_name]
        if (clip.get("tracks", {}) as Dictionary).is_empty():
            continue
        rig.set("current_clip", pose_name)
        rig.set("clip_time", 0.0)
        rig.set("blending_for", 1.0)
        rig.set("blend_duration", 0.0)
        rig.call("_apply_animation", 0.0)
        active_full_body_pose = pose_name
        return
    # Match NEXUS's bind-pose fallback if a future rig omits the authored
    # NEXUS clip. Never fall back to the crouched Wait_motion for BODY.
    var bones: Dictionary = rig.get("bones")
    var bind_positions: Dictionary = rig.get("bind_positions")
    var bind_rotations: Dictionary = rig.get("bind_rotations")
    var arm_angles := {"UpperArm_R": -38.0, "UpperArm_L": 38.0,
        "Forearm_R": -8.0, "Forearm_L": 8.0,
        "Shoulder_R": -5.0, "Shoulder_L": 5.0}
    for uid in bones.keys():
        var bone: Node3D = bones[uid]
        bone.position = bind_positions[uid]
        bone.quaternion = bind_rotations[uid]
        bone.scale = Vector3.ONE
        if arm_angles.has(bone.name):
            bone.quaternion = bone.quaternion * Quaternion(
                Vector3.BACK, deg_to_rad(float(arm_angles[bone.name])))
    active_full_body_pose = "NEXUS_fallback"


func _sample_r24_motion(defer_attachment_fit: bool = false) -> bool:
    if view_mode != "body" or not R24_MOTION_CLIPS.has(r24_motion_clip):
        return false
    var animations: Dictionary = rig.get("animations")
    var legs: String = str(selected.get("legs", "A"))
    var heavy: bool = legs in ["B","D"]
    var moving: bool = r24_motion_clip == "run_front_original"
    var sliding: bool = moving and heavy
    var directional_boost: bool = sliding or r24_motion_clip == "Boost_front"
    var wanted: String = "Boost_front" if sliding else r24_motion_clip
    if not animations.has(wanted):
        return false
    rig.call("set_heavy_slide_run_enabled", heavy)
    rig.call("_set_slide_blend_target", 1.0 if sliding else 0.0, true)
    var radians: float = deg_to_rad(move_direction_deg)
    var direction := Vector2(sin(radians), cos(radians))
    if moving and not sliding:
        if rig.get("v107") == null:
            rig.call("enable_v107_locomotion")
        # Initialize the exact game heading and retreat blend at this angle.
        rig.set("run_motion_initialized", false)
        rig.call("_set_run_motion_direction", direction)
        rig.call("set_run_gait_speed", move_speed)
        rig.set("run_gait_ratio", rig.get("run_gait_target"))
    elif directional_boost:
        rig.set("boost_direction_initialized", false)
        rig.call("_set_boost_motion_direction", direction)
    rig.set("current_clip", wanted)
    var clip: Dictionary = animations[wanted]
    var phase: float = minf(r24_motion_phase, 0.999999) if bool(clip.get("looped", false)) else r24_motion_phase
    # The native bank indexes a normalized gait cycle; bird uses authored time.
    var bank: bool = moving and not sliding and bool(rig.call("_v107_run"))
    rig.set("clip_time", phase if bank else phase * float(clip.get("length", 0.0)))
    rig.set("blending_for", 1.0)
    rig.set("blend_duration", 0.0)
    rig.call("_apply_animation", 0.0, true)
    if moving and not sliding:
        rig.call("_apply_adaptive_run_pose")
    elif sliding:
        handler.call("apply_slide_leg_ik", 1.0)
    rig.call("_enforce_leg_hinge_constraints")
    if not defer_attachment_fit:
        handler.call("refresh_r24_motion")
    active_full_body_pose = wanted
    return true

func _motion_ready() -> bool:
    return ready_for_commands and view_mode == "body" and R24_MOTION_CLIPS.has(r24_motion_clip)

func _report_motion() -> void:
    _post({"type":"SERA_PREVIEW_MOTION","generation":r24_motion_generation,
        "clip":r24_motion_clip,"phase":r24_motion_phase,"playing":r24_motion_playing,"direction_deg":move_direction_deg})

func _process(delta: float) -> void:
    if not r24_motion_playing or not r24_motion_visible or not _motion_ready():
        return
    var animations: Dictionary = rig.get("animations")
    if not animations.has(r24_motion_clip):
        r24_motion_playing = false
        _report_motion()
        return
    var clip: Dictionary = animations[r24_motion_clip]
    var duration: float = maxf(float(clip.get("length", 0.0)), 0.001)
    var moving: bool = r24_motion_clip == "run_front_original"
    if moving and str(selected.get("legs","A")) == "A":
        duration = 1.0 / RigScript.RUN_ANIMATION_SPEED
    elif moving and str(selected.get("legs","A")) == "C":
        duration /= RigScript.RUN_ANIMATION_SPEED
    # Advance in the renderer, not by re-equipping or posting a SET per frame.
    # Bound the first resumed frame after mobile browser suspension.
    var elapsed: float = minf(maxf(delta, 0.0), 0.1) * r24_motion_speed
    if move_sweep and (moving or r24_motion_clip == "Boost_front"):
        move_direction_deg = fposmod(move_direction_deg + elapsed * 45.0, 360.0)
    if r24_motion_phase >= 1.0:
        # Non-looped authored motions display their terminal pose briefly
        # before replay; no invented interpolation across the cut.
        r24_motion_hold += elapsed
        if r24_motion_hold < 0.2:
            return
        r24_motion_hold = 0.0
        r24_motion_phase = 0.0
    else:
        r24_motion_phase += elapsed / duration
        if r24_motion_phase >= 1.0:
            if not r24_motion_loop:
                r24_motion_phase = 1.0
                r24_motion_playing = false
            elif moving or bool(clip.get("looped", false)):
                r24_motion_phase = fposmod(r24_motion_phase, 1.0)
            else:
                r24_motion_phase = 1.0
    attachments.restore()
    # Native AP application samples the fitted torso and A03 exactly once,
    # after all animation, adaptive motion and hinge constraints are resolved.
    var native_fit: bool = attachments.active and attachments.actual_contract and attachments.confirmed_mode and handler.has_method("set_preview_attachment_owners")
    _sample_r24_motion(native_fit)
    attachments.apply()
    r24_motion_report_clock += delta
    if r24_motion_report_clock >= 0.125 or not r24_motion_playing or r24_motion_phase >= 1.0:
        r24_motion_report_clock = 0.0
        _report_motion()
        _post({"type":"SERA_PREVIEW_ATTACHMENT_POSE","attachment_points":_attachment_report()})

func _fit_full_body_clearance() -> void:
    if view_mode != "body" or rig == null:
        return
    # Use the displayed, independently selected arm/leg meshes at their edited
    # size. Capture fresh NEXUS_pose quaternions AFTER sampling the authored
    # clip; otherwise consecutive size/part edits would accumulate rotation.
    var rest: Dictionary = {}
    var names := NexusArmClearance.POSE_JOINTS
    var bones: Dictionary = rig.get("bones")
    for raw_bone in bones.values():
        var bone: Node3D = raw_bone
        if names.has(str(bone.name)):
            rest[str(bone.name)] = bone.quaternion
    if rest.size() != names.size():
        return
    NexusArmClearance.new().fit(rig, rest)


func _apply_equipment() -> void:
    if handler == null:
        return
    attachments.restore()
    handler.call("clear_preview_attachment_geometry")
    handler.call("set_preview_attachment_owners",null)
    handler.call("set_r24_motion_candidate", false)
    _restore_transforms()
    if r24 != null:
        r24.restore()
    var candidate: bool = str(selected.get("torso")) == "C" and r24 != null and r24.valid
    # One authoritative, non-persistent equip operation per slot. This is
    # the exact game path including Katana two-hand occupancy and leg variants.
    for slot in SLOT_ORDER:
        var fallback: String = PrototypeCatalog.default_rig_set(slot)
        var request: String = PrototypeCatalog.live_rig_set(slot, str(selected.get(slot, fallback)))
        var options: Array = handler.call("options_for",slot)
        if slot == "torso" and candidate:
            handler.call("select_part",slot,fallback,false)
            continue
        if not options.has(request):
            request = fallback
        if not handler.call("select_part",slot,request,false):
            request = str(handler.call("current_for", slot))
        selected[slot] = request
    # Sample the NEXUS stand after every equip operation, before mesh size,
    # bounds normalization and camera framing; restores on BODY/ICON switches.
    handler.call("restore_r24_pose_offsets")
    _restore_bind_geometry_pose()
    if view_mode == "body":
        handler.call("capture_preview_attachment_geometry",selected)
    _apply_assembly_sizes()
    var t_pose: bool = view_mode == "body" and r24_motion_clip == "T_POSE"
    if t_pose:
        _apply_t_pose()
    else:
        _apply_preview_standing_pose()
    var motion_sampled: bool = false if t_pose else _sample_r24_motion()
    f1.set_size(float(_size_state("arms").get("size",f1_size)) if assembly_sizes.has("arms") and str(selected.get("arms")) == "C" else (current_target_scale if editing_slot == "arms" else f1_size))
    f1.sample_pose(str(selected.get("arms")) == "C")
    if not motion_sampled and not t_pose:
        _fit_full_body_clearance()
    if candidate and (view_mode == "body" or editing_slot == "torso"):
        # Actual C selection; authoring fit is local to this nonpersistent rig.
        handler.call("set_r24_motion_candidate", true, r24_size, r24_neck,
            r24_shoulder_mm, r24_waist_mm, attachments.owner_offsets.get("torso", {}) if view_mode == "body" and attachments.actual_contract and attachments.confirmed_mode else null)
        if view_mode == "icon":
            r24.apply_fit(r24_size,r24_neck,false,r24_shoulder_mm,r24_waist_mm)
    if view_mode=="icon":
        var available: Dictionary = handler.get("available")
        for set_data in available.values():
            for slot_key in (set_data as Dictionary):
                if str(slot_key)!=editing_slot:
                    for piece in (set_data as Dictionary)[slot_key]:
                        if piece is MeshInstance3D:
                            piece.visible=false
    _apply_bst_candidate()
    f1.sample_pose(str(selected.get("arms")) == "C")
    attachments.capture_frames(editing_slot,edit_fit_transform)
    # クローは左右1組を、手の甲を手前にして並べる。
    if view_mode == "icon" and editing_slot == "weapon_r" and HandRules.is_claw(str(selected.get("weapon_r"))):
        (rig.get("claw_arms") as RefCounted).call("present_pair", rig.global_transform * Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO))
    # Keep body framing unchanged when only editing_slot changes. Motion
    # scrubbing does not make the entire character appear to change scale.
    var signature: Array = [view_mode,selected.duplicate(),assembly_sizes.duplicate(true),r24_size,r24_neck,r24_shoulder_mm,r24_waist_mm,bst_size_percent,bst_offset_mm,f1_size]
    if view_mode != "body" or signature != body_frame_signature or assembly_sizes.is_empty():
        motion_frame_valid = false
    body_frame_signature = signature
    _apply_frame()
    attachments.apply()

func _apply_frame() -> void:
    if rig == null or orbit == null or camera == null:
        return
    var aabb: AABB
    if view_mode == "body":
        if not motion_frame_valid:
            motion_frame_bounds = _visible_mesh_bounds()
            motion_frame_valid = true
        aabb = motion_frame_bounds
    else:
        aabb = _visible_mesh_bounds()
    center.position=-aabb.get_center()
    var size_max: float = maxf(aabb.size.x,maxf(aabb.size.y,aabb.size.z))
    orbit.basis=Basis.from_euler(Vector3(deg_to_rad(camera_pitch),
        deg_to_rad(camera_yaw),deg_to_rad(camera_roll)),EULER_ORDER_XYZ)
    orbit.scale=Vector3.ONE * (PORTRAIT_SIZE*0.76 /
        maxf(size_max,0.00001)*camera_zoom)
    orbit.position=Vector3(camera_pan.x,camera_pan.y,0.0)

func _fit_offset_mm(raw: Variant, limit: float = 100.0) -> Vector3:
    if not raw is Dictionary:
        return Vector3.ZERO
    return Vector3(clampf(float(raw.get("x",0)),-limit,limit),clampf(float(raw.get("y",0)),-limit,limit),clampf(float(raw.get("z",0)),-limit,limit))

func _apply_command(data: Dictionary) -> void:
    if not ready_for_commands:
        return
    var kind: String = str(data.get("mode","body"))
    view_mode="icon" if kind=="icon" else "body"
    editing_slot=str(data.get("editing_slot","head"))
    if not SLOT_ORDER.has(editing_slot):
        editing_slot="head"
    var requested: Variant = data.get("selected",{})
    if requested is Dictionary:
        for slot in SLOT_ORDER:
            selected[slot]=str(requested.get(slot,"A"))
    attachments.configure(data.get("attachment_points",null), view_mode == "body")
    r24_size = clampf(float(data.get("r24_size_percent",105.0)),100.0,200.0)
    r24_neck = clampf(float(data.get("neck_depth_percent",120.0)),-100.0,300.0)
    r24_shoulder_mm = _fit_offset_mm(data.get("shoulder_offset_mm",{}))
    r24_waist_mm = _fit_offset_mm(data.get("waist_offset_mm",{}))
    bst_offset_mm = _fit_offset_mm(data.get("booster_offset_mm",{"x":0,"y":156,"z":68}), 500.0)
    bst_size_percent = clampf(float(data.get("booster_size_percent",172.0)),25.0,400.0)
    f1_size = clampf(float(data.get("f1_size",1.20)),0.25,4.0)
    r24_motion_clip = str(data.get("r24_motion_clip", ""))
    move_direction_deg = fposmod(float(data.get("move_direction_deg",0.0)),360.0)
    move_sweep = bool(data.get("move_sweep",false))
    move_speed = clampf(float(data.get("move_speed",4.0625)),0.1,30.0)
    r24_motion_phase = clampf(float(data.get("r24_motion_phase", 0.0)), 0.0, 1.0)
    r24_motion_generation = int(data.get("r24_motion_generation", 0))
    r24_motion_playing = view_mode == "body" and bool(data.get("r24_motion_playing", false))
    r24_motion_loop = bool(data.get("r24_motion_loop", true))
    r24_motion_speed = clampf(float(data.get("r24_motion_speed", 1.0)), 0.25, 2.0)
    r24_motion_hold = 0.0
    r24_motion_report_clock = 0.0
    current_target_scale=clampf(float(data.get("size",1.0)),MIN_ZOOM,MAX_ZOOM)
    var raw_sizes: Variant = data.get("assembly_sizes")
    assembly_sizes = raw_sizes if raw_sizes is Dictionary else {}
    background_mode = "solid" if str(data.get("background_mode","grid"))=="solid" else "grid"
    background_quad.visible = view_mode == "icon" and background_mode == "grid"
    keep_aspect=bool(data.get("keep_aspect",false))
    var view: Variant = data.get("camera",{})
    if view is Dictionary:
        camera_yaw=clampf(float(view.get("yaw",camera_yaw)),-180.0,180.0)
        camera_pitch=clampf(float(view.get("pitch",camera_pitch)),-89.0,89.0)
        camera_roll=clampf(float(view.get("roll",camera_roll)),-180.0,180.0)
        camera_zoom=clampf(float(view.get("zoom",camera_zoom)),MIN_ZOOM,MAX_ZOOM)
        var next_pan := Vector2(float(view.get("panX",camera_pan.x)),float(view.get("panY",camera_pan.y)))
        if next_pan.is_finite():
            camera_pan = next_pan
        var ink: Node3D = rig.get_node_or_null("ViewEdges")
        if ink != null:
            # The old inverted-hull materials have been replaced by the
            # shared visible-ID renderer. Match the IRIS 3px range.
            ink.call("set_stroke_px",
                clampf(float(view.get("outlinePx", 3.0)), 1.0, 3.0))
    _apply_equipment()
    if not _motion_ready():
        r24_motion_playing = false
    _report_motion()
    var seq: int = int(data.get("seq",-1))
    _last_request_seq=seq
    # SET acknowledges the applied scene state. A hidden/throttled WebGL
    # surface might never emit frame_post_draw; only PNG capture needs it.
    _post({"type":"SERA_PREVIEW_RENDERED","seq":seq,"mode":view_mode,
        "attachment_points":_attachment_report()})

func _common_connector_report() -> Dictionary:
    var report: Dictionary = {}
    var all_sets: Dictionary = handler.get("available")
    for slot in SLOT_ORDER:
        var variant: String = str(selected.get(slot,"A"))
        var rows: Array = (all_sets.get(variant,{}) as Dictionary).get(slot,[])
        var replaced: int = 0
        for piece in rows:
            if is_instance_valid(piece) and piece.get_meta("sera_common_connector_revision","") == "V1_R02":
                replaced += 1
        report[slot] = {"variant":variant,"mesh_count":replaced,"revision":"V1_R02" if replaced > 0 else ""}
    return report

func _attachment_report() -> Dictionary:
    return {"common_connectors":_common_connector_report(), "torso_set":str(selected.get("torso","A")), "owner_slot":editing_slot,
        "owner_variant":str(selected.get(editing_slot,"A")), "generation":r24_motion_generation,
        "confirmed_revision":attachments.confirmed_revision,
        "points":attachments.report()}

func _apply_live_attachments(data: Dictionary) -> void:
    var seq: int = int(data.get("seq",-1))
    var raw: Variant = data.get("attachment_points",null)
    var requested: Variant = data.get("selected",{})
    var valid: bool = view_mode == "body" and int(data.get("generation",-1)) == r24_motion_generation \
        and raw is Dictionary and requested is Dictionary
    if valid:
        valid = str(raw.get("owner_slot","")) == editing_slot \
            and str(raw.get("owner_variant","")) == str(selected.get(editing_slot,"A"))
    if valid:
        for key in SLOT_ORDER:
            if str(requested.get(key,"")) != str(selected.get(key,"")):
                valid = false
                break
    if valid:
        # No model reselection, pose restart, or camera framing.
        attachments.configure(raw,true)
        attachments.apply()
    var result := {"type":"SERA_PREVIEW_ATTACHMENTS","seq":seq}
    if valid:
        result["attachment_points"] = _attachment_report()
    _post(result)

func _on_browser_message(args: Array) -> void:
    if args.is_empty() or not ready_for_commands:
        return
    var evt: JavaScriptObject = args[0]
    var window: JavaScriptObject = JavaScriptBridge.get_interface("window")
    if str(evt.origin)!=str(window.location.origin):
        return
    var raw: String = str(evt.data)
    if raw.length()>16000:
        return
    var data: Variant = JSON.parse_string(raw)
    if not data is Dictionary or str(data.get("namespace",""))!="SERA_EQUIPMENT_GODOT_V1":
        return
    match str(data.get("type","")):
        "PING":
            _announce_ready()
        "SET":
            _apply_command.call_deferred(data)
        "ATTACHMENTS":
            _apply_live_attachments.call_deferred(data)
        "SNAPSHOT":
            _snapshot.call_deferred(int(data.get("seq",-1)))
        "MOTION_VISIBLE":
            r24_motion_visible = bool(data.get("visible", false))
        "RESET_CAMERA":
            camera_yaw=160.0
            camera_pitch=-18.0
            camera_roll=0.0
            camera_pan=Vector2.ZERO
            camera_zoom=1.0
            _apply_frame()
            _announce_camera()

func _post(data: Dictionary) -> void:
    if not OS.has_feature("web"):
        return
    var packed: String = JSON.stringify(JSON.stringify(data))
    # Cross-frame messages stay same-origin; the containing page owns the UI.
    JavaScriptBridge.eval("window.parent.postMessage("+packed+",window.location.origin)",true)

func _snapshot(seq: int) -> void:
    await RenderingServer.frame_post_draw
    var img: Image=get_viewport().get_texture().get_image()
    if img==null or img.is_empty():
        _post({"type":"SERA_PREVIEW_ERROR","message":"Framebuffer unavailable","seq":seq})
        return
    var raw: PackedByteArray=img.save_png_to_buffer()
    _post({"type":"SERA_PREVIEW_SNAPSHOT","seq":seq,
        "data_uri":"data:image/png;base64,"+Marshalls.raw_to_base64(raw)})

func _announce_camera() -> void:
    _post({"type":"SERA_PREVIEW_CAMERA","camera":{
        "yaw":camera_yaw,"pitch":camera_pitch,"roll":camera_roll,
        "panX":camera_pan.x,"panY":camera_pan.y,"zoom":camera_zoom}})

func _reanchor_gesture() -> void:
    # Finger count changes are discontinuities, NEVER interpreted as drags.
    _gesture_anchor.clear()
    if _touches.size() != 2:
        return
    var points: Array = _touches.values()
    var a: Vector2 = points[0]
    var b: Vector2 = points[1]
    _gesture_anchor = {
        "center": (a + b) * 0.5,
        "distance": a.distance_to(b)
    }

func _on_preview_touch(index: int, pressed: bool, position: Vector2) -> void:
    if pressed:
        _touches[index] = position
    else:
        _touches.erase(index)
    _reanchor_gesture()

func _on_preview_drag(index: int, position: Vector2) -> void:
    if not _touches.has(index):
        return
    var old_position: Vector2 = _touches[index]
    _touches[index] = position
    if _touches.size() == 2:
        var values: Array = _touches.values()
        var a: Vector2 = values[0]
        var b: Vector2 = values[1]
        var next_center: Vector2 = (a + b) * 0.5
        var next_distance: float = a.distance_to(b)
        if _gesture_anchor.is_empty():
            _reanchor_gesture()
            return
        var last_center: Vector2 = _gesture_anchor["center"]
        var last_distance: float = float(_gesture_anchor["distance"])
        # Normalize by viewport width, not by raw physical pixels.
        var width: float = maxf(float(get_viewport().get_visible_rect().size.x), 100.0)
        var movement: Vector2 = next_center - last_center
        camera_pan += Vector2(movement.x, -movement.y) * (2.0 / width)
        if last_distance > 24.0 and next_distance > 24.0:
            var relative: float = clampf(next_distance / last_distance, 0.88, 1.12)
            camera_zoom = clampf(camera_zoom * relative, MIN_ZOOM, MAX_ZOOM)
        _gesture_anchor["center"] = next_center
        _gesture_anchor["distance"] = next_distance
    elif _touches.size() == 1:
        _gesture_anchor.clear()
        var delta: Vector2 = position - old_position
        var width: float = maxf(float(get_viewport().get_visible_rect().size.x), 100.0)
        if delta.length() < width * 0.18:
            camera_yaw = wrapf(camera_yaw + delta.x * 0.4, -180.0, 180.0)
            camera_pitch = clampf(camera_pitch + delta.y * 0.4, -89.0, 89.0)
    _apply_frame()
    _announce_camera()

func _input(event: InputEvent) -> void:
    if not ready_for_commands:
        return
    if event is InputEventScreenTouch:
        _on_preview_touch(event.index, event.pressed, event.position)
        get_viewport().set_input_as_handled()
    elif event is InputEventScreenDrag:
        _on_preview_drag(event.index, event.position)
        get_viewport().set_input_as_handled()
    elif event is InputEventMouseButton:
        if not _touches.is_empty():
            return
        if event.button_index == MOUSE_BUTTON_LEFT:
            _mouse_drag = event.pressed
        elif event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_UP:
            camera_zoom = clampf(camera_zoom * 1.1, MIN_ZOOM, MAX_ZOOM)
            _apply_frame()
            _announce_camera()
        elif event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
            camera_zoom = clampf(camera_zoom / 1.1, MIN_ZOOM, MAX_ZOOM)
            _apply_frame()
            _announce_camera()
    elif event is InputEventMouseMotion and _mouse_drag and _touches.is_empty():
        camera_yaw = wrapf(camera_yaw + event.relative.x * 0.4, -180.0, 180.0)
        camera_pitch = clampf(camera_pitch + event.relative.y * 0.4, -89.0, 89.0)
        _apply_frame()
        _announce_camera()
