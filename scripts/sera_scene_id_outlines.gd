extends Control
## One shared visible-mesh-ID outline compositor PER rendering Viewport.
## All 3D scenes use one per-viewport RGB visible-ID pass with 3D ink before
## foreground VFX. One shared ID viewport, no CPU pixel reads or source edits.
# Reuse the proven IRIS resources, with no reimplementation of their code.
const GraphicsSettings = preload("res://scripts/sera_graphics_settings.gd")
const SelectionStyle = preload("res://scripts/nexus_selection_outline.gd")
const ID_CLOSED = preload("res://shaders/sera_iris_mesh_id_closed.gdshader")
const ID_OPEN = preload("res://shaders/sera_iris_mesh_id_open.gdshader")
const MULTI_ID_CLOSED = preload("res://shaders/sera_scene_multimesh_iris_id_closed.gdshader")
const MULTI_ID_OPEN = preload("res://shaders/sera_scene_multimesh_iris_id_open.gdshader")
const INK = preload("res://shaders/sera_iris_mesh_id_outline.gdshader")
const NEXUS_CONTACT_INK = preload("res://shaders/sera_nexus_mesh_contact_ink.gdshader")
const NEXUS_SPATIAL_INK = preload("res://shaders/sera_nexus_mesh_contact_spatial_ink.gdshader")
const NEXUS_CONTACT_CLOSED = preload("res://shaders/sera_nexus_mesh_contact_closed.gdshader")
const NEXUS_CONTACT_OPEN = preload("res://shaders/sera_nexus_mesh_contact_open.gdshader")
const SHARED_INK = preload("res://shaders/sera_bittaran_visible_mesh_id_ink.gdshader")
const ConvexInk = preload("res://scripts/sera_scene_convex_ink.gd")
const OutlineStandard = preload("res://scripts/sera_outline_standard.gd")
const BattleAreas = preload("res://scripts/sera_battle_areas.gd")
const BattleIDs = preload("res://scripts/sera_battle_ids.gd")
const CombatInk = preload("res://scripts/sera_combat_ink.gd")
# Same Shader resource, not a visually similar replacement.
const BITTARAN_ID_INK = SHARED_INK
const SHARED_CANVAS_INK = preload("res://shaders/sera_scene_visible_ink_canvas.gdshader")
const SHARED_ID_CLOSED = preload("res://shaders/sera_scene_visible_id_closed.gdshader")
const SHARED_ID_PARTS := preload("res://shaders/sera_scene_visible_id_parts.gdshader")
const SHARED_ID_OPEN = preload("res://shaders/sera_scene_visible_id_open.gdshader")
const SHARED_MULTI_CLOSED = preload("res://shaders/sera_scene_visible_id_multi_closed.gdshader")
const SHARED_MULTI_OPEN = preload("res://shaders/sera_scene_visible_id_multi_open.gdshader")
# The IRIS shader compares red IDs spaced by 1/8. In one pass it
# distinguishes up to seven values; larger scenes necessarily reuse them.
const IRIS_PALETTE_COUNT: int = 7
# RGB channels quantized to 1/8, keeping 343 distinct visible SERA meshes
# without changing the architecture's working red-only IRIS palette.
const NEXUS_CONTACT_PALETTE_COUNT: int = 343
const MAX_IDENTIFIED_MESHES: int = 4095
# Keep some RGB12 IDs available for SERA/targets/CRATE when dense BASE
# facilities or MultiMesh batches consume the ordinary ID pool.
const ACTOR_ID_RESERVE: int = 256

var source_viewport: Viewport
var id_viewport: SubViewport
var id_camera: Camera3D
var ink: TextureRect
var _root_refs: Dictionary = {} # owner id -> WeakRef to scene/actor root
var _copies: Dictionary = {} # source instance id -> ID MeshInstance/MultiMeshInstance
var _source_refs: Dictionary = {}
# Explicit immutable floors and retained worksite visibility groups only.
# All unmarked actors, articulated parts and combat keep the original path.
var _sync_groups: Dictionary = {}
var _ungrouped_sync_keys: Array = []
# Combat and NEXUS. Every loaded armour set hangs hidden under the rig, so walk the
# drawn meshes each frame and look at a hidden one again only after its
# visibility has actually changed.
var _drawn_keys: Dictionary = {}
var _visible_combat_keys: Array = []  # 表示集合の変化時だけ作り直す。
var _visibility_changed_keys: Dictionary = {}
var _recheck_visibility: bool = true
var _player_source_keys: Dictionary = {}
var _seen_meshes: Dictionary = {} # source id -> mesh its ID copy was made from
var _next_id: int = 1
var _shared_id: int = 0 # 番号が足りない時に共用する番号
var _group_lead: Dictionary = {} # 線を引かない組(親の機体と組の名前) -> 先頭の部品
var _id_allocations: Dictionary = {} # source id -> {first, count}
var _free_ranges: Array[Dictionary] = []
var _base_scene: WeakRef
var _has_contact_source := false # 輪郭線を登録した中に自機があるか。部品を組み直す時に更新
var _nexus_room_budget: bool = false
var _nexus_exhibit_keys: Dictionary = {}
var _nexus_exhibit_bounds_dirty: bool = true
var _facility_selection_time: float = 0.0
var _scan_dirty: bool = true
var _last_camera: Transform3D = Transform3D.IDENTITY
var _last_camera_fov: float = -1.0
var _last_camera_size: float = -1.0
var _last_camera_projection: int = -1
var _last_camera_near: float = -1.0
var _last_camera_far: float = -1.0
var _last_camera_aspect: int = -1
var _last_camera_mask: int = -1
var _ink_stroke: float = 3.0
# -1 means use the scene's preset. Only an explicit ViewEdges.set_stroke_px
# overrides the actor OUTSIDE radius, never its seam or inside radius.
var _actor_inside_override_px: float = -1.0
var _actor_outside_override_px: float = -1.0
var _actor_seam_override_px: float = -1.0
var _output_px_per_id_pixel: Vector2 = Vector2.ONE
var _redraw_requests: int = 0
var _nexus_sera_contact_mode: bool = false
var _contact_ids: Dictionary = {}
var _free_contact_ids: Array[int] = []
var _next_contact_id: int = 1
var _shared_scene_mode: bool = false
# Bittaran, training, BASE, NEXUS and previews now all use the single
# documented actor 4/0/2, facility 4/0/3, clutter 3/0/1, NEXUS 3/0/2
# standard. Scene profiles change role-2/3 widths only.
var _bittaran_id_mode: bool = false
# Numeric profile selects environment: 0=BASE/default, 1=Bittaran,
# 2=NEXUS room, 3=training. Character widths stay universally 4/0/2.
var _requested_scene_profile: int = 0
var _nexus_scenery_filter: float = 0.28
# In combat, read the interpolated render pose only from late _process.
# The Bittaran battle and the articulated SERA rig finish their own _process
# before our process_priority=10000. Capturing at frame_pre_draw happened
# outside this render-frame update phase and could use a different pose sample.
# Non-Bittaran screens retain their existing synchronization behavior.
var _bittaran_pose_frame: int = -1
var _bittaran_pose_dirty_frame: int = -1
# Only independent equipment preview SubViewports use 2D shared-ID ink.
var _part_preview_canvas_mode: bool = false
# Combat needs the interpolated pose every render frame, not the last physics tick.
# Keep BASE, NEXUS and part previews on their existing on-demand ID updates.
var _combat_scene_mode: bool = false
var _screen_quad: MeshInstance3D
var _screen_material: ShaderMaterial
var _screen_camera: Camera3D
var _only_actors: bool = false # 線を引く相手が機体(役1と6)だけ。軽い塗り(CombatInk)を使ってよい
var _tiled_ink: bool = false
var _dense_ink := false
var _battle_path := ""
var _crop_tiles := false
var _tile_cache := {}
var _rigid_ids := BattleIDs.new()
var _culled_ids := {}
var _next_culled_ids := {}
var _tiled_for := Vector2i.ZERO # 今の板が覆っている番号の絵の大きさ。0 = 1枚の板
var _convex_ink: Node
var _styled_sources: Dictionary = {} # Visible IDs, excludes background depth masks.
var _pose_stamps: Dictionary = {}
# Reuse one interpolated parent pose for ALL of that parent's visible parts
# during one frame. No joint can see a different interpolation sample.
var _combat_anchor_pose_frame: int = -1
var _combat_anchor_pose_cache: Dictionary = {}
var _combat_anchor_of: Dictionary = {}      # 親の番号 -> その親をたどって着く、補間の基準 [基準の姿勢, 基準の逆行列]。1コマの間だけ使う
const _NO_COMBAT_RECORD: Array = [] # 未登録の時だけ参照。初回は要素を足さず、新しい配列に差し替える。
var _combat_records: Dictionary = {}        # 部品の番号 -> [元, 写し, 前の置き場所, 箱, 部品か, 自機か, 線を引くか, 箱が毎コマ変わるか, 可視面の同期先]
var _base_outline_enabled: bool = true
var _character_outline_enabled: bool = true
var _part_outline_enabled: bool = true

# Refresh on page changes instead of loading config for every mesh/frame.
func refresh_graphics_preferences() -> void:
    _base_outline_enabled = GraphicsSettings.get_enabled("base_outline")
    _character_outline_enabled = GraphicsSettings.get_enabled("character_outline")
    _part_outline_enabled = GraphicsSettings.get_enabled("part_outline")
    if _screen_material != null and _screen_material.shader == SHARED_INK:
        _screen_material.set_shader_parameter("nexus_exhibit_ink_enabled", _character_outline_enabled)
    _scan_dirty = true

func _graphics_outline_allowed(part: Node3D) -> bool:
    var cursor: Node = part
    while cursor != null:
        match str(cursor.get_meta("sera_graphics_outline_category", "")):
            "base":
                return _base_outline_enabled
            "character":
                return _character_outline_enabled
            "part":
                return _part_outline_enabled
        cursor = cursor.get_parent()
    # Training/boss actors and ordinary full-body models use this default.
    return _character_outline_enabled



# The combat flag lives on main.gd and is inherited by actor descendants.
# Checking live roots also prevents a window-owned compositor from leaking
# combat's continuous update mode into the next scene.
static func _is_combat_descendant(node: Node, mark: StringName = &"sera_combat_convex_ink") -> bool:
    var current: Node = node
    while current != null:
        if bool(current.get_meta(mark, false)):
            return true
        current = current.get_parent()
    return false


# Scene roots retain their normal ID/shading logic. For an isolated part
# viewer, only the final ink layer changes from 3D quad to CanvasLayer.
func _refresh_part_preview_canvas_mode() -> void:
    var preview: bool = false
    for value in _root_refs.values():
        var root_ref: WeakRef = value as WeakRef
        var root: Node3D = (root_ref.get_ref() as Node3D
            if root_ref != null else null)
        if is_instance_valid(root) and _outline_role(root) == 6:
            preview = true
            break
    if _part_preview_canvas_mode == preview:
        return
    _part_preview_canvas_mode = preview
    if _shared_scene_mode and is_instance_valid(ink):
        var mat: ShaderMaterial = ink.material as ShaderMaterial
        if mat != null:
            mat.shader = SHARED_CANVAS_INK if preview else INK
            if preview:
                OutlineStandard.apply_id_widths(mat)
            mat.set_shader_parameter("mesh_id_texture", id_viewport.get_texture())
            mat.set_shader_parameter("mesh_id_texel", Vector2(
                1.0 / float(id_viewport.size.x),
                1.0 / float(id_viewport.size.y)))
            mat.set_shader_parameter("ink_color", Color("#17212f"))
            if preview and _shared_scene_mode:
                mat.set_shader_parameter("output_px_per_id_pixel",
                    _output_px_per_id_pixel)
                mat.set_shader_parameter("actor_inside_override_px",
                    _actor_inside_override_px)
                mat.set_shader_parameter("actor_outside_override_px",
                    _actor_outside_override_px)
                mat.set_shader_parameter("actor_seam_override_px",
                    _actor_seam_override_px)
                mat.set_shader_parameter("scene_profile",
                    _active_scene_profile())
    if preview and is_instance_valid(_screen_quad):
        _screen_quad.visible = false


func _refresh_combat_viewport_mode() -> void:
    var combat: bool = false
    _tiled_ink = false
    _dense_ink = false
    var battle := ""
    for entry in _root_refs.values():
        var ref: WeakRef = entry as WeakRef
        if ref == null:
            continue
        var root: Node3D = ref.get_ref() as Node3D
        if is_instance_valid(root) and _is_combat_descendant(root):
            combat = true
            battle = BattleAreas.scene_of(root)
            _dense_ink = _is_combat_descendant(root, &"sera_dense_ink")
            _tiled_ink = _is_combat_descendant(root, &"sera_tiled_ink")
            break
    if battle != _battle_path:
        _restore_culled_ids()
        _rigid_ids.clear()
        _battle_path = battle
        _tile_cache.clear()
        _tiled_for = Vector2i(-1, -1)
    _crop_tiles = not _dense_ink and not battle.is_empty() and not _tiled_ink
    _tiled_ink = _tiled_ink or _crop_tiles
    _combat_scene_mode = combat
    _recheck_visibility = true
    # The actor rig evaluates before the main combat camera (priority 0).
    # Capture the final _process render pose after both have advanced, not the pose
    # from the beginning of this frame. Non-combat viewports keep their
    # existing scheduling to avoid changing preview/BASE behavior.
    # Let player, boss, authored joints and camera finish their idle-frame
    # updates before copying their displayed (interpolated) source poses.
    process_priority = 10000 # Final _process sync for every 3D scene.
    if not is_instance_valid(id_viewport):
        return
    if _root_refs.is_empty():
        id_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
    else:
        # Bittaran's continuous RGB12 ID rendering in every active viewport.
        id_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS


