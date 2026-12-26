extends Node3D
const StartupBudget = preload("res://scripts/sera_startup_budget.gd")
# v147: move exhibition SERA twice as fast (0.14 s) and finalize only after concurrent camera arrival.
# Preserve v127 kiosk/occlusion, v125 touch navigation and v124 Blockbench geometry.
const Modules = preload("res://assets/base_command_modules.gd")
const WorldMonitors = preload("res://scripts/sera_world_monitor_textures.gd")
const NexusFloorPanels = preload("res://scripts/sera_nexus_floor_panels.gd")
const NexusHandRoutedCables = preload("res://scripts/nexus_hand_routed_cables.gd")
# Fixed authored resources are immutable; only per-visit Materials and
# scene Nodes retain mutable light/filter/placement state.
static var _nexus_pixel_steel: Array[Texture2D] = []
static var _nexus_service_tread_texture: Texture2D
static var _nexus_command_walkway_texture: Texture2D
static var _nexus_deck_light_mesh: ArrayMesh
static var _nexus_deck_light_texture: Texture2D
static var _nexus_deck_light_pools: Array[Dictionary] = []
var _nexus_surface_materials: Dictionary = {}
static var _nexus_surface_shaders: Dictionary = {}
const NexusGeneratedArchitecture = preload("res://scripts/nexus_generated_architecture.gd")
const NexusComplexMachining = preload("res://scripts/nexus_complex_machining.gd")
const NexusSculptedFittings = preload("res://scripts/nexus_sculpted_fittings.gd")
const NexusDeploymentWallDock = preload("res://scripts/nexus_deployment_wall_dock.gd")
const NexusCanonicalPlacement = preload("res://scripts/nexus_canonical_placement.gd")
const NexusCameraAnglePlacement = preload("res://scripts/nexus_camera_angle_placement.gd")
const NexusPlacementStore = preload("res://scripts/sera_placement_store.gd")
const NexusBulkheadRefit = preload("res://scripts/nexus_bulkhead_refit.gd")
const NexusR6Interior = preload("res://scripts/nexus_r6_interior.gd")
const NexusRoomMotion = preload("res://scripts/nexus_room_motion.gd")
const NexusTrainingServiceModule = preload("res://scripts/nexus_training_service_module.gd")
const SeraRig = preload("res://scripts/sera_rig.gd")
const SeraViewEdges = preload("res://scripts/sera_view_edges.gd")
const SharedMaterialShading = preload("res://scripts/sera_fullbody_material_preview.gd")
const VersionIndicator = preload("res://scripts/version_indicator.gd")
const TrainingDefaults = preload("res://scripts/training_defaults.gd")
const IconAtlas = preload("res://scripts/sera_item_icons.gd")
const VespaPose = preload("res://scripts/sera_vespa_pose.gd")
const HandRules = preload("res://scripts/sera_hand_equipment_rules.gd")
const PrototypeCatalog = preload("res://scripts/sera_prototype_catalog.gd")
const LaboSkin = preload("res://scripts/sera_labo_round_skin.gd")
const EquipmentStatRows = preload("res://scripts/sera_nexus_stat_rows.gd")
const LaboStats = preload("res://scripts/sera_labo_stats.gd")
const StatUI = preload("res://scripts/sera_status_column_ui.gd")
const PreviewRim = preload("res://scripts/sera_tech_preview_frame.gd")
const CraftAffixes = preload("res://scripts/sera_craft_affixes.gd")
const PartViewer = preload("res://scripts/sera_part_preview_widget.gd")
const RotateMark = preload("res://scripts/sera_rotatable_mark.gd")
## Archive UI is native to NEXUS; model resources load only on selection.
const CONTROL_SETTINGS_FILE: String = "user://sera_settings.cfg"
const FrameRateSettings = preload("res://scripts/sera_frame_rate_settings.gd")
const GraphicsSettings = preload("res://scripts/sera_graphics_settings.gd")
const DisplayProfile = preload("res://scripts/sera_display_profile.gd")
const NexusSelectionOutline = preload("res://scripts/nexus_selection_outline.gd")
const CUSTOMIZE_BACKDROP_SHADER = preload("res://shaders/nexus_customize_radial_glow.gdshader")
const NEXUS_PREVIEW_BACKDROP_COLOR: Color = Color("#afc4d1")
# Room fallback only; keep the bright equipment-preview backdrop unchanged.
const NEXUS_ROOM_BACKDROP_COLOR: Color = Color("#0c141d")
# Immutable shader programs can survive NEXUS visits; materials remain
# scene-local because their parameters and source resources can change.
static var _nexus_lighting_shaders: Dictionary = {}
var _nexus_lighting_materials: Dictionary = {}
const RENDER_ORDER = preload("res://scripts/render_order_policy.gd")

# Widen only the NEXUS side bays, preserving the center pillar and SERA pad.
# The right-side gate remains full size; the expanded bay prevents wall clipping.
const HANGAR_SIDE_WIDEN_START: float = 2.50
const HANGAR_SIDE_WIDEN_RATIO: float = 0.40
const GATE_ORIGIN: Vector3 = Vector3(6.10, 0.80, -24.75)
const GATE_SCALE: float = 1.35
# Bring complete console bodies forward, but keep their bases within the
# bottom safe area in the portrait overview (camera z=11.60).
const SYSTEM_CONSOLE_ORIGIN: Vector3 = Vector3(-1.70, 0.0, 2.00)
const TRAINING_CONSOLE_ORIGIN: Vector3 = Vector3(1.75, 0.0, 2.00)
const SERA_STAGE_ORIGIN: Vector3 = Vector3(0.0, 0.0, -4.75)
const STAGE_PAD_TOP: float = 0.41
const STAGE_RING_Y: float = 0.312
const STAGE_RING_INNER: float = 1.58
const STAGE_RING_OUTER: float = 1.76
const STAGE_RADIAL_SEGMENTS: int = 96

var batch_data: Dictionary = {}
var _nexus_batch_roles: Dictionary = {}
var _nexus_panel_group_keys: Dictionary = {}
var _nexus_panel_group_specs: Dictionary = {}
const NEXUS_AMBIENCE_FILE: String = "user://sera_nexus_ambience.cfg"
var _ambience_value: float = 1.0
var _scenery_filter_value: float = 0.28
var _scenery_filter_slider: HSlider
var _scenery_filter_label: Label
var _ambience_active_row: int = 0
const NexusWeaponRack = preload("res://scripts/sera_nexus_weapon_rack.gd")
var _weapon_rack := NexusWeaponRack.new()
var _rack_selection_groups: Array = []
# Keep the stand on its floor anchors. In both directions, zoom before sliding.
enum RackPhase { IDLE, SLIDE_IN, ZOOM_IN, ZOOM_OUT, SLIDE_OUT }
var _rack_phase := RackPhase.IDLE
var _rack_elapsed := 0.0
var _rack_fraction := 0.0
var _nexus_id_outline: Node
var _ambience_env: Environment
var _ambience_lights: Array[Light3D] = []
var _ambience_light_base: Array[float] = []
var _ambience_materials: Array[ShaderMaterial] = []
var _ambience_floor_filter: ShaderMaterial
var _ambience_panel: Panel
var _ambience_slider: HSlider
var _ambience_label: Label
var _ambience_touch: int = -1
var _ambience_mouse: bool = false
var _ambience_dirty: bool = false
var _ambience_save_delay: float = 0.0
var _ambience_hazes: Dictionary = {}
var hud: Control
var cam: Camera3D
var outline: Control
var overview_pose: Transform3D
var overview_fov: float = 63.0
var _display_height_factor: float = 1.0
var focus_tween: Tween
var focused_target: String = ""
var in_transition: bool = false
# Protect raw-input navigation from an interrupted camera/preview tween.
var nexus_transition_elapsed: float = 0.0
const NEXUS_TRANSITION_STALL_SECONDS: float = 1.35
var back_panel: Panel
var back_arrow: Label
var explore_panel: Panel
var explore_label: Label
var focus_panel: Panel
var focus_header: Panel
var focus_title: Label
var customize_right_panel: Panel
# The equipment list is persistent; only the stats and 3D viewer switch.
# 0 = complete assembly, 1 = selected individual part.
var customize_display_mode: int = 0
const EquipmentPaintUI = preload("res://scripts/sera_equipment_paint_ui.gd")
const EquipmentPaint = preload("res://scripts/sera_equipment_paint.gd")
var equipment_paint_ui: Panel
var customize_mode_bar: Panel
var customize_mode_tabs: Array[Panel] = []
var customize_mode_labels: Array[Label] = []
var customize_fullbody_preview_frame: Control
var customize_right_header: Panel
var customize_equipment_header: Label
var customize_equipment_rows: Dictionary = {}
var customize_stats_panel: Panel
var customize_total_title: Label
var customize_stats_scroll: ScrollContainer
var customize_stats_grid: GridContainer
var customize_weapon_divider: ColorRect
var customize_weapon_first_index: int = -1
var customize_part_stats_panel: Panel
var customize_part_stats_header: Label
var customize_part_stats_name: Label
var customize_part_stats_scroll: ScrollContainer
var customize_part_stats_list: GridContainer
var customize_part_stat_cells: Array[Dictionary] = []
var customize_stat_cells: Array[Dictionary] = []
var customize_total_column_rules: Array[ColorRect] = []
var customize_part_column_rules: Array[ColorRect] = []
var customize_total_accents: Array[ColorRect] = []
var customize_part_accents: Array[ColorRect] = []
var customize_part_preview_frame: Control
var customize_single_part_preview: Control
var customize_part_preview_fullscreen_layer: Panel
var customize_part_preview_fullscreen_active: bool = false
var customize_body_rotate_cue: Control
# NEXUS-only, opt-in diagnostic for the active same-frame GPU contours.
# Unlike the removed ID-mask probe, this operates on the actual SERA mesh.
const OUTLINE_DIAGNOSTIC_MODES: Array[String] = [
    "通常 (可視ID)", "旧深度ハル", "全エッジ", "開放境界", "接合線", "深度無視",
    "対象メッシュ", "マスク表示", "ハル単独", "深度ハル強調",
    "立方体＝", "立方体≠", "全身＝", "面反転",
    "法線＋8px", "法線－8px", "深度なし全エッジ",
    "17一致", "書込停止≠17"
]
const OUTLINE_DIAGNOSTIC_EXPLAINS: Array[String] = [
    "NEXUS建築とセラを同一の可視RGB-ID深度パスで描画。外周は内1px＋外2px。",
    "青緑: 比較用の旧3D反転ハル。通常の可視ID方式とは別の診断表示。",
    "黄: 生成済みの全エッジ。視点による非表示を解除。",
    "橙: 開放境界のみ。閉じた装甲には通常ありません。",
    "紫: メッシュ同士の交差から生成した接合線のみ。",
    "青緑/橙/紫: 深度判定を外し、遮蔽を切り分けます。",
    "緑: 輪郭へ登録した表示中のメッシュを着色。",
    "橙: ステンシル書込みパスを着色。描画確認用。",
    "紫: マスクなしの反転ハル。面の破綻を確認。",
    "青緑: 平滑化反転ハル＋GPU深度遮蔽の合成を確認。",
    "立方体: 書込29に一致する部分が緑なら成功候補。",
    "立方体: 29と異なる外周が紫、中心は抜けるはず。",
    "全身: ステンシル17と一致する領域を緑で表示。",
    "橙: カリングを逆転。紫のハル単独と比較。",
    "桃: 法線＋8px。青緑の元輪郭より外に出るか確認。",
    "黄: 法線－8px。青緑の元輪郭より外に出るか確認。",
    "青緑: 診断用の全エッジを表示。深度・面向き判定なし。",
    "緑: 旧ステンシル診断。書込みONで参照17一致画素を表示。",
    "紫: 旧ステンシル診断。書込みOFFで参照17不一致画素を表示。"
]
var outline_debug_button: Panel
var outline_debug_button_text: Label
var outline_debug_panel: Panel
var outline_debug_mode_buttons: Array[Panel] = []
var outline_debug_mode_labels: Array[Label] = []
var outline_debug_mode: int = 0
var outline_debug_stats: Label
var outline_debug_hint: Label
var outline_debug_enabled: bool = false
var outline_debug_elapsed: float = 0.0
var customize_part_preview_slot: String = "head"
# One shared, depth-tested glow for only the visible mesh of the inspected slot.
# Never modify the source mesh/material or the training SeraRig.
var customize_selection_material: StandardMaterial3D
var customize_highlighted_meshes: Array[MeshInstance3D] = []
const CUSTOMIZE_SELECTION_BLINK_PERIOD_SECONDS: float = 1.0
const CUSTOMIZE_SELECTION_BLINK_ON_RATIO: float = 0.60
var customize_selection_blink_elapsed: float = 0.0
var customize_selection_blink_on: bool = true
var customize_part_picker: Control
var customize_part_picker_window: Panel
var customize_part_picker_title: Label
var customize_part_picker_scroll: ScrollContainer
# A scroll-sized control with a small pool of three-column visible cards.
# Owned UID descriptors remain in original catalog order; no hidden card trees.
var customize_part_grid: Control
var customize_part_picker_cells: Array[Dictionary] = []
var _picker_items: Array[Dictionary] = []
var _picker_equipped_uid: String = ""
var _picker_selected_model: String = ""
var _picker_selection_claimed: bool = false
const PICKER_CARD_EXTRA := 81.0
var _picker_card_width: float = 0.0
var _picker_first_index: int = -1
var _picker_end_index: int = -1
var customize_picker_touch_id: int = -1
var customize_picker_start: Vector2 = Vector2.ZERO
var customize_picker_last: Vector2 = Vector2.ZERO
var customize_picker_mouse: bool = false
var customize_part_touch_id: int = -1
var customize_part_mouse_drag: bool = false
const BODY_SLOTS = ["head", "torso", "legs", "arms", "booster"]
const NO_GRIP_ICON_PATH := "res://assets/ui/no_grip_05.png"
var _no_grip_icon: Texture2D
const NO_BOOSTER_ICON_PATH := "res://assets/ui/no_booster_connection.svg"

const EQUIPMENT_NAME_SIZE := 22
const HAND_SLOTS = ["weapon_r", "weapon_l"]
const CUSTOMIZE_SLOTS = BODY_SLOTS + HAND_SLOTS
const CUSTOMIZE_SLOT_LABELS = {
    "head": "頭部", "torso": "胴部", "legs": "脚部",
    "arms": "腕部", "booster": "ブースター", "weapon_r": "RIGHT WEAPON", "weapon_l": "LEFT WEAPON"
}
var action_panel: Panel
var action_label: Label
var training_heading: Label
var training_footer: Label
var training_option_rows: Array[Dictionary] = []
var training_settings: Dictionary = {}
var deployment_heading: Label
var deployment_rows: Array[Dictionary] = []
var training_start_style: StyleBoxFlat
var training_start_pulse: float = 0.0
# SYSTEM edits save files; the DATA ARCHIVE tabs never mutate profiles.
const ARCHIVE_TABS = ["SUMMARY", "COMBAT", "PROGRESS", "PROFILE", "MODEL"]
var archive_record_tabs: Array[Dictionary] = []
var archive_record_body: Label
var archive_record_tab: int = 0
var archive_model_button: Button
var archive_model_open_pending: bool = false
var archive_model_active: bool = false
var archive_model_viewer: Panel
var archive_model_open_elapsed: float = 0.0
const ARCHIVE_VIEW_CATEGORIES = ["CHARACTER", "PARTS", "FACILITY"]
const ARCHIVE_VIEW_FACILITIES = ["NEXUS", "LABO", "SCRAP_COLLECTOR", "SMELTER", "RECYCLER", "GENERATOR", "STORAGE", "BUILD_TERMINAL"]
const ARCHIVE_VIEW_FACILITY_LABELS = ["NEXUS", "LABO", "回収機", "精製装置", "分解装置", "電力制御施設", "資材保管庫", "建設端末"]
const ARCHIVE_VIEW_ROWS = 4
var archive_view_sets: Dictionary = {}
var archive_view_span := Vector3.ONE
var archive_view_diameter := 0.0
var archive_view_category: int = 0
var archive_view_page: int = 0
var archive_view_selected: String = ""
var archive_view_entries: Array[Dictionary] = []
var archive_view_buttons: Dictionary = {}
var archive_view_heading: Label
var archive_view_caption: Label
var archive_view_pages: Label
var archive_view_host: SubViewportContainer
var archive_view_frame: Control
var archive_view_cue: Control
var archive_view_viewport: SubViewport
var archive_view_stage: Node3D
var archive_view_orbit: Node3D
var archive_view_center: Node3D
var archive_view_camera: Camera3D
var archive_view_equipment: Node3D
var archive_view_model: Node3D
var archive_view_generation: int = 0
var archive_view_fingers: Dictionary = {}
var archive_view_press_controls: Dictionary = {}
var archive_view_yaw: float = 0.0
var archive_view_pitch: float = 0.0
var archive_view_zoom: float = 1.0
var archive_view_pan := Vector2.ZERO
var archive_view_fit_size: float = 2.8
var archive_view_ui_ready: bool = false
var archive_refresh_elapsed: float = 0.0
const SYSTEM_ACTIONS = ["SAVE", "LOAD", "NEW", "DELETE"]
var system_slot_rows: Array[Dictionary] = []
var system_action_rows: Array[Dictionary] = []
var system_status: Label
var system_lock_mode_row: Panel
var system_lock_mode_label: Label
var system_auto_lock_enabled: bool = true
var system_left_handed: bool = false
var system_handedness_row: Panel
var system_handedness_label: Label
var system_fps_options_open: bool = false
var system_fps_button: Panel
var system_fps_button_label: Label
var system_fps_rows: Array[Dictionary] = []
var system_graphics_tab: int = 0
var system_graphics_tabs: Array[Dictionary] = []
var system_cel_buttons: Array[Dictionary] = []
var system_resolution_buttons: Array[Dictionary] = []
var system_fps_back_button: Panel
var system_fps_back_label: Label
var system_fps_note: Label
var system_selected_slot: int = 1
var system_pending_action: String = ""
var system_pending_slot: int = 0
var system_message: String = ""
var system_save_pending: bool = false
# Blink only the CONFIRM action button, never the selected save-slot border.
const SYSTEM_CONFIRM_BLINK_HALF_SECONDS: float = 0.38
# Both blinking states stay brighter than the normal dark _menu_style().
# Returning to the normal style on cancellation is therefore unmistakable.
const SYSTEM_CONFIRM_BG_BRIGHT: Color = Color(0.14, 0.39, 0.50, 0.98)
const SYSTEM_CONFIRM_BG_DIM: Color = Color(0.075, 0.21, 0.30, 0.98)
const SYSTEM_CONFIRM_BORDER_BRIGHT: Color = Color("#e5fbff")
const SYSTEM_CONFIRM_BORDER_DIM: Color = Color("#7cd6f0")
var system_confirm_blink_elapsed: float = 0.0
var system_confirm_blink_bright: bool = true
# Reuse the same display rig, without reparenting it: SeraRig has external
# afterimage nodes whose lifetime is tied to _exit_tree. Set its world transform
# from camera space instead; no duplicate model, SubViewport or draw batch.
var nexus_room_visuals: Array[Node3D] = []
var nexus_room_motion
var _r6: NexusR6Interior
var _room_load_failure := ""
var sera_display_stand: Node3D
var sera_display_rig: Node3D
var sera_original_transform: Transform3D
var customize_glow_quad: MeshInstance3D
var customize_entrance_tween: Tween # Shared by forward and reverse exhibit motions.
var customize_transition_start_camera_pose: Transform3D = Transform3D.IDENTITY
var customize_transition_start_camera_fov: float = 63.0
var customize_motion_torso_local: Vector3 = Vector3.ZERO
# Body-only bone pivots (no sword or shield) approximate the visible model
# bounds; using only the torso pivot made the *silhouette* appear to arc.
var customize_motion_body_markers: PackedVector3Array = PackedVector3Array()
var customize_motion_start_local: Transform3D = Transform3D.IDENTITY
var customize_motion_end_local: Transform3D = Transform3D.IDENTITY
var customize_motion_start_fov: float = 63.0
var customize_motion_end_fov: float = 63.0
var customize_motion_progress: float = 0.0
var customize_motion_active: bool = false
var customize_preview_final_world: Transform3D = Transform3D.IDENTITY
var customize_preview_active: bool = false
var customize_preview_position: Vector3 = Vector3.ZERO
var customize_preview_scale: float = 0.80
var customize_preview_fitted_scale: float = 1.40
var customize_preview_yaw: float = PI
var customize_preview_pitch: float = 0.0
var customize_touch_id: int = -1
var customize_touch_last_x: float = 0.0
var customize_touch_last_y: float = 0.0
var customize_touch_last: Vector2 = Vector2.ZERO
var customize_mouse_drag: bool = false
var customize_mouse_last_x: float = 0.0
var customize_mouse_last_y: float = 0.0
var customize_mouse_last: Vector2 = Vector2.ZERO

# Temporary world-space customization mode. Retain the authored
# camera-relative entrance/retraction, fit, drag and grid for reactivation.
const CUSTOMIZE_SPECIAL_PRESENTATION_ENABLED: bool = false
const CUSTOMIZE_PREVIEW_DISTANCE: float = 3.25
const CUSTOMIZE_GLOW_DEPTH_OFFSET: float = 1.80
const CUSTOMIZE_GLOW_SCREEN_WIDTH: float = 1.0
const CUSTOMIZE_GLOW_SCREEN_HEIGHT: float = 1.0
const CUSTOMIZE_GRID_SPACING_PIXELS: float = 42.0
const CUSTOMIZE_PREVIEW_TARGET_WIDTH_RATIO: float = 0.435
const CUSTOMIZE_ENTRANCE_SECONDS: float = 0.26
const CUSTOMIZE_RETRACTION_SECONDS: float = 0.26
const CUSTOMIZE_BOTTOM_GAP_PIXELS: float = 10.0
const CUSTOMIZE_PREVIEW_ROTATION_SAMPLES: int = 16
const NexusExhibitPose = preload("res://scripts/sera_nexus_exhibit_pose.gd")
const NeonArmor = preload("res://scripts/sera_neon_armor.gd")
const NEXUS_POSE_NAMES: Array[String] = ["NEXUS_pose", "NEXUSpose"]
const CUSTOMIZE_DRAG_FULL_TURN: float = TAU

const CAMERA_TRANSITION_SECONDS: float = 0.18
const NexusExitTransition = preload("res://scripts/sera_nexus_exit_transition.gd")
const NexusMissionTransition = preload("res://scripts/sera_nexus_mission_transition.gd")
const BASE_SCENE: String = "res://scenes/base_exploration.tscn"
const TRAINING_SCENE: String = "res://scenes/main.tscn"
var _training_launch_queued: bool = false
const BITTARAN_SCENE: String = "res://scenes/bittaran_battle.tscn"
const BOSS_ENTRIES = [
    {"name": "ビットタラン  /  BITTARAN", "scene": BITTARAN_SCENE},
    {"name": "カイト  /  KITE", "scene": "res://kite_gate/kite_battle.tscn"},
    {"name": "バイクマン  /  BIKEMAN", "scene": "res://bikeman_gate/bikeman_battle.tscn"},
    {"name": "ガトリングヘリ  /  GATLING HELI", "scene": "res://gheli_gate/gheli_battle.tscn"},
    {"name": "六輪牙獣  /  TUSKER", "scene": "res://tusker_gate/tusker_battle.tscn"},
    {"name": "オーブランス  /  ORBLANCE", "scene": "res://orblance_gate/orblance_battle.tscn"},
    {"name": "ボスH 浮遊砲  /  BOSS H", "scene": "res://quartet_gate/boss_h_battle.tscn"},
    {"name": "ボスB 双刃  /  BOSS B", "scene": "res://quartet_gate/boss_b_battle.tscn"},
    {"name": "ボスG 双砲  /  BOSS G", "scene": "res://quartet_gate/boss_g_battle.tscn"},
    {"name": "ボスI 送風  /  BOSS I", "scene": "res://quartet_gate/boss_i_battle.tscn"},
    {"name": "ダンスーズ  /  DANSEUSE", "scene": "res://danseuse_gate/danseuse_battle.tscn"},
    {"name": "パラディン  /  PALADIN", "scene": "res://paladin_gate/paladin_battle.tscn"},
]

# Project the same Blockbench cuboids/SERA display geometry already present in the
# scene into a silhouette; no duplicated render meshes or additional 3D draw calls.
# Each entry holds world-space 3D vertex clusters, one per visible mesh.
var target_parts: Dictionary = {}
# Display-only geometry. Never overwrite the authored touch/placement clusters.
var selection_render_sources: Dictionary = {}
var gate_render_refs: Array[Dictionary] = []
var selection_contour_faces: Dictionary = {}
# Immutable local mesh topology; live transforms are still sampled each frame.
var selection_contour_topology: Dictionary = {}
var _selection_launcher_view := Vector2(-1.0, -1.0)
var gate_door_leaves: Array[MeshInstance3D] = []
var gate_arch_contour_cache: Array[PackedVector2Array] = []
var gate_occluder_cache: Array = []
var selection_visible_strokes: Dictionary = {}
var gate_contour_active: bool = false
var _selection_pose_dirty: bool = true
var _gate_pose_dirty: bool = false
var _scan_pose_dirty: bool = false
var _customize_scan_contours: Array[PackedVector2Array] = []
var _selection_camera_signature: Array = []
# Canonical placement keeps exact source part instances in the shared render
# batches so touching a console never drags the wall or another nearby model.
var canonical_core_refs: Dictionary = {}
var canonical_render_batches: Dictionary = {}
var placement_editor
var camera_angle_editor
var placement_ui_layer: CanvasLayer
# Retain the authoritative source placements beyond _ready so the editor can
# initialize independently of the camera-angle UI and recover on launch.
var canonical_placement_specs: Dictionary = {}
# Permanent entry controls live in the exact same viewport/HUD as EXIT TO
# BASE. Never depend on the heavy 3D placement editor's initialization.
var placement_entry_button: Panel
var angle_entry_button: Panel
# Reuse each mesh's actual authored vertices when reprojecting a changed outfit.
var customize_silhouette_vertex_cache: Dictionary = {}

# The object occupies one side of the portrait frame. The other side is
# reserved for a menu panel. Camera transforms/FOV only: no moving 3D assets.
# TRAINING/GATE/CUSTOMIZE on the right; SYSTEM/ARCHIVE on the left.
var focus_views: Dictionary = {
    "TRAINING": {"eye": Vector3(2.32, 3.08, 7.45),
        "look": TRAINING_CONSOLE_ORIGIN + Vector3(0.0, 1.34, 0.0), "fov": 68.0},
    "SYSTEM": {"eye": Vector3(-2.30, 3.05, 7.35),
        "look": SYSTEM_CONSOLE_ORIGIN + Vector3(0.0, 1.25, 0.0), "fov": 68.0},
    "CUSTOMIZE": {"eye": (Vector3(-4.50, 3.80, 5.00) if
        CUSTOMIZE_SPECIAL_PRESENTATION_ENABLED else Vector3(0.0, 2.82, 2.86)),
        "look": (Vector3(-1.70, 2.00, -4.75) if
        CUSTOMIZE_SPECIAL_PRESENTATION_ENABLED else Vector3(1.23, 1.79, -4.75)),
        "fov": DisplayProfile.COMBAT_REFERENCE_VERTICAL_FOV},
    "DATA ARCHIVE": {"eye": Vector3(-4.75, 4.18, 0.65),
        "look": Vector3(-4.95, 3.90, -12.10), "fov": 61.0},
    "DEPLOYMENT": {"eye": Vector3(6.10, 5.90, -4.60),
        "look": GATE_ORIGIN + Vector3(-1.35, 4.38, 0.0), "fov": 67.0}
}

# (left fraction, width fraction) of focus menu. Opposite each 3D object;
# overlap 2-5% of the device width for context, never overlap SERA/weapon.
const PANEL_LAYOUTS: Dictionary = {
    "TRAINING": Vector2(0.045, 0.585),
    "SYSTEM": Vector2(0.365, 0.590),
    "DATA ARCHIVE": Vector2(0.365, 0.590),
    "DEPLOYMENT": Vector2(0.045, 0.585),
    "CUSTOMIZE": Vector2(0.035, 0.435)
}

func _ready() -> void:
    # Advance all NEXUS camera/model motion after normal hardware processing,
    # but before the shared ID compositor (priority 10000).
    process_priority = 9000
    set_meta("sera_graphics_outline_category", "base")
    set_meta("sera_nexus_room_budget", true)
    # Any untagged opaque room equipment receives NEXUS inner 3/0/2 +
    # convex1, while the child SERA rig's character category takes priority.
    set_meta("sera_outline_role", "facility")
    DisplayProfile.apply(get_window())
    FrameRateSettings.apply("nexus")
    # Godot 4 Android Back is a Window go-back request when auto-quit is off.
    get_window().go_back_requested.connect(_on_android_back)
    # Split only under the existing entry cover; direct entry retains its synchronous contract.
    var entry_budget: RefCounted = null
    var prior_mode: int = process_mode
    var prior_3d: bool = get_viewport().disable_3d
    if get_tree().root.get_node_or_null("NexusEntryTransition") != null:
        entry_budget = StartupBudget.new(get_tree())
        process_mode = Node.PROCESS_MODE_DISABLED
        get_viewport().disable_3d = true
    _load_nexus_ambience()
    _environment()
    _r6 = NexusR6Interior.new()
    if _r6.mount(self, target_parts, _ambience_materials):
        _prepare_canonical_placement_specs()
        _apply_nexus_ambience()
        if entry_budget != null:
            await entry_budget.call("checkpoint", "nexus R6 room")
        _deployment_gate_lightspill()
        nexus_room_motion = NexusRoomMotion.new()
        add_child(nexus_room_motion)
        var kiosk := _r6.anchor("DEPLOYMENT")
        var status := NexusDeploymentWallDock.add_launch_status(kiosk)
        nexus_room_motion.bind_interior(_r6.root, status)
        _nexus_practical_lights()
    else:
        # Keep the full menu usable if an incomplete install lacks the asset.
        _room_load_failure = _r6.load_failure
        _r6 = null
        push_warning("NEXUS R6 unavailable (%s), using procedural room" % _room_load_failure)
        await _build_procedural_room(entry_budget)
    nexus_room_motion.deployment_pose_changed.connect(_refresh_live_gate_contour)
    nexus_room_motion.scanner_pose_changed.connect(_refresh_live_scan_contour)
    if entry_budget != null:
        await entry_budget.call("checkpoint", "nexus shading")
    # Capture the visible room roots before adding the exhibit and preview renderer.
    # Source visibility also controls their copies in the shared RGB-ID pass.
    for child in get_children():
        if child is Node3D and not (child is Light3D) and child.visible:
            nexus_room_visuals.append(child)
    _sera_display()
    if entry_budget != null:
        await entry_budget.call("checkpoint", "nexus rig")
    if is_instance_valid(sera_display_rig):
        _nexus_apply_practical_shading(sera_display_rig, true, true)
    _camera()
    # One RGB12 ID viewport for the entire NEXUS (architecture + SERA).
    # BASE numeric preset shares black ink and facility 4/0/3 widths;
    # the displayed SERA retains the universal character widths.
    var id_outline := SeraViewEdges.new()
    id_outline.name = "ViewEdges"
    id_outline.set_outline_profile(4)
    id_outline.set_nexus_scenery_filter(_scenery_filter_value)
    _nexus_id_outline = id_outline
    add_child(id_outline)
    if CUSTOMIZE_SPECIAL_PRESENTATION_ENABLED:
        _create_customization_glow()
    # Keep editor startup out of this complex scene build. The editor nodes
    # already exist in command_nexus_world.tscn; configure them on demand
    # after the working EXIT/PLACE/ANGLE HUD has been created.
    _prepare_canonical_placement_specs()
    _hud()
    # Optional outline data must never be required to construct the HUD.
    call_deferred("_capture_selection_render_sources")
    # Like the working LABO editors: initialize a placement tool only when
    # its launcher is pressed, after the interactive HUD exists. In particular
    # do not configure both tools during NEXUS scene startup; an error in one
    # editor must never prevent normal NEXUS navigation or the other editor.
    # The rejected 2D bounding-box contour is not created in NEXUS.
    # The new depth hull shares the real 3D scene and its current camera.
    SeraSave.mark_location("NEXUS")
    var route: String = SeraSave.requested_nexus_target
    SeraSave.requested_nexus_target = ""
    # Restore saved model and camera previews before any requested focus.
    # Only instantiate the model editor on startup if a saved model pose
    # exists, protecting the normal HUD and ANGLE from needless heavy setup.
    call_deferred("_restore_nexus_placement_previews", route)
    call_deferred("_start_nexus_bgm_if_direct")
    if _r6 == null:
        call_deferred("_nexus_apply_wear_after_entry")
    call_deferred("_build_nexus_atmosphere")
    if entry_budget != null:
        get_viewport().disable_3d = prior_3d
        process_mode = prior_mode
        entry_budget.call("report")
    set_meta("sera_nexus_boot_complete", true)


func nexus_placement_anchor(key: String) -> Node3D:
    return _r6.anchor(key) if _r6 != null else null


func nexus_move_feed(key: String, delta: Transform3D) -> void:
    if _r6 != null:
        _r6.move_feed(key, delta)


func _build_procedural_room(entry_budget: RefCounted) -> void:
    _module("hangar_shell", Vector3.ZERO)
    _module("maintenance_canopy", Vector3(0.0, 8.0, -8.95))
    _module("deployment_gate", GATE_ORIGIN, _gate_facing_yaw(), GATE_SCALE)
    _module("archive_mezzanine", Vector3(-4.95, 0.0, -9.90))
    _module("data_bank", Vector3(-4.95, 2.48, -12.10))
    # Both terminals share their portrait-safe anchors with every generated
    # fitting, monitor and touch silhouette; focus eyes track the same offset.
    _module("system_console", SYSTEM_CONSOLE_ORIGIN, deg_to_rad(18.0))
    _module("training_console", TRAINING_CONSOLE_ORIGIN, deg_to_rad(-14.0))
    _render_batches()
    if entry_budget != null:
        await entry_budget.call("checkpoint", "nexus module batches")
    # Replace TRAINING rectangular side tower and flat vent with a single
    # sculpted mechanical casting. Original selectable bounds stay authored.
    NexusTrainingServiceModule.build(
        self, TRAINING_CONSOLE_ORIGIN, deg_to_rad(-14.0))
    # Replace only the floor surface, retaining the authored foundation,
    # all structures, console hit areas and the original NEXUS ID pipeline.
    NexusFloorPanels.build(self)
    # Fixed deck geometry has no adjustable child transforms; only its
    # parent visibility changes. The existing shared ID static-group path
    # keeps the same per-mesh depth/render resources and skips repeated CPU sync.
    var static_deck := get_node_or_null("NexusDeckReferenceV3")
    if is_instance_valid(static_deck):
        static_deck.set_meta("sera_id_static_group", true)
    if entry_budget != null:
        await entry_budget.call("checkpoint", "nexus floor")
    # The four authored cable paths stay outside the selection clusters.
    _prepare_canonical_placement_specs()
    var floor_cables := NexusHandRoutedCables.new()
    floor_cables.name = "NexusHandRoutedCables"
    add_child(floor_cables)
    floor_cables.build(canonical_placement_specs)
    if entry_budget != null:
        await entry_budget.call("checkpoint", "nexus cable")
    # Replace the solid back wall, interfering gate-side column and the
    # horizontal bridge with an actual cut-out shell and shaped trusses.
    NexusBulkheadRefit.build(self, GATE_ORIGIN, _gate_facing_yaw(), GATE_SCALE)
    var static_bulkhead := get_node_or_null("NexusBulkheadRebuild")
    if is_instance_valid(static_bulkhead):
        static_bulkhead.set_meta("sera_id_static_group", true)
    if entry_budget != null:
        await entry_budget.call("checkpoint", "nexus bulkhead")
    # Shared low-poly castings sit inside existing Blockbench silhouettes.
    # Build before the shared material/depth pass, without changing hit zones.
    NexusGeneratedArchitecture.build(
        self, SYSTEM_CONSOLE_ORIGIN, TRAINING_CONSOLE_ORIGIN,
        GATE_ORIGIN, _gate_facing_yaw(), GATE_SCALE)
    if entry_budget != null:
        await entry_budget.call("checkpoint", "nexus architecture")
    # Five reusable complex machine profiles, all opaque and depth-tested.
    # Detail instances never become touch targets or ID-outline sources.
    NexusComplexMachining.build(
        self, SYSTEM_CONSOLE_ORIGIN, TRAINING_CONSOLE_ORIGIN,
        GATE_ORIGIN, _gate_facing_yaw(), GATE_SCALE)
    if entry_budget != null:
        await entry_budget.call("checkpoint", "nexus machining")
    # Organic, visibly curved castings use three shared procedural ArrayMeshes.
    # Their depth-only geometry never changes interactive Blockbench outlines.
    NexusSculptedFittings.build(
        self, SYSTEM_CONSOLE_ORIGIN, TRAINING_CONSOLE_ORIGIN,
        GATE_ORIGIN, _gate_facing_yaw(), GATE_SCALE)
    # The enlarged portal physically seats into the rear wall. Its sloped
    # approach and auxiliary console use the same rotated gate origin.
    NexusDeploymentWallDock.build(self, GATE_ORIGIN,
        _gate_facing_yaw(), GATE_SCALE)
    if entry_budget != null:
        await entry_budget.call("checkpoint", "nexus dock")
    var deployment_parts: Array = target_parts.get("DEPLOYMENT", [])
    deployment_parts.append(NexusDeploymentWallDock.console_hit_corners(
        GATE_ORIGIN, _gate_facing_yaw()))
    target_parts["DEPLOYMENT"] = deployment_parts
    _deployment_gate_lightspill()
    _pad_center()
    # Animate only auxiliary equipment, never the Blockbench selection solids.
    # This child joins nexus_room_visuals and is hidden during CUSTOMIZE.
    nexus_room_motion = NexusRoomMotion.new()
    add_child(nexus_room_motion)
    nexus_room_motion.configure(SYSTEM_CONSOLE_ORIGIN,
        TRAINING_CONSOLE_ORIGIN, GATE_ORIGIN, _gate_facing_yaw(), GATE_SCALE)
    # Use BASE equipment and universal actor widths in one RGB-ID pass.
    _nexus_tone_background_surfaces()
    _nexus_grade_equipment_castings()
    SharedMaterialShading.apply_to_subtree(self)
    _nexus_apply_practical_shading(self, true)
    _nexus_practical_lights()
    _enable_nexus_base_ink(self)
    _wall_mark()


# Dedicated NEXUS BGM; the intro plays once before a 64-second loop.
const NEXUS_BGM_PATH := "res://BGM/nexus_mecha_sanctuary_seamless.ogg"
const NEXUS_BGM_LOOP_OFFSET := 25.933333333333334
const NEXUS_BGM_FALLBACK_PATH := "res://BGM/scrap_sanctuary_seamless.ogg"
const NEXUS_BGM_FALLBACK_OFFSET := 32.2343125
var _nexus_bgm_player: AudioStreamPlayer

func _start_nexus_bgm_if_direct() -> void:
    if get_tree().root.get_node_or_null("NexusEntryTransition") == null:
        start_entry_bgm()

func start_entry_bgm() -> void:
    if is_instance_valid(_nexus_bgm_player):
        return
    var music := _load_nexus_music(NEXUS_BGM_PATH)
    var loop_offset: float = NEXUS_BGM_LOOP_OFFSET
    if music == null or music.get_length() <= loop_offset:
        # Keep the previous music playable while the binary is being deployed.
        push_warning("SERA NEXUS BGM: dedicated asset unavailable, using BASE track")
        music = _load_nexus_music(NEXUS_BGM_FALLBACK_PATH)
        loop_offset = NEXUS_BGM_FALLBACK_OFFSET
    if music == null or music.get_length() <= loop_offset:
        push_warning("SERA NEXUS BGM unavailable")
        return
    music.loop = true
    music.loop_offset = loop_offset
    _nexus_bgm_player = AudioStreamPlayer.new()
    _nexus_bgm_player.name = "NexusBGM"
    _nexus_bgm_player.stream = music
    _nexus_bgm_player.volume_db = -60.0
    add_child(_nexus_bgm_player)
    _nexus_bgm_player.play()
    var fade := create_tween()
    fade.tween_property(_nexus_bgm_player, "volume_db", -9.0, 0.8).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)

func _load_nexus_music(path: String) -> AudioStreamOggVorbis:
    var music: AudioStreamOggVorbis
    if FileAccess.file_exists(path):
        music = AudioStreamOggVorbis.load_from_file(path)
    if music == null and ResourceLoader.exists(path):
        music = ResourceLoader.load(path) as AudioStreamOggVorbis
        if music != null:
            music = music.duplicate() as AudioStreamOggVorbis
    return music

func _notification(what: int) -> void:
    # Android can be backgrounded while a drag is still in progress.
    if what == NOTIFICATION_APPLICATION_PAUSED or (
            what == NOTIFICATION_WM_CLOSE_REQUEST):
        NexusPlacementStore.flush()


func _exit_tree() -> void:
    _save_nexus_ambience()
    NexusPlacementStore.flush()


func _restore_nexus_placement_previews(route: String) -> void:
    if not is_inside_tree():
        return
    var has_saved_model: bool = false
    for key_value in focus_views.keys():
        var key: String = str(key_value)
        if key == "CUSTOMIZE" and CUSTOMIZE_SPECIAL_PRESENTATION_ENABLED:
            continue
        var model_record: Dictionary = {}
        if canonical_placement_specs.has(key):
            model_record = NexusPlacementStore.read("nexus/model/" + key)
            if model_record.has("position") and model_record.has("yaw_rad"):
                has_saved_model = true
        var camera_record: Dictionary = NexusPlacementStore.read(
            "nexus/camera/" + key)
        if not (camera_record.has("eye") and camera_record.has("look")
                and camera_record.has("fov")):
            continue
        if not focus_views.has(key):
            continue
        var eye: Vector3 = NexusPlacementStore.vec(camera_record["eye"])
        var look: Vector3 = NexusPlacementStore.vec(camera_record["look"])
        # Camera saves are relative to the original model pose. Reapply any
        # model movement to both positions, never to the saved optical roll.
        if str(camera_record.get("space", "global")) == "original_model_frame":
            if model_record.has("position") and model_record.has("yaw_rad"):
                var original: Dictionary = canonical_placement_specs[key]
                var base_pose := Transform3D(
                    Basis(Vector3.UP, float(original["yaw"])),
                    original["position"])
                var saved_pose := Transform3D(
                    Basis(Vector3.UP, float(model_record["yaw_rad"])),
                    NexusPlacementStore.vec(model_record["position"]))
                var delta: Transform3D = saved_pose * base_pose.affine_inverse()
                eye = delta * eye
                look = delta * look
        var view: Dictionary = focus_views[key]
        view["eye"] = eye
        view["look"] = look
        view["fov"] = float(camera_record["fov"])
        view["roll_deg"] = float(camera_record.get("roll_deg", 0.0))
        focus_views[key] = view
    if has_saved_model:
        # The established editor (or the proven recovery editor) restores
        # exact MultiMesh indices and silhouettes. Its deferred restore is
        # queued BEFORE the requested camera focus, preserving alignment.
        if not _initialize_canonical_placement_editor():
            push_warning("NEXUS: saved model pose could not be restored")
    if focus_views.has(route):
        call_deferred("_select_target", route)


func _prepare_canonical_placement_specs() -> void:
    if not canonical_placement_specs.is_empty():
        return
    # Editable only: front consoles, archive monitor and auxiliary gate kiosk.
    var gate_yaw: float = _gate_facing_yaw()
    var gate_console_at: Vector3 = GATE_ORIGIN + Basis(
        Vector3.UP, gate_yaw) * Vector3(2.82, 0.0, 5.30)
    canonical_placement_specs = {
        "SYSTEM": {"module": "system_console",
            "position": SYSTEM_CONSOLE_ORIGIN, "yaw": deg_to_rad(18.0)},
        "TRAINING": {"module": "training_console",
            "position": TRAINING_CONSOLE_ORIGIN, "yaw": deg_to_rad(-14.0)},
        "DATA ARCHIVE": {"module": "data_bank",
            "position": Vector3(-4.95, 2.48, -12.10), "yaw": 0.0},
        "DEPLOYMENT": {"module": "DeploymentConsolePlacementAnchor",
            "position": gate_console_at, "yaw": gate_yaw}
    }


func _ensure_placement_editor_nodes(kind: String) -> void:
    # Match the working LABO editor lifecycle: create ONLY the requested
    # scripted Control when its launcher is pressed. The old .tscn contained
    # generic Controls whose scripts failed to attach in Android exports;
    # an is_instance_valid() check alone let those placeholders persist.
    if not is_instance_valid(placement_ui_layer):
        placement_ui_layer = get_node_or_null(
            "NexusPlacementOverlay") as CanvasLayer
    if not is_instance_valid(placement_ui_layer):
        placement_ui_layer = CanvasLayer.new()
        placement_ui_layer.name = "NexusPlacementOverlay"
        placement_ui_layer.layer = 8
        add_child(placement_ui_layer)

    if kind == "PLACE":
        var existing_place: Control = placement_ui_layer.get_node_or_null(
            "NexusCanonicalPlacement") as Control
        if is_instance_valid(existing_place) and (
                existing_place.get_script() == null or
                not existing_place.has_method("configure") or
                not existing_place.has_method("open_mode")):
            # An unbound Control cannot become a placement editor merely by
            # having the expected node name. Remove it from the live scene.
            placement_ui_layer.remove_child(existing_place)
            existing_place.queue_free()
            existing_place = null
            placement_editor = null
        if not is_instance_valid(existing_place):
            # A preloaded GDScript may exist but fail to instantiate on some
            # Android builds. Check can_instantiate() explicitly; a null
            # editor must not trigger repeated NO NODE without a recovery.
            var primary: Script = NexusCanonicalPlacement as Script
            if primary != null and primary.can_instantiate():
                existing_place = primary.new() as Control
            if not is_instance_valid(existing_place):
                push_warning("NEXUS PLACE: primary editor cannot instantiate; using recovery editor")
                # Dynamic load isolates a recovery-script syntax/load problem
                # from the normal NEXUS/ANGLE scene. No new CanvasLayer.
                var recovery: Script = load(
                    "res://scripts/nexus_model_placement_recovery.gd") as Script
                if recovery != null and recovery.can_instantiate():
                    existing_place = recovery.new() as Control
            if is_instance_valid(existing_place) and (
                    existing_place.get_script() != null and
                    existing_place.has_method("configure") and
                    existing_place.has_method("open_mode")):
                existing_place.name = "NexusCanonicalPlacement"
                existing_place.mouse_filter = Control.MOUSE_FILTER_IGNORE
                placement_ui_layer.add_child(existing_place)
            else:
                if is_instance_valid(existing_place):
                    existing_place.queue_free()
                existing_place = null
                push_error("NEXUS PLACE: neither the main nor recovery editor can instantiate")
        placement_editor = existing_place
    elif kind == "ANGLE":
        var existing_angle: Control = placement_ui_layer.get_node_or_null(
            "NexusCameraAnglePlacement") as Control
        if is_instance_valid(existing_angle) and (
                existing_angle.get_script() == null or
                not existing_angle.has_method("configure") or
                not existing_angle.has_method("open_mode")):
            placement_ui_layer.remove_child(existing_angle)
            existing_angle.queue_free()
            existing_angle = null
            camera_angle_editor = null
        if not is_instance_valid(existing_angle):
            existing_angle = NexusCameraAnglePlacement.new()
            if is_instance_valid(existing_angle):
                existing_angle.name = "NexusCameraAnglePlacement"
                existing_angle.mouse_filter = Control.MOUSE_FILTER_IGNORE
                placement_ui_layer.add_child(existing_angle)
        camera_angle_editor = existing_angle


# Follow the working LABO editor's lifecycle: acquire a node, validate its
# script methods, configure once after the HUD exists, then open. Never infer
# "NO NODE" from a failed initialization (the two failures are different).
func _placement_editor_failure(kind: String, editor) -> String:
    var stage: String = "NO NODE"
    if not is_instance_valid(placement_ui_layer):
        stage = "NO LAYER"
    elif is_instance_valid(editor):
        if not editor.is_inside_tree():
            stage = "NO TREE"
        elif editor.get_script() == null:
            stage = "NO SCRIPT"
        elif not editor.has_method("configure") or not editor.has_method("open_mode"):
            stage = "BAD SCRIPT"
        else:
            # Both editors expose the last completed setup phase. This
            # distinguishes a failed script, HUD construction and model load.
            stage = str(editor.get("initialization_stage"))
        var node_path: String = (
            str(editor.get_path()) if editor.is_inside_tree() else "<outside-tree>")
        push_warning("NEXUS %s editor failure: %s, node=%s, script=%s" % [
            kind, stage, node_path, str(editor.get_script())])
    else:
        if kind == "PLACE":
            var primary: Script = NexusCanonicalPlacement as Script
            stage = "SCRIPT LOAD" if primary == null else (
                "SCRIPT COMPILE" if not primary.can_instantiate() else "CREATE ERROR")
        push_warning("NEXUS %s editor missing: %s, overlay=%s" % [
            kind, stage, str(placement_ui_layer)])
    return stage


func _initialize_camera_angle_editor() -> bool:
    _ensure_placement_editor_nodes("ANGLE")
    if not is_instance_valid(camera_angle_editor):
        return false
    if not camera_angle_editor.is_inside_tree() or (
            not camera_angle_editor.has_method("configure")):
        return false
    if not bool(camera_angle_editor.get("initialized")):
        camera_angle_editor.call("configure", self)
    return bool(camera_angle_editor.get("initialized"))


func _initialize_canonical_placement_editor() -> bool:
    _ensure_placement_editor_nodes("PLACE")
    if not is_instance_valid(placement_editor):
        return false
    if not placement_editor.is_inside_tree() or (
            not placement_editor.has_method("configure")):
        return false
    if bool(placement_editor.get("initialized")):
        return true
    _prepare_canonical_placement_specs()
    if canonical_placement_specs.is_empty():
        push_warning("NEXUS PLACE: canonical placement specs missing")
        return false
    placement_editor.call("configure", self, canonical_placement_specs,
        canonical_core_refs, canonical_render_batches)
    return bool(placement_editor.get("initialized"))


func _placement_launch_failure(panel: Panel, message: String) -> void:
    push_warning(message)
    if panel != null:
        var caption: Label = panel.get_node_or_null("Caption") as Label
        if caption != null:
            caption.text = message


func _open_canonical_placement() -> void:
    if not _initialize_canonical_placement_editor():
        var phase: String = _placement_editor_failure("PLACE", placement_editor)
        _placement_launch_failure(placement_entry_button, "PLACE / " + phase)
        return
    if bool(placement_editor.call("open_mode")):
        var caption: Label = placement_entry_button.get_node_or_null(
            "Caption") as Label
        if caption != null:
            caption.text = "正規配置 / PLACE"
        _sync_placement_launchers()
        get_viewport().set_input_as_handled()
    else:
        _placement_launch_failure(placement_entry_button, "PLACE / BLOCKED")


func _open_camera_angle_placement() -> void:
    if not _initialize_camera_angle_editor():
        var phase: String = _placement_editor_failure("ANGLE", camera_angle_editor)
        _placement_launch_failure(angle_entry_button, "ANGLE / " + phase)
        return
    if focused_target == "CUSTOMIZE" and not CUSTOMIZE_SPECIAL_PRESENTATION_ENABLED:
        _close_customization_part_picker()
        _set_single_part_preview_fullscreen(false)
        _set_customize_mode(0)
    if bool(camera_angle_editor.call("open_mode")):
        if _r6 != null:
            _r6.restore_focus_devices()
        var caption: Label = angle_entry_button.get_node_or_null(
            "Caption") as Label
        if caption != null:
            caption.text = "アングル正規配置 / ANGLE"
        _sync_placement_launchers()
        get_viewport().set_input_as_handled()
    else:
        _placement_launch_failure(angle_entry_button, "ANGLE / BLOCKED")


func _placement_launcher_panel(caption: String, id: String) -> Panel:
    # EXIT TO BASE and all focused menu surfaces are Panels. Reuse the proven
    # SubViewport HUD rendering path; native Buttons did not appear on Android.
    var panel := Panel.new()
    panel.name = id
    # Like EXIT TO BASE, this visible Panel is activated by the host _input.
    # IGNORE prevents competing GUI capture and matches the known-good route.
    panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
    panel.add_theme_stylebox_override("panel", _menu_style())
    hud.add_child(panel)
    var caption_label := Label.new()
    caption_label.name = "Caption"
    caption_label.text = caption
    caption_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
    caption_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    caption_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    caption_label.add_theme_font_size_override("font_size", 19)
    caption_label.add_theme_color_override("font_color", Color("#e4f7ff"))
    panel.add_child(caption_label)
    caption_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    # Both launchers now share the bottom navigation row with EXIT TO BASE.
    # The host _input hit-tests them exactly like the proven EXIT panel.
    # Keep these independent from the editor's creation/CanvasLayer state.
    panel.z_index = 100
    return panel


func _sync_placement_launchers() -> void:
    if hud == null or placement_entry_button == null or angle_entry_button == null:
        return
    var view: Vector2 = hud.size
    if view.x <= 1.0 or view.y <= 1.0:
        view = get_viewport().get_visible_rect().size
    var margin: float = maxf(16.0, view.x * 0.04)
    var exit_right: float = margin + minf(190.0, view.x * 0.43)
    var available_left: float = exit_right + 12.0
    var available_right: float = view.x - margin - 62.0 - 12.0
    var available_width: float = maxf(72.0, available_right - available_left)
    var width: float = minf(300.0, available_width)
    var launcher_pos := Vector2(
        available_left + maxf(0.0, (available_width - width) * 0.5),
        view.y - margin - 66.0)
    var launcher_size := Vector2(width, 66.0)
    if view != _selection_launcher_view:
        _selection_launcher_view = view
        placement_entry_button.position = launcher_pos
        placement_entry_button.size = launcher_size
        angle_entry_button.position = launcher_pos
        angle_entry_button.size = launcher_size

    var editor_open: bool = (
        (is_instance_valid(placement_editor) and placement_editor.has_method("open_mode") and bool(placement_editor.get("active")))
        or (is_instance_valid(camera_angle_editor) and camera_angle_editor.has_method("open_mode") and bool(camera_angle_editor.get("active"))))
    placement_entry_button.visible = focused_target.is_empty() and not editor_open
    if is_instance_valid(_ambience_panel):
        _ambience_panel.visible = focused_target.is_empty() and not editor_open and not in_transition
    angle_entry_button.visible = (not editor_open and focused_target in [
        "SYSTEM", "TRAINING", "DATA ARCHIVE", "DEPLOYMENT"])



func _process(delta: float) -> void:
    # Never leave OPENING latched after a script error.
    if archive_model_open_pending:
        archive_model_open_elapsed += delta
        if archive_model_open_elapsed >= 2.0:
            _archive_view_open_failed(archive_model_button.text.trim_prefix("OPENING / "))
    _advance_nexus_render_tweens(delta)
    _advance_rack_slide(delta)
    # Recover focus transitions BEFORE touching optional placement UI. If an
    # editor is missing its script, a UI failure must not leave NEXUS consoles
    # permanently blocked behind in_transition.
    _recover_nexus_transition_if_stalled(delta)
    _sync_placement_launchers()
    SeraSave.record_game_time(delta)
    _refresh_outline_debug(delta)
    _update_system_confirmation_blink(delta)
    _update_training_start_pulse(delta)
    _update_customization_part_blink(delta)
    if focused_target == "DATA ARCHIVE" and not in_transition:
        archive_refresh_elapsed += delta
        if archive_refresh_elapsed >= 1.0:
            archive_refresh_elapsed = 0.0
            _refresh_archive_records()
    _flush_selection_pose()
    if _ambience_dirty:
        _ambience_save_delay -= delta
        if _ambience_save_delay <= 0.0:
            _save_nexus_ambience()

# Idle Tweens normally advance AFTER every Node._process, including the ID
# compositor. Pause automatic stepping and advance both from this one phase.
func _advance_nexus_render_tweens(delta: float) -> void:
    if customize_entrance_tween != null and customize_entrance_tween.is_valid():
        var model_tween: Tween = customize_entrance_tween
        if not model_tween.custom_step(delta) and customize_entrance_tween == model_tween:
            customize_entrance_tween = null
    if focus_tween != null and focus_tween.is_valid():
        var camera_tween: Tween = focus_tween
        if not camera_tween.custom_step(delta) and focus_tween == camera_tween:
            focus_tween = null

# A focus tween normally finishes in 0.30s. On rare failures the former
# in_transition guard blocked ALL taps permanently, including EXIT TO BASE.
# Complete the intended menu transition after a generous safety interval.
func _recover_nexus_transition_if_stalled(delta: float) -> void:
    if _mission_departing():
        return
    if not in_transition:
        nexus_transition_elapsed = 0.0
        return
    nexus_transition_elapsed += delta
    if nexus_transition_elapsed < NEXUS_TRANSITION_STALL_SECONDS:
        return
    nexus_transition_elapsed = 0.0
    if focus_tween != null and focus_tween.is_valid():
        focus_tween.kill()
    in_transition = false
    if focused_target.is_empty():
        _overview_arrived()
    else:
        _focus_arrived(focused_target)


func _environment() -> void:
    var world := WorldEnvironment.new()
    var env := Environment.new()
    env.background_mode = Environment.BG_COLOR
    env.background_color = NEXUS_ROOM_BACKDROP_COLOR
    env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
    env.ambient_light_color = Color("#d1dae4")
    env.ambient_light_energy = 0.68
    world.environment = env
    _ambience_env = env
    add_child(world)
    # Neutral diffuse fill reveals the non-emissive equipment faces.
    var key := DirectionalLight3D.new()
    key.rotation_degrees = Vector3(-32.0, -24.0, 0.0)
    key.light_color = Color("#e0e8f0")
    key.light_energy = 0.56
    key.light_specular = 0.24
    key.shadow_enabled = false
    add_child(key)


# NEXUS-only preferences. Save on release, after a quiet drag interval and
# on exit. No slot data, settings migration, or write every frame.
func _load_nexus_ambience() -> void:
    var cfg := ConfigFile.new()
    if cfg.load(NEXUS_AMBIENCE_FILE) == OK:
        _ambience_value = clampf(float(cfg.get_value("nexus", "brightness", 1.0)), 0.5, 1.5)
        _scenery_filter_value = clampf(float(cfg.get_value("nexus", "scenery_filter", 0.28)), 0.0, 1.0)


func _save_nexus_ambience() -> void:
    if not _ambience_dirty:
        return
    var cfg := ConfigFile.new()
    cfg.set_value("nexus", "brightness", _ambience_value)
    cfg.set_value("nexus", "scenery_filter", _scenery_filter_value)
    if cfg.save(NEXUS_AMBIENCE_FILE) == OK:
        _ambience_dirty = false
    else:
        _ambience_save_delay = 2.0
        push_warning("NEXUS ambience preference could not be saved")


func _apply_nexus_ambience() -> void:
    if is_instance_valid(_ambience_env):
        _ambience_env.ambient_light_energy = 0.68 * _ambience_value
        _ambience_env.background_color = NEXUS_ROOM_BACKDROP_COLOR * _ambience_value
        _ambience_env.background_color.a = 1.0
    for i in range(_ambience_lights.size()):
        if is_instance_valid(_ambience_lights[i]):
            _ambience_lights[i].light_energy = _ambience_light_base[i] * _ambience_value
    for material in _ambience_materials:
        material.set_shader_parameter("brightness", _ambience_value)


func _create_nexus_ambience_ui() -> void:
    _ambience_panel = Panel.new()
    _ambience_panel.name = "NexusBrightness"
    _ambience_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
    _ambience_panel.add_theme_stylebox_override("panel", _menu_style())
    hud.add_child(_ambience_panel)
    _ambience_label = Label.new()
    _ambience_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
    _ambience_label.add_theme_font_size_override("font_size", 15)
    _ambience_label.add_theme_color_override("font_color", Color("#ddfaff"))
    _ambience_panel.add_child(_ambience_label)
    _ambience_slider = HSlider.new()
    _ambience_slider.name = "BrightnessSlider"
    _ambience_slider.min_value = 0.5
    _ambience_slider.max_value = 1.5
    _ambience_slider.step = 0.01
    _ambience_slider.value = _ambience_value
    _ambience_slider.mouse_filter = Control.MOUSE_FILTER_IGNORE
    _ambience_slider.focus_mode = Control.FOCUS_NONE
    _ambience_panel.add_child(_ambience_slider)
    _ambience_label.text = "明暗 / LIGHT  %d%%" % roundi(_ambience_value * 100.0)
    _scenery_filter_label = Label.new()
    _scenery_filter_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
    _scenery_filter_label.add_theme_font_size_override("font_size", 15)
    _scenery_filter_label.add_theme_color_override("font_color", Color("#ddfaff"))
    _scenery_filter_label.text = "背景 / FILTER  %d%%" % roundi(_scenery_filter_value * 100.0)
    _ambience_panel.add_child(_scenery_filter_label)
    _scenery_filter_slider = HSlider.new()
    _scenery_filter_slider.name = "SceneryFilterSlider"
    _scenery_filter_slider.min_value = 0.0
    _scenery_filter_slider.max_value = 1.0
    _scenery_filter_slider.step = 0.01
    _scenery_filter_slider.value = _scenery_filter_value
    _scenery_filter_slider.mouse_filter = Control.MOUSE_FILTER_IGNORE
    _scenery_filter_slider.focus_mode = Control.FOCUS_NONE
    _ambience_panel.add_child(_scenery_filter_slider)


func _layout_nexus_ambience(view: Vector2) -> void:
    if not is_instance_valid(_ambience_panel):
        return
    var width: float = minf(255.0, view.x * 0.49)
    _ambience_panel.position = Vector2(maxf(12.0, view.x * 0.035), maxf(12.0, view.y * 0.018))
    _ambience_panel.size = Vector2(width, 112.0)
    _ambience_label.position = Vector2(10.0, 4.0)
    _ambience_label.size = Vector2(width - 20.0, 22.0)
    _ambience_slider.position = Vector2(12.0, 29.0)
    _ambience_slider.size = Vector2(width - 24.0, 23.0)
    _scenery_filter_label.position = Vector2(10.0, 58.0)
    _scenery_filter_label.size = Vector2(width - 20.0, 22.0)
    _scenery_filter_slider.position = Vector2(12.0, 83.0)
    _scenery_filter_slider.size = Vector2(width - 24.0, 23.0)


func _nexus_ambience_at(point: Vector2) -> void:
    var slider: HSlider = _scenery_filter_slider if _ambience_active_row == 1 else _ambience_slider
    var rect: Rect2 = slider.get_global_rect()
    var ratio: float = clampf((point.x - rect.position.x - 6.0) / maxf(rect.size.x - 12.0, 1.0), 0.0, 1.0)
    if _ambience_active_row == 1:
        var filter_value: float = snappedf(ratio, 0.01)
        if is_equal_approx(filter_value, _scenery_filter_value):
            return
        _scenery_filter_value = filter_value
        _scenery_filter_slider.value = filter_value
        _scenery_filter_label.text = "背景 / FILTER  %d%%" % roundi(filter_value * 100.0)
        if is_instance_valid(_nexus_id_outline):
            _nexus_id_outline.call("set_nexus_scenery_filter", filter_value)
        _ambience_dirty = true
        _ambience_save_delay = 0.45
        return
    var next: float = snappedf(0.5 + ratio, 0.01)
    if is_equal_approx(next, _ambience_value):
        return
    _ambience_value = next
    _ambience_slider.value = next
    _ambience_label.text = "明暗 / LIGHT  %d%%" % roundi(next * 100.0)
    _apply_nexus_ambience()
    _ambience_dirty = true
    _ambience_save_delay = 0.45


func _route_nexus_ambience_input(event: InputEvent) -> bool:
    if not is_instance_valid(_ambience_panel) or not _ambience_panel.visible:
        return false
    var area: Rect2 = _ambience_panel.get_global_rect()
    if event is InputEventScreenTouch:
        if event.pressed and _ambience_touch < 0 and area.has_point(event.position):
            _ambience_touch = event.index
            _ambience_active_row = 1 if event.position.y >= area.position.y + area.size.y * 0.5 else 0
            _nexus_ambience_at(event.position)
            return true
        if not event.pressed and event.index == _ambience_touch:
            _nexus_ambience_at(event.position)
            _ambience_touch = -1
            _save_nexus_ambience()
            return true
    elif event is InputEventScreenDrag and event.index == _ambience_touch:
        _nexus_ambience_at(event.position)
        return true
    elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
        if event.pressed and area.has_point(event.position):
            if _ambience_touch >= 0:
                return true
            _ambience_mouse = true
            _ambience_active_row = 1 if event.position.y >= area.position.y + area.size.y * 0.5 else 0
            _nexus_ambience_at(event.position)
            return true
        if not event.pressed and _ambience_mouse:
            _nexus_ambience_at(event.position)
            _ambience_mouse = false
            _save_nexus_ambience()
            return true
    elif event is InputEventMouseMotion and _ambience_mouse:
        _nexus_ambience_at(event.position)
        return true
    return false


# One small shared shader, ordinary depth test, no depth writes, no particle
# simulation, no screen copies, no additional light nodes or viewport.
func _nexus_atmosphere_material(shader: Shader, mode: int, tint: Color, opacity: float) -> ShaderMaterial:
    var mat := ShaderMaterial.new()
    mat.shader = shader
    mat.render_priority = RENDER_ORDER.FACILITY_VFX_FOREGROUND
    mat.set_shader_parameter("mode", mode)
    mat.set_shader_parameter("tint", tint)
    mat.set_shader_parameter("opacity", opacity)
    _ambience_materials.append(mat)
    return mat


func _nexus_atmosphere_plane(parent: Node3D, label: String, at: Vector3, dimensions: Vector2, mat: Material, rotation_x: float = 0.0) -> MeshInstance3D:
    var node := MeshInstance3D.new()
    node.name = label
    var plane := QuadMesh.new()
    plane.size = dimensions
    node.mesh = plane
    node.position = at
    node.rotation.x = rotation_x
    node.material_override = mat
    node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    node.set_meta("FX_NO_OUTLINE", true)
    node.set_meta("sera_skip_common_id_outline", true)
    parent.add_child(node)
    return node


func _build_nexus_atmosphere() -> void:
    # Run only after the usable HUD and scene are present; failure cannot
    # become a required imported resource or block the NEXUS entry.
    if not is_inside_tree():
        return
    var pending: Array[Node] = [self]
    while not pending.is_empty():
        var n: Node = pending.pop_back()
        if n is Light3D:
            _ambience_lights.append(n as Light3D)
            _ambience_light_base.append((n as Light3D).light_energy)
        for child in n.get_children():
            if child is Node3D:
                pending.append(child)
    _apply_nexus_ambience()
    # R6 contains its own deck illumination, surface finish and depth tint.
    # The background slider still uses the shared ID compositor.
    if _r6 != null:
        return
    var shader := Shader.new()
    shader.code = """// RENDER_POLICY: FACILITY_VFX_FOREGROUND; depth_test=on
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, fog_disabled;
uniform int mode = 0;
uniform vec4 tint : source_color = vec4(0.58,0.68,0.74,1.0);
uniform float opacity = 0.15;
uniform float brightness = 1.0;
float hash21(vec2 p) { return fract(sin(dot(p,vec2(127.1,311.7))) * 43758.5453); }
float dust(vec2 p) {
    vec2 i = floor(p); vec2 f = fract(p); f = f*f*(3.0-2.0*f);
    return mix(mix(hash21(i),hash21(i+vec2(1,0)),f.x),
        mix(hash21(i+vec2(0,1)),hash21(i+vec2(1,1)),f.x),f.y);
}
void fragment() {
    float mask = 1.0;
    if (mode == 0) {
        vec2 p = (UV-vec2(0.5))*2.0;
        float edge = 1.0-smoothstep(0.28,0.99,length(p));
        float drift = dust(UV*vec2(6.0,5.0)+vec2(TIME*0.025,0.0));
        float fine = hash21(floor(UV*vec2(96.0,80.0)));
        mask = edge * (0.46+0.46*drift+0.08*step(0.965,fine));
    } else if (mode == 2) {
        mask = smoothstep(0.05,0.98,1.0-UV.y);
    } else if (mode == 4) {
        // Existing deck mesh UV.y grows from the rear toward the entrance.
        mask = mix(0.48,1.0,smoothstep(0.12,0.88,1.0-UV.y));
    } else if (mode == 3) {
        float down = UV.y;
        float half_width = mix(0.31,0.49,down);
        float across = abs(UV.x-0.5);
        mask = (1.0-smoothstep(half_width*0.5,half_width,across))*pow(1.0-down,1.6);
    }
    ALBEDO = tint.rgb * mix(0.72,1.12,brightness-0.5);
    // Architectural filter strength stays fixed when LIGHT is adjusted.
    float opacity_gain = (mode == 1 || mode == 2 || mode == 4) ? 1.0 : mix(0.70,1.15,brightness-0.5);
    ALPHA = clamp(opacity*mask*opacity_gain,0.0,0.85);
}
"""
    var root := Node3D.new()
    root.name = "NexusAtmosphere"
    root.set_meta("FX_NO_OUTLINE", true)
    root.set_meta("sera_skip_common_id_outline", true)
    add_child(root)
    nexus_room_visuals.append(root)
    if CUSTOMIZE_SPECIAL_PRESENTATION_ENABLED and focused_target == "CUSTOMIZE":
        root.hide()
    var haze := _nexus_atmosphere_material(shader, 0, Color("#9baebc"), 0.26)
    for key in ["SYSTEM", "TRAINING", "DATA ARCHIVE", "DEPLOYMENT", "CUSTOMIZE"]:
        var plane := _nexus_atmosphere_plane(root, "Haze_" + key.replace(" ", "_"), Vector3.ZERO, Vector2(4.0, 3.6), haze)
        _ambience_hazes[key] = plane
    _refresh_nexus_haze_positions()
    # The visible-ID compositor now applies the main scenery-only veil,
    # including projecting beams, columns and seams. Keep these surface
    # planes as a subtle supplementary depth grade, not the primary mask.
    var wall := _nexus_atmosphere_material(shader, 1, Color("#303e4a"), 0.25)
    # Exactly match the revised rectangular wall opening. No veil over
    # the independent portal or its tunnel.
    _nexus_atmosphere_plane(root, "RearWallLeftFilter", Vector3(-3.675,4.375,-27.38), Vector2(12.75,8.85), wall)
    _nexus_atmosphere_plane(root, "RearWallRightFilter", Vector3(9.95,4.375,-27.38), Vector2(0.20,8.85), wall)
    _nexus_atmosphere_plane(root, "RearWallHeaderFilter", Vector3(6.375,9.51,-27.38), Vector2(7.35,1.42), wall)
    var ceiling := _nexus_atmosphere_material(shader, 2, Color("#111923"), 0.25)
    _nexus_atmosphere_plane(root, "CeilingDepthGradient", Vector3(0,9.39,-7.8), Vector2(19.7,39.4), ceiling, -PI*0.5)
    _ambience_floor_filter = _nexus_atmosphere_material(shader, 4, Color("#7c92a1"), 0.15)
    # Match the actual deck triangles, rather than a floating rectangle
    # across grilles, channels, lettering and step edges.
    _attach_nexus_floor_filter()
    var shaft := _nexus_atmosphere_material(shader, 3, Color("#d0efff"), 0.17)
    # Source positions come from actual luminous Blockbench strips, not guessed
    # light locations. One static MultiMesh shares all ceiling beam quads.
    var poses: Array[Transform3D] = []
    for part in Modules.MODULES["hangar_shell"]:
        if not str(part[0]).begins_with("Recessed ceiling strip ") or NexusBulkheadRefit.suppresses_authored_part(str(part[0])):
            continue
        var center: Vector3 = _nexus_fixture_center(part)
        var lo: Vector3 = _vec(part[1]) * Modules.UNIT
        var hi: Vector3 = _vec(part[2]) * Modules.UNIT
        center.x = _expanded_hangar_x(center.x)
        var width: float = absf(_expanded_hangar_x(hi.x)-_expanded_hangar_x(lo.x)) / 0.62
        var length: float = 3.9
        center.y = lo.y - length*0.5 - 0.018
        poses.append(Transform3D(Basis().scaled_local(Vector3(width,length,1)),center))
    if not poses.is_empty():
        var quad := QuadMesh.new()
        quad.size = Vector2.ONE
        var multi := MultiMesh.new()
        multi.transform_format = MultiMesh.TRANSFORM_3D
        multi.mesh = quad
        multi.instance_count = poses.size()
        for i in range(poses.size()):
            multi.set_instance_transform(i, poses[i])
        var batch := MultiMeshInstance3D.new()
        batch.name = "CeilingDescendingLight"
        batch.multimesh = multi
        batch.material_override = shaft
        batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        batch.set_meta("FX_NO_OUTLINE", true)
        batch.set_meta("sera_skip_common_id_outline", true)
        root.add_child(batch)
    var rotor := find_child("LeftRotatingCyanMaintenanceOptics", true, false) as Node3D
    if is_instance_valid(rotor):
        # The real rotor owns twelve visible segments, in two emitter batches.
        # Derive shafts from ALL their local transforms, not node-name matches
        # on the two proxy spotlights. Reuse the rotor so there is no lag.
        var canopy_poses: Array[Transform3D] = []
        for emitter_name in ["CyanRingSegments", "BrighterCyanRotationMarkers"]:
            var emitter := rotor.get_node_or_null(emitter_name) as MultiMeshInstance3D
            if emitter == null or emitter.multimesh == null:
                continue
            var source: MultiMesh = emitter.multimesh
            for i in range(source.instance_count):
                var optic: Transform3D = emitter.transform * source.get_instance_transform(i)
                var length: float = 2.5
                var width: float = optic.basis.x.length() / 0.62
                var at: Vector3 = optic.origin - Vector3.UP * (optic.basis.y.length() * 0.5 + length * 0.5 + 0.012)
                # The emitter's tangent determines the plane direction.
                # Different ring angles prevent all shafts being edge-on at once.
                var basis: Basis = optic.basis.orthonormalized().scaled_local(Vector3(width,length,1.0))
                canopy_poses.append(Transform3D(basis,at))
        if not canopy_poses.is_empty():
            var canopy_quad := QuadMesh.new()
            canopy_quad.size = Vector2.ONE
            var canopy_multi := MultiMesh.new()
            canopy_multi.transform_format = MultiMesh.TRANSFORM_3D
            canopy_multi.mesh = canopy_quad
            canopy_multi.instance_count = canopy_poses.size()
            for i in range(canopy_poses.size()):
                canopy_multi.set_instance_transform(i, canopy_poses[i])
            var canopy_batch := MultiMeshInstance3D.new()
            canopy_batch.name = "CanopyDescendingLightAllSegments"
            canopy_batch.multimesh = canopy_multi
            canopy_batch.material_override = _nexus_atmosphere_material(shader, 3, Color("#a6e9ff"), 0.23)
            canopy_batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
            canopy_batch.set_meta("FX_NO_OUTLINE", true)
            canopy_batch.set_meta("sera_skip_common_id_outline", true)
            rotor.add_child(canopy_batch)
    _apply_nexus_ambience()


# Both deferred builders may finish first; attach once, when both exist.
# The baked floor light already owns the exact top-face mesh and world UVs.
func _attach_nexus_floor_filter() -> void:
    if _ambience_floor_filter == null:
        return
    var deck := get_node_or_null("NexusDeckReferenceV3") as Node3D
    if not is_instance_valid(deck):
        return
    var baked := deck.get_node_or_null("BakedDeckIllumination") as MeshInstance3D
    if baked == null or baked.mesh == null or deck.has_node("DeckAtmosphereFilter"):
        return
    var overlay := MeshInstance3D.new()
    overlay.name = "DeckAtmosphereFilter"
    overlay.mesh = baked.mesh
    overlay.transform = baked.transform
    overlay.material_override = _ambience_floor_filter
    overlay.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    overlay.set_meta("FX_NO_OUTLINE", true)
    overlay.set_meta("sera_skip_common_id_outline", true)
    deck.add_child(overlay)


# Canonical placement updates the original selection clusters. Keep each
# haze on the overview camera's far side of its current equipment bounds.
func _refresh_nexus_haze_positions() -> void:
    for key in _ambience_hazes.keys():
        var plane := _ambience_hazes[key] as MeshInstance3D
        if not is_instance_valid(plane):
            continue
        var bounds := AABB()
        var found: bool = false
        for cluster in target_parts.get(key, []):
            for point_value in cluster:
                if not point_value is Vector3:
                    continue
                var point: Vector3 = point_value
                if not found:
                    bounds = AABB(point, Vector3.ZERO)
                    found = true
                else:
                    bounds = bounds.expand(point)
        plane.visible = found
        if not found:
            continue
        var center: Vector3 = bounds.get_center()
        var z: float = maxf(-27.22, bounds.position.z - 0.32)
        if key == "DEPLOYMENT":
            z = maxf(-27.22, center.z - 0.8)
        plane.position = Vector3(center.x, center.y, z)
        (plane.mesh as QuadMesh).size = Vector2(maxf(3.0,bounds.size.x*1.65),maxf(3.0,bounds.size.y*1.55))


# The common toon shader is unshaded, so changing Environment alone has no
# effect. Keep its authored palette, UVs and quantized normals, but use a
# scene-local lit variant. Never mutate shared resources used in combat/UI.
func _nexus_apply_practical_shading(node: Node, enable: bool, exhibit: bool = false) -> void:
    if node is GeometryInstance3D:
        var geometry := node as GeometryInstance3D
        var current := geometry.material_override as ShaderMaterial
        if not enable:
            if geometry.has_meta("nexus_unlit_original"):
                var original := geometry.get_meta("nexus_unlit_original") as ShaderMaterial
                if current != null and _nexus_lighting_shaders.values().has(current.shader):
                    geometry.material_override = original
                geometry.remove_meta("nexus_unlit_original")
        elif current != null and current.shader != null:
            var source_shader: Shader = current.shader
            # The view-space cel key already shades the exhibited armor.
            # A second Lambert pass would dim it when leaving CUSTOMIZE.
            if source_shader.resource_path.get_file().begins_with("sera_fullbody_material_shading") and not (
                    exhibit and bool(current.get_shader_parameter("character_cel"))):
                var shader_key: String = "%s:%s" % [source_shader.get_instance_id(), exhibit]
                var lit_shader := _nexus_lighting_shaders.get(shader_key) as Shader
                if lit_shader == null:
                    lit_shader = Shader.new()
                    lit_shader.code = source_shader.code.replace(
                        "render_mode unshaded,", "render_mode diffuse_lambert, specular_disabled,")
                    if exhibit:
                        # NEXUS exhibit only: deepen the directional band
                        # contrast without replacing equipped paint or lenses.
                        lit_shader.code = lit_shader.code.replace(
                            "multiplier = max(multiplier, scene_min_brightness);",
                            "multiplier = max(clamp((multiplier - 0.78) * 1.24 + 0.82, 0.48, 1.12), scene_min_brightness);")
                        # Preserve paint and flat face bands. This constant material
                        # fill compensates for double shading; it is not a Light3D.
                        lit_shader.code = lit_shader.code.replace(
                            "EMISSION = fx_emission;",
                            "EMISSION = fx_emission + shaded * 0.48;")
                    _nexus_lighting_shaders[shader_key] = lit_shader
                var material_key: String = "%s:%s" % [current.get_instance_id(), exhibit]
                var lit := _nexus_lighting_materials.get(material_key) as ShaderMaterial
                if lit == null:
                    lit = current.duplicate() as ShaderMaterial
                    lit.shader = lit_shader
                    for uniform_info in source_shader.get_shader_uniform_list():
                        var parameter: StringName = StringName(uniform_info.get("name", ""))
                        if parameter != &"":
                            var value = current.get_shader_parameter(parameter)
                            if value != null:
                                lit.set_shader_parameter(parameter, value)
                    _nexus_lighting_materials[material_key] = lit
                geometry.set_meta("nexus_unlit_original", current)
                geometry.material_override = lit
    for child in node.get_children():
        _nexus_apply_practical_shading(child, enable, exhibit)


func _nexus_fixture_spot(parent: Node3D, label: String, at: Vector3,
        direction: Vector3, tint: Color, energy: float, radius: float,
        angle: float) -> void:
    var lamp := SpotLight3D.new()
    lamp.name = label
    var aim := direction.normalized()
    var up := Vector3.UP if absf(aim.dot(Vector3.UP)) < 0.98 else Vector3.FORWARD
    lamp.transform = Transform3D(Basis.looking_at(aim, up), at)
    lamp.light_color = tint
    lamp.light_energy = energy
    # Native deck and machinery materials still have glossy specular lobes.
    # Practical illumination is diffuse only: no isolated camera-facing glints.
    lamp.light_specular = 0.0
    lamp.spot_range = radius
    lamp.spot_attenuation = 0.7
    lamp.spot_angle = angle
    lamp.spot_angle_attenuation = 1.1
    lamp.shadow_enabled = false
    parent.add_child(lamp)


func _nexus_fixture_center(part: Array) -> Vector3:
    return (_vec(part[1]) + _vec(part[2])) * (Modules.UNIT * 0.5)


func _nexus_stage_lights(fixtures: Node3D, rotor: Node3D, cyan: Color) -> void:
    if rotor != null:
        for part in Modules.MODULES["maintenance_canopy"]:
            if str(part[0]) not in ["Overhead cyan maintenance optic 0",
                    "Overhead cyan maintenance optic 6"]:
                continue
            var local_at: Vector3 = Vector3(0, 8.0, -8.95) + _nexus_fixture_center(part) - rotor.position
            _nexus_fixture_spot(rotor, "CanopyOptic", local_at + Vector3(0, -0.10, 0),
                Vector3(-local_at.x * 0.35, -1.0, -local_at.z * 0.35),
                cyan, 0.95, 7.5, 62.0)
    for side in [-1.0, 1.0]:
        var ring_radius := (STAGE_RING_INNER + STAGE_RING_OUTER) * 0.5
        var offset := Vector3(0.0, STAGE_RING_Y + 0.09, side * ring_radius)
        _nexus_fixture_spot(fixtures, "StageRing", SERA_STAGE_ORIGIN + offset,
            Vector3(0.0, 1.0, -offset.z * 0.5), cyan, 0.60, 3.0, 63.0)


func _nexus_practical_lights() -> void:
    var fixtures := Node3D.new()
    fixtures.name = "NexusPracticalLights"
    add_child(fixtures)
    var cyan := Color("#79dfff")
    var ice := Color("#c5efff")
    if _r6 != null:
        # Only the exhibit needs live illumination. Its two lamps rotate
        # with the R6 optics and the two lower emitters stay on the pad.
        var optics := _r6.root.get_node("LeftRotatingCyanMaintenanceOptics") as Node3D
        _nexus_stage_lights(fixtures, optics, cyan)
        return
    var baked_pools: Array[Dictionary] = []
    # Derive every major architectural light from the actual visible authored
    # emitter. Never use a midpoint between two lamps or a guessed world point.
    for part in Modules.MODULES["hangar_shell"]:
        var label: String = str(part[0])
        if NexusBulkheadRefit.suppresses_authored_part(label):
            continue
        var center := _nexus_fixture_center(part)
        center.x = _expanded_hangar_x(center.x)
        if label.begins_with("Recessed ceiling strip "):
            # Keep the lights nearest the display/terminals for actual
            # moving-body lighting. Remote strips illuminate the deck via
            # one baked texture, not a set of overlapping wide spotlights.
            if absf(center.z) <= 8.0:
                _nexus_fixture_spot(fixtures, "CeilingStrip", center + Vector3(0, -0.10, 0),
                    Vector3.DOWN, ice, 1.15, 11.0, 66.0)
            else:
                baked_pools.append({"at": Vector2(center.x, center.z),
                    "radius": 6.8, "color": ice, "strength": 0.095})
        elif label.begins_with("Column cyan datum lamp "):
            var inward := Vector3(-signf(center.x), 0, 0)
            _nexus_fixture_spot(fixtures, "ColumnLamp", center + inward * 0.12,
                inward, cyan, 0.46, 3.4, 65.0)
    # The rotating ring uses two opposite emitter positions; the continuous
    # luminous surface itself stays unchanged. The lights follow its rotor.
    var rotor: Node3D = find_child("LeftRotatingCyanMaintenanceOptics", true, false) as Node3D
    _nexus_stage_lights(fixtures, rotor, cyan)
    for part in Modules.MODULES["archive_mezzanine"]:
        if str(part[0]) not in ["Archive stair navigation seam 1",
                "Archive stair navigation seam 4"]:
            continue
        var at := Vector3(-4.95, 0, -9.90) + _nexus_fixture_center(part)
        _nexus_fixture_spot(fixtures, "StairGuide", at + Vector3(0, 0.07, 0.06),
            Vector3(0, 0.7, 1), cyan, 0.40, 1.9, 66.0)
    # Only visible floor lenses cast an upward pool. Never aim at the deck
    # from an arbitrary point in the walkway. Tiny LEDs remain self-emissive.
    for side in [-1.0, 1.0]:
        for z in [-5.6, 2.4]:
            baked_pools.append({"at": Vector2(side * 2.85, z),
                "radius": 1.15, "color": cyan, "strength": 0.13})
    # Actual gate warning and cyan entrance emitters, in gate-local space.
    var gate_basis := Basis(Vector3.UP, _gate_facing_yaw())
    for part in Modules.MODULES["deployment_gate"]:
        var label: String = str(part[0])
        if label not in ["Gate hazard top insert 1", "Gate hazard top insert 4",
                "Portal cyan vertical entrance blade -1", "Portal cyan vertical entrance blade 1"]:
            continue
        var at: Vector3 = GATE_ORIGIN + gate_basis * (_nexus_fixture_center(part) * GATE_SCALE)
        var warning: bool = label.begins_with("Gate hazard")
        var aim := gate_basis * Vector3(0, -0.85 if warning else 0.0, 1.0)
        _nexus_fixture_spot(fixtures, "GateEmitter", at + gate_basis * Vector3(0, 0, 0.10),
            aim, Color("#ffe2a0") if warning else cyan, 0.38 if warning else 0.60,
            2.8, 64.0)
    _nexus_attach_monitor_spill(self)
    # Bake once, after HUD entry; do not stall the NEXUS camera startup.
    _nexus_build_baked_deck_light.call_deferred(baked_pools)


# One world-aligned low-resolution illumination texture on the REAL upper
# deck faces. It is not a floating full-floor plane, so gaps, grilles and
# labels remain depth tested. No additional lights or viewport.
func _nexus_build_baked_deck_light(pools: Array[Dictionary]) -> void:
    var deck := get_node_or_null("NexusDeckReferenceV3") as Node3D
    if not is_instance_valid(deck) or pools.is_empty() or deck.has_node("BakedDeckIllumination"):
        return
    # The deck has fixed canonical geometry and these exact authored pools
    # are independent of the user's placement/light sliders. Reuse completed
    # resources, not the old scene overlay or its mutable material.
    if _nexus_deck_light_mesh != null and _nexus_deck_light_texture != null and pools == _nexus_deck_light_pools:
        _nexus_attach_baked_deck_light(deck, _nexus_deck_light_mesh, _nexus_deck_light_texture)
        return
    var low := Vector2(-9.85, -27.35)
    var span := Vector2(19.70, 51.80)
    var resolution := Vector2i(96, 256)
    var image := Image.create(resolution.x, resolution.y, false, Image.FORMAT_RGBA8)
    image.fill(Color(0, 0, 0, 1))
    for pool in pools:
        var center: Vector2 = pool["at"]
        var radius: float = pool["radius"]
        var tint: Color = pool["color"]
        var strength: float = pool["strength"]
        var pixels := Vector2(resolution)
        var begin := Vector2i(((center - Vector2.ONE * radius - low) / span * pixels).floor())
        var finish := Vector2i(((center + Vector2.ONE * radius - low) / span * pixels).ceil())
        for y in range(maxi(0, begin.y), mini(resolution.y, finish.y)):
            for x in range(maxi(0, begin.x), mini(resolution.x, finish.x)):
                var point: Vector2 = low + (Vector2(x, y) + Vector2(0.5, 0.5)) / pixels * span
                var fade: float = maxf(0.0, 1.0 - point.distance_squared_to(center) / (radius * radius))
                if fade <= 0.0:
                    continue
                var old: Color = image.get_pixel(x, y)
                var amount: float = fade * fade * strength
                image.set_pixel(x, y, Color(minf(1.0, old.r + tint.r * amount),
                    minf(1.0, old.g + tint.g * amount), minf(1.0, old.b + tint.b * amount), 1.0))
        # Spread startup work over frames, never block camera input.
        await get_tree().process_frame
        if not is_instance_valid(deck) or not is_inside_tree():
            return
    var vertices := PackedVector3Array()
    var uv := PackedVector2Array()
    var face_cache: Dictionary = {}
    for child in deck.get_children():
        if not child is MultiMeshInstance3D:
            continue
        var batch := child as MultiMeshInstance3D
        var label: String = str(batch.name)
        if not label.begins_with("Deck_armor_") and not label.begins_with("Deck_wedge_"):
            continue
        var multi: MultiMesh = batch.multimesh
        if multi == null or multi.mesh == null:
            continue
        var key: int = multi.mesh.get_instance_id()
        if not face_cache.has(key):
            face_cache[key] = multi.mesh.get_faces()
        var faces: PackedVector3Array = face_cache[key]
        for index in range(multi.instance_count):
            var pose: Transform3D = batch.transform * multi.get_instance_transform(index)
            for i in range(0, faces.size() - 2, 3):
                var a: Vector3 = pose * faces[i]
                var b: Vector3 = pose * faces[i + 1]
                var c: Vector3 = pose * faces[i + 2]
                # Only real top plates; no overlay on underside or sidewalls.
                if minf(a.y, minf(b.y, c.y)) < 0.145:
                    continue
                var normal: Vector3 = (b - a).cross(c - a)
                if normal.length_squared() < 0.000000001 or absf(normal.normalized().y) < 0.70:
                    continue
                for point in [a, b, c]:
                    vertices.append(point + Vector3(0, 0.0015, 0))
                    uv.append((Vector2(point.x, point.z) - low) / span)
        await get_tree().process_frame
        if not is_instance_valid(deck) or not is_inside_tree():
            return
    if vertices.is_empty():
        return
    var arrays: Array = []
    arrays.resize(Mesh.ARRAY_MAX)
    arrays[Mesh.ARRAY_VERTEX] = vertices
    arrays[Mesh.ARRAY_TEX_UV] = uv
    var mesh := ArrayMesh.new()
    mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
    var texture := ImageTexture.create_from_image(image)
    _nexus_deck_light_mesh = mesh
    _nexus_deck_light_texture = texture
    _nexus_deck_light_pools = pools.duplicate(true)
    _nexus_attach_baked_deck_light(deck, mesh, texture)


func _nexus_attach_baked_deck_light(deck: Node3D, mesh: ArrayMesh, texture: Texture2D) -> void:
    if not is_instance_valid(deck) or deck.has_node("BakedDeckIllumination"):
        return
    var material := StandardMaterial3D.new()
    material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
    material.cull_mode = BaseMaterial3D.CULL_DISABLED
    material.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
    material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
    material.texture_repeat = false
    material.albedo_texture = texture
    material.render_priority = -40 # before the shared black ink (-30)
    var overlay := MeshInstance3D.new()
    overlay.name = "BakedDeckIllumination"
    overlay.mesh = mesh
    overlay.material_override = material
    overlay.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    overlay.set_meta("FX_NO_OUTLINE", true)
    overlay.set_meta("sera_skip_common_id_outline", true)
    deck.add_child(overlay)
    _attach_nexus_floor_filter()


func _nexus_attach_monitor_spill(node: Node) -> void:
    if node is MeshInstance3D:
        var monitor := node as MeshInstance3D
        if monitor.has_meta("monitor_id"):
            var screen := monitor.mesh as QuadMesh
            var width: float = screen.size.x if screen != null else 0.8
            # Project forward/down from the actual screen, onto the controls.
            # A short range prevents light from leaking onto the distant floor.
            _nexus_fixture_spot(monitor, "ScreenSpill", Vector3(0, -0.05, 0.05),
                Vector3(0, -0.65, 1), Color("#83ddff"), 0.55,
                clampf(width * 1.0, 0.8, 1.5), 62.0)
        elif monitor.name == "DeploymentReadoutReticleAndStatus":
            var center: Vector3 = monitor.get_aabb().get_center()
            _nexus_fixture_spot(monitor, "ScreenSpill", center + Vector3(0, 0, 0.06),
                Vector3(0, -0.55, 1), Color("#83ddff"), 0.48, 1.3, 62.0)
    for child in node.get_children():
        _nexus_attach_monitor_spill(child)


func _vec(a: Array) -> Vector3:
    return Vector3(float(a[0]), float(a[1]), float(a[2]))

func _module(name: String, at: Vector3, yaw: float = 0.0, scale_factor: float = 1.0, height_factor: float = 1.0) -> void:
    if not Modules.MODULES.has(name):
        push_error("Missing Blockbench module: " + name)
        return
    var parent_basis := Basis(Vector3.UP, yaw)
    var selected_shape := ""
    match name:
        "system_console":
            selected_shape = "SYSTEM"
        "training_console":
            selected_shape = "TRAINING"
        "data_bank":
            selected_shape = "DATA ARCHIVE"
        "deployment_gate":
            selected_shape = "DEPLOYMENT"
    var silhouette_parts: Array = target_parts.get(selected_shape, [])
    var authored_parts: Array = _nexus_console_authored_parts(name)
    if authored_parts.is_empty():
        push_warning("NEXUS console refinement returned no parts; restoring authored module: " + name)
        authored_parts = Modules.MODULES[name]
    for part in authored_parts:
        if WorldMonitors.replaces_screen_marks(str(part[0])):
            continue
        # The floor foundation remains as authored. Suppress only the old
        # tiles, stripes, light sockets and grate boxes replaced by the new
        # depth-occluding reference deck, avoiding double/z-fighting surfaces.
        if name == "hangar_shell" and _is_replaced_nexus_deck_part(String(part[0])):
            continue
        if name == "hangar_shell" and NexusBulkheadRefit.suppresses_authored_part(
                str(part[0])):
            continue
        var part_label: String = str(part[0])
        if name == "maintenance_canopy" and (part_label.begins_with("Overhead twelve-panel working armature ") or part_label.begins_with("Underhang tool nozzle ")):
            continue
        # The actual cyan optics now rotate left as a shared group.
        if name == "maintenance_canopy" and str(part[0]).begins_with(
                "Overhead cyan maintenance optic "):
            continue
        var stretch := Vector3(1.0, height_factor, 1.0)
        var lo: Vector3 = _vec(part[1]) * Modules.UNIT * scale_factor * stretch
        var hi: Vector3 = _vec(part[2]) * Modules.UNIT * scale_factor * stretch
        if name == "hangar_shell":
            # Nonlinear side-bay stretch: central posts and center stage keep
            # their authored shape, while wall frames, beams and deck foundation
            # widen coherently without adding meshes or another draw path.
            lo.x = _expanded_hangar_x(lo.x)
            hi.x = _expanded_hangar_x(hi.x)
        var rot: Vector3 = _vec(part[4]) * (PI / 180.0)
        var basis: Basis = (parent_basis * Basis.from_euler(rot)).scaled_local(hi - lo)
        var transform := Transform3D(basis, at + parent_basis * ((lo + hi) * 0.5))
        # Module-level hit flag keeps ornamental trim out of touch outlines.
        # Backward-compatible with five-field historical cuboids.
        var part_hit: bool = part.size() < 7 or bool(part[6])
        if not selected_shape.is_empty() and part_hit:
            var corners := PackedVector3Array()
            for ix in [-0.5, 0.5]:
                for iy in [-0.5, 0.5]:
                    for iz in [-0.5, 0.5]:
                        corners.append(transform * Vector3(ix, iy, iz))
            silhouette_parts.append(corners)
        # The old hit/selection corners above remain authoritative. Only the
        # three-dimensional BOX render is replaced by the machined unit.
        if name == "training_console" and _is_replaced_training_side_part(String(part[0])):
            continue
        var index: int = int(part[3])
        # Small trims, deck seams, LEDs and other decorative surfaces have
        # no independent 2px polygon edge. Only authored primary armor does.
        # The legacy five-field modules still use their original ink behavior.
        var no_stroke: bool = part.size() >= 6 and not bool(part[5])
        var batch_key: int = index + (100 if no_stroke else 0)
        # Separate distant structure from interactive equipment, even when
        # both use the same authored palette index. Keep canonical refs intact.
        if name == "hangar_shell":
            batch_key += 200
            # Static architecture value groups; keep emissive batches unchanged.
            # Offset is a multiple of 2000, preserving palette and ink decoding.
            if index not in [5, 6, 7]:
                if lo.y >= 8.0:
                    batch_key += 2000000
                elif hi.y <= 0.5:
                    batch_key += 2002000
        elif not selected_shape.is_empty() and part_hit and not no_stroke and index in [2, 3, 4]:
            # Give each interactive machine its own restrained paint family.
            match selected_shape:
                "SYSTEM":
                    batch_key += 400
                "TRAINING":
                    batch_key += 600
                "DATA ARCHIVE":
                    batch_key += 800
                "DEPLOYMENT":
                    batch_key += 1000
        batch_key = _nexus_panel_group_key(batch_key, str(part[0]), hi - lo)
        var instances: Array = batch_data.get(batch_key, [])
        instances.append(transform)
        var roles: Array = _nexus_batch_roles.get(batch_key, [])
        roles.append(2 if not selected_shape.is_empty() else 4)
        _nexus_batch_roles[batch_key] = roles
        if selected_shape in ["SYSTEM", "TRAINING", "DATA ARCHIVE"]:
            var refs: Array = canonical_core_refs.get(selected_shape, [])
            refs.append({"batch_key": batch_key, "index": instances.size() - 1,
                "transform": transform})
            canonical_core_refs[selected_shape] = refs
        elif selected_shape == "DEPLOYMENT" and part_hit:
            gate_render_refs.append({"batch_key": batch_key, "index": instances.size() - 1})
        batch_data[batch_key] = instances
    if not selected_shape.is_empty():
        target_parts[selected_shape] = silhouette_parts
    WorldMonitors.attach_blockbench(self,name,at,yaw,scale_factor,height_factor,"NEXUS",authored_parts)



# Fixed NEXUS-only monitor layouts. All original non-monitor components
# are copied intact from the authored modules. No runtime typed-array
# conversion or procedural monitor assembly can interrupt body generation.
const NEXUS_MOUNTED_MONITOR_MODULES = {
    "system_console": [
        ["SYSTEM armored floor stand",[-8.1,0.1,-5.5],[8.1,4.7,5.5],2,[0,0,0],true,true],
        ["SYSTEM service power case",[-6.6,2.5,-5.8],[-1.4,11.3,1.2],3,[0,0,0],true,true],
        ["SYSTEM support one-piece narrow spine",[-4.75,5.8,-5.05],[4.75,14.8,1.45],3,[0,0,0],true,true],
        ["SYSTEM blue operational screen",[-7.8,13.65,0.6],[7.8,20.95,1.28],7,[-12,0,0],false,true],
        ["SYSTEM sloped deep keyboard cockpit",[-9,8.9,1],[9,11.5,10.2],3,[17,0,0],true,true],
        ["SYSTEM keyboard recessed panel",[-7.7,11.1,4.95],[7.7,12.1,10.45],1,[17,0,0],false,false],
        ["SYSTEM tactile control grid 0",[-6.8,12.12,8.1],[-5.6,12.52,9.5],5,[0,0,0],false,false],
        ["SYSTEM tactile control grid 1",[-5,12.12,8.1],[-3.8,12.52,9.5],4,[0,0,0],false,false],
        ["SYSTEM tactile control grid 2",[-3.2,12.12,8.1],[-2,12.52,9.5],4,[0,0,0],false,false],
        ["SYSTEM tactile control grid 3",[-1.4,12.12,8.1],[-0.2,12.52,9.5],5,[0,0,0],false,false],
        ["SYSTEM tactile control grid 4",[0.4,12.12,8.1],[1.6,12.52,9.5],4,[0,0,0],false,false],
        ["SYSTEM tactile control grid 5",[2.2,12.12,8.1],[3.4,12.52,9.5],4,[0,0,0],false,false],
        ["SYSTEM tactile control grid 6",[4,12.12,8.1],[5.2,12.52,9.5],5,[0,0,0],false,false],
        ["SYSTEM tactile control grid 7",[5.8,12.12,8.1],[7,12.52,9.5],4,[0,0,0],false,false],
        ["SYSTEM display thin telemetry 0",[-6.25,13.66,0.62],[2.25,13.94,1.02],5,[0,0,0],false,false],
        ["SYSTEM display thin telemetry 1",[-5.25,15.36,0.62],[1.25,15.64,1.02],5,[0,0,0],false,false],
        ["SYSTEM display thin telemetry 2",[-4.25,17.06,0.62],[0.25,17.34,1.02],5,[0,0,0],false,false],
        ["SYSTEM auxiliary angled slim right readout",[5.35,7.1,4.6],[10.05,10.7,7.6],4,[12,0,0],true,false],
        ["SYSTEM lower solid glowing fuse",[-4.5,2.5,2.8],[-2.1,5.9,4],5,[0,0,0],false,false],
        ["SYSTEM side reinforcing plate -0.66",[-7.55,1,0.8],[-5.65,8,4.8],4,[0,0,0],true,false],
        ["SYSTEM side reinforcing plate 0.66",[5.65,1,0.8],[7.55,8,4.8],4,[0,0,0],true,false],
        ["SYSTEM enclosed rear power trunk",[-6.5,3.8,-5.9],[-3.5,9.5,-4.4],3,[0,0,0],false,false],
        ["SYSTEM power trunk upper gland",[-6.75,9.1,-6.05],[-3.25,9.8,-4.25],4,[0,0,0],false,false],
        ["SYSTEM power trunk foot flange",[-6.8,3.75,-5.95],[-3.2,4.5,-3.8],4,[0,0,0],false,false],
        ["SYSTEM monitor rear housing",[-8.35,12.76942,-2.07525],[8.35,21.16942,0.84475],2,[-12,0,0],false,true],
        ["SYSTEM monitor side bezel",[-8.375,13.06258,0.29393],[-7.775,21.46258,1.23393],4,[-12,0,0],false,true],
        ["SYSTEM monitor horizontal bezel",[-7.825,13.12335,1.10999],[7.825,13.72335,2.04999],4,[-12,0,0],false,true],
        ["SYSTEM monitor side bezel",[7.775,13.06258,0.29393],[8.375,21.46258,1.23393],4,[-12,0,0],false,true],
        ["SYSTEM monitor horizontal bezel",[-7.825,20.80181,-0.52212],[7.825,21.40181,0.41788],4,[-12,0,0],false,true],
        ["SYSTEM attached status lamp",[-7.176,21.21123,0.32171],[7.176,21.65123,0.70171],5,[-12,0,0],false,false],
        ["SYSTEM monitor load bearing mount",[-3.5,10.82746,-1.78016],[3.5,14.02746,0.61984],3,[-12,0,0],false,true],
        ["SYSTEM attached monitor bracket",[-8.84,14.44168,-1.17486],[-8.1,18.59168,0.97514],3,[-12,0,0],false,true],
        ["SYSTEM I O block",[-8.78,15.16695,1.0588],[-8.16,16.51695,1.3388],1,[-12,0,0],false,false],
        ["SYSTEM I O socket",[-8.63,15.37669,1.41949],[-8.31,15.53669,1.48949],4,[-12,0,0],false,false],
        ["SYSTEM I O socket",[-8.63,15.76795,1.33632],[-8.31,15.92795,1.40632],4,[-12,0,0],false,false],
        ["SYSTEM I O socket",[-8.63,16.15921,1.25316],[-8.31,16.31921,1.32316],4,[-12,0,0],false,false],
        ["SYSTEM attached monitor bracket",[8.1,14.44168,-1.17486],[8.84,18.59168,0.97514],3,[-12,0,0],false,true],
        ["SYSTEM I O block",[8.16,15.16695,1.0588],[8.78,16.51695,1.3388],1,[-12,0,0],false,false],
        ["SYSTEM I O socket",[8.31,15.37669,1.41949],[8.63,15.53669,1.48949],4,[-12,0,0],false,false],
        ["SYSTEM I O socket",[8.31,15.76795,1.33632],[8.63,15.92795,1.40632],4,[-12,0,0],false,false],
        ["SYSTEM I O socket",[8.31,16.15921,1.25316],[8.63,16.31921,1.32316],4,[-12,0,0],false,false]
    ],
    "training_console": [
        ["TRAINING compact octagonal base",[-6.85,-0.05,-5.85],[6.85,4.05,5.85],1,[0,0,0],true,true],
        ["TRAINING upright armored body",[-5.5,2.45,-5.5],[5.5,15.95,2.7],3,[0,0,0],true,true],
        ["TRAINING deep cyan screen",[-5.9,16.3,0.99],[2.9,25.7,1.65],7,[-17,0,0],false,true],
        ["TRAINING angled command keyboard",[-6.3,10.75,0.6],[4.3,12.85,9],3,[20,0,0],true,true],
        ["TRAINING nonmirrored upper controls 0",[-5.55,12.55,7],[-4.25,13.25,8.6],4,[0,0,0],false,false],
        ["TRAINING nonmirrored upper controls 1",[-3.45,12.55,7],[-2.15,13.25,8.6],5,[0,0,0],false,false],
        ["TRAINING nonmirrored upper controls 2",[-1.35,12.55,7],[-0.05,13.25,8.6],4,[0,0,0],false,false],
        ["TRAINING nonmirrored upper controls 3",[0.75,12.55,7],[2.05,13.25,8.6],4,[0,0,0],false,false],
        ["TRAINING nonmirrored upper controls 4",[2.85,12.55,7],[4.15,13.25,8.6],4,[0,0,0],false,false],
        ["TRAINING right projecting sensor equipment tower",[6.25,5.55,-5.15],[9.75,20.85,-0.45],3,[0,0,11],true,true],
        ["TRAINING right lateral data display",[6,12.9,0],[10.2,18.7,1.2],7,[0,0,0],false,true],
        ["TRAINING lateral analyzer bar 0",[6.7,13.8,1.15],[9.5,14.2,1.55],5,[0,0,0],false,false],
        ["TRAINING lateral analyzer bar 1",[6.7,15.4,1.15],[9.5,15.8,1.55],5,[0,0,0],false,false],
        ["TRAINING lateral analyzer bar 2",[6.7,17,1.15],[9.5,17.4,1.55],5,[0,0,0],false,false],
        ["TRAINING equipment side vent",[2.55,1.9,4.05],[5.85,7.1,5.15],2,[0,0,0],false,false],
        ["TRAINING cooling louver 0",[3,3.23,5.15],[5.4,3.58,5.45],0,[0,0,0],false,false],
        ["TRAINING cooling louver 1",[3,4.63,5.15],[5.4,4.98,5.45],0,[0,0,0],false,false],
        ["TRAINING cooling louver 2",[3,6.03,5.15],[5.4,6.38,5.45],0,[0,0,0],false,false],
        ["TRAINING integrated left service housing",[-7.35,3.6,-3.8],[-4.85,9.7,1.9],3,[0,0,0],true,true],
        ["TRAINING sealed left service cover",[-7.15,5,1.75],[-5,8.9,2.2],4,[0,0,0],false,false],
        ["TRAINING recessed emergency switch carrier",[-7.1,8,2.15],[-5.1,9.1,2.55],1,[0,0,0],false,false],
        ["TRAINING recessed emergency switch",[-6.65,8.25,2.5],[-5.55,8.85,2.8],6,[0,0,0],false,false],
        ["TRAINING monitor rear housing",[-6.48,15.25513,-1.66052],[3.48,25.81513,1.25948],2,[-17,0,0],false,true],
        ["TRAINING monitor side bezel",[-6.505,15.66737,0.67787],[-5.875,26.22737,1.61787],4,[-17,0,0],false,true],
        ["TRAINING monitor horizontal bezel",[-5.925,15.86041,2.1368],[2.925,16.49041,3.0768],4,[-17,0,0],false,true],
        ["TRAINING monitor side bezel",[2.875,15.66737,0.67787],[3.505,26.22737,1.61787],4,[-17,0,0],false,true],
        ["TRAINING monitor horizontal bezel",[-5.925,25.40433,-0.78107],[2.925,26.03433,0.15893],4,[-17,0,0],false,true],
        ["TRAINING attached status lamp",[-5.548,25.891,0.02752],[2.548,26.331,0.40752],5,[-17,0,0],false,false],
        ["TRAINING monitor load bearing mount",[-4.3,13.38071,-0.65395],[1.3,16.58071,1.74605],3,[-17,0,0],false,true],
        ["TRAINING attached tracking sensor pod",[-7.26,18.84697,-0.86718],[-6.26,22.54697,1.18282],3,[-17,0,0],false,true],
        ["TRAINING sensor face",[-7.12,20.22896,1.09694],[-6.4,21.77896,1.22694],1,[-17,0,0],false,false],
        ["TRAINING tracking optic",[-6.94,20.46493,1.34255],[-6.58,20.69493,1.42255],5,[-17,0,0],false,false],
        ["TRAINING tracking optic",[-6.94,21.13435,1.13789],[-6.58,21.36435,1.21789],5,[-17,0,0],false,false],
        ["TRAINING attached tracking sensor pod",[3.26,18.84697,-0.86718],[4.26,22.54697,1.18282],3,[-17,0,0],false,true],
        ["TRAINING sensor face",[3.4,20.22896,1.09694],[4.12,21.77896,1.22694],1,[-17,0,0],false,false],
        ["TRAINING tracking optic",[3.58,20.46493,1.34255],[3.94,20.69493,1.42255],5,[-17,0,0],false,false],
        ["TRAINING tracking optic",[3.58,21.13435,1.13789],[3.94,21.36435,1.21789],5,[-17,0,0],false,false]
    ]
}


func _nexus_console_authored_parts(module_name: String) -> Array:
    var authored: Array = Modules.MODULES[module_name]
    if NEXUS_MOUNTED_MONITOR_MODULES.has(module_name):
        authored = NEXUS_MOUNTED_MONITOR_MODULES[module_name]
    if module_name == "deployment_gate":
        var fitted: Array = []
        for value in authored:
            var part: Array = value
            if str(part[0]).begins_with("Outward sloped portal half-chevron"):
                # Closed, seated drive cover instead of a skewed piece
                # projecting from the side of the load-bearing pillar.
                var side: float = -1.0 if str(part[0]).ends_with("-1") else 1.0
                var lo: float = -19.8 if side < 0.0 else 17.4
                var hi: float = -17.4 if side < 0.0 else 19.8
                fitted.append(["Portal integrated drive cover "+str(side),
                    [lo,23.5,0.15],[hi,48.5,6.65],3,[0,0,0],true,true])
                fitted.append(["Portal drive cover inset "+str(side),
                    [lo+0.34,27.0,6.57],[hi-0.34,45.5,7.1],1,[0,0,0],false,true])
            else:
                fitted.append(part)
        # Source units (0.1m before gate scaling). All casings overlap the
        # original pillar at x=18.3 and stay outside the sliding leaf channel.
        # Left: cooling manifold; right: power and interlock distribution.
        for side in [-1.0,1.0]:
            var x0: float = -25.0 if side < 0.0 else 17.65
            var x1: float = -17.65 if side < 0.0 else 25.0
            var center: float = (x0+x1)*0.5
            var role: String = "Thermal" if side < 0.0 else "Interlock"
            fitted.append(["Gate "+role+" load case",[x0,3.5,-2.8],[x1,41.4,6.5],3,[0,0,0],true,true])
            fitted.append(["Gate "+role+" lower mounting foot",[x0-0.15,0,-3.6],[x1+0.15,4.2,8.1],2,[0,0,0],true,true])
            fitted.append(["Gate "+role+" upper shoulder",[x0+0.45,40.8,-2.2],[x1-0.45,44.0,6.1],2,[0,0,0],true,true])
            fitted.append(["Gate "+role+" recessed face",[x0+0.75,8.0,6.45],[x1-0.75,37.0,7.0],1,[0,0,0],false,true])
            if side < 0.0:
                for i in range(9):
                    var y: float = 10.0+float(i)*2.9
                    fitted.append(["Gate thermal heat exchanger fin "+str(i),[x0+1.0,y,6.95],[x1-1.0,y+0.8,7.65],4,[0,0,0],false,true])
                fitted.append(["Gate coolant pressure strip",[center-1.9,34.7,7.0],[center+1.9,35.5,7.52],5,[0,0,0],false,true])
            else:
                for i in range(3):
                    var y: float = 10.0+float(i)*8.1
                    fitted.append(["Gate interlock power cartridge "+str(i),[x0+1.0,y,6.9],[x1-1.0,y+5.9,7.65],2,[0,0,0],true,true])
                    fitted.append(["Gate cartridge status "+str(i),[center+0.65,y+4.5,7.6],[center+1.7,y+5.0,7.85],5 if i!=2 else 6,[0,0,0],false,true])
            for y in [6.0,39.1]:
                fitted.append(["Gate "+role+" fastener",[center-0.48,y,6.45],[center+0.48,y+0.92,7.15],4,[0,0,0],false,true])
        return fitted
    if not module_name in ["system_console", "training_console", "data_bank"]:
        return authored
    var result: Array = []
    var desks: Array = []
    for part in authored:
        var label: String = str(part[0])
        if label.begins_with("SYSTEM tactile control grid") or label.begins_with("TRAINING nonmirrored upper controls") or label.begins_with("Archive keyboard luminous key"):
            continue
        if label == "SYSTEM keyboard recessed panel" or label == "TRAINING angled command keyboard" or label.begins_with("Archive flat control shelf"):
            desks.append(part)
        result.append(part)
    for desk in desks:
        var lo: Vector3 = _vec(desk[1])
        var hi: Vector3 = _vec(desk[2])
        var center: Vector3 = (lo + hi) * 0.5
        var size: Vector3 = hi - lo
        var angle: Vector3 = _vec(desk[4])
        var basis := Basis.from_euler(angle * (PI / 180.0))
        # A key's position is on the local top face; rotate its center
        # and its own cuboid by the same authored desk orientation.
        if module_name == "system_console":
            # A compact 45-key industrial keyboard: three full rows plus
            # a bottom row with a wide space bar. All keys follow the
            # existing dark keyboard plane and share the old render batches.
            for row in range(3):
                for col in range(12):
                    var key_x: float = (float(col) - 5.5) * 1.13
                    var key_z: float = -1.78 + float(row) * 1.13
                    var palette: int = 4 if row == 0 else 3
                    if row == 0 and col == 0:
                        palette = 5
                    elif row == 0 and col == 11:
                        palette = 6
                    _nexus_desk_key(result, desk, center, size, basis,
                        Vector2(key_x / size.x, key_z / size.z),
                        Vector3(0.91,0.23,0.88), palette)
            for side in [-1.0, 1.0]:
                for col in range(4):
                    var key_x: float = side * (2.89 + float(col) * 1.13)
                    _nexus_desk_key(result, desk, center, size, basis,
                        Vector2(key_x / size.x, 1.64 / size.z),
                        Vector3(0.91,0.23,0.88), 4)
            _nexus_desk_key(result, desk, center, size, basis,
                Vector2(0.0,1.64 / size.z), Vector3(4.65,0.25,0.88), 4)
        elif module_name == "training_console":
            # The faceted worktop's upper ring is 83% of its original
            # footprint. Fit the dark inset plate inside that ring.
            var plate_size := Vector3(size.x * 0.80, 0.30, size.z * 0.76)
            _nexus_desk_key(result, desk, center, size, basis, Vector2.ZERO,
                plate_size, 1, 0.0, "TRAINING dark control face")
            # The plate sinks 0.045 units into the casting; every control
            # starts from the actual exposed top, not the cream housing.
            var plate_center: Vector3 = center + basis * Vector3(0,
                size.y * 0.5 + plate_size.y * 0.5 - 0.045, 0)
            for row in range(2):
                for col in range(3):
                    var tint: int = 4
                    if row == 0 and col == 0:
                        tint = 5
                    elif row == 1 and col == 2:
                        tint = 6
                    _nexus_desk_key(result, desk, plate_center, plate_size, basis,
                        Vector2(-0.34 + float(col)*0.135, -0.26 + float(row)*0.26),
                        Vector3(0.85,0.28,0.96), tint)
            _nexus_desk_key(result, desk, plate_center, plate_size, basis,
                Vector2(-0.25,0.30), Vector3(2.1,0.24,0.85), 4)
            _nexus_desk_key(result, desk, plate_center, plate_size, basis,
                Vector2(0.02,0.30), Vector3(0.86,0.30,0.85), 5)
            # Right-hand flight stick: stepped metal mount, rubber gaiter,
            # shaft, substantial grip and small amber thumb switch.
            # All components overlap their supporting face by 0.045 units.
            var stick_at := Vector2(0.28,-0.025)
            _nexus_desk_key(result, desk, plate_center, plate_size, basis,
                stick_at, Vector3(2.35,0.30,2.42), 3, 0.0, "TRAINING stick mounting flange")
            _nexus_desk_key(result, desk, plate_center, plate_size, basis,
                stick_at, Vector3(1.64,0.35,1.70), 0, 0.255, "TRAINING rubber gaiter")
            _nexus_desk_key(result, desk, plate_center, plate_size, basis,
                stick_at, Vector3(0.57,1.88,0.60), 4, 0.56, "TRAINING stick shaft")
            _nexus_desk_key(result, desk, plate_center, plate_size, basis,
                stick_at, Vector3(1.15,1.32,1.02), 1, 1.87, "TRAINING stick grip")
            _nexus_desk_key(result, desk, plate_center, plate_size, basis,
                stick_at, Vector3(1.25,0.22,1.12), 3, 3.145, "TRAINING stick head")
            _nexus_desk_key(result, desk, plate_center, plate_size, basis,
                stick_at + Vector2(0.0,0.025), Vector3(0.42,0.18,0.40),
                6, 3.32, "TRAINING stick thumb switch")
        else:
            # Archive: discrete numbered retrieval keys and a long read bar.
            for col in range(4):
                _nexus_desk_key(result, desk, center, size, basis,
                    Vector2(-0.31 + float(col)*0.19, -0.20),
                    Vector3(1.23,0.23,1.06), 4)
            _nexus_desk_key(result, desk, center, size, basis,
                Vector2(-0.10,0.22), Vector3(4.0,0.23,1.00), 5)
            _nexus_desk_key(result, desk, center, size, basis,
                Vector2(0.29,0.22), Vector3(1.12,0.28,1.0), 6)
    return result


func _nexus_desk_key(result: Array, desk: Array, center: Vector3, size: Vector3,
        basis: Basis, uv: Vector2, dimensions: Vector3, palette: int,
        lift: float = 0.0, label: String = "NEXUS fitted tactile control") -> void:
    var local := Vector3(uv.x * size.x,
        size.y * 0.5 + dimensions.y * 0.5 - 0.045 + lift, uv.y * size.z)
    var at: Vector3 = center + basis * local
    var lo: Vector3 = at - dimensions * 0.5
    var hi: Vector3 = at + dimensions * 0.5
    result.append([label, [lo.x,lo.y,lo.z],
        [hi.x,hi.y,hi.z], palette, desk[4], false, false])


func _expanded_hangar_x(x: float) -> float:
    var added: float = maxf(absf(x) - HANGAR_SIDE_WIDEN_START, 0.0)
    if added <= 0.0:
        return x
    return x + (1.0 if x > 0.0 else -1.0) * (
        added * HANGAR_SIDE_WIDEN_RATIO)


func _is_replaced_training_side_part(part_name: String) -> bool:
    return part_name == "TRAINING right projecting sensor equipment tower" or (
        part_name == "TRAINING equipment side vent") or (
        part_name.begins_with("TRAINING cooling louver "))


func _is_replaced_nexus_deck_part(part_name: String) -> bool:
    for prefix in [
            "Deck darker lateral service inset",
            "Broad forged deck panel",
            "Panel access reveal",
            "Transverse center walkway seam",
            "Longitudinal recessed floor tramline",
            "Longitudinal floor amber protection lane",
            "Hazard dash",
            "Floor blue guide chassis",
            "Floor inset luminaire",
            "Wide maintenance drain"]:
        if part_name.begins_with(prefix):
            return true
    return false


func _gate_facing_yaw() -> float:
    # The Blockbench gate faces along local +Z. Point that normal at SERA's stage,
    # not away from the camera (positive yaw would point to the right).
    var toward_sera: Vector3 = SERA_STAGE_ORIGIN - GATE_ORIGIN
    # Keep the enlarged portal clear of the central tower in the overview.
    # Its outer cheek remains inside the right-hand wall bay.
    return clampf(atan2(toward_sera.x, toward_sera.z),
        deg_to_rad(-16.0), deg_to_rad(16.0))

func _gate_light_quad(parent: Node3D, label: String, local_pos: Vector3,
        dimensions: Vector2, tint: Color, emission_strength: float,
        horizontal: bool = false) -> void:
    var surface := MeshInstance3D.new()
    surface.name = label
    var shape := QuadMesh.new()
    shape.size = dimensions
    surface.mesh = shape
    surface.position = local_pos
    if horizontal:
        surface.rotation.x = -PI * 0.5
    surface.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    surface.set_meta("FX_NO_OUTLINE", true)
    var light_material := StandardMaterial3D.new()
    light_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    light_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    # The gate lightspill must blend AFTER the NEXUS's dedicated ID ink.
    light_material.render_priority = RENDER_ORDER.FACILITY_VFX_FOREGROUND
    light_material.cull_mode = BaseMaterial3D.CULL_DISABLED
    light_material.albedo_color = tint
    light_material.emission_enabled = true
    light_material.emission = Color(tint.r, tint.g, tint.b)
    light_material.emission_energy_multiplier = emission_strength
    surface.material_override = light_material
    parent.add_child(surface)

func _deployment_gate_lightspill() -> void:
    # Reuse exactly the same position and rotation as the authored gate.
    # The visible opening faces the central maintenance stage.
    var portal := Node3D.new()
    portal.name = "DeploymentGateLightspill"
    portal.position = GATE_ORIGIN
    portal.rotation.y = _gate_facing_yaw()
    portal.scale = Vector3.ONE * GATE_SCALE
    add_child(portal)

    # Two static emissive planes simulate depth behind the open gate.
    # Deliberately no bloom, fog, volumetrics, particles or extra shadows.
    _gate_light_quad(portal, "DeepBlueBacklight",
        Vector3(0.0, 3.00, -2.25), Vector2(2.25, 3.95),
        Color(0.30, 0.75, 1.00, 0.66), 2.10)
    _gate_light_quad(portal, "DiffusedAperture",
        Vector3(0.0, 2.36, -1.00), Vector2(2.65, 4.45),
        Color(0.20, 0.65, 1.00, 0.18), 1.25)

    # Narrow light pools extend from the doorway into the hangar floor.
    _gate_light_quad(portal, "ThresholdGlow",
        Vector3(0.0, 0.20, 0.72), Vector2(1.70, 1.70),
        Color(0.36, 0.83, 1.00, 0.31), 1.35, true)
    # Seat the existing spill plane on the new ramp, not on a horizontal
    # plane intersecting the steel. Portal coordinates are scaled.
    var start: float = NexusDeploymentWallDock.RAMP_START
    var end: float = NexusDeploymentWallDock.RAMP_END
    var top: float = NexusDeploymentWallDock.threshold_height(GATE_SCALE)
    var foot: float = NexusDeploymentWallDock.DECK_HEIGHT-GATE_ORIGIN.y
    var slope: float = (foot-top)/(end-start)
    var spill_z: float = start+1.12
    var spill_y: float = top+slope*(spill_z-start)+0.018
    _gate_light_quad(portal, "SpillOnFloor",
        Vector3(0.0,spill_y,spill_z)/GATE_SCALE,
        Vector2(1.18,1.65),Color(0.24,0.68,1.00,0.15),0.90,true)
    var spill := portal.get_node_or_null("SpillOnFloor") as MeshInstance3D
    if spill != null:
        spill.rotation.x = -PI*0.5-atan(slope)

    # One unshadowed light adds a little spill onto the surrounding frame.
    var lamp := OmniLight3D.new()
    lamp.name = "GateInteriorFill"
    lamp.position = Vector3(0.0, 3.0, -0.75)
    lamp.light_color = Color(0.40, 0.81, 1.00)
    lamp.light_energy = 0.65
    lamp.light_specular = 0.0
    lamp.omni_range = 3.5
    lamp.shadow_enabled = false
    portal.add_child(lamp)

func _mat(index: int) -> StandardMaterial3D:
    var mat := StandardMaterial3D.new()
    var tint := Color(Modules.PALETTE[index])
    mat.albedo_color = tint
    # The opaque structural plates catch a tighter highlight; luminous accents stay unchanged.
    mat.metallic = 0.28 if index in [1, 2, 3] else 0.16
    mat.roughness = 0.52 if index in [1, 2, 3] else 0.70
    # Keep structural highlights restrained on mobile GL; retain original accents.
    mat.metallic_specular = 0.42 if index in [1, 2, 3] else 0.5
    if index in [5, 6, 7]:
        mat.emission_enabled = true
        mat.emission = tint
        mat.emission_energy_multiplier = 1.10 if index == 7 else (2.25 if index == 5 else 1.55)
    return mat

# Native per-mesh polygon-edge material overlays were removed: the one
# shared RGB12 visible-ID buffer is now the ONLY source of visible lines.
# All geometry selection and touch data remain on their original meshes.

# Only intended painted service faces receive a patterned chart. A single
# palette batch previously covered radically different parts, including
# monitor mounts and slim rails. Keep those as ordinary painted steel.
# Identical dimensions (e.g. mirrored gate pillars) share a render group.
func _nexus_panel_group_key(base_key: int, label: String, size: Vector3) -> int:
    var mode: int = 0
    var texture_index: int = -1
    if base_key in [402,403]:
        if label == "SYSTEM sloped deep keyboard cockpit":
            mode = 2
            texture_index = 15
        elif label in ["SYSTEM armored floor stand", "SYSTEM service power case", "SYSTEM support one-piece narrow spine"]:
            mode = 1
            texture_index = 10
    elif base_key == 603:
        if label == "TRAINING angled command keyboard":
            mode = 2
            texture_index = 15
        elif label in ["TRAINING upright armored body", "TRAINING integrated left service housing"]:
            mode = 1
            texture_index = 11
    elif base_key in [802,803]:
        if label.begins_with("Archive flat control shelf"):
            mode = 2
            texture_index = 15
        elif label.begins_with("Archive removable memory cartridge"):
            mode = 4
            texture_index = 16
        elif label == "Archive cabinet main lowered machine plinth" or label == "Archive processor access panel":
            mode = 1
            texture_index = 12
    elif base_key in [1002,1003,1004]:
        if label.begins_with("Independent portal armored load bearing pillar") or label.begins_with("Portal projecting front vertical armor") or label == "Gate angular wide load beam":
            mode = 3
            var aspect: float = maxf(size.x,size.y) / maxf(minf(size.x,size.y),0.001)
            texture_index = 15 if aspect > 2.7 else 13
    if mode == 0:
        return base_key
    var signature: String = "%d:%d:%d:%s" % [base_key,mode,texture_index,str(size.snapped(Vector3.ONE * 0.0001))]
    if not _nexus_panel_group_keys.has(signature):
        var key: int = base_key + 2000 * (_nexus_panel_group_keys.size() + 1)
        _nexus_panel_group_keys[signature] = key
        _nexus_panel_group_specs[key] = {"size": size, "mode": mode, "texture": texture_index}
    return int(_nexus_panel_group_keys[signature])


func _render_batches() -> void:
    var cube := BoxMesh.new()
    cube.size = Vector3.ONE
    var machined := _nexus_readable_armor_mesh()
    var portal_armor := _nexus_portal_armor_mesh()
    var system_armor := _nexus_console_casting(0)
    var training_armor := _nexus_console_casting(1)
    var archive_armor := _nexus_console_casting(2)
    for index_value in batch_data.keys():
        var batch_key: int = int(index_value)
        var base_key: int = batch_key % 2000
        var background: bool = base_key >= 200 and base_key < 400
        var featured: bool = base_key >= 400
        var no_stroke: bool = base_key % 200 >= 100
        var index: int = base_key % 100
        var transforms: Array = batch_data[batch_key]
        var multi := MultiMesh.new()
        multi.transform_format = MultiMesh.TRANSFORM_3D
        multi.mesh = machined if featured else cube
        if base_key >= 1000:
            multi.mesh = portal_armor
        elif base_key >= 800:
            multi.mesh = archive_armor
        elif base_key >= 600:
            multi.mesh = training_armor
        elif base_key >= 400:
            multi.mesh = system_armor
        var panel_spec: Dictionary = _nexus_panel_group_specs.get(batch_key, {})
        if not panel_spec.is_empty():
            var size: Vector3 = panel_spec["size"]
            var mode: int = int(panel_spec["mode"])
            if mode == 3:
                multi.mesh = _nexus_portal_armor_mesh(size, int(panel_spec["texture"]) == 15)
            else:
                var family_index: int = (base_key - 400) / 200
                multi.mesh = _nexus_console_casting(family_index, size, mode)
        var roles: Array = _nexus_batch_roles.get(batch_key, [])
        var mixed: bool = roles.has(2) and roles.has(4)
        multi.use_custom_data = mixed
        multi.instance_count = transforms.size()
        for i in range(transforms.size()):
            multi.set_instance_transform(i, transforms[i])
            if mixed:
                multi.set_instance_custom_data(i, Color(float(roles[i]) / 8.0, 0, 0, 0))
        var draw := MultiMeshInstance3D.new()
        draw.name = ("NexusDetailBatch_%02d" % index
            if no_stroke else "BlockbenchBatch_%02d" % index)
        if background:
            draw.name = "NexusBackdropBatch_%03d" % batch_key
        elif featured:
            draw.name = "NexusFeaturedArmor_%04d" % batch_key
        draw.multimesh = multi
        draw.set_meta("nexus_finish_palette", index)
        if not panel_spec.is_empty():
            draw.set_meta("nexus_panel_texture_index", int(panel_spec["texture"]))
        draw.set_meta("nexus_ink_class", "facility" if roles.has(2) else "nexus_background")
        if mixed:
            draw.set_meta("sera_outline_instanced_roles", true)
        canonical_render_batches[batch_key] = multi
        # Only meshes with an original 2px architectural line receive ID
        # role=facility. Unstroked/emissive details remain depth occluders.
        if not background and not no_stroke and index not in [5, 6, 7]:
            draw.set_meta("sera_outline_role", "facility")
        else:
            draw.set_meta("sera_outline_occluder_only", true)
        var material: StandardMaterial3D = _mat(index)
        if background and index not in [5, 6, 7]:
            # Floor foundation < wall < overhead in darkness. Keep the
            # original material/lighting pipeline, with no new light or pass.
            var darkness: float = 0.78
            var dark_tint := Color("#0a131c")
            if batch_key >= 2002000:
                darkness = 0.30
                dark_tint = Color("#101924")
            elif batch_key >= 2000000:
                darkness = 0.94
                dark_tint = Color("#040910")
            material.albedo_color = material.albedo_color.lerp(dark_tint, darkness)
            material.metallic = 0.05
            material.roughness = 0.88
            material.metallic_specular = 0.0
            draw.set_meta("sera_preserve_authored_material", true)
            draw.set_meta("sera_environment_cel_strength", 0.20 if batch_key >= 2002000 else 0.40)
        elif featured:
            var family: int = base_key - index
            var armor_colors: Dictionary = {
                400: [Color("#5c7c94"), Color("#91b3c8"), Color("#c1dbe7")],
                600: [Color("#77756b"), Color("#aaa99a"), Color("#e1dccc")],
                800: [Color("#4e7777"), Color("#88b5ad"), Color("#c3dbd1")],
                1000: [Color("#687685"), Color("#a0adbb"), Color("#d4dce5")]}
            var colors: Array = armor_colors[family]
            material.albedo_color = colors[index - 2]
            material.metallic = 0.10
            material.roughness = 0.72
            material.metallic_specular = 0.12
            draw.set_meta("sera_preserve_authored_material", true)
        if index == 5 or index == 6:
            # Keep the strips luminous but below the former clipped peak.
            material.emission_energy_multiplier *= 0.70
        draw.material_override = material
        draw.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        add_child(draw)
        # No legacy material_overlay: the shared ID shader applies 2px.

# Shared clipped-corner armor casting: actual geometry, not a screen overlay.
# Unit bounds match the legacy cube, so placement and selection stay stable.
func _nexus_readable_armor_mesh() -> ArrayMesh:
    var surface := SurfaceTool.new()
    surface.begin(Mesh.PRIMITIVE_TRIANGLES)
    var profile := PackedVector2Array([
        Vector2(-0.38, -0.5), Vector2(0.38, -0.5),
        Vector2(0.5, -0.38), Vector2(0.5, 0.38),
        Vector2(0.38, 0.5), Vector2(-0.38, 0.5),
        Vector2(-0.5, 0.38), Vector2(-0.5, -0.38)])
    var levels: Array[float] = [-0.5, -0.40, 0.40, 0.5]
    var rings: Array[PackedVector3Array] = []
    for j in range(levels.size()):
        var ring := PackedVector3Array()
        var inset: float = 0.82 if j == 0 or j == 3 else 1.0
        for p in profile:
            ring.append(Vector3(p.x * inset, levels[j], p.y * inset))
        rings.append(ring)
    for j in range(3):
        for i in range(8):
            var k: int = (i + 1) % 8
            var a: Vector3 = rings[j][i]
            var b: Vector3 = rings[j][k]
            var c: Vector3 = rings[j + 1][k]
            var d: Vector3 = rings[j + 1][i]
            var outward: Vector3 = (a + b + c + d) * 0.25
            _nexus_armor_triangle(surface, a, b, c, outward)
            _nexus_armor_triangle(surface, a, c, d, outward)
    for i in range(1, 7):
        _nexus_armor_triangle(surface, rings[0][0], rings[0][i], rings[0][i + 1], Vector3.DOWN)
        _nexus_armor_triangle(surface, rings[3][0], rings[3][i], rings[3][i + 1], Vector3.UP)
    return surface.commit()


# Three distinct industrial silhouettes at the same unit bounds. The
# broad SYSTEM housings have stepped shoulders; TRAINING has faceted
# protective corners; the ARCHIVE is a narrow-bevel rack with flat sides.
# Existing screens, painted material families and placement refs are kept.
func _nexus_console_casting(family: int, metric: Vector3 = Vector3.ONE, panel_mode: int = 0) -> ArrayMesh:
    var surface := SurfaceTool.new()
    surface.begin(Mesh.PRIMITIVE_TRIANGLES)
    var corner: float = [0.07, 0.18, 0.035][family]
    var profile := PackedVector2Array([
        Vector2(-0.5+corner,-0.5),Vector2(0.5-corner,-0.5),
        Vector2(0.5,-0.5+corner),Vector2(0.5,0.5-corner),
        Vector2(0.5-corner,0.5),Vector2(-0.5+corner,0.5),
        Vector2(-0.5,0.5-corner),Vector2(-0.5,-0.5+corner)])
    var levels: Array[float] = [-0.5,-0.42,0.35,0.5]
    var widths: Array[float] = [0.92,1.0,1.0,0.92]
    if family == 0:
        levels = [-0.5,-0.39,0.28,0.5]
        widths = [0.92,1.0,1.0,0.86]
    elif family == 1:
        levels = [-0.5,-0.36,0.36,0.5]
        widths = [0.86,1.0,1.0,0.83]
    else:
        levels = [-0.5,-0.46,0.46,0.5]
        widths = [0.96,1.0,1.0,0.96]
    var rings: Array[PackedVector3Array] = []
    for j in range(levels.size()):
        var ring := PackedVector3Array()
        for p in profile:
            ring.append(Vector3(p.x*widths[j], levels[j], p.y*widths[j]))
        rings.append(ring)
    for j in range(3):
        for i in range(8):
            var k: int = (i+1)%8
            var a: Vector3 = rings[j][i]
            var b: Vector3 = rings[j][k]
            var c: Vector3 = rings[j+1][k]
            var d: Vector3 = rings[j+1][i]
            var outward := Vector3(a.x+b.x, 0.0, a.z+b.z)
            if j == 0:
                outward.y = -0.6
            elif j == 2:
                outward.y = 0.6
            if panel_mode == 2 and j == 2 and i == 4:
                # A long seam, not a compressed square hatch. Use the
                # same affine x/y map on both triangles of this trapezoid.
                _nexus_panel_strip_quad(surface,a,b,c,d,outward)
            elif panel_mode == 4 and j == 1 and i == 4:
                # Cartridge fronts are planar rectangles, mapped once.
                _nexus_armor_triangle(surface,a,b,c,outward,Vector2(1,1),Vector2(0,1),Vector2(0,0))
                _nexus_armor_triangle(surface,a,c,d,outward,Vector2(1,1),Vector2(0,0),Vector2(1,0))
            elif panel_mode == 1 and j == 1 and i % 2 == 0:
                _nexus_metric_panel_quad(surface,a,b,c,d,outward,metric)
            else:
                _nexus_panel_quad(surface,a,b,c,d,outward,false)
    for i in range(1,7):
        _nexus_panel_cap(surface,rings[0][0],rings[0][i],rings[0][i+1],Vector3.DOWN,widths[0],false)
        _nexus_panel_cap(surface,rings[3][0],rings[3][i],rings[3][i+1],Vector3.UP,widths[3],false)
    return surface.commit()


# Portal-only castings: a narrow chamfered silhouette, thick shoulder and
# recessed front service face. The unit bounds are unchanged, so neither
# the rotated gate nor its fittings grow into the room shell.
func _nexus_portal_armor_mesh(metric: Vector3 = Vector3.ZERO, strip: bool = false) -> ArrayMesh:
    var surface := SurfaceTool.new()
    surface.begin(Mesh.PRIMITIVE_TRIANGLES)
    var profile := PackedVector2Array([
        Vector2(-0.42, -0.5), Vector2(0.42, -0.5),
        Vector2(0.5, -0.42), Vector2(0.5, 0.42),
        Vector2(0.42, 0.5), Vector2(-0.42, 0.5),
        Vector2(-0.5, 0.42), Vector2(-0.5, -0.42)])
    var depths: Array[float] = [-0.5, -0.39, 0.34, 0.5, 0.5, 0.36]
    var widths: Array[float] = [0.90, 1.0, 1.0, 0.91, 0.72, 0.68]
    var rings: Array[PackedVector3Array] = []
    for j in range(depths.size()):
        var ring := PackedVector3Array()
        for point in profile:
            ring.append(Vector3(point.x * widths[j], point.y * widths[j], depths[j]))
        rings.append(ring)
    for j in range(rings.size() - 1):
        for i in range(8):
            var k: int = (i + 1) % 8
            var a: Vector3 = rings[j][i]
            var b: Vector3 = rings[j][k]
            var c: Vector3 = rings[j + 1][k]
            var d: Vector3 = rings[j + 1][i]
            var outward := Vector3(a.x + b.x, a.y + b.y, 0.0)
            if j == 0:
                outward.z = -0.5
            elif j >= 2:
                outward.z = 0.8
                if j == 4:
                    outward.x *= -1.0
                    outward.y *= -1.0
            # Portal bevels and narrow shoulder bands retain solid paint.
            _nexus_panel_quad(surface,a,b,c,d,outward,false)
    var last: int = rings.size() - 1
    for i in range(1, 7):
        _nexus_panel_cap(surface,rings[0][0],rings[0][i],rings[0][i+1],Vector3.FORWARD,widths[0],false)
        if metric == Vector3.ZERO:
            _nexus_panel_cap(surface,rings[last][0],rings[last][i],rings[last][i+1],Vector3.BACK,widths[last],false)
        else:
            _nexus_metric_portal_cap(surface,rings[last][0],rings[last][i],rings[last][i+1],widths[last],metric,strip)
    return surface.commit()


# Use one face-local chart, never blended world/local triplanar mapping.
# The corner sample is deliberately plain paint on all four panel textures.
const NEXUS_PLAIN_PANEL_UV := Vector2(0.025, 0.025)


func _nexus_panel_quad(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3,
        d: Vector3, outward: Vector3, decorated: bool) -> void:
    var ua := Vector2(0.0, 1.0) if decorated else NEXUS_PLAIN_PANEL_UV
    var ub := Vector2(1.0, 1.0) if decorated else NEXUS_PLAIN_PANEL_UV
    var uc := Vector2(1.0, 12.0/64.0) if decorated else NEXUS_PLAIN_PANEL_UV
    var ud := Vector2(0.0, 12.0/64.0) if decorated else NEXUS_PLAIN_PANEL_UV
    _nexus_armor_triangle(surface,a,b,c,outward,ua,ub,uc)
    _nexus_armor_triangle(surface,a,c,d,outward,ua,uc,ud)


# Apply an aspect-correct square detail on a planar rectangle. UVs outside
# the image intentionally clamp to the neutral paint border. Never clamp
# individual vertices: doing so would change the interpolation at diagonals.
func _nexus_metric_panel_quad(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3,
        d: Vector3, outward: Vector3, metric: Vector3) -> void:
    var w: float = ((b-a)*metric).length()
    var h: float = ((d-a)*metric).length()
    if minf(w,h) < 0.17 or maxf(w,h)/maxf(minf(w,h),0.001) > 3.2:
        _nexus_panel_quad(surface,a,b,c,d,outward,false)
        return
    var scale := Vector2(maxf(1.0,w/h),maxf(1.0,h/w))
    var center := Vector2(0.5,0.5)
    var ua: Vector2 = center + Vector2(-0.5,0.5)*scale
    var ub: Vector2 = center + Vector2(0.5,0.5)*scale
    var uc: Vector2 = center + Vector2(0.5,-0.5)*scale
    var ud: Vector2 = center + Vector2(-0.5,-0.5)*scale
    _nexus_armor_triangle(surface,a,b,c,outward,ua,ub,uc)
    _nexus_armor_triangle(surface,a,c,d,outward,ua,uc,ud)


func _nexus_panel_strip_quad(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3,
        d: Vector3, outward: Vector3) -> void:
    var span: float = maxf(absf(a.x),absf(b.x))*2.0
    var coords := PackedVector2Array()
    for point in [a,b,c,d]:
        coords.append(Vector2(point.x/maxf(span,0.001)+0.5,
            1.0-(point.y-a.y)/maxf(d.y-a.y,0.001)))
    _nexus_armor_triangle(surface,a,b,c,outward,coords[0],coords[1],coords[2])
    _nexus_armor_triangle(surface,a,c,d,outward,coords[0],coords[2],coords[3])


func _nexus_metric_portal_cap(surface: SurfaceTool, a: Vector3, b: Vector3,
        c: Vector3, span: float, metric: Vector3, strip: bool) -> void:
    var coords := PackedVector2Array()
    var scale := Vector2(maxf(1.0,metric.x/metric.y),maxf(1.0,metric.y/metric.x))
    for point in [a,b,c]:
        var p := Vector2(point.x/span,-point.y/span)
        var uv := Vector2(0.5,0.5) + p*scale
        if strip:
            uv = Vector2(0.5,0.5) + (Vector2(p.y,p.x) if metric.y > metric.x else p)
        coords.append(uv)
    _nexus_armor_triangle(surface,a,b,c,Vector3.BACK,coords[0],coords[1],coords[2])


func _nexus_panel_cap(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3,
        outward: Vector3, span: float, decorated: bool) -> void:
    var uv := PackedVector2Array()
    for p in [a,b,c]:
        var at := NEXUS_PLAIN_PANEL_UV
        if decorated:
            if absf(outward.y) > 0.5:
                at = Vector2(p.x / span + 0.5, lerpf(12.0/64.0,1.0,0.5 - p.z / span))
            else:
                at = Vector2(p.x / span + 0.5, 0.5 - p.y / span)
        uv.append(at.clamp(Vector2.ZERO,Vector2.ONE))
    _nexus_armor_triangle(surface,a,b,c,outward,uv[0],uv[1],uv[2])


func _nexus_armor_triangle(surface: SurfaceTool, a: Vector3, b: Vector3,
        c: Vector3, outward: Vector3, ua: Vector2 = Vector2(-1.0,-1.0),
        ub: Vector2 = Vector2(-1.0,-1.0), uc: Vector2 = Vector2(-1.0,-1.0)) -> void:
    var normal: Vector3 = (b - a).cross(c - a).normalized()
    # Godot uses clockwise front faces. Preserve each vertex's UV if
    # winding needs to be reversed.
    if normal.dot(outward) > 0.0:
        var swap: Vector3 = b
        b = c
        c = swap
        var swap_uv: Vector2 = ub
        ub = uc
        uc = swap_uv
    else:
        normal = -normal
    var points := PackedVector3Array([a,b,c])
    var coords := PackedVector2Array([ua,ub,uc])
    for i in range(3):
        surface.set_normal(normal)
        if ua != Vector2(-1.0,-1.0):
            surface.set_uv(coords[i])
        surface.add_vertex(points[i])


# Only the actual room shell/deck is toned. Keep monitors, emissive practical
# fixtures, SERA and equipment preview materials unchanged.
func _nexus_tone_background_surfaces() -> void:
    for root_name in ["NexusDeckReferenceV3", "NexusBulkheadRebuild"]:
        var root: Node = find_child(root_name, true, false)
        if root != null:
            _nexus_tone_background_node(root, root_name == "NexusDeckReferenceV3")


func _nexus_tone_background_node(node: Node, is_deck: bool) -> void:
    if node is GeometryInstance3D:
        var geometry := node as GeometryInstance3D
        var source := geometry.material_override as StandardMaterial3D
        if source != null and not source.emission_enabled and source.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED:
            var toned := source.duplicate() as StandardMaterial3D
            # Preserve the existing deck treatment; darken actual wall
            # castings and the overhead girder without touching gate equipment.
            var darkness: float = 0.30 if is_deck else 0.78
            var dark_tint := Color("#101924") if is_deck else Color("#0a131c")
            var label: String = str(node.name)
            if not is_deck and (label == "RearGirderLeftHaunch" or label.begins_with("Ceiling")):
                darkness = 0.94
                dark_tint = Color("#040910")
            # Keep the original ceiling/wall value hierarchy, but let the
            # new structural ribs and spine read as distinct metal surfaces.
            if label == "CeilingVaultRibs":
                darkness = 0.78
                dark_tint = Color("#101924")
            elif label == "CeilingBayCastRims":
                darkness = 0.66
                dark_tint = Color("#141e26")
            elif label == "CeilingBayRecessedLids":
                darkness = 0.76
                dark_tint = Color("#101923")
            elif label == "CeilingBayLouvers":
                darkness = 0.58
                dark_tint = Color("#15222a")
            elif label in ["CeilingBayMachinedEdges", "CeilingTrussInlays"]:
                darkness = 0.67
                dark_tint = Color("#17212a")
            elif label.begins_with("WallLaunchSocket"):
                darkness = 0.48 if label.ends_with("Castings") else 0.57
                dark_tint = Color("#15232d")
            elif label.begins_with("WallServiceBay"):
                darkness = 0.57
                dark_tint = Color("#15232d")
            elif label == "LaunchApronGuidance":
                darkness = 0.30
                dark_tint = Color("#101924")
            elif label.begins_with("WallBridgeService"):
                darkness = 0.53
                dark_tint = Color("#15232d")
            elif label == "CeilingDuctMesh":
                darkness = 0.80
                dark_tint = Color("#0a131c")
            elif label == "CeilingPipeMesh":
                darkness = 0.72
                dark_tint = Color("#101924")
            elif label.begins_with("WallCommandSpine"):
                darkness = 0.48 if label.ends_with("Armor") else 0.58
                dark_tint = Color("#15232d")
            elif label in ["WallDuctMesh", "WallPipeMesh", "RearHeatExchangerMesh"]:
                darkness = 0.59
            toned.albedo_color = source.albedo_color.lerp(dark_tint, darkness)
            toned.roughness = maxf(source.roughness, 0.78)
            toned.metallic = minf(source.metallic, 0.15)
            toned.metallic_specular = 0.0
            toned.clearcoat_enabled = false
            geometry.material_override = toned
            geometry.set_meta("sera_preserve_authored_material", true)
            geometry.set_meta("sera_environment_cel_strength", 0.20 if is_deck else 0.40)
    for child in node.get_children():
        _nexus_tone_background_node(child, is_deck)


# Optional, native pixel art. No imported resource or script dependency.
# Keep the proven HUD-first entry; generate two tiny images only once per room.
func _nexus_apply_wear_after_entry() -> void:
    await get_tree().process_frame
    await get_tree().process_frame
    if not is_inside_tree():
        return
    var deck := get_node_or_null("NexusDeckReferenceV3")
    if deck == null:
        return
    if not _nexus_prepare_finish_textures():
        return
    var service_tread: Texture2D = _nexus_service_tread_texture
    var command_walkway: Texture2D = _nexus_command_walkway_texture
    var batch_index: int = 0
    var clean_variants: Dictionary = {}
    for child in deck.get_children():
        if not (child is MultiMeshInstance3D):
            continue
        var geometry := child as MultiMeshInstance3D
        var surface_name: String = str(geometry.name)
        if not surface_name.begins_with("Deck_armor_") and not surface_name.begins_with("Deck_wedge_"):
            continue
        var source := geometry.material_override as StandardMaterial3D
        if source == null or source.albedo_texture != null:
            continue
        var worn := source.duplicate() as StandardMaterial3D
        var texture_index: int = batch_index % 2
        if surface_name.ends_with("_rust"):
            texture_index = int(clean_variants.get(surface_name.trim_suffix("_rust"), 0)) + 2
        elif surface_name.ends_with("_oil"):
            texture_index = int(clean_variants.get(surface_name.trim_suffix("_oil"), 0)) + 4
        else:
            clean_variants[surface_name] = texture_index
            batch_index += 1
        # A tread finish is reserved for the outboard service steel. Keep
        # rust/oil variants, center walkway and markings on existing finishes.
        var tread_plate: bool = surface_name == "Deck_armor_deck_side"
        var command_plate: bool = surface_name.begins_with("Deck_armor_deck_command")
        worn.albedo_texture = command_walkway if command_plate else (service_tread if tread_plate else _nexus_pixel_steel[texture_index])
        # Explicit plate-local UVs: one lookup, no blended world triplanar.
        worn.uv1_triplanar = false
        worn.uv1_world_triplanar = false
        worn.uv1_scale = Vector3.ONE
        worn.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
        worn.texture_repeat = false
        worn.metallic = 0.12
        worn.roughness = 0.86
        worn.metallic_specular = 0.12
        worn.albedo_color = _nexus_finish_tint(source.albedo_color, 1.19 if (tread_plate or command_plate) else 1.12)
        geometry.material_override = worn
    # Only the already-built room roots, not editor, HUD or later preview
    # nodes. Yield between material groups so entry never waits for texture.
    await _nexus_expand_room_surface_finish()


# Build the original 17 finish maps and two deck maps only on first use.
# Publish the array atomically so an interrupted entry never retains a partial atlas.
func _nexus_prepare_finish_textures() -> bool:
    if _nexus_pixel_steel.size() != 17:
        var textures: Array[Texture2D] = []
        for variant in range(10):
            var texture: Texture2D = _nexus_make_pixel_steel(variant) if variant < 6 else _nexus_make_room_steel(variant - 6)
            if texture == null:
                return false
            textures.append(texture)
        textures.append(_nexus_make_console_panel_texture(false))
        textures.append(_nexus_make_console_panel_texture(true))
        textures.append(_nexus_make_archive_panel_texture())
        textures.append(_nexus_make_gate_panel_texture(false))
        textures.append(_nexus_make_gate_panel_texture(true))
        textures.append(_nexus_make_long_panel_seam())
        textures.append(_nexus_make_archive_cartridge_finish())
        for texture in textures:
            if texture == null:
                return false
        _nexus_pixel_steel = textures
    if _nexus_service_tread_texture == null:
        _nexus_service_tread_texture = NexusFloorPanels.make_service_tread_texture()
    if _nexus_command_walkway_texture == null:
        _nexus_command_walkway_texture = NexusFloorPanels.make_command_walkway_texture()
    return _nexus_service_tread_texture != null and _nexus_command_walkway_texture != null


# Neutral luminance detail multiplies the original painted shell color.
# All strokes are baked pixels, not extra geometry or ID/selection lines.
# Baked pixel details, with a quiet outer border. Use two-pixel dark
# seams on broad faces so the mipmapped mobile view can retain the design.
func _nexus_make_console_panel_texture(training: bool) -> Texture2D:
    var image := Image.create(64,64,false,Image.FORMAT_RGBA8)
    var paint := Color("#f4f5f5")
    var seam := Color("#4e5b64")
    var inset := Color("#d5dce0")
    var rim := Color("#ffffff")
    image.fill(paint)
    if training:
        # Mechanical stepped service panel; keep the corners of the
        # hatch within the usable flat face even on faceted shells.
        image.fill_rect(Rect2i(10,16,33,34),seam)
        image.fill_rect(Rect2i(43,27,10,23),seam)
        image.fill_rect(Rect2i(12,18,29,30),inset)
        image.fill_rect(Rect2i(41,29,10,19),inset)
        image.fill_rect(Rect2i(13,18,27,1),rim)
        image.fill_rect(Rect2i(13,19,1,27),rim)
        image.fill_rect(Rect2i(43,29,7,1),rim)
        image.fill_rect(Rect2i(26,41,12,3),seam)
        image.fill_rect(Rect2i(27,42,10,1),Color("#a1adb4"))
        _nexus_panel_fastener(image,Vector2i(16,22),seam,rim)
        _nexus_panel_fastener(image,Vector2i(36,22),seam,rim)
        _nexus_panel_fastener(image,Vector2i(16,44),seam,rim)
        _nexus_panel_fastener(image,Vector2i(46,44),seam,rim)
    else:
        image.fill_rect(Rect2i(9,16,46,35),seam)
        image.fill_rect(Rect2i(11,18,42,31),inset)
        image.fill_rect(Rect2i(12,18,40,1),rim)
        image.fill_rect(Rect2i(12,19,1,28),rim)
        # Narrow removable service strip and three recessed slots.
        image.fill_rect(Rect2i(35,37,13,6),Color("#a0adb5"))
        for x in [37,41,45]:
            image.fill_rect(Rect2i(x,38,2,3),seam)
        for at in [Vector2i(15,22),Vector2i(48,22),Vector2i(15,45),Vector2i(48,45)]:
            _nexus_panel_fastener(image,at,seam,rim)
    image.fill_rect(Rect2i(7,55,5,1),Color("#b2bdc4"))
    image.fill_rect(Rect2i(51,56,5,1),Color("#a9b5bd"))
    image.generate_mipmaps()
    return ImageTexture.create_from_image(image)


func _nexus_panel_fastener(image: Image, at: Vector2i, seam: Color, rim: Color) -> void:
    image.fill_rect(Rect2i(at.x-1,at.y-1,3,3),seam)
    image.set_pixel(at.x,at.y,rim)


# Independent slender seam texture, no repeated pseudo-lettering and no
# adjacent atlas chart that could bleed through a mip level.
# Long rack-cartridge face, with reserved space for the existing handle
# and indicator hardware. No fake text or large hatch on this narrow face.
func _nexus_make_archive_cartridge_finish() -> Texture2D:
    var image := Image.create(64,16,false,Image.FORMAT_RGBA8)
    image.fill(Color("#f4f5f5"))
    image.fill_rect(Rect2i(5,3,54,1),Color("#a0afb1"))
    image.fill_rect(Rect2i(5,12,54,1),Color("#708387"))
    image.fill_rect(Rect2i(28,5,15,6),Color("#c0cccd"))
    for x in [30,34,38]:
        image.fill_rect(Rect2i(x,7,2,2),Color("#607477"))
    image.generate_mipmaps()
    return ImageTexture.create_from_image(image)


func _nexus_make_long_panel_seam() -> Texture2D:
    var image := Image.create(64,16,false,Image.FORMAT_RGBA8)
    image.fill(Color("#f4f5f5"))
    image.fill_rect(Rect2i(7,7,50,2),Color("#66757e"))
    image.fill_rect(Rect2i(8,9,48,1),Color("#ffffff"))
    image.generate_mipmaps()
    return ImageTexture.create_from_image(image)


# Rack and cartridge design: fewer, broader horizontal details survive
# the more distant DATA ARCHIVE focus view.
func _nexus_make_archive_panel_texture() -> Texture2D:
    var image := Image.create(64,64,false,Image.FORMAT_RGBA8)
    image.fill(Color("#f4f5f5"))
    var seam := Color("#4e6268")
    var inset := Color("#ced9d9")
    var rim := Color.WHITE
    image.fill_rect(Rect2i(9,15,46,36),seam)
    image.fill_rect(Rect2i(11,17,42,32),inset)
    image.fill_rect(Rect2i(12,17,40,1),rim)
    for y in [27,39]:
        image.fill_rect(Rect2i(12,y,40,2),seam)
        image.fill_rect(Rect2i(12,y+2,40,1),rim)
    for y in [21,33,45]:
        image.fill_rect(Rect2i(16,y,13,3),Color("#85989b"))
        image.fill_rect(Rect2i(45,y,4,2),seam)
    image.generate_mipmaps()
    return ImageTexture.create_from_image(image)


# Gate: do not add another fake physical frame. These thin inset seams,
# wear and captive fixings are entirely in the existing front-face UVs.
func _nexus_make_gate_panel_texture(leaf: bool) -> Texture2D:
    var image := Image.create(64,64,false,Image.FORMAT_RGBA8)
    image.fill(Color("#f4f5f5"))
    var seam := Color("#53636e")
    var rim := Color.WHITE
    if leaf:
        for x in [8,54]:
            image.fill_rect(Rect2i(x,7,2,50),seam)
            image.fill_rect(Rect2i(x+2,7,1,50),rim)
        # Two short wear clusters close to the edge, clear of raised ribs.
        image.fill_rect(Rect2i(16,9,12,2),Color("#a4b0b8"))
        image.fill_rect(Rect2i(36,54,11,2),Color("#a4b0b8"))
        image.fill_rect(Rect2i(19,11,6,1),rim)
        image.fill_rect(Rect2i(39,56,5,1),rim)
    else:
        image.fill_rect(Rect2i(10,11,44,42),seam)
        image.fill_rect(Rect2i(12,13,40,38),Color("#d6dce0"))
        image.fill_rect(Rect2i(13,13,38,1),rim)
        image.fill_rect(Rect2i(13,14,1,35),rim)
        for at in [Vector2i(16,17),Vector2i(47,17),Vector2i(16,47),Vector2i(47,47)]:
            _nexus_panel_fastener(image,at,seam,rim)
    image.generate_mipmaps()
    return ImageTexture.create_from_image(image)


func _nexus_console_panel_texture_index(geometry: GeometryInstance3D) -> int:
    if bool(geometry.get_meta("nexus_panel_leaf", false)):
        return 14
    return int(geometry.get_meta("nexus_panel_texture_index", -1))


func _nexus_finish_tint(tint: Color, gain: float) -> Color:
    return Color(minf(tint.r * gain, 1.0), minf(tint.g * gain, 1.0),
        minf(tint.b * gain, 1.0), tint.a)


# Two compact architectural finishes. The stronger plate edge band and
# stepped highlights describe a manufactured surface rather than grain.
func _nexus_make_room_steel(variant: int) -> Texture2D:
    var image := Image.create(64, 64, false, Image.FORMAT_RGBA8)
    # 0 paint, 1 machined steel, 2 molded polymer, 3 rubber. Quiet fields
    # and small deliberately placed marks replace the broad camouflage bands.
    var base := Color("#f1f2f2")
    if variant == 2:
        base = Color("#f4f4f4")
    elif variant == 3:
        base = Color("#e3e3e3")
    image.fill(base)
    if variant == 0:
        # Short paired chips, never a full-height or full-width stripe.
        for p in [Vector2i(6, 8), Vector2i(47, 17), Vector2i(21, 52)]:
            image.fill_rect(Rect2i(p.x, p.y, 5, 1), Color("#b9c1c4"))
            image.fill_rect(Rect2i(p.x + 1, p.y + 1, 3, 1), Color.WHITE)
        image.fill_rect(Rect2i(53, 57, 3, 1), Color("#ced3d5"))
    elif variant == 1:
        # Fine, directional machining marks of differing lengths.
        for i in range(16):
            var x: int = (i * 17 + 5) % 46
            var y: int = (i * 7 + 3) % 63
            var span: int = 5 + (i * 3) % 11
            image.fill_rect(Rect2i(x, y, span, 1), Color("#d3d9dc"))
            if i % 3 == 0:
                image.fill_rect(Rect2i(x + 1, y + 1, span - 2, 1), Color.WHITE)
    elif variant == 2:
        # Molded polymer stays almost uniform; no steel-like bright scratches.
        for i in range(18):
            var x: int = (i * 19 + 4) % 62
            var y: int = (i * 13 + 8) % 62
            image.fill_rect(Rect2i(x, y, 2, 1), Color("#dedede"))
    else:
        # Low-key, small molded grip grain, not metallic reflection.
        for y in range(3, 63, 8):
            for x in range(2 + (y % 3), 62, 8):
                image.fill_rect(Rect2i(x, y, 2, 2), Color("#c9c9c9"))
                image.set_pixel(x + 1, y + 1, Color("#d5d5d5"))
    image.generate_mipmaps()
    return ImageTexture.create_from_image(image)


# Use meaningful part names when available, with palette and geometry as
# conservative fallbacks for older batched Blockbench solids.
func _nexus_surface_family(geometry: GeometryInstance3D, tint: Color) -> int:
    var label: String = str(geometry.name).to_lower()
    if label.contains("rubber") or label.contains("gasket") or label.contains("seal") or label.contains("grip") or label.contains("belt") or label.contains("tire"):
        return 3
    if label.contains("button") or label.contains("keycap") or label.contains("keypad") or label.contains("handle") or label.contains("insulator") or label.contains("polymer"):
        return 2
    for keyword in ["bolt", "screw", "hinge", "bearing", "rail", "shaft", "piston", "rod", "gear", "vent", "grille", "louver", "rim", "lip", "track", "actuator", "rotor", "machin"]:
        if label.contains(keyword):
            return 1
    if label.begins_with("nexusfeaturedarmor"):
        return 0
    if geometry.has_meta("nexus_finish_palette"):
        var palette: int = int(geometry.get_meta("nexus_finish_palette"))
        if palette == 0:
            return 3
        if palette == 1 or palette == 8:
            return 1
        return 0
    if tint.get_luminance() < 0.065:
        return 3
    return 0


func _nexus_surface_relief(finish: StandardMaterial3D, family: int) -> void:
    match family:
        1:
            finish.metallic = 0.32
            finish.roughness = 0.60
            finish.metallic_specular = 0.28
        2:
            finish.metallic = 0.0
            finish.roughness = 0.83
            finish.metallic_specular = 0.18
        3:
            finish.metallic = 0.0
            finish.roughness = 0.96
            finish.metallic_specular = 0.04
        _:
            finish.metallic = 0.12
            finish.roughness = 0.76
            finish.metallic_specular = 0.20


func _nexus_expand_room_surface_finish() -> void:
    var pending: Array[Node] = []
    for room_root in nexus_room_visuals:
        if is_instance_valid(room_root):
            pending.append(room_root)
    var processed: int = 0
    while not pending.is_empty():
        var node: Node = pending.pop_back()
        if not is_instance_valid(node):
            continue
        for child in node.get_children():
            if child is Node3D:
                pending.append(child)
        if not (node is MeshInstance3D or node is MultiMeshInstance3D):
            continue
        _nexus_finish_room_mesh(node as GeometryInstance3D)
        processed += 1
        if processed % 12 == 0:
            await get_tree().process_frame
            if not is_inside_tree():
                return


func _nexus_finish_room_mesh(geometry: GeometryInstance3D) -> void:
    var label: String = str(geometry.name)
    if label.begins_with("Deck_armor_") or label.begins_with("Deck_wedge_"):
        return
    if geometry.has_meta("monitor_id") or bool(geometry.get_meta("sera_outline_emissive_protect", false)):
        return
    var mesh: Mesh
    if geometry is MeshInstance3D:
        mesh = (geometry as MeshInstance3D).mesh
    elif (geometry as MultiMeshInstance3D).multimesh != null:
        mesh = (geometry as MultiMeshInstance3D).multimesh.mesh
    if mesh == null or mesh is QuadMesh or mesh is PlaneMesh:
        return
    var native := geometry.material_override as StandardMaterial3D
    if native != null:
        if native.emission_enabled or native.no_depth_test or native.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED or native.albedo_color.a < 0.999 or native.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED:
            return
        # Preserve authored texture atlases. Generated untextured solids get
        # the same pixel finish. Native UVs cost only one sample; use local
        # triplanar only for UV-less castings, never world mapping on doors.
        var has_uv: bool = mesh is PrimitiveMesh
        if mesh is ArrayMesh and mesh.get_surface_count() > 0:
            has_uv = (int((mesh as ArrayMesh).surface_get_format(0)) & Mesh.ARRAY_FORMAT_TEX_UV) != 0
        var family: int = _nexus_surface_family(geometry, native.albedo_color)
        var panel_index: int = _nexus_console_panel_texture_index(geometry)
        # These meshes now carry face charts, but untargeted armor batches
        # must retain their previous generic triplanar finish.
        if panel_index < 0 and label.begins_with("NexusFeaturedArmor_"):
            has_uv = false
        var key: String = "native:%s:%s:%s:%s" % [native.get_instance_id(), has_uv, family, panel_index]
        var finish := _nexus_surface_materials.get(key) as StandardMaterial3D
        if finish == null:
            finish = native.duplicate() as StandardMaterial3D
            if native.albedo_texture == null:
                var use_panel: bool = has_uv and panel_index >= 0 and panel_index < _nexus_pixel_steel.size()
                finish.albedo_texture = _nexus_pixel_steel[panel_index if use_panel else 6 + family]
                finish.uv1_triplanar = not has_uv
                if use_panel:
                    # Exact mesh UVs, no projection blend, offset or wrap.
                    finish.uv1_offset = Vector3.ZERO
                finish.uv1_world_triplanar = false
                finish.uv1_scale = Vector3.ONE
                finish.uv1_triplanar_sharpness = 16.0
                finish.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
                finish.texture_repeat = not use_panel
                finish.albedo_color = _nexus_finish_tint(native.albedo_color, 1.04)
                _nexus_surface_relief(finish, family)
            _nexus_surface_materials[key] = finish
        geometry.material_override = finish
        return
    var current := geometry.material_override as ShaderMaterial
    if current == null or current.shader == null:
        return
    # Only the existing NEXUS-local solid material shaders, not displays,
    # effects or any shared combat shader. Add one local dominant-axis lookup
    # while retaining source atlas, face normals, lighting and all uniforms.
    if not _nexus_lighting_shaders.values().has(current.shader):
        return
    var tint: Color = current.get_shader_parameter("source_tint")
    var family: int = _nexus_surface_family(geometry, tint)
    var unit_armor: bool = geometry.has_meta("nexus_finish_palette") and family == 0
    var material_key: String = "shader:%s:%s:%s" % [current.get_instance_id(), family, unit_armor]
    var styled := _nexus_surface_materials.get(material_key) as ShaderMaterial
    if styled == null:
        var shader_key: int = current.shader.get_instance_id()
        var shader := _nexus_surface_shaders.get(shader_key) as Shader
        if shader == null:
            var code: String = current.shader.code
            if not code.contains("vec3 shaded = original * multiplier;") or code.contains("void vertex()"):
                return
            code = code.replace("uniform sampler2D source_texture",
                "uniform sampler2D nexus_surface_texture : source_color, filter_nearest_mipmap, repeat_enable;\nuniform int nexus_finish_family = 0;\nuniform bool nexus_unit_armor = false;\nvarying vec3 nexus_local_pos;\nvarying vec3 nexus_local_normal;\nvarying vec3 nexus_metric_pos;\nuniform sampler2D source_texture")
            code = code.replace("void fragment() {",
                "void vertex() { nexus_local_pos = VERTEX; nexus_local_normal = NORMAL; nexus_metric_pos = VERTEX * vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz)); }\nvoid fragment() {")
            code = code.replace("vec3 shaded = original * multiplier;",
                "vec3 nexus_axis = abs(nexus_local_normal);\n    bool nx = nexus_axis.x >= nexus_axis.y && nexus_axis.x >= nexus_axis.z;\n    bool ny = !nx && nexus_axis.y >= nexus_axis.z;\n    vec2 nexus_uv = nx ? nexus_metric_pos.zy : (ny ? nexus_metric_pos.xz : nexus_metric_pos.xy);\n    vec2 edge_uv = nx ? nexus_local_pos.zy : (ny ? nexus_local_pos.xz : nexus_local_pos.xy);\n    float nexus_finish = texture(nexus_surface_texture, nexus_uv * 1.35 + vec2(0.5)).r;\n    vec3 shaded = original * multiplier;\n    if (kind != 2) {\n        float detail = mix(1.0, nexus_finish * 1.10, nexus_finish_family == 1 ? 0.65 : 0.36);\n        float edge = max(abs(edge_uv.x), abs(edge_uv.y));\n        if (nexus_unit_armor && edge > 0.455 && edge < 0.498) { detail *= nexus_finish > 0.72 ? 1.14 : 0.92; }\n        float relief = clamp((multiplier - 0.78) * 0.12 + 1.03, 0.95, 1.08);\n        shaded *= detail * relief;\n    }")
            shader = Shader.new()
            shader.code = code
            _nexus_surface_shaders[shader_key] = shader
        styled = current.duplicate() as ShaderMaterial
        styled.shader = shader
        for uniform_info in current.shader.get_shader_uniform_list():
            var parameter: StringName = StringName(uniform_info.get("name", ""))
            if parameter != &"":
                var value = current.get_shader_parameter(parameter)
                if value != null:
                    styled.set_shader_parameter(parameter, value)
        styled.set_shader_parameter("nexus_surface_texture", _nexus_pixel_steel[6 + family])
        styled.set_shader_parameter("nexus_finish_family", family)
        styled.set_shader_parameter("nexus_unit_armor", unit_armor)
        _nexus_surface_materials[material_key] = styled
    geometry.material_override = styled


# Authored integer-pixel clusters, not a downsampled photo or random noise.
# Neutral value ramp multiplies the existing blue-grey plate family colors.
# Broad quiet fields keep the equipment visually dominant.
func _nexus_make_pixel_steel(variant: int) -> Texture2D:
    var base_variant: int = variant % 2
    var image := Image.create(64, 64, false, Image.FORMAT_RGBA8)
    var steel := Color("#edf2f5")
    var soft := Color("#b9c4cd")
    var shade := Color("#929fa9")
    var dark := Color("#657681")
    var rim := Color("#ffffff")
    image.fill(steel)
    # Subtle inset edge shading and interrupted wear instead of large blocks.
    image.fill_rect(Rect2i(2, 2, 60, 2), soft)
    image.fill_rect(Rect2i(2, 60, 60, 2), soft)
    image.fill_rect(Rect2i(2, 4, 2, 56), soft)
    image.fill_rect(Rect2i(60, 4, 2, 56), soft)
    if base_variant == 0:
        image.fill_rect(Rect2i(5, 4, 17, 1), rim)
        image.fill_rect(Rect2i(39, 58, 14, 1), shade)
        image.fill_rect(Rect2i(43, 57, 10, 1), rim)
        image.fill_rect(Rect2i(4, 45, 1, 7), rim)
    else:
        image.fill_rect(Rect2i(4, 9, 1, 19), rim)
        image.fill_rect(Rect2i(58, 37, 1, 14), shade)
        image.fill_rect(Rect2i(57, 40, 1, 9), rim)
        image.fill_rect(Rect2i(19, 59, 11, 1), shade)
    # Fine directional tooling strokes, low contrast and irregular intervals.
    for i in range(9):
        var x: int = 8 + (i * 13 + base_variant * 7) % 39
        var y: int = 7 + (i * 17) % 47
        image.fill_rect(Rect2i(x, y, 4 + i % 5, 1), Color("#dce3e7"))
    # Just three compact scuff clusters, distinct sizes and no isolated grain.
    var marks: Array[Vector2i] = [Vector2i(15, 20), Vector2i(37, 37), Vector2i(25, 53)]
    if base_variant == 1:
        marks = [Vector2i(34, 13), Vector2i(23, 31), Vector2i(42, 49)]
    for index in range(marks.size()):
        var p: Vector2i = marks[index]
        var span: int = 5 + index * 2
        image.fill_rect(Rect2i(p.x, p.y, span, 1), shade)
        image.fill_rect(Rect2i(p.x + 2, p.y + 1, span - 2, 1), rim)
        image.fill_rect(Rect2i(p.x, p.y, 2, 1), dark)
        if index == 1:
            image.fill_rect(Rect2i(p.x + 3, p.y - 2, 4, 1), soft)
            image.fill_rect(Rect2i(p.x + 5, p.y - 1, 3, 1), soft)
    # Only selected plates receive one small, deliberately asymmetrical stain.
    # Brown oxide hugs an edge; charcoal oil leaves a short dragged smudge.
    if variant in [2, 3]:
        var x: int = 5 if base_variant == 0 else 45
        var y: int = 47 if base_variant == 0 else 6
        # Warm values compensate for the blue-grey underlying material.
        var rust_edge := Color("#f0ae62")
        var rust_body := Color("#db8535")
        var rust_core := Color("#a44f18")
        image.fill_rect(Rect2i(x, y, 9, 2), rust_edge)
        image.fill_rect(Rect2i(x + 2, y + 2, 10, 3), rust_edge)
        image.fill_rect(Rect2i(x + 4, y + 5, 6, 2), rust_edge)
        image.fill_rect(Rect2i(x + 2, y + 1, 5, 3), rust_body)
        image.fill_rect(Rect2i(x + 5, y + 3, 4, 2), rust_body)
        image.fill_rect(Rect2i(x + 3, y + 2, 3, 1), rust_core)
        image.fill_rect(Rect2i(x + 13, y + 5, 2, 1), rust_body)
        image.fill_rect(Rect2i(x + 3, y + 7, 4, 1), rust_edge)
        image.fill_rect(Rect2i(x + 8, y + 6, 4, 1), rust_edge)
        image.set_pixel(x + 1, y + 5, rust_body)
        image.set_pixel(x + 11, y + 2, rust_body)
        image.set_pixel(x + 5, y + 8, rust_edge)
        image.set_pixel(x + 14, y + 7, rust_edge)
    elif variant in [4, 5]:
        var x: int = 42 if base_variant == 0 else 7
        var y: int = 9 if base_variant == 0 else 47
        var oil_edge := Color("#8f9392")
        var oil_body := Color("#515653")
        var oil_core := Color("#272b2c")
        image.fill_rect(Rect2i(x + 3, y, 7, 2), oil_edge)
        image.fill_rect(Rect2i(x, y + 2, 12, 3), oil_edge)
        image.fill_rect(Rect2i(x + 2, y + 5, 8, 2), oil_edge)
        image.fill_rect(Rect2i(x + 3, y + 1, 5, 5), oil_body)
        image.fill_rect(Rect2i(x + 1, y + 3, 8, 2), oil_body)
        image.fill_rect(Rect2i(x + 4, y + 2, 4, 2), oil_core)
        image.fill_rect(Rect2i(x + 10, y + 5, 4, 1), oil_body)
        image.fill_rect(Rect2i(x + 15, y + 6, 2, 1), oil_edge)
        image.fill_rect(Rect2i(x + 3, y + 7, 4, 1), oil_edge)
        image.fill_rect(Rect2i(x + 8, y + 6, 3, 1), oil_body)
        image.set_pixel(x + 1, y + 6, oil_edge)
        image.set_pixel(x + 13, y + 3, oil_body)
        image.set_pixel(x + 6, y + 8, oil_edge)
    # Keep distant grazing angles stable without bilinear filtering up close.
    image.generate_mipmaps()
    return ImageTexture.create_from_image(image)


# Generated machine castings must not remain charcoal while their main
# armor is bright. Keep authored geometry and all actual emitting surfaces.
func _nexus_grade_equipment_castings() -> void:
    for root_name in ["NexusProceduralArchitecture", "NexusComplexMachining",
            "NexusSculptedFittings", "TrainingServiceAssembly", "DeploymentConsolePlacementAnchor"]:
        var root: Node = find_child(root_name, true, false)
        if root != null:
            _nexus_grade_casting_node(root)


func _nexus_grade_casting_node(node: Node) -> void:
    if node is GeometryInstance3D:
        var geometry := node as GeometryInstance3D
        var source := geometry.material_override as StandardMaterial3D
        if source != null and not source.emission_enabled and source.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED:
            var graded := source.duplicate() as StandardMaterial3D
            # Keep mechanisms darker than armor, rather than painting every
            # screw and recess white. Lift only the midtones.
            var tint: Color = source.albedo_color
            var weight: float = 0.22 if tint.get_luminance() > 0.10 else 0.08
            graded.albedo_color = tint.lerp(Color("#a8b8c4"), weight)
            graded.roughness = maxf(source.roughness, 0.70)
            graded.metallic = minf(source.metallic, 0.18)
            graded.metallic_specular = 0.12
            geometry.material_override = graded
            geometry.set_meta("sera_preserve_authored_material", true)
            geometry.set_meta("sera_environment_cel_strength", 0.60)
    for child in node.get_children():
        _nexus_grade_casting_node(child)


func _pad_center() -> void:
    var deck_material := _mat(2)
    deck_material.albedo_color = Color("#718697")
    deck_material.metallic = 0.08
    deck_material.roughness = 0.82
    _pad_cylinder("NexusMaintenancePadBase", 1.85, 1.91, 0.15,
        STAGE_RING_Y - 0.010, _mat(1))
    _pad_cylinder("NexusMaintenancePadCenter", 1.36, 1.48, 0.30,
        STAGE_PAD_TOP, deck_material)

    var vertices := PackedVector3Array()
    var normals := PackedVector3Array()
    var indices := PackedInt32Array()
    for i in range(STAGE_RADIAL_SEGMENTS):
        var angle := TAU * float(i) / STAGE_RADIAL_SEGMENTS
        var radial := Vector3(cos(angle), 0.0, sin(angle))
        vertices.append(radial * STAGE_RING_OUTER)
        vertices.append(radial * STAGE_RING_INNER)
        normals.append(Vector3.UP)
        normals.append(Vector3.UP)
        var outer := i * 2
        var next_outer := ((i + 1) % STAGE_RADIAL_SEGMENTS) * 2
        indices.append_array(PackedInt32Array([
            outer, next_outer, outer + 1,
            outer + 1, next_outer, next_outer + 1,
        ]))
    var arrays := []
    arrays.resize(Mesh.ARRAY_MAX)
    arrays[Mesh.ARRAY_VERTEX] = vertices
    arrays[Mesh.ARRAY_NORMAL] = normals
    arrays[Mesh.ARRAY_INDEX] = indices
    var annulus := ArrayMesh.new()
    annulus.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
    var light_ring := MeshInstance3D.new()
    light_ring.name = "NexusMaintenancePadLightRing"
    light_ring.mesh = annulus
    light_ring.position = SERA_STAGE_ORIGIN + Vector3.UP * STAGE_RING_Y
    # The diffuser has a uniform color, with no reflected spot highlights.
    var diffuser := StandardMaterial3D.new()
    diffuser.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    diffuser.albedo_color = Color("#76dfe9")
    light_ring.material_override = diffuser
    light_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    light_ring.set_meta("sera_preserve_authored_material", true)
    # Retain depth in the existing visible-ID pass without inking the lamp.
    light_ring.set_meta("sera_outline_occluder_only", true)
    light_ring.set_meta("sera_outline_emissive_protect", true)
    add_child(light_ring)


func _pad_cylinder(label: String, top_radius: float, bottom_radius: float,
        bottom_y: float, top_y: float, material: StandardMaterial3D) -> void:
    var cylinder := CylinderMesh.new()
    cylinder.top_radius = top_radius
    cylinder.bottom_radius = bottom_radius
    cylinder.height = top_y - bottom_y
    cylinder.radial_segments = STAGE_RADIAL_SEGMENTS
    var surface := MeshInstance3D.new()
    surface.name = label
    surface.mesh = cylinder
    surface.position = SERA_STAGE_ORIGIN + Vector3.UP * ((bottom_y + top_y) * 0.5)
    surface.material_override = material
    surface.set_meta("sera_preserve_authored_material", true)
    surface.set_meta("sera_outline_occluder_only", true)
    add_child(surface)


func _sera_display() -> void:
    # Do not alter the authored combat animations. The base uses a neutral
    # exhibition pose rather than Wait_motion's crouched combat stance.
    var stand := Node3D.new()
    stand.name = "DisplayStand"
    stand.position = SERA_STAGE_ORIGIN + Vector3.UP * (STAGE_PAD_TOP - 0.01)
    add_child(stand)
    var rig: Node3D = SeraRig.new()
    rig.name = "SeraDisplay"
    rig.set_meta("sera_static_equipment_display", true)
    # This particular rig is never used for combat/animation previews.
    rig.set_meta("sera_nexus_static_pose_only", true)
    rig.set_meta("sera_nexus_exhibit_selection", true)
    rig.set_meta("sera_id_visibility_group", true)
    rig.set_meta("sera_graphics_outline_category", "character")
    rig.scale = Vector3.ONE * 1.35
    rig.rotation.y = PI
    stand.add_child(rig)
    # Room and SERA now share the exact same RGB12 visible-ID pass.
    # The parent NEXUS ViewEdges owns both; avoid registering the rig twice.
    var rig_id_outline: Node = rig.get_node_or_null("ViewEdges")
    if is_instance_valid(rig_id_outline):
        rig_id_outline.call("set_contour_enabled", false)
    # v192: reset any profile-dependent training sole lift BEFORE capturing the
    # original exhibit pose. The camera fitter owns the preview transform.
    rig.call("set_exhibition_mode", true)
    sera_display_stand = stand
    sera_display_rig = rig
    sera_original_transform = rig.transform
    rig.set_process(false)
    rig.set_physics_process(false)
    if not bool(rig.get("equipment_display_ready")):
        push_warning("SERA display equipment failed to initialize")
        _capture_sera_silhouette(rig)
        return
    # Seat the exhibit head before sampling the shared NEXUS_pose.
    # The existing attachment pass still owns the R07/WHT lift.
    var head_set: String = rig.call("get_equipment_selection", "head")
    rig.call("apply_armor_bind", "head", SeraRig.ModularArmor.is_modular(head_set), head_set)
    var bones: Dictionary = rig.get("bones")
    var bind_positions: Dictionary = rig.get("bind_positions")
    var bind_rotations: Dictionary = rig.get("bind_rotations")
    if not _apply_nexus_pose(rig):
        # The user-authored NEXUS_pose has not reached the repo yet. Preserve the
        # existing neutral display until that named pose is available.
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
    _apply_baked_nexus_pose(true)
    _capture_sera_silhouette(rig)
    # No depth-hull, GPU ribbon or stencil comparison meshes are created:
    # they would be a second outline pipeline beside the canonical RGB ID.

func _build_floor_rack() -> void:
    _weapon_rack.release()
    if not is_instance_valid(sera_display_rig) or not bool(sera_display_rig.get("equipment_display_ready")):
        return
    _apply_baked_nexus_pose(true)
    _weapon_rack.display(sera_display_rig)
    # Use one shared floor position, just in front of the display ring.
    # The old z=0 placement was too close to the destination camera.
    # The feet remain 10 mm above the deck; only X changes on focus.
    var deck_y := NexusFloorPanels.PLATE_TOP + 0.01
    _weapon_rack.park_on_floor(SERA_STAGE_ORIGIN + Vector3(0.0, deck_y, 2.40), _rack_fraction)


func _capture_overview_rack_selection() -> void:
    _rack_selection_groups.clear()
    if _weapon_rack.visible:
        _collect_sera_geometry(_weapon_rack, _rack_selection_groups)
        for piece in _weapon_rack.mounted_pieces():
            if piece.is_visible_in_tree() and piece.mesh != null:
                _rack_selection_groups.append(piece.global_transform * _mesh_outline_local_vertices(piece.mesh))
    if is_instance_valid(sera_display_rig):
        _capture_sera_silhouette(sera_display_rig)


func _show_overview_rack() -> void:
    _build_floor_rack()
    _capture_overview_rack_selection()


func _refresh_customization_exhibit() -> void:
    var full_body := focused_target == "CUSTOMIZE" and customize_display_mode == 0
    if full_body:
        # The existing mounted stand already has the correct world pose.
        # Rebuild only after an actual equipment swap or a single-part view.
        if not _weapon_rack.visible:
            _build_floor_rack()
            # Equip changes rebuild after the picker closes. Reflow only
            # after the new world geometry is mounted, not on the old bounds.
            _layout_hud()
    else:
        _weapon_rack.release()
        _apply_baked_nexus_pose(false)


func _apply_baked_nexus_pose(empty_hands: bool = false) -> void:
    var rig := sera_display_rig
    if not is_instance_valid(rig):
        return
    var handler: RefCounted = rig.get("equipment_handler")
    var leg_set: String = rig.call("get_equipment_selection", "legs")
    var neon_legs := leg_set == NeonArmor.SET
    # D02 and VESPA have the WHT leg bind. NEON follows its own real soles.
    if leg_set in ["D02", "VSP"] or neon_legs:
        leg_set = "WHT"
    if handler == null or not NexusExhibitPose.LEGS.has(leg_set):
        return
    var baked: Dictionary = NexusExhibitPose.LEGS[leg_set]
    var vespa_arms: bool = rig.call("get_equipment_selection", "arms") == HandRules.VESPA_ARMS
    var rotation_by_leg: Dictionary = baked["rotations"]
    handler.get("attachment_runtime").call("restore")
    var arm_adapter: RefCounted = handler.get("preview_arm_adapter")
    if arm_adapter != null:
        arm_adapter.call("restore_weapon_mounts")
    var bones: Dictionary = rig.get("bones")
    for bone: Node3D in bones.values():
        var joint_name := String(bone.name)
        if rotation_by_leg.has(joint_name):
            bone.quaternion = rotation_by_leg[joint_name]
        elif vespa_arms and VespaPose.EXHIBIT.has(joint_name):
            bone.quaternion = VespaPose.EXHIBIT[joint_name]
        elif NexusExhibitPose.UPPER.has(joint_name):
            bone.quaternion = NexusExhibitPose.UPPER[joint_name]
    if not empty_hands and HandRules.holds_with_body(str(rig.call("get_equipment_selection", "weapon_r"))):
        rig.call("present_heavy_exhibit")
    rig.position.y = baked["stand_offset_y"]
    sera_original_transform.origin.y = rig.position.y
    handler.call("refresh_r24_motion", empty_hands)
    _seat_nexus_neck(rig, handler)
    if neon_legs or leg_set in ["S13", "FIN", "TIN", "PAK", "ORG", "KRG", "AST", "IVR", "R07"]:
        if neon_legs:
            NeonArmor.level_exhibit_soles(rig)
        var soles: Dictionary = handler.call("get_active_foot_heights")
        if soles.has("L") and soles.has("R"):
            # DisplayStand is 10mm below the actual stage pad.
            rig.position.y = 0.01 - rig.scale.y * minf(float(soles["L"]), float(soles["R"]))
            sera_original_transform.origin.y = rig.position.y


func _seat_nexus_neck(rig: Node3D, handler: RefCounted) -> void:
    var head: String = handler.call("current_for", "head")
    var torso: String = handler.call("current_for", "torso")
    # Same calibrated offsets as combat; retain the existing exhibit-only
    # application timing and its chest-local direction.
    var lift: float = handler.call("neck_seat_y", head, torso)
    if is_zero_approx(lift):
        return
    var neck := rig.get_node_or_null("Waist/Torso/Chest/Neck") as Node3D
    if neck != null:
        # This same owner restores the source before any pose or part swap.
        handler.get("attachment_runtime").call("translate_local", neck, Vector3.UP * lift)



func _apply_nexus_pose(rig: Node3D) -> bool:
    # Reuse the actual canonical animation dictionary loaded by SeraRig.
    # Bird-specific tracks have already been merged into NEXUS_pose.
    var available: Dictionary = rig.get("animations")
    for pose_name in NEXUS_POSE_NAMES:
        if not available.has(pose_name):
            continue
        var clip: Dictionary = available[pose_name]
        if (clip.get("tracks", {}) as Dictionary).is_empty():
            continue
        rig.set("current_clip", pose_name)
        rig.set("clip_time", 0.0)
        rig.set("blending_for", 1.0)
        rig.set("blend_duration", 0.0)
        rig.call("_apply_animation", 0.0)
        return true
    return false


func _capture_sera_silhouette(rig: Node3D) -> void:
    # Capture only authored opaque geometry; outline/debug/VFX copies must
    # never affect preview fit, selection shapes, or drag-time CPU work.
    var visible_parts: Array = []
    _collect_sera_geometry(rig, visible_parts)
    target_parts["CUSTOMIZE"] = visible_parts
    if is_instance_valid(nexus_room_motion):
        var top: float = 0.40
        var radius: float = 0.0
        for group in visible_parts:
            for point in group:
                var p: Vector3 = point
                top = maxf(top,p.y)
                radius = maxf(radius,Vector2(p.x,p.z+4.75).length())
        nexus_room_motion.set_scanner_bounds(top,radius)

func _mesh_outline_local_vertices(mesh: Mesh) -> PackedVector3Array:
    # SurfaceTool emits duplicate triangle vertices. Cache their unique local
    # positions once per mesh, then transform the current pose at each capture.
    var mesh_id: int = mesh.get_instance_id()
    if customize_silhouette_vertex_cache.has(mesh_id):
        return customize_silhouette_vertex_cache[mesh_id]
    var local_vertices := PackedVector3Array()
    if mesh is ArrayMesh:
        var array_mesh: ArrayMesh = mesh as ArrayMesh
        var seen: Dictionary = {}
        for surface_index in range(array_mesh.get_surface_count()):
            var arrays: Array = array_mesh.surface_get_arrays(surface_index)
            if arrays.size() <= Mesh.ARRAY_VERTEX:
                continue
            var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
            for vertex in points:
                if seen.has(vertex):
                    continue
                seen[vertex] = true
                local_vertices.append(vertex)
    # PrimitiveMesh or unavailable CPU surfaces: retain the old safe fallback.
    if local_vertices.is_empty():
        var aabb: AABB = mesh.get_aabb()
        for ix in [0.0, 1.0]:
            for iy in [0.0, 1.0]:
                for iz in [0.0, 1.0]:
                    local_vertices.append(
                        aabb.position + aabb.size * Vector3(ix, iy, iz))
    customize_silhouette_vertex_cache[mesh_id] = local_vertices
    return local_vertices

func _collect_sera_geometry(node: Node, visible_parts: Array) -> void:
    if bool(node.get_meta("sera_generated_live_edge", false)) or (
            bool(node.get_meta("FX_NO_OUTLINE", false))) or (
            bool(node.get_meta("sera_no_view_edges", false))):
        return
    if node is MeshInstance3D:
        var piece: MeshInstance3D = node as MeshInstance3D
        # Detached weapons belong to the floor rack, not the scan volume.
        if _weapon_rack.is_mounted(piece):
            return
        # Ignore hidden variants and the separate sword slash effect.
        if piece.mesh != null and piece.is_visible_in_tree() and piece.name != "Swordeffect":
            var local_vertices: PackedVector3Array = _mesh_outline_local_vertices(piece.mesh)
            if local_vertices.size() >= 3:
                var world_vertices := PackedVector3Array()
                var pose: Transform3D = piece.global_transform
                world_vertices.resize(local_vertices.size())
                for i in range(local_vertices.size()):
                    world_vertices[i] = pose * local_vertices[i]
                visible_parts.append(world_vertices)
    for child in node.get_children():
        _collect_sera_geometry(child, visible_parts)

func _camera() -> void:
    cam = Camera3D.new()
    cam.name = "NexusPortraitCamera"
    cam.position = Vector3(0.0, 3.88, 11.60)
    cam.near = 0.05
    cam.keep_aspect = Camera3D.KEEP_HEIGHT
    cam.fov = DisplayProfile.vertical_fov(63.0,
        get_viewport().get_visible_rect().size)
    add_child(cam)
    cam.look_at(Vector3(0.0, 2.78, -6.75), Vector3.UP)
    cam.current = true
    var finishes: Array[StandardMaterial3D] = []
    for index in 8:
        finishes.append(_mat(index))
    _weapon_rack.install(cam, _nexus_readable_armor_mesh(), finishes)
    if _r6 != null:
        _r6.set_focus_exhibit(sera_display_stand, _weapon_rack)
    _show_overview_rack()
    overview_pose = cam.transform
    overview_fov = cam.fov
    _display_height_factor = DisplayProfile.height_factor(
        get_viewport().get_visible_rect().size)
    get_viewport().size_changed.connect(_on_display_size_changed)

# Restore reference horizontal framing during a live display-mode switch.
func _on_display_size_changed() -> void:
    var next_factor: float = DisplayProfile.height_factor(
        get_viewport().get_visible_rect().size)
    if cam != null and not is_equal_approx(next_factor, _display_height_factor):
        cam.fov = DisplayProfile.reframe_vertical_fov(
            cam.fov, _display_height_factor, next_factor)
        overview_fov = DisplayProfile.reframe_vertical_fov(
            overview_fov, _display_height_factor, next_factor)
        if cam.projection == Camera3D.PROJECTION_ORTHOGONAL:
            cam.size *= next_factor / _display_height_factor
        _display_height_factor = next_factor
    call_deferred("_layout_hud")
    _refresh_focus_device_visibility()

func _wall_mark() -> void:
    var logo := Label3D.new()
    logo.name = "NexusRoomMarkLogo"
    logo.text = "///"
    logo.font = LaboSkin.display_font()
    logo.font_size = 120
    logo.pixel_size = 0.008
    logo.modulate = Color("#a4b5d1")
    logo.position = Vector3(0.0, 5.57, -11.33)
    add_child(logo)
    var name := Label3D.new()
    name.name = "NexusRoomMarkName"
    name.text = "S E R A   /   N E X U S"
    name.font = LaboSkin.display_font()
    name.font_size = 80
    name.pixel_size = 0.006
    name.modulate = Color("#b4c5dd")
    name.position = Vector3(0.0, 4.88, -11.32)
    name.set_meta("FX_NO_OUTLINE", true)
    add_child(name)
    var subtitle := Label3D.new()
    subtitle.name = "NexusRoomMarkSubtitle"
    subtitle.text = "CENTRAL OPERATIONS  /  A1"
    subtitle.font = LaboSkin.display_font()
    subtitle.font_size = 54
    subtitle.pixel_size = 0.004
    subtitle.modulate = Color("#8598a9")
    subtitle.position = Vector3(0.0, 4.46, -11.32)
    subtitle.set_meta("FX_NO_OUTLINE", true)
    add_child(subtitle)

# The room mark is near the overview camera, not painted on the gate.
# Hide it during equipment closeups so it cannot obscure the machine.
func _nexus_set_room_mark_visible(value: bool) -> void:
    for label in ["NexusRoomMarkLogo","NexusRoomMarkName","NexusRoomMarkSubtitle"]:
        var mark := get_node_or_null(label) as Label3D
        if is_instance_valid(mark):
            mark.visible = value


# Outline geometry is derived from the actual visible 3D display/model meshes,
# not approximate hand-authored screen-space hexagons or extra GPU geometry.

var nexus_diag_button: Panel
var nexus_diag_panel: Panel
var nexus_diag_text: Label
var nexus_diag_full_report: String = ""
var nexus_diag_copy: Panel
var nexus_diag_close: Panel

func _install_nexus_diag() -> void:
    nexus_diag_button = _placement_launcher_panel("診断 / DIAG", "NexusDiagnostic")
    nexus_diag_button.z_index = 20
    nexus_diag_panel = Panel.new()
    nexus_diag_panel.z_index = 21
    nexus_diag_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
    nexus_diag_panel.add_theme_stylebox_override("panel", _menu_body_style())
    hud.add_child(nexus_diag_panel)
    nexus_diag_text = Label.new()
    nexus_diag_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
    nexus_diag_text.add_theme_font_size_override("font_size", 16)
    nexus_diag_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    nexus_diag_panel.add_child(nexus_diag_text)
    nexus_diag_copy = _placement_launcher_panel("コピー / COPY", "NexusDiagCopy")
    nexus_diag_close = _placement_launcher_panel("閉じる / CLOSE", "NexusDiagClose")
    nexus_diag_copy.z_index = 22
    nexus_diag_close.z_index = 22
    _set_nexus_diag_visible(false)
    _layout_nexus_diag()

func _set_nexus_diag_visible(active: bool) -> void:
    nexus_diag_panel.visible = active
    nexus_diag_copy.visible = active
    nexus_diag_close.visible = active

func _layout_nexus_diag() -> void:
    if not is_instance_valid(nexus_diag_button):
        return
    var view: Vector2 = hud.size
    nexus_diag_button.size = Vector2(116, 44)
    nexus_diag_button.position = Vector2(view.x - 132, 42)
    nexus_diag_panel.position = Vector2(16, view.y * 0.12)
    nexus_diag_panel.size = Vector2(view.x - 32, view.y * 0.72)
    nexus_diag_text.position = Vector2(12, 12)
    nexus_diag_text.size = nexus_diag_panel.size - Vector2(24, 78)
    nexus_diag_copy.position = nexus_diag_panel.position + Vector2(12, nexus_diag_panel.size.y - 58)
    nexus_diag_close.position = nexus_diag_panel.position + Vector2(nexus_diag_panel.size.x * 0.5, nexus_diag_panel.size.y - 58)
    nexus_diag_copy.size = Vector2(nexus_diag_panel.size.x * 0.45, 46)
    nexus_diag_close.size = nexus_diag_copy.size

func _nexus_diag_report() -> String:
    var room_info := "R6" if _r6 != null else "OLD / " + _room_load_failure
    var lines: PackedStringArray = ["NEXUS / EQUIPMENT DIAG", "Room: " + room_info,
        "Rig: " + str(is_instance_valid(sera_display_rig))]
    if is_instance_valid(sera_display_rig) and sera_display_rig.has_method("get_equipment_options"):
        var rig: Node3D = sera_display_rig
        lines.append("Stage: " + str(rig.get_meta("equipment_init_stage", "before equipment")))
        lines.append("Bones: " + str((rig.get("bones") as Dictionary).size()))
        lines.append("Ready: " + str(rig.get("equipment_display_ready")))
        lines.append("Handler: " + str(is_instance_valid(rig.get("equipment_handler"))))
        for slot in ["head", "torso", "legs", "arms", "booster", "weapon_r", "weapon_l"]:
            lines.append(slot + ": " + str(rig.call("get_equipment_options", slot)))
    for path in [
        "scripts/sera_equipment.gd", "scripts/sera_attachment_runtime.gd",
        "scripts/sera_attachment_fit.gd", "scripts/sera_grave_head.gd",
        "tools/equipment_intake/f1_candidate_preview.gd",
        "tools/equipment_intake/r24_candidate_preview.gd",
        "scripts/sera_flat_armor_shader.gd",
        "tools/modeling_studio/native_preview/torso_articulation.gd",
        "scripts/back_thruster_fx.gd", "assets/sera_equipment_data.gd",
        "assets/sera_lower_body_d_data.gd", "assets/sera_head_c_data.gd",
        "assets/sera_camera_eye_head_data.gd",
        "tools/equipment_intake/bst_s01_r03.glb",
        "tools/equipment_intake/r24_model.scn",
        "shaders/sera_grave_r13.gdshader"]:
        var full_path: String = "res://" + path
        var resource: Resource = ResourceLoader.load(full_path)
        var status: String = "MISSING/LOAD FAILED" if resource == null else "OK"
        if resource is Script and not resource.can_instantiate():
            status = "INVALID"
        lines.append(path.get_file() + ": " + status)
    lines.append("--- ENGINE LOG (local) ---")
    var log_file: FileAccess = FileAccess.open("user://logs/godot.log", FileAccess.READ)
    if log_file == null:
        lines.append("Log unavailable: " + str(FileAccess.get_open_error()))
    else:
        # Keep the report bounded; preserve the first errors as well as the tail.
        var length: int = log_file.get_length()
        var head_size: int = mini(length, 65536)
        lines.append(log_file.get_buffer(head_size).get_string_from_utf8())
        if length > head_size:
            log_file.seek(maxi(head_size, length - 65536))
            lines.append("--- LOG TAIL ---")
            lines.append(log_file.get_buffer(mini(65536, length - log_file.get_position())).get_string_from_utf8())
        log_file.close()
    return "\n".join(lines)

func _route_nexus_diag(event: InputEvent) -> bool:
    if not is_instance_valid(nexus_diag_button):
        return false
    var pressed: bool = false
    var point: Vector2 = Vector2.ZERO
    if event is InputEventScreenTouch:
        pressed = event.pressed
        point = event.position
    elif event is InputEventMouseButton:
        pressed = event.pressed and event.button_index == MOUSE_BUTTON_LEFT
        point = event.position
    if nexus_diag_panel.visible:
        if pressed and nexus_diag_close.get_global_rect().has_point(point):
            _set_nexus_diag_visible(false)
        elif pressed and nexus_diag_copy.get_global_rect().has_point(point):
            DisplayServer.clipboard_set(nexus_diag_full_report)
        return true
    if pressed and nexus_diag_button.get_global_rect().has_point(point):
        nexus_diag_full_report = _nexus_diag_report()
        nexus_diag_text.text = nexus_diag_full_report.split("--- ENGINE LOG (local) ---")[0] + "\nCOPY: full engine log"
        _set_nexus_diag_visible(true)
        return true
    return false


func _hud() -> void:
    var canvas := CanvasLayer.new()
    canvas.name = "NexusInteractiveHUD"
    # The viewport-wide visible-ID ink is layer 1; all NEXUS UI should
    # remain above the ink even when both scenes draw in the same viewport.
    canvas.layer = 2
    add_child(canvas)
    hud = Control.new()
    hud.name = "NexusOverlay"
    hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
    canvas.add_child(hud)
    # Share LABO font roles/theme without adding per-card shaders or draw passes.
    hud.theme = LaboSkin.common_theme()
    hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    # CanvasLayer is not a Control container. Explicit viewport sizing avoids
    # an invisible 0x0 HUD on Android when entering this scene.
    hud.size = get_viewport().get_visible_rect().size
    hud.resized.connect(_layout_hud)

    # Keep the minimum navigation controls available even if a later
    # menu/preview initialization raises a runtime error.
    explore_panel = Panel.new()
    explore_panel.name = "ExitToBase"
    explore_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
    explore_panel.add_theme_stylebox_override("panel", _menu_style())
    hud.add_child(explore_panel)
    explore_label = Label.new()
    explore_label.text = "EXIT TO BASE"
    explore_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    explore_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    explore_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
    explore_label.add_theme_font_size_override("font_size", 19)
    explore_label.add_theme_color_override("font_color", Color("#ddfaff"))
    explore_panel.add_child(explore_label)
    # The basic exit control is sized before more complex menu work begins.
    var hud_view: Vector2 = hud.size
    var hud_margin: float = maxf(16.0, hud_view.x * 0.04)
    explore_panel.position = Vector2(hud_margin, hud_view.y - hud_margin - 66.0)
    explore_panel.size = Vector2(minf(190.0, hud_view.x * 0.43), 66.0)
    explore_label.position = Vector2.ZERO
    explore_label.size = explore_panel.size
    explore_panel.visible = focused_target != "CUSTOMIZE"
    # The project version alone cannot distinguish a loaded R6 from recovery.
    var version_label := VersionIndicator.attach(hud)
    version_label.offset_left = -216.0
    if _r6 != null:
        version_label.text += " / R6"
    else:
        version_label.text += " / OLD"
        version_label.add_theme_color_override("font_color", Color("#ffcb73"))
    _install_nexus_diag()
    # The launchers use precisely the same Panel HUD and raw hit-test as EXIT.
    # Bilingual fallback keeps the entry legible if a Japanese glyph is absent.
    placement_entry_button = _placement_launcher_panel(
        "正規配置 / PLACE", "NexusPlaceEntry")
    angle_entry_button = _placement_launcher_panel(
        "アングル正規配置 / ANGLE", "NexusAngleEntry")
    placement_entry_button.visible = true
    angle_entry_button.visible = false
    _sync_placement_launchers()

    outline = NexusSelectionOutline.new()
    outline.name = "SelectableSilhouettes"
    outline.mouse_filter = Control.MOUSE_FILTER_IGNORE
    hud.add_child(outline)
    outline.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

    back_panel = Panel.new()
    back_panel.name = "BackToOverview"
    back_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
    back_panel.add_theme_stylebox_override("panel", _menu_style())
    back_panel.visible = false
    hud.add_child(back_panel)
    back_arrow = Label.new()
    back_arrow.text = "<"
    back_arrow.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    back_arrow.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    back_arrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
    back_arrow.add_theme_font_size_override("font_size", 32)
    back_arrow.add_theme_color_override("font_color", Color("#a6f0ff"))
    back_panel.add_child(back_arrow)

    focus_panel = Panel.new()
    focus_panel.name = "FocusedMenu"
    focus_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
    focus_panel.add_theme_stylebox_override("panel", _menu_body_style())
    focus_panel.visible = false
    hud.add_child(focus_panel)
    focus_header = Panel.new()
    focus_header.name = "OpaqueMenuHeader"
    focus_header.mouse_filter = Control.MOUSE_FILTER_IGNORE
    focus_header.add_theme_stylebox_override("panel", _menu_header_style())
    focus_panel.add_child(focus_header)
    focus_title = Label.new()
    focus_title.name = "DestinationTitle"
    focus_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
    focus_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    focus_title.add_theme_font_size_override("font_size", 21)
    focus_title.add_theme_color_override("font_color", Color("#e1f3fd"))
    focus_header.add_child(focus_title)
    _create_customization_stats()
    _create_customize_mode_tabs()
    # CUSTOMIZE's second, tall right-side menu scaffold. No fabricated
    # actions: both menus remain placeholders until their contents are defined.
    customize_right_panel = Panel.new()
    customize_right_panel.name = "CustomizeTallRightMenu"
    customize_right_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
    customize_right_panel.add_theme_stylebox_override("panel", _menu_body_style())
    customize_right_panel.visible = false
    hud.add_child(customize_right_panel)
    customize_right_header = Panel.new()
    customize_right_header.name = "CustomizeTallRightHeader"
    customize_right_header.mouse_filter = Control.MOUSE_FILTER_IGNORE
    customize_right_header.add_theme_stylebox_override("panel", _menu_header_style())
    customize_right_panel.add_child(customize_right_header)
    _create_equipment_controls()
    _create_single_part_preview()
    _create_fullbody_preview_frame()
    _create_customization_part_stats()
    _create_customization_part_picker()
    action_panel = Panel.new()
    action_panel.name = "DestinationAction"
    action_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
    training_start_style = _action_style()
    action_panel.add_theme_stylebox_override("panel", training_start_style)
    focus_panel.add_child(action_panel)
    action_label = Label.new()
    action_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
    action_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    action_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    action_label.add_theme_font_size_override("font_size", 21)
    action_label.add_theme_color_override("font_color", Color("#ffffff"))
    action_panel.add_child(action_label)
    _create_training_controls()
    _create_deployment_controls()
    _create_system_controls()
    _create_archive_records()
    _apply_labo_typography()
    _refresh_customization_stats()
    _create_outline_debug()
    _create_nexus_ambience_ui()
    _layout_hud()
    _update_projected_silhouettes()

# TRAINING target defaults are global preferences, not save-slot equipment data.
# The touch hit zones use the same raw screen input as the other NEXUS menus.
func _create_training_controls() -> void:
    training_settings = TrainingDefaults.load_defaults()
    training_heading = Label.new()
    training_heading.name = "TrainingDefaultsHeading"
    training_heading.text = "TRAINING  /  TAP TO CHANGE"
    training_heading.mouse_filter = Control.MOUSE_FILTER_IGNORE
    training_heading.add_theme_font_size_override("font_size", 14)
    training_heading.add_theme_color_override("font_color", Color("#bdeaff"))
    training_heading.visible = false
    focus_panel.add_child(training_heading)
    for option_name in ["TARGET MOTION", "AUTO ATTACK", "ATTACK TYPE", "WR05 SPEED"]:
        var row := Panel.new()
        row.name = "Training" + option_name.replace(" ", "")
        row.mouse_filter = Control.MOUSE_FILTER_IGNORE
        row.add_theme_stylebox_override("panel", LaboSkin.card_style("normal"))
        row.visible = false
        focus_panel.add_child(row)
        var caption := Label.new()
        caption.text = option_name
        caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
        caption.add_theme_font_size_override("font_size", 13)
        caption.add_theme_color_override("font_color", Color("#8fbbcf"))
        row.add_child(caption)
        var value := Label.new()
        value.mouse_filter = Control.MOUSE_FILTER_IGNORE
        value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
        value.add_theme_font_size_override("font_size", 19)
        value.add_theme_color_override("font_color", Color("#e4faff"))
        row.add_child(value)
        training_option_rows.append({"panel": row, "label": caption, "value": value})
    training_footer = Label.new()
    training_footer.name = "TrainingDefaultsSaved"
    training_footer.text = "SAVED AUTOMATICALLY"
    training_footer.mouse_filter = Control.MOUSE_FILTER_IGNORE
    training_footer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    training_footer.add_theme_font_size_override("font_size", 12)
    training_footer.add_theme_color_override("font_color", Color("#8bc9da"))
    training_footer.visible = false
    focus_panel.add_child(training_footer)
    _refresh_training_controls()

## Touch-only deployment catalog, isolated from TRAINING destination defaults.
func _create_deployment_controls() -> void:
    deployment_heading = Label.new()
    deployment_heading.name = "DeploymentSelectBoss"
    deployment_heading.text = "SELECT BOSS  /  TAP NAME TO SORTIE"
    deployment_heading.mouse_filter = Control.MOUSE_FILTER_IGNORE
    deployment_heading.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    deployment_heading.add_theme_font_size_override("font_size", 14)
    deployment_heading.add_theme_color_override("font_color", Color("#bdeaff"))
    deployment_heading.visible = false
    focus_panel.add_child(deployment_heading)
    for entry in BOSS_ENTRIES:
        var row := Panel.new()
        row.name = "BossEntry"
        row.mouse_filter = Control.MOUSE_FILTER_IGNORE
        row.add_theme_stylebox_override("panel", LaboSkin.card_style("selected"))
        row.visible = false
        focus_panel.add_child(row)
        var name_label := Label.new()
        name_label.name = "BossName"
        name_label.text = str(entry["name"])
        name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
        name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
        name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
        name_label.add_theme_font_size_override("font_size", 21)
        name_label.add_theme_color_override("font_color", Color("#e4faff"))
        row.add_child(name_label)
        deployment_rows.append({"row": row, "label": name_label,
            "scene": str(entry["scene"])})

func _set_deployment_visible(show: bool) -> void:
    if deployment_heading != null:
        deployment_heading.visible = show
    for entry in deployment_rows:
        (entry["row"] as Panel).visible = show

func _layout_deployment_controls() -> void:
    if deployment_heading == null:
        return
    var width: float = maxf(10.0, focus_panel.size.x - 32.0)
    deployment_heading.position = Vector2(16.0, focus_header.size.y + 12.0)
    deployment_heading.size = Vector2(width, 50.0)
    # 出撃先が増えて枠の高さに収まらない時は、行の間隔と高さを一緒に詰める。
    var rows_top: float = focus_header.size.y + 72.0
    var pitch: float = minf(90.0,
        (focus_panel.size.y - rows_top) / maxf(1.0, float(deployment_rows.size())))
    for i in range(deployment_rows.size()):
        var row: Panel = deployment_rows[i]["row"]
        row.position = Vector2(16.0, rows_top + float(i) * pitch)
        row.size = Vector2(width, pitch - 18.0)
        var label: Label = deployment_rows[i]["label"]
        label.position = Vector2.ZERO
        label.size = row.size
        label.add_theme_font_size_override("font_size",
            17 if focus_panel.size.x < 280.0 else 21)

func _tap_deployment_boss(point: Vector2) -> void:
    var local: Vector2 = point - focus_panel.position
    for entry in deployment_rows:
        var row: Panel = entry["row"]
        if Rect2(row.position, row.size).has_point(local):
            _start_boss_scene(str(entry["scene"]))
            return

func _start_boss_scene(scene_path: String) -> void:
    if focused_target != "DEPLOYMENT" or in_transition or _mission_departing():
        return
    var portal := get_node_or_null("DeploymentGateLightspill") as Node3D
    if not is_instance_valid(portal) or not is_instance_valid(nexus_room_motion):
        push_error("NEXUS mission gate geometry unavailable")
        return
    in_transition = true
    var transition := NexusMissionTransition.new()
    transition.name = "NexusMissionTransition"
    get_tree().root.add_child(transition)
    transition.run(self, cam, portal, hud, _nexus_bgm_player, nexus_room_motion, scene_path)

func _mission_departing() -> bool:
    return get_tree().root.get_node_or_null("NexusMissionTransition") != null

func recover_mission_departure() -> void:
    in_transition = false
    nexus_transition_elapsed = 0.0
    _focus_arrived("DEPLOYMENT")

func _set_training_visible(show: bool) -> void:
    training_heading.visible = show
    training_footer.visible = show
    for entry in training_option_rows:
        var panel: Panel = entry["panel"]
        panel.visible = show

func _layout_training_controls() -> void:
    if training_heading == null:
        return
    var margin: float = 16.0
    var content_width: float = maxf(10.0, focus_panel.size.x - margin * 2.0)
    training_heading.position = Vector2(margin, focus_header.size.y + 12.0)
    training_heading.size = Vector2(content_width, 23.0)
    var top: float = focus_header.size.y + 44.0
    var bottom: float = action_panel.position.y - 30.0
    var gap: float = 9.0
    var height: float = clampf((bottom - top - gap * 3.0) / 4.0, 32.0, 72.0)
    for i in range(training_option_rows.size()):
        var entry: Dictionary = training_option_rows[i]
        var row: Panel = entry["panel"]
        row.position = Vector2(margin, top + float(i) * (height + gap))
        row.size = Vector2(content_width, height)
        var caption: Label = entry["label"]
        caption.position = Vector2(12.0, 0.0)
        caption.size = Vector2(row.size.x - 24.0, row.size.y * 0.48)
        var value: Label = entry["value"]
        value.position = Vector2(12.0, row.size.y * 0.40)
        value.size = Vector2(row.size.x - 24.0, row.size.y * 0.56)
    training_footer.position = Vector2(margin, action_panel.position.y - 18.0)
    training_footer.size = Vector2(content_width, 15.0)

func _refresh_training_controls() -> void:
    if training_option_rows.size() != 4:
        return
    var speed: Label = training_option_rows[3]["value"]
    speed.text = "%.2fx  >" % (int(training_settings.get("wr05_percent", 100)) / 100.0)
    var motion: Label = training_option_rows[0]["value"]
    motion.text = "MOVE  >" if bool(training_settings.get("move_enabled", true)) else "HOLD  >"
    var auto_attack: Label = training_option_rows[1]["value"]
    auto_attack.text = "ON  >" if bool(training_settings.get("auto_fire_enabled", true)) else "OFF  >"
    var attack_type: int = clampi(int(training_settings.get("attack_type", 0)), 0, 3)
    var attack: Label = training_option_rows[2]["value"]
    attack.text = ["AIM", "LEAD", "SHOCK", "ARC"][attack_type] + "  >"

func _tap_training_control(point: Vector2) -> bool:
    var local: Vector2 = point - focus_panel.position
    for i in range(training_option_rows.size()):
        var row: Panel = training_option_rows[i]["panel"]
        if not Rect2(row.position, row.size).has_point(local):
            continue
        match i:
            0:
                training_settings["move_enabled"] = not bool(training_settings.get("move_enabled", true))
            1:
                training_settings["auto_fire_enabled"] = not bool(training_settings.get("auto_fire_enabled", true))
            2:
                training_settings["attack_type"] = (int(training_settings.get("attack_type", 0)) + 1) % 4
            3:
                var percent := int(training_settings.get("wr05_percent", 100))
                training_settings["wr05_percent"] = 100 if percent >= 300 else percent + 25
        var err: Error = TrainingDefaults.save_defaults(training_settings)
        if err != OK:
            push_error("Training defaults save failed (%d)" % err)
        _refresh_training_controls()
        return true
    return false

func _update_training_start_pulse(delta: float) -> void:
    if focused_target != "TRAINING" or in_transition or not action_panel.visible:
        return
    training_start_pulse = fposmod(training_start_pulse + delta, 1.8)
    var wave: float = 0.5 + 0.5 * sin(training_start_pulse * TAU / 1.8)
    training_start_style.bg_color = Color(0.12, 0.27 + wave * 0.025,
        0.31 + wave * 0.035, 1.0)
    training_start_style.border_color = Color(0.46 + wave * 0.13,
        0.76 + wave * 0.12, 0.82 + wave * 0.11, 1.0)

## Hit zones are handled by _input, matching the existing Android raw-touch UI.
## These labels are not Control buttons and therefore never steal preview drags.

# Read-only equipment statistics occupy the existing lower-left CUSTOMIZE
# square. Reusing twenty stat cells keeps selection changes allocation-free.
# Single persistent view selector, above the active status window.
# Raw NEXUS touch routing handles taps, so neither tab captures GUI input.
func _create_customize_mode_tabs() -> void:
    customize_mode_bar = Panel.new()
    customize_mode_bar.name = "CustomizeViewModeBar"
    customize_mode_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
    customize_mode_bar.add_theme_stylebox_override(
        "panel", _menu_body_style())
    customize_mode_bar.visible = false
    hud.add_child(customize_mode_bar)
    for label_text in ["全身表示", "単体表示", "塗装"]:
        var tab := Panel.new()
        tab.name = "CustomizeMode_" + str(customize_mode_tabs.size())
        tab.mouse_filter = Control.MOUSE_FILTER_IGNORE
        customize_mode_bar.add_child(tab)
        var label := Label.new()
        label.text = label_text
        label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
        label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
        label.mouse_filter = Control.MOUSE_FILTER_IGNORE
        label.add_theme_font_override("font", LaboSkin.equipment_font())
        label.add_theme_font_size_override("font_size", 22)
        tab.add_child(label)
        customize_mode_tabs.append(tab)
        customize_mode_labels.append(label)
    _refresh_customize_mode_tabs()


func _refresh_customize_mode_tabs() -> void:
    for i in range(customize_mode_tabs.size()):
        var selected: bool = i == customize_display_mode
        customize_mode_tabs[i].add_theme_stylebox_override(
            "panel", LaboSkin.terminal_segment_style(
                "selected" if selected else "normal"))
        customize_mode_labels[i].add_theme_color_override(
            "font_color", Color("#eafaff") if selected else Color("#a2bac6"))


func _layout_customize_mode_tabs() -> void:
    if customize_mode_bar == null or hud == null:
        return
    customize_mode_bar.visible = focused_target == "CUSTOMIZE"
    var view: Vector2 = hud.size
    customize_mode_bar.position = Vector2(view.x * 0.035, view.y * 0.020)
    customize_mode_bar.size = Vector2(view.x * 0.930,
        clampf(view.y * 0.051, 51.0, 68.0))
    var padding: float = 5.0
    var gap: float = 8.0
    # Keep both diagnostic shortcuts off the paint tab and the stat rows.
    if customize_mode_bar.visible and is_instance_valid(nexus_diag_button) and is_instance_valid(outline_debug_button):
        customize_mode_bar.size.x -= nexus_diag_button.size.x + outline_debug_button.size.x + 2.0 * gap
        var row_y := customize_mode_bar.position.y + customize_mode_bar.size.y * 0.5
        var x := customize_mode_bar.position.x + customize_mode_bar.size.x + gap
        outline_debug_button.position = Vector2(x, row_y - outline_debug_button.size.y * 0.5)
        nexus_diag_button.position = Vector2(x + outline_debug_button.size.x + gap, row_y - nexus_diag_button.size.y * 0.5)
    var tab_width: float = (customize_mode_bar.size.x - padding * 2.0 - gap * 2.0) / 3.0
    for i in range(customize_mode_tabs.size()):
        var tab: Panel = customize_mode_tabs[i]
        tab.position = Vector2(padding + float(i) * (tab_width + gap), padding)
        tab.size = Vector2(tab_width, customize_mode_bar.size.y - padding * 2.0)
        customize_mode_labels[i].position = Vector2.ZERO
        customize_mode_labels[i].size = tab.size


func _tap_customize_mode(point: Vector2) -> bool:
    if focused_target != "CUSTOMIZE" or customize_mode_bar == null or (
            not customize_mode_bar.visible or
            not customize_mode_bar.get_global_rect().has_point(point)):
        return false
    for i in range(customize_mode_tabs.size()):
        if customize_mode_tabs[i].get_global_rect().has_point(point):
            if i == 2:
                _open_equipment_paint()
            else:
                if is_instance_valid(equipment_paint_ui):
                    equipment_paint_ui.hide()
                _set_customize_mode(i)
            break
    return true


func _open_equipment_paint() -> void:
    if in_transition or not is_instance_valid(sera_display_rig):
        return
    _set_customize_mode(0)
    _clear_customization_part_glow()
    if not is_instance_valid(equipment_paint_ui):
        equipment_paint_ui = EquipmentPaintUI.new()
        hud.add_child(equipment_paint_ui)
    equipment_paint_ui.position = customize_right_panel.position
    equipment_paint_ui.size = customize_right_panel.size
    equipment_paint_ui.move_to_front()
    equipment_paint_ui.call("open", sera_display_rig, SeraSave)

func _set_customize_mode(mode: int) -> void:
    if mode < 0 or mode > 1:
        return
    customize_display_mode = mode
    if mode != 0:
        customize_touch_id = -1
        customize_mouse_drag = false
    _refresh_customize_mode_tabs()
    if focused_target != "CUSTOMIZE":
        return
    # Camera/model approach may still be animating. Apply actual viewport
    # visibility only once both transitions finish.
    if in_transition:
        _layout_hud()
        return
    if CUSTOMIZE_SPECIAL_PRESENTATION_ENABLED:
        for room_visual in nexus_room_visuals:
            room_visual.hide()
    if mode == 0:
        if is_instance_valid(sera_display_rig):
            sera_display_rig.visible = true
        _refresh_customization_exhibit()
        if customize_single_part_preview != null:
            customize_single_part_preview.set_preview_active(false)
            customize_single_part_preview.visible = false
        _sync_customization_part_glow()
    else:
        _clear_customization_part_glow()
        _weapon_rack.release()
        if is_instance_valid(sera_display_rig):
            sera_display_rig.visible = false
        _refresh_single_part_preview(customize_part_preview_slot)
    _layout_hud()


# The full-body view is drawn by the shared NEXUS 3D camera, not another
# SubViewport. A tiny 2D rim supplies the same framing as the part viewer.
func _create_fullbody_preview_frame() -> void:
    customize_fullbody_preview_frame = PreviewRim.new()
    customize_fullbody_preview_frame.name = "CustomizeFullbodyTechFrame"
    customize_fullbody_preview_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
    customize_fullbody_preview_frame.visible = false
    hud.add_child(customize_fullbody_preview_frame)


func _create_customization_stats() -> void:
    customize_stats_panel = Panel.new()
    customize_stats_panel.name = "CustomizeTotalStatsPanel"
    customize_stats_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
    customize_stats_panel.add_theme_stylebox_override(
        "panel", StatUI.status_window_style())
    customize_total_accents = StatUI.attach_status_marks(customize_stats_panel)
    customize_weapon_divider = ColorRect.new()
    customize_weapon_divider.name = "CustomizeWeaponStatDivider"
    customize_weapon_divider.color = Color("#55798a")
    customize_weapon_divider.mouse_filter = Control.MOUSE_FILTER_IGNORE
    customize_weapon_divider.visible = false
    customize_stats_panel.add_child(customize_weapon_divider)
    customize_stats_panel.visible = false
    hud.add_child(customize_stats_panel)
    var total_bar := Panel.new()
    total_bar.name = "CustomizeTotalStatsHeader"
    total_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
    total_bar.add_theme_stylebox_override("panel", _menu_header_style())
    customize_stats_panel.add_child(total_bar)
    customize_total_title = Label.new()
    customize_total_title.name = "CustomizeTotalStatsTitle"
    customize_total_title.text = ""
    customize_total_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    customize_total_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
    customize_total_title.add_theme_font_override("font", LaboSkin.tracked_display_font())
    customize_total_title.add_theme_font_size_override("font_size", 20)
    customize_total_title.add_theme_color_override("font_color", Color("#d7e6ed"))
    total_bar.add_child(customize_total_title)
    total_bar.visible = false
    for col in range(2):
        customize_total_column_rules.append(StatUI.new_column_rule(
            customize_stats_panel, "CustomizeTotalColumnDivider_%d" % col))
    customize_stats_scroll = ScrollContainer.new()
    customize_stats_scroll.name = "CustomizeEquipmentStatsScroll"
    customize_stats_scroll.mouse_filter = Control.MOUSE_FILTER_PASS
    customize_stats_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
    customize_stats_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
    customize_stats_scroll.visible = false
    customize_stats_scroll.get_v_scroll_bar().value_changed.connect(
        _update_customization_weapon_divider)
    # Total combat stats belong ABOVE the SERA and the right-hand part menu.
    hud.add_child(customize_stats_scroll)
    customize_stats_grid = GridContainer.new()
    customize_stats_grid.name = "CustomizeEquipmentStatsGrid"
    customize_stats_grid.columns = 3
    customize_stats_grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
    customize_stats_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    customize_stats_grid.add_theme_constant_override("h_separation", 9)
    customize_stats_grid.add_theme_constant_override("v_separation", 1)
    customize_stats_scroll.add_child(customize_stats_grid)
    for i in range(24):
        var cell := Panel.new()
        cell.name = "EquipmentStat_" + str(i)
        cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
        var style := StyleBoxFlat.new()
        style.bg_color = Color(0.0, 0.0, 0.0, 0.0)
        style.set_corner_radius_all(0)
        cell.add_theme_stylebox_override("panel", style)
        StatUI.clear_cell_background(cell)
        cell.visible = false
        customize_stats_grid.add_child(cell)
        var name_label := Label.new()
        name_label.name = "StatName"
        name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
        name_label.clip_text = true
        name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
        name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
        cell.add_child(name_label)
        var value_label := Label.new()
        value_label.name = "StatValue"
        value_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
        value_label.clip_text = true
        value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
        value_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
        cell.add_child(value_label)
        var rule := ColorRect.new()
        rule.name = "StatColumnRule"
        rule.color = Color("#55798a")
        rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
        cell.add_child(rule)
        customize_stat_cells.append({
            "panel": cell, "name": name_label, "value": value_label,
            "rule": rule
        })


func _layout_customization_stats() -> void:
    if customize_stats_scroll == null or hud == null:
        return
    var show: bool = focused_target == "CUSTOMIZE" and customize_display_mode == 0
    customize_stats_panel.visible = show
    customize_stats_scroll.visible = show
    var view: Vector2 = hud.size
    var width: float = maxf(180.0, view.x * 0.93)
    var left: float = (view.x - width) * 0.5
    var top: float = view.y * 0.088
    var height: float = minf(view.y * 0.175, 290.0)
    customize_stats_panel.position = Vector2(left, top)
    customize_stats_panel.size = Vector2(width, height)
    StatUI.layout_status_marks(customize_total_accents, customize_stats_panel.size)
    var heading: Panel = customize_stats_panel.get_node(
        "CustomizeTotalStatsHeader") as Panel
    heading.position = Vector2.ZERO
    heading.size = Vector2(width, 0.0)
    heading.visible = false
    customize_total_title.position = Vector2.ZERO
    customize_total_title.size = Vector2.ZERO
    var inner_width: float = maxf(160.0, width - 20.0)
    var columns: int = 3 if inner_width >= 590.0 else (2 if inner_width >= 370.0 else 1)
    customize_stats_grid.columns = columns
    customize_stats_scroll.position = Vector2(left + 10.0, top + 8.0)
    customize_stats_scroll.size = Vector2(inner_width, height - 16.0)
    StatUI.layout_column_rules(customize_total_column_rules,
        Rect2(Vector2(10, 7), Vector2(inner_width, height - 14)), columns)
    var cell_width: float = floorf(
        (inner_width - 9.0 * float(columns - 1)) / float(columns))
    var cell_height: float = 44.0
    _update_customization_weapon_divider()
    for i in range(customize_stat_cells.size()):
        var entry: Dictionary = customize_stat_cells[i]
        var cell: Panel = entry["panel"]
        cell.custom_minimum_size = Vector2(cell_width, cell_height)
        var label: Label = entry["name"]
        var value: Label = entry["value"]
        StatUI.layout_metric_pair(label, value, cell_width, cell_height, 19, 25, 16, 20)
        (entry["rule"] as ColorRect).visible = false

func _update_customization_weapon_divider(_scroll_value: float = 0.0) -> void:
    if customize_weapon_divider == null or customize_stats_grid == null or (
            customize_stats_scroll == null or customize_stats_panel == null):
        return
    var weapon_first: int = customize_weapon_first_index
    var columns: int = maxi(1, customize_stats_grid.columns)
    var body_rows: int = ceili(float(maxi(0, weapon_first)) / float(columns))
    var line_y: float = 8.0 + float(body_rows) * 45.0 - 1.0 - (
        float(customize_stats_scroll.scroll_vertical))
    customize_weapon_divider.visible = (
        customize_stats_panel.visible and weapon_first >= 0 and
        line_y > 8.0 and line_y < customize_stats_panel.size.y - 8.0)
    customize_weapon_divider.position = Vector2(14.0, line_y)
    customize_weapon_divider.size = Vector2(
        maxf(30.0, customize_stats_panel.size.x - 28.0), 2.0)


func _refresh_customization_stats() -> void:
    if customize_stats_grid == null:
        return
    var selected: Dictionary = _current_system_equipment()
    var entries: Array[Dictionary] = EquipmentStatRows.from_selection(selected)
    customize_weapon_first_index = -1
    for row_index in range(entries.size()):
        if str(entries[row_index].get("group", "")) == "weapon":
            customize_weapon_first_index = row_index
            break
    var columns: int = maxi(1, customize_stats_grid.columns)
    for i in range(customize_stat_cells.size()):
        var cell: Dictionary = customize_stat_cells[i]
        var show: bool = i < entries.size()
        (cell["panel"] as Panel).visible = show
        (cell["rule"] as ColorRect).visible = false
        if show:
            (cell["name"] as Label).text = str(entries[i]["label"])
            (cell["value"] as Label).text = str(entries[i]["value"])
            var row: Panel = cell["panel"] as Panel
            StatUI.layout_metric_pair(
                cell["name"] as Label, cell["value"] as Label,
                row.custom_minimum_size.x, 44.0, 19, 25, 16, 20)
    _layout_customization_stats()


func _create_equipment_controls() -> void:
    customize_equipment_header = Label.new()
    customize_equipment_header.text = ""
    customize_equipment_header.mouse_filter = Control.MOUSE_FILTER_IGNORE
    customize_equipment_header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    customize_equipment_header.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    customize_right_header.add_child(customize_equipment_header)
    # Each row is ONLY the installed part's name, not a model-set selector.
    for slot in CUSTOMIZE_SLOTS:
        var button := Button.new()
        button.name = "Equipment_" + slot
        button.text = ""
        button.alignment = HORIZONTAL_ALIGNMENT_LEFT
        button.clip_contents = true
        button.mouse_filter = Control.MOUSE_FILTER_IGNORE
        var caption := Label.new()
        caption.name = "EquipmentName"
        caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
        caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
        caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
        caption.clip_text = true
        caption.add_theme_font_override("font", LaboSkin.equipment_font())
        caption.add_theme_font_size_override("font_size", EQUIPMENT_NAME_SIZE)
        button.add_child(caption)
        # Reserve the full right-hand hit area for a distinct thumbnail control.
        # Duplication keeps the shared LABO StyleBox cache untouched.
        var row_normal: StyleBoxFlat = (
            LaboSkin.terminal_segment_style("normal").duplicate(true) as StyleBoxFlat)
        row_normal.content_margin_left = 17.0
        row_normal.content_margin_right = 64.0
        var row_active: StyleBoxFlat = (
            LaboSkin.terminal_segment_style("selected").duplicate(true) as StyleBoxFlat)
        row_active.content_margin_left = 17.0
        row_active.content_margin_right = 64.0
        row_active.bg_color = Color("#2b596b")
        row_active.border_color = Color("#adeeff")
        row_active.border_width_top = 2
        row_active.border_width_left = 2
        row_active.border_width_right = 2
        button.add_theme_stylebox_override("normal", row_normal)
        button.add_theme_stylebox_override("hover", row_active)
        button.add_theme_stylebox_override("pressed", row_active)
        button.add_theme_color_override("font_color", Color("#e2eef2"))
        customize_right_panel.add_child(button)
        var expand := Button.new()
        expand.name = "EquipmentThumbnailExpand"
        expand.text = ""
        expand.focus_mode = Control.FOCUS_NONE
        # NEXUS dispatches raw touch/mouse events; the visual Button must not
        # consume gestures before _tap_equipment_control receives coordinates.
        expand.mouse_filter = Control.MOUSE_FILTER_IGNORE
        expand.add_theme_stylebox_override(
            "normal", LaboSkin.terminal_segment_style("normal"))
        expand.add_theme_stylebox_override(
            "hover", LaboSkin.terminal_segment_style("selected"))
        expand.add_theme_stylebox_override(
            "pressed", LaboSkin.terminal_segment_style("selected"))
        button.add_child(expand)
        # Four matte vector tiles: a thumbnail-grid icon with no missing glyph,
        # texture allocation, glow, or extra SubViewport.
        for tile_index in range(4):
            var tile := ColorRect.new()
            tile.name = "ThumbnailTile_" + str(tile_index)
            tile.color = Color("#9fd7e6") if tile_index == 0 else Color("#55798a")
            tile.mouse_filter = Control.MOUSE_FILTER_IGNORE
            expand.add_child(tile)
        var underline := ColorRect.new()
        underline.name = "EquipmentNameUnderline"
        underline.color = Color("#55798a")
        underline.mouse_filter = Control.MOUSE_FILTER_IGNORE
        underline.size = Vector2(0.0, 1.0)
        button.add_child(underline)
        customize_equipment_rows[slot] = {
            "panel": button, "caption": caption, "expand": expand, "underline": underline,
            "normal_style": row_normal, "selected_style": row_active
        }
        if slot == "arms":
            customize_equipment_rows[slot]["badge"] = _add_no_grip_badge(button)
        if slot == "booster":
            var badge := TextureRect.new()
            badge.name = "BoosterConnectionBlocked"
            badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
            badge.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
            badge.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
            badge.texture = load(NO_BOOSTER_ICON_PATH) as Texture2D
            badge.hide()
            button.add_child(badge)
            customize_equipment_rows[slot]["badge"] = badge
        if slot in HAND_SLOTS:
            var tag := Label.new()
            tag.name = "HandSlot"
            tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
            tag.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
            tag.hide()
            _skin_label(tag, LaboSkin.title_font(), 18, Color("#80d2e9"))
            button.add_child(tag)
            customize_equipment_rows[slot]["tag"] = tag
    _refresh_equipment_controls()


func _load_no_grip_icon() -> Texture2D:
    if _no_grip_icon != null:
        return _no_grip_icon
    # GitSync on Android may have the source PNG but no imported .ctex yet.
    # An optional UI image must never become a scene/script dependency.
    if FileAccess.file_exists(NO_GRIP_ICON_PATH):
        var png := FileAccess.get_file_as_bytes(NO_GRIP_ICON_PATH)
        var image := Image.new()
        if not png.is_empty() and image.load_png_from_buffer(png) == OK:
            _no_grip_icon = ImageTexture.create_from_image(image)
    if _no_grip_icon == null and ResourceLoader.exists(NO_GRIP_ICON_PATH):
        _no_grip_icon = ResourceLoader.load(NO_GRIP_ICON_PATH, "Texture2D") as Texture2D
    return _no_grip_icon


func _add_no_grip_badge(parent: Control) -> TextureRect:
    var badge := TextureRect.new()
    badge.name = "NoHandheldWeapon"
    badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
    badge.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    badge.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
    badge.texture = _load_no_grip_icon()
    badge.size = Vector2(42, 42)
    badge.position = Vector2(8, 8)
    badge.hide()
    parent.add_child(badge)
    return badge


func _layout_equipment_controls() -> void:
    if customize_equipment_header == null or customize_right_panel == null:
        return
    customize_equipment_header.position = Vector2.ZERO
    customize_equipment_header.size = customize_right_header.size
    var top: float = 9.0
    var available: float = customize_right_panel.size.y - top - 8.0
    var full := customize_display_mode == 0
    var count := BODY_SLOTS.size() if full else CUSTOMIZE_SLOTS.size()
    var row_pitch: float = maxf(41.0, available / float(count))
    # Reuse the existing rows so inspect, picker, UID and selection styling
    # remain attached to the same slot in both display modes.
    var single := full and is_instance_valid(sera_display_rig) and not (
        sera_display_rig.call("get_equipment_two_handed_blocker", "weapon_l") as Dictionary).is_empty()
    for i in range(CUSTOMIZE_SLOTS.size()):
        var slot: String = CUSTOMIZE_SLOTS[i]
        var button: Button = customize_equipment_rows[slot]["panel"]
        var on_stand: bool = full and slot in HAND_SLOTS
        if slot in HAND_SLOTS:
            var tag: Label = customize_equipment_rows[slot]["tag"]
            tag.visible = on_stand
            var margin := 48.0 if on_stand and not single else 17.0
            for key in ["normal_style", "selected_style"]:
                var style: StyleBoxFlat = customize_equipment_rows[slot][key]
                style.content_margin_left = margin
                style.content_margin_right = 64.0
            button.visible = not on_stand or (is_instance_valid(sera_display_rig) and (
                sera_display_rig.call("get_equipment_two_handed_blocker", slot) as Dictionary).is_empty())
            if not button.visible:
                continue
        if on_stand:
            _layout_hand_row(slot, single)
        else:
            button.position = Vector2(9.0, top + float(i) * row_pitch)
            button.size = Vector2(maxf(68.0, customize_right_panel.size.x - 18.0),
                maxf(37.0, row_pitch - 5.0))
        var expand: Button = customize_equipment_rows[slot]["expand"]
        var expand_side: float = clampf(button.size.y - 14.0, 32.0, 48.0)
        expand.size = Vector2(expand_side, expand_side)
        expand.position = Vector2(button.size.x - expand_side - 9.0,
            floorf((button.size.y - expand_side) * 0.5))
        var tile_side: float = clampf(floorf(expand_side * 0.18), 5.0, 8.0)
        var tile_gap: float = 4.0
        var grid_start: float = floorf(
            (expand_side - tile_side * 2.0 - tile_gap) * 0.5)
        for tile_index in range(4):
            var tile: ColorRect = expand.get_child(tile_index) as ColorRect
            tile.position = Vector2(
                grid_start + float(tile_index % 2) * (tile_side + tile_gap),
                grid_start + float(floori(float(tile_index) / 2.0)) * (
                    tile_side + tile_gap))
            tile.size = Vector2(tile_side, tile_side)
        if slot == "booster":
            var badge: TextureRect = customize_equipment_rows[slot]["badge"]
            badge.position = expand.position
            badge.size = expand.size
        _layout_equipment_name(slot)


func _layout_hand_row(slot: String, single: bool) -> void:
    var area := _weapon_area(hud.size)
    var scale_px := area.size.y / NexusWeaponRack.ROW_HEIGHT
    var width := (610.0 if single else 321.0) * scale_px
    var row_height := _hand_row_height(hud.size)
    var gap := _rack_gap(hud.size)
    var center := area.get_center().x
    var y := area.end.y + gap
    if not in_transition:
        var rack_rect := _weapon_rack.projected_rect()
        if rack_rect.has_area():
            var half_width := width * 0.5 if single else width + 6.0 * scale_px
            center = clampf(rack_rect.get_center().x,
                half_width + gap, hud.size.x - half_width - gap)
            var safe_bottom := hud.size.y - maxf(16.0, hud.size.x * 0.04)
            var body_bottom := customize_right_panel.position.y + customize_right_panel.size.y
            y = clampf(rack_rect.end.y + gap, minf(body_bottom + gap, safe_bottom - row_height),
                safe_bottom - row_height)
    var x := center - width * 0.5
    var button: Button = customize_equipment_rows[slot]["panel"]
    var tag: Label = customize_equipment_rows[slot]["tag"]
    tag.text = "R" if slot == "weapon_r" else "L"
    if single:
        var model: String = sera_display_rig.call("get_equipment_selection", slot)
        tag.text = "両手装備" if HandRules.TWO_HANDED.has(model) else "右手装備"
    else:
        x += (-1.0 if slot == "weapon_r" else 1.0) * (width * 0.5 + 6.0 * scale_px)
    # Panel has no clipping. Its children follow the panel's visibility
    # and remain under the picker even when placed below the body list.
    button.position = Vector2(x, y) - customize_right_panel.position
    button.size = Vector2(width, row_height)
    tag.size = Vector2(110 if single else 28, button.size.y)
    tag.position = Vector2(button.size.x * 0.5 - 36.0 if single else 16.0, 0)


func _layout_equipment_name(slot: String) -> void:
    var button: Button = customize_equipment_rows[slot]["panel"]
    var expand: Button = customize_equipment_rows[slot]["expand"]
    var underline: ColorRect = customize_equipment_rows[slot]["underline"]
    var caption: Label = customize_equipment_rows[slot]["caption"]
    var font: Font = caption.get_theme_font("font")
    var font_size := EQUIPMENT_NAME_SIZE
    var text_width := 0.0
    var last_width := 0.0
    if font != null:
        for line in caption.text.split("\n"):
            last_width = font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size).x
            text_width = maxf(text_width, last_width)
    var left: float = customize_equipment_rows[slot]["normal_style"].content_margin_left
    var available: float = maxf(0.0, expand.position.x - left - 12.0)
    if slot in HAND_SLOTS and customize_display_mode == 0:
        var tag: Label = customize_equipment_rows[slot]["tag"]
        if tag.size.x > 28.0:
            available = minf(available, maxf(0.0, tag.position.x - left - 8.0))
    if slot == "arms":
        var badge: TextureRect = customize_equipment_rows[slot]["badge"]
        if badge.visible:
            var side := clampf(button.size.y - 8.0, 28.0, 42.0)
            badge.size = Vector2.ONE * side
            available = maxf(0.0, available - side - 8.0)
            badge.position = Vector2(left + minf(text_width, available) + 8.0,
                floorf((button.size.y - side) * 0.5))
    caption.position = Vector2(left, 0)
    caption.size = Vector2(available, button.size.y)
    underline.visible = font != null and not caption.text.is_empty() and (
        button.modulate == Color.WHITE) and available > 2.0
    if not underline.visible:
        return
    var lines := maxi(1, caption.get_line_count())
    var text_height := font.get_height(font_size) * lines + caption.get_theme_constant("line_spacing") * (lines - 1)
    underline.position = Vector2(left,
        floorf((button.size.y + text_height) * 0.5) + 2.0)
    underline.size = Vector2(minf(last_width, available), 1.0)


func _refresh_equipment_controls() -> void:
    for slot in CUSTOMIZE_SLOTS:
        if not customize_equipment_rows.has(slot):
            continue
        var button: Button = customize_equipment_rows[slot]["panel"]
        var caption: Label = customize_equipment_rows[slot]["caption"]
        var selected_model: String = ""
        var blocker: Dictionary = {}
        if sera_display_rig != null and not (sera_display_rig.call("get_equipment_options", slot) as Array).is_empty():
            selected_model = str(sera_display_rig.call("get_equipment_selection", slot))
            blocker = sera_display_rig.call(
                "get_equipment_two_handed_blocker", slot)
        if slot == "arms":
            var badge: TextureRect = customize_equipment_rows[slot]["badge"]
            if badge.texture == null:
                badge.texture = _load_no_grip_icon()
            badge.visible = badge.texture != null and HandRules.is_weapon_arm({"arms": selected_model})
        if slot == "booster":
            var mount_badge: TextureRect = customize_equipment_rows[slot]["badge"]
            var expand_button: Button = customize_equipment_rows[slot]["expand"]
            mount_badge.visible = not blocker.is_empty()
            expand_button.visible = blocker.is_empty()
        if selected_model.is_empty():
            caption.text = "装備読込エラー / " + slot
            _layout_equipment_name(slot)
            continue
        if not blocker.is_empty():
            caption.text = str(blocker.get("name", "TWO-HANDED"))
            button.modulate = Color(0.52, 0.57, 0.61, 1.0)
            _layout_equipment_name(slot)
            continue
        button.modulate = Color.WHITE
        var uid: String = SeraSave.get_equipped_prototype(slot)
        if not uid.is_empty():
            var blueprint: String = uid.get_slice("-", 0)
            caption.text = PrototypeCatalog.equipment_lines(blueprint)
        else:
            caption.text = _default_part_name(slot, selected_model)
        if slot == "arms" and selected_model == HandRules.VESPA_ARMS:
            var badge: TextureRect = customize_equipment_rows[slot]["badge"]
            if not badge.visible:
                caption.text += "（装備不可）"
        _layout_equipment_name(slot)
    _sync_customization_row_selection()
    _refresh_customization_stats()
    if focused_target == "CUSTOMIZE" and not in_transition:
        _refresh_single_part_preview(customize_part_preview_slot)
        _refresh_customization_part_stats(customize_part_preview_slot)

# Inspecting a name highlights only the current equipment row.
# This is separate from the thumbnail button's equipment selection.
func _sync_customization_row_selection() -> void:
    for slot in CUSTOMIZE_SLOTS:
        if not customize_equipment_rows.has(slot):
            continue
        var entry: Dictionary = customize_equipment_rows[slot]
        var button: Button = entry["panel"] as Button
        var selected: bool = (focused_target == "CUSTOMIZE" and
            slot == customize_part_preview_slot and button.modulate == Color.WHITE)
        button.add_theme_stylebox_override("normal",
            entry["selected_style"] if selected else entry["normal_style"])
        var caption: Label = entry["caption"]
        caption.add_theme_color_override("font_color",
            Color("#f3fcff") if selected else Color("#e2eef2"))
        var expand: Button = entry["expand"] as Button
        expand.add_theme_stylebox_override("normal",
            LaboSkin.terminal_segment_style("selected" if selected else "normal"))
        (entry["underline"] as ColorRect).color = (
            Color("#adeeff") if selected else Color("#55798a"))


func _default_part_name(slot: String, model: String) -> String:
    for id in PrototypeCatalog.selectable_order(false):
        var spec: Dictionary = PrototypeCatalog.spec(str(id))
        if str(spec.get("slot", "")) == slot and (
                str(spec.get("rig_set", "")) == model):
            return PrototypeCatalog.equipment_lines(str(id))
    return str(CUSTOMIZE_SLOT_LABELS.get(slot, slot))


func _equipment_hit(point: Vector2) -> bool:
    if not customize_right_panel.visible:
        return false
    if customize_right_panel.get_global_rect().has_point(point):
        return true
    if customize_display_mode != 0:
        return false
    for slot in HAND_SLOTS:
        var button: Button = customize_equipment_rows[slot]["panel"]
        if button.visible and button.get_global_rect().has_point(point):
            return true
    return not _weapon_rack.slot_at(point).is_empty()


func _tap_equipment_control(point: Vector2) -> void:
    if not is_instance_valid(sera_display_rig):
        return
    # A 3D rack projection may overlap controls near a viewport edge.
    # The visible button wins over the 3D region behind it.
    for slot in CUSTOMIZE_SLOTS:
        var row: Button = customize_equipment_rows[slot]["panel"]
        if row.visible and row.get_global_rect().has_point(point):
            var blocker: Dictionary = sera_display_rig.call(
                "get_equipment_two_handed_blocker", slot)
            if not blocker.is_empty():
                return
            var expand: Button = customize_equipment_rows[slot]["expand"]
            if expand.get_global_rect().has_point(point):
                _show_customization_part_picker(slot)
            else:
                _inspect_customization_part(slot)
            return
    if customize_display_mode == 0:
        var mounted := _weapon_rack.slot_at(point)
        if not mounted.is_empty():
            _show_customization_part_picker(mounted)

func _create_customization_part_picker() -> void:
    # SERA-wide matte/blue-grey picker; keep the existing raw-touch and
    # cached native part portraits, with no 3D renders per catalog cell.
    customize_part_picker = Control.new()
    customize_part_picker.name = "CustomizePartPickerOverlay"
    customize_part_picker.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    customize_part_picker.visible = false
    customize_part_picker.mouse_filter = Control.MOUSE_FILTER_IGNORE
    hud.add_child(customize_part_picker)
    var shade := ColorRect.new()
    shade.name = "CustomizePartPickerShade"
    shade.color = Color(0.003, 0.010, 0.02, 0.87)
    shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
    shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    customize_part_picker.add_child(shade)
    customize_part_picker_window = Panel.new()
    customize_part_picker_window.name = "CustomizePartPickerWindow"
    customize_part_picker_window.mouse_filter = Control.MOUSE_FILTER_IGNORE
    customize_part_picker_window.add_theme_stylebox_override(
        "panel", LaboSkin.card_style("normal"))
    customize_part_picker.add_child(customize_part_picker_window)
    var header_plate := ColorRect.new()
    header_plate.name = "CustomizePartPickerHeaderPlate"
    header_plate.color = Color("#17313e")
    header_plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
    customize_part_picker_window.add_child(header_plate)
    var header_rule := ColorRect.new()
    header_rule.name = "CustomizePartPickerHeaderRule"
    header_rule.color = Color("#55798a")
    header_rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
    customize_part_picker_window.add_child(header_rule)
    customize_part_picker_title = Label.new()
    customize_part_picker_title.name = "CustomizePartPickerTitle"
    customize_part_picker_title.add_theme_font_override(
        "font", LaboSkin.tracked_display_font())
    customize_part_picker_title.add_theme_font_size_override("font_size", 23)
    customize_part_picker_title.add_theme_color_override(
        "font_color", Color("#d7e6ed"))
    customize_part_picker_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    customize_part_picker_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
    customize_part_picker_window.add_child(customize_part_picker_title)
    var close := Label.new()
    close.name = "CustomizePartPickerClose"
    close.text = "×"
    close.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    close.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    close.add_theme_font_override("font", LaboSkin.tracked_display_font())
    close.add_theme_font_size_override("font_size", 28)
    close.add_theme_color_override("font_color", Color("#ccdce5"))
    close.mouse_filter = Control.MOUSE_FILTER_IGNORE
    customize_part_picker_window.add_child(close)
    customize_part_picker_scroll = ScrollContainer.new()
    customize_part_picker_scroll.name = "CustomizePartPickerScroll"
    customize_part_picker_scroll.mouse_filter = Control.MOUSE_FILTER_IGNORE
    customize_part_picker_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
    customize_part_picker_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
    customize_part_picker_window.add_child(customize_part_picker_scroll)
    customize_part_grid = Control.new()
    customize_part_grid.name = "CustomizePartPickerGrid"
    customize_part_grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
    customize_part_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    customize_part_picker_scroll.add_child(customize_part_grid)
    customize_part_picker_scroll.get_v_scroll_bar().value_changed.connect(_sync_customization_picker_window)
    hud.resized.connect(_layout_customization_part_picker)

func _layout_customization_part_picker() -> void:
    if customize_part_picker == null:
        return
    var view: Vector2 = hud.size
    customize_part_picker_window.position = Vector2(view.x * 0.055,
        view.y * 0.218)
    customize_part_picker_window.size = Vector2(view.x * 0.890,
        view.y * 0.638)
    var window_width: float = customize_part_picker_window.size.x
    var window_height: float = customize_part_picker_window.size.y
    var plate: ColorRect = customize_part_picker_window.get_node(
        "CustomizePartPickerHeaderPlate") as ColorRect
    plate.position = Vector2(3.0, 3.0)
    plate.size = Vector2(window_width - 6.0, 54.0)
    var rule: ColorRect = customize_part_picker_window.get_node(
        "CustomizePartPickerHeaderRule") as ColorRect
    rule.position = Vector2(15.0, 57.0)
    rule.size = Vector2(window_width - 30.0, 2.0)
    customize_part_picker_title.position = Vector2(18.0, 7.0)
    customize_part_picker_title.size = Vector2(window_width - 94.0, 46.0)
    var close: Label = customize_part_picker_window.get_node(
        "CustomizePartPickerClose") as Label
    close.position = Vector2(window_width - 61.0, 7.0)
    close.size = Vector2(45.0, 46.0)
    customize_part_picker_scroll.position = Vector2(14.0, 70.0)
    customize_part_picker_scroll.size = Vector2(window_width - 28.0,
        maxf(100.0, window_height - 85.0))
    # Same three columns, 9px horizontal/10px vertical spacing, and
    # scrollbar allowance as the original GridContainer. Its entire scroll
    # extent is now a single Control, independent of allocated cards.
    _picker_card_width = maxf(1.0, (customize_part_picker_scroll.size.x - 32.0) / 3.0)
    var row_count: int = ceili(float(_picker_items.size()) / 3.0)
    var pitch: float = _picker_card_width + PICKER_CARD_EXTRA + 10.0
    customize_part_grid.custom_minimum_size = Vector2(
        _picker_card_width * 3.0 + 18.0, maxf(0.0, row_count * pitch - 10.0))
    _picker_first_index = -1
    _picker_end_index = -1
    _sync_customization_picker_window()

func _show_customization_part_picker(slot: String) -> void:
    if customize_part_picker == null:
        return
    if slot == "booster" and is_instance_valid(sera_display_rig) and not (
            sera_display_rig.call("get_equipment_two_handed_blocker", slot) as Dictionary).is_empty():
        return
    if slot in ["weapon_l", "weapon_r"] and is_instance_valid(sera_display_rig) and (
            sera_display_rig.call("get_equipment_selection", "arms") == HandRules.VESPA_ARMS):
        return
    # The rack remains accessible below PAINT. Its picker must own input
    # without the palette consuming taps through the foreground window.
    if is_instance_valid(equipment_paint_ui):
        equipment_paint_ui.hide()
    # Keep the inspected model and status in sync when the right-side button
    # opens selection; the name region itself never calls this function.
    _inspect_customization_part(slot)
    customize_part_picker_title.text = str(CUSTOMIZE_SLOT_LABELS.get(slot, slot)) + "   /   SELECT PART"
    _picker_items.clear()
    _picker_equipped_uid = SeraSave.get_equipped_prototype(slot)
    _picker_selected_model = str(sera_display_rig.call("get_equipment_selection", slot))
    _picker_selection_claimed = false
    # Rebinding a slot can reuse the same numerical index, so reset bindings
    # before replacing descriptors. Keep the actual card nodes and artwork pool.
    for entry in customize_part_picker_cells:
        entry["index"] = -1
        (entry["button"] as Button).hide()
    # Every installed mesh is selectable, plus each independently owned
    # crafted UID. Only owned copies carry their five randomized affixes.
    var hand_fit := {"arms": str(sera_display_rig.call("get_equipment_selection", "arms"))}
    if slot == "weapon_r" and not HandRules.left_hand_available(hand_fit):
        customize_part_picker_title.text += " / 片手武器のみ"
    for id in PrototypeCatalog.selectable_order(false):
        var spec: Dictionary = PrototypeCatalog.spec(str(id))
        if str(spec.get("slot", "")) != slot or PrototypeCatalog.FIELD_ISSUE.has(id):
            continue
        if not HandRules.can_equip(hand_fit, slot, str(spec.get("rig_set", "A"))):
            continue
        _append_customization_choice("model:" + str(id),
            PrototypeCatalog.equipment_lines(str(id)), str(id), "", str(spec.get("rig_set", "A")))
    for item in SeraSave.get_visible_owned_prototypes(slot):
        var uid: String = str(item.get("uid", ""))
        var blueprint: String = str(item.get("blueprint", ""))
        var item_spec: Dictionary = PrototypeCatalog.spec(blueprint)
        if item_spec.is_empty() or not HandRules.can_equip(
                hand_fit, slot, str(item_spec.get("rig_set", "A"))):
            continue
        var part_name: String = PrototypeCatalog.equipment_lines(blueprint)
        _append_customization_choice("crafted:" + uid, part_name,
            blueprint, uid, str(item_spec.get("rig_set", "A")))
    _layout_customization_part_picker()
    customize_part_picker_scroll.scroll_vertical = 0
    customize_part_picker.visible = true
    customize_part_picker.move_to_front()
    _sync_customization_picker_window()
    # ScrollContainer finalizes its range during layout. Re-sync after the
    # new extent is applied (the callback also handles clamped scrollbar values).
    _sync_customization_picker_window.call_deferred()

func _append_customization_choice(choice: String, name: String,
        blueprint: String, uid: String, model: String) -> void:
    var selected: bool = not _picker_selection_claimed and (
        (not uid.is_empty() and uid == _picker_equipped_uid) or (
        uid.is_empty() and _picker_equipped_uid.is_empty() and model == _picker_selected_model))
    if selected:
        _picker_selection_claimed = true
    _picker_items.append({"choice": choice, "name": name, "blueprint": blueprint,
        "uid": uid, "selected": selected})


# Pool only the rows intersecting the scroll viewport, plus one row of
# overscan on each end. A modulo slot keeps overlapping cards bound while
# the visible interval moves; no rebuild or texture load on pixel-only scroll.
func _sync_customization_picker_window(_scroll_value: float = 0.0) -> void:
    if not is_instance_valid(customize_part_picker) or not customize_part_picker.visible or _picker_card_width <= 0.0:
        return
    var pitch: float = _picker_card_width + PICKER_CARD_EXTRA + 10.0
    var scroll_y: float = float(customize_part_picker_scroll.scroll_vertical)
    var row_count: int = ceili(float(_picker_items.size()) / 3.0)
    var first_row: int = clampi(floori(scroll_y / pitch) - 1, 0, row_count)
    var last_row: int = clampi(ceili((scroll_y + customize_part_picker_scroll.size.y) / pitch) + 1, first_row, row_count)
    var first: int = mini(first_row * 3, _picker_items.size())
    var end: int = mini(last_row * 3, _picker_items.size())
    if first == _picker_first_index and end == _picker_end_index:
        return
    _picker_first_index = first
    _picker_end_index = end
    while customize_part_picker_cells.size() < end - first:
        customize_part_picker_cells.append(_create_customization_choice_card())
    var capacity: int = customize_part_picker_cells.size()
    for pool_index in range(capacity):
        var entry: Dictionary = customize_part_picker_cells[pool_index]
        var card: Button = entry["button"]
        var index: int = first + posmod(pool_index - first, capacity)
        if index >= end:
            card.hide()
            entry["index"] = -1
            continue
        if int(entry["index"]) != index:
            _bind_customization_choice_card(entry, _picker_items[index])
            entry["index"] = index
        card.position = Vector2(float(index % 3) * (_picker_card_width + 9.0),
            float(floori(float(index) / 3.0)) * pitch)
        card.size = Vector2(_picker_card_width, _picker_card_width + PICKER_CARD_EXTRA)
        var side: float = maxf(60.0, _picker_card_width - 20.0)
        var art: TextureRect = entry["art"]
        art.custom_minimum_size = Vector2(side, side)
        card.show()


func _create_customization_choice_card() -> Dictionary:
    var card := Button.new()
    card.name = "PartChoicePool_%d" % customize_part_picker_cells.size()
    card.text = ""
    card.focus_mode = Control.FOCUS_NONE
    card.mouse_filter = Control.MOUSE_FILTER_IGNORE
    card.clip_contents = true
    card.add_theme_stylebox_override(
        "normal", LaboSkin.card_style("normal"))
    card.add_theme_stylebox_override("hover", LaboSkin.card_style("hover"))
    card.add_theme_stylebox_override(
        "pressed", LaboSkin.card_style("selected"))
    customize_part_grid.add_child(card)
    var insets := MarginContainer.new()
    insets.name = "ChoiceInsets"
    insets.mouse_filter = Control.MOUSE_FILTER_IGNORE
    insets.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    for edge in ["left", "right", "top", "bottom"]:
        insets.add_theme_constant_override("margin_" + edge, 8)
    card.add_child(insets)
    var column := VBoxContainer.new()
    column.name = "ChoiceContents"
    column.mouse_filter = Control.MOUSE_FILTER_IGNORE
    column.add_theme_constant_override("separation", 3)
    insets.add_child(column)
    var image := TextureRect.new()
    image.name = "ChoiceThumbnail"
    image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
    image.mouse_filter = Control.MOUSE_FILTER_IGNORE
    image.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    column.add_child(image)
    var caption := Label.new()
    caption.name = "ChoiceName"
    caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    caption.clip_text = true
    caption.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
    caption.custom_minimum_size.y = 54.0
    caption.add_theme_font_override("font", LaboSkin.equipment_font())
    caption.add_theme_font_size_override("font_size", 17)
    caption.add_theme_color_override(
        "font_color", Color("#d1e0e7"))
    caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
    var name_row := HBoxContainer.new()
    name_row.alignment = BoxContainer.ALIGNMENT_CENTER
    name_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
    name_row.add_theme_constant_override("separation", 6)
    column.add_child(name_row)
    name_row.add_child(caption)
    var badge := _add_no_grip_badge(name_row)
    badge.custom_minimum_size = Vector2(28, 28)
    LaboSkin.attach_name_underline(caption)
    var ref := Label.new()
    ref.name = "ChoiceUID"
    ref.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    ref.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    ref.custom_minimum_size.y = 17.0
    ref.add_theme_font_override("font", LaboSkin.tracked_data_font())
    ref.add_theme_font_size_override("font_size", 12)
    ref.add_theme_color_override("font_color", Color("#a9c2cd"))
    ref.mouse_filter = Control.MOUSE_FILTER_IGNORE
    column.add_child(ref)
    # A thin active rail and LABO's selected chamfer indicate the installed
    # item; the original equipment PNG remains unmodified.
    var active_rail := ColorRect.new()
    active_rail.name = "ChoiceSelectedRail"
    active_rail.color = Color("#86d2dd")
    active_rail.mouse_filter = Control.MOUSE_FILTER_IGNORE
    active_rail.visible = false
    card.add_child(active_rail)
    active_rail.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
    active_rail.offset_left = 11.0
    active_rail.offset_right = -11.0
    active_rail.offset_top = -6.0
    active_rail.offset_bottom = -4.0
    card.hide()
    return {"button": card, "art": image, "caption": caption,
        "uid_label": ref, "rail": active_rail, "badge": badge, "index": -1}


func _bind_customization_choice_card(entry: Dictionary, item: Dictionary) -> void:
    var card: Button = entry["button"]
    var art: TextureRect = entry["art"]
    var caption: Label = entry["caption"]
    var ref: Label = entry["uid_label"]
    var rail: ColorRect = entry["rail"]
    var selected: bool = item["selected"]
    var blueprint: String = item["blueprint"]
    if str(entry.get("blueprint", "")) != blueprint:
        art.texture = IconAtlas.equipment_icon(blueprint)
        entry["blueprint"] = blueprint
    var badge: TextureRect = entry["badge"]
    if blueprint == "A07" and badge.texture == null:
        badge.texture = _load_no_grip_icon()
    badge.visible = blueprint == "A07" and badge.texture != null
    caption.text = str(item["name"])
    caption.size_flags_horizontal = Control.SIZE_SHRINK_CENTER if badge.visible else Control.SIZE_EXPAND_FILL
    caption.clip_text = not badge.visible
    caption.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING if badge.visible else TextServer.OVERRUN_TRIM_ELLIPSIS
    LaboSkin.refresh_name_underline(caption)
    var uid: String = item["uid"]
    ref.text = uid if not uid.is_empty() else " "
    card.add_theme_stylebox_override("normal", LaboSkin.card_style("selected" if selected else "normal"))
    caption.add_theme_color_override("font_color",
        Color("#e2edf1") if selected else Color("#d1e0e7"))
    rail.visible = selected
    entry["choice"] = item["choice"]

func _choose_customization_part(choice: String) -> void:
    if sera_display_rig == null:
        return
    var slot: String = customize_part_preview_slot
    if not (sera_display_rig.call(
            "get_equipment_two_handed_blocker", slot) as Dictionary).is_empty():
        return
    var previous_set: String = str(sera_display_rig.call(
        "get_equipment_selection", slot))
    var selected_id: String = choice.trim_prefix("model:")
    var uid: String = ""
    if choice.begins_with("crafted:"):
        uid = choice.trim_prefix("crafted:")
        selected_id = uid.get_slice("-", 0)
    var spec: Dictionary = PrototypeCatalog.spec(selected_id)
    if str(spec.get("slot", "")) != slot:
        return
    var model: String = str(spec.get("rig_set", "A"))
    # Restore hand-local coordinates before the attachment fitter runs.
    _weapon_rack.release()
    if not bool(sera_display_rig.call("set_equipment_selection", slot, model)):
        _refresh_customization_exhibit()
        customize_part_picker_title.text = "ERROR / " + slot + "/" + model + " / " + str(sera_display_rig.get_meta("equipment_init_stage", "before equipment"))
        push_warning("NEXUS unavailable equipment: " + slot + "/" + model)
        return
    var saved: bool = false
    if not uid.is_empty():
        saved = bool(SeraSave.equip_prototype(slot, uid))
    else:
        var current_uid: String = SeraSave.get_equipped_prototype(slot)
        saved = current_uid.is_empty() or bool(
            SeraSave.clear_equipped_prototype(slot))
    if not saved:
        sera_display_rig.call("set_equipment_selection", slot, previous_set)
        _refresh_customization_exhibit()
        return
    _close_customization_part_picker()
    _refresh_equipment_controls()
    # That refresh already updates the selected part preview and its stats.
    _sync_customization_part_glow()
    _refresh_customization_exhibit()
    # The normal focused menu has no selection polygons. On return the rig
    # is visible in its actual stand pose and its exact silhouette is rebuilt.
    if CUSTOMIZE_SPECIAL_PRESENTATION_ENABLED:
        _capture_sera_silhouette(sera_display_rig)
    _update_projected_silhouettes()
    outline.queue_redraw()

func _tap_customization_part_picker(point: Vector2) -> void:
    if customize_part_picker == null or not customize_part_picker.visible:
        return
    var window_rect := Rect2(customize_part_picker_window.position,
        customize_part_picker_window.size)
    if not window_rect.has_point(point):
        _close_customization_part_picker()
        return
    # Only the independent close glyph dismisses from inside the header.
    # The rest of the header is inert; outside-tap and Android Back remain.
    var close_rect := Rect2(customize_part_picker_window.position + Vector2(
        customize_part_picker_window.size.x - 67.0, 0.0), Vector2(67.0, 62.0))
    if close_rect.has_point(point):
        _close_customization_part_picker()
        return
    var clipping: Rect2 = customize_part_picker_scroll.get_global_rect()
    if not clipping.has_point(point):
        return
    _sync_customization_picker_window()
    for entry in customize_part_picker_cells:
        var card: Button = entry["button"]
        if card.visible and int(entry["index"]) >= 0 and card.get_global_rect().has_point(point):
            _choose_customization_part(str(entry["choice"]))
            return

func _close_customization_part_picker() -> void:
    if customize_part_picker != null:
        customize_part_picker.visible = false
    # Retain only the bounded pool, not the full owned-item snapshot.
    _picker_items.clear()
    _picker_first_index = -1
    _picker_end_index = -1
    for entry in customize_part_picker_cells:
        entry["index"] = -1
        (entry["button"] as Button).hide()
    customize_picker_touch_id = -1
    customize_picker_mouse = false


func _create_single_part_preview() -> void:
    customize_single_part_preview = PartViewer.new()
    # Preview-only A/B prototype. Do NOT activate in 3D full-body SERA,
    # LABO, STORAGE, training mode, or Bittaran.
    customize_single_part_preview.enable_nexus_iris_id_contour = true
    customize_single_part_preview.name = "CustomizeSinglePartPreview"
    customize_single_part_preview.visible = false
    focus_panel.add_child(customize_single_part_preview)
    customize_single_part_preview.connect("preview_fullscreen_requested",
        _set_single_part_preview_fullscreen)
    customize_part_preview_fullscreen_layer = Panel.new()
    customize_part_preview_fullscreen_layer.name = "IrisPreviewFullscreenLayer"
    customize_part_preview_fullscreen_layer.set_anchors_and_offsets_preset(
        Control.PRESET_FULL_RECT)
    customize_part_preview_fullscreen_layer.mouse_filter = Control.MOUSE_FILTER_STOP
    customize_part_preview_fullscreen_layer.z_index = 90
    var fullscreen_style := StyleBoxFlat.new()
    fullscreen_style.bg_color = NEXUS_PREVIEW_BACKDROP_COLOR
    customize_part_preview_fullscreen_layer.add_theme_stylebox_override(
        "panel", fullscreen_style)
    customize_part_preview_fullscreen_layer.visible = false
    hud.add_child(customize_part_preview_fullscreen_layer)
    customize_part_preview_frame = PreviewRim.new()
    customize_part_preview_frame.name = "CustomizePartPreviewTechFrame"
    customize_part_preview_frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    customize_part_preview_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
    customize_part_preview_frame.visible = false
    focus_panel.add_child(customize_part_preview_frame)
    customize_body_rotate_cue = RotateMark.new()
    customize_body_rotate_cue.name = "CustomizeBodyRotateCue"
    customize_body_rotate_cue.size = Vector2(28, 28)
    customize_body_rotate_cue.visible = false
    hud.add_child(customize_body_rotate_cue)


func _set_single_part_preview_fullscreen(enabled: bool) -> void:
    if customize_single_part_preview == null or (
            customize_part_preview_fullscreen_layer == null):
        return
    if enabled and (focused_target != "CUSTOMIZE" or
            not customize_single_part_preview.visible):
        return
    if enabled == customize_part_preview_fullscreen_active:
        return
    customize_part_preview_fullscreen_active = enabled
    customize_part_touch_id = -1
    customize_part_mouse_drag = false
    if enabled:
        customize_part_preview_fullscreen_layer.visible = true
        customize_single_part_preview.reparent(
            customize_part_preview_fullscreen_layer, false)
        customize_single_part_preview.set_anchors_and_offsets_preset(
            Control.PRESET_FULL_RECT)
        customize_single_part_preview.position = Vector2.ZERO
        customize_single_part_preview.size = customize_part_preview_fullscreen_layer.size
    else:
        customize_single_part_preview.reparent(focus_panel, false)
        customize_single_part_preview.set_anchors_and_offsets_preset(
            Control.PRESET_TOP_LEFT)
        customize_part_preview_fullscreen_layer.visible = false
    customize_single_part_preview.call("set_fullscreen_state", enabled)
    _layout_single_part_preview()


func _route_fullscreen_preview_input(event: InputEvent) -> bool:
    if not customize_part_preview_fullscreen_active:
        return false
    if event.is_action_pressed("ui_cancel") or (
            event is InputEventKey and event.pressed and not event.echo and
            event.keycode in [KEY_BACK, KEY_ESCAPE]):
        if bool(customize_single_part_preview.call("dismiss_iris_material_keyboard")):
            return true
        _set_single_part_preview_fullscreen(false)
        return true
    var part_rect: Rect2 = customize_single_part_preview.get_global_rect()
    if event is InputEventScreenTouch:
        if event.pressed and part_rect.has_point(event.position):
            customize_part_touch_id = event.index
            customize_single_part_preview.feed_touch(event.index, true,
                event.position - part_rect.position)
        elif not event.pressed and event.index == customize_part_touch_id:
            customize_single_part_preview.feed_touch(event.index, false,
                event.position - part_rect.position)
            customize_part_touch_id = -1
        return true
    if event is InputEventScreenDrag:
        if event.index == customize_part_touch_id:
            customize_single_part_preview.feed_drag(event.index,
                event.position - part_rect.position)
        return true
    if event is InputEventMouseButton:
        if event.button_index == MOUSE_BUTTON_LEFT:
            if event.pressed and part_rect.has_point(event.position):
                customize_part_mouse_drag = true
                customize_single_part_preview.feed_touch(-10, true,
                    event.position - part_rect.position)
            elif not event.pressed and customize_part_mouse_drag:
                customize_single_part_preview.feed_touch(-10, false,
                    event.position - part_rect.position)
                customize_part_mouse_drag = false
        return true
    if event is InputEventMouseMotion:
        if customize_part_mouse_drag:
            customize_single_part_preview.feed_drag(-10,
                event.position - part_rect.position)
        return true
    return false


func _layout_single_part_preview() -> void:
    if customize_single_part_preview == null:
        return
    var view: Vector2 = hud.size
    # In normal mode the focus panel itself is a centered square, so the
    # part SubViewport and its technical rim keep the same aspect ratio.
    # Fullscreen reparenting still uses the entire display.
    if customize_part_preview_fullscreen_active:
        customize_single_part_preview.position = Vector2.ZERO
        customize_single_part_preview.size = customize_part_preview_fullscreen_layer.size
        customize_body_rotate_cue.visible = false
        customize_part_preview_frame.visible = false
        return
    customize_single_part_preview.position = Vector2.ZERO
    customize_single_part_preview.size = focus_panel.size
    var area: Rect2 = _customize_model_area(view)
    customize_body_rotate_cue.position = area.position + Vector2(8, 8)
    customize_body_rotate_cue.visible = (CUSTOMIZE_SPECIAL_PRESENTATION_ENABLED
        and focused_target == "CUSTOMIZE" and customize_display_mode == 0)
    customize_part_preview_frame.visible = (focused_target == "CUSTOMIZE" and
        customize_display_mode == 1)


func _refresh_single_part_preview(slot: String) -> void:
    if customize_single_part_preview == null or focused_target != "CUSTOMIZE" or (
            customize_display_mode != 1):
        return
    var blueprint: String = _equipped_part_blueprint(slot)
    if not blueprint.is_empty():
        customize_part_preview_slot = slot
        customize_single_part_preview.show_part(blueprint)
        customize_single_part_preview.visible = true


func _create_customization_part_stats() -> void:
    # Independent three-column, no-scroll PART STATUS; reuse 28 fixed cells.
    customize_part_stats_panel = Panel.new()
    customize_part_stats_panel.name = "CustomizePartStatsPanel"
    customize_part_stats_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
    customize_part_stats_panel.add_theme_stylebox_override(
        "panel", StatUI.status_window_style())
    customize_part_accents = StatUI.attach_status_marks(customize_part_stats_panel)
    customize_part_stats_panel.visible = false
    hud.add_child(customize_part_stats_panel)
    var header := Panel.new()
    header.name = "CustomizePartStatsHeader"
    header.mouse_filter = Control.MOUSE_FILTER_IGNORE
    header.add_theme_stylebox_override("panel", _menu_header_style())
    customize_part_stats_panel.add_child(header)
    customize_part_stats_header = Label.new()
    customize_part_stats_header.name = "CustomizePartStatsHeading"
    customize_part_stats_header.text = ""
    customize_part_stats_header.mouse_filter = Control.MOUSE_FILTER_IGNORE
    customize_part_stats_header.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    customize_part_stats_header.add_theme_font_override(
        "font", LaboSkin.tracked_display_font())
    customize_part_stats_header.add_theme_font_size_override("font_size", 19)
    customize_part_stats_header.add_theme_color_override(
        "font_color", Color("#d7e6ed"))
    header.add_child(customize_part_stats_header)
    header.visible = false
    for col in range(2):
        customize_part_column_rules.append(StatUI.new_column_rule(
            customize_part_stats_panel, "CustomizePartColumnDivider_%d" % col))
    customize_part_stats_name = Label.new()
    customize_part_stats_name.name = "CustomizePartStatsName"
    customize_part_stats_name.mouse_filter = Control.MOUSE_FILTER_IGNORE
    customize_part_stats_name.clip_text = true
    customize_part_stats_name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
    customize_part_stats_name.add_theme_font_override(
        "font", LaboSkin.equipment_font())
    customize_part_stats_name.add_theme_font_size_override("font_size", 19)
    customize_part_stats_name.add_theme_color_override(
        "font_color", Color("#d7e6ed"))
    customize_part_stats_name.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    customize_part_stats_panel.add_child(customize_part_stats_name)
    LaboSkin.attach_name_underline(customize_part_stats_name)
    customize_part_stats_scroll = ScrollContainer.new()
    customize_part_stats_scroll.name = "CustomizePartStatsScroll"
    customize_part_stats_scroll.mouse_filter = Control.MOUSE_FILTER_PASS
    customize_part_stats_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
    customize_part_stats_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
    customize_part_stats_panel.add_child(customize_part_stats_scroll)
    customize_part_stats_list = GridContainer.new()
    customize_part_stats_list.columns = 3
    customize_part_stats_list.name = "CustomizePartStatsRows"
    customize_part_stats_list.mouse_filter = Control.MOUSE_FILTER_IGNORE
    customize_part_stats_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    customize_part_stats_list.add_theme_constant_override("h_separation", 11)
    customize_part_stats_list.add_theme_constant_override("v_separation", 1)
    customize_part_stats_scroll.add_child(customize_part_stats_list)
    for i in range(28):
        var row := Panel.new()
        row.name = "SinglePartStat_" + str(i)
        row.mouse_filter = Control.MOUSE_FILTER_IGNORE
        row.custom_minimum_size = Vector2(100, 44)
        StatUI.clear_cell_background(row)
        row.visible = false
        customize_part_stats_list.add_child(row)
        var label := Label.new()
        label.name = "PartStatName"
        label.mouse_filter = Control.MOUSE_FILTER_IGNORE
        label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
        label.clip_text = true
        label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
        label.add_theme_font_override("font", LaboSkin.stats_font())
        label.add_theme_font_size_override("font_size", 19)
        label.add_theme_color_override("font_color", Color("#a9c2cd"))
        row.add_child(label)
        var value := Label.new()
        value.name = "PartStatValue"
        value.mouse_filter = Control.MOUSE_FILTER_IGNORE
        value.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
        value.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
        value.clip_text = true
        value.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
        value.add_theme_font_override("font", LaboSkin.stats_font())
        value.add_theme_font_size_override("font_size", 24)
        value.add_theme_color_override("font_color", Color("#e4edf1"))
        StatUI.style_stat_labels(label, value, 19, 24)
        row.add_child(value)
        customize_part_stat_cells.append({
            "panel": row, "name": label, "value": value
        })


func _customize_part_stats_rect(view: Vector2) -> Rect2:
    # Identical footprint to TOTAL STATUS: the switch changes content,
    # not the layout or the positions of the equipment controls.
    return Rect2(Vector2(view.x * 0.035, view.y * 0.088),
        Vector2(view.x * 0.930, minf(view.y * 0.175, 290.0)))


func _layout_customization_part_stats() -> void:
    if customize_part_stats_panel == null:
        return
    customize_part_stats_panel.visible = focused_target == "CUSTOMIZE" and customize_display_mode == 1
    var area: Rect2 = _customize_part_stats_rect(hud.size)
    customize_part_stats_panel.position = area.position
    customize_part_stats_panel.size = area.size
    StatUI.layout_status_marks(customize_part_accents, area.size)
    var bar: Panel = customize_part_stats_panel.get_node(
        "CustomizePartStatsHeader") as Panel
    bar.position = Vector2.ZERO
    bar.size = Vector2.ZERO
    bar.visible = false
    customize_part_stats_header.position = Vector2.ZERO
    customize_part_stats_header.size = Vector2.ZERO
    customize_part_stats_name.position = Vector2(14, 7)
    customize_part_stats_name.size = Vector2(area.size.x - 28, 56)
    LaboSkin.refresh_name_underline(customize_part_stats_name)
    customize_part_stats_scroll.position = Vector2(11, 68)
    customize_part_stats_scroll.size = Vector2(
        maxf(40.0, area.size.x - 22.0), maxf(40.0, area.size.y - 74.0))
    StatUI.layout_column_rules(customize_part_column_rules,
        Rect2(Vector2(11, 68), customize_part_stats_scroll.size), 3)
    var row_width: float = floorf(
        (customize_part_stats_scroll.size.x - 22.0) / 3.0)
    for entry in customize_part_stat_cells:
        var row: Panel = entry["panel"]
        row.custom_minimum_size = Vector2(row_width, 44)
        var label: Label = entry["name"]
        var value: Label = entry["value"]
        StatUI.layout_metric_pair(label, value, row_width, 44.0, 19, 24, 16, 20)


func _refresh_customization_part_stats(slot: String) -> void:
    if customize_part_stats_panel == null or focused_target != "CUSTOMIZE":
        return
    var blueprint: String = _equipped_part_blueprint(slot)
    var reserved_booster := slot == "booster" and is_instance_valid(sera_display_rig) and not (
        sera_display_rig.call("get_equipment_two_handed_blocker", slot) as Dictionary).is_empty()
    customize_part_stats_name.text = ("ブースター\n接続不可" if reserved_booster else (
        PrototypeCatalog.equipment_lines(blueprint) if not blueprint.is_empty() else _default_part_name(slot, "A")))
    LaboSkin.refresh_name_underline(customize_part_stats_name)
    var rows: Array[Dictionary] = []
    if not blueprint.is_empty():
        var profile_lines: PackedStringArray = LaboStats.complete_profile_text(
            blueprint).split("\n")
        for i in range(1, profile_lines.size()):
            var line: String = str(profile_lines[i])
            var pivot: int = line.find("  ")
            if pivot <= 0:
                continue
            rows.append({
                "label": line.substr(0, pivot),
                "value": line.substr(pivot + 2)
            })
        var uid: String = SeraSave.get_equipped_prototype(slot)
        if not uid.is_empty():
            # Individually crafted affixes belong only to their UID, not to
            # other items sharing a model; display is not combat integration.
            for item in SeraSave.get_visible_owned_prototypes(slot):
                if str(item.get("uid", "")) != uid:
                    continue
                for effect in CraftAffixes.sanitize(item.get("affixes", [])):
                    var effect_id: String = str(effect.get("id", ""))
                    rows.append({
                        "label": "特性 " + str(CraftAffixes.EFFECT_NAMES.get(
                            effect_id, effect_id)),
                        "value": "+%d%%" % int(effect.get("value", 0))
                    })
                break
    for i in range(customize_part_stat_cells.size()):
        var cell: Dictionary = customize_part_stat_cells[i]
        var show: bool = i < rows.size()
        (cell["panel"] as Panel).visible = show
        if show:
            (cell["name"] as Label).text = str(rows[i]["label"])
            (cell["value"] as Label).text = str(rows[i]["value"])
            var row: Panel = cell["panel"] as Panel
            StatUI.layout_metric_pair(
                cell["name"] as Label, cell["value"] as Label,
                row.custom_minimum_size.x, 44.0, 19, 24, 16, 20)
    # Reflow only the two linked lower windows, after the real number of
    # equipped-part stats/UID affixes is known. No font-size change.
    if hud != null:
        _layout_hud()


func _equipped_part_blueprint(slot: String) -> String:
    if slot == "booster" and is_instance_valid(sera_display_rig) and not (
            sera_display_rig.call("get_equipment_two_handed_blocker", slot) as Dictionary).is_empty():
        return ""
    var uid: String = SeraSave.get_equipped_prototype(slot)
    if not uid.is_empty():
        return uid.get_slice("-", 0)
    var model: String = PrototypeCatalog.default_rig_set(slot)
    if sera_display_rig != null:
        model = str(sera_display_rig.call("get_equipment_selection", slot))
    for candidate in PrototypeCatalog.selectable_order(false):
        var spec: Dictionary = PrototypeCatalog.spec(str(candidate))
        if str(spec.get("slot", "")) == slot and (
                str(spec.get("rig_set", "")) == model):
            return str(candidate)
    return ""


func _clear_customization_part_glow() -> void:
    for part in customize_highlighted_meshes:
        if is_instance_valid(part) and (
                part.material_overlay == customize_selection_material):
            part.material_overlay = null
    customize_highlighted_meshes.clear()


func _sync_customization_part_glow() -> void:
    _clear_customization_part_glow()
    customize_selection_blink_elapsed = 0.0
    customize_selection_blink_on = true
    if (CUSTOMIZE_SPECIAL_PRESENTATION_ENABLED and not customize_preview_active
            ) or focused_target != "CUSTOMIZE" or (
            customize_display_mode != 0) or (
            sera_display_rig == null or not bool(sera_display_rig.get("equipment_display_ready"))):
        return
    if customize_selection_material == null:
        var material := StandardMaterial3D.new()
        # NEXUS-only translucent emission: the authored base texture remains
        # opaque; no see-through equipment, additional meshes or glow viewport.
        material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
        material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
        material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
        material.cull_mode = BaseMaterial3D.CULL_DISABLED
        material.no_depth_test = false
        material.albedo_color = Color(0.18, 0.56, 0.69, 0.24)
        material.emission_enabled = true
        material.emission = Color("#89d9f5")
        material.emission_energy_multiplier = 0.82
        material.render_priority = RENDER_ORDER.DEPTH_TESTED_EMISSIVE
        customize_selection_material = material
    for raw_part in sera_display_rig.call(
            "get_equipment_visible_meshes", customize_part_preview_slot):
        var part: MeshInstance3D = raw_part as MeshInstance3D
        if part == null or not part.visible or part.material_overlay != null:
            continue
        part.material_overlay = customize_selection_material
        customize_highlighted_meshes.append(part)


func _update_customization_part_blink(delta: float) -> void:
    if focused_target != "CUSTOMIZE" or in_transition or (
            customize_display_mode != 0) or (
            (CUSTOMIZE_SPECIAL_PRESENTATION_ENABLED and not customize_preview_active)
            or customize_highlighted_meshes.is_empty()):
        return
    customize_selection_blink_elapsed = fposmod(
        customize_selection_blink_elapsed + maxf(delta, 0.0),
        CUSTOMIZE_SELECTION_BLINK_PERIOD_SECONDS)
    var next_on: bool = (customize_selection_blink_elapsed <
        CUSTOMIZE_SELECTION_BLINK_PERIOD_SECONDS * CUSTOMIZE_SELECTION_BLINK_ON_RATIO)
    if next_on == customize_selection_blink_on:
        return
    customize_selection_blink_on = next_on
    # Hard ON/OFF: existing 3D material overlay only; untouched authored base.
    for part in customize_highlighted_meshes:
        if not is_instance_valid(part):
            continue
        if next_on and part.visible and part.material_overlay == null:
            part.material_overlay = customize_selection_material
        elif not next_on and part.material_overlay == customize_selection_material:
            part.material_overlay = null


func _inspect_customization_part(slot: String) -> void:
    if focused_target != "CUSTOMIZE":
        return
    customize_part_preview_slot = slot
    _refresh_single_part_preview(slot)
    _refresh_customization_part_stats(slot)
    _sync_customization_part_glow()
    _sync_customization_row_selection()


func _load_system_lock_preference() -> void:
    var settings := ConfigFile.new()
    if settings.load(CONTROL_SETTINGS_FILE) == OK:
        system_auto_lock_enabled = bool(settings.get_value(
            "controls", "auto_lock_enabled", true))
        system_left_handed = bool(settings.get_value(
            "controls", "left_handed", false))


func _set_system_auto_lock(enabled: bool) -> void:
    var settings := ConfigFile.new()
    settings.load(CONTROL_SETTINGS_FILE)
    settings.set_value("controls", "auto_lock_enabled", enabled)
    var result: Error = settings.save(CONTROL_SETTINGS_FILE)
    if result != OK:
        push_warning("Unable to save lock mode preference: %d" % result)
        return
    system_auto_lock_enabled = enabled


func _set_system_handedness(left: bool) -> void:
    var settings := ConfigFile.new()
    settings.load(CONTROL_SETTINGS_FILE)
    settings.set_value("controls", "left_handed", left)
    var result: Error = settings.save(CONTROL_SETTINGS_FILE)
    if result != OK:
        push_warning("Unable to save handedness preference: %d" % result)
        return
    system_left_handed = left
    if sera_display_rig != null:
        sera_display_rig.call("set_run_left_handed", left)


func _create_system_controls() -> void:
    system_selected_slot = SeraSave.active_slot if SeraSave.active_slot > 0 else 1
    for index in range(SeraSave.SLOT_COUNT):
        var row := Panel.new()
        row.name = "ArchiveSlot%02d" % (index + 1)
        row.mouse_filter = Control.MOUSE_FILTER_IGNORE
        row.visible = false
        focus_panel.add_child(row)
        var title_label := Label.new()
        title_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
        title_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
        title_label.add_theme_font_size_override("font_size", 15)
        title_label.add_theme_color_override("font_color", Color("#dcf4ff"))
        row.add_child(title_label)
        system_slot_rows.append({"panel": row, "label": title_label})
    for action in SYSTEM_ACTIONS:
        var button := Panel.new()
        button.name = "Archive" + action
        button.mouse_filter = Control.MOUSE_FILTER_IGNORE
        button.add_theme_stylebox_override("panel", _menu_style())
        button.visible = false
        focus_panel.add_child(button)
        var action_text := Label.new()
        action_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
        action_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
        action_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
        action_text.add_theme_font_size_override("font_size", 16)
        action_text.add_theme_color_override("font_color", Color("#c8f1ff"))
        button.add_child(action_text)
        system_action_rows.append({"panel": button, "label": action_text, "action": action})
    system_lock_mode_row = Panel.new()
    system_lock_mode_row.name = "SystemLockMode"
    system_lock_mode_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
    system_lock_mode_row.add_theme_stylebox_override("panel", LaboSkin.card_style("normal"))
    system_lock_mode_row.visible = false
    focus_panel.add_child(system_lock_mode_row)
    system_lock_mode_label = Label.new()
    system_lock_mode_label.name = "SystemLockModeValue"
    system_lock_mode_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
    system_lock_mode_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    system_lock_mode_label.add_theme_font_size_override("font_size", 16)
    system_lock_mode_label.add_theme_color_override("font_color", Color("#ccf3ff"))
    system_lock_mode_row.add_child(system_lock_mode_label)
    system_handedness_row = Panel.new()
    system_handedness_row.name = "SystemHandedness"
    system_handedness_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
    system_handedness_row.add_theme_stylebox_override("panel", LaboSkin.card_style("normal"))
    system_handedness_row.visible = false
    focus_panel.add_child(system_handedness_row)
    system_handedness_label = Label.new()
    system_handedness_label.name = "SystemHandednessValue"
    system_handedness_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
    system_handedness_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    system_handedness_label.add_theme_font_size_override("font_size", 16)
    system_handedness_label.add_theme_color_override("font_color", Color("#ccf3ff"))
    system_handedness_row.add_child(system_handedness_label)
    _load_system_lock_preference()
    system_status = Label.new()
    system_status.name = "ArchiveStatus"
    system_status.mouse_filter = Control.MOUSE_FILTER_IGNORE
    system_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    system_status.vertical_alignment = VERTICAL_ALIGNMENT_TOP
    system_status.add_theme_font_size_override("font_size", 14)
    system_status.add_theme_color_override("font_color", Color("#a5e4ff"))
    system_status.visible = false
    focus_panel.add_child(system_status)
    _create_fps_option_controls()
    _refresh_system_controls()

func _create_fps_option_controls() -> void:
    # A separate SYSTEM subpage avoids shrinking SAVE/LOAD and touch targets.
    system_fps_button = Panel.new()
    system_fps_button.name = "SystemFPSSettings"
    system_fps_button.mouse_filter = Control.MOUSE_FILTER_IGNORE
    system_fps_button.add_theme_stylebox_override(
        "panel", LaboSkin.card_style("normal"))
    system_fps_button.visible = false
    focus_panel.add_child(system_fps_button)
    system_fps_button_label = Label.new()
    system_fps_button_label.name = "SystemFPSSettingsLabel"
    system_fps_button_label.text = "GRAPHICS SETTINGS   >"
    system_fps_button_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
    system_fps_button_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    system_fps_button.add_child(system_fps_button_label)

    for title in ["画質・表示", "FPS", "軽量化"]:
        var tab := Panel.new()
        tab.name = "GraphicsTab%d" % system_graphics_tabs.size()
        tab.mouse_filter = Control.MOUSE_FILTER_IGNORE
        tab.visible = false
        focus_panel.add_child(tab)
        var caption := Label.new()
        caption.text = title
        caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
        caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
        caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
        tab.add_child(caption)
        system_graphics_tabs.append({"panel": tab, "label": caption})

    for spec in [
        {"scope": "cel_strength", "title": "セルシェーダー強度", "group": 0},
        {"scope": "display", "title": "画面表示", "group": 0},
        {"scope": "base_outline", "title": "拠点の枠線", "group": 0},
        {"scope": "character_outline", "title": "全身キャラ枠線", "group": 0},
        {"scope": "part_outline", "title": "単体パーツ枠線", "group": 0},
        {"scope": "motion_blur", "title": "モーションブラー", "group": 0},
        {"scope": "base_nexus", "title": "BASE", "group": 1},
        {"scope": "nexus", "title": "NEXUS", "group": 1},
        {"scope": "grid", "title": "GRID 操作", "group": 1},
        {"scope": "combat", "title": "戦闘中", "group": 1},
        {"scope": "resolution_percent", "title": "3D描画解像度", "group": 2},
        {"scope": "adaptive_3d_resolution", "title": "動的3D解像度", "group": 2},
        {"scope": "freeze_base_background", "title": "BASE背景静止", "group": 2},
        {"scope": "compact_ui_atlas", "title": "装備アイコン統合", "group": 2},
    ]:
        var panel := Panel.new()
        panel.name = "FPSRow_" + str(spec["scope"])
        panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
        panel.add_theme_stylebox_override(
            "panel", LaboSkin.card_style("normal"))
        panel.visible = false
        focus_panel.add_child(panel)
        var label := Label.new()
        label.name = "FPSValue_" + str(spec["scope"])
        label.mouse_filter = Control.MOUSE_FILTER_IGNORE
        label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
        label.add_theme_font_size_override("font_size", 14)
        panel.add_child(label)
        var value := Label.new()
        value.name = "FPSSelected_" + str(spec["scope"])
        value.mouse_filter = Control.MOUSE_FILTER_IGNORE
        value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
        value.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
        value.add_theme_font_size_override("font_size", 14)
        panel.add_child(value)
        system_fps_rows.append({
            "scope": str(spec["scope"]),
            "title": str(spec["title"]), "group": int(spec["group"]),
            "panel": panel, "label": label, "value": value,
        })
        var scope := str(spec["scope"])
        if scope == "cel_strength":
            _create_graphics_percentage_buttons(panel, "CelStrength",
                GraphicsSettings.CEL_STRENGTH_LEVELS, system_cel_buttons)
        elif scope == "resolution_percent":
            _create_graphics_percentage_buttons(panel, "Resolution",
                GraphicsSettings.RESOLUTION_LEVELS, system_resolution_buttons)
    system_fps_back_button = Panel.new()
    system_fps_back_button.name = "FPSOptionsBack"
    system_fps_back_button.mouse_filter = Control.MOUSE_FILTER_IGNORE
    system_fps_back_button.add_theme_stylebox_override(
        "panel", LaboSkin.card_style("normal"))
    system_fps_back_button.visible = false
    focus_panel.add_child(system_fps_back_button)
    system_fps_back_label = Label.new()
    system_fps_back_label.name = "FPSOptionsBackLabel"
    system_fps_back_label.text = "‹  BACK TO SYSTEM"
    system_fps_back_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
    system_fps_back_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    system_fps_back_button.add_child(system_fps_back_label)
    system_fps_note = Label.new()
    system_fps_note.name = "FPSOptionsNotice"
    system_fps_note.mouse_filter = Control.MOUSE_FILTER_IGNORE
    system_fps_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    system_fps_note.add_theme_color_override(
        "font_color", Color("#a5e4ff"))
    system_fps_note.visible = false
    focus_panel.add_child(system_fps_note)
    _refresh_fps_option_controls()


func _create_graphics_percentage_buttons(panel: Panel, name_prefix: String,
        levels: Array[int], buttons: Array[Dictionary]) -> void:
    for percent in levels:
        var segment := Panel.new()
        segment.name = "%s%d" % [name_prefix, percent]
        segment.mouse_filter = Control.MOUSE_FILTER_IGNORE
        panel.add_child(segment)
        var caption := Label.new()
        caption.text = "MAX" if name_prefix == "Resolution" and percent == 100 else "%d%%" % percent
        caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
        caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
        caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
        segment.add_child(caption)
        buttons.append({"panel": segment, "label": caption, "percent": percent})


func _layout_fps_option_controls() -> void:
    if system_fps_button == null or not system_fps_options_open:
        return
    var margin: float = 16.0
    var width: float = focus_panel.size.x - margin * 2.0
    var top: float = focus_header.size.y + 12.0
    var gap: float = 8.0
    var tab_height: float = clampf(focus_panel.size.y * 0.075, 44.0, 68.0)
    var tab_width: float = (width - gap * 2.0) / 3.0
    for i in range(system_graphics_tabs.size()):
        var tab: Panel = system_graphics_tabs[i]["panel"]
        tab.position = Vector2(margin + i * (tab_width + gap), top)
        tab.size = Vector2(tab_width, tab_height)
        (system_graphics_tabs[i]["label"] as Label).size = tab.size
    top += tab_height + 14.0
    var back_height: float = clampf(focus_panel.size.y * 0.09, 48.0, 80.0)
    var footer_top: float = focus_panel.size.y - margin - back_height
    var note_height: float = clampf(focus_panel.size.y * 0.06, 42.0, 58.0)
    var available: float = maxf(1.0, footer_top - note_height - 12.0 - top)
    # Reserve space for six rows including the two-line direct selector.
    # Keep row height stable while switching tabs.
    var row_height: float = clampf((available - gap * 5.0) / 6.65, 30.0, 96.0)
    var cursor: float = top
    for entry in system_fps_rows:
        if int(entry["group"]) != system_graphics_tab:
            continue
        var row: Panel = entry["panel"]
        var label: Label = entry["label"]
        var value: Label = entry["value"]
        var scope := str(entry["scope"])
        var buttons: Array[Dictionary] = []
        if scope == "cel_strength":
            buttons = system_cel_buttons
        elif scope == "resolution_percent":
            buttons = system_resolution_buttons
        var has_choices := not buttons.is_empty()
        var height: float = row_height * (1.65 if has_choices else 1.0)
        row.position = Vector2(margin, cursor)
        row.size = Vector2(width, height)
        var title_height: float = row_height * 0.65 if has_choices else height
        label.position = Vector2(16.0, 0.0)
        label.size = Vector2(width * 0.67 - 16.0, title_height)
        value.position = Vector2(width * 0.67, 0.0)
        value.size = Vector2(width * 0.33 - 16.0, title_height)
        if has_choices:
            var segment_gap: float = 6.0
            var segment_width: float = (width - 24.0 - segment_gap * (buttons.size() - 1)) / buttons.size()
            for i in range(buttons.size()):
                var segment: Panel = buttons[i]["panel"]
                segment.position = Vector2(12.0 + i * (segment_width + segment_gap), title_height)
                segment.size = Vector2(segment_width, height - title_height - 6.0)
                (buttons[i]["label"] as Label).size = segment.size
        cursor += height + gap
    system_fps_note.position = Vector2(margin, footer_top - note_height - 8.0)
    system_fps_note.size = Vector2(width, note_height)
    system_fps_back_button.position = Vector2(margin, footer_top)
    system_fps_back_button.size = Vector2(width, back_height)
    system_fps_back_label.position = Vector2(16.0, 0.0)
    system_fps_back_label.size = system_fps_back_button.size - Vector2(32.0, 0.0)


func _refresh_fps_option_controls() -> void:
    var cel_percent: int = GraphicsSettings.get_cel_strength()
    var resolution_percent: int = GraphicsSettings.get_resolution_percent()
    for i in range(system_graphics_tabs.size()):
        var tab: Panel = system_graphics_tabs[i]["panel"]
        tab.add_theme_stylebox_override("panel", LaboSkin.card_style(
            "selected" if i == system_graphics_tab else "normal"))
    for entry in system_cel_buttons:
        var segment: Panel = entry["panel"]
        segment.add_theme_stylebox_override("panel", LaboSkin.card_style(
            "selected" if int(entry["percent"]) == cel_percent else "normal"))
    for entry in system_resolution_buttons:
        var segment: Panel = entry["panel"]
        segment.add_theme_stylebox_override("panel", LaboSkin.card_style(
            "selected" if int(entry["percent"]) == resolution_percent else "normal"))
    for entry in system_fps_rows:
        var scope: String = str(entry["scope"])
        var label: Label = entry["label"]
        label.text = str(entry["title"])
        var value: Label = entry["value"]
        if scope == "cel_strength":
            value.text = "%d%%" % cel_percent
        elif scope == "resolution_percent":
            value.text = "MAX" if resolution_percent == 100 else "%d%%" % resolution_percent
        elif scope == "display":
            value.text = ("上下拡張  >" if DisplayProfile.get_mode() ==
                DisplayProfile.MODE_EXPANDED else "従来 9:16  >")
        elif GraphicsSettings.OPTIONS.has(scope):
            value.text = "ON  >" if GraphicsSettings.get_enabled(scope) else "OFF  >"
        else:
            value.text = "%d FPS  >" % FrameRateSettings.get_limit(scope)
    if system_fps_note != null:
        var help: Array[String] = [
            "0%：セル調なし / 100%：標準の画風\n枠線・発光・質感は維持します。",
            "各行をタップしてFPS上限を変更。\n設定はこの端末に保存されます。",
            "MAX：ゲーム画面の実ピクセル数に合わせます。\n75%・50%・25%はMAX比。UI・タッチ操作は変更しません。",
        ]
        system_fps_note.text = help[system_graphics_tab]


func _open_fps_option_controls() -> void:
    if focused_target != "SYSTEM" or system_fps_options_open:
        return
    system_fps_options_open = true
    system_graphics_tab = 0
    focus_title.text = "GRAPHICS"
    LaboSkin.refresh_name_underline(focus_title)
    _refresh_fps_option_controls()
    _set_system_visible(true)
    _layout_hud()


func _close_fps_option_controls() -> void:
    if not system_fps_options_open:
        return
    system_fps_options_open = false
    focus_title.text = "SYSTEM"
    LaboSkin.refresh_name_underline(focus_title)
    _set_system_visible(true)
    _refresh_system_controls()
    _layout_hud()


func _tap_fps_option_control(point: Vector2) -> void:
    var local: Vector2 = point - focus_panel.position
    if Rect2(system_fps_back_button.position,
            system_fps_back_button.size).has_point(local):
        _close_fps_option_controls()
        return
    for i in range(system_graphics_tabs.size()):
        var tab: Panel = system_graphics_tabs[i]["panel"]
        if Rect2(tab.position, tab.size).has_point(local):
            system_graphics_tab = i
            _refresh_fps_option_controls()
            _set_system_visible(true)
            _layout_fps_option_controls()
            return
    for entry in system_fps_rows:
        var panel: Panel = entry["panel"]
        if not panel.visible or not Rect2(panel.position, panel.size).has_point(local):
            continue
        var scope: String = str(entry["scope"])
        if scope == "cel_strength":
            var row_local: Vector2 = local - panel.position
            for choice in system_cel_buttons:
                var segment: Panel = choice["panel"]
                if Rect2(segment.position, segment.size).has_point(row_local):
                    if GraphicsSettings.set_cel_strength(int(choice["percent"])):
                        _refresh_fps_option_controls()
                    else:
                        system_fps_note.text = "セル強度の保存に失敗しました。"
                    return
            return
        if scope == "resolution_percent":
            var row_local: Vector2 = local - panel.position
            for choice in system_resolution_buttons:
                var segment: Panel = choice["panel"]
                if Rect2(segment.position, segment.size).has_point(row_local):
                    if SeraRuntimePerf.set_resolution_percent(int(choice["percent"])):
                        _refresh_fps_option_controls()
                    else:
                        system_fps_note.text = "3D描画解像度の保存に失敗しました。"
                    return
            return
        if GraphicsSettings.OPTIONS.has(scope):
            var next_enabled: bool = not GraphicsSettings.get_enabled(scope)
            if GraphicsSettings.set_enabled(scope, next_enabled):
                # NEXUS can preview BASE and character ink changes immediately.
                var compositor: Node = get_viewport().get_node_or_null(
                    "SeraIDOutlineLayer/SeraIDOutlineControl")
                if is_instance_valid(compositor):
                    compositor.call("refresh_graphics_preferences")
                # NEXUS architectural outlines use the same compositor,
                # which refresh_graphics_preferences above already updates.
                if scope == "adaptive_3d_resolution":
                    SeraRuntimePerf.set_adaptive_enabled(next_enabled)
                _refresh_fps_option_controls()
            else:
                system_fps_note.text = "グラフィック設定の保存に失敗しました。"
            return
        if scope == "display":
            var next_mode: String = (DisplayProfile.MODE_CLASSIC if
                DisplayProfile.get_mode() == DisplayProfile.MODE_EXPANDED
                else DisplayProfile.MODE_EXPANDED)
            if DisplayProfile.set_mode(next_mode):
                DisplayProfile.apply(get_window())
                _refresh_fps_option_controls()
                # Apply new viewport geometry after anchors have resized.
                call_deferred("_on_display_size_changed")
            else:
                system_fps_note.text = "画面表示設定の保存に失敗しました。"
            return
        var old_fps: int = FrameRateSettings.get_limit(scope)
        var next_fps: int = FrameRateSettings.next_limit(old_fps)
        if FrameRateSettings.set_limit(scope, next_fps):
            if scope == "nexus":
                # Apply immediately inside NEXUS; other scopes on entry.
                FrameRateSettings.apply("nexus")
            _refresh_fps_option_controls()
        else:
            system_fps_note.text = "FPS設定の保存に失敗しました。"
        return


func _set_system_visible(show: bool) -> void:
    var regular: bool = show and not system_fps_options_open
    for entry in system_slot_rows:
        (entry["panel"] as Panel).visible = regular
    for entry in system_action_rows:
        (entry["panel"] as Panel).visible = regular
    system_status.visible = regular
    system_lock_mode_row.visible = regular
    system_handedness_row.visible = regular
    system_fps_button.visible = regular
    var graphics_open: bool = show and system_fps_options_open
    for entry in system_graphics_tabs:
        (entry["panel"] as Panel).visible = graphics_open
    for entry in system_fps_rows:
        (entry["panel"] as Panel).visible = graphics_open and int(entry["group"]) == system_graphics_tab
    system_fps_note.visible = graphics_open
    system_fps_back_button.visible = graphics_open

func _layout_system_controls() -> void:
    if system_status == null:
        return
    var width: float = focus_panel.size.x
    var margin: float = 12.0
    var compact: bool = focus_panel.size.y < 575.0
    var gap: float = 5.0 if compact else 8.0
    var row_height: float = clampf(
        (focus_panel.size.y - focus_header.size.y -
            (312.0 if compact else 365.0)) / 3.0,
        39.0 if compact else 50.0, 73.0)
    var top: float = focus_header.size.y + 12.0
    for i in range(system_slot_rows.size()):
        var panel: Panel = system_slot_rows[i]["panel"]
        panel.position = Vector2(margin, top + i * (row_height + gap))
        panel.size = Vector2(width - margin * 2.0, row_height)
        var label: Label = system_slot_rows[i]["label"]
        label.position = Vector2(12.0, 0.0)
        label.size = panel.size - Vector2(24.0, 0.0)
    var actions_top: float = top + system_slot_rows.size() * (row_height + gap) + (6.0 if compact else 9.0)
    var action_step: float = 46.0 if compact else 58.0
    var action_height: float = 42.0 if compact else 54.0
    var setting_height: float = 38.0 if compact else 44.0
    var action_width: float = (width - margin * 2.0 - gap) * 0.5
    for i in range(system_action_rows.size()):
        var button: Panel = system_action_rows[i]["panel"]
        button.position = Vector2(margin + (i % 2) * (action_width + gap),
            actions_top + (i / 2) * action_step)
        button.size = Vector2(action_width, action_height)
        var label: Label = system_action_rows[i]["label"]
        label.position = Vector2.ZERO
        label.size = button.size
    system_lock_mode_row.position = Vector2(margin,
        actions_top + (94.0 if compact else 123.0))
    system_lock_mode_row.size = Vector2(width - margin * 2.0, setting_height)
    system_lock_mode_label.position = Vector2(12.0, 0.0)
    system_lock_mode_label.size = system_lock_mode_row.size - Vector2(24.0, 0.0)
    system_handedness_row.position = Vector2(margin,
        actions_top + (136.0 if compact else 174.0))
    system_handedness_row.size = Vector2(width - margin * 2.0, setting_height)
    system_handedness_label.position = Vector2(12.0, 0.0)
    system_handedness_label.size = system_handedness_row.size - Vector2(24.0, 0.0)
    system_fps_button.position = Vector2(margin,
        actions_top + (178.0 if compact else 225.0))
    system_fps_button.size = Vector2(width - margin * 2.0, setting_height)
    system_fps_button_label.position = Vector2(12.0, 0.0)
    system_fps_button_label.size = system_fps_button.size - Vector2(24.0, 0.0)
    system_status.position = Vector2(margin,
        actions_top + (224.0 if compact else 276.0))
    system_status.size = Vector2(width - margin * 2.0,
        maxf(24.0, focus_panel.size.y - system_status.position.y - 10.0))
    _layout_fps_option_controls()

func _refresh_system_controls() -> void:
    if system_status == null:
        return
    if system_lock_mode_label != null:
        system_lock_mode_label.text = (
            "LOCK MODE  /  AUTO  >" if system_auto_lock_enabled
            else "LOCK MODE  /  MANUAL  >")
    if system_handedness_label != null:
        system_handedness_label.text = (
            "DOMINANT HAND  /  LEFT  >" if system_left_handed
            else "DOMINANT HAND  /  RIGHT  >")
    for index in range(system_slot_rows.size()):
        var slot: int = index + 1
        var data: Dictionary = SeraSave.get_slot(slot)
        var active: String = "  [ACTIVE]" if SeraSave.active_slot == slot else ""
        var label: Label = system_slot_rows[index]["label"]
        if data.is_empty():
            label.text = "SLOT %02d%s  /  EMPTY\nCREATE NEW DATA OR SAVE" % [slot, active]
        else:
            var seconds: int = int(float(data.get("training_seconds", 0.0)))
            var clock: String = "%02d:%02d" % [seconds / 3600, (seconds / 60) % 60]
            label.text = "SLOT %02d%s  /  %s\nPLAY %s   ·   %s" % [
                slot, active, str(data.get("last_location", "NEXUS")), clock,
                str(data.get("updated_at", "-"))]
        var panel: Panel = system_slot_rows[index]["panel"]
        panel.add_theme_stylebox_override("panel",
            LaboSkin.card_style("selected" if system_selected_slot == slot else "normal"))
    for entry in system_action_rows:
        var action: String = entry["action"]
        var label: Label = entry["label"]
        var button: Panel = entry["panel"]
        var button_style: StyleBoxFlat = _menu_style()
        if system_pending_action == action and system_pending_slot == system_selected_slot:
            label.text = "CONFIRM " + action
            button_style.set_border_width_all(3)
            button_style.border_color = (SYSTEM_CONFIRM_BORDER_BRIGHT
                if system_confirm_blink_bright else SYSTEM_CONFIRM_BORDER_DIM)
            button_style.bg_color = (SYSTEM_CONFIRM_BG_BRIGHT
                if system_confirm_blink_bright else SYSTEM_CONFIRM_BG_DIM)
        else:
            label.text = "NEW DATA" if action == "NEW" else action
        button.add_theme_stylebox_override("panel", button_style)
    system_status.text = system_message if not system_message.is_empty() else (
        "SELECT A SLOT  /  SAVE, LOAD, NEW OR DELETE\n"
        + "Saves are stored locally on this device.")

func _reset_system_confirmation_blink() -> void:
    system_confirm_blink_elapsed = 0.0
    system_confirm_blink_bright = true

func _update_system_confirmation_blink(delta: float) -> void:
    if (focused_target != "SYSTEM" or in_transition
            or system_pending_action.is_empty()
            or system_pending_slot != system_selected_slot):
        return
    system_confirm_blink_elapsed += delta
    var bright: bool = (int(system_confirm_blink_elapsed /
        SYSTEM_CONFIRM_BLINK_HALF_SECONDS) % 2) == 0
    if bright == system_confirm_blink_bright:
        return
    system_confirm_blink_bright = bright
    for entry in system_action_rows:
        if str(entry["action"]) != system_pending_action:
            continue
        var button: Panel = entry["panel"]
        # Alter only the button showing CONFIRM; save-slot frames stay static.
        # Reuse the existing StyleBoxFlat and redraw only on phase changes.
        var style: StyleBoxFlat = button.get_theme_stylebox("panel") as StyleBoxFlat
        if style != null:
            style.border_color = (SYSTEM_CONFIRM_BORDER_BRIGHT
                if bright else SYSTEM_CONFIRM_BORDER_DIM)
            style.bg_color = (SYSTEM_CONFIRM_BG_BRIGHT if bright
                else SYSTEM_CONFIRM_BG_DIM)
            button.queue_redraw()
        break

func _cancel_system_confirmation() -> bool:
    if system_pending_action.is_empty():
        return false
    system_pending_action = ""
    system_pending_slot = 0
    _reset_system_confirmation_blink()
    system_message = "OPERATION CANCELLED"
    _refresh_system_controls()
    return true

func _tap_system_control(point: Vector2) -> void:
    if system_save_pending:
        return
    if system_fps_options_open:
        _tap_fps_option_control(point)
        return
    var local: Vector2 = point - focus_panel.position
    # A pending CONFIRM accepts only a tap inside that exact action button.
    # A tap on any other button, slot, label or empty space cancels and is
    # consumed; it must not also select a slot or start another operation.
    if not system_pending_action.is_empty():
        var touched_confirm: bool = false
        for entry in system_action_rows:
            if str(entry["action"]) != system_pending_action:
                continue
            var confirm_panel: Panel = entry["panel"]
            touched_confirm = Rect2(confirm_panel.position, confirm_panel.size).has_point(local)
            break
        if not touched_confirm:
            _cancel_system_confirmation()
            return
    # Frame-rate settings have a separate page so SAVE/LOAD stays readable.
    if system_fps_button != null and Rect2(
            system_fps_button.position, system_fps_button.size).has_point(local):
        _open_fps_option_controls()
        return
    # Mode is a global control preference, independent of save slots.
    if system_lock_mode_row != null and Rect2(
            system_lock_mode_row.position, system_lock_mode_row.size).has_point(local):
        _set_system_auto_lock(not system_auto_lock_enabled)
        _refresh_system_controls()
        return
    if system_handedness_row != null and Rect2(
            system_handedness_row.position, system_handedness_row.size).has_point(local):
        _set_system_handedness(not system_left_handed)
        _refresh_system_controls()
        return
    for i in range(system_slot_rows.size()):
        var panel: Panel = system_slot_rows[i]["panel"]
        if Rect2(panel.position, panel.size).has_point(local):
            system_selected_slot = i + 1
            system_pending_action = ""
            system_pending_slot = 0
            _reset_system_confirmation_blink()
            system_message = ""
            _refresh_system_controls()
            return
    for entry in system_action_rows:
        var panel: Panel = entry["panel"]
        if not Rect2(panel.position, panel.size).has_point(local):
            continue
        var action: String = entry["action"]
        var slot: int = system_selected_slot
        var exists: bool = not SeraSave.get_slot(slot).is_empty()
        if action == "LOAD" and not exists:
            system_message = "SLOT %02d IS EMPTY" % slot
            _refresh_system_controls()
            return
        if action == "DELETE" and not exists:
            system_message = "NOTHING TO DELETE"
            _refresh_system_controls()
            return
        # LOAD always needs confirmation when the selected slot exists.
        # SAVE/NEW only need confirmation when overwriting an existing slot.
        var needs_confirmation: bool = (action == "LOAD" or action == "DELETE"
            or (exists and (action == "SAVE" or action == "NEW")))
        if needs_confirmation and (system_pending_action != action or system_pending_slot != slot):
            system_pending_action = action
            system_pending_slot = slot
            _reset_system_confirmation_blink()
            system_message = "PRESS CONFIRM %s FOR SLOT %02d" % [action, slot]
            _refresh_system_controls()
            return
        system_pending_action = ""
        system_pending_slot = 0
        _reset_system_confirmation_blink()
        var success: bool = false
        match action:
            "SAVE":
                system_save_pending = true
                system_message = "SAVE / SLOT %02d WRITING" % slot
                _refresh_system_controls()
                var snapshot := _current_system_equipment()
                # NONE is the effective combat mount, never a saved weapon ID.
                if HandRules.is_weapon_arm(snapshot):
                    var stored: Dictionary = SeraSave.get_working_equipment()
                    for hand in ["weapon_l", "weapon_r"]:
                        snapshot[hand] = stored.get(hand, PrototypeCatalog.default_rig_set(hand))
                success = await SeraSave.save_data_async(slot, snapshot)
                system_save_pending = false
            "LOAD":
                success = SeraSave.load_data(slot)
                if success:
                    _apply_system_equipment()
            "NEW":
                success = SeraSave.create_data(slot)
                if success:
                    _apply_system_equipment()
            "DELETE":
                success = SeraSave.delete_data(slot)
                if success and SeraSave.active_slot == 0:
                    _apply_system_equipment()
        system_message = ("%s / SLOT %02d COMPLETE" if success else
            "%s / SLOT %02d FAILED") % [action, slot]
        _refresh_system_controls()
        return

func _current_system_equipment() -> Dictionary:
    var gear: Dictionary = {}
    for part in CUSTOMIZE_SLOTS:
        var selected: String = PrototypeCatalog.default_rig_set(part)
        if sera_display_rig != null:
            selected = str(sera_display_rig.call(
                "get_equipment_saved_selection" if part == "booster" else "get_equipment_selection", part))
        gear[part] = selected
    return gear

func _apply_system_equipment() -> void:
    if sera_display_rig == null:
        return
    _weapon_rack.release()
    var saved: Dictionary = SeraSave.get_working_equipment()
    for part in CUSTOMIZE_SLOTS:
        var fallback: String = PrototypeCatalog.default_rig_set(part)
        var selected: String = PrototypeCatalog.live_rig_set(part, str(saved.get(part, fallback)))
        var options: Array = sera_display_rig.call("get_equipment_options", part)
        if not options.has(selected):
            selected = fallback
        if (HandRules.is_weapon_arm(saved) and part in ["weapon_l", "weapon_r"]) or (
                part == "booster" and HandRules.booster_mount_blocked(saved)):
            # Restore cached blocked gear without treating it as an equip action.
            var handler: RefCounted = sera_display_rig.get("equipment_handler")
            handler.call("select_part", part, selected, false)
            SeraSave.update_working_equipment(part, selected)
        else:
            sera_display_rig.call("set_equipment_selection", part, selected)
    EquipmentPaint.apply_to_rig(sera_display_rig)
    _refresh_equipment_controls()
    _show_overview_rack()
    _update_projected_silhouettes()
    outline.queue_redraw()


## DATA ARCHIVE is strictly read-only. The records use the currently loaded
## session, not another slot or saved values that may be older than gameplay.
func _create_archive_records() -> void:
    for tab in ARCHIVE_TABS:
        var panel := Panel.new()
        panel.name = "ArchiveTab" + str(tab)
        panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
        panel.visible = false
        focus_panel.add_child(panel)
        var label := Label.new()
        label.text = str(tab)
        label.mouse_filter = Control.MOUSE_FILTER_IGNORE
        label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
        label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
        label.add_theme_font_size_override("font_size", 12)
        label.add_theme_color_override("font_color", Color("#d1f2ff"))
        panel.add_child(label)
        archive_record_tabs.append({"panel": panel, "label": label})
    archive_record_body = Label.new()
    archive_record_body.name = "ArchiveRecordReadOnly"
    archive_record_body.mouse_filter = Control.MOUSE_FILTER_IGNORE
    archive_record_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    archive_record_body.vertical_alignment = VERTICAL_ALIGNMENT_TOP
    archive_record_body.add_theme_font_size_override("font_size", 17)
    archive_record_body.add_theme_color_override("font_color", Color("#e1f3fd"))
    archive_record_body.visible = false
    archive_record_body.clip_contents = true
    focus_panel.add_child(archive_record_body)
    archive_model_button = Button.new()
    archive_model_button.name = "ArchiveModelEntry"
    archive_model_button.text = "MODEL ARCHIVE  /  3D"
    archive_model_button.focus_mode = Control.FOCUS_NONE
    archive_model_button.mouse_filter = Control.MOUSE_FILTER_STOP
    archive_model_button.add_theme_stylebox_override("normal", LaboSkin.terminal_segment_style("selected"))
    archive_model_button.add_theme_stylebox_override("hover", LaboSkin.terminal_segment_style("selected"))
    archive_model_button.add_theme_stylebox_override("pressed", LaboSkin.terminal_segment_style("normal"))
    archive_model_button.add_theme_font_override("font", LaboSkin.tracked_display_font())
    archive_model_button.add_theme_font_size_override("font_size", 17)
    archive_model_button.add_theme_color_override("font_color", Color("#d7e6ed"))
    archive_model_button.visible = false
    focus_panel.add_child(archive_model_button)
    archive_model_button.pressed.connect(_request_archive_model_viewer)
    _refresh_archive_records()

func _set_archive_records_visible(show: bool) -> void:
    for entry in archive_record_tabs:
        (entry["panel"] as Panel).visible = show
    archive_record_body.visible = show
    if archive_model_button != null:
        archive_model_button.visible = show
    if not show:
        _close_archive_model_viewer()

func _layout_archive_records() -> void:
    if archive_record_body == null:
        return
    var width: float = focus_panel.size.x
    var margin: float = 12.0
    var gap: float = 5.0
    var item_width: float = (width - margin * 2.0 -
        gap * float(ARCHIVE_TABS.size() - 1)) / float(ARCHIVE_TABS.size())
    var tab_top: float = focus_header.size.y + 14.0
    for i in range(archive_record_tabs.size()):
        var panel: Panel = archive_record_tabs[i]["panel"]
        panel.position = Vector2(margin + i * (item_width + gap), tab_top)
        panel.size = Vector2(item_width, 46.0)
        var label: Label = archive_record_tabs[i]["label"]
        label.position = Vector2.ZERO
        label.size = panel.size
    archive_record_body.position = Vector2(margin + 4.0, tab_top + 65.0)
    archive_record_body.size = Vector2(width - margin * 2.0 - 8.0,
        maxf(20.0, focus_panel.size.y - archive_record_body.position.y - 68.0))
    if archive_model_button != null:
        archive_model_button.position = Vector2(margin, focus_panel.size.y - 56.0)
        archive_model_button.size = Vector2(width - 2.0 * margin, 44.0)
    _layout_archive_model_viewer()

# Same raw touch convention as NEXUS EXIT/PLACE. Use the actual viewport
# transform, not a rectangle in a potentially different canvas space.
func _archive_model_hit(point: Vector2) -> bool:
    if focused_target != "DATA ARCHIVE" or not is_instance_valid(archive_model_button):
        return false
    if not archive_model_button.is_visible_in_tree():
        return false
    # Match the existing archive tab hit test exactly. Also accept the
    # transformed local hit for a scaled CanvasLayer.
    var panel_point: Vector2 = point - focus_panel.position
    if Rect2(archive_model_button.position, archive_model_button.size).has_point(panel_point):
        return true
    var local: Vector2 = archive_model_button.get_global_transform_with_canvas().affine_inverse() * point
    return Rect2(Vector2.ZERO, archive_model_button.size).has_point(local)

func _request_archive_model_viewer() -> void:
    if archive_model_open_pending or archive_model_active or focused_target != "DATA ARCHIVE":
        return
    archive_model_open_pending = true
    archive_model_open_elapsed = 0.0
    archive_model_button.text = "OPENING / UI"
    _open_archive_model_viewer.call_deferred()

func _open_archive_model_viewer() -> void:
    if not archive_model_open_pending:
        return
    if focused_target != "DATA ARCHIVE" or not is_instance_valid(hud):
        archive_model_open_pending = false
        return
    # Built-in panel, same path as the proven FocusedMenu and EXIT.
    if not is_instance_valid(archive_model_viewer):
        archive_model_viewer = Panel.new()
        archive_model_viewer.name = "ArchiveModelViewer"
        archive_model_viewer.z_index = 110
        archive_model_viewer.hide()
        hud.add_child(archive_model_viewer)
        archive_model_button.text = "OPENING / CONTROLS"
        _layout_archive_model_viewer()
        _archive_view_ready()
    if not _archive_view_is_ui_ready():
        _archive_view_open_failed("CONTROLS")
        return
    archive_model_button.text = "OPENING / MENU"
    _archive_view_open_archive()
    archive_model_active = true
    archive_model_open_pending = false
    focus_panel.hide()
    archive_model_button.text = "MODEL ARCHIVE  /  3D"

func _archive_view_open_failed(phase: String) -> void:
    archive_model_open_pending = false
    archive_model_active = false
    archive_view_ui_ready = false
    archive_view_generation += 1
    _archive_view_drop_view()
    if is_instance_valid(archive_model_viewer):
        archive_model_viewer.hide()
        archive_model_viewer.queue_free()
        archive_model_viewer = null
    archive_view_buttons.clear()
    if is_instance_valid(archive_model_button):
        archive_model_button.text = "MODEL / " + phase + " / RETRY"
    if focused_target == "DATA ARCHIVE" and not in_transition:
        focus_panel.show()
    push_warning("ARCHIVE menu initialization failed: " + phase)

func _layout_archive_model_viewer() -> void:
    if not is_instance_valid(archive_model_viewer):
        return
    var margin: float = maxf(16.0, hud.size.x * 0.045)
    archive_model_viewer.position = Vector2(margin, maxf(margin, hud.size.y * 0.05))
    archive_model_viewer.size = Vector2(hud.size.x - 2.0 * margin, hud.size.y * 0.88)
    if archive_view_ui_ready:
        _archive_view_layout()

func _close_archive_model_viewer() -> void:
    archive_model_open_pending = false
    var was_active: bool = archive_model_active
    archive_model_active = false
    if is_instance_valid(archive_model_viewer):
        if archive_view_ui_ready:
            _archive_view_close_archive()
        else:
            archive_model_viewer.hide()
            archive_model_viewer.queue_free()
            archive_model_viewer = null
            archive_view_buttons.clear()
    if is_instance_valid(archive_model_button):
        archive_model_button.text = "MODEL ARCHIVE  /  3D"
    if was_active and focused_target == "DATA ARCHIVE" and not in_transition:
        focus_panel.show()
        _refresh_archive_records()

func _archive_view_ready() -> void:
    archive_model_viewer.mouse_filter = Control.MOUSE_FILTER_IGNORE
    archive_model_viewer.add_theme_stylebox_override("panel", _menu_body_style())
    archive_view_buttons.clear()
    archive_view_heading = _archive_view_label("MODEL ARCHIVE", 23)
    archive_view_caption = _archive_view_label("", 17)
    archive_view_pages = _archive_view_label("", 14)
    archive_view_host = SubViewportContainer.new()
    archive_view_host.stretch = true
    archive_view_host.mouse_filter = Control.MOUSE_FILTER_IGNORE
    archive_model_viewer.add_child(archive_view_host)
    archive_view_frame = Control.new()
    archive_view_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
    archive_model_viewer.add_child(archive_view_frame)
    archive_view_frame.draw.connect(_archive_view_draw_rim)
    archive_view_frame.resized.connect(archive_view_frame.queue_redraw)
    archive_view_cue = Control.new()
    archive_view_cue.mouse_filter = Control.MOUSE_FILTER_IGNORE
    archive_model_viewer.add_child(archive_view_cue)
    archive_view_cue.draw.connect(_archive_view_draw_rotate)
    archive_view_cue.resized.connect(archive_view_cue.queue_redraw)
    for i in range(3):
        _archive_view_button("cat%d" % i, ARCHIVE_VIEW_CATEGORIES[i])
    for i in range(ARCHIVE_VIEW_ROWS):
        _archive_view_button("row%d" % i, "")
    _archive_view_button("prev", "‹")
    _archive_view_button("next", "›")
    _archive_view_button("reset", "")
    _archive_view_button("back", "戻る")
    var reset_panel: Panel = archive_view_buttons["reset"]
    reset_panel.queue_redraw()
    _archive_view_layout()
    archive_view_ui_ready = true

func _archive_view_is_ui_ready() -> bool:
    return archive_view_ui_ready and is_instance_valid(archive_view_host) and archive_view_buttons.size() == 11

func _archive_view_label(value: String, font_size: int, parent: Control = null) -> Label:
    var label := Label.new()
    label.text = value
    label.mouse_filter = Control.MOUSE_FILTER_IGNORE
    label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
    label.add_theme_font_override("font", LaboSkin.ui_font())
    label.add_theme_font_size_override("font_size", font_size)
    label.add_theme_color_override("font_color", Color("#d7e6ed"))
    if parent == null:
        archive_model_viewer.add_child(label)
    else:
        parent.add_child(label)
    return label

func _archive_view_button(id: String, value: String) -> void:
    var panel := Panel.new()
    panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
    panel.add_theme_stylebox_override("panel", LaboSkin.terminal_segment_style("normal"))
    archive_model_viewer.add_child(panel)
    var label := _archive_view_label(value, 16, panel)
    label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    archive_view_buttons[id] = panel
    if id == "reset":
        panel.draw.connect(_archive_view_draw_camera.bind(panel))

# Same shared technical rim and unframed rotation mark geometry, drawn
# by native Controls so neither decoration can stop the archive menu.
func _archive_view_draw_rim() -> void:
    var w: float = archive_view_frame.size.x
    var h: float = archive_view_frame.size.y
    if w <= 34.0 or h <= 34.0:
        return
    var edge := Color("#6f93a3")
    var accent := Color("#9fd7e6")
    var points := PackedVector2Array([
        Vector2(14,2), Vector2(w-14,2), Vector2(w-2,14),
        Vector2(w-2,h-14), Vector2(w-14,h-2), Vector2(14,h-2),
        Vector2(2,h-14), Vector2(2,14), Vector2(14,2)])
    archive_view_frame.draw_polyline(points, edge, 1.6, true)
    archive_view_frame.draw_line(Vector2(20,2),Vector2(48,2),accent,2.6,true)
    archive_view_frame.draw_line(Vector2(2,20),Vector2(2,41),accent,2.6,true)
    archive_view_frame.draw_line(Vector2(w-48,h-2),Vector2(w-20,h-2),accent,2.6,true)
    archive_view_frame.draw_line(Vector2(w-2,h-41),Vector2(w-2,h-20),accent,2.6,true)

func _archive_view_draw_rotate() -> void:
    var c: Vector2 = archive_view_cue.size * 0.5
    var tint := Color("#93c1cc")
    var r: float = minf(archive_view_cue.size.x, archive_view_cue.size.y) * 0.28
    archive_view_cue.draw_arc(c,r,deg_to_rad(-65),deg_to_rad(225),20,tint,1.6,true)
    var tip: Vector2 = c + Vector2(cos(deg_to_rad(-65)),sin(deg_to_rad(-65))) * r
    archive_view_cue.draw_line(tip,tip+Vector2(-5.2,-0.4),tint,1.6,true)
    archive_view_cue.draw_line(tip,tip+Vector2(-0.3,5.0),tint,1.6,true)

func _archive_view_draw_camera(panel: Panel) -> void:
    var c := panel.size * 0.5
    var tint := Color("#d7e6ed")
    panel.draw_rect(Rect2(c - Vector2(10, 6), Vector2(20, 14)), tint, false, 1.5)
    panel.draw_rect(Rect2(c - Vector2(4, 9), Vector2(8, 3)), tint, true)
    panel.draw_arc(c + Vector2(0, 1), 4, 0, TAU, 20, tint, 1.5, true)

func _archive_view_place(control: Control, x: float, y: float, w: float, h: float) -> void:
    control.position = Vector2(x, y)
    control.size = Vector2(maxf(w, 1), maxf(h, 1))

func _archive_view_layout() -> void:
    if archive_view_host == null:
        return
    var w: float = archive_model_viewer.size.x
    var h: float = archive_model_viewer.size.y
    var m := 12.0
    var tab_h := 44.0
    _archive_view_place(archive_view_heading, m, 0, w - 2*m, 49)
    for i in range(3):
        var tw: float = (w - 2*m - 12)/3.0
        _archive_view_place(archive_view_buttons["cat%d" % i], m + i*(tw+6), 52, tw, tab_h)
    var row_h: float = clampf(h * 0.075, 36.0, 55.0)
    var view_top := 104.0
    var list_top: float = h - ARCHIVE_VIEW_ROWS*(row_h+4) - 100.0
    var view_h: float = maxf(80.0, list_top-view_top-39)
    _archive_view_place(archive_view_host, m, view_top, w-2*m, view_h)
    _archive_view_place(archive_view_frame, m, view_top, w-2*m, view_h)
    _archive_view_place(archive_view_cue, m+7, view_top+7, 28, 28)
    _archive_view_place(archive_view_buttons["reset"], w-m-38, view_top+6, 32, 32)
    var caption_y: float = view_top + (view_h - 32.0) * 0.5 if archive_view_selected.is_empty() else view_top + view_h
    _archive_view_place(archive_view_caption, m, caption_y, w-2*m, 32)
    for i in range(ARCHIVE_VIEW_ROWS):
        _archive_view_place(archive_view_buttons["row%d" % i], m, list_top+i*(row_h+4), w-2*m, row_h)
    _archive_view_place(archive_view_buttons["prev"], m, h-98, 48, 40)
    _archive_view_place(archive_view_buttons["next"], w-m-48, h-98, 48, 40)
    _archive_view_place(archive_view_pages, m+52, h-98, w-2*m-104, 40)
    _archive_view_place(archive_view_buttons["back"], w-m-100, h-52, 100, 40)
    if is_instance_valid(archive_view_viewport):
        _archive_view_apply_transform()

func _archive_view_open_archive() -> void:
    # Display the independent UI immediately; do not tie visibility to
    # rig initialization or the first SubViewport render.
    archive_model_viewer.show()
    _archive_view_layout()
    _archive_view_set_category(0)

func _archive_view_close_archive() -> void:
    archive_view_generation += 1
    _archive_view_drop_view()
    archive_model_viewer.hide()

func _archive_view_add_sets() -> void:
    archive_view_sets.clear()
    var names: Dictionary = {}
    # Every complete machine in the catalog is listed automatically. Never add
    # a hand-written list here: a newly registered machine must simply appear.
    var order: Array = ["WHT", "D02"]
    for raw in PrototypeCatalog.selectable_order(false):
        var spec: Dictionary = PrototypeCatalog.spec(str(raw))
        var family := str(spec["rig_set"])
        var slot := str(spec["slot"])
        # ModularArmor.REQUIRED holds machine IDs only, so legacy slot keys
        # (C = F1 arms / R24 torso / bird legs) are never grouped by chance.
        if not SeraRig.ModularArmor.REQUIRED.has(family) or slot not in BODY_SLOTS:
            continue
        if not archive_view_sets.has(family):
            archive_view_sets[family] = {}
        archive_view_sets[family][slot] = family
        if family not in order:
            order.append(family)
        if slot == "head":
            names[family] = str(spec["name"]).trim_suffix(" 頭部")
    for family: String in order:
        if not archive_view_sets.has(family) or not (archive_view_sets[family] as Dictionary).has_all(
                SeraRig.ModularArmor.REQUIRED[family]):
            archive_view_sets.erase(family)
            continue
        var label := str(names[family])
        if family == "D02":
            label = "セラホワイト（破損）"
        if label != family:
            label += " / " + family
        archive_view_entries.append({"id":family, "name":label})

func _archive_view_set_category(value: int) -> void:
    archive_view_category = value
    archive_view_page = 0
    archive_view_entries.clear()
    match value:
        0:
            archive_view_entries.append({"id":"SERA", "name":"セラ / SERA　現在のカスタマイズ"})
            _archive_view_add_sets()
            archive_view_entries.append({"id":"CRATE", "name":"クレート / CRATE"})
            archive_view_entries.append({"id":"BITTARAN", "name":"ビットタラン / BITTARAN"})
            archive_view_entries.append({"id":"RECLAIMER", "name":"廃品処理機 / RECLAIMER"})
        1:
            for id in PrototypeCatalog.selectable_order(false):
                var spec: Dictionary = PrototypeCatalog.spec(str(id))
                archive_view_entries.append({"id":str(id), "name":str(id)+"  "+str(spec.get("name", id))})
        2:
            for i in range(ARCHIVE_VIEW_FACILITIES.size()):
                archive_view_entries.append({"id":ARCHIVE_VIEW_FACILITIES[i], "name":ARCHIVE_VIEW_FACILITY_LABELS[i]})
    for i in range(3):
        _archive_view_style_button("cat%d" % i, i == archive_view_category)
    archive_view_generation += 1
    _archive_view_drop_view()
    archive_view_selected = ""
    archive_view_caption.text = "SelectModel"
    _archive_view_refresh_rows()
    _archive_view_layout()

func _archive_view_style_button(id: String, active: bool) -> void:
    var p: Panel = archive_view_buttons[id]
    p.add_theme_stylebox_override("panel", LaboSkin.terminal_segment_style("selected" if active else "normal"))

func _archive_view_refresh_rows() -> void:
    for i in range(ARCHIVE_VIEW_ROWS):
        var p: Panel = archive_view_buttons["row%d" % i]
        var index: int = archive_view_page * ARCHIVE_VIEW_ROWS + i
        p.visible = index < archive_view_entries.size()
        if p.visible:
            (p.get_child(0) as Label).text = str(archive_view_entries[index]["name"])
            _archive_view_style_button("row%d" % i, archive_view_selected == str(archive_view_entries[index]["id"]))
    var count: int = maxi(1, ceili(float(archive_view_entries.size()) / ARCHIVE_VIEW_ROWS))
    archive_view_pages.text = "%02d / %02d" % [archive_view_page+1, count]
    (archive_view_buttons["prev"] as Panel).visible = archive_view_page > 0
    (archive_view_buttons["next"] as Panel).visible = archive_view_page+1 < count

func _archive_view_drop_view() -> void:
    archive_view_fingers.clear()
    archive_view_press_controls.clear()
    if is_instance_valid(archive_view_viewport):
        # The viewport owns the ID compositor. Detach its source before
        # removing the viewport, while both still have a valid SceneTree.
        if is_instance_valid(archive_view_model):
            var edges := archive_view_model.get_node_or_null("ViewEdges")
            if is_instance_valid(edges):
                edges.call("set_contour_enabled", false)
        archive_view_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
        var render_parent: Node = archive_view_viewport.get_parent()
        if render_parent != null:
            render_parent.remove_child(archive_view_viewport)
        archive_view_viewport.queue_free()
    archive_view_viewport = null
    archive_view_equipment = null
    archive_view_stage = null
    archive_view_model = null
    archive_view_camera = null

func _archive_view_select(index: int) -> void:
    if index < 0 or index >= archive_view_entries.size():
        return
    archive_view_selected = str(archive_view_entries[index]["id"])
    archive_view_caption.text = str(archive_view_entries[index]["name"])
    _archive_view_refresh_rows()
    archive_view_generation += 1
    if is_instance_valid(archive_view_equipment) and _archive_view_is_loadout(archive_view_category, archive_view_selected):
        # Refit one read-only exhibit instead of loading a second full rig
        # for every tap. No late drag from an earlier row may move the next.
        archive_view_fingers.clear()
        archive_view_press_controls.clear()
    else:
        _archive_view_drop_view()
    archive_view_caption.text += "  /  LOADING"
    _archive_view_layout()
    _archive_view_load_selected.call_deferred(archive_view_generation, archive_view_category, archive_view_selected)

func _archive_view_load_selected(request: int, kind: int, id: String) -> void:
    # Allow the visible menu to render before construction of a heavy rig.
    await get_tree().process_frame
    if request != archive_view_generation or not is_instance_valid(archive_model_viewer) or not archive_model_viewer.is_visible_in_tree():
        return
    var display_name: String = id
    for entry in archive_view_entries:
        if str(entry["id"]) == id:
            display_name = str(entry["name"])
            break
    if is_instance_valid(archive_view_equipment):
        _archive_view_present_loadout(kind, id, display_name)
        return
    archive_view_viewport = SubViewport.new()
    archive_view_viewport.name = "ArchiveModelRenderTarget"
    archive_view_viewport.size = Vector2i(384, 384)
    archive_view_viewport.own_world_3d = true
    archive_view_viewport.gui_disable_input = true
    archive_view_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
    archive_view_host.add_child(archive_view_viewport)
    archive_view_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
    # The outer NEXUS owns gestures; no nested viewport input forwarding.
    archive_view_host.set_process_input(false)
    archive_view_host.set_process_unhandled_input(false)
    archive_view_stage = Node3D.new()
    archive_view_viewport.add_child(archive_view_stage)
    var environment := Environment.new()
    environment.background_mode = Environment.BG_COLOR
    environment.background_color = Color("#afc4d1")
    environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
    # Lift the native-lit facilities for inspection against the light background.
    # Character shaders preserve their own authored step/threshold rules.
    environment.ambient_light_color = Color("#d4e3f0") if kind == 2 else Color("#bbc9e1")
    environment.ambient_light_energy = 1.30 if kind == 2 else 0.60
    var world := WorldEnvironment.new()
    world.environment = environment
    archive_view_stage.add_child(world)
    var light := DirectionalLight3D.new()
    light.rotation_degrees = Vector3(-56,-25,0) if kind == 2 else Vector3(-52,-24,0)
    light.light_color = Color.WHITE if kind == 2 else Color("#e3ecff")
    light.light_energy = 1.7
    light.shadow_enabled = false
    archive_view_stage.add_child(light)
    archive_view_camera = Camera3D.new()
    archive_view_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
    archive_view_camera.position = Vector3(0,0,8)
    archive_view_camera.near = 0.01
    archive_view_camera.far = 50
    archive_view_stage.add_child(archive_view_camera)
    archive_view_camera.make_current()
    archive_view_orbit = Node3D.new()
    archive_view_stage.add_child(archive_view_orbit)
    archive_view_center = Node3D.new()
    archive_view_orbit.add_child(archive_view_center)
    if _archive_view_is_loadout(kind, id):
        var rig: Node3D = SeraRig.new()
        rig.name = "ArchiveSera"
        rig.set_meta("sera_static_equipment_display", true)
        rig.set_meta("sera_nexus_static_pose_only", true)
        rig.set_meta("sera_graphics_outline_category", "part" if kind == 1 else "character")
        archive_view_center.add_child(rig)
        rig.call("set_exhibition_mode", true)
        rig.set_process(false)
        rig.set_physics_process(false)
        archive_view_model = rig
        archive_view_equipment = rig
        if kind == 1:
            _archive_view_add_grid()
        _archive_view_present_loadout(kind, id, display_name)
        return
    if id == "CRATE":
        var crate_script: Script = load("res://scripts/sera_crate_model.gd") as Script
        if crate_script != null and crate_script.can_instantiate():
            archive_view_model = crate_script.call("create_model") as Node3D
    elif id == "BITTARAN":
        # Match the live R5, not the hidden legacy -Z motion driver.
        archive_view_model = _archive_view_new_model("res://scripts/bittaran_r5_visual.gd")
        if is_instance_valid(archive_view_model):
            archive_view_center.add_child(archive_view_model)
            if not archive_view_model.call("setup"):
                archive_view_caption.text = display_name + " / MODEL UNAVAILABLE"
                return
            archive_view_model.call("show_pose", "Wait", 0.0)
            SharedMaterialShading.apply_to_subtree(archive_view_model, true, true)
    elif id == "RECLAIMER":
        archive_view_model = _archive_view_reclaimer()
    else:
        var architecture: Script = load("res://scripts/sera_base_architecture.gd") as Script
        if architecture != null and architecture.can_instantiate():
            archive_view_model = Node3D.new()
            archive_view_model.name = "ArchiveFacility"
            archive_view_model.set_meta("sera_graphics_outline_category", "base")
            archive_view_model.set_meta("sera_outline_role", "facility")
            archive_view_center.add_child(archive_view_model)
            if id == "NEXUS":
                architecture.call("build_nexus", archive_view_model, null, false)
            else:
                architecture.call("build_facility", archive_view_model, id, null, false)
    if not is_instance_valid(archive_view_model):
        archive_view_caption.text = display_name + " / MODEL UNAVAILABLE"
        return
    if kind != 2:
        archive_view_model.set_meta("sera_graphics_outline_category", "character")
        if id == "BITTARAN":
            archive_view_model.set_meta("sera_bittaran_id_outline", true)
    if archive_view_model.get_parent() == null:
        archive_view_center.add_child(archive_view_model)
    # The same shading call as BASE/CRATE and gameplay. The facility's
    # preserve-authored-material flags keep its native-lit textures.
    if id not in ["BITTARAN", "RECLAIMER"]:
        SharedMaterialShading.apply_to_subtree(archive_view_model)
    _archive_view_frame_model(display_name)

func _archive_view_reclaimer() -> Node3D:
    # The shipped film binary; no new import or dependency on the film
    # scene, timeline, tutorial or combat state.
    const SOURCE := "res://assets/opening/reclaimer_r01.bin"
    if not FileAccess.file_exists(SOURCE):
        return null
    var doc := GLTFDocument.new()
    var state := GLTFState.new()
    if doc.append_from_buffer(FileAccess.get_file_as_bytes(SOURCE), SOURCE.get_base_dir() + "/", state) != OK:
        return null
    var actor := doc.generate_scene(state) as Node3D
    if actor != null:
        preload("res://scripts/opening/reclaimer_surface.gd").style(actor)
    return actor

func _archive_view_add_grid() -> void:
    var grid := MeshInstance3D.new()
    grid.name = "ArchivePartGrid"
    grid.mesh = QuadMesh.new()
    var material := StandardMaterial3D.new()
    material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    material.albedo_texture = preload("res://scripts/sera_icon_background.gd").nexus_preview_texture(512, "grid")
    grid.material_override = material
    grid.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    archive_view_camera.add_child(grid)

func _archive_view_is_loadout(kind: int, id: String) -> bool:
    return kind == 1 or (kind == 0 and (id == "SERA" or archive_view_sets.has(id)))

func _archive_view_present_loadout(kind: int, id: String, display_name: String) -> void:
    # Restore the parent frame before measuring shoulders, soles and
    # collar. A previous viewer drag is not a change to the bind pose.
    archive_view_orbit.transform = Transform3D.IDENTITY
    archive_view_center.transform = Transform3D.IDENTITY
    var gear: Dictionary = {}
    var single := ""
    if kind == 1:
        var spec: Dictionary = PrototypeCatalog.spec(id)
        single = str(spec["slot"])
        # Present the source shape in its own family. Cross-family neck,
        # waist and arm adapters are not part of a single catalogue item.
        gear = archive_view_sets.get(spec["rig_set"], {}).duplicate()
        gear[single] = spec["rig_set"]
    elif id == "SERA":
        gear = SeraSave.get_working_equipment()
        if is_instance_valid(sera_display_rig) and bool(sera_display_rig.get("equipment_display_ready")):
            for slot in CUSTOMIZE_SLOTS:
                gear[slot] = sera_display_rig.call("get_equipment_saved_selection", slot)
    else:
        gear = archive_view_sets[id]
    archive_view_equipment.show()
    if not _archive_view_fit_loadout(gear, single, id == "SERA"):
        archive_view_equipment.hide()
        archive_view_caption.text = display_name + " / MODEL UNAVAILABLE"
        return
    if single in HAND_SLOTS:
        _archive_view_face_item(id, single)
    _archive_view_frame_model(display_name)

func _archive_view_face_item(id: String, slot: String) -> void:
    # Use the actual article's visible face, not the wrist's pose in
    # CAMERA FRONT. This only reorients the external display turntable.
    var rig := archive_view_equipment
    var handler: RefCounted = rig.get("equipment_handler")
    var pieces: Array = handler.call("visible_meshes_for", slot)
    if pieces.is_empty():
        return
    var anchor := pieces.front() as Node3D
    var face := Basis.IDENTITY
    var roll := 0.0
    match id:
        "WR01", "WR02":
            # Blockbench: face +Y, handle at +Z.
            anchor = rig.get("sword_bone") as Node3D
            face = Basis(Vector3.RIGHT, Vector3.FORWARD, Vector3.UP)
            roll = 55.0
        "WL01", "WL02":
            # Standard Shield: exterior +Y, long edge on X.
            anchor = handler.get("modular_shield") as Node3D
            face = SeraRig.ModularArmor.SHIELD_BASIS
        "WR03":
            # The sleeve's inlaid face, with the article still sheathed.
            for piece: MeshInstance3D in pieces:
                if piece.get_meta("wr03_part", "") == "Scabbard":
                    anchor = piece
                    break
            face = Basis(Vector3.RIGHT, Vector3.FORWARD, Vector3.UP)
            roll = 45.0
        "WR04", "WR06", "WR07", "WL03", "WL04", "WL05", "WL06", "WL07", "WL08", "WL09", "WL10", "WL11", "WL12", "WL13", "WL14", "WL15":
            # The AMB originals use +Y up and +Z across the inlay.
            face = Basis.IDENTITY
        "WR08", "WR09", "WR10", "WR11", "WR12", "WR13", "WR14", "WR16", "WR17", "WR28", "WR29", "WR30", "WR31", "WR32", "WR33", "WR34", "WR35", "WR36", "WR37", "WR38", "WR39", "WR40":
            # WR04 axes, turned so the axe head, the lance point or the sword tip stands above the grip.
            roll = 180.0
        "WR05", "WR15", "WR41", "WR42", "WR43":
            # Sides face along X. The long axis of this source is +Z.
            face = Basis(Vector3.BACK, Vector3.UP, Vector3.LEFT)
            roll = 45.0
        "WR18", "WR19", "WR20", "WR21", "WR22", "WR23", "WR24", "WR25", "WR26", "WR27":
            # 左右1組を、手の甲を手前にして並べる。
            (rig.get("claw_arms") as RefCounted).call("present_pair", archive_view_center.global_transform)
            return
        _:
            return
    if not is_instance_valid(anchor):
        return
    var mount := archive_view_center.global_basis.inverse() * anchor.global_basis
    archive_view_center.basis = Basis(Vector3.BACK, deg_to_rad(roll)) * (mount.orthonormalized() * face).inverse()

func _archive_view_fit_loadout(gear: Dictionary, single: String, current: bool) -> bool:
    var rig := archive_view_equipment
    var handler: RefCounted = rig.get("equipment_handler")
    if handler == null or not bool(rig.get("equipment_display_ready")):
        return false
    # Do not enter the authoring preview's candidate path: its shoulder/
    # waist defaults replace R24's approved offsets. No persistent equips.
    for slot in CUSTOMIZE_SLOTS:
        var wanted := str(gear.get(slot, PrototypeCatalog.default_rig_set(slot)))
        if not handler.call("select_part", slot, wanted, false):
            return false
    var head := str(handler.call("current_for", "head"))
    rig.call("apply_armor_bind", "head", SeraRig.ModularArmor.is_modular(head), head)
    if not _apply_nexus_pose(rig):
        return false
    # Same NEXUS display keys as the stand, without assigning the room's
    # display rig or borrowing its transform, equipment or weapon rack.
    var legs := str(handler.call("current_for", "legs"))
    var pose_id := "WHT" if legs in ["D02", "VSP", NeonArmor.SET] else legs
    if not NexusExhibitPose.LEGS.has(pose_id):
        return false
    var leg_keys: Dictionary = NexusExhibitPose.LEGS[pose_id]["rotations"]
    var vespa: bool = handler.call("current_for", "arms") == HandRules.VESPA_ARMS
    handler.call("restore_r24_pose_offsets")
    for bone: Node3D in (rig.get("bones") as Dictionary).values():
        var key := str(bone.name)
        if leg_keys.has(key):
            bone.quaternion = leg_keys[key]
        elif vespa and VespaPose.EXHIBIT.has(key):
            bone.quaternion = VespaPose.EXHIBIT[key]
        elif NexusExhibitPose.UPPER.has(key):
            bone.quaternion = NexusExhibitPose.UPPER[key]
    var hands_free := not current and single not in HAND_SLOTS
    if not hands_free and HandRules.holds_with_body(str(handler.call("current_for", "weapon_r"))):
        rig.call("present_heavy_exhibit")
    handler.call("refresh_r24_motion", hands_free)
    _seat_nexus_neck(rig, handler)
    if legs == NeonArmor.SET:
        NeonArmor.level_exhibit_soles(rig)
    if current:
        EquipmentPaint.apply_to_rig(rig)
        return true
    # The catalogue shows the issued pieces only. Do not populate an
    # unregistered slot with a borrowed shield, weapon or booster.
    var available: Dictionary = handler.get("available")
    for slot in CUSTOMIZE_SLOTS:
        var key := str(handler.call("current_for", slot))
        for piece: MeshInstance3D in available.get(key, {}).get(slot, []):
            if not gear.has(slot) or (not single.is_empty() and single != slot):
                piece.hide()
            elif piece.visible:
                EquipmentPaint._apply_mesh(rig, slot, key, piece, {})
                if key == NeonArmor.SET:
                    NeonArmor.refresh_coat(piece)
    if not single.is_empty():
        for mount: Node3D in handler.get("integrated_thrusters").get("mounts"):
            mount.hide()
    return true

func _archive_view_frame_model(display_name: String) -> void:
    var edges: Node = archive_view_model.get_node_or_null("ViewEdges")
    if not is_instance_valid(edges):
        edges = SeraViewEdges.new()
        edges.name = "ViewEdges"
        archive_view_model.add_child(edges)
    # Keep the common compositor, role classification and graphics switches.
    # Freeze model animation only; the viewport-owned ink continues to sync.
    archive_view_model.process_mode = Node.PROCESS_MODE_DISABLED
    var bounds: Dictionary = {"pieces":[]}
    _archive_view_collect_bounds(archive_view_model, bounds)
    if not bounds.has("box"):
        archive_view_caption.text = display_name + " / MODEL UNAVAILABLE"
        return
    var box: AABB = bounds["box"]
    # Fit the camera, not the model: native light ranges and authored
    # metre-mapped surfaces must retain their original physical scale.
    archive_view_center.position = -box.get_center()
    archive_view_center.scale = Vector3.ONE
    var extent: float = maxf(0.001, box.size.length())
    archive_view_span = box.size
    # A front-only fit clips R5's outer feet and the reclaimer's claw at
    # oblique angles. Measure once, per visible piece, not on every drag.
    # The radius is invariant under orbit, so the lens never pumps.
    var radius_squared := 0.0
    for piece: AABB in bounds["pieces"]:
        var farthest := (piece.get_center() - box.get_center()).abs() + piece.size * 0.5
        radius_squared = maxf(radius_squared, farthest.length_squared())
    archive_view_diameter = 2.06 * sqrt(radius_squared)
    archive_view_camera.position.z = maxf(8.0, extent * 5.0)
    archive_view_camera.far = maxf(50.0, archive_view_camera.position.z + extent * 5.0)
    _archive_view_reset_view()
    archive_view_caption.text = display_name

func _archive_view_new_model(path: String) -> Node3D:
    var resource: Script = load(path) as Script
    if resource == null or not resource.can_instantiate():
        push_warning("ARCHIVE model script unavailable: " + path)
        return null
    return resource.new() as Node3D

func _archive_view_collect_bounds(node: Node, data: Dictionary) -> void:
    if node is Node3D and not (node as Node3D).is_visible_in_tree():
        return
    if node is VisualInstance3D and (node is MeshInstance3D or node is MultiMeshInstance3D):
        var visual := node as VisualInstance3D
        # Exclude non-model overlays and use actual MultiMesh transforms
        # rather than the BASE animation's deliberately inflated culling AABB.
        if bool(visual.get_meta("FX_NO_OUTLINE", false)) or bool(visual.get_meta("sera_skip_common_id_outline", false)):
            return
        var local_box: AABB = visual.get_aabb()
        if visual is MultiMeshInstance3D:
            var multi: MultiMesh = (visual as MultiMeshInstance3D).multimesh
            if multi != null and multi.mesh != null and multi.instance_count > 0:
                var unit: AABB = multi.mesh.get_aabb()
                local_box = multi.get_instance_transform(0) * unit
                for i in range(1, multi.instance_count):
                    local_box = local_box.merge(multi.get_instance_transform(i) * unit)
        if local_box.size.length_squared() > 0.000001:
            var box: AABB = archive_view_orbit.global_transform.affine_inverse() * visual.global_transform * local_box
            data["box"] = (data["box"] as AABB).merge(box) if data.has("box") else box
            data["pieces"].append(box)
    for child in node.get_children():
        _archive_view_collect_bounds(child,data)

func _archive_view_reset_view() -> void:
    # Camera looks from +Z, Y up. BASE doors and the live R5 EyePivot
    # face +Z. SERA visor, CRATE sensor after its wrapper and reclaimer
    # IntakeLock/rollers face -Z. Do not change any asset's bind frame.
    # Detached booster packs present the exposed nozzle side, not the
    # concealed docking plate. Mounted packs keep their original bind.
    var slot := str(PrototypeCatalog.spec(archive_view_selected)["slot"]) if archive_view_category == 1 and not archive_view_selected.is_empty() else ""
    var outward := slot == "booster" or slot in HAND_SLOTS
    archive_view_yaw = 0.0 if archive_view_category == 2 or archive_view_selected == "BITTARAN" or outward else PI
    archive_view_pitch = 0.0
    archive_view_zoom = 1.0
    archive_view_pan = Vector2.ZERO
    _archive_view_apply_transform()

func _archive_view_apply_transform() -> void:
    if not is_instance_valid(archive_view_camera) or not is_instance_valid(archive_view_orbit):
        return
    archive_view_orbit.basis = Basis.from_euler(
        Vector3(archive_view_pitch, archive_view_yaw, 0), EULER_ORDER_XYZ)
    archive_view_orbit.position = Vector3(archive_view_pan.x,archive_view_pan.y,0)
    var aspect: float = archive_view_host.size.x/maxf(1.0,archive_view_host.size.y)
    archive_view_fit_size = maxf(archive_view_span.y,
        maxf(archive_view_span.x, archive_view_span.z) / maxf(0.2,aspect)) * 1.19
    archive_view_fit_size = maxf(archive_view_fit_size, archive_view_diameter / clampf(aspect,0.2,1.0))
    archive_view_camera.size = maxf(0.02, archive_view_fit_size / archive_view_zoom)
    var grid := archive_view_camera.get_node_or_null("ArchivePartGrid") as MeshInstance3D
    if grid != null:
        grid.position.z = -archive_view_camera.far * 0.8
        grid.scale = Vector3(archive_view_camera.size * aspect, archive_view_camera.size, 1.0)

func _archive_view_contains(control: Control, point: Vector2) -> bool:
    if not is_instance_valid(control) or not control.is_visible_in_tree():
        return false
    var local: Vector2 = control.get_global_transform_with_canvas().affine_inverse() * point
    return Rect2(Vector2.ZERO, control.size).has_point(local)

func _archive_view_touch(id: int, pressed: bool, point: Vector2) -> void:
    if pressed:
        if _archive_view_contains(archive_view_host, point):
            var reset: Panel = archive_view_buttons["reset"]
            if _archive_view_contains(reset, point):
                archive_view_press_controls[id] = "reset"
            else:
                archive_view_fingers[id] = point
        else:
            var hit := ""
            for key in archive_view_buttons:
                var p: Panel = archive_view_buttons[key]
                if _archive_view_contains(p, point):
                    hit = str(key)
                    break
            if hit.is_empty() and not _archive_view_contains(archive_model_viewer, point):
                hit = "outside"
            archive_view_press_controls[id] = hit
    elif archive_view_fingers.has(id):
        archive_view_fingers.erase(id)
    elif archive_view_press_controls.has(id):
        var hit: String = archive_view_press_controls[id]
        archive_view_press_controls.erase(id)
        if hit == "outside" and not _archive_view_contains(archive_model_viewer, point):
            _close_archive_model_viewer()
        elif archive_view_buttons.has(hit) and _archive_view_contains(archive_view_buttons[hit] as Panel, point):
            _archive_view_activate(hit)

func _archive_view_activate(id: String) -> void:
    if id == "back":
        _close_archive_model_viewer()
    elif id == "reset":
        _archive_view_reset_view()
    elif id.begins_with("cat"):
        _archive_view_set_category(int(id.substr(3)))
    elif id.begins_with("row"):
        _archive_view_select(archive_view_page*ARCHIVE_VIEW_ROWS+int(id.substr(3)))
    elif id == "prev" or id == "next":
        archive_view_page = clampi(archive_view_page + (-1 if id == "prev" else 1),0,maxi(0,ceili(float(archive_view_entries.size())/ARCHIVE_VIEW_ROWS)-1))
        _archive_view_refresh_rows()

func _archive_view_drag(id: int, point: Vector2) -> void:
    if not archive_view_fingers.has(id):
        return
    var old: Vector2 = archive_view_fingers[id]
    var before: Array = archive_view_fingers.values()
    archive_view_fingers[id] = point
    if archive_view_fingers.size() == 1:
        var delta: Vector2 = point-old
        archive_view_yaw = wrapf(archive_view_yaw+delta.x*0.008,-PI,PI)
        archive_view_pitch = clampf(archive_view_pitch+delta.y*0.008,-1.48,1.48)
    elif archive_view_fingers.size() == 2:
        var after: Array = archive_view_fingers.values()
        var a: Vector2 = before[0]
        var b: Vector2 = before[1]
        var c: Vector2 = after[0]
        var d: Vector2 = after[1]
        var move: Vector2 = (c+d-a-b)*0.5
        archive_view_pan += Vector2(move.x,-move.y)*archive_view_fit_size/maxf(1.0,archive_view_host.size.y)/archive_view_zoom
        var limit: float = archive_view_fit_size * 0.72
        archive_view_pan = archive_view_pan.clamp(Vector2(-limit,-limit),Vector2(limit,limit))
        if a.distance_to(b)>12 and c.distance_to(d)>12:
            archive_view_zoom = clampf(archive_view_zoom*c.distance_to(d)/a.distance_to(b),0.35,4.0)
    _archive_view_apply_transform()

func _archive_view_route_input(event: InputEvent) -> bool:
    if not is_instance_valid(archive_model_viewer) or not archive_model_viewer.visible:
        return false
    if event.is_action_pressed("ui_cancel") or (event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_BACK,KEY_ESCAPE]):
        _close_archive_model_viewer()
        return true
    if event is InputEventScreenTouch:
        _archive_view_touch(event.index,event.pressed,event.position)
    elif event is InputEventScreenDrag:
        _archive_view_drag(event.index,event.position)
    elif event is InputEventMouseButton:
        if event.button_index == MOUSE_BUTTON_LEFT:
            _archive_view_touch(-10,event.pressed,event.position)
        elif event.pressed and _archive_view_contains(archive_view_host, event.position) and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
            var factor: float = 1.1 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0/1.1
            archive_view_zoom = clampf(archive_view_zoom*factor,0.35,4.0)
            _archive_view_apply_transform()
    elif event is InputEventMouseMotion:
        _archive_view_drag(-10,event.position)
    else:
        return false
    return true

func _archive_duration(raw_seconds: float) -> String:
    var seconds: int = maxi(0, int(raw_seconds))
    return "%02d:%02d:%02d" % [
        int(seconds / 3600.0), int(seconds / 60.0) % 60, seconds % 60]

func _refresh_archive_records() -> void:
    if archive_record_body == null:
        return
    for i in range(archive_record_tabs.size()):
        (archive_record_tabs[i]["panel"] as Panel).add_theme_stylebox_override(
            "panel", LaboSkin.terminal_segment_style(
                "selected" if i == archive_record_tab else "normal"))
    if SeraSave.active_slot == 0:
        archive_record_body.text = (
            "NO ACTIVE DATA\n\nCreate or load a save in SYSTEM to record "
            + "training and combat statistics.\n\n"
            + "Story and mission progression is not available yet.")
        return
    var data: Dictionary = SeraSave.get_active_data()
    var stats: Dictionary = SeraSave.get_active_stats()
    var active: String = "SLOT %02d" % SeraSave.active_slot
    match ARCHIVE_TABS[archive_record_tab]:
        "SUMMARY":
            archive_record_body.text = (
                "SESSION OVERVIEW  /  " + active + "\n\n"
                + "TOTAL PLAY TIME\n" + _archive_duration(
                    float(data.get("play_seconds", 0.0))) + "\n\n"
                + "TRAINING TIME\n" + _archive_duration(
                    float(data.get("training_seconds", 0.0))) + "\n\n"
                + "TRAINING TARGETS DEFEATED  /  %d\n" % int(
                    stats.get("target_destroys", 0))
                + "LAST AREA  /  " + str(data.get("last_location", "NEXUS"))
                + "\n\nRecords are saved via SYSTEM > SAVE.")
        "COMBAT":
            archive_record_body.text = (
                "TRAINING COMBAT  /  " + active + "\n\n"
                + "TARGET DESTROYS  /  %d\n" % int(stats.get("target_destroys", 0))
                + "MELEE HITS  /  %d\n" % int(stats.get("melee_hits", 0))
                + "BASH HITS  /  %d\n" % int(stats.get("bash_hits", 0))
                + "DAMAGE DEALT  /  %d\n" % int(stats.get("damage_dealt", 0))
                + "GUARDED IMPACTS  /  %d\n" % int(stats.get("guarded_hits", 0))
                + "UNGUARDED HITS  /  %d\n\n" % int(stats.get("received_hits", 0))
                + "Target destroys are training dummies, not enemy kills.")
        "PROGRESS":
            var visited: String = "VISITED" if bool(
                data.get("training_visited", false)) else "NOT VISITED"
            archive_record_body.text = (
                "GAME PROGRESS  /  " + active + "\n\n"
                + "TRAINING ROOM  /  " + visited + "\n\n"
                + "STORY CHAPTERS  /  NOT IMPLEMENTED\n\n"
                + "MISSIONS CLEARED  /  NOT IMPLEMENTED\n\n"
                + "TUTORIAL  /  NOT IMPLEMENTED\n\n"
                + "Additional progress will appear when those systems exist.")
        "PROFILE":
            var gear: Dictionary = SeraSave.get_working_equipment()
            archive_record_body.text = (
                "PROFILE  /  " + active + "\n\n"
                + "CREATED  /  " + str(data.get("created_at", "-")) + "\n"
                + "LAST SAVED  /  " + str(data.get("updated_at", "-")) + "\n\n"
                + "EQUIPMENT SETS (CURRENT)\n"
                + "HEAD %s   TORSO %s   LEGS %s\n" % [
                    str(gear.get("head", PrototypeCatalog.default_rig_set("head"))),
                    str(gear.get("torso", PrototypeCatalog.default_rig_set("torso"))),
                    str(gear.get("legs", PrototypeCatalog.default_rig_set("legs")))]
                + "ARMS %s   R-WPN %s   L-WPN %s\n\n" % [
                    str(gear.get("arms", PrototypeCatalog.default_rig_set("arms"))),
                    str(gear.get("weapon_r", PrototypeCatalog.default_rig_set("weapon_r"))),
                    str(gear.get("weapon_l", PrototypeCatalog.default_rig_set("weapon_l")))]
                + "Save changes through SYSTEM.")

func _tap_archive_record(point: Vector2) -> void:
    if _archive_model_hit(point):
        _request_archive_model_viewer()
        return
    var local: Vector2 = point - focus_panel.position
    for i in range(archive_record_tabs.size()):
        var panel: Panel = archive_record_tabs[i]["panel"]
        if Rect2(panel.position, panel.size).has_point(local):
            if ARCHIVE_TABS[i] == "MODEL":
                _request_archive_model_viewer()
                return
            archive_record_tab = i
            _refresh_archive_records()
            return

# NEXUS reuses the exact LABO visual resources, but only dynamic save/confirm
# controls duplicate StyleBoxFlat before mutation. Shared caches remain immutable.
func _menu_style() -> StyleBoxFlat:
    return LaboSkin.terminal_segment_style("normal").duplicate(true) as StyleBoxFlat

func _menu_body_style() -> StyleBoxFlat:
    var style: StyleBoxFlat = LaboSkin.style("card").duplicate(true) as StyleBoxFlat
    style.bg_color = Color("#101f2b")
    style.border_color = Color("#345767")
    style.set_corner_radius_all(4)
    style.set_border_width_all(1)
    return style

func _menu_header_style() -> StyleBoxFlat:
    var style: StyleBoxFlat = LaboSkin.terminal_segment_style("selected").duplicate(true) as StyleBoxFlat
    style.bg_color = Color("#193744")
    style.border_color = Color("#6099a8")
    style.border_width_bottom = 2
    return style

func _action_style() -> StyleBoxFlat:
    var style: StyleBoxFlat = LaboSkin.terminal_segment_style("selected").duplicate(true) as StyleBoxFlat
    style.bg_color = Color("#22515d")
    style.border_color = Color("#83d7dd")
    style.border_width_bottom = 3
    return style


func _skin_label(label: Label, font: Font, text_size: int, color: Color) -> void:
    label.add_theme_font_override("font", font)
    label.add_theme_font_size_override("font_size", text_size)
    label.add_theme_color_override("font_color", color)


## LABO typography is cached and bundled for Android; no SystemFont requests.
## All five NEXUS destinations share the same label hierarchy.
func _apply_labo_typography() -> void:
    var display: Font = LaboSkin.tracked_display_font()
    var stats: Font = LaboSkin.stats_font()
    var ui: Font = LaboSkin.ui_font()
    var equipment: Font = LaboSkin.equipment_font()
    var accent: Color = Color("#d7e6ed")
    var secondary: Color = Color("#b7cbd6")
    _skin_label(focus_title, display, 24, accent)
    LaboSkin.attach_name_underline(focus_title)
    _skin_label(customize_equipment_header, display, 21, accent)
    _skin_label(back_arrow, display, 32, accent)
    _skin_label(explore_label, display, 20, accent)
    _skin_label(action_label, display, 22, Color("#e1f1f2"))
    _skin_label(training_heading, display, 15, secondary)
    _skin_label(training_footer, stats, 13, secondary)
    _skin_label(deployment_heading, display, 16, secondary)
    for entry in training_option_rows:
        _skin_label(entry["label"] as Label, display, 16, secondary)
        _skin_label(entry["value"] as Label, stats, 20, accent)
    for entry in deployment_rows:
        _skin_label(entry["label"] as Label, LaboSkin.title_font(), 21, accent)
        LaboSkin.attach_name_underline(entry["label"] as Label)
    for slot in CUSTOMIZE_SLOTS:
        var caption: Label = customize_equipment_rows[slot]["caption"]
        _skin_label(caption, equipment, EQUIPMENT_NAME_SIZE, accent)
        _layout_equipment_name(slot)
    for cell in customize_stat_cells:
        StatUI.style_stat_labels(
            cell["name"] as Label, cell["value"] as Label, 19, 25)
    for entry in system_slot_rows:
        _skin_label(entry["label"] as Label, stats, 16, accent)
    for entry in system_action_rows:
        _skin_label(entry["label"] as Label, display, 18, accent)
    _skin_label(system_lock_mode_label, stats, 17, accent)
    _skin_label(system_handedness_label, stats, 17, accent)
    _skin_label(system_status, ui, 15, secondary)
    _skin_label(system_fps_button_label, stats, 17, accent)
    for entry in system_graphics_tabs:
        _skin_label(entry["label"] as Label, ui, 23, accent)
    for entry in system_cel_buttons + system_resolution_buttons:
        _skin_label(entry["label"] as Label, stats, 23, accent)
    for entry in system_fps_rows:
        _skin_label(entry["label"] as Label, stats, 23, accent)
        _skin_label(entry["value"] as Label, stats, 24, accent)
    _skin_label(system_fps_back_label, display, 23, accent)
    _skin_label(system_fps_note, ui, 17, secondary)
    for entry in archive_record_tabs:
        _skin_label(entry["label"] as Label, display, 14, accent)
    _skin_label(archive_record_body, stats, 17, accent)

# CUSTOMIZE: one active status window above one large preview.
# The individual inspector retains its seven-slot column. Only the full
# body view reserves the space across both columns for the stand.
func _customize_square_menu_rect(view: Vector2) -> Rect2:
    return Rect2(Vector2(view.x * 0.035, view.y * 0.282),
        Vector2(view.x * 0.435, view.y * 0.615))


func _rack_gap(view: Vector2) -> float:
    return 16.0 * minf(view.x / 720.0, view.y / 1280.0)


func _hand_row_height(view: Vector2) -> float:
    # Five body rows and one shared hand row, with the body panel's
    # 9 + 8 padding and 5 px of spacing per body row.
    var count := BODY_SLOTS.size()
    var unit := minf(view.x / 720.0, view.y / 1280.0)
    var row_space := view.y * (1.0 - 0.282) - maxf(16.0, view.x * 0.04)
    row_space -= NexusWeaponRack.ROW_HEIGHT * unit + 2.0 * _rack_gap(view)
    return maxf(37.0, (row_space - 17.0 - 5.0 * count) / (count + 1.0))


func _weapon_area(view: Vector2) -> Rect2:
    # The hand controls occupy the former navigation strip, up to the safe margin.
    var unit := minf(view.x / 720.0, view.y / 1280.0)
    var buttons_end := view.y - maxf(16.0, view.x * 0.04)
    var height := NexusWeaponRack.ROW_HEIGHT * unit
    return Rect2(0, buttons_end - _hand_row_height(view) - _rack_gap(view) - height, view.x, height)


func _customize_tall_menu_rect(view: Vector2) -> Rect2:
    var top := view.y * 0.282
    var bottom := _weapon_area(view).position.y - _rack_gap(view) if customize_display_mode == 0 else view.y * 0.897
    # On tall displays reserve the actual projected world rack, rather than
    # moving the rack into a pixel rectangle. Keep weapon buttons at the bottom.
    if customize_display_mode == 0 and not in_transition:
        var rack_rect := _weapon_rack.projected_rect()
        if rack_rect.has_area():
            bottom = minf(bottom, rack_rect.position.y - _rack_gap(view))
    bottom = maxf(bottom, top + 17.0 + 41.0 * BODY_SLOTS.size())
    return Rect2(view.x * 0.510, top, view.x * 0.455, bottom - top)


func _customize_single_part_rect(view: Vector2) -> Rect2:
    # The dedicated 3D part SubViewport should never inherit the tall
    # full-body display rect. Keep a square aspect for consistent icon-like
    # framing and center it in the left column, beside the seven-slot menu.
    var column: Rect2 = _customize_square_menu_rect(view)
    var side: float = floorf(minf(column.size.x - 16.0,
        column.size.y - 24.0))
    side = maxf(1.0, side)
    return Rect2(column.get_center() - Vector2.ONE * (side * 0.5),
        Vector2.ONE * side)


func _customize_model_area(view: Vector2) -> Rect2:
    return _customize_square_menu_rect(view).grow(-8.0)


func _gpu_outline_diagnostics() -> Node:
    if not is_instance_valid(sera_display_rig):
        return null
    return sera_display_rig.get_node_or_null("SeraLiveMeshEdges")


func _outline_debug_style(selected: bool) -> StyleBoxFlat:
    var style := StyleBoxFlat.new()
    style.bg_color = Color("#3c6779") if selected else Color("#173442")
    style.border_color = Color("#9ccbd9") if selected else Color("#55798a")
    style.set_border_width_all(1)
    style.set_corner_radius_all(3)
    return style


func _create_outline_debug() -> void:
    outline_debug_button = Panel.new()
    outline_debug_button.name = "SeraGPUOutlineDebugToggle"
    outline_debug_button.mouse_filter = Control.MOUSE_FILTER_IGNORE
    outline_debug_button.visible = false
    outline_debug_button.add_theme_stylebox_override(
        "panel", _outline_debug_style(false))
    hud.add_child(outline_debug_button)
    outline_debug_button_text = Label.new()
    outline_debug_button_text.text = "輪郭診断"
    outline_debug_button_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    outline_debug_button_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    outline_debug_button_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
    outline_debug_button_text.add_theme_font_size_override("font_size", 15)
    outline_debug_button_text.add_theme_color_override(
        "font_color", Color("#c5e7f0"))
    outline_debug_button.add_child(outline_debug_button_text)

    outline_debug_panel = Panel.new()
    outline_debug_panel.name = "SeraGPUOutlineDiagnostics"
    outline_debug_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
    outline_debug_panel.visible = false
    outline_debug_panel.z_index = 90
    var background := StyleBoxFlat.new()
    background.bg_color = Color("#0d2330")
    background.border_color = Color("#55798a")
    background.set_border_width_all(2)
    outline_debug_panel.add_theme_stylebox_override("panel", background)
    hud.add_child(outline_debug_panel)

    var heading := Label.new()
    heading.name = "GPUEdgeDiagnosticsHeading"
    heading.text = "GPU 輪郭診断  |  NEXUS全身"
    heading.position = Vector2(10.0, 6.0)
    heading.size = Vector2(286.0, 26.0)
    heading.mouse_filter = Control.MOUSE_FILTER_IGNORE
    heading.add_theme_font_size_override("font_size", 14)
    heading.add_theme_color_override("font_color", Color("#d8f2f9"))
    outline_debug_panel.add_child(heading)
    # Diagnostic modes are selected by a compact touch grid; no mouse emulation.
    # The cells never intercept drags outside the diagnostic panel.
    for i in range(OUTLINE_DIAGNOSTIC_MODES.size()):
        var item := Panel.new()
        item.name = "GPUEdgeMode%d" % i
        item.mouse_filter = Control.MOUSE_FILTER_IGNORE
        item.position = Vector2(8.0 + float(i % 3) * 98.0,
            37.0 + float(int(i / 3)) * 44.0)
        item.size = Vector2(93.0, 37.0)
        item.add_theme_stylebox_override(
            "panel", _outline_debug_style(i == 0))
        outline_debug_panel.add_child(item)
        outline_debug_mode_buttons.append(item)
        var text_label := Label.new()
        text_label.text = OUTLINE_DIAGNOSTIC_MODES[i]
        text_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
        text_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
        text_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
        text_label.size = item.size
        text_label.add_theme_font_size_override("font_size", 12)
        text_label.add_theme_color_override(
            "font_color", Color("#d6f3fb"))
        item.add_child(text_label)
        outline_debug_mode_labels.append(text_label)

    outline_debug_stats = Label.new()
    outline_debug_stats.name = "GPUEdgeGeometryCounts"
    outline_debug_stats.position = Vector2(10.0, 349.0)
    outline_debug_stats.size = Vector2(286.0, 137.0)
    outline_debug_stats.text = "GPU 輪郭メッシュの準備状態を確認中"
    outline_debug_stats.mouse_filter = Control.MOUSE_FILTER_IGNORE
    outline_debug_stats.add_theme_font_size_override("font_size", 13)
    outline_debug_stats.add_theme_color_override(
        "font_color", Color("#d6f3fb"))
    outline_debug_panel.add_child(outline_debug_stats)

    outline_debug_hint = Label.new()
    outline_debug_hint.name = "GPUEdgeDiagnosticsHelp"
    outline_debug_hint.position = Vector2(10.0, 493.0)
    outline_debug_hint.size = Vector2(286.0, 60.0)
    outline_debug_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    outline_debug_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
    outline_debug_hint.add_theme_font_size_override("font_size", 11)
    outline_debug_hint.add_theme_color_override(
        "font_color", Color("#a4d5e4"))
    outline_debug_hint.text = OUTLINE_DIAGNOSTIC_EXPLAINS[0]
    outline_debug_panel.add_child(outline_debug_hint)


func _layout_outline_debug(view: Vector2) -> void:
    if outline_debug_button == null:
        return
    var x: float = 26.0
    var y: float = maxf(313.0, view.y * 0.208)
    outline_debug_button.position = Vector2(x, y)
    outline_debug_button.size = Vector2(100.0, 34.0)
    outline_debug_button_text.position = Vector2.ZERO
    outline_debug_button_text.size = outline_debug_button.size
    # Put the opaque diagnostics above the RIGHT equipment menu, not on
    # top of SERA at left. The model stays visible for rotation/screenshots.
    var panel_width: float = minf(307.0, view.x - 2.0 * x)
    var panel_x: float = view.x - x - panel_width
    var panel_y: float = minf(view.y - 565.0,
        maxf(190.0, view.y * 0.21))
    outline_debug_panel.position = Vector2(panel_x, panel_y)
    outline_debug_panel.size = Vector2(panel_width, 560.0)


func _set_gpu_outline_debug_mode(mode: int) -> void:
    outline_debug_mode = clampi(mode, 0,
        OUTLINE_DIAGNOSTIC_MODES.size() - 1)
    var live: Node = _gpu_outline_diagnostics()
    if live != null:
        live.call("set_diagnostic_mode", outline_debug_mode)
    if is_instance_valid(sera_display_rig):
        var stencil: Node = sera_display_rig.get_node_or_null(
            "SeraStencilHull")
        if stencil != null:
            stencil.call("set_diagnostic_mode", outline_debug_mode)
    if is_instance_valid(sera_display_rig):
        var depth_hull: Node = sera_display_rig.get_node_or_null(
            "SeraDepthHullOutline")
        if depth_hull != null:
            depth_hull.call("set_diagnostic_mode", 2 if outline_debug_mode == 0 else outline_debug_mode)
    for i in range(outline_debug_mode_buttons.size()):
        var button: Panel = outline_debug_mode_buttons[i]
        button.add_theme_stylebox_override(
            "panel", _outline_debug_style(i == outline_debug_mode))
    if is_instance_valid(outline_debug_hint):
        outline_debug_hint.text = OUTLINE_DIAGNOSTIC_EXPLAINS[
            outline_debug_mode]
    outline_debug_elapsed = 0.0


func _hide_outline_debug() -> void:
    outline_debug_enabled = false
    _set_gpu_outline_debug_mode(0)
    if is_instance_valid(outline_debug_panel):
        outline_debug_panel.visible = false


func _handle_outline_debug_input(event: InputEvent) -> bool:
    if focused_target != "CUSTOMIZE" or outline_debug_button == null or (
            not outline_debug_button.visible):
        return false
    var at: Vector2 = Vector2.ZERO
    var released: bool = false
    if event is InputEventScreenTouch:
        at = event.position
        released = not event.pressed
    elif event is InputEventMouseButton and (
            event.button_index == MOUSE_BUTTON_LEFT):
        at = event.position
        released = not event.pressed
    else:
        return false
    if Rect2(outline_debug_button.position,
            outline_debug_button.size).has_point(at):
        if not released:
            outline_debug_enabled = not outline_debug_enabled
            outline_debug_panel.visible = outline_debug_enabled
            _set_gpu_outline_debug_mode(0)
            if outline_debug_enabled:
                _refresh_outline_debug(0.0)
        return true
    if outline_debug_enabled and Rect2(outline_debug_panel.position,
            outline_debug_panel.size).has_point(at):
        if not released:
            var local: Vector2 = at - outline_debug_panel.position
            for i in range(outline_debug_mode_buttons.size()):
                var button: Panel = outline_debug_mode_buttons[i]
                if Rect2(button.position, button.size).has_point(local):
                    _set_gpu_outline_debug_mode(i)
                    _refresh_outline_debug(0.0)
                    break
        return true
    return false


func _refresh_outline_debug(delta: float) -> void:
    if not outline_debug_enabled or not is_instance_valid(
            outline_debug_stats):
        return
    outline_debug_elapsed -= delta
    if outline_debug_elapsed > 0.0:
        return
    outline_debug_elapsed = 0.45
    var live: Node = _gpu_outline_diagnostics()
    var old_data: Dictionary = (
        live.call("get_diagnostic_snapshot") if live != null else {})
    var compositor: Node = get_viewport().get_node_or_null(
        "SeraIDOutlineLayer/SeraIDOutlineControl")
    var id_data: Dictionary = (
        compositor.call("get_outline_metrics") if compositor != null else {})
    var id_size: Vector2i = id_data.get("id_target_size", Vector2i.ZERO)
    var hull_data: Dictionary = {}
    if is_instance_valid(sera_display_rig):
        var depth_hull: Node = sera_display_rig.get_node_or_null(
            "SeraDepthHullOutline")
        if depth_hull != null:
            hull_data = depth_hull.call("get_outline_snapshot")
    # Diagnostic values show the actual production renderer first.
    # The old hull/ribbons are opt-in comparisons, not missing production ink.
    outline_debug_stats.text = (
        "本番 可視ID: %s / 材質: %s\n"
        + "ID複製: %d  解像度: %d×%d\n"
        + "更新要求: %d  ID衝突: %s\n"
        + "登録ルート: %d / 設定: %s\n"
        + "旧ハル(診断): %d / 候補: %d\n"
        + "旧エッジ(診断): %d / 欠落: %d\n"
        + "モード: %d"
    ) % [
        "ON" if bool(id_data.get("overlay_visible", false)) else "OFF",
        "OK" if bool(id_data.get("ink_shader_bound", false)) else "未接続",
        int(id_data.get("id_copies", 0)), id_size.x, id_size.y,
        int(id_data.get("redraw_requests", 0)),
        "注意" if bool(id_data.get("palette_collision_possible", false)) else "なし",
        int(id_data.get("roots", 0)),
        "ON" if GraphicsSettings.get_enabled("character_outline") else "OFF",
        int(hull_data.get("hulls", 0)),
        int(hull_data.get("candidates", 0)),
        int(old_data.get("edge_draws", 0)),
        int(old_data.get("missing_draws", 0)),
        outline_debug_mode
    ]

func _layout_hud() -> void:
    _layout_nexus_diag()
    if is_instance_valid(equipment_paint_ui) and focused_target != "CUSTOMIZE":
        equipment_paint_ui.hide()
    if hud == null:
        return
    _sync_placement_launchers()
    # Recover from missing layout information before touching any menus.
    var view := hud.size
    if view.x <= 1.0 or view.y <= 1.0:
        hud.size = get_viewport().get_visible_rect().size
        view = hud.size
    if explore_panel != null and explore_label != null:
        var nav_margin: float = maxf(16.0, view.x * 0.04)
        explore_panel.position = Vector2(nav_margin, view.y - nav_margin - 66.0)
        explore_panel.size = Vector2(minf(190.0, view.x * 0.43), 66.0)
        explore_label.position = Vector2.ZERO
        explore_label.size = explore_panel.size
        explore_panel.visible = focused_target != "CUSTOMIZE"
    if back_panel == null or focus_panel == null:
        return
    var margin := maxf(16.0, view.x * 0.04)
    _layout_nexus_ambience(view)
    _layout_outline_debug(view)
    # Dedicated raw-touch hit area: GUI mouse emulation remains off.
    explore_panel.position = Vector2(margin, view.y - margin - 66.0)
    explore_panel.size = Vector2(minf(190.0, view.x * 0.43), 66.0)
    explore_label.position = Vector2.ZERO
    explore_label.size = explore_panel.size
    explore_panel.visible = focused_target != "CUSTOMIZE"
    # Share the same visible control and input rectangle in both preview modes.
    if focused_target == "CUSTOMIZE":
        back_panel.position = _customize_square_menu_rect(view).position
        back_panel.size = Vector2(72, 72)
    else:
        back_panel.position = Vector2(view.x - margin - 62.0, view.y - margin - 62.0)
        back_panel.size = Vector2(62.0, 62.0)
    back_arrow.position = Vector2.ZERO
    back_arrow.size = back_panel.size
    var panel_placement: Vector2 = PANEL_LAYOUTS.get(focused_target,
        Vector2(0.045, 0.390))
    focus_panel.position = Vector2(view.x * panel_placement.x, view.y * 0.225)
    focus_panel.size = Vector2(view.x * panel_placement.y,
        view.y * (0.61 if focused_target == "DATA ARCHIVE" else 0.535))
    if focused_target == "DATA ARCHIVE":
        focus_panel.position.y = view.y * 0.17
    # Keep the physical console models visible below their menus. Use the
    # existing opposite-side alignment, a shared top margin and content-sized
    # panels instead of tall empty rectangles. The gate itself may be covered.
    if focused_target in ["TRAINING", "SYSTEM", "DEPLOYMENT"]:
        focus_panel.position.y = maxf(margin, view.y * 0.055)
        var menu_header_height: float = minf(60.0, view.y * 0.068)
        var menu_height: float = 430.0
        if focused_target == "SYSTEM":
            menu_height = 560.0
            if system_fps_options_open:
                # Dedicated graphics page: wide touch targets without shrinking
                # other NEXUS destination or save-slot menus.
                focus_panel.position.x = margin
                focus_panel.size.x = view.x - margin * 2.0
                menu_height = 950.0
        elif focused_target == "DEPLOYMENT":
            menu_height = menu_header_height + 72.0 + 90.0 * float(deployment_rows.size())
        focus_panel.size.y = minf(menu_height,
            view.y - focus_panel.position.y - margin - 82.0)
    _layout_customize_mode_tabs()
    if focused_target == "CUSTOMIZE":
        var square: Rect2 = _customize_square_menu_rect(view)
        var tall: Rect2 = _customize_tall_menu_rect(view)
        var part_square: Rect2 = _customize_single_part_rect(view)
        var preview_rect: Rect2 = (
            part_square if customize_display_mode == 1 else square)
        focus_panel.position = preview_rect.position
        focus_panel.size = preview_rect.size
        customize_right_panel.position = tall.position
        customize_right_panel.size = tall.size
        if is_instance_valid(equipment_paint_ui) and equipment_paint_ui.visible:
            equipment_paint_ui.position = tall.position
            equipment_paint_ui.size = tall.size
        customize_right_header.position = Vector2.ZERO
        customize_right_header.size = Vector2.ZERO
        customize_right_header.visible = false
        _layout_equipment_controls()
        _layout_customization_part_picker()
        focus_panel.visible = customize_display_mode == 1 and not in_transition
        if customize_fullbody_preview_frame != null:
            customize_fullbody_preview_frame.position = square.position
            customize_fullbody_preview_frame.size = square.size
            customize_fullbody_preview_frame.visible = (
                CUSTOMIZE_SPECIAL_PRESENTATION_ENABLED
                and customize_display_mode == 0 and not in_transition)
    elif customize_fullbody_preview_frame != null:
        customize_fullbody_preview_frame.visible = false
    # The opaque top stripe belongs to the focus panel; rest stays blue/clear.
    focus_header.position = Vector2.ZERO
    focus_header.size = Vector2(focus_panel.size.x,
        0.0 if focused_target == "CUSTOMIZE" else
        minf(60.0, view.y * 0.068))
    focus_header.visible = focused_target != "CUSTOMIZE"
    focus_title.position = Vector2(16.0, 0.0)
    focus_title.size = Vector2(focus_header.size.x - 32.0, focus_header.size.y)
    _layout_customization_stats()
    _layout_customization_part_stats()
    _layout_single_part_preview()
    action_panel.position = Vector2(16.0, focus_panel.size.y - 84.0)
    action_panel.size = Vector2(focus_panel.size.x - 32.0, 60.0)
    action_label.position = Vector2.ZERO
    action_label.size = action_panel.size
    _layout_training_controls()
    _layout_deployment_controls()
    _layout_system_controls()
    _layout_archive_records()
    _update_projected_silhouettes()
    if customize_preview_active:
        _update_customization_glow()

# A single camera-facing semi-transparent 3D quad remains behind SERA.
# Depth testing preserves the visible character; the color and grid are uniform
# over the portrait screen, without a blue-white halo or character-dependent UVs.
func _create_customization_glow() -> void:
    var quad := QuadMesh.new()
    quad.size = Vector2.ONE
    var material := ShaderMaterial.new()
    material.shader = CUSTOMIZE_BACKDROP_SHADER
    # This is a full-opacity ALPHA shader drawn in the transparent queue.
    # Its default priority (0) previously painted OVER the outside pixels
    # of the shared visible-ID silhouette ink (-30), leaving only the lines
    # that were on top of SERA's opaque body. Draw the portrait matte first.
    material.render_priority = RENDER_ORDER.NEXUS_CUSTOMIZE_BACKDROP
    material.set_shader_parameter("base_tint", NEXUS_PREVIEW_BACKDROP_COLOR)
    material.set_shader_parameter("grid_tint", Color("#7894a3"))
    material.set_shader_parameter("grid_strength", 0.32)
    material.set_shader_parameter("base_opacity", 1.0)
    var backdrop := MeshInstance3D.new()
    backdrop.name = "CustomizePortraitGridBackdrop"
    backdrop.mesh = quad
    backdrop.material_override = material
    backdrop.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    backdrop.visible = false
    cam.add_child(backdrop)
    customize_glow_quad = backdrop

# Full-body customization shares the battle perspective and reference FOV.
# Keep the existing entry/exit hooks, but never flatten the exhibit into
# orthographic projection: camera distance now yields real depth perspective.
func _set_customization_camera_projection(_enabled: bool) -> void:
    if cam == null:
        return
    cam.projection = Camera3D.PROJECTION_PERSPECTIVE


# Cover the portrait viewport with a dark, depth-tested blue-grey matte.
# Scale the existing backdrop to the current camera depth/FOV.
func _update_customization_glow() -> void:
    if not customize_preview_active or customize_glow_quad == null or cam == null or hud == null:
        return
    var viewport_size := hud.size
    if viewport_size.x <= 1.0 or viewport_size.y <= 1.0:
        return
    var depth: float = -customize_preview_position.z + CUSTOMIZE_GLOW_DEPTH_OFFSET
    var half_height: float = (cam.size * 0.5 if (
        cam.projection == Camera3D.PROJECTION_ORTHOGONAL) else
        depth * tan(deg_to_rad(cam.fov) * 0.5))
    var half_width: float = half_height * viewport_size.x / viewport_size.y
    customize_glow_quad.position = Vector3(0.0, 0.0, -depth)
    var quad := customize_glow_quad.mesh as QuadMesh
    quad.size = Vector2(
        2.0 * half_width * CUSTOMIZE_GLOW_SCREEN_WIDTH,
        2.0 * half_height * CUSTOMIZE_GLOW_SCREEN_HEIGHT)
    var spacing: float = maxf(12.0, CUSTOMIZE_GRID_SPACING_PIXELS)
    var material := customize_glow_quad.material_override as ShaderMaterial
    if material != null:
        material.set_shader_parameter("grid_cells", Vector2(
            viewport_size.x * CUSTOMIZE_GLOW_SCREEN_WIDTH / spacing,
            viewport_size.y * CUSTOMIZE_GLOW_SCREEN_HEIGHT / spacing))

# The SAME exhibition rig stays parented to its original display stand.
# A camera-relative transform presents it as a flat-to-screen foreground
# object while retaining the entire unchanged hangar and stage underneath.
func _apply_customization_preview_transform() -> void:
    if sera_display_rig == null or cam == null:
        return
    var basis := Basis(Vector3.UP, customize_preview_yaw) * (
        Basis(Vector3.RIGHT, customize_preview_pitch))
    basis = basis.scaled(Vector3.ONE * customize_preview_scale)
    # Hold Chest/Torso/Waist in a constant camera-local position while the
    # model rotates. The authored root sits at the feet, so its transform
    # origin MUST move around this pivot; this is not a screen-space correction.
    # In the neutral front pose, the pivot term cancels exactly, preserving
    # the initial fit/scale and entrance tween endpoint from earlier builds.
    var front_basis := Basis(Vector3.UP, PI).scaled(
        Vector3.ONE * customize_preview_scale)
    var pivot_camera: Vector3 = (
        customize_preview_position + front_basis * customize_motion_torso_local)
    var pivot_origin: Vector3 = pivot_camera - basis * customize_motion_torso_local
    sera_display_rig.global_transform = cam.global_transform * Transform3D(
        basis, pivot_origin)

# The root is at the feet; the visible torso must serve as the path anchor.
# Cache its local offset before any preview transform is applied.
func _customize_torso_anchor_local() -> Vector3:
    if sera_display_rig == null:
        return Vector3.ZERO
    var bones: Dictionary = sera_display_rig.get("bones")
    var summed := Vector3.ZERO
    var count := 0
    for raw_bone in bones.values():
        var bone: Node3D = raw_bone
        if bone.name in ["Chest", "Torso", "Waist"]:
            summed += sera_display_rig.to_local(bone.global_position)
            count += 1
    if count > 0:
        return summed / float(count)
    return Vector3.ZERO

# Record a small, fixed set of body landmarks. This is cheap enough for an
# Android device: ~19 pivots, not every Blockbench polygon or effect mesh.
func _capture_customize_body_markers() -> void:
    customize_motion_body_markers.clear()
    if sera_display_rig == null:
        return
    var bones: Dictionary = sera_display_rig.get("bones")
    var body_names: Array[String] = [
        "Head", "Neck", "Chest", "Torso", "Waist",
        "Shoulder_L", "Shoulder_R", "UpperArm_L", "UpperArm_R",
        "Forearm_L", "Forearm_R", "Hand_L", "Hand_R",
        "Thigh_L", "Thigh_R", "LowerLeg_L", "LowerLeg_R",
        "Foot_L", "Foot_R"
    ]
    for raw_bone in bones.values():
        var bone: Node3D = raw_bone
        if body_names.has(bone.name):
            customize_motion_body_markers.append(
                sera_display_rig.to_local(bone.global_position))
    if customize_motion_body_markers.is_empty():
        customize_motion_body_markers.append(customize_motion_torso_local)

func _show_customization_preview() -> void:
    if customize_preview_active or cam == null or sera_display_rig == null:
        return
    if not bool(sera_display_rig.get("equipment_display_ready")):
        return
    # The same rig starts on its original exhibit stand. Calculate the fitted
    # destination on this frame, then restore its start transform before draw.
    var initial_world: Transform3D = sera_display_rig.global_transform
    customize_motion_torso_local = _customize_torso_anchor_local()
    _capture_customize_body_markers()
    customize_preview_position = Vector3(0.75, -0.20, -CUSTOMIZE_PREVIEW_DISTANCE)
    customize_preview_scale = 1.40
    customize_preview_fitted_scale = 1.40
    customize_preview_yaw = PI
    customize_preview_pitch = 0.0
    customize_preview_active = true
    _nexus_apply_practical_shading(sera_display_rig, false)
    _apply_customization_preview_transform()
    _capture_sera_silhouette(sera_display_rig)
    _fit_customization_preview()
    _capture_sera_silhouette(sera_display_rig)
    var final_world: Transform3D = sera_display_rig.global_transform
    customize_preview_final_world = final_world
    # Both endpoints use their own camera frames. A simple WORLD-space
    # straight line is not a visible screen-space path while the camera
    # retreats; it made SERA exit the view and reappear near the stand.
    var start_camera_local: Transform3D = (
        customize_transition_start_camera_pose.affine_inverse() * initial_world)
    var end_camera_local: Transform3D = (
        cam.global_transform.affine_inverse() * final_world)
    # Backdrop/grid stay camera-fixed and do not depend on model pose.
    _update_customization_glow()
    # The backdrop must NOT appear until the model actually reaches the
    # designated enlarged position. It is revealed in the Tween completion.
    customize_glow_quad.visible = false
    outline.set("hide_customize_preview_outline", true)
    sera_display_rig.global_transform = initial_world
    _capture_sera_silhouette(sera_display_rig)
    _update_projected_silhouettes()
    outline.queue_redraw()
    # Start this SERA Tween in the same tap callback as the camera Tween:
    # the target camera pose was temporarily applied for final-pose fitting.
    if customize_entrance_tween != null and customize_entrance_tween.is_valid():
        customize_entrance_tween.kill()
    _prepare_customization_motion(start_camera_local, end_camera_local,
        customize_transition_start_camera_fov, cam.fov)
    in_transition = true
    customize_entrance_tween = create_tween()
    customize_entrance_tween.pause()
    # A linear time parameter makes the 2D position travel with constant
    # velocity on its straight line. Scale/yaw ease separately below.
    customize_entrance_tween.set_trans(Tween.TRANS_LINEAR)
    customize_entrance_tween.tween_method(_apply_customization_entrance.bind(
        start_camera_local, end_camera_local,
        customize_transition_start_camera_fov, cam.fov), 0.0, 1.0,
        CUSTOMIZE_ENTRANCE_SECONDS)
    customize_entrance_tween.finished.connect(func() -> void:
        customize_entrance_tween = null
        _customization_entrance_arrived(final_world))

# Model and camera Tweens can advance in either frame order. Cache model
# progress and both endpoints so camera updates can correct the model pose.
func _prepare_customization_motion(start_local: Transform3D,
        end_local: Transform3D, from_fov: float, to_fov: float) -> void:
    customize_motion_start_local = start_local
    customize_motion_end_local = end_local
    customize_motion_start_fov = from_fov
    customize_motion_end_fov = to_fov
    customize_motion_progress = 0.0
    customize_motion_active = true

# Project the TORSO center, not the feet/root, then recover the root origin
# from the interpolated model basis so the visible torso follows one line.
func _customize_projected_ndc(point: Vector3, view_fov: float) -> Vector2:
    var depth: float = maxf(0.01, -point.z)
    var half_tan: float = tan(deg_to_rad(view_fov) * 0.5)
    var aspect: float = maxf(hud.size.x, 1.0) / maxf(hud.size.y, 1.0)
    return Vector2(
        point.x / (depth * half_tan * aspect),
        point.y / (depth * half_tan))

# Measure the projected body envelope, not just its center. The model's
# world scale and perspective depth may otherwise make it grow much larger
# mid-flight despite the center following a straight line.
func _customize_body_bounds_ndc(camera_local: Transform3D,
        view_fov: float) -> Rect2:
    var minimum := Vector2(INF, INF)
    var maximum := Vector2(-INF, -INF)
    var found := false
    for marker in customize_motion_body_markers:
        var camera_point: Vector3 = camera_local * marker
        if camera_point.z >= -0.05:
            continue
        var screen: Vector2 = _customize_projected_ndc(
            camera_point, view_fov)
        minimum = minimum.min(screen)
        maximum = maximum.max(screen)
        found = true
    if not found:
        var center := _customize_projected_ndc(
            camera_local * customize_motion_torso_local, view_fov)
        return Rect2(center - Vector2(0.005, 0.005), Vector2(0.01, 0.01))
    return Rect2(minimum, maximum - minimum)

func _customize_body_center_ndc(camera_local: Transform3D,
        view_fov: float) -> Vector2:
    return _customize_body_bounds_ndc(camera_local, view_fov).get_center()

func _apply_customization_entrance(progress: float,
        start_camera_local: Transform3D, end_camera_local: Transform3D,
        start_fov: float, end_fov: float) -> void:
    if not customize_preview_active or sera_display_rig == null or cam == null:
        return
    customize_motion_progress = progress
    # Linear screen-space center AND linear apparent width/height. A straight
    # center alone (v145) still let perspective/scaling balloon the body.
    var start_bounds: Rect2 = _customize_body_bounds_ndc(
        start_camera_local, start_fov)
    var end_bounds: Rect2 = _customize_body_bounds_ndc(
        end_camera_local, end_fov)
    var target_ndc: Vector2 = start_bounds.get_center().lerp(
        end_bounds.get_center(), progress)
    var target_size: Vector2 = start_bounds.size.lerp(
        end_bounds.size, progress)
    var start_torso: Vector3 = start_camera_local * customize_motion_torso_local
    var end_torso: Vector3 = end_camera_local * customize_motion_torso_local
    var depth: float = lerpf(-start_torso.z, -end_torso.z, progress)
    var half_tan: float = tan(deg_to_rad(cam.fov) * 0.5)
    var aspect: float = maxf(hud.size.x, 1.0) / maxf(hud.size.y, 1.0)
    # The pose still eases, but projected size follows a predictable envelope.
    var pose_progress: float = progress * progress * (3.0 - 2.0 * progress)
    var camera_relative: Transform3D = start_camera_local.interpolate_with(
        end_camera_local, pose_progress)
    camera_relative.origin = Vector3(
        target_ndc.x * depth * half_tan * aspect,
        target_ndc.y * depth * half_tan, -depth) - (
            camera_relative.basis * customize_motion_torso_local)
    # Bound the BODY's displayed width and height independently. The smaller
    # ratio prevents either projected dimension from exceeding the straight
    # interpolation of its start/end size. Two passes replace the former four
    # position-only passes, without an unbounded mid-flight scale surge.
    for fit_pass in range(2):
        var bounds: Rect2 = _customize_body_bounds_ndc(
            camera_relative, cam.fov)
        var fit_width: float = target_size.x / maxf(bounds.size.x, 0.001)
        var fit_height: float = target_size.y / maxf(bounds.size.y, 0.001)
        var uniform_fit: float = clampf(minf(fit_width, fit_height), 0.10, 3.0)
        camera_relative.basis = camera_relative.basis.scaled(
            Vector3.ONE * uniform_fit)
        bounds = _customize_body_bounds_ndc(camera_relative, cam.fov)
        var offset_ndc: Vector2 = target_ndc - bounds.get_center()
        camera_relative.origin.x += offset_ndc.x * depth * half_tan * aspect
        camera_relative.origin.y += offset_ndc.y * depth * half_tan
    sera_display_rig.global_transform = cam.global_transform * camera_relative
    # Hidden portrait strokes need no projection; keep world-space capture
    # current when a visible character contour is used during motion.
    if is_instance_valid(outline) and not bool(outline.get("hide_customize_preview_outline")):
        _capture_sera_silhouette(sera_display_rig)
        _update_projected_silhouettes()

func _customization_entrance_arrived(final_world: Transform3D) -> void:
    if not customize_preview_active or focused_target != "CUSTOMIZE":
        return
    # The model is done at 0.26s, before the camera's 0.30s tween.
    # Keep its camera-relative endpoint tracking until the camera lands,
    # otherwise snapping to final_world mid-camera-move causes a visible jump.
    customize_motion_progress = 1.0
    if focus_tween != null and focus_tween.is_valid():
        return
    customize_motion_active = false
    sera_display_rig.global_transform = final_world
    _set_customization_camera_projection(true)
    _fit_customization_preview()
    _capture_sera_silhouette(sera_display_rig)
    _update_projected_silhouettes()
    # Show the stationary grid only after SERA and the camera have reached
    # their final placement. Back still hides it in the press event.
    if customize_glow_quad != null:
        _update_customization_glow()
        customize_glow_quad.visible = true
    in_transition = false
    _set_customize_mode(customize_display_mode)

# On Back, retract the *currently rotated* model while the camera is also
# returning to the overview. The grid does not follow the model and is hidden
# as soon as the rig is stowed.
func _begin_customization_retraction() -> void:
    if sera_display_rig == null or sera_display_stand == null:
        _restore_customization_preview()
        return
    if customize_entrance_tween != null and customize_entrance_tween.is_valid():
        customize_entrance_tween.kill()
    var initial_world: Transform3D = sera_display_rig.global_transform
    var stowed_world: Transform3D = sera_display_stand.global_transform * sera_original_transform
    # The camera ends at the overview pose. Build both local endpoints
    # before either Tween advances, then keep the model visible as it shrinks.
    var start_camera_local: Transform3D = (
        cam.global_transform.affine_inverse() * initial_world)
    var overview_camera_world: Transform3D = global_transform * overview_pose
    var stowed_camera_local: Transform3D = (
        overview_camera_world.affine_inverse() * stowed_world)
    customize_touch_id = -1
    customize_mouse_drag = false
    _prepare_customization_motion(start_camera_local, stowed_camera_local,
        cam.fov, overview_fov)
    customize_entrance_tween = create_tween()
    customize_entrance_tween.pause()
    customize_entrance_tween.set_trans(Tween.TRANS_LINEAR)
    customize_entrance_tween.tween_method(_apply_customization_entrance.bind(
        start_camera_local, stowed_camera_local,
        cam.fov, overview_fov), 0.0, 1.0,
        CUSTOMIZE_RETRACTION_SECONDS)
    customize_entrance_tween.finished.connect(func() -> void:
        customize_entrance_tween = null
        _customization_retraction_arrived())

func _customization_retraction_arrived() -> void:
    if not customize_preview_active or focused_target != "CUSTOMIZE":
        return
    # Let the 0.26s retraction reach its camera-relative endpoint and track
    # the camera until 0.30s. Do not restore the world-space display rig early.
    customize_motion_progress = 1.0
    if focus_tween == null or not focus_tween.is_valid():
        _restore_customization_preview()
        _overview_arrived()

func _restore_customization_preview() -> void:
    _clear_customization_part_glow()
    customize_motion_active = false
    customize_touch_id = -1
    customize_mouse_drag = false
    if customize_entrance_tween != null and customize_entrance_tween.is_valid():
        customize_entrance_tween.kill()
    if not is_instance_valid(sera_display_rig):
        return
    if not customize_preview_active:
        if focused_target == "CUSTOMIZE" and not CUSTOMIZE_SPECIAL_PRESENTATION_ENABLED:
            sera_display_rig.transform = sera_original_transform
            # Capture once in the restored overview pose, not on each drag.
            _capture_sera_silhouette(sera_display_rig)
            _update_projected_silhouettes()
        return
    sera_display_rig.visible = true
    if customize_glow_quad != null:
        customize_glow_quad.visible = false
    # Keep the portrait outline hidden until the return camera finishes.
    sera_display_rig.transform = sera_original_transform
    customize_preview_active = false
    _nexus_apply_practical_shading(sera_display_rig, true, true)
    _capture_sera_silhouette(sera_display_rig)
    _update_projected_silhouettes()

func _customization_screen_bounds() -> Rect2:
    # Project the original visible mesh boxes, including the complete sword.
    # No expensive polygon merges are needed to determine safe UI clearance.
    if cam == null or not target_parts.has("CUSTOMIZE"):
        return Rect2()
    var found := false
    var minimum := Vector2(INF, INF)
    var maximum := Vector2(-INF, -INF)
    var groups: Array = target_parts["CUSTOMIZE"]
    for group in groups:
        for point in group:
            if cam.is_position_behind(point):
                continue
            var pixel := cam.unproject_position(point)
            minimum = minimum.min(pixel)
            maximum = maximum.max(pixel)
            found = true
    if not found:
        return Rect2()
    return Rect2(minimum, maximum - minimum)

func _customization_all_yaw_bounds() -> Rect2:
    # Fit the full 360-degree spin envelope once, before showing the menu.
    # This prevents the shield or sword from sweeping through the blue panel.
    var combined := Rect2()
    var found := false
    for i in range(CUSTOMIZE_PREVIEW_ROTATION_SAMPLES):
        customize_preview_yaw = PI + TAU * float(i) / float(CUSTOMIZE_PREVIEW_ROTATION_SAMPLES)
        _apply_customization_preview_transform()
        _capture_sera_silhouette(sera_display_rig)
        var projected := _customization_screen_bounds()
        if projected.size.x <= 0.0 or projected.size.y <= 0.0:
            continue
        if not found:
            combined = projected
            found = true
        else:
            combined = combined.merge(projected)
    customize_preview_yaw = PI
    _apply_customization_preview_transform()
    _capture_sera_silhouette(sera_display_rig)
    return combined

func _fit_customization_preview() -> void:
    if not customize_preview_active or hud == null:
        return
    var size := hud.size
    if size.x <= 1.0 or size.y <= 1.0:
        return
    var frame: Rect2 = _customize_model_area(size)
    var left_limit: float = frame.position.x
    var right_limit: float = frame.end.x
    var top_limit: float = frame.position.y
    var bottom_limit: float = frame.end.y
    var allowed_width: float = maxf(1.0, right_limit - left_limit)
    var allowed_height: float = maxf(1.0, bottom_limit - top_limit)
    var center_target_x: float = (left_limit + right_limit) * 0.5
    var target_center_y: float = frame.get_center().y + 3.0
    # Fit the authored front-facing SERA into the upper-left viewing region.
    # Keep the initial full-body scale/pivot fixed during subsequent drag yaw.
    var target_width: float = minf(size.x * CUSTOMIZE_PREVIEW_TARGET_WIDTH_RATIO,
        allowed_width * 0.97)

    for pass_index in range(2):
        var rect := _customization_screen_bounds()
        if rect.size.x <= 1.0 or rect.size.y <= 1.0:
            return
        var fit: float = minf(target_width / rect.size.x,
            (allowed_height * 0.90) / rect.size.y)
        fit = clampf(fit, 0.15, 3.25)
        customize_preview_scale *= fit
        _apply_customization_preview_transform()
        _capture_sera_silhouette(sera_display_rig)
        rect = _customization_screen_bounds()
        if rect.size.x <= 1.0 or rect.size.y <= 1.0:
            return
        var depth: float = -customize_preview_position.z
        var half_height: float = (cam.size * 0.5 if (
            cam.projection == Camera3D.PROJECTION_ORTHOGONAL) else
            depth * tan(deg_to_rad(cam.fov) * 0.5))
        var px_per_world := size.y / maxf(0.001, 2.0 * half_height)
        var error := Vector2(
            center_target_x - (rect.position.x + rect.size.x * 0.5),
            target_center_y - (rect.position.y + rect.size.y * 0.5))
        customize_preview_position.x += error.x / px_per_world
        customize_preview_position.y -= error.y / px_per_world
        _apply_customization_preview_transform()
        _capture_sera_silhouette(sera_display_rig)

    # The initial one-time fitting is preserved; drag only changes rotation.
    customize_preview_fitted_scale = customize_preview_scale

func _is_customization_drag_zone(pixel: Vector2) -> bool:
    if focused_target != "CUSTOMIZE" or (CUSTOMIZE_SPECIAL_PRESENTATION_ENABLED and not customize_preview_active) or (
            customize_display_mode != 0) or hud == null or not is_instance_valid(sera_display_rig) or not sera_display_rig.is_visible_in_tree():
        return false
    if not Rect2(Vector2.ZERO, hud.size).has_point(pixel):
        return false
    # All of the gameplay viewport accepts rotation except the complete
    # left menu panel and the bottom-right Back button, at any vertical height.
    if customize_mode_bar != null and customize_mode_bar.visible and (
            customize_mode_bar.get_global_rect().has_point(pixel)):
        return false
    if focus_panel.visible and Rect2(focus_panel.position, focus_panel.size).has_point(pixel):
        return false
    if _equipment_hit(pixel):
        return false
    if back_panel.visible and Rect2(back_panel.position, back_panel.size).has_point(pixel):
        return false
    if customize_stats_panel != null and customize_stats_panel.visible and (
            customize_stats_panel.get_global_rect().has_point(pixel)):
        return false
    if customize_part_stats_panel != null and customize_part_stats_panel.visible and (
            customize_part_stats_panel.get_global_rect().has_point(pixel)):
        return false
    return true

func _rotate_customization_preview(delta: Vector2) -> void:
    if not is_instance_valid(sera_display_rig) or focused_target != "CUSTOMIZE" or customize_display_mode != 0:
        return
    if delta.length_squared() < 0.000001:
        return
    var yaw_delta: float = delta.x / maxf(hud.size.x, 1.0) * CUSTOMIZE_DRAG_FULL_TURN
    if not CUSTOMIZE_SPECIAL_PRESENTATION_ENABLED:
        # Rotate around the stand's vertical axis only. Keep soles on the
        # platform, root position and scale unchanged; never orbit the camera.
        sera_display_rig.rotate_y(yaw_delta)
        # The live RGB-ID pass still follows this transform every frame.
        # CPU hit contours are only read on the overview, after restoring pose.
        return
    if not customize_preview_active:
        return
    var pitch_delta: float = -delta.y / maxf(hud.size.y, 1.0) * PI
    customize_preview_yaw = wrapf(customize_preview_yaw + yaw_delta, -PI, PI)
    customize_preview_pitch = clampf(customize_preview_pitch + pitch_delta,
        deg_to_rad(-55.0), deg_to_rad(55.0))
    # Rotation only: no translation, scale or center correction per gesture.
    _apply_customization_preview_transform()
    # CUSTOMIZE's 2D selection silhouette is deliberately hidden here.
    # The shared GPU-ID pass tracks source meshes without a per-drag CPU
    # traversal of every visible Blockbench vertex.

func _update_projected_silhouettes() -> void:
    # All input, resize, placement and tween callbacks request a single final
    # projection rather than publishing geometry from different pose phases.
    _selection_pose_dirty = true

func _flush_selection_pose() -> void:
    if not is_instance_valid(cam) or not is_instance_valid(outline):
        return
    # The blue-white device selection overlay is hidden while focused and
    # during camera transitions; focused input uses HUD rectangles instead.
    # Do not project vertices/union polygons/clip polylines in these frames.
    # _overview_arrived clears focus and flushes the final pose BEFORE show().
    if in_transition or not focused_target.is_empty():
        return
    var signature: Array = [cam.global_transform, cam.fov, cam.size,
        cam.projection, cam.h_offset, cam.v_offset, get_viewport().get_visible_rect().size]
    if signature != _selection_camera_signature:
        _selection_camera_signature = signature
        _selection_pose_dirty = true
    if _selection_pose_dirty:
        _selection_pose_dirty = false
        _gate_pose_dirty = false
        _scan_pose_dirty = false
        _rebuild_projected_silhouettes()
        outline.queue_redraw()
    elif _gate_pose_dirty or _scan_pose_dirty:
        var gate_changed: bool = _gate_pose_dirty
        var scan_changed: bool = _scan_pose_dirty
        _gate_pose_dirty = false
        _scan_pose_dirty = false
        if gate_changed and gate_contour_active:
            selection_visible_strokes["DEPLOYMENT"] = _live_gate_strokes()
        if scan_changed and not _customize_scan_contours.is_empty():
            selection_visible_strokes["CUSTOMIZE"] = _live_customize_scan_strokes()
        outline.set("clipped_strokes", selection_visible_strokes)
        outline.queue_redraw()

func _rebuild_projected_silhouettes() -> void:
    if cam == null or outline == null:
        return
    # Cache the overview until the camera changes/viewport resizes. During a
    # fast focus only the selected target needs reprojection (~11 frames).
    var contours: Dictionary = {}
    if focused_target.is_empty():
        for target_name in target_parts.keys():
            contours[target_name] = _project_model_contour(target_name)
    elif target_parts.has(focused_target):
        # Focused input uses menu rectangles, not the overview hit polygons.
        # Only CUSTOMIZE uses the same polygons for its visible silhouette.
        if focused_target == "CUSTOMIZE":
            contours[focused_target] = _project_model_contour(focused_target)
        else:
            contours[focused_target] = []
    outline.set("polygons", contours)
    gate_contour_active = false
    _customize_scan_contours.clear()
    if selection_render_sources.is_empty():
        # HUD and input remain usable while optional render sources initialize.
        var pending_strokes: Dictionary = {}
        for key in contours.keys():
            pending_strokes[key] = []
        outline.set("clipped_strokes", pending_strokes)
        return
    # The 2D selection ink must respect foreground occlusion too: otherwise
    # the distant gate can draw its selectable border straight through the
    # moved SYSTEM/TRAINING terminals. This is only outline clipping; model
    # and touch regions still use their unchanged world-depth geometry.
    # Clip POLYLINES rather than filled polygons to avoid artificial borders
    # where a nearer silhouette hides the portal.
    var visible_strokes: Dictionary = {}
    var render_shapes: Dictionary = {}
    for target in ["SYSTEM", "TRAINING", "DATA ARCHIVE", "CUSTOMIZE"]:
        if contours.has(target) or contours.has("DEPLOYMENT"):
            var shapes: Array[PackedVector2Array]
            if target == "CUSTOMIZE" and contours.has(target):
                shapes = contours[target]
            else:
                shapes = _project_render_contour(target)
            render_shapes[target] = shapes
            if contours.has(target):
                if target == "CUSTOMIZE":
                    # The body uses the existing rasterized visible-ID mask.
                    # CPU scan clipping is now only needed for the platform.
                    _customize_scan_contours.append_array(_project_customize_pad_contour())
                    visible_strokes[target] = _live_customize_scan_strokes()
                else:
                    visible_strokes[target] = _clip_gate_strokes(shapes, [])
    if contours.has("DEPLOYMENT"):
        var gate_occluders: Array = []
        for nearer in ["CUSTOMIZE", "SYSTEM", "TRAINING", "DATA ARCHIVE"]:
            gate_occluders.append_array(render_shapes.get(nearer, []))
        gate_arch_contour_cache = _project_render_contour("GATE_ARCH")
        gate_occluder_cache = _prepare_gate_masks(gate_occluders)
        # Treat the gate and its console as one selectable projected solid.
        # Union their overlapping silhouettes BEFORE adding live door leaves
        # or clipping foreground occlusion; never append separate strokes.
        for terminal_shape in _project_render_contour("DEPLOYMENT"):
            _union_outer_contours(gate_arch_contour_cache, terminal_shape)
        gate_contour_active = true
        visible_strokes["DEPLOYMENT"] = _live_gate_strokes()
    selection_visible_strokes = visible_strokes
    outline.set("clipped_strokes", visible_strokes)

# Reuse static projected shapes while the camera is stationary. The hardware
# emits only on actual shutter movement (60 Hz), including the final pose.
func _refresh_live_gate_contour() -> void:
    if not gate_contour_active or not is_instance_valid(outline) or not is_instance_valid(cam):
        return
    _gate_pose_dirty = true

func _live_gate_strokes() -> Array[PackedVector2Array]:
    var joined: Array[PackedVector2Array] = []
    joined.append_array(gate_arch_contour_cache)
    var leaf_clusters: Array = []
    for leaf in gate_door_leaves:
        if not is_instance_valid(leaf) or not leaf.is_visible_in_tree() or leaf.mesh == null:
            continue
        var points := PackedVector3Array()
        var topology: Dictionary = _selection_mesh_topology(leaf.mesh, false)
        var pose: Transform3D = leaf.global_transform
        for vertex in topology["vertices"]:
            points.append(pose * vertex)
        if points.size() >= 3:
            leaf_clusters.append(points)
    # The modeled closed leaves have a 5 cm mechanical seam. Treat that
    # narrow seam as joined only at the closed stop, never across an opening.
    if leaf_clusters.size() == 2 and gate_door_leaves.size() == 2:
        var left: MeshInstance3D = gate_door_leaves[0]
        var right: MeshInstance3D = gate_door_leaves[1]
        var left_bounds: AABB = left.mesh.get_aabb()
        var right_bounds: AABB = right.mesh.get_aabb()
        var gap: float = absf(right.position.x - left.position.x) - (
            left_bounds.size.x + right_bounds.size.x) * 0.5
        if gap <= 0.051:
            var closed_pair: PackedVector3Array = leaf_clusters[0]
            closed_pair.append_array(leaf_clusters[1])
            leaf_clusters = [closed_pair]
    # Merge the outer boundary, not individual leaf strokes: no center seam
    # when closed, and no line bridging empty doorway space when open.
    for shape in _project_selection_clusters(leaf_clusters):
        _union_outer_contours(joined, shape)
    return _clip_gate_strokes(joined, gate_occluder_cache)

# Only actual physical room geometry receives BASE ink. Emitters, screens,
# lettering, VFX and the sliding door remain depth-only in BASE black ink.
# The separate blue-white selection contour follows the live door leaves.
func _enable_nexus_base_ink(node: Node) -> void:
    # Scan hoop contributes only depth, never an independent black edge.
    if bool(node.get_meta("sera_nexus_scan_depth_only",false)):
        return
    if node.name == "DeploymentSlidingArmor":
        # Leaves register as corner-only occluders in their own builder.
        # Do not replace the dedicated gate silhouette classification.
        return
    if node is MeshInstance3D or node is MultiMeshInstance3D:
        var geometry := node as GeometryInstance3D
        var mesh: Mesh
        if node is MeshInstance3D:
            mesh = (node as MeshInstance3D).mesh
        elif (node as MultiMeshInstance3D).multimesh != null:
            mesh = (node as MultiMeshInstance3D).multimesh.mesh
        var material := geometry.material_override as BaseMaterial3D
        var physical: bool = mesh != null and not (mesh is QuadMesh) and not (mesh is PlaneMesh)
        if material != null:
            physical = physical and material.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED and not material.emission_enabled and not material.no_depth_test
        else:
            # Generated opaque material shaders are handled by the common ID
            # eligibility check; never opt in an explicitly excluded effect.
            physical = physical and not bool(node.get_meta("FX_NO_OUTLINE", false))
        if physical and not bool(node.get_meta("sera_outline_emissive_protect", false)) and not node.has_meta("monitor_id"):
            geometry.set_meta("sera_nexus_physical_ink", true)
            _nexus_assign_ink_class(geometry)
            geometry.remove_meta("sera_outline_occluder_only")
    for child in node.get_children():
        _enable_nexus_base_ink(child)

# Classify once at construction, not during zoom/placement. Preserve source
# MultiMesh identity and instance indices used by the canonical editor.
func _nexus_assign_ink_class(geometry: GeometryInstance3D) -> void:
    if geometry.has_meta("nexus_ink_class"):
        geometry.set_meta("sera_outline_role", geometry.get_meta("nexus_ink_class"))
        return
    var cursor: Node = geometry
    var interactive: bool = false
    var generated: String = ""
    while cursor != null and cursor != self:
        var label: String = str(cursor.name)
        if label in ["TrainingServiceAssembly", "DeploymentConsolePlacementAnchor",
                "SystemCabinetMotion", "TrainingSensorMotion", "DeploymentWallDock"]:
            interactive = true
            break
        if label in ["NexusProceduralArchitecture", "NexusComplexMachining", "NexusSculptedFittings"]:
            generated = label
            break
        cursor = cursor.get_parent()
    if not generated.is_empty() and geometry is MultiMeshInstance3D:
        var node := geometry as MultiMeshInstance3D
        var multi: MultiMesh = node.multimesh
        var roles: Array[int] = []
        var poses: Array[Transform3D] = []
        for index in range(multi.instance_count):
            var pose: Transform3D = multi.get_instance_transform(index)
            poses.append(pose)
            # Generated groups mix the terminal/gate fittings with the
            # fixed canopy and central tower. Their authored centers are
            # captured before any saved placement is applied.
            var at: Vector3 = pose.origin
            var background: bool = (generated == "NexusProceduralArchitecture" and str(node.name).contains("canopy_ring")) or (
                generated == "NexusComplexMachining" and (at.y > 6.8 and absf(at.z + 4.75) < 2.0 or absf(at.z + 12.37) < 0.01)) or (
                generated == "NexusSculptedFittings" and absf(at.z + 12.45) < 0.01)
            roles.append(4 if background else 2)
        interactive = roles.has(2)
        if interactive and roles.has(4):
            # Changing the format requires an empty MultiMesh. Refill the
            # SAME resource and preserve every transform and instance index.
            var count: int = multi.instance_count
            multi.instance_count = 0
            multi.use_custom_data = true
            multi.instance_count = count
            for index in range(count):
                multi.set_instance_transform(index, poses[index])
                multi.set_instance_custom_data(index, Color(float(roles[index]) / 8.0, 0, 0, 0))
            node.set_meta("sera_outline_instanced_roles", true)
    geometry.set_meta("sera_outline_role", "facility" if interactive else "nexus_background")


# Capture stable instance membership before canonical placement restoration.
# Live transforms are read for all selections; the input polygons stay intact.
func _capture_selection_render_sources() -> void:
    selection_render_sources.clear()
    selection_contour_topology.clear()
    selection_contour_faces.clear()
    gate_door_leaves.clear()
    if _r6 != null:
        _r6.capture(selection_render_sources, gate_door_leaves)
        _update_projected_silhouettes()
        return
    for key in ["SYSTEM", "TRAINING", "DATA ARCHIVE", "GATE_ARCH", "DEPLOYMENT"]:
        selection_render_sources[key] = []
        var refs: Array = gate_render_refs if key == "GATE_ARCH" else canonical_core_refs.get(key, [])
        for ref_value in refs:
            var ref_data: Dictionary = ref_value
            var multi: MultiMesh = canonical_render_batches.get(int(ref_data["batch_key"])) as MultiMesh
            var index: int = int(ref_data["index"])
            if multi != null and multi.mesh != null and index >= 0 and index < multi.instance_count:
                selection_render_sources[key].append({"multi": multi, "index": index, "node": self})
    for root_name in ["NexusProceduralArchitecture", "NexusComplexMachining", "NexusSculptedFittings"]:
        var root := get_node_or_null(root_name)
        if root == null:
            continue
        for child in root.get_children():
            if not (child is MultiMeshInstance3D):
                continue
            var draw := child as MultiMeshInstance3D
            var multi: MultiMesh = draw.multimesh
            if multi == null or multi.mesh == null:
                continue
            for index in range(multi.instance_count):
                var base: Transform3D = multi.get_instance_transform(index)
                for key in ["SYSTEM", "TRAINING"]:
                    var center: Vector3 = canonical_placement_specs[key]["position"]
                    var delta: Vector3 = base.origin - center
                    if Vector2(delta.x, delta.z).length() <= 1.58 and absf(delta.y) <= 3.10:
                        selection_render_sources[key].append({"multi": multi, "index": index, "node": draw})
                        break
                # Authored cheek fittings use the same gate-local origin;
                # these are fixed, separate from the movable launch terminal.
                var gate_local: Vector3 = Basis(Vector3.UP, -_gate_facing_yaw()) * (base.origin - GATE_ORIGIN)
                if absf(gate_local.x) <= 3.6 and gate_local.y >= 0.0 and gate_local.y <= 8.0 and absf(gate_local.z) <= 2.5:
                    selection_render_sources["GATE_ARCH"].append({"multi": multi, "index": index, "node": draw})
    _collect_selection_meshes(get_node_or_null("TrainingServiceAssembly"), "TRAINING", true)
    for key in ["SYSTEM", "TRAINING", "DATA ARCHIVE"]:
        var monitors: Array = {"SYSTEM": ["MON_N01", "MON_N02"], "TRAINING": ["MON_N03", "MON_N04"], "DATA ARCHIVE": ["MON_N05", "MON_N06"]}[key]
        for monitor_name in monitors:
            _collect_selection_meshes(get_node_or_null(monitor_name), key, false)
    _collect_selection_meshes(get_node_or_null("DeploymentWallDock/DeploymentConsolePlacementAnchor"), "DEPLOYMENT", true)
    # Include the static housing of animated console attachments, without
    # making internal rotating mechanisms a per-frame contour dependency.
    _collect_selection_meshes(get_node_or_null("NexusRoomWorkingHardware/SystemCabinetMotion/CoolingHubHousing"), "SYSTEM", false)
    _collect_selection_meshes(get_node_or_null("NexusRoomWorkingHardware/TrainingSensorMotion/GimbalBase"), "TRAINING", false)
    var door := get_node_or_null("NexusRoomWorkingHardware/DeploymentSlidingArmor")
    if door != null:
        for child in door.get_children():
            if child is MeshInstance3D:
                var leaf := child as MeshInstance3D
                if leaf.mesh != null:
                    gate_door_leaves.append(leaf)
    _update_projected_silhouettes()

func _collect_selection_meshes(node: Node, target: String, exact_faces: bool) -> void:
    if node == null:
        return
    if node is MeshInstance3D:
        var piece := node as MeshInstance3D
        if piece.mesh != null and piece.is_visible_in_tree() and not bool(piece.get_meta("nexus_selection_detail_only", false)):
            selection_render_sources[target].append({"node": piece, "exact_faces": exact_faces})
    elif node is MultiMeshInstance3D:
        var draw := node as MultiMeshInstance3D
        var multi: MultiMesh = draw.multimesh
        if multi != null and multi.mesh != null:
            for i in range(multi.instance_count):
                selection_render_sources[target].append({"node": draw, "multi": multi, "index": i})
    for child in node.get_children():
        _collect_selection_meshes(child, target, exact_faces)

func _selection_mesh_faces(mesh: Mesh) -> PackedVector3Array:
    var key: int = mesh.get_instance_id()
    if not selection_contour_faces.has(key):
        selection_contour_faces[key] = mesh.get_faces()
    return selection_contour_faces[key]

# Consecutive triangles emitted by SurfaceTool/_quad can be projected as
# one convex planar quad. Never bridge a concavity or non-planar edge.
func _selection_quad_is_convex(a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> bool:
    var normal := (b - a).cross(c - a)
    if normal.length_squared() < 0.000000000001:
        return false
    normal = normal.normalized()
    if absf(normal.dot(d - a)) > 0.000001:
        return false
    var corners: Array[Vector3] = [a, b, c, d]
    for i in range(4):
        var e: Vector3 = corners[(i + 1) % 4] - corners[i]
        var f: Vector3 = corners[(i + 2) % 4] - corners[(i + 1) % 4]
        if e.cross(f).dot(normal) <= 0.000000001:
            return false
    return true

func _selection_mesh_topology(mesh: Mesh, exact: bool, allow_proxy: bool = true) -> Dictionary:
    var key: String = "%s:%s:%s" % [mesh.get_instance_id(), exact, allow_proxy]
    if selection_contour_topology.has(key):
        return selection_contour_topology[key]
    var has_groups := exact and allow_proxy and mesh.has_meta("nexus_selection_local_groups")
    var faces := PackedVector3Array() if has_groups else _selection_mesh_faces(mesh)
    if faces.is_empty() and not exact:
        faces = _mesh_outline_local_vertices(mesh)
    var unique := PackedVector3Array()
    var indices := PackedInt32Array()
    var lookup: Dictionary = {}
    for vertex in faces:
        if not lookup.has(vertex):
            lookup[vertex] = unique.size()
            unique.append(vertex)
        indices.append(int(lookup[vertex]))
    var groups: Array[PackedInt32Array] = []
    var proxy: bool = false
    if has_groups:
        # Local clusters are authored from the real mesh before upload; they
        # do not depend on the engine's triangle ordering or tessellation.
        var local_groups: Array = mesh.get_meta("nexus_selection_local_groups")
        var proxy_vertices := PackedVector3Array()
        var proxy_lookup: Dictionary = {}
        for cluster in local_groups:
            var group := PackedInt32Array()
            for vertex in cluster:
                if not proxy_lookup.has(vertex):
                    proxy_lookup[vertex] = proxy_vertices.size()
                    proxy_vertices.append(vertex)
                group.append(int(proxy_lookup[vertex]))
            if group.size() >= 3:
                groups.append(group)
        proxy = not groups.is_empty()
        if proxy:
            unique = proxy_vertices
    elif exact and allow_proxy and bool(mesh.get_meta("nexus_selection_convex", false)):
        var all_vertices := PackedInt32Array()
        for index in range(unique.size()):
            all_vertices.append(index)
        groups.append(all_vertices)
        proxy = true
    if exact and not proxy:
        var i: int = 0
        while i + 2 < indices.size():
            var ia: int = indices[i]
            var ib: int = indices[i + 1]
            var ic: int = indices[i + 2]
            if i + 5 < indices.size() and indices[i + 3] == ia and indices[i + 4] == ic:
                var id: int = indices[i + 5]
                if _selection_quad_is_convex(unique[ia], unique[ib], unique[ic], unique[id]):
                    groups.append(PackedInt32Array([ia, ib, ic, id]))
                    i += 6
                    continue
            groups.append(PackedInt32Array([ia, ib, ic]))
            i += 3
    elif not exact:
        var all := PackedInt32Array()
        all.resize(unique.size())
        for i in range(unique.size()):
            all[i] = i
        groups.append(all)
    var topology: Dictionary = {"vertices": unique, "groups": groups, "proxy": proxy}
    selection_contour_topology[key] = topology
    return topology

# Project each distinct vertex once per instance, not once per triangle.
# The camera/door pose stays live, including canonical placement changes.
func _selection_project_groups(mesh: Mesh, pose: Transform3D, exact: bool, allow_proxy: bool = true) -> Array[PackedVector2Array]:
    var topology: Dictionary = _selection_mesh_topology(mesh, exact, allow_proxy)
    var vertices: PackedVector3Array = topology["vertices"]
    var groups: Array = topology["groups"]
    var projected := PackedVector2Array()
    projected.resize(vertices.size())
    var behind := PackedByteArray()
    behind.resize(vertices.size())
    for i in range(vertices.size()):
        var world: Vector3 = pose * vertices[i]
        if cam.is_position_behind(world):
            # An extreme debug camera/placement must preserve the original
            # face-level near-plane behavior, not drop an entire component.
            if bool(topology.get("proxy", false)):
                return _selection_project_groups(mesh, pose, exact, false)
            behind[i] = 1
        else:
            projected[i] = cam.unproject_position(world)
    var result: Array[PackedVector2Array] = []
    for group in groups:
        var points := PackedVector2Array()
        var clipped: bool = false
        for index in group:
            if behind[index] != 0:
                clipped = true
                break
            points.append(projected[index])
        if not clipped and points.size() >= 3:
            result.append(points)
        elif exact and clipped and group.size() == 4:
            # Keep the original independently visible triangle at near plane.
            for tri in [[group[0], group[1], group[2]], [group[0], group[2], group[3]]]:
                if behind[tri[0]] == 0 and behind[tri[1]] == 0 and behind[tri[2]] == 0:
                    result.append(PackedVector2Array([
                        projected[tri[0]], projected[tri[1]], projected[tri[2]]]))
    return result

func _project_render_contour(target: String) -> Array[PackedVector2Array]:
    if target == "CUSTOMIZE":
        return _project_model_contour(target)
    var solid_clusters: Array[PackedVector2Array] = []
    var casting_faces: Array[PackedVector2Array] = []
    for source in selection_render_sources.get(target, []):
        var node: Node3D = source["node"] as Node3D
        if not is_instance_valid(node) or not node.is_visible_in_tree():
            continue
        var mesh: Mesh
        var pose: Transform3D = node.global_transform
        if source.has("multi"):
            var multi: MultiMesh = source["multi"] as MultiMesh
            var index: int = int(source["index"])
            if multi == null or index >= multi.instance_count:
                continue
            mesh = multi.mesh
            pose = pose * multi.get_instance_transform(index)
        elif node is MeshInstance3D:
            mesh = (node as MeshInstance3D).mesh
        if mesh == null:
            continue
        var exact: bool = bool(source.get("exact_faces", false))
        var projected: Array[PackedVector2Array] = _selection_project_groups(mesh, pose, exact)
        if exact:
            casting_faces.append_array(projected)
        else:
            solid_clusters.append_array(projected)
    var raw: Array[PackedVector2Array] = _selection_union_screen_clusters(solid_clusters, 0.15)
    for face in _selection_union_screen_clusters(casting_faces, 0.15):
        _union_outer_contours(raw, face)
    var result: Array[PackedVector2Array] = []
    for shape in raw:
        for expanded in Geometry2D.offset_polygon(shape, 1.85, Geometry2D.JOIN_MITER):
            if expanded.size() >= 3:
                _union_outer_contours(result, expanded)
    return result

# Cache expanded occlusion polygons and their bounds for the stationary camera.
# Door-only updates reuse them; they never re-offset the other four devices.
func _prepare_gate_masks(occluders: Array) -> Array:
    var masks: Array = []
    for shape in occluders:
        for expanded in Geometry2D.offset_polygon(shape, 4.0, Geometry2D.JOIN_MITER):
            if expanded.size() >= 3:
                masks.append({"polygon": expanded, "bounds": _polygon_bounds(expanded)})
    return masks

func _clip_gate_strokes(gate_shapes: Array, masks: Array) -> Array[PackedVector2Array]:
    var visible: Array[PackedVector2Array] = []
    for shape in gate_shapes:
        if shape.size() < 3:
            continue
        var closed := PackedVector2Array(shape)
        closed.append(shape[0])
        var remaining: Array[PackedVector2Array] = [closed]
        for mask in masks:
            if remaining.is_empty():
                break
            var next_segments: Array[PackedVector2Array] = []
            var mask_bounds: Rect2 = mask["bounds"]
            for segment in remaining:
                if not _polygon_bounds(segment).intersects(mask_bounds):
                    next_segments.append(segment)
                else:
                    next_segments.append_array(
                        Geometry2D.clip_polyline_with_polygon(segment, mask["polygon"]))
            remaining = next_segments
        visible.append_array(remaining)
    return visible

func _project_model_contour(target_name: String) -> Array[PackedVector2Array]:
    var result: Array[PackedVector2Array] = _project_selection_clusters(target_parts.get(target_name, []))
    # Use the floor ring and platform as the overview interaction region.
    # Do not feed this into the body-only equipment preview fitting data.
    if target_name == "CUSTOMIZE" and not (CUSTOMIZE_SPECIAL_PRESENTATION_ENABLED and not focused_target.is_empty()):
        for shape in _project_customize_pad_contour():
            _union_outer_contours(result,shape)
    return result


func _project_customize_pad_contour() -> Array[PackedVector2Array]:
    var pad := PackedVector3Array()
    for i in range(32):
        var a: float = TAU*float(i)/32.0
        pad.append(Vector3(2.02*cos(a),0.29,-4.75+2.02*sin(a)))
        pad.append(Vector3(1.93*cos(a),0.055,-4.75+1.93*sin(a)))
    # Share the pad's outline and tap area without widening the scanner or camera fit.
    var groups: Array = [pad]
    if focused_target.is_empty() and _weapon_rack.visible and _weapon_rack.top_level:
        groups.append_array(_rack_selection_groups)
    return _project_selection_clusters(groups)


# Match the existing selection pulse, but identify body pixels via depth.
func nexus_exhibit_selection_color() -> Color:
    if not is_instance_valid(outline) or not outline.is_visible_in_tree() or (
            in_transition or not focused_target.is_empty() or
            not is_instance_valid(sera_display_rig) or
            not sera_display_rig.is_visible_in_tree()):
        return Color.TRANSPARENT
    return outline.self_modulate


func _refresh_live_scan_contour() -> void:
    if not _customize_scan_contours.is_empty():
        _scan_pose_dirty = true


# Clip only the existing outline polylines. Project the foreground half of
# the physical hoop (not the hole and not a solid bounding ellipse).
# The rear half cannot obscure SERA's central body. No scanner stroke is added.
func _live_customize_scan_strokes() -> Array[PackedVector2Array]:
    if not is_instance_valid(nexus_room_motion) or not is_instance_valid(cam):
        return _clip_gate_strokes(_customize_scan_contours,[])
    var pose: Transform3D = nexus_room_motion.scanner_occlusion_pose()
    var to_camera: Vector3 = cam.global_position-pose.origin
    to_camera.y = 0.0
    to_camera = to_camera.normalized()
    var masks: Array = []
    for i in range(24):
        var a: float = TAU*float(i)/24.0
        var b: float = TAU*float(i+1)/24.0
        var mid: float = (a+b)*0.5
        var radial := Vector3(cos(mid),0,sin(mid))
        if (pose.basis*radial).dot(to_camera) < 0.0:
            continue
        var points := PackedVector2Array()
        for angle in [a,b]:
            for r in [1.29,1.55]:
                for y in [-0.075,0.1125]:
                    var local := Vector3(r*cos(angle),y,r*sin(angle))
                    var world: Vector3 = pose*local
                    if not cam.is_position_behind(world):
                        points.append(cam.unproject_position(world))
        if points.size() < 3:
            continue
        var polygon: PackedVector2Array = Geometry2D.convex_hull(points)
        if polygon.size() >= 3:
            masks.append({"polygon":polygon,"bounds":_polygon_bounds(polygon)})
    return _clip_gate_strokes(_customize_scan_contours,masks)

func _project_selection_clusters(clusters: Array, margin: float = 2.0) -> Array[PackedVector2Array]:
    var projected: Array[PackedVector2Array] = []
    for cluster in clusters:
        var screen_points := PackedVector2Array()
        var clipped := false
        for world_point in cluster:
            if cam.is_position_behind(world_point):
                clipped = true
                break
            screen_points.append(cam.unproject_position(world_point))
        if not clipped and screen_points.size() >= 3:
            projected.append(screen_points)
    return _selection_union_screen_clusters(projected, margin)

func _selection_union_screen_clusters(clusters: Array[PackedVector2Array], margin: float) -> Array[PackedVector2Array]:
    var result: Array[PackedVector2Array] = []
    for screen_points in clusters:
        var hull: PackedVector2Array = Geometry2D.convex_hull(screen_points)
        if hull.size() < 3:
            continue
        # Two pixels outside the mesh prevent coplanar joints from looking
        # broken and keep the contour distinct from the actual 3D silhouette.
        var expanded: Array[PackedVector2Array] = Geometry2D.offset_polygon(
            hull, margin, Geometry2D.JOIN_MITER)
        for poly in expanded:
            if poly.size() >= 3:
                _union_outer_contours(result, poly)
    return result

func _union_outer_contours(contours: Array[PackedVector2Array],
        fresh: PackedVector2Array) -> void:
    var candidate := fresh
    var candidate_bounds: Rect2 = _polygon_bounds(candidate)
    var bounds: Array[Rect2] = []
    for contour in contours:
        bounds.append(_polygon_bounds(contour))
    var i := 0
    while i < contours.size():
        if not candidate_bounds.intersects(bounds[i]):
            i += 1
            continue
        # A single union component already establishes connectivity. Avoid
        # running two Clipper operations on every ordinary overlapping face.
        var united: Array[PackedVector2Array] = Geometry2D.merge_polygons(
            candidate, contours[i])
        if united.is_empty():
            i += 1
            continue
        if united.size() > 1:
            # Multiple paths can mean a hole OR disconnected polygons. Keep
            # the original intersection check for that ambiguous case only.
            var overlap: Array[PackedVector2Array] = Geometry2D.intersect_polygons(
                candidate, contours[i])
            if overlap.is_empty():
                i += 1
                continue
        # A union can include interior holes. Trace its outermost boundary;
        # never draw per-cuboid internal seams on the selectable outline.
        var best: PackedVector2Array = united[0]
        var best_area := absf(_polygon_area(best))
        for component in united:
            var area := absf(_polygon_area(component))
            if area > best_area:
                best = component
                best_area = area
        candidate = best
        candidate_bounds = _polygon_bounds(candidate)
        contours.remove_at(i)
        bounds.remove_at(i)
        i = 0
    contours.append(candidate)

func _polygon_area(poly: PackedVector2Array) -> float:
    var area := 0.0
    for i in range(poly.size()):
        var a: Vector2 = poly[i]
        var b: Vector2 = poly[(i + 1) % poly.size()]
        area += a.x * b.y - b.x * a.y
    return area * 0.5

# Raw touch support intentionally does not change the training scene's global
# Input.emulate_mouse_from_touch=false setting. PC mouse taps also work.
func _on_android_back() -> void:
    if _rack_phase != RackPhase.IDLE:
        return
    if is_instance_valid(nexus_diag_panel) and nexus_diag_panel.visible:
        _set_nexus_diag_visible(false)
        return
    if _mission_departing():
        return
    if get_tree().root.get_node_or_null("NexusEntryTransition") != null or get_tree().root.get_node_or_null("NexusExitTransition") != null:
        return
    _navigate_back()

func _navigate_back() -> void:
    if system_save_pending:
        return
    if archive_model_active or archive_model_open_pending:
        _close_archive_model_viewer()
        return
    if is_instance_valid(camera_angle_editor) and camera_angle_editor.has_method("open_mode") and bool(camera_angle_editor.get("active")):
        camera_angle_editor.call("close_mode")
        return
    if is_instance_valid(placement_editor) and placement_editor.has_method("open_mode") and bool(placement_editor.get("active")):
        placement_editor.call("close_mode")
        return
    if customize_part_preview_fullscreen_active:
        _set_single_part_preview_fullscreen(false)
        return
    if customize_part_picker != null and customize_part_picker.visible:
        _close_customization_part_picker()
        return
    if focused_target == "SYSTEM" and system_fps_options_open:
        _close_fps_option_controls()
        return
    if in_transition:
        return
    if focused_target.is_empty():
        _enter_base()
    elif focused_target != "SYSTEM" or not _cancel_system_confirmation():
        _return_to_overview()

func _input(event: InputEvent) -> void:
    if _training_launch_queued:
        get_viewport().set_input_as_handled()
        return
    if _rack_phase != RackPhase.IDLE:
        get_viewport().set_input_as_handled()
        return
    if is_instance_valid(equipment_paint_ui) and equipment_paint_ui.visible:
        if focused_target != "CUSTOMIZE":
            equipment_paint_ui.hide()
        elif not system_save_pending and not _mission_departing() and bool(equipment_paint_ui.call("route_input", event)):
            get_viewport().set_input_as_handled()
            return
    if system_save_pending:
        get_viewport().set_input_as_handled()
        return
    if _mission_departing():
        get_viewport().set_input_as_handled()
        return
    if get_tree().root.get_node_or_null("NexusEntryTransition") != null or get_tree().root.get_node_or_null("NexusExitTransition") != null:
        return
    if archive_model_active:
        if is_instance_valid(archive_model_viewer):
            _archive_view_route_input(event)
        get_viewport().set_input_as_handled()
        return
    # Once an editor is active, it exclusively owns the viewport's pointer.
    # Inactive editors must not consume launcher taps before the host sees them.
    if is_instance_valid(camera_angle_editor) and camera_angle_editor.has_method("open_mode") and bool(camera_angle_editor.get("active")):
        if bool(camera_angle_editor.call("route_input", event)):
            get_viewport().set_input_as_handled()
            return
    if is_instance_valid(placement_editor) and placement_editor.has_method("open_mode") and bool(placement_editor.get("active")):
        if bool(placement_editor.call("route_input", event)):
            get_viewport().set_input_as_handled()
            return
    if _route_nexus_diag(event):
        get_viewport().set_input_as_handled()
        return
    # EXIT and both placement launchers use identical manual hit-testing on
    # _input, independent of the GUI/Panel delivery path in a SubViewport.
    # Always honor the exit area, including a camera tween that has not
    # completed yet. This bypasses the in_transition lock intentionally.
    var exit_press: bool = false
    var exit_tap: Vector2 = Vector2.ZERO
    if event is InputEventScreenTouch:
        if event.pressed:
            exit_press = true
            exit_tap = event.position
    elif event is InputEventMouseButton:
        if event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
            exit_press = true
            exit_tap = event.position
    if exit_press and focused_target == "DATA ARCHIVE" and focus_panel.visible:
        var local_archive: Vector2 = exit_tap - focus_panel.position
        var model_tab: Panel = archive_record_tabs.back()["panel"]
        if _archive_model_hit(exit_tap) or Rect2(model_tab.position, model_tab.size).has_point(local_archive):
            _request_archive_model_viewer()
            get_viewport().set_input_as_handled()
            return
    if exit_press and explore_panel != null and explore_panel.visible:
        if Rect2(explore_panel.position, explore_panel.size).has_point(exit_tap):
            _enter_base()
            get_viewport().set_input_as_handled()
            return
    if exit_press and placement_entry_button != null and placement_entry_button.visible:
        if Rect2(placement_entry_button.position, placement_entry_button.size).has_point(exit_tap):
            _open_canonical_placement()
            get_viewport().set_input_as_handled()
            return
    if exit_press and angle_entry_button != null and angle_entry_button.visible:
        if Rect2(angle_entry_button.position, angle_entry_button.size).has_point(exit_tap):
            _open_camera_angle_placement()
            get_viewport().set_input_as_handled()
            return
    if _route_nexus_ambience_input(event):
        get_viewport().set_input_as_handled()
        return
    if _route_fullscreen_preview_input(event):
        get_viewport().set_input_as_handled()
        return
    if _handle_outline_debug_input(event):
        get_viewport().set_input_as_handled()
        return
    # Aggregate stats are read-only and can scroll without rotating the
    # character or treating the upper strip as a dismiss tap.
    if focused_target == "CUSTOMIZE" and (
            customize_part_picker == null or not customize_part_picker.visible):
        var is_pointer: bool = (event is InputEventScreenTouch or
            event is InputEventScreenDrag or event is InputEventMouseButton or
            event is InputEventMouseMotion)
        # Once a finger/mouse began on SERA, capture its full gesture until
        # release even when crossing total stats, part view or equipment rows.
        var is_customization_capture: bool = (
            (event is InputEventScreenDrag and event.index == customize_touch_id) or
            (event is InputEventScreenTouch and event.index == customize_touch_id) or
            (event is InputEventMouseMotion and customize_mouse_drag) or
            (event is InputEventMouseButton and customize_mouse_drag))
        if not is_customization_capture:
            if is_pointer and (
                    (customize_stats_panel != null and customize_stats_panel.visible and
                    customize_stats_panel.get_global_rect().has_point(event.position)) or
                    (customize_part_stats_panel != null and customize_part_stats_panel.visible and
                    customize_part_stats_panel.get_global_rect().has_point(event.position))):
                return
    # Picker taps occur on RELEASE so upward swipes cannot accidentally equip.
    # The scroll is manual because NEXUS uses raw Android touch navigation.
    if customize_part_picker != null and customize_part_picker.visible:
        if event is InputEventScreenTouch:
            if event.pressed:
                if customize_picker_touch_id == -1:
                    customize_picker_touch_id = event.index
                    customize_picker_start = event.position
                    customize_picker_last = event.position
            elif event.index == customize_picker_touch_id:
                if event.position.distance_to(customize_picker_start) < 14.0:
                    _tap_customization_part_picker(event.position)
                customize_picker_touch_id = -1
            get_viewport().set_input_as_handled()
            return
        elif event is InputEventScreenDrag:
            if event.index == customize_picker_touch_id:
                customize_part_picker_scroll.scroll_vertical -= roundi(event.relative.y)
                customize_picker_last = event.position
            get_viewport().set_input_as_handled()
            return
        elif event is InputEventMouseButton:
            if event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
                customize_part_picker_scroll.scroll_vertical += (
                    -64 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 64)
            elif event.button_index == MOUSE_BUTTON_LEFT:
                if event.pressed:
                    customize_picker_mouse = true
                    customize_picker_start = event.position
                else:
                    if customize_picker_mouse and event.position.distance_to(
                            customize_picker_start) < 14.0:
                        _tap_customization_part_picker(event.position)
                    customize_picker_mouse = false
            get_viewport().set_input_as_handled()
            return
        elif event is InputEventMouseMotion and customize_picker_mouse:
            customize_part_picker_scroll.scroll_vertical -= roundi(event.relative.y)
            get_viewport().set_input_as_handled()
            return
    # Dedicated bottom-left part preview never rotates the full SERA body.
    if focused_target == "CUSTOMIZE" and customize_single_part_preview != null and (
            customize_single_part_preview.visible):
        var part_rect: Rect2 = customize_single_part_preview.get_global_rect()
        if event is InputEventScreenTouch:
            if event.pressed and part_rect.has_point(event.position):
                customize_part_touch_id = event.index
                customize_single_part_preview.feed_touch(event.index, true,
                    event.position - part_rect.position)
                get_viewport().set_input_as_handled()
                return
            if not event.pressed and event.index == customize_part_touch_id:
                customize_single_part_preview.feed_touch(event.index, false,
                    event.position - part_rect.position)
                customize_part_touch_id = -1
                get_viewport().set_input_as_handled()
                return
        elif event is InputEventScreenDrag and event.index == customize_part_touch_id:
            customize_single_part_preview.feed_drag(event.index,
                event.position - part_rect.position)
            get_viewport().set_input_as_handled()
            return
        elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
            if event.pressed and part_rect.has_point(event.position):
                customize_part_mouse_drag = true
                customize_single_part_preview.feed_touch(-10, true,
                    event.position - part_rect.position)
                get_viewport().set_input_as_handled()
                return
            if not event.pressed and customize_part_mouse_drag:
                customize_single_part_preview.feed_touch(-10, false,
                    event.position - part_rect.position)
                customize_part_mouse_drag = false
                get_viewport().set_input_as_handled()
                return
        elif event is InputEventMouseMotion and customize_part_mouse_drag:
            customize_single_part_preview.feed_drag(-10,
                event.position - part_rect.position)
            get_viewport().set_input_as_handled()
            return
    if event.is_action_pressed("ui_cancel") or (
            event is InputEventKey and event.pressed and not event.echo
            and event.keycode in [KEY_BACK, KEY_ESCAPE]):
        _navigate_back()
        get_viewport().set_input_as_handled()
        return
    if in_transition:
        return
    if event is InputEventScreenTouch:
        if event.pressed:
            if customize_touch_id == -1 and _is_customization_drag_zone(event.position):
                customize_touch_id = event.index
                customize_touch_last_x = event.position.x
                customize_touch_last_y = event.position.y
                customize_touch_last = event.position
            else:
                _tap_at(event.position)
            get_viewport().set_input_as_handled()
        elif event.index == customize_touch_id:
            customize_touch_id = -1
            get_viewport().set_input_as_handled()
    elif event is InputEventScreenDrag:
        if event.index == customize_touch_id:
            _rotate_customization_preview(event.position - customize_touch_last)
            customize_touch_last = event.position
            customize_touch_last_x = event.position.x
            customize_touch_last_y = event.position.y
            get_viewport().set_input_as_handled()
    elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
        if event.pressed:
            if _is_customization_drag_zone(event.position):
                customize_mouse_drag = true
                customize_mouse_last_x = event.position.x
                customize_mouse_last_y = event.position.y
                customize_mouse_last = event.position
            else:
                _tap_at(event.position)
        else:
            customize_mouse_drag = false
        get_viewport().set_input_as_handled()
    elif event is InputEventMouseMotion and customize_mouse_drag:
        _rotate_customization_preview(event.position - customize_mouse_last)
        customize_mouse_last = event.position
        customize_mouse_last_x = event.position.x
        customize_mouse_last_y = event.position.y
        get_viewport().set_input_as_handled()

func _tap_at(point: Vector2) -> void:
    # CUSTOMIZE reserves the lower edge for equipment.
    if explore_panel.visible and Rect2(
            explore_panel.position, explore_panel.size).has_point(point):
        _enter_base()
        return
    if not focused_target.is_empty():
        # The back button on this 3D-focused screen is a visual cue; callers
        # can always use the actual device gesture or tap the space outside
        # the opened panel. Explicit back-area taps also remain accessible.
        if back_panel.visible and Rect2(back_panel.position, back_panel.size).has_point(point):
            _navigate_back()
            return
        if focused_target == "CUSTOMIZE" and _tap_customize_mode(point):
            return
        var in_focused: bool = focus_panel.visible and Rect2(
            focus_panel.position, focus_panel.size).has_point(point)
        var in_customize: bool = focused_target == "CUSTOMIZE" and _equipment_hit(point)
        var in_part_stats: bool = focused_target == "CUSTOMIZE" and (
            customize_part_stats_panel != null and
            customize_part_stats_panel.get_global_rect().has_point(point))
        var in_total_stats: bool = focused_target == "CUSTOMIZE" and (
            customize_stats_panel != null and
            customize_stats_panel.get_global_rect().has_point(point))
        if not in_focused and not in_customize and (
                not in_part_stats and not in_total_stats):
            # Customization does not dismiss on blank-space taps; the
            # explicit Back control and Android Back remain available.
            if focused_target != "CUSTOMIZE":
                _navigate_back()
            return
        if focused_target == "SYSTEM" and focus_panel.visible:
            _tap_system_control(point)
        elif focused_target == "DATA ARCHIVE" and focus_panel.visible:
            _tap_archive_record(point)
        elif in_customize:
            _tap_equipment_control(point)
        elif focused_target == "DEPLOYMENT" and focus_panel.visible:
            _tap_deployment_boss(point)
        elif focused_target == "TRAINING" and focus_panel.visible:
            var action_rect := Rect2(focus_panel.position + action_panel.position,
                action_panel.size)
            if action_rect.has_point(point):
                _start_training()
            else:
                _tap_training_control(point)
        return
    var polys: Dictionary = outline.get("polygons")
    # Front terminals win if the projections overlap a distant module.
    for candidate in ["TRAINING", "SYSTEM", "CUSTOMIZE", "DATA ARCHIVE", "DEPLOYMENT"]:
        if not polys.has(candidate):
            continue
        # Each 3D object may have multiple disjoint contour islands.
        var contours: Array = polys[candidate]
        for poly in contours:
            if Geometry2D.is_point_in_polygon(point, poly):
                _select_target(candidate)
                return
            # Small reach tolerance for thumb input, without a huge bounding
            # box that could accidentally select the far gate instead.
            if _polygon_bounds(poly).grow(9.0).has_point(point):
                _select_target(candidate)
                return
    # Ignore taps on non-interactive room geometry or empty floor.
    # Exiting NEXUS requires the explicit EXIT TO BASE control or Android Back.
    return

func _enter_base() -> void:
    if _mission_departing():
        return
    _save_nexus_ambience()
    if get_tree().root.get_node_or_null("NexusExitTransition") != null or get_tree().root.get_node_or_null("NexusEntryTransition") != null:
        return
    if is_instance_valid(camera_angle_editor) and camera_angle_editor.has_method("open_mode") and bool(camera_angle_editor.get("active")):
        camera_angle_editor.call("close_mode")
    if is_instance_valid(placement_editor) and placement_editor.has_method("open_mode") and bool(placement_editor.get("active")):
        placement_editor.call("close_mode")
    # Explicit EXIT TO BASE must not be blocked by an interrupted tween.
    if focus_tween != null and focus_tween.is_valid():
        focus_tween.kill()
    if customize_entrance_tween != null and customize_entrance_tween.is_valid():
        customize_entrance_tween.kill()
    in_transition = false
    nexus_transition_elapsed = 0.0
    # Keep the current camera pose; only the root black overlay animates.
    SeraSave.requested_nexus_target = ""
    var transition := NexusExitTransition.new()
    transition.name = "NexusExitTransition"
    get_tree().root.add_child(transition)
    transition.run(self, _nexus_bgm_player, BASE_SCENE)

func _polygon_bounds(poly: PackedVector2Array) -> Rect2:
    var left := poly[0].x
    var right := poly[0].x
    var top := poly[0].y
    var bottom := poly[0].y
    for p in poly:
        left = minf(left, p.x)
        right = maxf(right, p.x)
        top = minf(top, p.y)
        bottom = maxf(bottom, p.y)
    return Rect2(Vector2(left, top), Vector2(right - left, bottom - top))

func _select_target(target_name: String) -> void:
    if in_transition or _rack_phase != RackPhase.IDLE or not focus_views.has(target_name):
        return
    if target_name == "CUSTOMIZE":
        outline.hide()
        _rack_elapsed = 0.0
        _rack_phase = RackPhase.ZOOM_IN
    _begin_target_focus(target_name)


func _begin_target_focus(target_name: String) -> void:
    focused_target = target_name
    explore_panel.visible = target_name != "CUSTOMIZE"
    _nexus_set_room_mark_visible(false)
    if nexus_room_motion != null:
        nexus_room_motion.set_deployment_open(target_name == "DEPLOYMENT")
        nexus_room_motion.set_customize_scan_parked(target_name == "CUSTOMIZE")
    # Blue-white selection ink belongs to the overview only. Keep its
    # hit polygons available but hide the CanvasItem before camera movement.
    outline.hide()
    outline.set("active_target", target_name)
    _update_projected_silhouettes()
    outline.queue_redraw()
    in_transition = true
    var view: Dictionary = focus_views[target_name]
    var eye: Vector3 = view["eye"]
    var look: Vector3 = view["look"]
    # Unlike orbital position, optical-axis roll cannot be inferred from
    # eye/look alone. Restore it for each visit, without loading/model editing.
    var roll_deg: float = float(view.get("roll_deg", 0.0))
    if not view.has("roll_deg") and not (target_name == "CUSTOMIZE" and CUSTOMIZE_SPECIAL_PRESENTATION_ENABLED):
        var saved_camera: Dictionary = NexusPlacementStore.read(
            "nexus/camera/" + target_name)
        roll_deg = float(saved_camera.get("roll_deg", roll_deg))
    view["roll_deg"] = roll_deg
    focus_views[target_name] = view
    var focus_basis: Basis = Basis.looking_at(look - eye, Vector3.UP)
    focus_basis = focus_basis * Basis(Vector3.FORWARD, deg_to_rad(roll_deg))
    var aim_pose := Transform3D(focus_basis, eye)
    if target_name == "CUSTOMIZE" and not CUSTOMIZE_SPECIAL_PRESENTATION_ENABLED:
        customize_display_mode = 0
        _refresh_customize_mode_tabs()
    if target_name == "CUSTOMIZE" and CUSTOMIZE_SPECIAL_PRESENTATION_ENABLED:
        # The model needs its fitted target in the *destination* camera frame.
        # Temporarily use that frame only for geometry calculations, then
        # restore the real camera before either Tween starts this same tap.
        var previous_camera_pose: Transform3D = cam.transform
        var previous_camera_fov: float = cam.fov
        customize_transition_start_camera_pose = cam.global_transform
        customize_transition_start_camera_fov = previous_camera_fov
        cam.transform = aim_pose
        cam.fov = DisplayProfile.vertical_fov(float(view["fov"]),
            get_viewport().get_visible_rect().size)
        _show_customization_preview()
        cam.transform = previous_camera_pose
        cam.fov = previous_camera_fov
        _update_projected_silhouettes()
    _move_camera(aim_pose, DisplayProfile.vertical_fov(float(view["fov"]),
        get_viewport().get_visible_rect().size), _focus_arrived.bind(target_name))

func _focus_arrived(target_name: String) -> void:
    if focused_target != target_name:
        return
    # Either tween may finish first. Finalize the CUSTOMIZE model and reveal
    # the backdrop only after BOTH are finished, not at the early 0.26s mark.
    if target_name == "CUSTOMIZE" and customize_preview_active:
        if customize_entrance_tween == null or not customize_entrance_tween.is_valid():
            _customization_entrance_arrived(customize_preview_final_world)
    else:
        in_transition = false
    back_panel.visible = true
    focus_title.text = "" if target_name == "CUSTOMIZE" else target_name
    LaboSkin.refresh_name_underline(focus_title)
    # SYSTEM edits save files; DATA ARCHIVE displays read-only records.
    system_fps_options_open = false
    _set_system_visible(target_name == "SYSTEM")
    _set_archive_records_visible(target_name == "DATA ARCHIVE")
    if target_name == "DATA ARCHIVE":
        archive_record_tab = 0
        _refresh_archive_records()
    if target_name == "SYSTEM":
        _load_system_lock_preference()
        system_pending_action = ""
        system_pending_slot = 0
        _reset_system_confirmation_blink()
        system_message = ""
        _refresh_system_controls()
    action_label.text = ">>  TRAINING START  <<" if target_name == "TRAINING" else ""
    action_panel.visible = target_name == "TRAINING"
    if target_name == "TRAINING":
        training_settings = TrainingDefaults.load_defaults()
        _refresh_training_controls()
        training_start_pulse = 0.0
    _set_training_visible(target_name == "TRAINING")
    _set_deployment_visible(target_name == "DEPLOYMENT")
    _layout_hud()
    focus_panel.visible = target_name != "CUSTOMIZE" or customize_display_mode == 1
    customize_right_panel.visible = target_name == "CUSTOMIZE"
    if outline_debug_button != null:
        outline_debug_button.visible = target_name == "CUSTOMIZE"
    if target_name != "CUSTOMIZE":
        _hide_outline_debug()
    if target_name == "CUSTOMIZE":
        _refresh_equipment_controls()
        _inspect_customization_part(customize_part_preview_slot)
        _set_customize_mode(customize_display_mode)
        _layout_single_part_preview()
    elif customize_single_part_preview != null:
        customize_single_part_preview.visible = false
        customize_body_rotate_cue.visible = false
    _refresh_focus_device_visibility()

func _return_to_overview() -> void:
    if in_transition or focused_target.is_empty() or _rack_phase != RackPhase.IDLE:
        return
    if focused_target == "CUSTOMIZE":
        _rack_phase = RackPhase.ZOOM_OUT
    _begin_overview_return()


func _refresh_focus_device_visibility() -> void:
    if _r6 == null or focused_target.is_empty() or in_transition:
        return
    if is_instance_valid(camera_angle_editor) and bool(camera_angle_editor.get("active")):
        return
    _r6.cull_focus_devices(cam, focused_target)


func _begin_overview_return() -> void:
    # Restore before the first camera-tween step, not after the device enters
    # the shot. The outline viewport observes the same source visibility.
    if _r6 != null:
        _r6.restore_focus_devices()
    if is_instance_valid(camera_angle_editor) and camera_angle_editor.has_method("open_mode") and bool(camera_angle_editor.get("active")):
        camera_angle_editor.call("close_mode")
    if nexus_room_motion != null:
        nexus_room_motion.set_deployment_open(false)
    _set_single_part_preview_fullscreen(false)
    _clear_customization_part_glow()
    # Keep selection ink hidden throughout the return camera tween.
    outline.set("active_target", "")
    outline.queue_redraw()
    # Hide the matte blue-grey grid on the Back press itself,
    # before either the model or camera Tween gets its first frame.
    if focused_target == "CUSTOMIZE":
        for room_visual in nexus_room_visuals:
            room_visual.show()
        if is_instance_valid(sera_display_rig):
            sera_display_rig.visible = true
        if customize_glow_quad != null:
            customize_glow_quad.visible = false
        if customize_mode_bar != null:
            customize_mode_bar.visible = false
        if customize_fullbody_preview_frame != null:
            customize_fullbody_preview_frame.visible = false
        _set_customization_camera_projection(false)
        # Keep an existing stand and its detached weapons in the same world
        # pose across the return zoom. Single-part mode may have hidden it.
        if not _weapon_rack.visible:
            _build_floor_rack()
    in_transition = true
    _close_customization_part_picker()
    customize_part_touch_id = -1
    customize_part_mouse_drag = false
    if customize_single_part_preview != null:
        customize_single_part_preview.set_preview_active(false)
        customize_single_part_preview.visible = false
    if customize_body_rotate_cue != null:
        customize_body_rotate_cue.visible = false
    focus_panel.visible = false
    customize_right_panel.visible = false
    _hide_outline_debug()
    if outline_debug_button != null:
        outline_debug_button.visible = false
    if customize_stats_panel != null:
        customize_stats_panel.visible = false
    if customize_stats_scroll != null:
        customize_stats_scroll.visible = false
    if customize_part_stats_panel != null:
        customize_part_stats_panel.visible = false
    _set_training_visible(false)
    _set_deployment_visible(false)
    _set_system_visible(false)
    _set_archive_records_visible(false)
    system_pending_action = ""
    system_pending_slot = 0
    _reset_system_confirmation_blink()
    back_panel.visible = false
    if focused_target == "CUSTOMIZE" and customize_preview_active:
        # Both movements begin on the same Back-button press.
        _begin_customization_retraction()
        _move_camera(overview_pose, overview_fov, _overview_arrived)
    else:
        _restore_customization_preview()
        _move_camera(overview_pose, overview_fov, _overview_arrived)

func _overview_arrived() -> void:
    _set_customization_camera_projection(false)
    # The SERA retraction now finishes at 0.26s; keep its model aligned to the
    # moving camera until 0.30s. Only then restore the exact stand transform.
    if focused_target == "CUSTOMIZE" and customize_preview_active:
        if customize_entrance_tween != null and customize_entrance_tween.is_valid():
            return
        _restore_customization_preview()
    in_transition = false
    explore_panel.visible = true
    if focused_target == "CUSTOMIZE":
        if is_instance_valid(nexus_room_motion):
            nexus_room_motion.set_customize_scan_parked(false)
        _layout_nexus_diag()
    focused_target = ""
    _nexus_set_room_mark_visible(true)
    outline.set("hide_customize_preview_outline", false)
    _update_projected_silhouettes()
    _flush_selection_pose()
    if _rack_phase == RackPhase.IDLE:
        outline.show()
    outline.queue_redraw()

func _advance_rack_slide(delta: float) -> void:
    if _rack_phase == RackPhase.IDLE:
        return
    if _rack_phase == RackPhase.ZOOM_IN:
        if not in_transition:
            _rack_phase = RackPhase.SLIDE_IN
            _rack_elapsed = 0.0
        return
    if _rack_phase == RackPhase.ZOOM_OUT:
        if in_transition:
            return
        _rack_phase = RackPhase.SLIDE_OUT
        _rack_elapsed = 0.0
        delta = 0.0
    _rack_elapsed += delta
    var t := clampf(_rack_elapsed / 0.16, 0.0, 1.0) if _weapon_rack.visible else 1.0
    var eased := smoothstep(0.0, 1.0, t)
    _rack_fraction = eased if _rack_phase == RackPhase.SLIDE_IN else 1.0 - eased
    _weapon_rack.slide_horizontal(_rack_fraction)
    if t < 1.0:
        return
    if _rack_phase == RackPhase.SLIDE_IN:
        _rack_phase = RackPhase.IDLE
        _layout_hud()
    else:
        _rack_phase = RackPhase.IDLE
        # Overview hit polygons must correspond to the restored world pose.
        _capture_overview_rack_selection()
        _update_projected_silhouettes()
        _flush_selection_pose()
        outline.show()
        outline.queue_redraw()


func _move_camera(destination: Transform3D, next_fov: float, arrived: Callable) -> void:
    if focus_tween != null and focus_tween.is_valid():
        focus_tween.kill()
    var start_pose := cam.transform
    var start_fov := cam.fov
    focus_tween = create_tween()
    focus_tween.pause()
    var customize := focused_target == "CUSTOMIZE"
    focus_tween.set_trans(Tween.TRANS_SINE if customize else Tween.TRANS_CUBIC)
    focus_tween.set_ease(Tween.EASE_IN_OUT if customize else Tween.EASE_OUT)
    focus_tween.tween_method(_apply_camera_transition.bind(start_pose, destination,
        start_fov, next_fov), 0.0, 1.0, 0.30 if customize else CAMERA_TRANSITION_SECONDS)
    focus_tween.finished.connect(func() -> void:
        focus_tween = null
        arrived.call())

func _apply_camera_transition(progress: float, from_pose: Transform3D,
        to_pose: Transform3D, from_fov: float, to_fov: float) -> void:
    cam.transform = from_pose.interpolate_with(to_pose, progress)
    cam.fov = lerpf(from_fov, to_fov, progress)
    # Model Tween typically executes first. Reproject after camera movement
    # so the torso cannot lag one camera frame and bend the perceived path.
    if customize_motion_active and customize_preview_active:
        _apply_customization_entrance(customize_motion_progress,
            customize_motion_start_local, customize_motion_end_local,
            customize_motion_start_fov, customize_motion_end_fov)
    _update_projected_silhouettes()

func _start_training() -> void:
    if focused_target != "TRAINING" or in_transition or _training_launch_queued:
        return
    # Finish ScreenTouch/MouseButton dispatch on the live NEXUS SubViewport first.
    _training_launch_queued = true
    _commit_training_start.call_deferred()


func _commit_training_start() -> void:
    if not _training_launch_queued or not is_inside_tree():
        return
    var err: Error = get_tree().change_scene_to_file(TRAINING_SCENE)
    if err != OK:
        _training_launch_queued = false
        push_error("Nexus training scene load failed (%d)" % err)