func get_outline_metrics() -> Dictionary:
    # Runtime inspection only; does not invoke tests or read GPU pixels.
    return {
        "roots": _root_refs.size(),
        "source_viewport_size": size,
        "id_target_size": id_viewport.size if is_instance_valid(id_viewport) else Vector2i.ZERO,
        "id_copies": _copies.size(),
        "source_camera": is_instance_valid(source_viewport) and (
            is_instance_valid(source_viewport.get_camera_3d())),
        "overlay_visible": visible and (
            (is_instance_valid(_screen_quad) and _screen_quad.visible)
            if (_shared_scene_mode and not _part_preview_canvas_mode) else (
            is_instance_valid(ink) and ink.visible)),
        "ink_rect_size": ink.size if is_instance_valid(ink) else Vector2.ZERO,
        "ink_shader_bound": (is_instance_valid(_screen_quad) and
            _screen_material != null and
            _screen_material.shader != null) if (
            _shared_scene_mode and not _part_preview_canvas_mode) else (
            is_instance_valid(ink) and ink.material is ShaderMaterial and
            (ink.material as ShaderMaterial).shader == (
                NEXUS_CONTACT_INK if _nexus_sera_contact_mode else
                (SHARED_CANVAS_INK if _part_preview_canvas_mode else INK))),
        "bittaran_mesh_id_mode": _bittaran_id_mode,
        "canonical_id_shader": true,
        "scene_width_profile": _active_scene_profile(),
        "convex_draw_batches": int(_convex_ink.call("get_draw_count")) if (
            is_instance_valid(_convex_ink)) else 0,
        "base_facility_convex_px": OutlineStandard.BASE_FACILITY_CONVEX_PX,
        "base_clutter_convex_px": OutlineStandard.BASE_CLUTTER_CONVEX_PX,
        "nexus_environment_convex_px": OutlineStandard.NEXUS_CONVEX_PX,
        "display_px_per_id_texel": _output_px_per_id_pixel,
        "actor_inside_override_px": _actor_inside_override_px,
        "actor_outside_override_px": _actor_outside_override_px,
        "actor_seam_override_px": _actor_seam_override_px,
        "actor_inside_px": _effective_actor_inside_px(),
        "actor_outside_px": _effective_actor_outside_px(),
        "actor_seam_px": _effective_actor_seam_px(),
        "actor_total_silhouette_px": (
            _effective_actor_inside_px() + _effective_actor_outside_px()),
        "bittaran_pose_frame": _bittaran_pose_frame,
        "bittaran_pose_dirty_frame": _bittaran_pose_dirty_frame,
        "shared_vfx_safe_3d_ink": _shared_scene_mode,
        "nexus_contact_vfx_safe_3d_ink": false,
        "front_effects_cover_ink": (_shared_scene_mode and not _part_preview_canvas_mode),
        "ink_draw_source": "spatial_before_vfx" if (
            _shared_scene_mode and not _part_preview_canvas_mode) else "canvas",
        "id_encoding": "ROLE_GREEN_AND_RGB12" if _shared_scene_mode else (
            "NEXUS_RGB_7x7x7" if _nexus_sera_contact_mode else
            "IRIS_RED_1_OF_7"),
        "palette_collision_possible": _id_allocations.size() > (
            MAX_IDENTIFIED_MESHES if _shared_scene_mode else (
            NEXUS_CONTACT_PALETTE_COUNT if _nexus_sera_contact_mode
            else IRIS_PALETTE_COUNT)),
        "canvas_layer": (get_parent() as CanvasLayer).layer if (
            get_parent() is CanvasLayer) else -1,
        "redraw_requests": _redraw_requests
    }


func _ready() -> void:
    refresh_graphics_preferences()
    name = "SeraIDOutlineControl"
    mouse_filter = Control.MOUSE_FILTER_IGNORE
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    source_viewport = get_viewport()
    _convex_ink = ConvexInk.new()
    _convex_ink.name = "SeraVisibleIDConvexOnly"
    add_child(_convex_ink)
    id_viewport = SubViewport.new()
    id_viewport.name = "SeraVisibleIDs"
    id_viewport.size = Vector2i(384, 384)
    id_viewport.own_world_3d = true
    id_viewport.msaa_3d = Viewport.MSAA_DISABLED
    id_viewport.transparent_bg = false
    id_viewport.render_target_clear_mode = SubViewport.CLEAR_MODE_ALWAYS
    id_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
    add_child(id_viewport)
    var environment := Environment.new()
    environment.background_mode = Environment.BG_COLOR
    environment.background_color = Color.BLACK
    var world := WorldEnvironment.new()
    world.environment = environment
    id_viewport.add_child(world)
    id_camera = Camera3D.new()
    id_camera.name = "SeraIDCamera"
    # Copy the render camera exactly; do not interpolate the ID camera again.
    id_camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
    id_viewport.add_child(id_camera)
    id_camera.current = true
    # Fail closed when the shared canvas shader cannot draw on a device.
    # A WHITE ColorRect covered both BASE and NEXUS in Android: never use
    # opaque fallback pixels in the viewport-wide shared compositor.
    # Preserve HEAD D's safe source texture instead of raw ID colors.
    ink = TextureRect.new()
    ink.name = "SeraVisibleMeshIDInk"
    ink.mouse_filter = Control.MOUSE_FILTER_IGNORE
    ink.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    ink.stretch_mode = TextureRect.STRETCH_SCALE
    ink.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
    ink.texture_repeat = CanvasItem.TEXTURE_REPEAT_DISABLED
    ink.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    var safe_image := Image.create(1, 1, false, Image.FORMAT_RGBA8)
    safe_image.fill(Color.TRANSPARENT)
    ink.texture = ImageTexture.create_from_image(safe_image)
    var material := ShaderMaterial.new()
    material.shader = INK
    material.set_shader_parameter("mesh_id_texture", id_viewport.get_texture())
    material.set_shader_parameter("mesh_id_texel", Vector2(1.0 / 384.0, 1.0 / 384.0))
    material.set_shader_parameter("ink_color", Color("#17212f"))
    material.set_shader_parameter("stroke_px", _ink_stroke)
    ink.material = material
    add_child(ink)
    process_priority = 1000
    set_process(false)
    visible = false


func _exit_tree() -> void:
    # The 3D quad lives under the source Camera3D, not under this canvas.
    if is_instance_valid(_screen_quad):
        _screen_quad.queue_free()


# Transparent-3D ink precedes smoke/glow/slash effects in render_priority,
# whereas the old CanvasLayer ink always painted OVER those effects.
func set_shared_scene_mode(enabled: bool) -> void:
    # This compositor belongs to the Window, not to the current scene.
    # After NEXUS exits its RGB contact mode must not block the next
    # combat/BASE actor from selecting the shared role+RGB12 ID palette.
    # Both modes are mutually exclusive, including across scene changes.
    if enabled and _nexus_sera_contact_mode:
        _nexus_sera_contact_mode = false
    if _shared_scene_mode == enabled:
        return
    _shared_scene_mode = enabled
    if enabled:
        _screen_material = ShaderMaterial.new()
        _screen_material.shader = SHARED_INK
        _screen_material.set_shader_parameter("nexus_scenery_filter", _nexus_scenery_filter)
        _screen_material.set_shader_parameter("nexus_exhibit_ink_enabled", _character_outline_enabled)
        _screen_material.set_shader_parameter("nexus_exhibit_selection_width", SelectionStyle.OVERVIEW_STROKE_PX)
        OutlineStandard.apply_id_widths(_screen_material)
        _screen_material.render_priority = -30
        _screen_material.set_shader_parameter(
            "scene_profile", _active_scene_profile())
        _screen_material.set_shader_parameter("actor_inside_override_px",
            _actor_inside_override_px)
        _screen_material.set_shader_parameter("actor_outside_override_px",
            _actor_outside_override_px)
        _screen_material.set_shader_parameter("actor_seam_override_px",
            _actor_seam_override_px)
        _screen_material.set_shader_parameter("output_px_per_id_pixel",
            _output_px_per_id_pixel)
        _screen_material.set_shader_parameter(
            "mesh_id_texture", id_viewport.get_texture())
        _screen_material.set_shader_parameter("mesh_id_texel", Vector2(
            1.0 / float(id_viewport.size.x),
            1.0 / float(id_viewport.size.y)))
        _screen_material.set_shader_parameter(
            "ink_color", Color("#17212f"))
        # CRATE can register before BASE's root. Resolve the actual scene
        # color again whenever roots enter, independent of registration order.
        _refresh_shared_ink_color()
        _set_shared_screen_bounds(Vector4.ZERO)
        _set_player_contact_bounds(Vector4.ZERO)
        # The source ID target remains the same. Small part previews use a
        # CanvasLayer overlay because the Compatibility 3D quad can vanish.
        var canvas_mat: ShaderMaterial = ink.material as ShaderMaterial
        canvas_mat.shader = SHARED_CANVAS_INK if _part_preview_canvas_mode else INK
        if _part_preview_canvas_mode:
            OutlineStandard.apply_id_widths(canvas_mat)
        canvas_mat.set_shader_parameter("mesh_id_texture", id_viewport.get_texture())
        canvas_mat.set_shader_parameter("mesh_id_texel", Vector2(
            1.0 / float(id_viewport.size.x), 1.0 / float(id_viewport.size.y)))
        canvas_mat.set_shader_parameter("ink_color", Color("#17212f"))
        canvas_mat.set_shader_parameter("ink_screen_bounds", Vector4.ZERO)
        if _part_preview_canvas_mode:
            canvas_mat.set_shader_parameter(
                "output_px_per_id_pixel", _output_px_per_id_pixel)
            canvas_mat.set_shader_parameter("actor_inside_override_px",
                _actor_inside_override_px)
            canvas_mat.set_shader_parameter("actor_outside_override_px",
                _actor_outside_override_px)
            canvas_mat.set_shader_parameter("actor_seam_override_px",
                _actor_seam_override_px)
            canvas_mat.set_shader_parameter("scene_profile",
                _active_scene_profile())
        ink.visible = _part_preview_canvas_mode
    elif is_instance_valid(_screen_quad):
        _screen_quad.visible = false
    _clear_copies()
    _scan_dirty = true


# The SAME ID pose commit is made from late _process in every 3D scene,
# after each scene's original camera and articulated model handlers.
# Capture camera projection, shake offsets and every actor's interpolated
# render transform in one consecutive pass, before either viewport renders.
# The ID target stays UPDATE_ALWAYS and the completed-frame SubViewport
# continues presenting the combined image through its existing dependency.
# This fixes mismatched CPU sampling times, not a possible GPU texture lag.
func _commit_visible_render_pose(
        source_camera: Camera3D, mesh_changed: bool) -> void:
    var frame: int = Engine.get_process_frames()
    if _bittaran_pose_frame == frame:
        return
    _bittaran_pose_frame = frame
    var dirty: bool = mesh_changed
    var camera_changed: bool = _sync_camera(source_camera)
    dirty = camera_changed or dirty
    dirty = _sync_copies() or dirty
    if _nexus_room_budget and (camera_changed or _nexus_exhibit_bounds_dirty):
        _nexus_exhibit_bounds_dirty = false
        _update_nexus_exhibit_bounds(source_camera, source_viewport.get_visible_rect().size)
    if dirty:
        _update_shared_screen_bounds(source_camera)
        if _only_actors and BattleIDs.ALLOWED.has(_battle_path):
            _rigid_ids.sync(id_viewport, _combat_records, _drawn_keys)
        _bittaran_pose_dirty_frame = frame
        _redraw_requests += 1
    if id_viewport.render_target_update_mode != SubViewport.UPDATE_ALWAYS:
        id_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS


# Select the dedicated Bittaran ID-contacts compositor without changing the
# shared-ID source pass, depth resolve or the other scenes' shader settings.
# This is intentionally NOT a topology-based convex/crease detector.
func _active_scene_profile() -> int:
    return 1 if _bittaran_id_mode else _requested_scene_profile


func set_nexus_scenery_filter(value: float) -> void:
    _nexus_scenery_filter = clampf(value, 0.0, 1.0)
    if _screen_material != null and _screen_material.shader == SHARED_INK:
        _screen_material.set_shader_parameter("nexus_scenery_filter", _nexus_scenery_filter)


func set_scene_profile(profile: int) -> void:
    # Only numeric widths/color vary: same shader, RGB IDs and pose pipeline.
    var requested: int = clampi(profile, 0, 4)
    if _requested_scene_profile == requested:
        return
    _requested_scene_profile = requested
    if _screen_material != null:
        _screen_material.set_shader_parameter(
            "scene_profile", _active_scene_profile())
        _refresh_shared_ink_color()
    if _part_preview_canvas_mode and is_instance_valid(ink) and (
            ink.material is ShaderMaterial):
        (ink.material as ShaderMaterial).set_shader_parameter(
            "scene_profile", _active_scene_profile())
    _scan_dirty = true


func set_bittaran_id_mode(enabled: bool) -> void:
    if _bittaran_id_mode == enabled:
        return
    _bittaran_id_mode = enabled
    _bittaran_pose_frame = -1
    _bittaran_pose_dirty_frame = -1
    if _screen_material != null:
        _screen_material.set_shader_parameter(
            "scene_profile", _active_scene_profile())
        _refresh_shared_ink_color()
    if _part_preview_canvas_mode and is_instance_valid(ink) and (
            ink.material is ShaderMaterial):
        (ink.material as ShaderMaterial).set_shader_parameter(
            "scene_profile", _active_scene_profile())
    _scan_dirty = true
    _last_camera_projection = -1


func _sync_screen_quad(camera: Camera3D) -> void:
    if not (_shared_scene_mode or _nexus_sera_contact_mode) or not is_instance_valid(camera):
        return
    if _screen_material == null:
        return
    if not is_instance_valid(_screen_quad):
        _screen_quad = MeshInstance3D.new()
        _screen_quad.name = "SeraVisibleInkBeforeVFX"
        _screen_quad.mesh = QuadMesh.new()
        _tiled_for = Vector2i.ZERO
        _screen_quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        _screen_quad.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
        _screen_quad.extra_cull_margin = 100.0
        _screen_quad.material_override = _screen_material
        _screen_quad.set_meta("FX_NO_OUTLINE", true)
        _screen_quad.set_meta("sera_skip_common_id_outline", true)
        camera.add_child(_screen_quad)
    elif _screen_quad.get_parent() != camera:
        _screen_quad.reparent(camera, false)
    if _screen_quad.material_override != _screen_material:
        _screen_quad.material_override = _screen_material
    _screen_camera = camera
    var quad_position := Vector3(0.0, 0.0, -maxf(0.2, camera.near * 1.5))
    if _screen_quad.position != quad_position:
        _screen_quad.position = quad_position
    if not _screen_quad.visible:
        _screen_quad.visible = true


## 戦闘では、同じ線を引く軽い塗りに替える。拠点、NEXUS、線の太さを変えている間(オープニング)は元の塗りのまま。
func _choose_ink() -> void:
    if _screen_material == null:
        return
    var plain: bool = _combat_scene_mode and _only_actors and not _nexus_room_budget and _base_scene == null
    if plain:
        plain = (_screen_material.get_shader_parameter(&"actor_inside_override_px") == _actor_inside_override_px
            and _screen_material.get_shader_parameter(&"actor_outside_override_px") == _actor_outside_override_px
            and _screen_material.get_shader_parameter(&"actor_seam_override_px") == _actor_seam_override_px)
    plain = plain and CombatInk.fits(_output_px_per_id_pixel, _effective_actor_inside_px(),
        _effective_actor_outside_px(), _effective_actor_seam_px())
    var tiled: bool = plain and _tiled_ink
    var wanted: Shader = CombatInk.shader(_output_px_per_id_pixel, _effective_actor_outside_px(), tiled, _dense_ink) if plain else SHARED_INK
    if _screen_material.shader != wanted:
        _screen_material.shader = wanted
    var cover: Vector2i = id_viewport.size if tiled else Vector2i.ZERO
    if _tiled_for != cover and is_instance_valid(_screen_quad):
        _tiled_for = cover
        _tile_cache.clear()
        if tiled:
            _screen_material.set_shader_parameter(&"tile_origin", Vector2.ZERO)
        _screen_quad.mesh = CombatInk.tiles(cover) if tiled else QuadMesh.new()


# 元の升目の位置を変えずに、画面内で必要な列と行だけを描く。
# 残す升目を8個単位に丸め、カメラが動くたびにメッシュを作り直さない。
func _fit_tiles(bounds: Vector4) -> void:
    var unit := Vector2(_tiled_for) / float(CombatInk.TILE)
    var origin := (Vector2(bounds.x, bounds.y) * unit - Vector2.ONE * 0.0625).floor().max(Vector2.ZERO)
    var high := (Vector2(bounds.z, bounds.w) * unit + Vector2.ONE * 0.0625).ceil()
    var count := Vector2i(((high - origin).max(Vector2.ONE) / 8.0).ceil()) * 8
    var grid: ArrayMesh = _tile_cache.get(count)
    if grid == null:
        grid = CombatInk.tiles(count * CombatInk.TILE)
        _tile_cache[count] = grid
    if _screen_quad.mesh != grid:
        _screen_quad.mesh = grid
    _screen_material.set_shader_parameter(&"tile_origin", origin)


func _refresh_shared_ink_color() -> void:
    if _screen_material == null:
        return
    var base_scene: bool = false
    for value in _root_refs.values():
        var root_ref: WeakRef = value as WeakRef
        var root: Node3D = (
            root_ref.get_ref() as Node3D if root_ref != null else null)
        if is_instance_valid(root) and str(root.get_meta(
                "sera_graphics_outline_category", "")) == "base":
            base_scene = true
            break
    # BASE keeps black ink, NEXUS keeps blue-grey. Color only, same shader.
    base_scene = base_scene and _active_scene_profile() != 2
    _screen_material.set_shader_parameter(
        "ink_color", Color.BLACK if base_scene else Color("#17212f"))
    # The reserved ID role 7 keeps emitter protection in the SINGLE ink
    # shader. No physical crease material is created or updated.
    _screen_material.set_shader_parameter(
        "emissive_contact_alpha", 0.45 if base_scene else 1.0)


func register_root(root: Node3D, owner: Node) -> void:
    if not is_instance_valid(root) or not is_instance_valid(owner):
        return
    if root.get_meta("sera_graphics_outline_category", "") == "base":
        _base_scene = weakref(root)
    _root_refs[owner.get_instance_id()] = weakref(root)
    if bool(root.get_meta("sera_nexus_room_budget", false)):
        _nexus_room_budget = true
    if not get_tree().node_added.is_connected(_outline_node_added):
        get_tree().node_added.connect(_outline_node_added)
        get_tree().node_removed.connect(_outline_node_removed)
    _refresh_part_preview_canvas_mode()
    _refresh_combat_viewport_mode()
    _refresh_shared_ink_color()
    _scan_dirty = true
    visible = true
    set_process(true)


# Structural changes only; pose/visibility synchronization remains per frame.
func _outline_node_added(node: Node) -> void:
    if _scan_dirty or not (node is MeshInstance3D or node is MultiMeshInstance3D):
        return
    if id_viewport.is_ancestor_of(node) or is_ancestor_of(node):
        return
    # NEXUS corner ribbons are outputs of this very rescan. They cannot
    # add ID geometry, and must not schedule another room-wide rescan.
    if _nexus_room_budget and bool(node.get_meta("sera_generated_live_edge", false)) and (
            bool(node.get_meta("sera_skip_common_id_outline", false))):
        return
    var cursor: Node = node
    while cursor != null:
        if cursor.name == "ViewEdges" or cursor.name == "SeraEdgeInk":
            return
        cursor = cursor.get_parent()
    for value in _root_refs.values():
        var ref: WeakRef = value as WeakRef
        var root: Node3D = ref.get_ref() as Node3D if ref != null else null
        if is_instance_valid(root) and (root == node or root.is_ancestor_of(node)):
            if root.has_meta(&"sera_id_surface"):
                # _rescan と同じ除外。火花や影の写しが増えても重機全体を再登録しない。
                var ancestor: Node = node
                while ancestor != null:
                    if bool(ancestor.get_meta(&"sera_no_view_edges", false)):
                        return
                    if ancestor == root: break
                    ancestor = ancestor.get_parent()
            var part: Node3D = node as Node3D
            # Exclude transient FX unless they are actual depth occluders.
            if root == (_base_scene.get_ref() if _base_scene != null else null) or (
                    _is_visual_part(part) or _background_occluder(part) or bool(
                        part.get_meta("sera_outline_emissive_protect", false))):
                _scan_dirty = true
            return


func _outline_node_removed(node: Node) -> void:
    # Ancestry may already be gone on node_removed.
    if _copies.has(node.get_instance_id()):
        _scan_dirty = true
        return
    if not node is Node3D:
        return
    for value in _root_refs.values():
        var ref: WeakRef = value as WeakRef
        if ref != null and ref.get_ref() == node:
            _scan_dirty = true
            return


# For explicit in-place outline eligibility changes without tree mutations.
func invalidate_geometry() -> void:
    _scan_dirty = true


func unregister_root(owner: Node) -> void:
    if is_instance_valid(owner):
        var ref := _root_refs.get(owner.get_instance_id()) as WeakRef
        if _base_scene != null and ref != null and ref.get_ref() == _base_scene.get_ref():
            _base_scene = null
        _root_refs.erase(owner.get_instance_id())
    _nexus_room_budget = false
    for value in _root_refs.values():
        var ref: WeakRef = value as WeakRef
        var root: Node3D = ref.get_ref() as Node3D if ref != null else null
        if is_instance_valid(root) and bool(root.get_meta("sera_nexus_room_budget", false)):
            _nexus_room_budget = true
            break
    _scan_dirty = true
    _refresh_part_preview_canvas_mode()
    _refresh_combat_viewport_mode()
    _refresh_shared_ink_color()
    if _root_refs.is_empty():
        # During scene replacement the viewport-owned compositor can have
        # already left the tree while its final actor still unregisters.
        # Signal connections are released with the compositor; do not abort
        # the resource/camera reset by querying a detached SceneTree.
        if is_inside_tree():
            var tree: SceneTree = get_tree()
            if is_instance_valid(tree):
                if tree.node_added.is_connected(_outline_node_added):
                    tree.node_added.disconnect(_outline_node_added)
                if tree.node_removed.is_connected(_outline_node_removed):
                    tree.node_removed.disconnect(_outline_node_removed)
        _clear_copies()
        if is_instance_valid(id_viewport):
            id_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
        visible = false
        if is_instance_valid(_screen_quad):
            _screen_quad.visible = false
        # The CanvasLayer and compositor outlive the scene (they are children
        # of the Window). Do not leak NEXUS RGB contact mode into combat.
        _shared_scene_mode = false
        _nexus_sera_contact_mode = false
        _bittaran_id_mode = false
        _requested_scene_profile = 0
        _actor_inside_override_px = -1.0
        _actor_outside_override_px = -1.0
        _actor_seam_override_px = -1.0
        _output_px_per_id_pixel = Vector2.ONE
        _bittaran_pose_frame = -1
        _bittaran_pose_dirty_frame = -1
        _screen_material = null
        # A new camera can have exactly the same transform and projection;
        # force its settings back into the independent ID camera on entry.
        _last_camera_projection = -1
        _last_camera_mask = -1
        set_process(false)


# Legacy scalar now really changes only the actor OUTSIDE width.
# The caller can also override all three independently without changing
# facility, CRATE, clutter or part-preview settings.
func set_stroke_px(px: float) -> void:
    _ink_stroke = clampf(px, 0.0, 8.0)
    _actor_outside_override_px = _ink_stroke
    _apply_actor_width_overrides()
    if not _shared_scene_mode and is_instance_valid(ink) and (
            ink.material is ShaderMaterial):
        (ink.material as ShaderMaterial).set_shader_parameter(
            "stroke_px", _ink_stroke)


func set_actor_outline_widths(inside_px: float, outside_px: float,
        seam_px: float) -> void:
    _actor_inside_override_px = clampf(inside_px, 0.0, 8.0)
    _actor_outside_override_px = clampf(outside_px, 0.0, 8.0)
    _actor_seam_override_px = clampf(seam_px, 0.0, 8.0)
    _ink_stroke = _actor_outside_override_px
    _apply_actor_width_overrides()


func _apply_actor_width_overrides() -> void:
    if _screen_material != null and _shared_scene_mode:
        _screen_material.set_shader_parameter(
            "actor_inside_override_px", _actor_inside_override_px)
        _screen_material.set_shader_parameter(
            "actor_outside_override_px", _actor_outside_override_px)
        _screen_material.set_shader_parameter(
            "actor_seam_override_px", _actor_seam_override_px)
    if _part_preview_canvas_mode and is_instance_valid(ink) and (
            ink.material is ShaderMaterial):
        var canvas: ShaderMaterial = ink.material as ShaderMaterial
        canvas.set_shader_parameter(
            "actor_inside_override_px", _actor_inside_override_px)
        canvas.set_shader_parameter(
            "actor_outside_override_px", _actor_outside_override_px)
        canvas.set_shader_parameter(
            "actor_seam_override_px", _actor_seam_override_px)


func _effective_actor_inside_px() -> float:
    if _actor_inside_override_px >= 0.0:
        return _actor_inside_override_px
    return OutlineStandard.ACTOR_INSIDE_PX


func _effective_actor_outside_px() -> float:
    if _actor_outside_override_px >= 0.0:
        return _actor_outside_override_px
    return OutlineStandard.ACTOR_OUTSIDE_PX


func _effective_actor_seam_px() -> float:
    if _actor_seam_override_px >= 0.0:
        return _actor_seam_override_px
    return OutlineStandard.ACTOR_SEAM_PX


# Compute what one ID target texel occupies on the FINAL display.
# Viewport.get_screen_transform includes nested SubViewportContainers and
# root Window canvas-items stretching; the ID camera itself stays 1:1 with
# source_viewport to preserve exact 3D visibility/depth.
func _refresh_output_pixel_scale() -> void:
    var scale: Vector2 = source_viewport.get_screen_transform().get_scale().abs()
    if scale.x < 0.125 or scale.y < 0.125:
        scale = Vector2.ONE
    if scale.is_equal_approx(_output_px_per_id_pixel):
        return
    _output_px_per_id_pixel = scale
    if _nexus_room_budget:
        _nexus_exhibit_bounds_dirty = true
    if is_instance_valid(_convex_ink):
        _convex_ink.call("set_render_context",
            _active_scene_profile(), id_viewport.get_texture(), scale)
    if _screen_material != null:
        _screen_material.set_shader_parameter(
            "output_px_per_id_pixel", scale)
    if _part_preview_canvas_mode and is_instance_valid(ink) and (
            ink.material is ShaderMaterial):
        (ink.material as ShaderMaterial).set_shader_parameter(
            "output_px_per_id_pixel", scale)



# NEXUS keeps the proven RGB contact-ID mask, but composites the ink in
# transparent 3D BEFORE the gate/glow effects instead of over them as Canvas.
# Backwards-compatible entry point: selecting the old NEXUS contact mode
# must NEVER turn on another ID palette, Canvas-only stencil, or shader.
# It now selects only the canonical NEXUS numeric 1/2/2 and 2px widths.
func set_nexus_sera_contact_mode(enabled: bool) -> void:
    _nexus_sera_contact_mode = false
    set_scene_profile(2 if enabled else 0)


# BASE uses the very same visible-ID texture and compositing draw as its
# normal black ink. Only the color/opacity uniform changes on each frame.
func _update_facility_selection_pulse(delta: float) -> void:
    if _screen_material == null or _screen_material.shader != SHARED_INK:
        return
    var base: Node3D = _base_scene.get_ref() as Node3D if _base_scene != null else null
    var enabled: bool = is_instance_valid(base) and base.has_method(
        "is_facility_selection_outline_visible") and bool(
        base.call("is_facility_selection_outline_visible"))
    if _screen_material.get_shader_parameter("facility_selection_enabled") != enabled:
        _screen_material.set_shader_parameter("facility_selection_enabled", enabled)
    if enabled:
        _facility_selection_time = fposmod(_facility_selection_time + delta, TAU / 3.6)
        _screen_material.set_shader_parameter("facility_selection_color",
            SelectionStyle.pulse_color(_facility_selection_time))
        _screen_material.set_shader_parameter("facility_selection_width",
            SelectionStyle.OVERVIEW_STROKE_PX)

func set_source_suspended(suspended: bool) -> void:
    set_process(not suspended and not _root_refs.is_empty())
    if suspended:
        if is_instance_valid(id_viewport):
            id_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
    else:
        _bittaran_pose_frame = -1
        _scan_dirty = true

func _process(delta: float) -> void:
    if _root_refs.is_empty() or not is_instance_valid(source_viewport):
        return
    # 拠点が3Dを止めている間(起動中・一覧の静止画)は、輪郭線の描画も止める。
    if source_viewport.disable_3d and source_viewport.has_node("BaseExplorationWorld"):
        if id_viewport.render_target_update_mode != SubViewport.UPDATE_DISABLED:
            id_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
        return
    var viewport_rect: Rect2 = source_viewport.get_visible_rect()
    # A CanvasLayer is not a Control layout parent: explicitly size the
    # compositing quad to the source viewport, including after resize.
    var desired_rect_size: Vector2 = viewport_rect.size
    if desired_rect_size.x < 32.0 or desired_rect_size.y < 32.0:
        return
    if size != desired_rect_size:
        size = desired_rect_size
    _refresh_output_pixel_scale()
    # A CanvasLayer has no Control layout parent. Always keep the actual
    # drawable rectangle at the source viewport's pixel dimensions.
    if ink.position != Vector2.ZERO:
        ink.position = Vector2.ZERO
    if ink.size != desired_rect_size:
        ink.size = desired_rect_size
    var source_camera: Camera3D = source_viewport.get_camera_3d()
    if not is_instance_valid(source_camera):
        ink.visible = false
        if is_instance_valid(_screen_quad):
            _screen_quad.visible = false
        return
    # Both modes use a depth-resolved ID mask, with ink drawn before room VFX.
    # Canvas remains only for standalone legacy IRIS previews.
    # The NEXUS character and isolated parts are inked after opaque 3D.
    # BASE, CRATE and combat keep their existing before-VFX spatial ink.
    var spatial_mode: bool = _shared_scene_mode and not _part_preview_canvas_mode
    ink.visible = not spatial_mode
    if spatial_mode:
        _sync_screen_quad(source_camera)
        _update_facility_selection_pulse(delta)
        if _nexus_room_budget and _active_scene_profile() == 4:
            var nexus: Node = _base_scene.get_ref() if _base_scene != null else null
            var color: Color = Color.TRANSPARENT
            if is_instance_valid(nexus) and nexus.has_method("nexus_exhibit_selection_color"):
                color = nexus.call("nexus_exhibit_selection_color")
            _screen_material.set_shader_parameter("nexus_exhibit_selection_color", color)
    elif is_instance_valid(_screen_quad):
        _screen_quad.visible = false
    # Exactly the Bittaran late _process pose capture for each shared-ID
    # scene; the part preview only differs in how the final pixels are shown.
    var dirty: bool = false
    if _scan_dirty:
        _scan_dirty = false
        dirty = _rescan()
    if spatial_mode:
        _choose_ink()
    if _shared_scene_mode:
        _commit_visible_render_pose(source_camera, dirty)
        if is_instance_valid(_convex_ink):
            _convex_ink.call("sync_animated_multimeshes")
    else:
        dirty = _sync_camera(source_camera) or dirty
        dirty = _sync_copies() or dirty
        if dirty:
            if _nexus_sera_contact_mode:
                _update_nexus_sera_screen_bounds(source_camera)
            id_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
            _redraw_requests += 1




# Restrict the one-pixel OUTSIDE silhouette search to the screen-space region
# covered by the displayed SERA. This avoids a full-screen neighbor scan.
# Only calculate when ID rendering is dirty (camera/motion/equipment changes).
func _set_nexus_screen_bounds(bounds: Vector4) -> void:
    if _nexus_sera_contact_mode and _screen_material != null:
        _screen_material.set_shader_parameter("sera_screen_bounds", bounds)
    elif is_instance_valid(ink) and ink.material is ShaderMaterial:
        (ink.material as ShaderMaterial).set_shader_parameter(
            "sera_screen_bounds", bounds)


func _update_nexus_sera_screen_bounds(camera: Camera3D) -> void:
    if not is_instance_valid(ink) or not is_instance_valid(camera):
        return
    var material: ShaderMaterial = ink.material as ShaderMaterial
    if material == null:
        return
    var viewport_size: Vector2 = source_viewport.get_visible_rect().size
    if viewport_size.x <= 1.0 or viewport_size.y <= 1.0:
        _set_nexus_screen_bounds(Vector4.ZERO)
        return
    var low: Vector2 = Vector2(1000000.0, 1000000.0)
    var high: Vector2 = Vector2(-1000000.0, -1000000.0)
    var found: bool = false
    var crosses_camera: bool = false
    for key in _contact_ids.keys():
        var weak: WeakRef = _source_refs.get(key) as WeakRef
        var source: MeshInstance3D = (
            weak.get_ref() as MeshInstance3D if weak != null else null)
        if not is_instance_valid(source) or not source.is_visible_in_tree() or (
                source.mesh == null):
            continue
        var bounds: AABB = source.get_aabb()
        for x in [0.0, 1.0]:
            for y in [0.0, 1.0]:
                for z in [0.0, 1.0]:
                    var local: Vector3 = bounds.position + (
                        bounds.size * Vector3(x, y, z))
                    var world_point: Vector3 = source.global_transform * local
                    if camera.is_position_behind(world_point):
                        crosses_camera = true
                        continue
                    var point: Vector2 = camera.unproject_position(world_point)
                    low = low.min(point)
                    high = high.max(point)
                    found = true
    if crosses_camera:
        # Conservative: never crop an edge that might enter the near plane.
        _set_nexus_screen_bounds(Vector4(0.0, 0.0, 1.0, 1.0))
    elif found:
        var margin: Vector2 = Vector2(3.0, 3.0)
        var uv_min: Vector2 = ((low - margin) / viewport_size).clamp(
            Vector2.ZERO, Vector2.ONE)
        var uv_max: Vector2 = ((high + margin) / viewport_size).clamp(
            Vector2.ZERO, Vector2.ONE)
        _set_nexus_screen_bounds(Vector4(
            uv_min.x, uv_min.y, uv_max.x, uv_max.y))
    else:
        _set_nexus_screen_bounds(Vector4.ZERO)

# Project the bounds of styled opaque meshes for outside ink only. An empty
# mask draws no outline, so clear depth does not become a full-screen border.
# Send the projected bounds to the active compositor. The 2D part
# shader uses the same ID-space bounds as the regular spatial renderer.
func _set_shared_screen_bounds(bounds: Vector4) -> void:
    if _screen_material != null:
        _screen_material.set_shader_parameter("ink_screen_bounds", bounds)
        if _crop_tiles and _tiled_for.x > 0 and is_instance_valid(_screen_quad) and not _part_preview_canvas_mode:
            _fit_tiles(bounds)
    if _part_preview_canvas_mode and is_instance_valid(ink) and (
            ink.material is ShaderMaterial):
        (ink.material as ShaderMaterial).set_shader_parameter(
            "ink_screen_bounds", bounds)


func _set_player_contact_bounds(bounds: Vector4) -> void:
    if _screen_material != null:
        _screen_material.set_shader_parameter("player_contact_bounds", bounds)
    if _part_preview_canvas_mode and is_instance_valid(ink) and (
            ink.material is ShaderMaterial):
        (ink.material as ShaderMaterial).set_shader_parameter(
            "player_contact_bounds", bounds)


func _is_player_source(key: int, source: Node) -> bool:
    if not _player_source_keys.has(key):
        var ancestor: Node = source
        while ancestor != null and not ancestor.has_meta("sera_player_outline"):
            ancestor = ancestor.get_parent()
        _player_source_keys[key] = ancestor != null
    return _player_source_keys[key]


## 戦闘の間の、線を探す範囲。部品の箱をカメラから見た箱に直し、その端を画面へ写す。角を1つずつ写すより少し大きめに出るだけで、
## 範囲は線が出うる所を囲む目安なので、絵は変わらない。
func _update_combat_bounds(camera: Camera3D, screen: Vector2) -> void:
    var eye: Transform3D = camera.get_camera_transform().affine_inverse()
    var lens: Projection = camera.get_camera_projection()
    var near: float = camera.near
    var id_size := Vector2(id_viewport.size)
    var half := id_size * 0.5
    var slope := Vector2(lens.x.x, lens.y.y) * half
    var center := half - Vector2(lens.z.x, lens.z.y) * half
    var start := (Vector2(-0.125, -0.125) - center) / slope
    var limit := (id_size + Vector2.ONE * 0.125 - center) / slope
    var pixel := Vector2.ONE / slope
    var cull := not _battle_path.is_empty() and id_viewport.msaa_3d == Viewport.MSAA_DISABLED
    # 前のコマで隠した部品は、そのまま判定する。画面に戻る物だけを再表示。
    var low := Vector2(INF, INF)
    var high := Vector2(-INF, -INF)
    var own_low := Vector2(INF, INF)
    var own_high := Vector2(-INF, -INF)
    var near_plane: bool = false
    var own_near_plane: bool = false
    for key in _drawn_keys:
        var known: Variant = _combat_records.get(key)
        if known == null or not known[6] or (known[8] != null and not known[1].visible):
            continue
        # 既に全画面なら重機の投影は不要。自機の接触範囲は引き続き求める。
        if near_plane and known[8] != null and not known[5]:
            continue
        var record: Array = known
        var box: AABB = (eye * (record[2] as Transform3D)) * (record[3] as AABB)
        var from: Vector3 = box.position
        var to: Vector3 = box.end
        var player_source: bool = record[5]
        # 重機の箱全体がカメラの後ろなら、近接しているとみなして全画面へ広げない。
        if record[8] != null and from.z >= 0.0:
            continue
        if -to.z < near:
            near_plane = true
            own_near_plane = own_near_plane or player_source
            continue
        # 左端は、負なら一番近い面で、正なら一番遠い面で、最も外になる。右端、上下も同じ。
        var a := Vector2(from.x / (-to.z if from.x < 0.0 else -from.z), from.y / (-to.z if from.y < 0.0 else -from.z))
        var b := Vector2(to.x / (-to.z if to.x > 0.0 else -from.z), to.y / (-to.z if to.y > 0.0 else -from.z))
        # 番号の絵はMSAAなし。部品箱が画面外か、画素の中心に一つも
        # 掛からない場合だけ省く。骨、変形、独自の頂点移動は元のまま。
        if cull and record[4] and not record[7]:
            var skip := b.x < start.x or b.y < start.y or a.x > limit.x or a.y > limit.y
            if not skip and (b.x - a.x < pixel.x or b.y - a.y < pixel.y):
                var lo := a * slope + center - Vector2.ONE * 0.125
                var hi := b * slope + center + Vector2.ONE * 0.125
                skip = ceilf(lo.x - 0.5) > floorf(hi.x - 0.5) or ceilf(lo.y - 0.5) > floorf(hi.y - 0.5)
            if skip and not _rigid_ids.owns(key):
                var copy := record[1] as MeshInstance3D
                var shape := copy.mesh as ArrayMesh
                var mat := copy.material_override as ShaderMaterial
                if copy.skin == null and shape != null and shape.get_blend_shape_count() == 0 and mat != null and mat.shader == SHARED_ID_OPEN:
                    if copy.layers != 0:
                        copy.layers = 0
                    _next_culled_ids[key] = copy
                    continue
        low = low.min(a)
        high = high.max(b)
        if player_source:
            own_low = own_low.min(a)
            own_high = own_high.max(b)
    if not _culled_ids.is_empty() or not _next_culled_ids.is_empty():
        for key in _culled_ids:
            if not _next_culled_ids.has(key):
                var returning: MeshInstance3D = _culled_ids[key]
                if is_instance_valid(returning):
                    returning.layers = 1
        _culled_ids.clear()
        var empty := _culled_ids
        _culled_ids = _next_culled_ids
        _next_culled_ids = empty
    # カメラの軸からの傾き -> 画面の割合。上下は逆になる。
    var zoom := Vector2(lens.x.x, lens.y.y) * 0.5
    var shift := Vector2(0.5 - lens.z.x * 0.5, 0.5 + lens.z.y * 0.5)
    var smallest: float = maxf(0.125, minf(_output_px_per_id_pixel.x, _output_px_per_id_pixel.y))
    var reach: float = _effective_actor_outside_px() / smallest
    var whole := Vector4(0.0, 0.0, 1.0, 1.0)
    _set_shared_screen_bounds(whole if near_plane else _screen_share(low, high, zoom, shift, maxf(6.0, reach + 1.0) / screen.x, maxf(6.0, reach + 1.0) / screen.y))
    _set_player_contact_bounds(whole if own_near_plane else _screen_share(own_low, own_high, zoom, shift, maxf(6.0, reach + 2.0) / screen.x, maxf(6.0, reach + 2.0) / screen.y))


static func _screen_share(low: Vector2, high: Vector2, zoom: Vector2, shift: Vector2, wide: float, tall: float) -> Vector4:
    if low.x > high.x:
        return Vector4.ZERO
    return Vector4(clampf(low.x * zoom.x + shift.x - wide, 0.0, 1.0), clampf(shift.y - high.y * zoom.y - tall, 0.0, 1.0),
        clampf(high.x * zoom.x + shift.x + wide, 0.0, 1.0), clampf(shift.y - low.y * zoom.y + tall, 0.0, 1.0))


func _update_shared_screen_bounds(camera: Camera3D) -> void:
    if _screen_material == null:
        return
    var screen_size: Vector2 = source_viewport.get_visible_rect().size
    if screen_size.x < 1.0 or screen_size.y < 1.0:
        return
    if _combat_scene_mode and camera.projection == Camera3D.PROJECTION_PERSPECTIVE:
        _update_combat_bounds(camera, screen_size)
        return
    var low := Vector2(1000000.0, 1000000.0)
    var high := Vector2(-1000000.0, -1000000.0)
    var found: bool = false
    var near_plane: bool = false
    var player_low := Vector2(1000000.0, 1000000.0)
    var player_high := Vector2(-1000000.0, -1000000.0)
    var player_found: bool = false
    var player_near_plane: bool = false
    # 拠点も、登場している自機がなければ全画面を覆った時点で残りの箱の投影は要らない。
    var no_contacts := _nexus_room_budget or (_base_scene != null and not _combat_scene_mode and not _has_contact_source)
    var visible_ids := _combat_scene_mode or _nexus_room_budget
    for key in (_drawn_keys if visible_ids else _styled_sources):
        if visible_ids and not _styled_sources.has(key):
            continue
        var source_ref: WeakRef = _source_refs.get(key) as WeakRef
        var source: GeometryInstance3D = (
            source_ref.get_ref() as GeometryInstance3D
            if source_ref != null else null)
        if not is_instance_valid(source) or not source.is_visible_in_tree():
            continue
        # Reuse this exact visible-bounds projection for the narrower
        # player-only contact halo; no new scene tree or viewport pass.
        var player_source := not no_contacts and _is_player_source(key, source)
        var box: AABB = source.get_aabb()
        # The ID mesh uses an interpolated render-space pose in combat.
        # Bound the SAME pose; bounding the raw physics pose can clip the
        # silhouette during fast steps, articulated attacks or camera pans.
        # Use the SAME composite pose as the ID pixel generator, so fast
        # steps and articulated joints never clip the new 4px outer ink.
        var bounds_pose: Transform3D = source.global_transform
        if _combat_scene_mode:
            var id_copy: Node3D = _copies.get(key) as Node3D
            bounds_pose = (id_copy.global_transform if is_instance_valid(id_copy)
                else _visible_combat_pose(source))
        # Preserve the original x/y/z corner order without allocating nested arrays.
        for corner_index in range(8):
            var corner: Vector3 = box.get_endpoint(corner_index)
            var point3: Vector3 = bounds_pose * corner
            if camera.is_position_behind(point3):
                near_plane = true
                if player_source:
                    player_near_plane = true
                continue
            var projected: Vector2 = camera.unproject_position(point3)
            low = low.min(projected)
            high = high.max(projected)
            found = true
            if player_source:
                player_low = player_low.min(projected)
                player_high = player_high.max(projected)
                player_found = true
        # NEXUS has no player/target combat contacts. Once the exact union
        # already covers the screen, further bounds can only enlarge it.
        if no_contacts and (near_plane or (found and low.x <= 0.0 and
                low.y <= 0.0 and high.x >= screen_size.x and high.y >= screen_size.y)):
            _set_shared_screen_bounds(Vector4(0.0, 0.0, 1.0, 1.0))
            _set_player_contact_bounds(Vector4.ZERO)
            return
    if near_plane:
        _set_shared_screen_bounds(Vector4(0.0, 0.0, 1.0, 1.0))
    elif found:
        # The old fixed 6-ID-pixel padding could clip 4 DISPLAY-pixel
        # silhouettes when the completed frame is displayed at <1x scale.
        var smallest_scale: float = maxf(0.125, minf(
            _output_px_per_id_pixel.x, _output_px_per_id_pixel.y))
        var display_outer_px: float = _effective_actor_outside_px()
        var margin_in_id_px: float = maxf(6.0,
            display_outer_px / smallest_scale + 1.0)
        var margin := Vector2(margin_in_id_px, margin_in_id_px)
        var lower: Vector2 = ((low - margin) / screen_size).clamp(
            Vector2.ZERO, Vector2.ONE)
        var upper: Vector2 = ((high + margin) / screen_size).clamp(
            Vector2.ZERO, Vector2.ONE)
        _set_shared_screen_bounds(Vector4(
            lower.x, lower.y, upper.x, upper.y))
    else:
        _set_shared_screen_bounds(Vector4.ZERO)
    # Only boss pixels close to the visible SERA outline can receive the
    # exterior player/target contact ink. A generous screen-pixel margin
    # avoids truncation under animation, camera shake, and output scaling.
    if player_near_plane:
        _set_player_contact_bounds(Vector4(0.0, 0.0, 1.0, 1.0))
    elif player_found:
        var player_margin_px: float = maxf(6.0,
            _effective_actor_outside_px() /
            maxf(0.125, minf(_output_px_per_id_pixel.x,
                _output_px_per_id_pixel.y)) + 2.0)
        var player_margin := Vector2(player_margin_px, player_margin_px)
        var player_lower: Vector2 = ((player_low - player_margin) /
            screen_size).clamp(Vector2.ZERO, Vector2.ONE)
        var player_upper: Vector2 = ((player_high + player_margin) /
            screen_size).clamp(Vector2.ZERO, Vector2.ONE)
        _set_player_contact_bounds(Vector4(player_lower.x, player_lower.y,
            player_upper.x, player_upper.y))
    else:
        _set_player_contact_bounds(Vector4.ZERO)


# A search limit only: the actual silhouette comes from depth-resolved ID
# texels. Update with the final copied mesh pose, only on dirty frames.
func _update_nexus_exhibit_bounds(camera: Camera3D, screen_size: Vector2) -> void:
    var low := Vector2(INF, INF)
    var high := Vector2(-INF, -INF)
    var found: bool = false
    for key in _drawn_keys:
        if not _nexus_exhibit_keys.has(key):
            continue
        var copy: GeometryInstance3D = _copies.get(key) as GeometryInstance3D
        if not is_instance_valid(copy) or not copy.visible:
            continue
        var box: AABB = copy.get_aabb()
        var pose: Transform3D = copy.global_transform
        for x in [0.0, 1.0]:
            for y in [0.0, 1.0]:
                for z in [0.0, 1.0]:
                    var point: Vector3 = pose * (box.position + box.size * Vector3(x, y, z))
                    if camera.is_position_behind(point):
                        _screen_material.set_shader_parameter("nexus_exhibit_bounds", Vector4(0, 0, 1, 1))
                        return
                    var projected: Vector2 = camera.unproject_position(point)
                    low = low.min(projected)
                    high = high.max(projected)
                    found = true
    var bounds := Vector4.ZERO
    if found:
        var width: float = maxf(SelectionStyle.OVERVIEW_STROKE_PX, _effective_actor_outside_px())
        var margin: Vector2 = Vector2.ONE * (width / maxf(0.125, minf(
            _output_px_per_id_pixel.x, _output_px_per_id_pixel.y)) + 2.0)
        var a: Vector2 = ((low - margin) / screen_size).clamp(Vector2.ZERO, Vector2.ONE)
        var b: Vector2 = ((high + margin) / screen_size).clamp(Vector2.ZERO, Vector2.ONE)
        bounds = Vector4(a.x, a.y, b.x, b.y)
    _screen_material.set_shader_parameter("nexus_exhibit_bounds", bounds)


func _sync_camera(source_camera: Camera3D) -> bool:
    var target_size: Vector2 = size
    if target_size.x < 32.0 or target_size.y < 32.0:
        return false
    # Keep one ID target per rendering viewport, rather than one per actor.
    # Mirror IRIS: sample one ID texel per final displayed viewport pixel.
    # The previous 921600-pixel cap produced a different sampling footprint.
    var desired := Vector2i(maxi(32, roundi(target_size.x)),
        maxi(32, roundi(target_size.y)))
    var dirty: bool = false
    if id_viewport.size != desired:
        id_viewport.size = desired
        (ink.material as ShaderMaterial).set_shader_parameter("mesh_id_texel",
            Vector2(1.0 / float(desired.x), 1.0 / float(desired.y)))
        if _screen_material != null:
            _screen_material.set_shader_parameter("mesh_id_texel", Vector2(
                1.0 / float(desired.x), 1.0 / float(desired.y)))
        dirty = true
    # 位置だけが変わるコマに、投影条件を再設定しない。
    var camera_pose := source_camera.global_transform
    if _last_camera != camera_pose:
        _last_camera = camera_pose
        id_camera.global_transform = camera_pose
        dirty = true
    if _last_camera_fov != source_camera.fov or (
            _last_camera_size != source_camera.size) or (
            _last_camera_projection != source_camera.projection) or (
            _last_camera_near != source_camera.near) or (
            _last_camera_far != source_camera.far) or (
            _last_camera_aspect != source_camera.keep_aspect) or (
            _last_camera_mask != source_camera.cull_mask):
        _last_camera_fov = source_camera.fov
        _last_camera_size = source_camera.size
        _last_camera_projection = source_camera.projection
        _last_camera_near = source_camera.near
        _last_camera_far = source_camera.far
        _last_camera_aspect = source_camera.keep_aspect
        _last_camera_mask = source_camera.cull_mask
        id_camera.projection = source_camera.projection
        id_camera.fov = source_camera.fov
        id_camera.size = source_camera.size
        id_camera.near = source_camera.near
        id_camera.far = source_camera.far
        id_camera.keep_aspect = source_camera.keep_aspect
        # ID clones live in a separate World3D and always use layer one.
        # Do not inherit arbitrary per-effect source render masks: the
        # originals have already been checked for visibility/culling.
        id_camera.cull_mask = 1
        dirty = true
    # Bittaran's camera shake uses projection offsets, not a node transform.
    # Mirror both independently: a stationary global_transform must not
    # leave the visible-ID pass at its pre-shake projection for even one frame.
    # Also clears stale shake offsets when returning to NEXUS/BASE.
    if id_camera.h_offset != source_camera.h_offset or (
            id_camera.v_offset != source_camera.v_offset):
        id_camera.h_offset = source_camera.h_offset
        id_camera.v_offset = source_camera.v_offset
        dirty = true
    return dirty


static func _is_visual_part(node: Node) -> bool:
    # NEXUS explicitly marks opaque physical geometry only, including
    # architectural beams and generated castings previously excluded by name.
    # No inheritance: emitters, door leaves, UI and FX keep existing exclusions.
    if bool(node.get_meta("sera_nexus_physical_ink", false)):
        return true
    var cursor: Node = node
    while cursor != null:
        # NEXUS-only GPU SERA silhouette: omit tagged display meshes from
        # the shared ID pass, but continue drawing the room and all other
        # Viewports. Do not use sera_no_view_edges, which also affects shading.
        if bool(cursor.get_meta("sera_skip_common_id_outline", false)) or (
                bool(cursor.get_meta("sera_no_view_edges", false))) or (
                bool(cursor.get_meta("FX_NO_OUTLINE", false))):
            return false
        var label: String = str(cursor.name).to_lower()
        for blocked in ["viewedges", "seraedgeink", "afterimage", "ghost",
                "projectile", "laser", "beam", "trail", "slash", "spark",
                "smoke", "flame", "glow", "flash", "shockwave", "particle",
                "exhaust", "effect", "radiance", "debris", "blast",
                "gridplate", "floor", "backdrop", "sky", "ground",
                "collision", "trigger", "debug"]:
            if label.contains(blocked):
                return false
        cursor = cursor.get_parent()
    return true


static func _is_nexus_exhibit(node: Node) -> bool:
    var cursor: Node = node
    while cursor != null:
        if bool(cursor.get_meta("sera_nexus_exhibit_selection", false)):
            return true
        cursor = cursor.get_parent()
    return false


static func _is_nexus_contact_mesh(node: Node) -> bool:
    var cursor: Node = node
    while cursor != null:
        if bool(cursor.get_meta("sera_nexus_id_contact_only", false)):
            return true
        cursor = cursor.get_parent()
    return false


static func _outline_role(node: Node) -> int:
    # Live equipment viewers are a separate render class (G=6), including
    # any SeraRig descendants that otherwise carry their own actor tag.
    # Do this before checking per-mesh roles so preview ink is consistent.
    var preview_cursor: Node = node
    while preview_cursor != null:
        if str(preview_cursor.get_meta(
                "sera_graphics_outline_category", "")) == "part":
            return 6
        preview_cursor = preview_cursor.get_parent()
    var cursor: Node = node
    while cursor != null:
        var tag: String = str(cursor.get_meta("sera_outline_role", ""))
        match tag:
            "actor": return 1
            "facility": return 2
            "clutter": return 3
            "grid", "nexus_background": return 4
            "crate": return 5
            "part": return 6
        # The displayed/active SERA inherits a NEXUS/BASE facility root.
        # Its closer character category MUST take priority over that root,
        # otherwise the player becomes a role-2 facility (and gains convex).
        if str(cursor.get_meta("sera_graphics_outline_category", "")) == (
                "character"):
            return 1
        cursor = cursor.get_parent()
    return 1


static func _solid_material(part: GeometryInstance3D) -> bool:
    var material: Material = part.material_override
    if material is BaseMaterial3D:
        var solid: BaseMaterial3D = material as BaseMaterial3D
        return solid.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED and (
            solid.blend_mode != BaseMaterial3D.BLEND_MODE_ADD) and (
            not solid.no_depth_test) and solid.albedo_color.a >= 0.999
    if material is ShaderMaterial:
        var shader: Shader = (material as ShaderMaterial).shader
        if shader == null:
            return false
        var code: String = shader.code
        return not (code.contains("ALPHA") or code.contains("blend_add") or (
            code.contains("depth_test_disabled")))
    return material == null


static func _eligible(node: Node3D) -> bool:
    if not _is_visual_part(node):
        return false
    if node is MeshInstance3D:
        var mesh: MeshInstance3D = node as MeshInstance3D
        return mesh.mesh != null and not (mesh.mesh is QuadMesh) and (
            not (mesh.mesh is PlaneMesh)) and _solid_material(mesh)
    if node is MultiMeshInstance3D:
        var batch: MultiMeshInstance3D = node as MultiMeshInstance3D
        return batch.multimesh != null and batch.multimesh.mesh != null and (
            _solid_material(batch))
    return false


static func _background_occluder(node: Node3D) -> bool:
    # Floor and ground should occlude IDs behind them, but should NOT have
    # a thick black border. They receive ID=0 (same as background).
    if not (node is MeshInstance3D) and not (node is MultiMeshInstance3D):
        return false
    if not _solid_material(node as GeometryInstance3D):
        return false
    if bool(node.get_meta("sera_outline_occluder_only", false)):
        return true
    var cursor: Node = node
    while cursor != null:
        var label: String = str(cursor.name).to_lower()
        for blocked in ["particle", "smoke", "flame", "glow", "flash",
                "laser", "beam", "trail", "effect", "projectile"]:
            if label.contains(blocked):
                return false
        for background in ["gridplate", "backdrop", "ground", "floor"]:
            if label.contains(background):
                return true
        cursor = cursor.get_parent()
    return false


func _allocate_ids(count: int, actor_priority: bool = false) -> int:
    var max_id: int = (MAX_IDENTIFIED_MESHES if actor_priority else
        MAX_IDENTIFIED_MESHES - ACTOR_ID_RESERVE)
    # Reuse freed contiguous blocks on layout regeneration/equipment changes.
    # Otherwise 4095 can be exhausted even when only a few meshes are alive.
    for i in range(_free_ranges.size()):
        var block: Dictionary = _free_ranges[i]
        # Do not recycle a character-reserved range for scenery.
        var available: int = mini(int(block["count"]),
            maxi(0, max_id - int(block["first"]) + 1))
        if available < count:
            continue
        var first: int = int(block["first"])
        if int(block["count"]) == count:
            _free_ranges.remove_at(i)
        else:
            block["first"] = first + count
            block["count"] = int(block["count"]) - count
            _free_ranges[i] = block
        return first
    if _next_id + count - 1 > max_id:
        return -1
    var first_new: int = _next_id
    _next_id += count
    return first_new


# Unique RGB ID for each visible NEXUS SERA mesh. Recycle IDs on swaps.
# Allocation is independent of the red-only room/architecture IDs.
func _contact_id_for(key: int) -> int:
    if _contact_ids.has(key):
        return int(_contact_ids[key])
    var contact_id: int = 0
    if not _free_contact_ids.is_empty():
        contact_id = _free_contact_ids.pop_back()
    elif _next_contact_id <= NEXUS_CONTACT_PALETTE_COUNT:
        contact_id = _next_contact_id
        _next_contact_id += 1
    if contact_id > 0:
        _contact_ids[key] = contact_id
    return contact_id


func _release_contact_id(key: int) -> void:
    if not _contact_ids.has(key):
        return
    _free_contact_ids.append(int(_contact_ids[key]))
    _contact_ids.erase(key)


func _range_less(a: Dictionary, b: Dictionary) -> bool:
    return int(a["first"]) < int(b["first"])


func _release_ids(record: Dictionary) -> void:
    if record.is_empty():
        return
    var released: Dictionary = {
        "first": int(record["first"]), "count": int(record["count"])
    }
    if int(released["count"]) > 0:
        _free_ranges.append(released)
    _free_ranges.sort_custom(_range_less)
    var packed: Array[Dictionary] = []
    for block in _free_ranges:
        if not packed.is_empty() and int(packed.back()["first"]) + (
                int(packed.back()["count"])) == int(block["first"]):
            var last: Dictionary = packed.pop_back()
            last["count"] = int(last["count"]) + int(block["count"])
            packed.append(last)
        else:
            packed.append(block)
    _free_ranges = packed


func _restore_culled_ids() -> void:
    for node: MeshInstance3D in _culled_ids.values():
        if is_instance_valid(node):
            node.layers = 1
    _culled_ids.clear()


func _rescan() -> bool:
    _restore_culled_ids()
    _rigid_ids.clear()
    var desired: Dictionary = {}
    _recheck_visibility = true
    _player_source_keys.clear()
    _has_contact_source = false
    _nexus_exhibit_keys.clear()
    _nexus_exhibit_bounds_dirty = true
    var expired: Array[int] = []
    for owner_id in _root_refs.keys():
        var ref: WeakRef = _root_refs[owner_id]
        var root: Node3D = ref.get_ref() as Node3D
        if not is_instance_valid(root) or not root.is_inside_tree():
            expired.append(owner_id)
            continue
        # 登録元が独自に面を抜く場合も、番号の割当・奥行き・合成は全機体で共有。
        var surface: Variant = root.get_meta(&"sera_id_surface") if root.has_meta(&"sera_id_surface") else null
        if surface != null and not _graphics_outline_allowed(root):
            continue
        var pending: Array[Node] = [root]
        while not pending.is_empty():
            var node: Node = pending.pop_back()
            if surface != null and bool(node.get_meta(&"sera_no_view_edges", false)):
                continue
            if _nexus_room_budget and bool(node.get_meta("sera_generated_live_edge", false)) and (
                    bool(node.get_meta("sera_skip_common_id_outline", false))):
                continue
            # 重機の専用描画では、対象外の節に対する親の名前・役割・材質の照合を省く。
            # 子の走査は続ける。非描画の関節の下にも装甲がある。
            if node is Node3D and not node.has_meta(&"sera_welded") and (
                    surface == null or (node is GeometryInstance3D and surface.accepts(node))):
                var part: Node3D = node as Node3D
                var skip_ink: bool = bool(
                    part.get_meta("sera_outline_occluder_only", false))
                var valid_geometry: bool = _eligible(part) and not skip_ink
                var contact_geometry: bool = (_nexus_sera_contact_mode and
                    _is_nexus_contact_mesh(part))
                # Interaction outline is independent of ordinary black ink.
                var exhibit: bool = _shared_scene_mode and _nexus_room_budget and (
                    valid_geometry and _is_nexus_exhibit(part))
                var eligible: bool = (valid_geometry and
                    (_graphics_outline_allowed(part) or exhibit))
                # Even with character ink OFF, its solid meshes still occlude
                # room IDs. Otherwise NEXUS edges draw through the character.
                # Some real lamp glass lives below FX_NO_OUTLINE nodes.
                # It is physically opaque, so keep it in the ID depth pass
                # as ROLE 7 even though its VFX subtree is not outlined.
                var protect_emission: bool = (_shared_scene_mode and
                    bool(part.get_meta(
                        "sera_outline_emissive_protect", false)) and
                    part is GeometryInstance3D and
                    _solid_material(part as GeometryInstance3D))
                var occluding: bool = (not eligible and (
                    _background_occluder(part) or valid_geometry or
                    protect_emission))
                # Non-emissive FX and floor remain excluded/ID0; the
                # protected lamps keep their actual depth without black ink.
                if eligible or occluding:
                    desired[node.get_instance_id()] = {
                        "node": part, "occluder": occluding,
                        "protected_emission": protect_emission,
                        "contact": eligible and contact_geometry,
                        "nexus_exhibit": exhibit
                    }
                    if surface != null:
                        desired[node.get_instance_id()]["surface"] = surface
                    if exhibit:
                        _nexus_exhibit_keys[node.get_instance_id()] = true
            for child in node.get_children():
                if child is Node3D and child.name != "ViewEdges" and (
                        child.name != "SeraEdgeInk"):
                    pending.append(child)
    for key in expired:
        _root_refs.erase(key)
    var dirty: bool = false
    for key in _copies.keys():
        if desired.has(key):
            continue
        var old: Node3D = _copies[key] as Node3D
        if is_instance_valid(old):
            old.queue_free()
        _stop_watching(key)
        _copies.erase(key)
        _source_refs.erase(key)
        _styled_sources.erase(key)
        _pose_stamps.erase(key)
        _release_contact_id(key)
        if _id_allocations.has(key):
            _release_ids(_id_allocations[key])
            _id_allocations.erase(key)
        dirty = true
    # Character copies receive IDs first even when room geometry is much
    # denser than the RGB12 palette. Existing copies retain their IDs.
    var actor_keys: Array = []
    var other_keys: Array = []
    for candidate_key in desired.keys():
        var candidate: Node3D = desired[candidate_key]["node"] as Node3D
        if _base_scene != null and not _combat_scene_mode and not _nexus_room_budget and not _has_contact_source:
            _has_contact_source = _is_player_source(candidate_key, candidate)
        var candidate_role: int = _outline_role(candidate)
        if _shared_scene_mode and candidate_role in [1, 5, 6]:
            actor_keys.append(candidate_key)
        else:
            other_keys.append(candidate_key)
    _only_actors = true
    for key in desired:
        if _only_actors and (bool(desired[key]["protected_emission"]) or not bool(desired[key]["occluder"]) and (
                not _outline_role(desired[key]["node"]) in [1, 6] or bool((desired[key]["node"] as Node).get_meta("sera_outline_instanced_roles", false)))):
            _only_actors = false
    for key in actor_keys + other_keys:
        if _copies.has(key):
            continue
        var entry: Dictionary = desired[key]
        var is_occluder: bool = bool(entry["occluder"])
        var is_protected_emission: bool = bool(
            entry.get("protected_emission", false))
        var is_contact: bool = bool(entry.get("contact", false))
        var source: Node3D = entry["node"] as Node3D
        var instance_count: int = 1
        if source is MultiMeshInstance3D:
            var mesh_batch: MultiMesh = (source as MultiMeshInstance3D).multimesh
            instance_count = mesh_batch.instance_count if mesh_batch != null else 1
        elif source.has_meta(&"sera_id_parts"):
            instance_count = int(source.get_meta(&"sera_id_parts"))    # 1枚にまとめた部品は、部品の数だけ番号を取る
        # Preserve one ID draw call per MultiMesh with per-instance red
        # palette indices where possible. Seven repeating IRIS IDs do NOT
        # guarantee contact seams between every neighboring instance.
        # On logical allocation exhaustion, retain the batch as one ID.
        var per_instance_id: bool = false
        var identification: int = 0
        var allocation_count: int = 0
        var actor_priority: bool = _shared_scene_mode and (
            _outline_role(source) in [1, 5, 6])
        if _shared_scene_mode and not is_occluder:
            allocation_count = instance_count if instance_count > 1 else 1
            identification = _allocate_ids(allocation_count, actor_priority)
            if identification >= 0:
                per_instance_id = instance_count > 1
            else:
                allocation_count = 1
                identification = _allocate_ids(1, actor_priority)
                if identification < 0:
                    if not actor_priority:
                        continue
                    # NEXUSと装備の画面は、着ていない機体の部品も番号を使うので、機体が増えると足りなくなる。
                    # 機体の部品は線を消さず、先頭から順に番号を共用する（同じ番号の部品が隣り合った時だけ、継ぎ目の線が出ない）
                    allocation_count = 0
                    _shared_id = _shared_id % MAX_IDENTIFIED_MESHES + 1
                    identification = _shared_id
            if source.has_meta(&"sera_outline_group"):
                # 動く継ぎ目でも1枚に見せる部品は、同じ番号にして間の線を引かない
                var group: String = source.get_meta(&"sera_outline_group")
                if _id_allocations.has(_group_lead.get(group, 0)):
                    identification = int(_id_allocations[_group_lead[group]]["first"])
                else:
                    _group_lead[group] = key
        elif is_contact:
            identification = _contact_id_for(key)
            if identification <= 0:
                continue
        elif not is_occluder:
            allocation_count = instance_count if instance_count > 1 else 1
            identification = _allocate_ids(allocation_count)
            if identification >= 0:
                per_instance_id = instance_count > 1
            else:
                allocation_count = 1
                identification = _allocate_ids(1)
                if identification < 0:
                    continue
        var clone: GeometryInstance3D = null
        if source is MeshInstance3D:
            var mesh_copy := MeshInstance3D.new()
            var source_mesh := source as MeshInstance3D
            # 重機の複数面を結合し直すと元の距離別LODが落ちる。
            mesh_copy.mesh = source_mesh.mesh if entry.has("surface") else _id_mesh(source_mesh.mesh)
            _seen_meshes[key] = source_mesh.mesh
            if bool(source_mesh.get_meta("sera_outline_share_skin", false)):
                var skeleton := source_mesh.get_node_or_null(source_mesh.skeleton) as Skeleton3D
                if skeleton != null and source_mesh.skin != null:
                    # Resolve the original pose from the sibling ID viewport.
                    mesh_copy.skin = source_mesh.skin
                    mesh_copy.skeleton = skeleton.get_path()
            clone = mesh_copy
        elif source is MultiMeshInstance3D:
            var batch_copy := MultiMeshInstance3D.new()
            batch_copy.multimesh = (source as MultiMeshInstance3D).multimesh
            clone = batch_copy
        if clone == null:
            if is_contact:
                _release_contact_id(key)
            if allocation_count > 0:
                _release_ids({"first": identification, "count": allocation_count})
            continue
        if allocation_count > 0:
            _id_allocations[key] = {
                "first": identification, "count": allocation_count
            }
        # EXACT IRIS per-mesh encoding: (index + 1) / 8 in the red
        # channel, with green/blue zero. Background occluders use zero.
        # Repeating the seven-value palette makes every scene mesh visible
        # but can omit seams when adjacent objects share the same red ID.
        var red_id: float = 0.0
        if not is_occluder:
            red_id = float(((identification - 1) % IRIS_PALETTE_COUNT) + 1) / 8.0
        var closed: bool = bool((source as GeometryInstance3D).get_meta(
            "sera_single_sided", false))
        var mat := ShaderMaterial.new()
        if _shared_scene_mode:
            var exhibit: bool = bool(entry.get("nexus_exhibit", false))
            var role: int = 1 if exhibit else _outline_role(source)
            var player_tag := 1.0 / 32.0 if exhibit else 0.0
            if role == 1 and not exhibit:
                var ancestor: Node = source
                while ancestor != null:
                    if ancestor.has_meta("sera_player_outline"):
                        player_tag = 1.0 / 32.0
                        break
                    ancestor = ancestor.get_parent()
            if is_occluder:
                # ID role 7 protects luminous solid cores from the 3px
                # facility outer stroke; other occluders remain zero-ID
                # depth-only, as before. No second visible ID pass.
                mat.shader = SHARED_ID_CLOSED if closed else SHARED_ID_OPEN
                mat.set_shader_parameter("encoded_id", (
                    Vector3(0.0, 7.0 / 8.0, 0.0) if is_protected_emission
                    else Vector3.ZERO))
            elif source is MultiMeshInstance3D:
                mat.shader = SHARED_MULTI_CLOSED if closed else SHARED_MULTI_OPEN
                mat.set_shader_parameter("mesh_id_base", identification)
                # Full allocation: a unique ID per instance. Fallback: one
                # reserved ID for the whole batch, NEVER an unallocated range.
                mat.set_shader_parameter("use_instance_ids", per_instance_id)
                mat.set_shader_parameter("role_code", role)
                mat.set_shader_parameter("player_tag", player_tag)
                mat.set_shader_parameter("use_instance_roles", bool(
                    source.get_meta("sera_outline_instanced_roles", false)))
            elif source.has_meta(&"sera_id_parts"):
                mat = source.get_meta(&"sera_id_paint", mat)    # 機体1体を1枚で描く形は、関節の表を書く材質を自分で持つ
                if mat.shader == null:
                    mat.shader = SHARED_ID_PARTS
                mat.set_shader_parameter("mesh_id_base", identification)
                mat.set_shader_parameter("use_part_ids", per_instance_id or instance_count == 1)
                mat.set_shader_parameter("role_code", role)
                mat.set_shader_parameter("player_tag", player_tag)
            else:
                mat.shader = SHARED_ID_CLOSED if closed else SHARED_ID_OPEN
                # An odd stride permutes all 4096 IDs and separates adjacent codes.
                var code := (identification * 1733) % 4096
                mat.set_shader_parameter("encoded_id", Vector3(
                    float(code % 64) / 63.0, float(role) / 8.0 + player_tag,
                    float(int(code / 64)) / 63.0))
        elif is_occluder and _nexus_sera_contact_mode:
            # NEXUS depth-only floor panels must be distinguishable from the
            # empty backdrop, otherwise the exterior SERA dilation draws
            # through them. B=1 is reserved outside normal room/SERA IDs.
            mat.shader = NEXUS_CONTACT_CLOSED if closed else NEXUS_CONTACT_OPEN
            mat.set_shader_parameter("contact_id", Vector3(0.0, 0.0, 1.0))
        elif is_contact:
            mat.shader = NEXUS_CONTACT_CLOSED if closed else NEXUS_CONTACT_OPEN
            var digit: int = identification - 1
            mat.set_shader_parameter("contact_id", Vector3(
                float(digit % 7 + 1) / 8.0,
                float(int(digit / 7) % 7 + 1) / 8.0,
                float(int(digit / 49) % 7 + 1) / 8.0))
        elif per_instance_id:
            mat.shader = MULTI_ID_CLOSED if closed else MULTI_ID_OPEN
            mat.set_shader_parameter("mesh_id_base", identification)
        else:
            mat.shader = ID_CLOSED if closed else ID_OPEN
            mat.set_shader_parameter("mesh_id", red_id)
        clone.material_override = mat
        if _shared_scene_mode and entry.has("surface"):
            clone.set_meta(&"sera_id_surface", entry["surface"].new(source, clone, is_occluder))
        clone.name = "VisibleID_%d" % identification
        clone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        # This clone receives the already-interpolated source render pose.
        # A second physics interpolation in its separate World3D would lag.
        clone.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
        clone.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
        clone.layers = 1
        id_viewport.add_child(clone)
        _copies[key] = clone
        _source_refs[key] = weakref(source)
        source.visibility_changed.connect(_note_visibility_change.bind(key))
        if _shared_scene_mode and not is_occluder:
            _styled_sources[key] = true
        dirty = true
    # Facility/building hard corners: convex + concave 1px. Small clutter:
    # convex-only 1px. Actors, bosses, CRATE and part previews: neither.
    # Reuse the exact RGB-ID sources and role-filtered MultiMesh batches.
    if is_instance_valid(_convex_ink):
        _convex_ink.call("sync_sources", desired, _active_scene_profile(),
            id_viewport.get_texture(), _output_px_per_id_pixel)
    _rebuild_sync_groups()
    return dirty


func _rebuild_sync_groups() -> void:
    _sync_groups.clear()
    _ungrouped_sync_keys.clear()
    for key in _copies:
        var ref: WeakRef = _source_refs.get(key) as WeakRef
        var source: Node3D = ref.get_ref() as Node3D if ref != null else null
        var cursor: Node3D = source
        while is_instance_valid(cursor):
            if bool(cursor.get_meta("sera_id_static_group", false)) or bool(cursor.get_meta("sera_id_visibility_group", false)):
                break
            cursor = cursor.get_parent() as Node3D
        if not is_instance_valid(cursor) or _combat_scene_mode:
            _ungrouped_sync_keys.append(key)
            continue
        var group_id: int = cursor.get_instance_id()
        if not _sync_groups.has(group_id):
            _sync_groups[group_id] = {"root":weakref(cursor), "keys":[],
                "static":bool(cursor.get_meta("sera_id_static_group",false)),
                "initialized":false, "visible":false, "pose":Transform3D.IDENTITY}
        (_sync_groups[group_id]["keys"] as Array).append(key)

# An ID copy is one flat colour, so a mesh split by material can be drawn in a
# single call. Positions and winding stay as authored. Combat only: BASE and
# NEXUS keep their own meshes. Skinned and morphing meshes also do.
func _id_mesh(source: Mesh) -> Mesh:
    var parts := source as ArrayMesh
    if parts != null and parts.has_meta(&"sera_id_mesh"):
        return parts.get_meta(&"sera_id_mesh")
    if not _combat_scene_mode or parts == null or parts.get_surface_count() < 2 \
            or parts.get_blend_shape_count() > 0:
        return source
    var points := PackedVector3Array()
    var order := PackedInt32Array()
    for surface in parts.get_surface_count():
        if parts.surface_get_primitive_type(surface) != Mesh.PRIMITIVE_TRIANGLES \
                or parts.surface_get_format(surface) & Mesh.ARRAY_FORMAT_BONES:
            return source
        var arrays := parts.surface_get_arrays(surface)
        var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
        var first := points.size()
        points.append_array(vertices)
        if arrays[Mesh.ARRAY_INDEX] == null:
            for i in vertices.size():
                order.append(first + i)
        else:
            for i: int in arrays[Mesh.ARRAY_INDEX]:
                order.append(first + i)
    var whole: Array = []
    whole.resize(Mesh.ARRAY_MAX)
    whole[Mesh.ARRAY_VERTEX] = points
    whole[Mesh.ARRAY_INDEX] = order
    var merged := ArrayMesh.new()
    merged.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, whole)
    parts.set_meta(&"sera_id_mesh", merged)
    return merged


func _note_visibility_change(key: int) -> void:
    _visibility_changed_keys[key] = true


func _stop_watching(key: int) -> void:
    _visible_combat_keys = []
    _drawn_keys.erase(key)
    _visibility_changed_keys.erase(key)
    _combat_records.erase(key)
    _seen_meshes.erase(key)
    var ref: WeakRef = _source_refs.get(key) as WeakRef
    var source: Node3D = ref.get_ref() as Node3D if ref != null else null
    if is_instance_valid(source):
        var watcher := _note_visibility_change.bind(key)
        if source.visibility_changed.is_connected(watcher):
            source.visibility_changed.disconnect(watcher)


func _combat_keys_to_sync() -> Array:
    if _recheck_visibility:
        _recheck_visibility = false
        _combat_records.clear()
        _drawn_keys.clear()
        _visible_combat_keys = []
        _visibility_changed_keys.clear()
        return _copies.keys()
    if _visibility_changed_keys.is_empty():
        if _visible_combat_keys.size() != _drawn_keys.size():
            _visible_combat_keys = _drawn_keys.keys()
        return _visible_combat_keys
    # 同数で別の部品に入れ替わることもある。次回は確定後の一覧を取る。
    _visible_combat_keys = []
    var keys: Array = _drawn_keys.keys()
    for key in _visibility_changed_keys:
        if not _drawn_keys.has(key) and _copies.has(key):
            keys.append(key)
    _visibility_changed_keys.clear()
    return keys


func _keys_to_sync() -> Array:
    # Registration/rescan visits all meshes. The existing visibility_changed
    # signal wakes hidden equipment before its first visible ID render.
    if _combat_scene_mode or _nexus_room_budget:
        return _combat_keys_to_sync()
    var keys: Array = _ungrouped_sync_keys.duplicate()
    for group_id in _sync_groups:
        var group: Dictionary = _sync_groups[group_id]
        var root: Node3D = (group["root"] as WeakRef).get_ref() as Node3D
        if not is_instance_valid(root):
            keys.append_array(group["keys"])
            _scan_dirty = true
            continue
        var shown: bool = root.is_visible_in_tree()
        var pose: Transform3D = root.global_transform
        var changed: bool = not bool(group["initialized"]) or shown != bool(group["visible"]) or pose != group["pose"]
        if changed or (shown and not bool(group["static"])):
            keys.append_array(group["keys"])
        group["initialized"] = true
        group["visible"] = shown
        group["pose"] = pose
    return keys


# Resolve the same world-space render transform as the visible model.
# Player/target roots advance at physics cadence, but child armor, joints
# and equipment animate each _process. Sampling each child through its own
# physics history can interpolate render-frequency animation a second time.
# Instead interpolate the nearest physics-driven ANCHOR once, then apply
# the complete current-frame local pose of every descendant relative to
# that anchor. This is the same rule for SERA and the training target.
func _visible_combat_pose(source: Node3D) -> Transform3D:
    var frame: int = Engine.get_process_frames()
    if _combat_anchor_pose_frame != frame:
        _combat_anchor_pose_frame = frame
        _combat_anchor_pose_cache.clear()
        _combat_anchor_of.clear()
    var anchor: Node3D = source
    while is_instance_valid(anchor):
        if anchor.physics_interpolation_mode == (
                Node.PHYSICS_INTERPOLATION_MODE_ON):
            var key: int = anchor.get_instance_id()
            var anchor_pose: Transform3D
            if _combat_anchor_pose_cache.has(key):
                anchor_pose = _combat_anchor_pose_cache[key]
            else:
                anchor_pose = anchor.get_global_transform_interpolated()
                _combat_anchor_pose_cache[key] = anchor_pose
            var relative_pose: Transform3D = (
                anchor.global_transform.affine_inverse() *
                source.global_transform)
            return anchor_pose * relative_pose
        anchor = anchor.get_parent() as Node3D
    # An entirely render-updated hierarchy has no physics interpolation.
    return source.global_transform


## 親から上をたどって見つかる、補間の基準。同じ関節に付いた部品は答えが同じなので、1コマに1回だけたどる。
func _combat_anchor(parent: Node) -> Array:
    var key: int = parent.get_instance_id()
    var known: Variant = _combat_anchor_of.get(key)
    if known != null:
        return known
    var found: Array = []
    var anchor := parent as Node3D
    if is_instance_valid(anchor):
        if anchor.physics_interpolation_mode == Node.PHYSICS_INTERPOLATION_MODE_ON:
            found = [anchor.get_global_transform_interpolated(), anchor.global_transform.affine_inverse()]
        elif anchor.get_parent() != null:
            found = _combat_anchor(anchor.get_parent())
    _combat_anchor_of[key] = found
    return found


## 戦闘の間の _sync_copies。することは同じで、部品ごとに毎コマ調べ直していた物を控えておく。
func _sync_combat_copies() -> bool:
    var dirty: bool = false
    var frame: int = Engine.get_process_frames()
    if _combat_anchor_pose_frame != frame:
        _combat_anchor_pose_frame = frame
        _combat_anchor_pose_cache.clear()
        _combat_anchor_of.clear()
    var direct_pose := not get_tree().physics_interpolation
    for key in _combat_keys_to_sync():
        var record: Array = _combat_records.get(key, _NO_COMBAT_RECORD)
        if record.is_empty():
            var ref: WeakRef = _source_refs.get(key) as WeakRef
            var from := ref.get_ref() as Node3D if ref != null else null
            var to := _copies[key] as Node3D
            if not is_instance_valid(from):
                if is_instance_valid(to):
                    to.visible = false
                _scan_dirty = true
                continue
            if not is_instance_valid(to):
                continue
            record = [from, to, to.global_transform, (from as GeometryInstance3D).get_aabb(),
                from is MeshInstance3D and to is MeshInstance3D, _is_player_source(key, from),
                _styled_sources.has(key), from.has_meta(&"sera_id_live_box"),
                to.get_meta(&"sera_id_surface") if to.has_meta(&"sera_id_surface") else null]
            _combat_records[key] = record
        if not is_instance_valid(record[0]):
            _combat_records.erase(key)
            if is_instance_valid(record[1]):
                (record[1] as Node3D).visible = false
            _scan_dirty = true
            continue
        if not is_instance_valid(record[1]):
            _combat_records.erase(key)
            continue
        var source: Node3D = record[0]
        var clone: Node3D = record[1]
        var in_tree_view: bool = source.is_visible_in_tree()
        var show_id: bool = in_tree_view and (record[8] == null or record[8].sync(source, clone))
        var visibility_changed: bool = clone.visible != show_id
        if visibility_changed:
            clone.visible = show_id
            dirty = true
        if not in_tree_view:
            _drawn_keys.erase(key)
            continue
        if not _drawn_keys.has(key):
            _drawn_keys[key] = true
        # レイヤー・距離だけの変更では visibility_changed が来ない。復帰を次のコマも見る。
        if not show_id:
            continue
        var pose: Transform3D
        if direct_pose and (_dense_ink or record[8] != null):
            pose = source.global_transform
        elif source.physics_interpolation_mode == Node.PHYSICS_INTERPOLATION_MODE_ON:
            pose = source.get_global_transform_interpolated() * (source.global_transform.affine_inverse() * source.global_transform)
        else:
            var parent: Node = source.get_parent()
            var known: Variant = _combat_anchor_of.get(parent.get_instance_id())
            var anchor: Array = _combat_anchor(parent) if known == null else known
            pose = source.global_transform if anchor.is_empty() else (anchor[0] as Transform3D) * ((anchor[1] as Transform3D) * source.global_transform)
        var transform_changed: bool = record[2] != pose
        if transform_changed:
            record[2] = pose
            clone.global_transform = pose
            dirty = true
        if (visibility_changed or transform_changed) and source.has_meta(&"sera_cinema_rigid_id") \
                and source.get_meta(&"sera_cinema_rigid_id") and clone is MeshInstance3D:
            clone.force_update_transform()
            RenderingServer.instance_set_transform((clone as MeshInstance3D).get_instance(), pose)
        if record[4]:
            var original: MeshInstance3D = record[0]
            if _seen_meshes.get(key) != original.mesh:
                _seen_meshes[key] = original.mesh
                (clone as MeshInstance3D).mesh = original.mesh if record[8] != null else _id_mesh(original.mesh)
                record[3] = original.get_aabb()
                dirty = true
            if record[7]:
                # 頂点が動く部品は境界が同じでも描画の更新を続ける。
                var live_box := original.custom_aabb
                record[3] = live_box
                if (clone as MeshInstance3D).custom_aabb != live_box:
                    (clone as MeshInstance3D).custom_aabb = live_box
                dirty = true
            if original.has_meta(&"sera_outline_skin_pose_stamp") or original.has_meta(&"sera_outline_sync_morph") or clone.has_meta(&"sera_wr05_skin_proxy"):
                dirty = _sync_soft_copy(original, clone as MeshInstance3D) or dirty
        else:
            record[3] = (source as GeometryInstance3D).get_aabb()
            dirty = _sync_batch_copy(key, source, clone) or dirty
    return dirty


func _sync_batch_copy(key: int, source: Node3D, clone: Node3D) -> bool:
    var dirty: bool = false
    if _shared_scene_mode and source is MultiMeshInstance3D:
        # MultiMesh is shared with the opaque source; in-place animated
        # instance transforms do not change the resource identity.
        var parent_node: Node = source.get_parent()
        var stamp: int = int(parent_node.get_meta(
            "sera_outline_pose_stamp", 0)) if parent_node != null else 0
        if stamp != int(_pose_stamps.get(key, -1)):
            _pose_stamps[key] = stamp
            dirty = true
    if source is MultiMeshInstance3D and clone is MultiMeshInstance3D and (clone as MultiMeshInstance3D).multimesh != (
            source as MultiMeshInstance3D).multimesh:
        (clone as MultiMeshInstance3D).multimesh = (source as MultiMeshInstance3D).multimesh
        dirty = true
    return dirty


# WR05 binds its hand skeleton lazily when the weapon is equipped, and the
# opening hand changes its silhouette via blend shapes.
func _sync_soft_copy(original: MeshInstance3D, proxy: MeshInstance3D) -> bool:
    var dirty: bool = false
    if original.has_meta(&"sera_outline_skin_pose_stamp"):
        var hand_skeleton := original.get_node_or_null(original.skeleton) as Skeleton3D
        if hand_skeleton != null and original.skin != null:
            var hand_path := hand_skeleton.get_path()
            if proxy.skin != original.skin or proxy.skeleton != hand_path:
                proxy.skin = original.skin
                proxy.skeleton = hand_path
                dirty = true
            var hand_stamp: int = int(original.get_meta(&"sera_outline_skin_pose_stamp"))
            if hand_stamp != int(proxy.get_meta(&"sera_wr05_skin_proxy",-1)):
                proxy.set_meta(&"sera_wr05_skin_proxy",hand_stamp)
                dirty = true
    elif proxy.has_meta(&"sera_wr05_skin_proxy"):
        proxy.skin = null
        proxy.skeleton = NodePath("")
        proxy.remove_meta(&"sera_wr05_skin_proxy")
        dirty = true
    # Its ID mesh must match the actual pose, not the closed rest mesh.
    if original.get_meta(&"sera_outline_sync_morph", false):
        for morph in mini(original.get_blend_shape_count(), proxy.get_blend_shape_count()):
            var weight := original.get_blend_shape_value(morph)
            if proxy.get_blend_shape_value(morph) != weight:
                proxy.set_blend_shape_value(morph, weight)
                dirty = true
    return dirty


func _sync_copies() -> bool:
    if _combat_scene_mode:
        return _sync_combat_copies()
    var dirty: bool = false
    for key in _keys_to_sync():
        var ref: WeakRef = _source_refs.get(key) as WeakRef
        var source: Node3D = null
        if ref != null:
            source = ref.get_ref() as Node3D
        var clone: Node3D = _copies[key] as Node3D
        if not is_instance_valid(source):
            if is_instance_valid(clone):
                clone.visible = false
            _scan_dirty = true
            continue
        if not is_instance_valid(clone):
            continue
        var show_id: bool = source.is_visible_in_tree()
        var visibility_changed: bool = clone.visible != show_id
        if visibility_changed:
            clone.visible = show_id
            dirty = true
            if _nexus_exhibit_keys.has(key):
                _nexus_exhibit_bounds_dirty = true
        if _nexus_room_budget:
            if show_id:
                _drawn_keys[key] = true
            else:
                _drawn_keys.erase(key)
        # Hidden meshes cannot contribute pixels to the ID buffer. Defer
        # transform/mesh synchronization until visible again; the first
        # visible frame still updates both before rendering.
        if not show_id:
            continue
        # Combat source meshes inherit a smoothly interpolated body pose,
        # but their animated joints are already at the CURRENT render frame.
        # Recreate that composite pose without interpolating the joint twice.
        var render_transform: Transform3D = (
            _visible_combat_pose(source) if _combat_scene_mode
            else source.global_transform)
        var transform_changed: bool = clone.global_transform != render_transform
        if transform_changed:
            clone.global_transform = render_transform
            dirty = true
            if _nexus_exhibit_keys.has(key):
                _nexus_exhibit_bounds_dirty = true
        if (visibility_changed or transform_changed) and source.get_meta(
                &"sera_cinema_rigid_id", false) and clone is MeshInstance3D:
            # Cinema can reveal a previously hidden depth proxy while the
            # battle returns the scene's interpolation setting. Commit the
            # rigid instance pose as well as the Node3D pose: a default or
            # stale renderer transform can mask unrelated foreground IDs.
            clone.force_update_transform()
            RenderingServer.instance_set_transform(
                (clone as MeshInstance3D).get_instance(), render_transform)
        if _shared_scene_mode and source is MultiMeshInstance3D:
            # MultiMesh is shared with the opaque source; in-place animated
            # instance transforms do not change the resource identity.
            var parent_node: Node = source.get_parent()
            var stamp: int = int(parent_node.get_meta(
                "sera_outline_pose_stamp", 0)) if parent_node != null else 0
            if stamp != int(_pose_stamps.get(key, -1)):
                _pose_stamps[key] = stamp
                dirty = true
        if source is MeshInstance3D and clone is MeshInstance3D:
            var original := source as MeshInstance3D
            var proxy := clone as MeshInstance3D
            if _seen_meshes.get(key) != original.mesh:
                _seen_meshes[key] = original.mesh
                proxy.mesh = _id_mesh(original.mesh)
                dirty = true
                if _nexus_exhibit_keys.has(key):
                    _nexus_exhibit_bounds_dirty = true
            # WR05 binds its hand skeleton lazily when the weapon is equipped.
            if original.has_meta(&"sera_outline_skin_pose_stamp"):
                var hand_skeleton := original.get_node_or_null(original.skeleton) as Skeleton3D
                if hand_skeleton != null and original.skin != null:
                    var hand_path := hand_skeleton.get_path()
                    if proxy.skin != original.skin or proxy.skeleton != hand_path:
                        proxy.skin = original.skin
                        proxy.skeleton = hand_path
                        dirty = true
                    var hand_stamp: int = int(original.get_meta(&"sera_outline_skin_pose_stamp"))
                    if hand_stamp != int(proxy.get_meta(&"sera_wr05_skin_proxy",-1)):
                        proxy.set_meta(&"sera_wr05_skin_proxy",hand_stamp)
                        dirty = true
            elif proxy.has_meta(&"sera_wr05_skin_proxy"):
                proxy.skin = null
                proxy.skeleton = NodePath("")
                proxy.remove_meta(&"sera_wr05_skin_proxy")
                dirty = true
            # The opening hand changes its silhouette via blend shapes.
            # Its ID mesh must match the actual pose, not the closed rest mesh.
            if original.get_meta(&"sera_outline_sync_morph", false):
                for morph in mini(original.get_blend_shape_count(), proxy.get_blend_shape_count()):
                    var weight := original.get_blend_shape_value(morph)
                    if proxy.get_blend_shape_value(morph) != weight:
                        proxy.set_blend_shape_value(morph, weight)
                        dirty = true
        elif source is MultiMeshInstance3D and clone is MultiMeshInstance3D:
            if (clone as MultiMeshInstance3D).multimesh != (
                    source as MultiMeshInstance3D).multimesh:
                (clone as MultiMeshInstance3D).multimesh = (
                    source as MultiMeshInstance3D).multimesh
                dirty = true
                if _nexus_exhibit_keys.has(key):
                    _nexus_exhibit_bounds_dirty = true
    return dirty


func _clear_copies() -> void:
    _restore_culled_ids()
    _rigid_ids.clear()
    for key in _copies:
        _stop_watching(key)
    for clone in _copies.values():
        if is_instance_valid(clone):
            (clone as Node).queue_free()
    _copies.clear()
    _source_refs.clear()
    _sync_groups.clear()
    _ungrouped_sync_keys.clear()
    _styled_sources.clear()
    _drawn_keys.clear()
    _visibility_changed_keys.clear()
    _combat_records.clear()
    _player_source_keys.clear()
    _has_contact_source = false
    _seen_meshes.clear()
    _recheck_visibility = true
    _nexus_exhibit_keys.clear()
    _nexus_exhibit_bounds_dirty = true
    _pose_stamps.clear()
    if is_instance_valid(_convex_ink):
        _convex_ink.call("clear")
    _combat_anchor_pose_cache.clear()
    _combat_anchor_pose_frame = -1
    _id_allocations.clear()
    _free_ranges.clear()
    _next_id = 1
    _contact_ids.clear()
    _free_contact_ids.clear()
    _next_contact_id = 1
