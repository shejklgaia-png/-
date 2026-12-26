extends Node3D

const PlacementStore = preload("res://scripts/sera_placement_store.gd")
const Edition = preload("res://scripts/sera_edition.gd")

signal power_board_requested
const BaseMaterials = preload("res://scripts/sera_base_materials.gd")
const ScrapRecovery = preload("res://scripts/sera_scrap_recovery.gd")
const RecoveryEconomy = preload("res://scripts/sera_validation_economy.gd")
var recovery_goal_bonus: int = 2
var recovery_view: String = "workbench"
var recovery_family: String = "scrap"
var recovery_gear_goal: String = ""
var recovery_target_drafts: Dictionary = {}
var recovery_boss: String = "bittaran"
var recovery_plan: Array = []
var recovery_notice: String = ""
var recovery_inspect_stage: int = -1
var recovery_drafts: Dictionary = {}
const BaseArchitecture = preload("res://scripts/sera_base_architecture.gd")
const WorldMonitors = preload("res://scripts/sera_world_monitor_textures.gd")
const IconAtlas = preload("res://scripts/sera_item_icons.gd")
const EquipmentPreview = preload("res://tools/equipment_intake/godot_preview.gd")
const WarehouseDetailPopup = preload("res://scripts/sera_warehouse_detail_popup.gd")
const RotateMark = preload("res://scripts/sera_rotatable_mark.gd")
const PrototypeCatalog = preload("res://scripts/sera_prototype_catalog.gd")
const LaboSkin = preload("res://scripts/sera_labo_round_skin.gd")
const MarkIcon = preload("res://scripts/sera_mark_icon.gd")
const SeraFontDiag = preload("res://scripts/sera_font_diagnostics.gd")
const LaboTouchScroll = preload("res://scripts/sera_labo_touch_scroll.gd")
const WarehouseGrid = preload("res://scripts/sera_warehouse_grid.gd")
const Affixes = preload("res://scripts/sera_craft_affixes.gd")
const LaboStats = preload("res://scripts/sera_labo_stats.gd")
const StatUI = preload("res://scripts/sera_status_column_ui.gd")
const PreviewRim = preload("res://scripts/sera_tech_preview_frame.gd")
const WarehouseStatsTable = preload("res://scripts/sera_warehouse_stats_table.gd")
const LaboMaterialCardScene = preload("res://ui/labo/LaboMaterialCard.tscn")
const LaboEquipmentCardScene = preload("res://ui/labo/LaboEquipmentCard.tscn")
const LaboSectionTabScene = preload("res://ui/labo/LaboSectionTab.tscn")
# Shared portrait touch-target scale (Godot Control pixels, no extra sprites).
const LABO_NAV_HEIGHT: float = 64.0
const LABO_SLOT_HEIGHT: float = 58.0
const LABO_BACK_HEIGHT: float = 66.0
const LABO_CONFIRM_HEIGHT: float = 70.0
const LABO_CRAFT_CARD_HEIGHT: float = 160.0
const CRAFT_CATALOG_SLOTS: int = 20
const LABO_CONVERSION_HEIGHT: float = 84.0
const MATERIAL_CARD_HEIGHT: float = 108.0
const MATERIAL_ICON_WIDTH: int = 54
## Orthographic 720x1280 projected arrangement: upper NEXUS, central LABO,
## six independent facilities in staggered left/right columns. World coordinates
## staggered toward the camera without forming rigid rows, keeping a loose center.
## Base field architecture: LABO is one building; resources, power and construction
## are independent physical machines. NEXUS remains in the parent scene.
## Five vertically staggered rows create more screen-space separation while
## keeping all models, dedicated slab origins, tap targets and physical doors
## synchronized; world coordinates are chosen along the 27-degree camera axis.
const FACILITY_SPECS = [
    {"id": "LABO", "name": "LABO", "at": Vector3(7.15, 0.0, 6.95),
        "size": Vector3(4.25, 4.1, 4.35), "subtitle": "Shell / OS / スロット開発"},
    {"id": "SCRAP_COLLECTOR", "name": "回収機", "at": Vector3(9.95, 0.0, 22.18),
        "size": Vector3(2.35, 2.55, 2.25), "subtitle": "スクラップ収集"},
    {"id": "SMELTER", "name": "精製装置", "at": Vector3(-12.61, 0.0, -7.70),
        "size": Vector3(2.40, 2.85, 2.40), "subtitle": "素材の精製"},
    {"id": "RECYCLER", "name": "分解装置", "at": Vector3(-1.85, 0.0, -14.73),
        "size": Vector3(2.45, 2.55, 2.35), "subtitle": "不要素材の分解"},
    {"id": "GENERATOR", "name": "電力制御施設", "at": Vector3(7.37, 0.0, -3.57),
        "size": Vector3(2.40, 3.10, 2.25), "subtitle": "電力・素材・熱の回路制御"},
    {"id": "STORAGE", "name": "資材保管庫", "at": Vector3(-3.43, 0.0, 3.92),
        "size": Vector3(2.45, 2.15, 2.30), "subtitle": "資源の保管"},
    {"id": "BUILD_TERMINAL", "name": "建設端末", "at": Vector3(19.49, 0.0, 15.88),
        "size": Vector3(2.10, 2.55, 2.10), "subtitle": "拠点の建設・拡張"}
]

var facility_nodes: Dictionary = {}
var facility_tags: Dictionary = {}
var modal: Control
var modal_panel: PanelContainer
var terminal_code: Label
var module_caption: Label
var module_status: Label
var modal_title: Label
var warehouse_header_marks: HBoxContainer
var warehouse_detail_popup: Control
var craft_rotate_cue: Control
var modal_body: Label
var modal_actions: VBoxContainer
var item_layer: Control
var actions_area: PanelContainer
var actions_scroll: ScrollContainer
var pending_confirmation: Callable = Callable()
var confirmation_overlay: Control
var confirmation_panel: PanelContainer
var confirmation_text: Label
var confirmation_title: Label
var confirmation_system: Label
var confirmation_subtitle: Label
var confirmation_prompt: Label
var confirmation_craft_card: PanelContainer
var confirmation_preview_square: AspectRatioContainer
var confirmation_phase: Label
var confirmation_item_icon: TextureRect
var confirmation_preview_host: SubViewportContainer
var confirmation_preview_viewport: SubViewport
var confirmation_preview_scene: Node3D
var confirmation_item_name: Label
var confirmation_item_slot: Label
var confirmation_item_stats: Label
var confirmation_stat_rows: Array[Dictionary] = []
var confirmation_accept_button: Button
var craft_slot: String = "head"
var warehouse_notice: String = ""
var warehouse_bulk_selecting: bool = false
var warehouse_bulk_selection: Dictionary = {}
var warehouse_bulk_button: Button
var warehouse_bulk_cancel: Button
var warehouse_visible_count: int = 0
var warehouse_section: String = "materials"
var warehouse_slot: String = "head"
var owned_blueprint: String = ""
var owned_page: int = 0
var section_tabs: HBoxContainer
var active_key: String = ""
var field_tags_enabled: bool = true
var selected_prototype: String = ""
var prototype_notice: String = ""
var conversion_mode: int = 0
var conversion_family: String = "scrap"
var conversion_batches: int = 1
var conversion_notice: String = ""
# All twelve material names and the recipe's source/target names use one size.
var _uniform_material_name_size: int = 16
var page: String = ""
var generator_rotor: Node3D
var diagnostic_button: Button
var diagnostic_readout: Label
var font_diag_button: Button
var font_diag_overlay: Control
var font_diag_report: Label
var font_diag_copy_button: Button
var diag_section: String = ""
var diag_stage: String = "initial"
var diag_expected: int = 0
var diag_created: int = 0
var diag_icon_count: int = 0
var diag_update_timer: float = 0.0
var diag_header_taps: int = 0
var diag_last_header_tap_ms: int = 0
var hero_frame: Control
var hero_reset_icon: Control
var hero_rotate_icon: Control
var hero_touches: Dictionary = {}
var hero_reset_touches: Dictionary = {}
var hero_mouse_drag: bool = false
var hero_mouse_last: Vector2 = Vector2.ZERO
var hero_host: SubViewportContainer
var hero_viewport: SubViewport
var _labo_preview_pixel_surfaces: Dictionary = {}
var hero_stage: Node3D
const HERO_SCENE_PATH := "res://scenes/labo_hero_stage.tscn"
const HERO_PREWARM_KEYS: Array[String] = ["LABO", "SMELTER", "STORAGE"]
var hero_load_requested: bool = false
var hero_scene_resource: PackedScene
# Static craft/refinery cards retain native controls, artwork and signal bindings.
var resident_card_pages: Dictionary = {}
var card_cache_root: Control
var resident_warehouse_grids: Dictionary = {}
const ModelPlacement = preload("res://scripts/labo_model_placement.gd")
var texture_entry: Button
var texture_editor: Control
var model_entry: Button
var model_editor: Control
var angle_entry: Button
var angle_overlay: Control
var angle_status: Label
var angle_buttons: Dictionary = {}
var angle_active: bool = false
var angle_crate_was_visible: bool = true
var angle_look: Vector3 = Vector3.ZERO
var angle_distance: float = 6.0
var angle_yaw: float = 0.0
var angle_pitch: float = 0.0
var angle_fov: float = 60.0
var angle_pointer: int = -999
var angle_last: Vector2 = Vector2.ZERO

var defer_startup_build: bool = false

func _ready() -> void:
    name = "BaseFacilities"
    if not defer_startup_build:
        _build_facilities()

func build_startup(budget: Variant) -> void:
    for spec in FACILITY_SPECS:
        await budget.checkpoint("facility " + str(spec["id"]))
        await _build_station(spec, budget)

func _mat(tint: Color, emissive: bool = false) -> StandardMaterial3D:
    var material := StandardMaterial3D.new()
    material.albedo_color = tint
    material.metallic = 0.35
    material.roughness = 0.62
    if emissive:
        material.emission_enabled = true
        material.emission = tint
        material.emission_energy_multiplier = 1.3
    return material

func _box(parent: Node3D, title: String, at: Vector3, size: Vector3,
        tint: Color, glow: bool = false) -> MeshInstance3D:
    var node := MeshInstance3D.new()
    node.name = title
    var mesh := BoxMesh.new()
    mesh.size = size
    node.mesh = mesh
    node.material_override = _mat(tint, glow)
    node.position = at
    parent.add_child(node)
    return node

func _cylinder(parent: Node3D, title: String, at: Vector3, radius: float,
        height: float, tint: Color, glow: bool = false) -> MeshInstance3D:
    var node := MeshInstance3D.new()
    node.name = title
    var mesh := CylinderMesh.new()
    mesh.top_radius = radius
    mesh.bottom_radius = radius
    mesh.height = height
    mesh.radial_segments = 12
    node.mesh = mesh
    node.material_override = _mat(tint, glow)
    node.position = at
    parent.add_child(node)
    return node

func _build_facilities() -> void:
    for spec in FACILITY_SPECS:
        _build_station(spec)

func _build_station(spec: Dictionary, budget: Variant = null) -> void:
    var key: String = str(spec["id"])
    var root_node := Node3D.new()
    root_node.name = key
    # Include foundation, rotor, and independently authored geometry in
    # one BASE facility classification (4/0/3 + convex2).
    root_node.set_meta("sera_outline_role", "facility")
    root_node.position = spec["at"]
    add_child(root_node)
    facility_nodes[key] = root_node
    var foundation: MeshInstance3D = _box(root_node, "Foundation", Vector3(0, 0.16, 0),
        Vector3(float((spec["size"] as Vector3).x), 0.32,
            float((spec["size"] as Vector3).z)), Color("#46535c"))
    foundation.rotation.y = BaseArchitecture.facility_yaw_radians(key)
    # All seven stations now have separately authored industrial geometry.
    if budget != null:
        await BaseArchitecture.build_facility(root_node, key, budget)
    else:
        BaseArchitecture.build_facility(root_node, key)
    # Keep the generator's existing rotor animation after the geometry swap.
    if key == "GENERATOR":
        generator_rotor = Node3D.new()
        generator_rotor.name = "EnergyRotor"
        var rotor_yaw: float = BaseArchitecture.facility_yaw_radians(key)
        generator_rotor.position = Basis(Vector3.UP, rotor_yaw) * Vector3(-0.60, 2.15, -0.34)
        generator_rotor.rotation.y = rotor_yaw
        root_node.add_child(generator_rotor)
        _box(generator_rotor, "RotorHub", Vector3.ZERO,
            Vector3(0.22, 0.15, 0.22), Color("#576d79"))
        for spoke in range(4):
            var spin: float = float(spoke) * PI * 0.5
            var vane: MeshInstance3D = _box(generator_rotor, "RotorBlade",
                Basis(Vector3.UP, spin) * Vector3(0.22, 0, 0),
                Vector3(0.30, 0.05, 0.09), Color("#8db7c4"))
            vane.rotation.y = spin
    var sign := Label3D.new()
    sign.name = "FacilitySign"
    sign.text = str(spec["name"])
    sign.font = LaboSkin.ui_font()
    # The HUD owns the sole name label in the FOV-free BASE overview.
    # Keep the 3D sign node for prefab hierarchy/diagnostics, but avoid
    # two superimposed captions at small portrait screen sizes.
    sign.visible = false
    sign.font_size = 70
    sign.pixel_size = 0.006
    sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
    sign.modulate = Color("#c0eff9")
    sign.position = Vector3(0.0, float((spec["size"] as Vector3).y) + 0.28, 0.0)
    root_node.add_child(sign)
    WorldMonitors.attach_facility(root_node, key)

func _build_labo(parent: Node3D) -> void:
    _box(parent, "LaboratoryHall", Vector3(0, 1.70, 0),
        Vector3(3.88, 3.05, 3.85), Color("#526677"))
    _box(parent, "Roof", Vector3(0, 3.44, 0),
        Vector3(4.25, 0.38, 4.22), Color("#20394a"))
    _box(parent, "FrontEntrance", Vector3(0, 1.15, 2.01),
        Vector3(1.48, 2.13, 0.18), Color("#122b3b"))
    _box(parent, "FrontLight", Vector3(0, 2.31, 2.14),
        Vector3(1.84, 0.16, 0.10), Color("#76e5dd"), true)
    for side in [-1.0, 1.0]:
        _box(parent, "SidePanel", Vector3(side * 1.80, 1.6, 0.0),
            Vector3(0.13, 2.30, 2.60), Color("#344b5d"))
        _cylinder(parent, "CoolantTank", Vector3(side * 1.20, 3.85, -0.55),
            0.42, 0.90, Color("#6d93a5"))
        _box(parent, "LabWindow", Vector3(side * 1.00, 2.15, 1.99),
            Vector3(0.50, 0.48, 0.08), Color("#4bc0cc"), true)

func _build_scrap_collector(parent: Node3D) -> void:
    _box(parent, "CollectorBody", Vector3(0, 0.65, 0),
        Vector3(1.80, 1.00, 1.50), Color("#657180"))
    for side in [-1.0, 1.0]:
        _box(parent, "GrabberArm", Vector3(side * 0.85, 1.33, -0.25),
            Vector3(0.21, 1.40, 0.25), Color("#b8a275"))
        _box(parent, "GrabberClaw", Vector3(side * 0.70, 1.98, -0.20),
            Vector3(0.50, 0.18, 0.20), Color("#c5c9ce"))
    _box(parent, "Hopper", Vector3(0, 1.35, 0.44),
        Vector3(1.22, 0.53, 0.68), Color("#2c4251"))
    _box(parent, "ReadyLamp", Vector3(0, 1.72, 0.54),
        Vector3(0.42, 0.08, 0.21), Color("#66dfe0"), true)

func _build_smelter(parent: Node3D) -> void:
    _box(parent, "Furnace", Vector3(0, 1.00, 0),
        Vector3(1.72, 1.80, 1.74), Color("#38404b"))
    _box(parent, "FurnaceMouth", Vector3(0, 0.97, 0.93),
        Vector3(1.04, 0.80, 0.13), Color("#f17f3e"), true)
    _box(parent, "HeatShield", Vector3(0, 1.90, 0),
        Vector3(2.10, 0.25, 2.00), Color("#76818b"))
    for side in [-1.0, 1.0]:
        _cylinder(parent, "ExhaustStack", Vector3(side * 0.60, 2.17, -0.48),
            0.25, 1.20, Color("#546475"))

func _build_recycler(parent: Node3D) -> void:
    _box(parent, "RecyclingHull", Vector3(0, 0.78, 0),
        Vector3(2.10, 1.18, 1.70), Color("#64717b"))
    _box(parent, "InputPort", Vector3(0, 1.46, 0),
        Vector3(1.30, 0.30, 1.20), Color("#223240"))
    for side in [-1.0, 1.0]:
        var roller := _cylinder(parent, "CrusherRoller", Vector3(side * 0.37, 1.63, 0),
            0.27, 1.10, Color("#a6b2b8"))
        roller.rotation_degrees.z = 90.0
    _box(parent, "OutputTray", Vector3(0, 0.42, 1.13),
        Vector3(1.30, 0.18, 0.65), Color("#3fc1d3"), true)

func _build_generator(parent: Node3D) -> void:
    _box(parent, "GeneratorFoot", Vector3(0, 0.42, 0),
        Vector3(1.85, 0.55, 1.84), Color("#4b5d6f"))
    _cylinder(parent, "CoreCasing", Vector3(0, 1.35, 0),
        0.62, 1.55, Color("#3f6375"))
    _cylinder(parent, "EnergyCore", Vector3(0, 1.37, 0),
        0.43, 1.28, Color("#44cbe2"), true)
    generator_rotor = Node3D.new()
    generator_rotor.name = "EnergyRotor"
    generator_rotor.position = Vector3(0, 2.24, 0)
    parent.add_child(generator_rotor)
    for index in range(4):
        var blade := _box(generator_rotor, "RotorBlade", Vector3(0.58, 0, 0),
            Vector3(0.90, 0.14, 0.20), Color("#c0d5dc"))
        blade.rotation.y = float(index) * PI * 0.5
        # Put each blade at the rotated radial position.
        blade.position = Basis(Vector3.UP, float(index) * PI * 0.5) * Vector3(0.58, 0, 0)
    _box(parent, "EnergyStatus", Vector3(0, 2.62, 0),
        Vector3(0.40, 0.12, 0.40), Color("#64e4c9"), true)

func _build_storage(parent: Node3D) -> void:
    _box(parent, "StorageDeck", Vector3(0, 0.27, 0),
        Vector3(2.13, 0.24, 1.88), Color("#657383"))
    for i in range(3):
        for j in range(2):
            _box(parent, "CargoCase", Vector3(-0.67 + i * 0.67,
                0.76 + j * 0.67, 0),
                Vector3(0.62, 0.61, 1.25), Color("#4b6475"))
            _box(parent, "CargoStripe", Vector3(-0.67 + i * 0.67,
                0.76 + j * 0.67, 0.64),
                Vector3(0.42, 0.09, 0.035), Color("#d0a85a"))

func _build_construction(parent: Node3D) -> void:
    _box(parent, "TerminalPole", Vector3(0, 0.99, 0),
        Vector3(0.52, 1.60, 0.52), Color("#4f6577"))
    _box(parent, "BuildDisplay", Vector3(0, 1.77, 0.26),
        Vector3(1.58, 0.90, 0.22), Color("#22374b"))
    _box(parent, "DisplayGlow", Vector3(0, 1.80, 0.39),
        Vector3(1.31, 0.65, 0.06), Color("#38b8dd"), true)
    _cylinder(parent, "PlanningAntenna", Vector3(0.58, 2.24, -0.20),
        0.055, 0.70, Color("#a6b7c2"))
    _box(parent, "BuildPad", Vector3(0, 0.29, 0.80),
        Vector3(1.72, 0.13, 0.80), Color("#687e8d"))

func _spec_for(key: String) -> Dictionary:
    for spec in FACILITY_SPECS:
        if str(spec["id"]) == key:
            return spec
    return {}

func _projected_bounds(camera: Camera3D, key: String) -> Rect2:
    var spec: Dictionary = _spec_for(key)
    if spec.is_empty() or not facility_nodes.has(key) or camera == null:
        return Rect2()
    var parent: Node3D = facility_nodes[key]
    var size: Vector3 = spec["size"]
    var body_orientation := Basis(Vector3.UP,
        BaseArchitecture.facility_yaw_radians(key))
    var low := Vector2(INF, INF)
    var high := Vector2(-INF, -INF)
    for x in [-size.x * 0.5, size.x * 0.5]:
        for y in [0.0, size.y + 0.6]:
            for z in [-size.z * 0.5, size.z * 0.5]:
                var vertex: Vector3 = parent.to_global(body_orientation * Vector3(x, y, z))
                if camera.is_position_behind(vertex):
                    continue
                var pixel: Vector2 = camera.unproject_position(vertex)
                low = Vector2(minf(low.x, pixel.x), minf(low.y, pixel.y))
                high = Vector2(maxf(high.x, pixel.x), maxf(high.y, pixel.y))
    if not is_finite(low.x) or not is_finite(high.x):
        return Rect2()
    return Rect2(low, high - low).grow(7.0)

func key_at(camera: Camera3D, pixel: Vector2) -> String:
    var nearest: String = ""
    var distance: float = INF
    for spec in FACILITY_SPECS:
        var key: String = str(spec["id"])
        if not _projected_bounds(camera, key).has_point(pixel):
            continue
        var center: Vector2 = camera.unproject_position(
            (facility_nodes[key] as Node3D).global_position +
            Vector3(0, float((spec["size"] as Vector3).y) * 0.5, 0))
        var test_distance: float = center.distance_squared_to(pixel)
        if test_distance < distance:
            distance = test_distance
            nearest = key
    return nearest

# Fit the largest readable Japanese glyphs into the existing touch targets.
# Seven part tabs stay one row; no ScrollContainer or per-frame allocation.
func _nav_font_size() -> int:
    # The top edge uses full uppercase Latin labels; reserve extra tracking
    # space instead of sizing for the old four-character Japanese text.
    var width: float = get_viewport().get_visible_rect().size.x
    return 20 if width < 540.0 else 23 if width < 720.0 else 24


func _section_label_font_size(button: Button) -> int:
    # EQUIPMENT is the longest navigation word. Keep it readable without
    # ellipsis; the other two tabs retain their stronger large-label scale.
    return mini(20, _nav_font_size()) if button.name == "TabCraft" else _nav_font_size()


func _layout_section_tabs() -> void:
    if section_tabs == null:
        return
    # Not inside the modal panel's VBox: the tabs are actually flush with
    # the screen's upper-left edge, hanging over the 3D header background.
    var available: float = get_viewport().get_visible_rect().size.x
    section_tabs.position = Vector2.ZERO
    section_tabs.size = Vector2(maxf(1.0, minf(540.0, available - 8.0)),
        LABO_NAV_HEIGHT + 20.0)
    for child in section_tabs.get_children():
        if child is Button:
            var tab: Button = child as Button
            if tab.name == "TabCraft":
                tab.text = "EQUIP" if available < 540.0 else "EQUIPMENT"
            tab.add_theme_font_size_override("font_size", _section_label_font_size(tab))

func _slot_font_size() -> int:
    var width: float = get_viewport().get_visible_rect().size.x
    # Two-character JP labels must remain inside seven non-scrolling buttons.
    return 18 if width < 520.0 else 21 if width < 720.0 else 22

func _material_card_font_size() -> int:
    var width: float = get_viewport().get_visible_rect().size.x
    # Two short lines (grade / family), one font size across all 12 cards.
    return 18 if width >= 590.0 else 16 if width >= 460.0 else 14

func _material_icon_side() -> float:
    var width: float = get_viewport().get_visible_rect().size.x
    # Retain breathing room for balanced left and text-gap padding.
    return 46.0 if width >= 590.0 else 40.0 if width >= 460.0 else 30.0


func _fit_material_titles(grid: VBoxContainer) -> void:
    # Measure both explicit lines of every grade/family label against the
    # narrowest card. Apply ONE shared size (no per-item shrinking).
    # Runs only after layout changes; no work is performed each frame.
    if not is_instance_valid(grid) or grid.is_queued_for_deletion() or (
            not grid.is_inside_tree()):
        return
    var titles: Array[Label] = []
    var minimum_width: float = INF
    for material_id in BaseMaterials.all_ids():
        var card: Button = grid.find_child(
            "MaterialIcon_" + str(material_id), true, false) as Button
        if card == null:
            return
        var label: Label = card.get_node_or_null(
            "CardContent/Row/TextStack/ItemTitle") as Label
        var art_dock: MarginContainer = card.get_node_or_null(
            "CardContent/Row/MaterialArtOffset") as MarginContainer
        if label == null or art_dock == null:
            return
        var row: HBoxContainer = art_dock.get_parent() as HBoxContainer
        var outer: MarginContainer = row.get_parent() as MarginContainer
        var available: float = minf(label.size.x,
            card.size.x - float(outer.get_theme_constant("margin_left")) -
            float(outer.get_theme_constant("margin_right")) -
            art_dock.get_combined_minimum_size().x -
            float(row.get_theme_constant("separation")))
        if available < 20.0:
            return
        titles.append(label)
        minimum_width = minf(minimum_width, available)
    var font: Font = LaboSkin.ui_font()
    var chosen: int = _material_card_font_size()
    while chosen > 10:
        var fits_every_name: bool = true
        for label in titles:
            for one_line in label.text.split("\n"):
                if font.get_string_size(one_line,
                        HORIZONTAL_ALIGNMENT_LEFT, -1.0, chosen).x > minimum_width - 1.0:
                    fits_every_name = false
                    break
            if not fits_every_name:
                break
        if fits_every_name:
            break
        chosen -= 1
    _uniform_material_name_size = chosen
    for label in titles:
        label.add_theme_font_size_override("font_size", chosen)
        LaboSkin.refresh_name_underline(label)


func attach_hud(hud: Control) -> void:
    for spec in FACILITY_SPECS:
        var tag := Label.new()
        tag.name = "FieldTag_" + str(spec["id"])
        tag.text = str(spec["name"])
        tag.add_theme_font_override("font", LaboSkin.ui_font())
        tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
        tag.add_theme_font_size_override("font_size", 17)
        tag.add_theme_color_override("font_color", Color("#dce4ea"))
        # Matte nameplates float ABOVE the equipment instead of drawing
        # bright text directly across its functional silhouette.
        var nameplate := StyleBoxFlat.new()
        nameplate.bg_color = Color(0.045, 0.095, 0.125, 0.93)
        nameplate.border_color = Color("#55798a")
        nameplate.border_width_bottom = 1
        nameplate.set_corner_radius_all(0)
        nameplate.content_margin_left = 8.0
        nameplate.content_margin_right = 8.0
        tag.add_theme_stylebox_override("normal", nameplate)
        tag.set_meta("FacilityNamePlate", true)
        LaboSkin.attach_name_underline(tag)
        tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
        hud.add_child(tag)
        facility_tags[str(spec["id"])] = tag
    modal = Control.new()
    modal.name = "FacilityModal"
    modal.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    modal.mouse_filter = Control.MOUSE_FILTER_STOP
    modal.visible = false
    hud.add_child(modal)
    var shade := ColorRect.new()
    shade.name = "DismissShade"
    shade.color = Color(0.006, 0.015, 0.026, 0.86)
    shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    shade.mouse_filter = Control.MOUSE_FILTER_STOP
    shade.gui_input.connect(_on_shade_input)
    modal.add_child(shade)
    modal_panel = PanelContainer.new()
    modal_panel.name = "FacilitySheet"
    modal_panel.anchor_left = 0.025
    modal_panel.anchor_top = 0.055
    modal_panel.anchor_right = 0.975
    modal_panel.anchor_bottom = 0.945
    modal_panel.mouse_filter = Control.MOUSE_FILTER_STOP
    # Cached gradient texture, no per-frame shader cost.
    modal_panel.add_theme_stylebox_override("panel", LaboSkin.panel_style())
    # A single common rounded native Button theme covers tabs, choices,
    # warehouse categories, conversion actions and Back without extra nodes.
    modal_panel.theme = LaboSkin.common_theme()
    modal.add_child(modal_panel)
    var padding := MarginContainer.new()
    padding.name = "FacilityPadding"
    for side in ["left", "right", "top", "bottom"]:
        padding.add_theme_constant_override("margin_" + side, 12)
    modal_panel.add_child(padding)
    var body := VBoxContainer.new()
    body.name = "FacilityContent"
    body.add_theme_constant_override("separation", 10)
    padding.add_child(body)
    # 30% of the visible portrait viewport. The actual 3D stage is created
    # lazily once and shared by LABO / SMELTER / RECYCLER / STORAGE.
    hero_frame = Control.new()
    hero_frame.name = "WorksiteCameraFrame"
    hero_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
    hero_frame.custom_minimum_size.y = get_viewport().get_visible_rect().size.y * 0.30
    hero_frame.visible = false
    body.add_child(hero_frame)
    hero_host = SubViewportContainer.new()
    hero_host.name = "LaboHero3D"
    hero_host.stretch = true
    hero_host.stretch_shrink = 1
    hero_host.mouse_filter = Control.MOUSE_FILTER_IGNORE
    hero_frame.add_child(hero_host)
    hero_host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    hero_rotate_icon = RotateMark.new()
    hero_rotate_icon.name = "WorksiteRotateCue"
    hero_frame.add_child(hero_rotate_icon)
    # The hanging section tabs overlap the top of the 3D preview.
    # Keep both camera cues at the bottom corners, inside the preview.
    hero_rotate_icon.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
    hero_rotate_icon.offset_left = 8.0
    hero_rotate_icon.offset_right = 36.0
    hero_rotate_icon.offset_top = -36.0
    hero_rotate_icon.offset_bottom = -8.0
    hero_reset_icon = Control.new()
    hero_reset_icon.name = "WorksiteCameraReset"
    hero_reset_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
    hero_frame.add_child(hero_reset_icon)
    hero_reset_icon.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
    hero_reset_icon.offset_left = -44.0
    hero_reset_icon.offset_right = -8.0
    hero_reset_icon.offset_top = -44.0
    hero_reset_icon.offset_bottom = -8.0
    hero_reset_icon.draw.connect(_draw_hero_camera_reset)
    var header_row := HBoxContainer.new()
    header_row.name = "FacilityHeaderRow"
    header_row.add_theme_constant_override("separation", 10)
    body.add_child(header_row)
    var header_accent := ColorRect.new()
    header_accent.name = "SectionHeaderAccent"
    header_accent.color = Color("#9cf0ed")
    header_accent.custom_minimum_size = Vector2(5, 32)
    header_accent.mouse_filter = Control.MOUSE_FILTER_IGNORE
    header_row.add_child(header_accent)
    modal_title = Label.new()
    modal_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    modal_title.add_theme_font_size_override("font_size", 32)
    modal_title.add_theme_color_override("font_outline_color", Color("#071522"))
    modal_title.add_theme_constant_override("outline_size", 1)
    modal_title.add_theme_font_override("font", LaboSkin.title_font())
    modal_title.add_theme_color_override("font_color", Color("#e4edf0"))
    modal_title.mouse_filter = Control.MOUSE_FILTER_STOP
    modal_title.gui_input.connect(_on_modal_title_input)
    header_row.add_child(modal_title)
    LaboSkin.attach_name_underline(modal_title)
    terminal_code = Label.new()
    terminal_code.name = "FacilitySystemTag"
    terminal_code.mouse_filter = Control.MOUSE_FILTER_IGNORE
    terminal_code.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
    terminal_code.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    terminal_code.add_theme_font_override("font", LaboSkin.tracked_data_font())
    terminal_code.add_theme_font_size_override("font_size", 13)
    terminal_code.add_theme_color_override("font_color", Color("#9bd5db"))
    header_row.add_child(terminal_code)
    # Persistent, low-cost status rail at the top-right of the warehouse
    # detail heading. Both icons are allocated once and only toggled by item.
    var detail_marks := HBoxContainer.new()
    detail_marks.name = "WarehouseDetailHeaderMarks"
    detail_marks.add_theme_constant_override("separation", 4)
    detail_marks.size_flags_vertical = Control.SIZE_SHRINK_CENTER
    detail_marks.mouse_filter = Control.MOUSE_FILTER_IGNORE
    detail_marks.visible = false
    for marker_kind in ["favorite", "junk"]:
        var detail_mark: Control = MarkIcon.new()
        detail_mark.name = ("WarehouseHeaderFavoriteMarkIcon"
            if marker_kind == "favorite" else "WarehouseHeaderJunkMarkIcon")
        detail_mark.set("kind", marker_kind)
        detail_mark.custom_minimum_size = Vector2(34.0, 34.0)
        detail_mark.size_flags_vertical = Control.SIZE_SHRINK_CENTER
        detail_mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
        detail_marks.add_child(detail_mark)
        detail_mark.visible = false
    header_row.add_child(detail_marks)
    warehouse_header_marks = detail_marks
    # Compact instrument strip underneath the main title; one-time UI nodes.
    var module_strip := HBoxContainer.new()
    module_strip.name = "FacilityModuleStrip"
    module_strip.custom_minimum_size.y = 27.0
    module_strip.add_theme_constant_override("separation", 8)
    body.add_child(module_strip)
    var module_rail := ColorRect.new()
    module_rail.name = "ModuleSignalRail"
    module_rail.color = Color("#8cece8")
    module_rail.custom_minimum_size = Vector2(24.0, 2.0)
    module_rail.size_flags_vertical = Control.SIZE_SHRINK_CENTER
    module_rail.mouse_filter = Control.MOUSE_FILTER_IGNORE
    module_strip.add_child(module_rail)
    module_caption = Label.new()
    module_caption.name = "ModuleCaption"
    module_caption.text = "01 / SHELL FABRICATION"
    module_caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    module_caption.add_theme_font_override("font", LaboSkin.tracked_data_font())
    module_caption.add_theme_font_size_override("font_size", 14)
    module_caption.add_theme_color_override("font_color", Color("#9dcbd4"))
    module_caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
    module_strip.add_child(module_caption)
    module_status = Label.new()
    module_status.name = "ModuleStatus"
    module_status.text = "SYSTEM / ONLINE"
    module_status.add_theme_font_override("font", LaboSkin.tracked_data_font())
    module_status.add_theme_font_size_override("font_size", 12)
    module_status.visible = get_viewport().get_visible_rect().size.x >= 580.0
    module_status.add_theme_color_override("font_color", Color("#80cfd2"))
    module_status.mouse_filter = Control.MOUSE_FILTER_IGNORE
    module_strip.add_child(module_status)
    diagnostic_button = Button.new()
    diagnostic_button.name = "UIDiagnosticToggle"
    diagnostic_button.text = "診断"
    diagnostic_button.visible = false
    diagnostic_button.custom_minimum_size = Vector2(78.0, 46.0)
    diagnostic_button.add_theme_font_size_override("font_size", 16)
    diagnostic_button.tooltip_text = "Android版Godotの一覧表示を診断"
    diagnostic_button.pressed.connect(_diag_toggle)
    header_row.add_child(diagnostic_button)
    font_diag_button = Button.new()
    font_diag_button.name = "UIFontDiagnosticToggle"
    font_diag_button.text = "FONT"
    font_diag_button.visible = false
    font_diag_button.custom_minimum_size = Vector2(67.0, 46.0)
    font_diag_button.add_theme_font_override("font", LaboSkin.tracked_display_font())
    font_diag_button.add_theme_font_size_override("font_size", 17)
    font_diag_button.tooltip_text = "Show actual Godot font loading on this device"
    font_diag_button.pressed.connect(_font_diag_toggle)
    header_row.add_child(font_diag_button)
    # Three fixed, lightweight native Buttons attach to the ACTUAL viewport
    # top-left, separate from the 3D/header/content VBox. The selected tongue
    # hangs 18px lower; the unselected tongues remain short and restrained.
    section_tabs = HBoxContainer.new()
    section_tabs.name = "FacilitySectionTabs"
    section_tabs.mouse_filter = Control.MOUSE_FILTER_PASS
    section_tabs.theme = LaboSkin.common_theme()
    section_tabs.add_theme_constant_override("separation", 3)
    section_tabs.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
    modal.add_child(section_tabs)
    var section_group := ButtonGroup.new()
    for entry in [
        {"id": "TabCraft", "label": "EQUIPMENT", "serial": "01", "target": "craft"},
        {"id": "TabMaterials", "label": "REFINERY", "serial": "02", "target": "materials"},
        {"id": "TabWarehouse", "label": "STORAGE", "serial": "03", "target": "warehouse"}
    ]:
        var button: Button = LaboSectionTabScene.instantiate() as Button
        button.name = str(entry["id"])
        button.text = str(entry["label"])
        button.toggle_mode = true
        button.button_group = section_group
        button.mouse_filter = Control.MOUSE_FILTER_STOP
        button.custom_minimum_size = Vector2(0.0, LABO_NAV_HEIGHT)
        button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        button.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
        button.alignment = HORIZONTAL_ALIGNMENT_CENTER
        button.add_theme_font_size_override("font_size", _nav_font_size())
        button.add_theme_font_override("font", LaboSkin.tracked_display_font())
        button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
        button.add_theme_color_override("font_color", Color("#b4cbd5"))
        button.add_theme_color_override("font_pressed_color", Color("#dceff3"))
        button.add_theme_color_override("font_hover_color", Color("#e2f0f5"))
        button.add_theme_color_override("font_hover_pressed_color", Color("#e2f0f5"))
        button.add_theme_stylebox_override("normal", LaboSkin.hanging_tab_style("normal"))
        button.add_theme_stylebox_override("hover", LaboSkin.hanging_tab_style("hover"))
        button.add_theme_stylebox_override("pressed", LaboSkin.hanging_tab_style("selected"))
        button.add_theme_stylebox_override("hover_pressed", LaboSkin.hanging_tab_style("selected"))
        button.add_theme_stylebox_override("focus", LaboSkin.hanging_tab_style("normal"))
        button.add_theme_stylebox_override("disabled", LaboSkin.hanging_tab_style("disabled"))
        # Tiny etched terminal address above the main label, not a separate
        # touchable layer. All three serial labels are allocated only once.
        var serial := Label.new()
        serial.name = "TabSerial"
        serial.text = str(entry["serial"])
        serial.position = Vector2(13.0, 5.0)
        serial.size = Vector2(34.0, 17.0)
        serial.mouse_filter = Control.MOUSE_FILTER_IGNORE
        serial.add_theme_font_override("font", LaboSkin.tracked_data_font())
        serial.add_theme_font_size_override("font_size", 12)
        serial.add_theme_color_override("font_color", Color("#adced6"))
        button.add_child(serial)
        var selected_mark := ColorRect.new()
        selected_mark.name = "SelectedTabMark"
        selected_mark.color = Color("#74e3ed")
        selected_mark.position = Vector2(5.0, 9.0)
        selected_mark.size = Vector2(8.0, 8.0)
        selected_mark.visible = false
        selected_mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
        button.add_child(selected_mark)
        button.pressed.connect(_switch_section.bind(str(entry["target"])))
        section_tabs.add_child(button)
    _layout_section_tabs()
    get_viewport().size_changed.connect(_layout_section_tabs)
    # The 3D viewport retains its own fixed 30% height in the body below.
    modal_body = Label.new()
    modal_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    modal_body.add_theme_font_size_override("font_size", 19)
    modal_body.add_theme_font_override("font", LaboSkin.ui_font())
    modal_body.add_theme_color_override("font_color", Color("#a9cbd3"))
    body.add_child(modal_body)
    # Keep text values for diagnostics, but remove gray instruction prose from
    # the LABO panel without disturbing the existing controller structure.
    modal_body.visible = false
    diagnostic_readout = Label.new()
    diagnostic_readout.name = "UIDiagnosticReadout"
    diagnostic_readout.visible = false
    diagnostic_readout.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    diagnostic_readout.add_theme_font_size_override("font_size", 12)
    diagnostic_readout.add_theme_color_override("font_color", Color("#fff0ae"))
    diagnostic_readout.mouse_filter = Control.MOUSE_FILTER_IGNORE
    body.add_child(diagnostic_readout)
    # Keep non-grid buttons immediately below the header and above the cards.
    # A vertical EXPAND here consumed the rest of the sheet on Android.
    actions_area = PanelContainer.new()
    actions_area.name = "FacilityActionsArea"
    actions_area.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
    actions_area.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
    body.add_child(actions_area)
    modal_actions = VBoxContainer.new()
    modal_actions.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    modal_actions.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
    modal_actions.add_theme_constant_override("separation", 9)
    actions_scroll = LaboTouchScroll.new()
    actions_scroll.name = "FacilityActionScroll"
    actions_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    actions_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
    actions_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
    actions_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
    actions_scroll.mouse_filter = Control.MOUSE_FILTER_STOP
    actions_area.add_child(actions_scroll)
    actions_scroll.add_child(modal_actions)
    actions_scroll.resized.connect(_recovery_schedule_fit)
    # The *same* VBoxContainer renders the known-working header tabs and
    # native item cards. No full-screen overlay, no manual pixel coordinates,
    # no nested scroll clipping. The container owns the sizing on Android.
    item_layer = VBoxContainer.new()
    item_layer.name = "FacilityItemLayer"
    item_layer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    item_layer.size_flags_vertical = Control.SIZE_EXPAND_FILL
    item_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
    body.add_child(item_layer)
    var expand_spacer := Control.new()
    expand_spacer.name = "FacilityRemainingSpace"
    expand_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
    expand_spacer.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
    body.add_child(expand_spacer)
    var close_button := Button.new()
    close_button.name = "CloseFacility"
    close_button.text = "‹   戻る"
    close_button.custom_minimum_size.y = LABO_BACK_HEIGHT
    close_button.add_theme_font_size_override("font_size", 23)
    close_button.add_theme_font_override("font", LaboSkin.control_font())
    close_button.alignment = HORIZONTAL_ALIGNMENT_LEFT
    _style_terminal_segment(close_button)
    var exit_tag := Label.new()
    exit_tag.name = "ExitKey"
    exit_tag.text = "EXIT / BACK"
    exit_tag.anchor_left = 1.0
    exit_tag.anchor_right = 1.0
    exit_tag.anchor_top = 0.5
    exit_tag.anchor_bottom = 0.5
    exit_tag.offset_left = -132.0
    exit_tag.offset_right = -15.0
    exit_tag.offset_top = -10.0
    exit_tag.offset_bottom = 10.0
    exit_tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
    exit_tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
    exit_tag.add_theme_font_override("font", LaboSkin.data_font())
    exit_tag.add_theme_font_size_override("font_size", 12)
    exit_tag.add_theme_color_override("font_color", Color("#82b9c4"))
    close_button.add_child(exit_tag)
    close_button.pressed.connect(navigate_back)
    var footer := HBoxContainer.new()
    footer.name = "FacilityFooter"
    footer.add_theme_constant_override("separation", 8)
    body.add_child(footer)
    close_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    footer.add_child(close_button)
    angle_entry = Button.new()
    angle_entry.name = "FacilityCameraAnglePlacement"
    angle_entry.text = "アングル正規配置"
    angle_entry.custom_minimum_size = Vector2(236, LABO_BACK_HEIGHT)
    angle_entry.add_theme_font_override("font", LaboSkin.ui_font())
    angle_entry.add_theme_font_size_override("font_size", 20)
    _style_terminal_segment(angle_entry)
    angle_entry.visible = false
    angle_entry.pressed.connect(_open_hero_angle)
    footer.add_child(angle_entry)
    model_entry = Button.new()
    model_entry.name = "FacilityModelPlacement"
    model_entry.text = "正規配置"
    model_entry.custom_minimum_size = Vector2(140, LABO_BACK_HEIGHT)
    model_entry.add_theme_font_override("font", LaboSkin.ui_font())
    model_entry.add_theme_font_size_override("font_size", 20)
    _style_terminal_segment(model_entry)
    model_entry.visible = false
    model_entry.pressed.connect(_open_hero_models)
    footer.add_child(model_entry)
    texture_entry = Button.new()
    texture_entry.name = "TextureStudioLauncher"
    texture_entry.text = "TEXTURE STUDIO / テクスチャ編集"
    texture_entry.custom_minimum_size.y = 54.0
    texture_entry.add_theme_font_override("font", LaboSkin.ui_font())
    texture_entry.add_theme_font_size_override("font_size", 20)
    _style_terminal_segment(texture_entry)
    texture_entry.visible = false
    texture_entry.pressed.connect(_open_texture_studio)
    body.add_child(texture_entry)
    body.move_child(texture_entry, footer.get_index())
    # Own full-screen confirmation layer; does not depend on Android popup
    # window support. It is deliberately outside the scrolling content.
    confirmation_overlay = Control.new()
    confirmation_overlay.name = "LaboConfirmation"
    confirmation_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    confirmation_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
    confirmation_overlay.visible = false
    modal.add_child(confirmation_overlay)
    var confirm_shade := ColorRect.new()
    confirm_shade.color = Color(0.008, 0.021, 0.032, 0.93)
    confirm_shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    confirm_shade.mouse_filter = Control.MOUSE_FILTER_STOP
    confirm_shade.gui_input.connect(_on_confirmation_shade_input)
    confirmation_overlay.add_child(confirm_shade)
    var confirm_panel := PanelContainer.new()
    confirm_panel.name = "LaboConfirmPanel"
    confirmation_panel = confirm_panel
    confirm_panel.anchor_left = 0.065
    confirm_panel.anchor_right = 0.935
    confirm_panel.anchor_top = 0.105
    confirm_panel.anchor_bottom = 0.895
    confirm_panel.mouse_filter = Control.MOUSE_FILTER_STOP
    var confirm_skin := StyleBoxFlat.new()
    confirm_skin.bg_color = Color("#0d222d")
    confirm_skin.border_color = Color("#55798a")
    confirm_skin.set_border_width_all(2)
    confirm_skin.set_corner_radius_all(1)
    confirm_skin.content_margin_left = 19
    confirm_skin.content_margin_right = 19
    confirm_skin.content_margin_top = 18
    confirm_skin.content_margin_bottom = 22
    confirm_panel.add_theme_stylebox_override("panel", confirm_skin)
    confirmation_overlay.add_child(confirm_panel)
    confirmation_overlay.resized.connect(_layout_craft_confirmation)
    var confirm_vbox := VBoxContainer.new()
    confirm_vbox.name = "LaboConfirmLayout"
    confirm_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
    confirm_vbox.add_theme_constant_override("separation", 10)
    confirm_panel.add_child(confirm_vbox)
    var confirm_system := Label.new()
    confirm_system.name = "LaboConfirmSystem"
    confirm_system.text = "—  SERA LAB  /  SYSTEM CONFIRMATION  —"
    confirm_system.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    confirm_system.add_theme_font_override("font", LaboSkin.tracked_data_font())
    confirm_system.add_theme_font_size_override("font_size", 13)
    confirm_system.add_theme_color_override("font_color", Color("#80ced7"))
    confirm_vbox.add_child(confirm_system)
    confirmation_system = confirm_system
    confirmation_phase = Label.new()
    confirmation_phase.name = "LaboConfirmPhase"
    confirmation_phase.text = "SERA  /  EQUIPMENT FABRICATION"
    confirmation_phase.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    confirmation_phase.add_theme_font_override("font", LaboSkin.tracked_data_font())
    confirmation_phase.add_theme_font_size_override("font_size", 14)
    confirmation_phase.add_theme_color_override("font_color", Color("#8ed7df"))
    confirm_vbox.add_child(confirmation_phase)
    confirmation_title = Label.new()
    confirmation_title.name = "LaboConfirmTitle"
    confirmation_title.text = "以下の装備を作成します"
    confirmation_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    confirmation_title.add_theme_font_size_override("font_size", 27)
    confirmation_title.add_theme_font_override("font", LaboSkin.title_font())
    confirmation_title.add_theme_color_override("font_color", Color("#eef9fc"))
    confirm_vbox.add_child(confirmation_title)
    var accent_rail := ColorRect.new()
    accent_rail.name = "LaboConfirmAccentRail"
    accent_rail.color = Color("#55798a")
    accent_rail.custom_minimum_size = Vector2(0, 2)
    accent_rail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    accent_rail.mouse_filter = Control.MOUSE_FILTER_IGNORE
    confirm_vbox.add_child(accent_rail)
    var confirm_subtitle := Label.new()
    confirm_subtitle.name = "LaboConfirmSubtitle"
    confirm_subtitle.text = "ASSEMBLY  /  CONFIRMATION"
    confirm_subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    confirm_subtitle.add_theme_font_override("font", LaboSkin.tracked_data_font())
    confirm_subtitle.add_theme_font_size_override("font_size", 12)
    confirm_subtitle.add_theme_color_override("font_color", Color("#80cad5"))
    confirm_vbox.add_child(confirm_subtitle)
    confirmation_subtitle = confirm_subtitle
    confirmation_craft_card = PanelContainer.new()
    confirmation_craft_card.name = "LaboConfirmCraftCard"
    confirmation_craft_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    confirmation_craft_card.size_flags_vertical = Control.SIZE_SHRINK_CENTER
    confirmation_craft_card.custom_minimum_size.y = 610.0
    var craft_skin := StyleBoxFlat.new()
    craft_skin.bg_color = Color("#102733")
    craft_skin.border_color = Color("#3a6573")
    craft_skin.set_border_width_all(1)
    craft_skin.set_corner_radius_all(1)
    craft_skin.content_margin_left = 18.0
    craft_skin.content_margin_right = 18.0
    craft_skin.content_margin_top = 16.0
    craft_skin.content_margin_bottom = 17.0
    confirmation_craft_card.add_theme_stylebox_override("panel", craft_skin)
    confirm_vbox.add_child(confirmation_craft_card)
    # Portrait-first: full-width name, centered 1:1 model, stats below.
    # The old HBox squeezed the model between the text and card border.
    var craft_info := VBoxContainer.new()
    craft_info.name = "LaboConfirmItemRow"
    craft_info.alignment = BoxContainer.ALIGNMENT_CENTER
    craft_info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    craft_info.add_theme_constant_override("separation", 9)
    confirmation_craft_card.add_child(craft_info)
    var craft_info_column := VBoxContainer.new()
    craft_info_column.name = "LaboConfirmItemIdentity"
    craft_info_column.alignment = BoxContainer.ALIGNMENT_CENTER
    craft_info_column.add_theme_constant_override("separation", 4)
    craft_info.add_child(craft_info_column)
    confirmation_item_slot = Label.new()
    confirmation_item_slot.name = "LaboConfirmItemSlot"
    confirmation_item_slot.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    confirmation_item_slot.add_theme_font_override("font", LaboSkin.tracked_data_font())
    confirmation_item_slot.add_theme_font_size_override("font_size", 14)
    confirmation_item_slot.add_theme_color_override("font_color", Color("#8bd5df"))
    craft_info_column.add_child(confirmation_item_slot)
    confirmation_item_name = Label.new()
    confirmation_item_name.name = "LaboConfirmItemName"
    confirmation_item_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    confirmation_item_name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    confirmation_item_name.add_theme_font_override("font", LaboSkin.equipment_font())
    confirmation_item_name.add_theme_font_size_override("font_size", 30)
    confirmation_item_name.add_theme_color_override("font_color", Color("#eef7fa"))
    craft_info_column.add_child(confirmation_item_name)
    LaboSkin.attach_name_underline(confirmation_item_name)

    var preview_center := CenterContainer.new()
    preview_center.name = "LaboConfirmPreviewCenter"
    preview_center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    preview_center.mouse_filter = Control.MOUSE_FILTER_PASS
    craft_info.add_child(preview_center)
    confirmation_preview_square = AspectRatioContainer.new()
    confirmation_preview_square.name = "LaboConfirmSquarePreview"
    confirmation_preview_square.ratio = 1.0
    confirmation_preview_square.custom_minimum_size = Vector2(352, 352)
    confirmation_preview_square.mouse_filter = Control.MOUSE_FILTER_PASS
    preview_center.add_child(confirmation_preview_square)
    var square_frame := PanelContainer.new()
    square_frame.name = "LaboConfirmPreviewFrame"
    var square_skin := StyleBoxFlat.new()
    square_skin.bg_color = Color("#111e28")
    square_skin.border_color = Color("#294653")
    square_skin.set_border_width_all(1)
    square_skin.set_corner_radius_all(0)
    # One continuous 1px frame; no second 5px inset around the 3D grid.
    square_skin.content_margin_left = 0.0
    square_skin.content_margin_right = 0.0
    square_skin.content_margin_top = 0.0
    square_skin.content_margin_bottom = 0.0
    square_frame.add_theme_stylebox_override("panel", square_skin)
    confirmation_preview_square.add_child(square_frame)
    var square_content := Control.new()
    square_content.name = "LaboConfirmPreviewContent"
    square_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    square_content.size_flags_vertical = Control.SIZE_EXPAND_FILL
    square_content.mouse_filter = Control.MOUSE_FILTER_PASS
    square_content.clip_contents = true
    square_frame.add_child(square_content)
    confirmation_item_icon = TextureRect.new()
    confirmation_item_icon.name = "LaboConfirmItemIcon"
    confirmation_item_icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    confirmation_item_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    confirmation_item_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
    confirmation_item_icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
    confirmation_item_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
    square_content.add_child(confirmation_item_icon)
    # Both fallback image and interactive Godot model occupy the SAME square.
    confirmation_preview_host = SubViewportContainer.new()
    confirmation_preview_host.name = "LaboConfirmRotatablePart"
    confirmation_preview_host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    confirmation_preview_host.stretch = true
    confirmation_preview_host.mouse_filter = Control.MOUSE_FILTER_STOP
    confirmation_preview_host.mouse_default_cursor_shape = Control.CURSOR_MOVE
    confirmation_preview_host.visible = false
    square_content.add_child(confirmation_preview_host)
    craft_rotate_cue = RotateMark.new()
    craft_rotate_cue.name = "LaboCraftRotateCue"
    craft_rotate_cue.position = Vector2(9, 9)
    craft_rotate_cue.size = Vector2(28, 28)
    craft_rotate_cue.visible = false
    square_content.add_child(craft_rotate_cue)
    var preview_outline := PreviewRim.new()
    preview_outline.name = "LaboConfirmPreviewTechFrame"
    preview_outline.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    preview_outline.mouse_filter = Control.MOUSE_FILTER_IGNORE
    square_content.add_child(preview_outline)
    var preview_legend := Label.new()
    preview_legend.name = "LaboConfirmPreviewLegend"
    preview_legend.text = "DRAG  /  ROTATE       •       PINCH  /  ZOOM"
    preview_legend.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    preview_legend.add_theme_font_override("font", LaboSkin.tracked_data_font())
    preview_legend.add_theme_font_size_override("font_size", 12)
    preview_legend.add_theme_color_override("font_color", Color("#8db7c2"))
    craft_info.add_child(preview_legend)

    var stats_panel := PanelContainer.new()
    stats_panel.name = "LaboConfirmStatsPanel"
    stats_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    var stats_skin := StyleBoxFlat.new()
    stats_skin.bg_color = Color("#0b1d27")
    stats_skin.border_color = Color("#365866")
    stats_skin.set_border_width_all(1)
    stats_skin.set_corner_radius_all(0)
    stats_skin.content_margin_left = 14.0
    stats_skin.content_margin_right = 14.0
    stats_skin.content_margin_top = 8.0
    stats_skin.content_margin_bottom = 9.0
    stats_panel.add_theme_stylebox_override("panel", stats_skin)
    craft_info.add_child(stats_panel)
    var stats_column := VBoxContainer.new()
    stats_column.name = "LaboConfirmStatsColumn"
    stats_column.add_theme_constant_override("separation", 6)
    stats_panel.add_child(stats_column)
    var confirmation_stats_list := VBoxContainer.new()
    confirmation_stats_list.name = "LaboConfirmStatRows"
    confirmation_stats_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    confirmation_stats_list.add_theme_constant_override("separation", 7)
    stats_column.add_child(confirmation_stats_list)
    for row_id in range(3):
        var stat_row := HBoxContainer.new()
        stat_row.name = "LaboConfirmStatRow_%d" % row_id
        stat_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        stat_row.custom_minimum_size.y = 27.0
        stat_row.add_theme_constant_override("separation", 14)
        confirmation_stats_list.add_child(stat_row)
        var key_label := Label.new()
        key_label.name = "StatName"
        key_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        key_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
        key_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
        stat_row.add_child(key_label)
        var number_label := Label.new()
        number_label.name = "StatValue"
        number_label.custom_minimum_size.x = 156.0
        number_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
        number_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
        number_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
        stat_row.add_child(number_label)
        StatUI.style_stat_labels(key_label, number_label, 18, 20)
        confirmation_stat_rows.append({
            "panel": stat_row, "name": key_label, "value": number_label
        })
    # Legacy read-only diagnostic node: no duplicate text is drawn.
    confirmation_item_stats = Label.new()
    confirmation_item_stats.name = "LaboConfirmItemStats"
    confirmation_item_stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
    confirmation_item_stats.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    confirmation_item_stats.add_theme_font_override("font", LaboSkin.stats_font())
    confirmation_item_stats.add_theme_font_size_override("font_size", 19)
    confirmation_item_stats.add_theme_color_override("font_color", Color("#d3e9ee"))
    confirmation_item_stats.visible = false
    stats_column.add_child(confirmation_item_stats)
    confirmation_text = Label.new()
    confirmation_text.name = "LaboConfirmDescription"
    confirmation_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    confirmation_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    confirmation_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    confirmation_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
    confirmation_text.add_theme_font_size_override("font_size", 19)
    confirmation_text.add_theme_font_override("font", LaboSkin.ui_font())
    confirm_vbox.add_child(confirmation_text)
    # Decision question belongs beneath the large item preview, directly
    # above the two equal-width actions.
    confirmation_prompt = Label.new()
    confirmation_prompt.name = "LaboConfirmPrompt"
    confirmation_prompt.text = "作成しますか？"
    confirmation_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    confirmation_prompt.add_theme_font_override("font", LaboSkin.ui_font())
    confirmation_prompt.add_theme_font_size_override("font_size", 23)
    confirmation_prompt.add_theme_color_override("font_color", Color("#e4edf0"))
    confirm_vbox.add_child(confirmation_prompt)
    var confirm_buttons := HBoxContainer.new()
    confirm_buttons.add_theme_constant_override("separation", 10)
    confirm_vbox.add_child(confirm_buttons)
    var cancel_button := Button.new()
    cancel_button.name = "LaboConfirmCancel"
    cancel_button.text = "キャンセル"
    cancel_button.custom_minimum_size.y = LABO_CONFIRM_HEIGHT
    cancel_button.add_theme_font_size_override("font_size", 22)
    cancel_button.add_theme_font_override("font", LaboSkin.control_font())
    cancel_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    cancel_button.add_theme_stylebox_override(
        "normal", LaboSkin.terminal_segment_style("normal"))
    cancel_button.pressed.connect(_dismiss_confirmation)
    confirm_buttons.add_child(cancel_button)
    confirmation_accept_button = Button.new()
    confirmation_accept_button.name = "LaboConfirmAccept"
    confirmation_accept_button.text = "作成"
    confirmation_accept_button.custom_minimum_size.y = LABO_CONFIRM_HEIGHT
    confirmation_accept_button.add_theme_font_size_override("font_size", 22)
    confirmation_accept_button.add_theme_font_override("font", LaboSkin.control_font())
    confirmation_accept_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    for style_state in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
        confirmation_accept_button.add_theme_stylebox_override(
            style_state, LaboSkin.terminal_segment_style("selected"))
    confirmation_accept_button.add_theme_color_override("font_color", Color("#edffff"))
    confirmation_accept_button.pressed.connect(_accept_confirmation)
    confirm_buttons.add_child(confirmation_accept_button)
    # One overlay is reused for every warehouse UID; do not allocate it for
    # each of the 999 virtualized equipment cards.
    warehouse_detail_popup = WarehouseDetailPopup.new()
    modal.add_child(warehouse_detail_popup)
    warehouse_detail_popup.closed.connect(_on_warehouse_detail_closed)
    warehouse_detail_popup.marks_changed.connect(_show_warehouse_equipment)

func _layout_craft_confirmation() -> void:
    if confirmation_overlay == null or confirmation_preview_square == null:
        return
    # Square 3D/PNG occupies the available portrait width; reduce only on
    # shorter screens so the name, stats and bottom buttons remain reachable.
    var available: Vector2 = confirmation_overlay.size
    if available.x < 1.0 or available.y < 1.0:
        available = get_viewport().get_visible_rect().size
    var side: float = clampf(minf(available.x * 0.59, available.y * 0.32),
        248.0, 380.0)
    confirmation_preview_square.custom_minimum_size = Vector2(side, side)


func _set_labo_scroll_input_enabled(enabled: bool) -> void:
    if actions_scroll != null and actions_scroll.has_method("set_touch_scroll_enabled"):
        actions_scroll.call("set_touch_scroll_enabled", enabled)
    if item_layer != null:
        for child in item_layer.get_children():
            if child.has_method("set_touch_scroll_enabled"):
                child.call("set_touch_scroll_enabled", enabled)


func _request_confirmation(title: String, detail: String, action: Callable,
        equipment_blueprint: String = "") -> void:
    if confirmation_overlay == null or not action.is_valid():
        return
    pending_confirmation = action
    _set_labo_scroll_input_enabled(false)
    var is_craft: bool = not equipment_blueprint.is_empty()
    # Keep ordinary delete/convert confirmations compact; only equipment
    # fabrication owns the tall, portrait-focused panel.
    confirmation_panel.anchor_top = 0.105 if is_craft else 0.235
    confirmation_panel.anchor_bottom = 0.895 if is_craft else 0.765
    confirmation_title.text = "以下の装備を作成します" if is_craft else title
    confirmation_title.add_theme_font_size_override(
        "font_size", 32 if is_craft else 27)
    confirmation_system.visible = not is_craft
    confirmation_subtitle.visible = not is_craft
    confirmation_phase.visible = is_craft
    confirmation_prompt.text = "作成しますか？" if is_craft else (
        "操作内容をご確認ください。")
    confirmation_craft_card.visible = is_craft
    confirmation_text.visible = not is_craft
    confirmation_text.text = detail
    confirmation_accept_button.text = (
        "作成" if is_craft else "廃棄" if title.contains("廃棄")
        else "実行")
    if is_craft:
        var spec: Dictionary = PrototypeCatalog.spec(equipment_blueprint)
        confirmation_item_icon.texture = IconAtlas.equipment_icon(equipment_blueprint)
        confirmation_item_icon.visible = true
        confirmation_preview_host.visible = false
        craft_rotate_cue.visible = false
        confirmation_item_name.text = str(spec.get("name", ""))
        confirmation_item_slot.text = "EQUIPMENT / " + str(
            spec.get("slot", "")).to_upper()
        confirmation_item_stats.text = LaboStats.baseline(equipment_blueprint).trim_prefix("基礎ステータス\n")
        var status_rows: Array[Dictionary] = StatUI.baseline_rows(equipment_blueprint)
        for row_id in range(confirmation_stat_rows.size()):
            var view_row: Dictionary = confirmation_stat_rows[row_id]
            var show_row: bool = row_id < status_rows.size()
            (view_row["panel"] as HBoxContainer).visible = show_row
            if show_row:
                (view_row["name"] as Label).text = str(status_rows[row_id]["label"])
                (view_row["value"] as Label).text = str(status_rows[row_id]["value"])
        LaboSkin.refresh_name_underline(confirmation_item_name)
    confirmation_overlay.visible = true
    confirmation_overlay.move_to_front()
    _layout_craft_confirmation()
    if is_craft:
        call_deferred("_show_craft_rotatable_part", equipment_blueprint)

func _ensure_craft_part_preview() -> void:
    if is_instance_valid(confirmation_preview_scene):
        return
    confirmation_preview_viewport = SubViewport.new()
    confirmation_preview_viewport.name = "CraftEquipmentViewport"
    confirmation_preview_viewport.size = Vector2i(384, 384)
    confirmation_preview_viewport.own_world_3d = true
    confirmation_preview_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
    confirmation_preview_viewport.size_changed.connect(
        _invalidate_labo_preview_pixel_surface.bind(confirmation_preview_viewport.get_instance_id()))
    confirmation_preview_host.add_child(confirmation_preview_viewport)
    confirmation_preview_scene = EquipmentPreview.new()
    confirmation_preview_scene.name = "CraftNativePartViewer"
    # The LABO confirmation viewer shares the single-part outline preference.
    confirmation_preview_scene.set_meta("sera_graphics_outline_category", "part")
    confirmation_preview_viewport.add_child(confirmation_preview_scene)

func _show_craft_rotatable_part(blueprint: String) -> void:
    if confirmation_overlay == null or not confirmation_overlay.visible:
        return
    var spec: Dictionary = PrototypeCatalog.spec(blueprint)
    if spec.is_empty():
        return
    _ensure_craft_part_preview()
    confirmation_preview_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
    # First-time SeraRig loads asynchronously. Never expose an empty 3D panel.
    for index in range(12):
        if not is_instance_valid(confirmation_preview_scene):
            return
        if bool(confirmation_preview_scene.get("ready_for_commands")):
            break
        await get_tree().process_frame
    if not is_instance_valid(confirmation_preview_scene) or not (
            bool(confirmation_preview_scene.get("ready_for_commands"))):
        push_warning("LABO craft 3D preview could not initialize; static icon retained")
        return
    if not confirmation_overlay.visible or (
            confirmation_item_name.text != str(spec.get("name", ""))):
        return
    var selected_parts: Dictionary = {}
    for slot in SeraSave.EQUIPMENT_SLOTS:
        selected_parts[slot] = "A"
    # rig_set is an internal source-model identifier, not an equipment set.
    var edited_slot: String = str(spec.get("slot", "head"))
    selected_parts[edited_slot] = str(spec.get("rig_set", "A"))
    confirmation_preview_scene.call("_apply_command", {
        "mode": "icon", "editing_slot": edited_slot,
        "selected": selected_parts, "size": 1.0, "keep_aspect": true,
        "background_mode": "grid",
        "camera": {"yaw": 156.900744628906, "pitch": 11.8749389648438, "roll": 0.0,
            "panX": 0.0, "panY": 0.0, "zoom": 1.0, "outlinePx": 3.0},
        "seq": -1})
    confirmation_item_icon.visible = false
    confirmation_preview_host.visible = true
    _sync_labo_preview_pixels(confirmation_preview_viewport, confirmation_preview_host)
    craft_rotate_cue.visible = true

func _dismiss_confirmation() -> void:
    pending_confirmation = Callable()
    _set_labo_scroll_input_enabled(true)
    if confirmation_preview_host != null:
        confirmation_preview_host.visible = false
        _sync_labo_preview_pixels(confirmation_preview_viewport, confirmation_preview_host)
    if craft_rotate_cue != null:
        craft_rotate_cue.visible = false
    if confirmation_preview_viewport != null:
        confirmation_preview_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
    if confirmation_overlay != null:
        confirmation_overlay.visible = false

func _accept_confirmation() -> void:
    var action: Callable = pending_confirmation
    _dismiss_confirmation()
    if action.is_valid():
        action.call()

func _on_confirmation_shade_input(event: InputEvent) -> void:
    if (event is InputEventScreenTouch and event.pressed) or (
            event is InputEventMouseButton and event.pressed and
            event.button_index == MOUSE_BUTTON_LEFT):
        _dismiss_confirmation()

func _configure_page_scroll(action_height: float = 0.0,
        action_expand: bool = false) -> void:
    if actions_area == null:
        return
    actions_area.size_flags_vertical = (
        Control.SIZE_EXPAND_FILL if action_expand else Control.SIZE_SHRINK_BEGIN)
    actions_scroll.custom_minimum_size.y = action_height
    actions_scroll.scroll_vertical = 0
    item_layer.visible = not action_expand

func set_field_tags_visible(enabled: bool) -> void:
    field_tags_enabled = enabled
    if not enabled:
        for value in facility_tags.values():
            if value is Label:
                (value as Label).visible = false

func update_tags(camera: Camera3D) -> void:
    if camera == null or not field_tags_enabled:
        return
    for spec in FACILITY_SPECS:
        var key: String = str(spec["id"])
        var tag: Label = facility_tags.get(key)
        if tag == null:
            continue
        var vertex: Vector3 = (facility_nodes[key] as Node3D).global_position + Vector3(
            0, float((spec["size"] as Vector3).y) + 0.65, 0)
        tag.visible = not camera.is_position_behind(vertex)
        if tag.visible:
            var point: Vector2 = camera.unproject_position(vertex)
            # Outer facilities approach the portrait view edges. Keep labels
            # readable without moving their physical touch targets inward.
            var viewport: Vector2 = camera.get_viewport().get_visible_rect().size
            # Compact plates reflect real text length, leaving more of the
            # 3D scene visible than the former 190×40 invisible label rect.
            var label_width: float = clampf(
                30.0 + float(tag.text.length()) * 18.0, 96.0,
                minf(172.0, viewport.x - 16.0))
            tag.size = Vector2(label_width, 28.0)
            tag.position = Vector2(
                clampf(point.x - label_width * 0.5, 8.0,
                    maxf(8.0, viewport.x - label_width - 8.0)),
                clampf(point.y - 46.0, 104.0,
                    maxf(104.0, viewport.y - 142.0)))

func is_menu_open() -> bool:
    return modal != null and modal.visible


func _request_hero_scene() -> void:
    if hero_scene_resource != null or hero_load_requested:
        return
    # Adopt an unfinished request from an earlier BASE instance if present.
    var status := ResourceLoader.load_threaded_get_status(HERO_SCENE_PATH)
    if status in [ResourceLoader.THREAD_LOAD_IN_PROGRESS, ResourceLoader.THREAD_LOAD_LOADED]:
        hero_load_requested = true
    elif ResourceLoader.load_threaded_request(HERO_SCENE_PATH, "PackedScene", false) == OK:
        hero_load_requested = true

func _resolve_hero_scene(foreground: bool) -> bool:
    if hero_scene_resource != null:
        return true
    if hero_load_requested:
        var status := ResourceLoader.load_threaded_get_status(HERO_SCENE_PATH)
        if status == ResourceLoader.THREAD_LOAD_IN_PROGRESS and not foreground:
            return false
        if status in [ResourceLoader.THREAD_LOAD_IN_PROGRESS, ResourceLoader.THREAD_LOAD_LOADED]:
            # Foreground user entry may wait for the SAME request; never
            # launch a competing load or instantiate the same stage twice.
            hero_scene_resource = ResourceLoader.load_threaded_get(HERO_SCENE_PATH) as PackedScene
        hero_load_requested = false
    if hero_scene_resource == null and foreground:
        hero_scene_resource = load(HERO_SCENE_PATH) as PackedScene
    return hero_scene_resource != null

func _ensure_labo_hero(section: String) -> void:
    if is_instance_valid(hero_stage):
        return
    if not _resolve_hero_scene(true):
        push_error("SERA_HERO: stage resource unavailable")
        return
    hero_viewport = SubViewport.new()
    hero_viewport.name = "LabViewport"
    hero_viewport.own_world_3d = true
    hero_viewport.size = Vector2i(480, 240)
    hero_viewport.process_mode = Node.PROCESS_MODE_DISABLED
    hero_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
    hero_viewport.size_changed.connect(
        _invalidate_labo_preview_pixel_surface.bind(hero_viewport.get_instance_id()))
    hero_host.add_child(hero_viewport)
    hero_stage = hero_scene_resource.instantiate() as Node3D
    hero_stage.set("current_section", section)
    hero_stage.set("prewarm_only", true)
    hero_viewport.add_child(hero_stage)
    _set_hero_running(false)

func _set_hero_running(running: bool) -> void:
    if not is_instance_valid(hero_stage) or not is_instance_valid(hero_viewport):
        return
    hero_stage.set_process(running)
    hero_viewport.process_mode = Node.PROCESS_MODE_INHERIT if running else Node.PROCESS_MODE_DISABLED
    hero_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS if running else SubViewport.UPDATE_DISABLED
    if running:
        hero_stage.call("enable_hero_outline")
    else:
        # The shared ID compositor owns a second SubViewport. Suspend that
        # target too; it will restore UPDATE_ALWAYS on the next active frame.
        var compositor := hero_viewport.get_node_or_null("SeraIDOutlineLayer/SeraIDOutlineControl")
        if is_instance_valid(compositor):
            var id_target := compositor.get("id_viewport") as SubViewport
            if is_instance_valid(id_target):
                id_target.render_target_update_mode = SubViewport.UPDATE_DISABLED

func _hero_context_sources() -> Dictionary:
    var sources: Dictionary = facility_nodes.duplicate()
    var base := get_parent()
    if is_instance_valid(base):
        var nexus := base.get_node_or_null("NEXUSBuilding") as Node3D
        if is_instance_valid(nexus):
            sources["NEXUS"] = nexus
    return sources

func prewarm_hero_startup(budget: Variant) -> void:
    if hero_host == null:
        push_error("SERA_HERO_PREWARM: HUD missing")
        return
    _request_hero_scene()
    while hero_load_requested and ResourceLoader.load_threaded_get_status(HERO_SCENE_PATH) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
        await budget.yield_frame()
    _ensure_labo_hero("LABO")
    if not is_instance_valid(hero_stage):
        push_error("SERA_HERO_PREWARM: stage missing; menu retry available")
        return
    for key in HERO_PREWARM_KEYS:
        while not bool(hero_stage.call("prewarm_ready", key)):
            hero_stage.call("advance_prewarm", key)
            await budget.checkpoint("worksite geometry " + key)
    hero_stage.call("set_base_context", _hero_context_sources())
    await budget.checkpoint("worksite distant context")
    await hero_stage.call("prepare_print_motion", budget)
    # First select prepares real navigation and saved poses without dispatch.
    # Keep the stage and every child animation disabled throughout.
    hero_stage.call("enable_hero_outline")
    var compositor := hero_viewport.get_node_or_null("SeraIDOutlineLayer/SeraIDOutlineControl")
    if hero_viewport.size.x < 32 or hero_viewport.size.y < 32:
        hero_viewport.size = Vector2i(480, 240)
    for key in HERO_PREWARM_KEYS:
        hero_stage.call("set_section", key, false)
        await budget.checkpoint("worksite navigation " + key)
        # Compatibility can compile shaders on their first visible draw.
        # Request a covered warm frame of each room; no simulation advances.
        if DisplayServer.get_name() != "headless":
            if is_instance_valid(compositor):
                compositor.call("_process", 0.0)
            hero_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
            await budget.yield_frame()
            await budget.yield_frame()
        _set_hero_running(false)
        print("SERA_HERO_PREWARM RESIDENT: ", key)
    # All rooms and navigation maps stay alive, but no offscreen updates.
    _set_hero_running(false)
    await _prewarm_card_pages(budget)


func _set_labo_hero(enabled: bool, section: String = "") -> void:
    if hero_host == null:
        return
    _close_hero_models()
    _close_hero_angle()
    _clear_hero_camera_gesture()
    hero_frame.visible = enabled
    hero_host.visible = enabled
    if is_instance_valid(texture_entry):
        texture_entry.visible = enabled and section == "LABO" and Edition.dev()
    if model_entry != null:
        model_entry.visible = enabled and Edition.dev()
        model_entry.text = "正規配置"
    if angle_entry != null:
        angle_entry.visible = enabled and Edition.dev()
    if enabled:
        _ensure_labo_hero(section)
        if not is_instance_valid(hero_stage):
            hero_host.hide()
            return
        # The content area remains native Android Button rows. The hero owns
        # its dedicated 30%, with smaller cards below and no clipping/scroll.
        hero_frame.custom_minimum_size.y = get_viewport().get_visible_rect().size.y * 0.30
        modal_panel.anchor_top = 0.015
        modal_panel.anchor_bottom = 0.985
        # Read live canonical BASE placements after the user edits them.
        # The hero only consumes the geometry and transforms, never changes BASE.
        hero_stage.call("set_base_context", _hero_context_sources())
        hero_stage.call("set_section", section)
        # WHEN_VISIBLE can stop refreshing the offscreen stage on some Android
        # GL Compatibility devices. Animate while this modal is actually open.
        _set_hero_running(true)
    else:
        modal_panel.anchor_top = 0.08
        modal_panel.anchor_bottom = 0.92
        _set_hero_running(false)
    _sync_labo_preview_pixels(hero_viewport, hero_host)


# The existing hero SubViewport is the actual camera preview. No additional
# 3D stage or render pass is created by this session-only editor.
func _hero_angle_available() -> bool:
    return is_menu_open() and is_instance_valid(hero_stage) and is_instance_valid(hero_host) and hero_host.is_visible_in_tree() and active_key in ["LABO", "SMELTER", "RECYCLER", "STORAGE"] and not (confirmation_overlay != null and confirmation_overlay.visible) and not (warehouse_detail_popup != null and warehouse_detail_popup.is_open()) and not (font_diag_overlay != null and font_diag_overlay.visible)


# The preview overlay is in the existing 2D GUI, not the SubViewport world.
func _draw_hero_camera_reset() -> void:
    var tint := Color("#93c1cc")
    var frame := Rect2(Vector2(1, 1), hero_reset_icon.size - Vector2(2, 2))
    hero_reset_icon.draw_rect(frame, Color(0.035, 0.09, 0.13, 0.82))
    hero_reset_icon.draw_rect(frame, tint, false, 1.5)
    var center: Vector2 = hero_reset_icon.size * 0.5
    hero_reset_icon.draw_rect(Rect2(center + Vector2(-10, -5), Vector2(20, 14)), tint, false, 1.5)
    hero_reset_icon.draw_rect(Rect2(center + Vector2(-5, -9), Vector2(8, 4)), tint, false, 1.5)
    hero_reset_icon.draw_arc(center + Vector2(0, 2), 4.0, 0.0, TAU, 24, tint, 1.5, true)


func _clear_hero_camera_gesture() -> void:
    hero_touches.clear()
    hero_reset_touches.clear()
    hero_mouse_drag = false


func _move_hero_camera(orbit: Vector2, pan: Vector2, zoom: float) -> void:
    var camera := hero_stage.get("hero_camera") as Camera3D
    if not is_instance_valid(camera):
        return
    var look: Vector3 = hero_stage.get("camera_look")
    var offset: Vector3 = camera.position - look
    var distance: float = maxf(0.5, offset.length())
    var height: float = maxf(1.0, hero_host.size.y)
    if not pan.is_zero_approx():
        var scale: float = 2.0 * distance * tan(deg_to_rad(camera.fov * 0.5)) / height
        look += (-camera.basis.x * pan.x + camera.basis.y * pan.y) * scale
    var yaw: float = atan2(offset.x, offset.z)
    var pitch: float = asin(clampf(offset.y / distance, -0.999, 0.999))
    if not orbit.is_zero_approx():
        yaw = wrapf(yaw - orbit.x * 1.8 / height, -PI, PI)
        pitch = clampf(pitch + orbit.y * 1.8 / height, deg_to_rad(-75.0), deg_to_rad(79.0))
    distance = clampf(distance * zoom, 2.0, 120.0)
    var planar: float = cos(pitch)
    var eye: Vector3 = look + Vector3(sin(yaw) * planar, sin(pitch), cos(yaw) * planar) * distance
    hero_stage.call("apply_camera_view", eye, look, camera.fov)


# Raw indexed touch events also work when Android mouse emulation is disabled.
# Only contacts beginning inside the 3D preview are captured.
func _route_hero_camera_input(event: InputEvent) -> bool:
    if angle_active or (is_instance_valid(model_editor) and bool(model_editor.get("active"))) or not _hero_angle_available():
        _clear_hero_camera_gesture()
        return false
    var region: Rect2 = hero_host.get_global_rect()
    if event is InputEventScreenTouch:
        if event.pressed:
            if not region.has_point(event.position):
                return false
            if hero_reset_icon.get_global_rect().has_point(event.position):
                hero_stage.call("reset_camera_to_default")
                hero_touches.clear()
                hero_reset_touches[event.index] = true
            elif hero_touches.size() < 2:
                hero_touches[event.index] = event.position
            else:
                hero_reset_touches[event.index] = true
            return true
        if hero_reset_touches.has(event.index):
            hero_reset_touches.erase(event.index)
            return true
        if hero_touches.has(event.index):
            hero_touches.erase(event.index)
            return true
    elif event is InputEventScreenDrag:
        if hero_reset_touches.has(event.index):
            return true
        if not hero_touches.has(event.index):
            return false
        var previous: Vector2 = hero_touches[event.index]
        hero_touches[event.index] = event.position
        if hero_touches.size() == 1:
            _move_hero_camera(event.position - previous, Vector2.ZERO, 1.0)
        elif hero_touches.size() == 2:
            var other: Vector2 = Vector2.ZERO
            for index in hero_touches:
                if index != event.index:
                    other = hero_touches[index]
                    break
            var old_span: float = previous.distance_to(other)
            var new_span: float = event.position.distance_to(other)
            var ratio: float = old_span / new_span if old_span > 4.0 and new_span > 4.0 else 1.0
            _move_hero_camera(Vector2.ZERO, (event.position - previous) * 0.5, ratio)
        return true
    elif event is InputEventMouseButton:
        if event.device == InputEvent.DEVICE_ID_EMULATION:
            return false
        if event.button_index == MOUSE_BUTTON_LEFT:
            if event.pressed and region.has_point(event.position):
                if hero_reset_icon.get_global_rect().has_point(event.position):
                    hero_stage.call("reset_camera_to_default")
                else:
                    hero_mouse_drag = true
                    hero_mouse_last = event.position
                return true
            if not event.pressed and hero_mouse_drag:
                hero_mouse_drag = false
                return true
        if event.pressed and region.has_point(event.position) and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
            _move_hero_camera(Vector2.ZERO, Vector2.ZERO, 0.90 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / 0.90)
            return true
    elif event is InputEventMouseMotion and hero_mouse_drag and event.device != InputEvent.DEVICE_ID_EMULATION:
        var motion: Vector2 = event.position - hero_mouse_last
        hero_mouse_last = event.position
        _move_hero_camera(motion, Vector2.ZERO, 1.0)
        return true
    return false


func _open_texture_studio() -> void:
    if is_instance_valid(texture_editor) or active_key != "LABO" or angle_active or not _hero_angle_available():
        return
    if is_instance_valid(model_editor) and bool(model_editor.get("active")):
        return
    # Keep optional editor failures isolated from the working LABO scene.
    # Check leaf dependencies individually before loading the editor so a
    # parse or missing-file failure has a visible, actionable stage label.
    var paths: Array[String] = [
        "res://scripts/sera_texture_uv.gd",
        "res://scripts/sera_texture_part_source.gd",
        "res://scripts/sera_texture_studio.gd"
    ]
    var stages: Array[String] = ["UV", "PART", "UI"]
    var editor_script: Script
    for i in range(paths.size()):
        var path: String = paths[i]
        if not ResourceLoader.exists(path) and not FileAccess.file_exists(path):
            _texture_load_failed(stages[i] + " MISSING", path)
            return
        var loaded: Script = ResourceLoader.load(path, "GDScript") as Script
        if loaded == null or not loaded.can_instantiate():
            _texture_load_failed(stages[i] + " INVALID", path)
            return
        if i == paths.size() - 1:
            editor_script = loaded
    if editor_script == null:
        _texture_load_failed("UI INVALID", paths[2])
        return
    var editor: Control = editor_script.new() as Control
    if editor == null or not editor.has_method("configure") or not editor.has_signal("closed"):
        if is_instance_valid(editor):
            editor.queue_free()
        _texture_load_failed("UI NEW FAILED", paths[2])
        return
    texture_editor = editor
    editor.theme = LaboSkin.common_theme()
    modal.add_child(editor)
    editor.connect("closed", _texture_studio_closed)
    editor.call("configure", [hero_stage, get_parent()])
    if editor.get_node_or_null("EquipmentThumbnailCatalog") == null:
        editor.hide()
        editor.queue_free()
        texture_editor = null
        _texture_load_failed("UI BUILD FAILED", paths[2])
        return
    texture_entry.text = "TEXTURE STUDIO / テクスチャ編集"
    _set_labo_scroll_input_enabled(false)
    modal_panel.hide()
    _set_hero_running(false)


func _texture_load_failed(stage: String, path: String) -> void:
    texture_entry.text = "TEXTURE STUDIO / " + stage
    push_error("SERA_TEXTURE_STUDIO: " + stage + " " + path)


func _texture_studio_closed() -> void:
    texture_editor = null
    modal_panel.show()
    _set_labo_scroll_input_enabled(true)
    if is_instance_valid(hero_stage) and is_menu_open():
        _set_hero_running(true)


func _open_hero_models() -> void:
    if angle_active or not _hero_angle_available():
        return
    _clear_hero_camera_gesture()
    if not is_instance_valid(model_editor):
        model_editor = ModelPlacement.new()
        modal.add_child(model_editor)
        model_editor.call("configure", self)
    if not bool(model_editor.call("open_mode")):
        model_entry.text = "PLACE NOT READY"


func _close_hero_models() -> void:
    if is_instance_valid(model_editor):
        model_editor.call("close_mode")


func _route_hero_model_input(event: InputEvent) -> bool:
    if is_instance_valid(model_editor) and bool(model_editor.get("active")):
        return bool(model_editor.call("route_input", event))
    if angle_active or not _hero_angle_available() or not is_instance_valid(model_entry) or not model_entry.is_visible_in_tree():
        return false
    if (event is InputEventScreenTouch and event.pressed) or (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
        if model_entry.get_global_rect().has_point(event.position):
            _open_hero_models()
            return true
    return false


func _make_hero_angle_overlay() -> void:
    if is_instance_valid(angle_overlay):
        return
    angle_overlay = Control.new()
    angle_overlay.name = "FacilityAngleEditor"
    angle_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
    modal.add_child(angle_overlay)
    angle_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    var panel := PanelContainer.new()
    panel.theme = LaboSkin.common_theme()
    panel.add_theme_stylebox_override("panel", LaboSkin.panel_style())
    angle_overlay.add_child(panel)
    panel.anchor_left = 0.025
    panel.anchor_right = 0.975
    panel.anchor_top = 0.39
    panel.anchor_bottom = 0.975
    var margin := MarginContainer.new()
    for side in ["left", "right", "top", "bottom"]:
        margin.add_theme_constant_override("margin_" + side, 14)
    panel.add_child(margin)
    var column := VBoxContainer.new()
    column.add_theme_constant_override("separation", 10)
    margin.add_child(column)
    angle_status = Label.new()
    angle_status.add_theme_font_override("font", LaboSkin.ui_font())
    angle_status.add_theme_font_size_override("font_size", 19)
    angle_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    column.add_child(angle_status)
    var help := Label.new()
    help.text = "上の3D画面をドラッグ：旋回・俯角\n下のボタン：距離・注視点・画角"
    help.add_theme_font_override("font", LaboSkin.ui_font())
    help.add_theme_font_size_override("font_size", 18)
    help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    column.add_child(help)
    var rows := [["near", "近づく ＋", "far", "離れる －"],
        ["left", "注視 ◀", "right", "注視 ▶"],
        ["up", "注視 ▲", "down", "注視 ▼"],
        ["fov_minus", "画角 －", "fov_plus", "画角 ＋"],
        ["exit", "編集終了", "copy", "アングルコピー"]]
    for pair in rows:
        var row := HBoxContainer.new()
        row.add_theme_constant_override("separation", 8)
        column.add_child(row)
        for i in [0, 2]:
            var button := Button.new()
            button.text = str(pair[i + 1])
            button.name = "Angle_" + str(pair[i])
            button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
            button.custom_minimum_size.y = 58.0
            button.add_theme_font_override("font", LaboSkin.ui_font())
            button.add_theme_font_size_override("font_size", 20)
            _style_terminal_segment(button)
            row.add_child(button)
            angle_buttons[str(pair[i])] = button
            button.pressed.connect(_hero_angle_action.bind(str(pair[i])))
    var crate_button := Button.new()
    crate_button.name = "Angle_CrateVisibility"
    crate_button.text = "クレート非表示"
    crate_button.custom_minimum_size.y = 58.0
    crate_button.add_theme_font_override("font", LaboSkin.ui_font())
    crate_button.add_theme_font_size_override("font_size", 20)
    _style_terminal_segment(crate_button)
    column.add_child(crate_button)
    angle_buttons["crate_visibility"] = crate_button
    crate_button.pressed.connect(_hero_angle_action.bind("crate_visibility"))
    angle_overlay.hide()


func _open_hero_angle() -> void:
    if angle_active or (is_instance_valid(model_editor) and bool(model_editor.get("active"))) or not _hero_angle_available():
        return
    var camera: Camera3D = hero_stage.get("hero_camera") as Camera3D
    if camera == null:
        angle_entry.text = "ANGLE NOT READY"
        return
    _clear_hero_camera_gesture()
    _make_hero_angle_overlay()
    angle_look = hero_stage.get("camera_look")
    var offset: Vector3 = camera.position - angle_look
    angle_distance = maxf(0.5, offset.length())
    angle_yaw = atan2(offset.x, offset.z)
    angle_pitch = asin(clampf(offset.y / angle_distance, -0.999, 0.999))
    angle_fov = camera.fov
    angle_pointer = -999
    var route: Node3D = hero_stage.get("crate_route") as Node3D
    angle_crate_was_visible = route.visible if route != null else true
    _sync_angle_crate_button()
    angle_active = true
    _set_labo_scroll_input_enabled(false)
    modal.move_child(angle_overlay, -1)
    angle_overlay.show()
    _refresh_hero_angle()


func _close_hero_angle() -> void:
    if not angle_active:
        return
    PlacementStore.flush()
    angle_active = false
    if is_instance_valid(hero_stage):
        var route: Node3D = hero_stage.get("crate_route") as Node3D
        if route != null:
            route.visible = angle_crate_was_visible
    angle_pointer = -999
    if is_instance_valid(angle_overlay):
        angle_overlay.hide()
    _set_labo_scroll_input_enabled(true)


func _refresh_hero_angle() -> void:
    angle_status.text = "%s / 距離 %.2fm / 注視Y %.2f / 画角 %.1f°" % [hero_stage.call("camera_section_id"), angle_distance, angle_look.y, angle_fov]


func _apply_hero_angle() -> void:
    var planar: float = cos(angle_pitch)
    var eye: Vector3 = angle_look + Vector3(sin(angle_yaw) * planar, sin(angle_pitch), cos(angle_yaw) * planar) * angle_distance
    hero_stage.call("apply_camera_preview", eye, angle_look, angle_fov)
    var key: String = hero_stage.call("camera_section_id")
    PlacementStore.stage("labo/camera/" + key, {
        "scene": "res://scenes/labo_hero_stage.tscn", "model_id": key,
        "space": "stage_local", "eye": PlacementStore.array3(eye),
        "look": PlacementStore.array3(angle_look), "fov": angle_fov})
    if angle_pointer == -999:
        PlacementStore.flush()
    _refresh_hero_angle()


func _sync_angle_crate_button() -> void:
    var route: Node3D = hero_stage.get("crate_route") as Node3D
    var button: Button = angle_buttons["crate_visibility"]
    button.disabled = route == null
    button.text = "クレート非表示" if route == null or route.visible else "クレート表示"


func _hero_angle_action(id: String) -> void:
    if not angle_active:
        return
    match id:
        "crate_visibility":
            var route: Node3D = hero_stage.get("crate_route") as Node3D
            if route != null:
                route.visible = not route.visible
                _sync_angle_crate_button()
            return
        "exit":
            _close_hero_angle()
            return
        "copy":
            var camera: Camera3D = hero_stage.get("hero_camera") as Camera3D
            var eye: Vector3 = camera.position
            var viewport_size: Vector2i = hero_viewport.size
            var payload := "LABO_CAMERA_CANONICAL_PLACEMENT\nscene=res://scenes/labo_hero_stage.tscn\nmodel_id=%s\nspace=stage_local\nstatus=preview_not_committed\n" % hero_stage.call("camera_section_id")
            payload += "eye=(%.4f, %.4f, %.4f)\nlook=(%.4f, %.4f, %.4f)\n" % [eye.x, eye.y, eye.z, angle_look.x, angle_look.y, angle_look.z]
            payload += "vertical_fov_deg=%.3f\nviewport=(%d, %d)\n" % [camera.fov, viewport_size.x, viewport_size.y]
            DisplayServer.clipboard_set(payload)
            angle_status.text = "コピー完了 / ChatGPTに貼り付けて正式配置を確定"
            return
        "near":
            angle_distance = maxf(0.5, angle_distance - 0.25)
        "far":
            angle_distance = minf(120.0, angle_distance + 0.25)
        "up":
            angle_look.y = minf(12.0, angle_look.y + 0.12)
        "down":
            angle_look.y = maxf(-2.0, angle_look.y - 0.12)
        "left", "right":
            var side: float = -1.0 if id == "left" else 1.0
            angle_look += Vector3(cos(angle_yaw), 0.0, -sin(angle_yaw)) * (0.15 * side)
        "fov_minus":
            angle_fov = maxf(25.0, angle_fov - 2.0)
        "fov_plus":
            angle_fov = minf(100.0, angle_fov + 2.0)
    _apply_hero_angle()


func _hero_angle_press(point: Vector2, pointer: int) -> void:
    if angle_pointer != -999:
        return
    for id in angle_buttons:
        var button: Button = angle_buttons[id]
        if button.is_visible_in_tree() and button.get_global_rect().has_point(point):
            _hero_angle_action(str(id))
            return
    if hero_host.get_global_rect().has_point(point):
        angle_pointer = pointer
        angle_last = point


func _hero_angle_drag(point: Vector2) -> void:
    var motion: Vector2 = point - angle_last
    angle_last = point
    angle_yaw = wrapf(angle_yaw - motion.x * 0.0045, -PI, PI)
    angle_pitch = clampf(angle_pitch + motion.y * 0.0045, deg_to_rad(-75.0), deg_to_rad(79.0))
    _apply_hero_angle()


func _route_hero_angle_input(event: InputEvent) -> bool:
    if not angle_active:
        # Native Button.pressed is retained for keyboard/accessibility. The
        # raw coordinate route also supports Android without mouse emulation.
        if not _hero_angle_available() or not is_instance_valid(angle_entry) or not angle_entry.is_visible_in_tree():
            return false
        if (event is InputEventScreenTouch and event.pressed) or (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
            if angle_entry.get_global_rect().has_point(event.position):
                _open_hero_angle()
                return angle_active
        return false
    if event.is_action_pressed("ui_cancel") or (event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_BACK, KEY_ESCAPE]):
        _close_hero_angle()
    elif event is InputEventScreenTouch:
        if event.pressed:
            _hero_angle_press(event.position, event.index)
        elif event.index == angle_pointer:
            angle_pointer = -999
            PlacementStore.flush()
    elif event is InputEventScreenDrag and event.index == angle_pointer:
        _hero_angle_drag(event.position)
    elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
        if event.pressed:
            _hero_angle_press(event.position, -100)
        elif angle_pointer == -100:
            angle_pointer = -999
            PlacementStore.flush()
    elif event is InputEventMouseMotion and angle_pointer == -100:
        _hero_angle_drag(event.position)
    # The editor owns input exclusively while active.
    return true


func _diag_begin(section: String, expected: int) -> void:
    diag_section = section
    diag_expected = expected
    diag_created = 0
    diag_icon_count = 0
    diag_stage = "starting " + section


func _diag_step(stage: String) -> void:
    # Keep the diagnostic probe fully idle unless the developer enables it.
    if not diagnostic_button.visible:
        return
    # Written before potentially failing resource/graphics operations.
    diag_stage = stage


func _diag_toggle() -> void:
    if diagnostic_readout == null:
        return
    diagnostic_readout.visible = not diagnostic_readout.visible
    _diag_update()


func _on_modal_title_input(event: InputEvent) -> void:
    # An optional debug control without a new panel, timer or idle polling:
    # tap the modal title five times quickly. Normal gameplay has no debug UI.
    var title_tapped: bool = (event is InputEventScreenTouch and event.pressed) or (
        event is InputEventMouseButton and event.pressed
        and event.button_index == MOUSE_BUTTON_LEFT)
    if not title_tapped or not Edition.dev():
        return
    var now_ms: int = Time.get_ticks_msec()
    if now_ms - diag_last_header_tap_ms > 1700:
        diag_header_taps = 0
    diag_last_header_tap_ms = now_ms
    diag_header_taps += 1
    if diag_header_taps >= 5:
        diag_header_taps = 0
        diagnostic_button.visible = not diagnostic_button.visible
        font_diag_button.visible = diagnostic_button.visible
        if diagnostic_button.visible:
            terminal_code.visible = false
        else:
            diagnostic_readout.visible = false
            diag_update_timer = 0.0
            _font_diag_close()
            _sync_section_tabs()
    get_viewport().set_input_as_handled()



## Standalone font inspector; only constructed and measured on explicit request.
## The six live preview labels make missing glyphs and identical fallback faces
## visually apparent even if Font.has_char reports support.
func _font_diag_create() -> void:
    font_diag_overlay = Control.new()
    font_diag_overlay.name = "FontDiagnosticOverlay"
    font_diag_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    font_diag_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
    font_diag_overlay.visible = false
    modal.add_child(font_diag_overlay)
    var dim := ColorRect.new()
    dim.name = "FontDiagnosticShade"
    dim.color = Color(0.005, 0.014, 0.029, 0.94)
    dim.mouse_filter = Control.MOUSE_FILTER_STOP
    dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    font_diag_overlay.add_child(dim)
    var panel := PanelContainer.new()
    panel.name = "FontDiagnosticPanel"
    panel.anchor_left = 0.035
    panel.anchor_right = 0.965
    panel.anchor_top = 0.035
    panel.anchor_bottom = 0.965
    panel.mouse_filter = Control.MOUSE_FILTER_STOP
    panel.add_theme_stylebox_override("panel", LaboSkin.panel_style())
    panel.theme = LaboSkin.common_theme()
    font_diag_overlay.add_child(panel)
    var pad := MarginContainer.new()
    pad.add_theme_constant_override("margin_left", 14)
    pad.add_theme_constant_override("margin_right", 14)
    pad.add_theme_constant_override("margin_top", 14)
    pad.add_theme_constant_override("margin_bottom", 14)
    panel.add_child(pad)
    var body := VBoxContainer.new()
    body.add_theme_constant_override("separation", 8)
    pad.add_child(body)
    var heading := Label.new()
    heading.name = "FontDiagnosticHeading"
    heading.text = "FONT DIAGNOSTIC / DEVICE"
    heading.add_theme_font_override("font", LaboSkin.tracked_display_font())
    heading.add_theme_font_size_override("font_size", 22)
    heading.add_theme_color_override("font_color", Color("#a1f3f1"))
    body.add_child(heading)
    var buttons := HBoxContainer.new()
    buttons.add_theme_constant_override("separation", 8)
    body.add_child(buttons)
    var refresh := Button.new()
    refresh.name = "FontDiagRefresh"
    refresh.text = "RESCAN"
    refresh.custom_minimum_size = Vector2(0, 45)
    refresh.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    refresh.pressed.connect(_font_diag_refresh)
    buttons.add_child(refresh)
    font_diag_copy_button = Button.new()
    font_diag_copy_button.name = "FontDiagCopy"
    font_diag_copy_button.text = "COPY LOG"
    font_diag_copy_button.custom_minimum_size = Vector2(0, 45)
    font_diag_copy_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    font_diag_copy_button.pressed.connect(_font_diag_copy)
    buttons.add_child(font_diag_copy_button)
    var close := Button.new()
    close.name = "FontDiagClose"
    close.text = "CLOSE"
    close.custom_minimum_size = Vector2(0, 45)
    close.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    close.pressed.connect(_font_diag_close)
    buttons.add_child(close)
    var scroll := ScrollContainer.new()
    scroll.name = "FontDiagScroll"
    scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
    scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
    body.add_child(scroll)
    var rows := VBoxContainer.new()
    rows.name = "FontDiagRows"
    rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    rows.add_theme_constant_override("separation", 4)
    scroll.add_child(rows)
    var legend := Label.new()
    legend.text = "LIVE SAMPLES - compare shapes, JP glyphs, weights:"
    legend.add_theme_font_override("font", LaboSkin.data_font())
    legend.add_theme_font_size_override("font_size", 13)
    legend.add_theme_color_override("font_color", Color("#b4d4dd"))
    rows.add_child(legend)
    for entry: Dictionary in SeraFontDiag.roles():
        var role := Label.new()
        role.text = str(entry["id"])
        role.add_theme_font_override("font", LaboSkin.data_font())
        role.add_theme_font_size_override("font_size", 12)
        role.add_theme_color_override("font_color", Color("#81c8d0"))
        rows.add_child(role)
        var sample := Label.new()
        sample.name = "FontSample_" + str(entry["id"]).replace(" ", "_")
        # Latin-only fonts legitimately lack JP glyphs; avoid tofu squares.
        sample.text = ("装備 精製 倉庫 日本語 漢字 / Aa 0123456789"
            if str(entry["id"]).begins_with("JP ") else
            "Aa 0123456789  UNIT / H01  SYSTEM ONLINE")
        sample.add_theme_font_override("font", entry["font"] as Font)
        sample.add_theme_font_size_override("font_size", 21)
        sample.add_theme_color_override("font_color", Color("#ffffff"))
        sample.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
        sample.custom_minimum_size.y = 33
        rows.add_child(sample)
    var separator := HSeparator.new()
    rows.add_child(separator)
    font_diag_report = Label.new()
    font_diag_report.name = "FontDiagnosticReport"
    font_diag_report.add_theme_font_override("font", LaboSkin.data_font())
    font_diag_report.add_theme_font_size_override("font_size", 13)
    font_diag_report.add_theme_color_override("font_color", Color("#d4e4e9"))
    font_diag_report.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    font_diag_report.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    rows.add_child(font_diag_report)


func _font_diag_toggle() -> void:
    if font_diag_overlay == null:
        _font_diag_create()
    font_diag_overlay.visible = not font_diag_overlay.visible
    if font_diag_overlay.visible:
        _font_diag_refresh()


func _font_diag_refresh() -> void:
    if font_diag_report == null:
        return
    font_diag_report.text = SeraFontDiag.report()
    if font_diag_copy_button != null:
        font_diag_copy_button.text = "COPY LOG"
    print("SERA_FONT_DIAG_BEGIN\n" + font_diag_report.text + "\nSERA_FONT_DIAG_END")


func _font_diag_copy() -> void:
    if font_diag_report == null:
        return
    DisplayServer.clipboard_set(font_diag_report.text)
    font_diag_copy_button.text = "COPIED"


func _font_diag_close() -> void:
    if font_diag_overlay != null:
        font_diag_overlay.visible = false


func _diag_update() -> void:
    if diagnostic_readout == null or not diagnostic_readout.visible:
        return
    var version_info: Dictionary = Engine.get_version_info()
    var engine_version: String = str(version_info.get("string", "unknown"))
    var viewport: Vector2 = get_viewport().get_visible_rect().size
    var atlas_present: bool = ResourceLoader.exists("res://assets/ui/sera_matte_icon_atlas.webp")
    var card_count: int = 0
    var visible_count: int = 0
    var real_icons: int = 0
    var virtual_total: int = 0
    var first_card: Button = null
    var row_count: int = 0
    if item_layer != null:
        for grid_node in item_layer.get_children():
            if grid_node is not Control:
                continue
            if grid_node is ScrollContainer and grid_node.has_method("configure"):
                var entries: Array = grid_node.get("entries")
                var cards: Array = grid_node.get("pool")
                virtual_total += entries.size()
                row_count += ceili(float(grid_node.get("virtual_slots")) /
                    float(grid_node.get("columns")))
                for candidate in cards:
                    var card: Button = candidate as Button
                    card_count += 1
                    if card.is_visible_in_tree():
                        visible_count += 1
                    var texture: TextureRect = card.get_node("ItemArt") as TextureRect
                    if texture.texture != null:
                        real_icons += 1
                    if first_card == null:
                        first_card = card
                continue
            row_count += grid_node.get_child_count()
            for row_node in grid_node.get_children():
                for child in row_node.get_children():
                    if child is Button:
                        var card: Button = child as Button
                        card_count += 1
                        if card.is_visible_in_tree():
                            visible_count += 1
                        if card.icon != null:
                            real_icons += 1
                        if first_card == null:
                            first_card = card
    var first_rect: String = "none"
    if first_card != null:
        var rect: Rect2 = first_card.get_global_rect()
        first_rect = "(%d,%d) %dx%d" % [
            int(rect.position.x), int(rect.position.y),
            int(rect.size.x), int(rect.size.y)]
    diagnostic_readout.text = (
        "Godot %s / %s | save=%d\n" % [engine_version, OS.get_name(),
            SeraSave.active_slot]
        + "section: %s | stage: %s\n" % [diag_section, diag_stage]
        + "created %d/%d | icons %d | slots: %d visible %d, art %d\n" % [
            diag_created, diag_expected, diag_icon_count,
            card_count, visible_count, real_icons]
        + "virtual %d items | " % virtual_total
        + "atlas: %s | rows %d | viewport: %dx%d\n" % [
            "OK" if atlas_present else "MISSING", row_count,
            int(viewport.x), int(viewport.y)]
        + "first: " + first_rect + "\n"
        + "icon source: " + IconAtlas.atlas_status())

func _clear_actions() -> void:
    warehouse_bulk_selecting = false
    warehouse_bulk_selection.clear()
    warehouse_bulk_button = null
    warehouse_bulk_cancel = null
    _recovery_drag_reset()
    recovery_drag_sources.clear()
    recovery_drop_slots.clear()
    recovery_palette_tiles.clear()
    recovery_drop_tray = null
    actions_scroll.set("pointer_route", Callable())
    _set_warehouse_header_marks()
    # Warehouse navigation is non-scrollable; restore scrolling for all other
    # LABO pages before rebuilding their native action controls.
    actions_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
    actions_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
    actions_scroll.scroll_horizontal = 0
    modal_actions.add_theme_constant_override("separation",9)
    _configure_page_scroll()
    for child in modal_actions.get_children():
        modal_actions.remove_child(child)
        child.queue_free()
    if item_layer != null:
        for child in item_layer.get_children():
            if child.has_meta("resident_card_page"):
                _park_card_page(child as Control)
            else:
                item_layer.remove_child(child)
                child.queue_free()
    # _clear_actions runs before screen titles are reassigned.
    # Refresh after the page is built, without polling every frame.
    call_deferred("_refresh_modal_name_underline")

func _refresh_modal_name_underline() -> void:
    if modal_title != null and is_instance_valid(modal_title):
        LaboSkin.refresh_name_underline(modal_title)

func _invoke_scroll_action(action: Callable, scroll: ScrollContainer) -> void:
    # A screen drag may release on the same Button; never treat it as a tap.
    if scroll != null and scroll.has_method("touch_drag_consumed") and (
            bool(scroll.call("touch_drag_consumed"))):
        return
    if action.is_valid():
        action.call()


## Reuse native Android Buttons with a shared, non-glowing console skin.
func _style_terminal_segment(button: Button) -> void:
    button.add_theme_font_override("font", LaboSkin.control_font())
    button.add_theme_stylebox_override("normal", LaboSkin.terminal_segment_style("normal"))
    button.add_theme_stylebox_override("hover", LaboSkin.terminal_segment_style("hover"))
    button.add_theme_stylebox_override("pressed", LaboSkin.terminal_segment_style("selected"))
    button.add_theme_stylebox_override("hover_pressed", LaboSkin.terminal_segment_style("selected"))
    button.add_theme_stylebox_override("disabled", LaboSkin.terminal_segment_style("disabled"))
    button.add_theme_stylebox_override("focus", LaboSkin.terminal_segment_style("normal"))
    button.add_theme_color_override("font_color", Color("#c9e6ea"))
    button.add_theme_color_override("font_pressed_color", Color("#e3eff3"))
    button.add_theme_color_override("font_hover_pressed_color", Color("#e3eff3"))
    button.add_theme_color_override("font_hover_color", Color("#e3eff3"))
    if button.toggle_mode:
        var selected_mark := ColorRect.new()
        selected_mark.name = "SelectedTabMark"
        selected_mark.color = Color("#9bf1ed")
        selected_mark.position = Vector2(6.0, 6.0)
        selected_mark.size = Vector2(6.0, 6.0)
        selected_mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
        selected_mark.visible = button.button_pressed
        button.add_child(selected_mark)
        button.toggled.connect(func(pressed: bool) -> void:
            selected_mark.visible = pressed)


func _add_labo_mark_icon(button: Button, kind: String) -> void:
    # Native vector pictogram: no missing-font symbols and no extra texture.
    var icon: Control = MarkIcon.new()
    icon.name = "JunkMarkIcon" if kind == "junk" else "FavoriteMarkIcon"
    icon.set("kind", kind)
    icon.anchor_top = 0.5
    icon.anchor_bottom = 0.5
    icon.offset_left = 15.0
    icon.offset_right = 39.0
    icon.offset_top = -12.0
    icon.offset_bottom = 12.0
    icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
    button.add_child(icon)


func _set_warehouse_header_marks(favorite: bool = false, junk: bool = false) -> void:
    if warehouse_header_marks == null:
        return
    var favorite_icon: Control = warehouse_header_marks.get_node(
        "WarehouseHeaderFavoriteMarkIcon") as Control
    var junk_icon: Control = warehouse_header_marks.get_node(
        "WarehouseHeaderJunkMarkIcon") as Control
    favorite_icon.visible = favorite
    junk_icon.visible = junk
    warehouse_header_marks.visible = favorite or junk


func _add_terminal_notice(message: String) -> void:
    if message.is_empty():
        return
    var notice := Label.new()
    notice.name = "TerminalStatus"
    notice.text = "SYSTEM / " + message
    notice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    notice.add_theme_font_override("font", LaboSkin.ui_font())
    notice.add_theme_font_size_override("font_size", 17)
    notice.add_theme_color_override("font_color", Color("#93d2db"))
    notice.mouse_filter = Control.MOUSE_FILTER_IGNORE
    modal_actions.add_child(notice)


func _add_action(label: String, detail: String) -> void:
    var button := Button.new()
    button.text = label
    button.custom_minimum_size.y = 88.0
    button.add_theme_font_size_override("font_size", 22)
    button.add_theme_font_override("font", LaboSkin.control_font())
    button.pressed.connect(_invoke_scroll_action.bind(_show_detail.bind(detail),
        actions_scroll))
    modal_actions.add_child(button)

func _switch_section(target: String) -> void:
    _dismiss_confirmation()
    match target:
        "craft":
            # Avoid constructing and immediately discarding the four LABO-home
            # action buttons (and their deferred icons) on every craft tap.
            if modal == null:
                return
            active_key = "LABO"
            modal.visible = true
            _set_labo_hero(true, "LABO")
            modal_body.visible = false
            _show_prototype_catalog()
        "materials":
            open_facility("SMELTER")
        "warehouse":
            open_facility("STORAGE")


func _sync_section_tabs() -> void:
    if section_tabs == null:
        return
    var current: String = ""
    match active_key:
        "LABO":
            if page in ["prototypes", "prototype_detail"]:
                current = "TabCraft"
        "SMELTER", "RECYCLER":
            current = "TabMaterials"
        "STORAGE":
            current = "TabWarehouse"
    if terminal_code != null:
        match active_key:
            "LABO":
                terminal_code.text = "ASSEMBLY / " + craft_slot.to_upper()
            "SMELTER", "RECYCLER":
                terminal_code.text = "MATERIAL"
            "STORAGE":
                terminal_code.text = ("ARCHIVE / 12" if warehouse_section == "materials"
                    else "HANGAR / %03d" % SeraSave.get_visible_owned_prototypes(warehouse_slot).size())
            _:
                terminal_code.text = ""
        terminal_code.visible = get_viewport().get_visible_rect().size.x >= 460.0
    if module_caption != null:
        match current:
            "TabCraft":
                module_caption.text = "01 / SHELL FABRICATION"
            "TabMaterials":
                module_caption.text = "02 / MATERIAL REFINERY"
            "TabWarehouse":
                module_caption.text = ("03 / MATERIAL MANIFEST"
                    if warehouse_section == "materials" else "03 / EQUIPMENT ARCHIVE")
            _:
                module_caption.text = "SERA / FIELD TERMINAL"
    if module_status != null:
        module_status.visible = get_viewport().get_visible_rect().size.x >= 580.0
        module_status.text = ("READY / 20 SLOTS" if current == "TabCraft" else
            "REFINE / ONLINE" if current == "TabMaterials" else
            "STORAGE / ONLINE" if current == "TabWarehouse" else
            "SYSTEM / ONLINE")
    for child in section_tabs.get_children():
        if child is Button:
            var button: Button = child as Button
            var selected: bool = button.name == current
            button.button_pressed = selected
            button.add_theme_font_size_override("font_size", _section_label_font_size(button))
            var selected_mark: ColorRect = button.get_node_or_null("SelectedTabMark") as ColorRect
            if selected_mark != null:
                selected_mark.visible = selected
            button.custom_minimum_size.y = (
                LABO_NAV_HEIGHT + 18.0 if selected else LABO_NAV_HEIGHT)


func open_facility(key: String) -> void:
    if key == "GENERATOR":
        # The controller opens its physical connected 3D grid stage instead
        # of covering the outdoor world with the generic field modal.
        power_board_requested.emit()
        return
    var spec: Dictionary = _spec_for(key)
    if modal == null or spec.is_empty():
        return
    _dismiss_confirmation()
    if warehouse_detail_popup != null:
        warehouse_detail_popup.close_item()
    active_key = key
    page = "home"
    modal_body.visible = not key in ["LABO", "SMELTER", "RECYCLER", "STORAGE"]
    modal_title.text = str(spec["name"])
    modal.visible = true
    _set_labo_hero(key in ["LABO", "SMELTER", "RECYCLER", "STORAGE"], key)
    # LABO has no separate landing menu: the first frame is the craft list.
    # Bypass home-action allocation and retain the three persistent nav tabs.
    if key == "LABO":
        _show_prototype_catalog()
        return
    _clear_actions()
    match key:
        "SCRAP_COLLECTOR":
            recovery_drafts.clear()
            recovery_target_drafts.clear()
            recovery_view = "workbench"
            _recovery_select_boss("bittaran", true)
        "SMELTER":
            _show_conversion(1)
        "RECYCLER":
            _show_conversion(-1)
        "STORAGE":
            _show_inventory("equipment")
        "BUILD_TERMINAL":
            modal_body.text = "建設端末\nフィールド上の設備や床・通路を管理します。"
            _add_action("拠点の発展", "施設を一棟に集約せず、資源・生産・発展設備をフィールド上に独立配置します。\n配置変更と建設コストは今後実装します。")
    if page == "home":
        _configure_page_scroll(0, true)
    _sync_section_tabs()

# Recovery terminal: native portrait controls, no extra 3D viewport or polling.
const RECOVERY_CODES: Dictionary = {"discharge": "DCH", "cool": "CLG", "cut": "CUT",
    "joint": "JNT", "precision": "PRC", "crush": "CRS", "sort": "SRT"}
const RECOVERY_MATERIALS: Array = [
    ["armor", "装甲", "#a1b6c4"], ["joint", "関節", "#63aeb9"],
    ["electronics", "電子", "#e4b36d"], ["composite", "複合", "#8c9fc6"]]

func _recovery_select_boss(boss: String, opening: bool = false) -> void:
    if not opening:
        recovery_drafts[recovery_boss] = recovery_plan.duplicate()
        recovery_target_drafts[recovery_boss] = {"family":recovery_family,"gear":recovery_gear_goal}
    recovery_boss = boss
    var saved_target: Dictionary = SeraSave.get_scrap_recovery_target(boss)
    var draft: Dictionary = recovery_target_drafts.get(boss,saved_target)
    recovery_family = str(draft.get("family","scrap")) if SeraSave.validation_mode else "scrap"
    recovery_gear_goal = str(draft.get("gear","")) if SeraSave.validation_mode else ""
    recovery_plan = ScrapRecovery.sanitize_plan(recovery_drafts.get(boss, SeraSave.get_scrap_recovery_plan(boss)))
    recovery_inspect_stage = -1
    recovery_notice = "未保存" if recovery_plan != SeraSave.get_scrap_recovery_plan(boss) or (SeraSave.validation_mode and draft != saved_target) else ""
    _render_recovery()

func _recovery_change(id: String, index: int, shift: int) -> void:
    if index < 0:
        var candidate: Array = recovery_plan.duplicate()
        candidate.append(id)
        if ScrapRecovery.sanitize_plan(candidate) != candidate:
            return
        recovery_plan = candidate
    elif index < recovery_plan.size():
        if shift == 0:
            recovery_plan.remove_at(index)
        elif index + shift >= 0 and index + shift < recovery_plan.size():
            var old: Variant = recovery_plan[index]
            recovery_plan[index] = recovery_plan[index + shift]
            recovery_plan[index + shift] = old
    if index < 0:
        recovery_inspect_stage = recovery_plan.size() - 1
    elif shift == 0:
        recovery_inspect_stage = mini(index, recovery_plan.size() - 1)
    else:
        recovery_inspect_stage = clampi(index + shift, 0, recovery_plan.size() - 1)
    recovery_notice = "未保存"
    _render_recovery(true)

func _recovery_save() -> void:
    var saved: bool = SeraSave.set_scrap_recovery_plan(recovery_boss,recovery_plan,recovery_family if SeraSave.validation_mode else "",recovery_gear_goal)
    recovery_notice = "回収目的と工程を保存しました" if saved else "保存できません。セーブデータを確認してください。"
    if saved:
        recovery_drafts[recovery_boss] = recovery_plan.duplicate()
        recovery_target_drafts[recovery_boss] = {"family":recovery_family,"gear":recovery_gear_goal}
    _render_recovery(true)

func _recovery_set_goal(bonus: int) -> void:
    recovery_goal_bonus = clampi(bonus,1,2)
    _render_recovery(true)

func _recovery_reward_base() -> int:
    # V8 direct victory scrap, excluding part-break, first-win and GRID.
    # For normal mode or virtual targets this is an explicitly marked example.
    return int(RecoveryEconomy.BASE_REWARD[ScrapRecovery.GOALS.find(recovery_family)]) if SeraSave.validation_mode else int(RecoveryEconomy.BASE_REWARD[0])

func _recovery_preview(plan: Array) -> int:
    var base: int = _recovery_reward_base()
    if SeraSave.validation_mode:
        return base + int(ScrapRecovery.targeted_preview(recovery_boss,recovery_family,plan)["count"])
    return ScrapRecovery.preview_scrap(base,recovery_boss,plan)

func _recovery_set_family(family: String) -> void:
    if not ScrapRecovery.GOALS.has(family):
        return
    recovery_family = family
    recovery_notice = "未保存"
    _render_recovery(true)

func _recovery_cycle_gear(delta: int) -> void:
    var choices: Array = [""]
    choices.append_array(PrototypeCatalog.selectable_order(true))
    var index: int = choices.find(recovery_gear_goal)
    recovery_gear_goal = str(choices[posmod(index+delta,choices.size())])
    recovery_notice = "未保存"
    _render_recovery(true)

func _recovery_goal_deficit(family: String) -> int:
    var recipe: Dictionary = RecoveryEconomy.gear_recipe(recovery_gear_goal)
    var requirements: Dictionary = recipe.get("materials",{})
    var stock: Dictionary = SeraSave.get_material_inventory()
    var needed: int = 0
    var owned: int = 0
    for tier in ["low","mid","high"]:
        var weight: int = 1 if tier == "low" else (2 if tier == "mid" else 4)
        needed += int(requirements.get(family+"_"+tier,0))*weight
        owned += int(stock.get(family+"_"+tier,0))*weight
    return maxi(0,needed-owned)

func _recovery_hint(id: String, state: Dictionary) -> String:
    match id:
        "discharge":
            return "精密解体の電力損失を防ぐ" if float(state["charge"]) > 0.0 and float(state["electronics"]) > 0.0 else "残留電力なし・効果小"
        "cool":
            return "精密解体・圧壊の熱損失を防ぐ" if float(state["heat"]) > 0.0 and float(state["composite"]) > 0.0 else "残留熱なし・効果小"
        "cut":
            return "装甲を回収・内部を全開放"
        "joint":
            return "先に装甲切断で関節を露出" if float(state["exposure"]) < 0.99 else "露出した関節を回収"
        "precision":
            return "先に装甲切断で内部を露出" if float(state["exposure"]) < 0.99 else "関節・電子・複合材を回収"
        "crush":
            return "全体を破砕・一部を損失"
        "sort":
            return "破片を回収" if float(state["fragments"]) > 0.001 else "破片がないため効果なし"
    return ""

# Read the actual before/after states from the same evaluator that pays rewards.
# Percentages describe the simulated wreck, not inventory item counts.
func _recovery_state_percent(state: Dictionary, key: String) -> int:
    return roundi(float(state.get(key,0.0))*100.0)

func _recovery_remaining_percent(state: Dictionary, keys: Array) -> int:
    var profile: Dictionary = ScrapRecovery.BOSSES[recovery_boss]
    var total: float = 0.0
    var remaining: float = 0.0
    for key in keys:
        total += float(profile.get(key,0.0))
        remaining += float(state.get(key,0.0))
    return roundi(100.0*remaining/total) if total>0.0 else 0

func _recovery_step_effect(id: String, before: Dictionary, after: Dictionary) -> String:
    match id:
        "discharge":
            return "電力%d→%d%%" % [_recovery_state_percent(before,"charge"),_recovery_state_percent(after,"charge")]
        "cool":
            return "熱%d→%d%%" % [_recovery_state_percent(before,"heat"),_recovery_state_percent(after,"heat")]
        "cut":
            return "露出%d→%d%%" % [_recovery_state_percent(before,"exposure"),_recovery_state_percent(after,"exposure")]
        "joint":
            return "関節残%d→%d%%" % [_recovery_remaining_percent(before,["joint"]),_recovery_remaining_percent(after,["joint"])]
        "precision":
            return "内部残%d→%d%%" % [_recovery_remaining_percent(before,["joint","electronics","composite"]),_recovery_remaining_percent(after,["joint","electronics","composite"])]
        "crush","sort":
            var gain: float = float(after["recovered_by"]["scrap"])-float(before["recovered_by"]["scrap"])
            return "廃材回収+%.1fpt" % gain if gain>0.001 else "回収なし"
    return ""

func _recovery_step_reason(id: String, before: Dictionary, after: Dictionary) -> String:
    match id:
        "discharge":
            if float(before["electronics"])<=0.001:
                return "電子部品が残っていないため保護対象なし"
            return "精密解体前に放電すると電子の損失を防げる"
        "cool":
            if float(before["composite"])<=0.001:
                return "複合材が残っていないため保護対象なし"
            return "精密解体前に冷却すると有機材の損失を防げる"
        "cut":
            return "装甲を回収し、関節・内部材を取り出しやすくする"
        "joint":
            if float(before["joint"])<=0.001:
                return "回収できる関節が残っていない"
            return "先に装甲切断すると回収できる関節が増える" if float(before["exposure"])<0.99 else "露出した関節を金属として回収する"
        "precision":
            if float(before["joint"])+float(before["electronics"])+float(before["composite"])<=0.001:
                return "内部材が残っていないため回収できない"
            if float(before["exposure"])<0.99:
                return "先に装甲切断すると内部材の回収量が増える"
            if recovery_family=="electronics" and float(before["charge"])>0.0 and float(before["electronics"])>0.0:
                return "先に放電すると電子の損失を減らせる"
            if recovery_family=="organic" and float(before["heat"])>0.0 and float(before["composite"])>0.0:
                return "先に冷却すると有機材の損失を減らせる"
            return "露出した関節・電子・有機材を回収する"
        "crush":
            return "残りの部材を廃材化。精密回収はできなくなる" if float(before["armor"])+float(before["joint"])+float(before["electronics"])+float(before["composite"])>0.001 else "破砕できる部材が残っていない"
        "sort":
            return "破片を廃材として回収する" if float(before["fragments"])>0.001 else "先に切断や圧壊で破片を作る必要がある"
    return ""

func _recovery_result_score(result: Dictionary) -> float:
    return (ScrapRecovery.goal_score(recovery_boss,recovery_family,result) if SeraSave.validation_mode else float(result["efficiency"]))*100.0

func _recovery_inspect(index: int) -> void:
    recovery_inspect_stage = index
    _render_recovery(true)

func _recovery_text(parent: Control, value: String, font_size: int = 20,
        tint: String = "#c9e6ea", data_font: bool = false) -> Label:
    var label := Label.new()
    label.text = value
    label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    label.mouse_filter = Control.MOUSE_FILTER_IGNORE
    label.add_theme_font_override("font", LaboSkin.tracked_data_font() if data_font else LaboSkin.ui_font())
    label.add_theme_font_size_override("font_size", font_size)
    label.add_theme_color_override("font_color", Color(tint))
    parent.add_child(label)
    return label

func _recovery_panel(parent: Control, accent: String = "#55798a", padding: int = 10) -> VBoxContainer:
    var shell := PanelContainer.new()
    var style := StyleBoxFlat.new()
    style.bg_color = Color("#101d28")
    style.set_border_width_all(1)
    style.border_width_left = 3
    style.border_color = Color(accent)
    style.content_margin_left = float(padding)
    style.content_margin_right = float(padding)
    style.content_margin_top = float(padding)
    style.content_margin_bottom = float(padding)
    shell.add_theme_stylebox_override("panel", style)
    shell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    shell.mouse_filter = Control.MOUSE_FILTER_PASS
    parent.add_child(shell)
    var column := VBoxContainer.new()
    column.add_theme_constant_override("separation", 5)
    column.mouse_filter = Control.MOUSE_FILTER_PASS
    shell.add_child(column)
    return column

func _recovery_button(parent: Control, caption: String, action: Callable,
        disabled: bool = false, height: float = 54.0) -> Button:
    var button := Button.new()
    button.text = caption
    button.custom_minimum_size.y = height
    button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    button.add_theme_font_size_override("font_size", 19)
    button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
    _style_terminal_segment(button)
    # Do not propagate caption width into the scroll or outer modal.
    button.clip_text = true
    button.custom_minimum_size.x = 0.0
    button.disabled = disabled
    button.pressed.connect(_invoke_scroll_action.bind(action, actions_scroll))
    parent.add_child(button)
    return button

func _recovery_meter(parent: Control, value: float, tint: String, height: float = 9.0) -> void:
    var meter := ProgressBar.new()
    meter.max_value = 100.0
    meter.value = clampf(value, 0.0, 100.0)
    meter.show_percentage = false
    meter.custom_minimum_size.y = height
    meter.mouse_filter = Control.MOUSE_FILTER_IGNORE
    var background := StyleBoxFlat.new()
    background.bg_color = Color("#263743")
    var fill := StyleBoxFlat.new()
    fill.bg_color = Color(tint)
    meter.add_theme_stylebox_override("background", background)
    meter.add_theme_stylebox_override("fill", fill)
    parent.add_child(meter)

func _recovery_stat(parent: Control, caption: String, value: String, tint: String) -> void:
    var column := _recovery_panel(parent, "#344d5b", 8)
    _recovery_text(column, caption, 15, "#a0b8c3")
    _recovery_text(column, value, 30, tint, true)

func _recovery_restore_scroll(value: int) -> void:
    if page == "recovery" and active_key == "SCRAP_COLLECTOR":
        actions_scroll.scroll_vertical = value


# Small cached vector pictograms: no imported textures, no additional viewport.
const RECOVERY_PIECE_ART: Dictionary = {
    "discharge": ["#e4b36d", '<path d="M25 5L11 25H23L19 43L37 19H25Z"/>'],
    "cool": ["#8bd8f0", '<path d="M24 5V43M8 14L40 34M8 34L40 14M18 9L24 15L30 9M18 39L24 33L30 39M8 20L16 19L13 11M40 28L32 29L35 37M8 28L16 29L13 37M40 20L32 19L35 11"/>'],
    "cut": ["#b8cbd5", '<path d="M8 11H38V37H8Z M13 11V37M33 11V37M27 5L19 43"/>'],
    "joint": ["#63aeb9", '<circle cx="24" cy="24" r="8"/><path d="M8 8L18 18M30 30L40 40M5 14L14 5M34 43L43 34"/>'],
    "precision": ["#a5b6f0", '<rect x="13" y="13" width="22" height="22" rx="2"/><rect x="19" y="19" width="10" height="10"/><path d="M18 5V13M30 5V13M18 35V43M30 35V43M5 18H13M5 30H13M35 18H43M35 30H43"/>'],
    "crush": ["#e79a83", '<path d="M7 8H41V15H7Z M7 33H41V40H7Z M24 17V23M19 20L24 25L29 20M24 31V25M19 28L24 23L29 28"/>'],
    "sort": ["#9ce2d3", '<path d="M5 8H43L29 25V39L19 43V25Z M12 14H36M17 20H31"/>'],
    "armor": ["#a1b6c4", '<path d="M8 12L24 6L40 12V26L24 42L8 26Z M15 15L24 12L33 15V24L24 33L15 24Z"/>'],
    "electronics": ["#e4b36d", '<rect x="12" y="12" width="24" height="24"/><rect x="18" y="18" width="12" height="12"/><path d="M18 5V12M30 5V12M18 36V43M30 36V43M5 18H12M5 30H12M36 18H43M36 30H43"/>'],
    "composite": ["#8c9fc6", '<path d="M6 16L24 6L42 16L24 26Z M6 24L24 34L42 24M6 32L24 42L42 32"/>'],
    "empty": ["#78919e", '<path d="M24 12V36M12 24H36"/>']
}
const RECOVERY_PIECE_EFFECT: Dictionary = {
    "discharge": "電力除去", "cool": "熱除去", "cut": "装甲・内部露出",
    "joint": "関節を回収", "precision": "関節・電子・複合",
    "crush": "全素材・損失大", "sort": "破片を回収"
}
var recovery_piece_icons: Dictionary = {}

func _recovery_piece_icon(key: String) -> Texture2D:
    if recovery_piece_icons.has(key):
        return recovery_piece_icons[key] as Texture2D
    var art: Array = RECOVERY_PIECE_ART.get(key, RECOVERY_PIECE_ART["empty"])
    var svg: String = '<svg xmlns="http://www.w3.org/2000/svg" width="44" height="44" viewBox="0 0 48 48"><g fill="none" stroke="%s" stroke-width="3" stroke-linecap="round" stroke-linejoin="round">%s</g></svg>' % [art[0], art[1]]
    var image := Image.new()
    if image.load_svg_from_string(svg) != OK:
        return null
    var texture := ImageTexture.create_from_image(image)
    recovery_piece_icons[key] = texture
    return texture

func _recovery_piece(parent: Control, key: String, caption: String, action: Callable,
        disabled: bool = false, selected: bool = false, height: float = 82.0, compact: bool = false) -> Button:
    var button := _recovery_button(parent, caption, action, disabled, height)
    button.icon = _recovery_piece_icon(key)
    button.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
    button.alignment = HORIZONTAL_ALIGNMENT_LEFT
    button.add_theme_constant_override("h_separation", 6)
    button.add_theme_font_size_override("font_size", 16 if get_viewport().get_visible_rect().size.x < 540.0 else 19)
    button.expand_icon = true
    button.add_theme_constant_override("icon_max_width",34)
    var art: Array = RECOVERY_PIECE_ART.get(key, RECOVERY_PIECE_ART["empty"])
    var tint := Color(str(art[0]))
    var style := StyleBoxFlat.new()
    style.bg_color = Color("#182b38") if not disabled else Color("#111d26")
    style.border_color = Color("#9cf0ed") if selected else tint.darkened(0.35 if not disabled else 0.72)
    style.set_border_width_all(2 if selected else 1)
    style.border_width_left = 4
    style.set_corner_radius_all(5)
    style.content_margin_left = 7.0
    style.content_margin_right = 5.0
    style.content_margin_top = 5.0
    style.content_margin_bottom = 5.0
    button.add_theme_stylebox_override("disabled" if disabled else "normal", style)
    if compact:
        button.add_theme_constant_override("h_separation",3)
        button.add_theme_constant_override("icon_max_width",24)
        button.add_theme_font_size_override("font_size",16 if get_viewport().get_visible_rect().size.x < 540.0 else 17)
        for state_name in ["normal","hover","pressed","hover_pressed","disabled","focus"]:
            var compact_style := button.get_theme_stylebox(state_name).duplicate() as StyleBox
            compact_style.content_margin_left = 5.0
            compact_style.content_margin_right = 3.0
            compact_style.content_margin_top = 2.0
            compact_style.content_margin_bottom = 2.0
            button.add_theme_stylebox_override(state_name,compact_style)
    return button

func _recovery_blocks(parent: Control, value: float, tint: String) -> void:
    var row := HBoxContainer.new()
    row.add_theme_constant_override("separation", 3)
    row.mouse_filter = Control.MOUSE_FILTER_IGNORE
    parent.add_child(row)
    for i in range(10):
        var cell := ColorRect.new()
        cell.color = Color(tint) if value >= float(i + 1) * 10.0 - 0.001 else Color("#263743")
        if value > float(i) * 10.0 and value < float(i + 1) * 10.0:
            cell.color = Color("#263743").lerp(Color(tint), (value - float(i) * 10.0) / 10.0)
        cell.custom_minimum_size.y = 11.0
        cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
        row.add_child(cell)

func _recovery_structure(parent: Control, profile: Dictionary, before: Dictionary,
        state: Dictionary, stage_name: String) -> void:
    var panel := _recovery_panel(parent, "#55798a")
    var title := _recovery_text(panel, "素材構造  /  " + stage_name, 18, "#90b9c8")
    title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    var legend := _recovery_text(panel, "残存ブロック：色が消えるほど解体済み", 15, "#a0b8c3")
    legend.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    var grid := GridContainer.new()
    grid.columns = 2
    grid.add_theme_constant_override("h_separation", 6)
    grid.add_theme_constant_override("v_separation", 6)
    panel.add_child(grid)
    for material in RECOVERY_MATERIALS:
        var key: String = str(material[0])
        var tint: String = str(material[2])
        var changed: bool = absf(float(before[key]) - float(state[key])) > 0.001
        var cell := _recovery_panel(grid, tint if changed else "#344d5b", 5)
        var row := HBoxContainer.new()
        cell.add_child(row)
        var icon := TextureRect.new()
        icon.texture = _recovery_piece_icon(key)
        icon.custom_minimum_size = Vector2(30.0, 30.0)
        icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
        icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
        icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
        row.add_child(icon)
        _recovery_text(row, str(material[1]), 18, tint)
        var change: String = "%.1f → %.1f" % [before[key], state[key]] if changed else "%.1f / %.0f" % [state[key], profile[key]]
        _recovery_text(cell, change, 17, "#e1edf0")
        _recovery_blocks(cell, 100.0 * float(state[key]) / maxf(1.0, float(profile[key])), tint)
    var hazards := HBoxContainer.new()
    panel.add_child(hazards)
    for hazard in [["charge", "discharge", "電力"], ["heat", "cool", "熱"]]:
        var key: String = str(hazard[0])
        var changed: bool = absf(float(before[key]) - float(state[key])) > 0.001
        var cell := _recovery_panel(hazards, "#e4b36d" if changed else "#344d5b", 5)
        var row := HBoxContainer.new()
        cell.add_child(row)
        var icon := TextureRect.new()
        icon.texture = _recovery_piece_icon(str(hazard[1]))
        icon.custom_minimum_size = Vector2(24.0, 24.0)
        icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
        icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
        icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
        row.add_child(icon)
        var hazard_text: String = "%s %.0f%%" % [hazard[2], float(state[key]) * 100.0]
        if changed:
            hazard_text = "%s %.0f→%.0f%%" % [hazard[2], float(before[key]) * 100.0, float(state[key]) * 100.0]
        var hazard_label := _recovery_text(row, hazard_text, 16, "#e4b36d")
        hazard_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
        hazard_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        _recovery_blocks(cell, float(state[key]) * 100.0, "#e4b36d")



# Exclusive pointer capture via LABO scroll: works with raw Android touch
# (mouse emulation disabled) and desktop mouse, without triggering a scroll.
var recovery_drag_sources: Array[Dictionary] = []
var recovery_drop_slots: Array[Button] = []
var recovery_palette_tiles: Array[Button] = []
var recovery_palette_columns: int = 3
var recovery_fit_pending: bool = false
var recovery_drop_tray: Control
var recovery_drag_source: Dictionary = {}
var recovery_drag_finger: int = -2 # -2 idle, -1 mouse, >=0 touch
var recovery_drag_origin := Vector2.ZERO
var recovery_drag_point := Vector2.ZERO
var recovery_drag_ghost: PanelContainer
var recovery_drag_reward_label: Label
var recovery_drag_effect_label: Label
var recovery_drag_reason_label: Label
var recovery_drag_preview_target: int = -999
var recovery_drag_moved: bool = false
var recovery_drag_scroll_fraction: float = 0.0

func _recovery_drag_register(button: Button, id: String, index: int) -> void:
    recovery_drag_sources.append({"button": button, "id": id, "index": index})

func _recovery_drag_reset() -> void:
    if not recovery_drag_source.is_empty():
        var source: Button = recovery_drag_source.get("button") as Button
        if is_instance_valid(source):
            source.modulate = Color.WHITE
    for slot in recovery_drop_slots:
        if is_instance_valid(slot):
            slot.modulate = Color.WHITE
    if is_instance_valid(recovery_drop_tray):
        recovery_drop_tray.modulate = Color.WHITE
    if is_instance_valid(recovery_drag_ghost):
        recovery_drag_ghost.hide()
        recovery_drag_ghost.queue_free()
    recovery_drag_ghost = null
    recovery_drag_reward_label = null
    recovery_drag_effect_label = null
    recovery_drag_reason_label = null
    recovery_drag_preview_target = -999
    recovery_drag_source = {}
    recovery_drag_finger = -2
    recovery_drag_moved = false
    recovery_drag_scroll_fraction = 0.0

func _recovery_drag_hit(control: Control, point: Vector2) -> bool:
    return is_instance_valid(control) and control.is_visible_in_tree() and actions_scroll.get_global_rect().has_point(point) and control.get_global_rect().has_point(point)

func _recovery_drag_candidate(id: String, source_index: int, to: int) -> Array:
    var candidate: Array = recovery_plan.duplicate()
    if source_index >= 0:
        if source_index >= candidate.size() or candidate[source_index] != id:
            return []
        candidate.remove_at(source_index)
    elif candidate.has(id):
        return []
    if to < 0: # explicit return tray; palette pieces cannot be removed
        return candidate if source_index >= 0 else []
    candidate.insert(clampi(to, 0, candidate.size()), id)
    return candidate

func _recovery_drag_valid(id: String, source_index: int, to: int, candidate: Array) -> bool:
    if source_index >= 0 and (source_index >= recovery_plan.size() or recovery_plan[source_index] != id):
        return false
    if source_index < 0 and (to < 0 or recovery_plan.has(id)):
        return false
    var expected: int = recovery_plan.size() + (1 if source_index < 0 else (-1 if to < 0 else 0))
    return candidate.size() == expected and ScrapRecovery.sanitize_plan(candidate) == candidate

func _recovery_drag_target(point: Vector2) -> int:
    for i in range(recovery_drop_slots.size()):
        if _recovery_drag_hit(recovery_drop_slots[i], point):
            return i
    if _recovery_drag_hit(recovery_drop_tray, point):
        return -1
    return -2

func _recovery_drag_start_ghost() -> void:
    var id: String = str(recovery_drag_source["id"])
    recovery_drag_ghost = PanelContainer.new()
    recovery_drag_ghost.mouse_filter = Control.MOUSE_FILTER_IGNORE
    recovery_drag_ghost.z_index = 50
    var style := StyleBoxFlat.new()
    style.bg_color = Color("#203c4b")
    style.border_color = Color("#9cf0ed")
    style.set_border_width_all(2)
    style.set_corner_radius_all(5)
    style.content_margin_left = 10.0
    style.content_margin_right = 10.0
    style.content_margin_top = 5.0
    style.content_margin_bottom = 5.0
    recovery_drag_ghost.add_theme_stylebox_override("panel", style)
    modal.add_child(recovery_drag_ghost)
    recovery_drag_ghost.custom_minimum_size = Vector2(minf(390.0,modal.size.x-20.0), 104)
    var row := HBoxContainer.new()
    row.mouse_filter = Control.MOUSE_FILTER_IGNORE
    recovery_drag_ghost.add_child(row)
    var icon := TextureRect.new()
    icon.texture = _recovery_piece_icon(id)
    icon.custom_minimum_size = Vector2(42, 42)
    icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
    icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
    row.add_child(icon)
    var ghost_text := VBoxContainer.new()
    ghost_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
    ghost_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    row.add_child(ghost_text)
    _recovery_text(ghost_text, str(ScrapRecovery.STEPS[id]["name"]), 19, "#e1edf0")
    recovery_drag_reward_label = _recovery_text(ghost_text,"配置先を選択",17,"#90e0db")
    recovery_drag_effect_label = _recovery_text(ghost_text,"",17,"#e1edf0")
    recovery_drag_reason_label = _recovery_text(ghost_text,"",15,"#a0b8c3")
    recovery_drag_preview_target = -999
    var source: Button = recovery_drag_source["button"] as Button
    source.modulate = Color(0.55, 0.65, 0.7, 0.65)

func _recovery_drag_feedback() -> void:
    if not is_instance_valid(recovery_drag_ghost):
        return
    var local_point: Vector2 = modal.get_global_transform_with_canvas().affine_inverse() * recovery_drag_point
    recovery_drag_ghost.position = local_point - Vector2(recovery_drag_ghost.size.x * 0.5, recovery_drag_ghost.size.y + 12.0)
    recovery_drag_ghost.position.x = clampf(recovery_drag_ghost.position.x, 0.0, maxf(0.0, modal.size.x - recovery_drag_ghost.size.x))
    recovery_drag_ghost.position.y = maxf(0.0, recovery_drag_ghost.position.y)
    var id: String = str(recovery_drag_source["id"])
    var source_index: int = int(recovery_drag_source["index"])
    var target: int = _recovery_drag_target(recovery_drag_point)
    for i in range(recovery_drop_slots.size()):
        var slot: Button = recovery_drop_slots[i]
        if not is_instance_valid(slot):
            continue
        var legal: bool = _recovery_drag_valid(id, source_index, i, _recovery_drag_candidate(id, source_index, i))
        slot.modulate = Color("#b0fff0") if legal and target == i else (Color("#f1a29a") if target == i else (Color("#d4f5f0") if legal else Color.WHITE))
    if is_instance_valid(recovery_drop_tray):
        recovery_drop_tray.modulate = Color("#ffd1a8") if target == -1 and source_index >= 0 else Color.WHITE
    var valid: bool = target != -2 and _recovery_drag_valid(id, source_index, target, _recovery_drag_candidate(id, source_index, target))
    recovery_drag_ghost.modulate = Color.WHITE if valid else Color("#c5ccd2")
    if is_instance_valid(recovery_drag_reward_label) and recovery_drag_preview_target!=target:
        recovery_drag_preview_target = target
        if valid:
            var candidate: Array = _recovery_drag_candidate(id,source_index,target)
            var current: Dictionary = ScrapRecovery.evaluate(recovery_boss,recovery_plan)
            var preview: Dictionary = ScrapRecovery.evaluate(recovery_boss,candidate)
            recovery_drag_reward_label.text = "報酬 %d→%d個 / 回収 %.0f→%.0f%%" % [_recovery_preview(recovery_plan),_recovery_preview(candidate),_recovery_result_score(current),_recovery_result_score(preview)]
            if target>=0:
                var index: int = candidate.find(id)
                var before: Dictionary = ScrapRecovery.evaluate(recovery_boss,candidate.slice(0,index))["state"]
                var after: Dictionary = preview["log"][index]["state"]
                recovery_drag_effect_label.text = _recovery_step_effect(id,before,after)
                recovery_drag_reason_label.text = _recovery_step_reason(id,before,after)
            else:
                recovery_drag_effect_label.text = "工程を取り外す"
                recovery_drag_reason_label.text = "残りの工程で報酬を再計算"
        else:
            recovery_drag_reward_label.text = "配置先を選択" if target==-2 else "配置不可"
            recovery_drag_effect_label.text = ""
            recovery_drag_reason_label.text = ""

func _recovery_drag_input(event: InputEvent) -> bool:
    if page != "recovery" or active_key != "SCRAP_COLLECTOR" or not is_menu_open():
        return false
    var finger: int = -2
    var point := Vector2.ZERO
    var down: bool = false
    var release: bool = false
    var canceled: bool = false
    if event is InputEventScreenTouch:
        finger = event.index
        point = event.position
        down = event.pressed
        release = not event.pressed
        canceled = event.canceled
    elif event is InputEventScreenDrag:
        finger = event.index
        point = event.position
    elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
        finger = -1
        point = event.position
        down = event.pressed
        release = not event.pressed
    elif event is InputEventMouseMotion:
        finger = -1
        point = event.position
    else:
        return false
    if recovery_drag_finger == -2:
        if not down or canceled:
            return false
        for entry in recovery_drag_sources:
            var button: Button = entry["button"] as Button
            if _recovery_drag_hit(button, point):
                recovery_drag_source = entry
                recovery_drag_finger = finger
                recovery_drag_origin = point
                recovery_drag_point = point
                recovery_drag_moved = false
                return true
        return false
    if finger != recovery_drag_finger:
        return true
    if event is InputEventMouseMotion and (event.button_mask & MOUSE_BUTTON_MASK_LEFT) == 0:
        _recovery_drag_reset()
        return true
    recovery_drag_point = point
    if canceled:
        _recovery_drag_reset()
        return true
    if release:
        var id: String = str(recovery_drag_source["id"])
        var source_index: int = int(recovery_drag_source["index"])
        var target: int = _recovery_drag_target(point)
        var moved: bool = recovery_drag_moved
        _recovery_drag_reset()
        if not moved:
            if source_index >= 0:
                _recovery_inspect(source_index)
            else:
                _recovery_change(id,-1,0)
            return true
        if target == -2:
            return true
        var candidate: Array = _recovery_drag_candidate(id, source_index, target)
        if not _recovery_drag_valid(id, source_index, target, candidate):
            return true
        if candidate != recovery_plan:
            recovery_plan = candidate
            recovery_notice = "未保存"
            recovery_inspect_stage = mini(source_index, candidate.size() - 1) if target < 0 else mini(target, candidate.size() - 1)
            _render_recovery(true)
        return true
    if not recovery_drag_moved and recovery_drag_origin.distance_to(point) >= 10.0:
        recovery_drag_moved = true
        _recovery_drag_start_ghost()
    if recovery_drag_moved:
        _recovery_drag_feedback()
    return true

func _recovery_drag_tick(delta: float) -> void:
    if not recovery_drag_moved or not is_instance_valid(recovery_drag_ghost):
        return
    if not is_menu_open() or page != "recovery":
        _recovery_drag_reset()
        return
    var rect: Rect2 = actions_scroll.get_global_rect()
    var edge: float = 72.0
    var velocity: float = 0.0
    if recovery_drag_point.y < rect.position.y + edge:
        velocity = -420.0 * clampf((rect.position.y + edge - recovery_drag_point.y) / edge, 0.0, 1.0)
    elif recovery_drag_point.y > rect.end.y - edge:
        velocity = 420.0 * clampf((recovery_drag_point.y - rect.end.y + edge) / edge, 0.0, 1.0)
    recovery_drag_scroll_fraction += velocity * delta
    var step: int = int(recovery_drag_scroll_fraction)
    if step != 0:
        recovery_drag_scroll_fraction -= float(step)
        var bar: VScrollBar = actions_scroll.get_v_scroll_bar()
        actions_scroll.scroll_vertical = clampi(actions_scroll.scroll_vertical + step, 0, maxi(0, floori(bar.max_value - bar.page)))
    _recovery_drag_feedback()


# Portrait workbench: short labels, no prose in the drag area, and settings /
# diagnostics are separate views. All three use the existing native scroll.
const RECOVERY_SHORT_NAMES = {"scrap":"スクラップ","alloy":"金属","electronics":"電子部品","organic":"有機素材"}
# Always-visible effects, independent of the current reward or availability.
const RECOVERY_SHORT_HINTS = {
    "discharge":"精密解体の電子保護",
    "cool":"熱から有機材を保護",
    "cut":"装甲回収・内部露出",
    "joint":"関節から金属回収",
    "precision":"金属/電子/有機回収",
    "crush":"廃材化・精密材消失",
    "sort":"破片をスクラップ化"
}

func _recovery_view_open(view: String) -> void:
    recovery_view = view
    _render_recovery()

func _recovery_gear_pick(code: String) -> void:
    recovery_gear_goal = code if RecoveryEconomy.GEAR.has(code) and not PrototypeCatalog.is_retired(code) else ""
    recovery_notice = "未保存"
    _recovery_view_open("settings")

func _recovery_selected_style(button: Button, selected: bool) -> void:
    if selected:
        button.add_theme_stylebox_override("disabled",LaboSkin.terminal_segment_style("selected"))
        button.add_theme_color_override("font_disabled_color",Color("#e3eff3"))

func _recovery_grid(parent: Control, columns: int = 2) -> GridContainer:
    var grid := GridContainer.new()
    grid.columns = columns
    grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    grid.add_theme_constant_override("h_separation",6)
    grid.add_theme_constant_override("v_separation",5)
    parent.add_child(grid)
    return grid

func _recovery_row(parent: Control) -> HBoxContainer:
    var row := HBoxContainer.new()
    row.add_theme_constant_override("separation",6)
    row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    parent.add_child(row)
    return row

func _recovery_remove_selected() -> void:
    if recovery_inspect_stage >= 0 and recovery_inspect_stage < recovery_plan.size():
        _recovery_change(str(recovery_plan[recovery_inspect_stage]),recovery_inspect_stage,0)

func _recovery_finish_layout(scroll_before: int) -> void:
    if page != "recovery" or active_key != "SCRAP_COLLECTOR" or not is_menu_open():
        return
    # Clear offsets possibly grown by the previous minimum-size layout.
    # SHOW_NEVER keeps child minimum width from expanding the outer sheet.
    modal_panel.offset_left = 0.0
    modal_panel.offset_right = 0.0
    modal_panel.offset_top = 0.0
    modal_panel.offset_bottom = 0.0
    actions_scroll.scroll_horizontal = 0
    _recovery_restore_scroll(scroll_before)
    _recovery_schedule_fit()

func _recovery_schedule_fit() -> void:
    if recovery_fit_pending or page != "recovery" or recovery_view != "workbench" or not is_menu_open():
        return
    recovery_fit_pending = true
    call_deferred("_recovery_fit_touch_targets")

func _recovery_fit_touch_targets() -> void:
    recovery_fit_pending = false
    if page != "recovery" or recovery_view != "workbench" or not is_menu_open() or recovery_drop_slots.is_empty() or recovery_palette_tiles.is_empty():
        return
    # Reserve the actual fixed UI minimum, then share remaining viewport height.
    var row_minimum: float = 0.0
    for slot in recovery_drop_slots:
        row_minimum += slot.get_combined_minimum_size().y
    var row_count: int = ceili(float(recovery_palette_tiles.size())/float(recovery_palette_columns))
    for row_index in range(row_count):
        var row_height: float = 0.0
        for col in range(recovery_palette_columns):
            var index: int = row_index * recovery_palette_columns + col
            if index < recovery_palette_tiles.size():
                row_height = maxf(row_height,recovery_palette_tiles[index].get_combined_minimum_size().y)
        row_minimum += row_height
    var fixed_height: float = maxf(0.0,modal_actions.get_combined_minimum_size().y-row_minimum)
    var available: float = maxf(0.0,actions_scroll.size.y-fixed_height-12.0)
    var slots: int = recovery_drop_slots.size()
    # Preserve touchable minimums. A very short screen can still scroll.
    var slot_height: float = 52.0
    var palette_height: float = 76.0
    var extra: float = maxf(0.0,available-slot_height*slots-palette_height*row_count)
    var palette_first: float = minf(12.0,floorf(extra/float(row_count)))
    palette_height += palette_first
    extra -= palette_first*row_count
    var shared: float = minf(26.0,floorf(extra/float(slots+row_count)))
    slot_height += shared
    palette_height += shared
    for slot in recovery_drop_slots:
        slot.custom_minimum_size.y = slot_height
    for tile in recovery_palette_tiles:
        tile.custom_minimum_size.y = palette_height

func _render_recovery(preserve_scroll: bool = false) -> void:
    var scroll_before: int = actions_scroll.scroll_vertical if preserve_scroll else 0
    _clear_actions()
    page = "recovery"
    modal_title.text = "スクラップ回収"
    modal_body.visible = false
    modal_panel.anchor_top = 0.06
    modal_panel.anchor_bottom = 0.975
    _configure_page_scroll(0,true)
    actions_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
    actions_scroll.clip_contents = true
    actions_scroll.scroll_horizontal = 0
    modal_actions.custom_minimum_size.x = 0.0
    modal_actions.add_theme_constant_override("separation",6)
    if recovery_view == "workbench":
        actions_scroll.set("pointer_route",_recovery_drag_input)
    var live: bool = SeraSave.validation_mode and recovery_boss == "bittaran"
    var base: int = _recovery_reward_base()
    var predicted: int = _recovery_preview(recovery_plan)
    var bonus: int = predicted-base
    var result: Dictionary = ScrapRecovery.evaluate(recovery_boss,recovery_plan)
    var saved_receipt: Dictionary = SeraSave.preview_saved_recovery(recovery_boss)
    var saved_family: String = str(saved_receipt["family"])
    var saved_bonus: int = int(saved_receipt["count"])
    var saved_target: Dictionary = SeraSave.get_scrap_recovery_target(recovery_boss)
    var legacy: bool = SeraSave.validation_mode and int(saved_receipt.get("version",1))==1
    var dirty: bool = recovery_plan != SeraSave.get_scrap_recovery_plan(recovery_boss) or (SeraSave.validation_mode and (legacy or recovery_family != str(saved_target.get("family","")) or recovery_gear_goal != str(saved_target.get("gear",""))))
    var family_name: String = BaseMaterials.display_name(recovery_family+"_low")
    var boss_name: String = "ビットタラン" if recovery_boss=="bittaran" else ("高出力型（仮）" if recovery_boss=="power_demo" else "高熱型（仮）")
    var score: float = ScrapRecovery.goal_score(recovery_boss,recovery_family,result) if SeraSave.validation_mode else float(result["efficiency"])
    var threshold: float = float(ScrapRecovery.THRESHOLDS[recovery_family][1]) if SeraSave.validation_mode else 0.8

    if recovery_view == "settings":
        _recovery_button(modal_actions,"‹ パズルに戻る",_recovery_view_open.bind("workbench"),false,50.0)
        var options := _recovery_panel(modal_actions)
        _recovery_text(options,"回収対象",20,"#90b9c8")
        for item in [["bittaran","ビットタラン"],["power_demo","高出力型（仮・報酬なし）"],["thermal_demo","高熱型（仮・報酬なし）"]]:
            var id: String = str(item[0])
            var selected: bool = id==recovery_boss
            _recovery_selected_style(_recovery_button(options,str(item[1]),_recovery_select_boss.bind(id),selected,52.0),selected)
        if SeraSave.validation_mode:
            var goal_panel := _recovery_panel(modal_actions)
            _recovery_text(goal_panel,"製作目標（任意）",20,"#90b9c8")
            _recovery_text(goal_panel,"未指定" if recovery_gear_goal.is_empty() else str(PrototypeCatalog.spec(recovery_gear_goal).get("name",recovery_gear_goal)),22)
            _recovery_button(goal_panel,"装備を選ぶ",_recovery_view_open.bind("gear"),false,54.0)
            if not recovery_gear_goal.is_empty():
                for family in ScrapRecovery.GOALS:
                    var family_id: String = str(family)
                    var deficit: int = _recovery_goal_deficit(family_id)
                    _recovery_text(goal_panel,"%s  不足 %d個" % [BaseMaterials.display_name(family_id+"_low"),deficit],18,"#e4b36d" if deficit>0 else "#90e0db")
                _recovery_text(goal_panel,"下位品質換算。固有素材・EPはLABOで確認。",16,"#a0b8c3")
        _recovery_button(modal_actions,"素材一覧",open_facility.bind("STORAGE"),false,50.0)
    elif recovery_view == "gear":
        _recovery_button(modal_actions,"‹ 設定に戻る",_recovery_view_open.bind("settings"),false,50.0)
        _recovery_text(modal_actions,"製作目標を選択",22,"#90b9c8")
        _recovery_button(modal_actions,"目標なし",_recovery_gear_pick.bind(""),false,52.0)
        for code in RecoveryEconomy.GEAR:
            var id: String = str(code)
            if PrototypeCatalog.is_retired(id):
                continue
            var selected: bool = id==recovery_gear_goal
            var caption: String = "%s  %s" % [id,PrototypeCatalog.spec(id).get("name",id)]
            _recovery_selected_style(_recovery_button(modal_actions,caption,_recovery_gear_pick.bind(id),selected,52.0),selected)
    elif recovery_view == "details":
        _recovery_button(modal_actions,"‹ パズルに戻る",_recovery_view_open.bind("workbench"),false,50.0)
        var info := _recovery_panel(modal_actions)
        _recovery_text(info,"回収のしくみ",22,"#90b9c8")
        _recovery_text(info,"追加報酬は選んだ素材だけ。最大2個。作業量は配置上限であり、素材やEPは消費しません。",18)
        _recovery_text(info,"部位破壊・初回・GRIDは別の報酬です。" if live else "この対象・モードでは参考計算です。",17,"#a0b8c3")
        if SeraSave.validation_mode:
            for family in ScrapRecovery.GOALS:
                var family_id: String = str(family)
                var levels: Array = ScrapRecovery.THRESHOLDS[family_id]
                _recovery_text(info,"%s  +1: %.0f%% / +2: %.0f%%" % [RECOVERY_SHORT_NAMES[family_id],float(levels[0])*100.0,float(levels[1])*100.0],18)
        var profile: Dictionary = ScrapRecovery.BOSSES[recovery_boss]
        var initial: Dictionary = ScrapRecovery.evaluate(recovery_boss,[])["state"]
        var state: Dictionary = result["state"]
        var before: Dictionary = initial
        var stage_name: String = "全工程後"
        var log: Array = result["log"]
        if recovery_inspect_stage >= 0 and recovery_inspect_stage < log.size():
            state = log[recovery_inspect_stage]["state"]
            if recovery_inspect_stage > 0:
                before = log[recovery_inspect_stage-1]["state"]
            stage_name = "工程%d %s" % [recovery_inspect_stage+1,ScrapRecovery.STEPS[recovery_plan[recovery_inspect_stage]]["name"]]
            _recovery_button(info,"全工程の結果",_recovery_inspect.bind(-1),false,46.0)
        _recovery_structure(modal_actions,profile,before,state,stage_name)
        var analysis := _recovery_panel(modal_actions)
        _recovery_text(analysis,"回収・破片・損失",20,"#90b9c8")
        var remaining: float = 0.0
        for material in RECOVERY_MATERIALS:
            remaining += float(state[material[0]])
        var recovered: float = float(state["recovered"])
        var fragments: float = float(state["fragments"])
        var lost: float = maxf(0.0,100.0-remaining-recovered-fragments)
        _recovery_text(analysis,"回収 %.1f / 残存 %.1f" % [recovered,remaining],19)
        _recovery_text(analysis,"破片 %.1f / 損失 %.1f" % [fragments,lost],19)
        _recovery_text(analysis,"内部露出 %.0f%%" % (float(state["exposure"])*100.0),18)
        _recovery_meter(analysis,float(state["exposure"])*100.0,"#73c5cc")
    else:
        var top := _recovery_row(modal_actions)
        _recovery_text(top,boss_name,23,"#e1edf0")
        _recovery_button(top,"設定",_recovery_view_open.bind("settings"),false,44.0)
        _recovery_button(top,"詳細",_recovery_view_open.bind("details"),false,44.0)
        var overview := _recovery_panel(modal_actions,"#83cbd0",7)
        _recovery_text(overview,"01  欲しい素材",19,"#90b9c8")
        if SeraSave.validation_mode:
            # Recover one row of vertical space on the standard portrait width.
            var families := _recovery_grid(overview,4 if get_viewport().get_visible_rect().size.x >= 680.0 else 2)
            for family in ScrapRecovery.GOALS:
                var id: String = str(family)
                _recovery_selected_style(_recovery_button(families,str(RECOVERY_SHORT_NAMES[id]),_recovery_set_family.bind(id),id==recovery_family,47.0),id==recovery_family)
        var stock: Dictionary = SeraSave.get_material_inventory()
        var own_text: String = "%s  所持%d" % [family_name,int(stock.get(recovery_family+"_low",0))]
        if not recovery_gear_goal.is_empty() and SeraSave.validation_mode:
            own_text += " / 不足%d" % _recovery_goal_deficit(recovery_family)
        _recovery_text(overview,own_text,18,"#a0b8c3")
        var reward_row := _recovery_row(overview)
        var reward := _recovery_text(reward_row,"%d + %d = %d 個" % [base,bonus,predicted],30,"#90e0db",true)
        reward.size_flags_stretch_ratio = 2.0
        var save_button := _recovery_button(reward_row,"保存",_recovery_save,false,54.0)
        save_button.size_flags_stretch_ratio = 1.0
        _recovery_meter(overview,score/maxf(0.01,threshold)*100.0,"#73c5cc",9.0)
        _recovery_text(overview,"最大回収 +2" if bonus>=2 else "追加 +%d / 2  ・  回収 %.0f%%" % [bonus,score*100.0],17,"#90e0db" if bonus>=2 else "#a0b8c3")
        var saved_line: String = "適用中：%s +%d" % [RECOVERY_SHORT_NAMES.get(saved_family,saved_family),saved_bonus]
        if not live:
            saved_line = "参考計算・報酬未接続"
        if legacy:
            saved_line += "（旧方式）"
        if dirty:
            saved_line += " / 未保存"
        if not recovery_notice.is_empty() and recovery_notice != "未保存":
            saved_line = recovery_notice
        _recovery_text(overview,saved_line,16,"#e4b36d" if dirty or not live else "#90e0db")
        var process := _recovery_panel(modal_actions,"#55798a",7)
        _recovery_text(process,"02  解体順   %d/4   作業 %d/9" % [recovery_plan.size(),ScrapRecovery.cost(recovery_plan)],19,"#90b9c8")
        var final_state: Dictionary = result["state"]
        _recovery_text(process,"露出%d%% / 電力%d%% / 熱%d%% / 破片%.1f" % [_recovery_state_percent(final_state,"exposure"),_recovery_state_percent(final_state,"charge"),_recovery_state_percent(final_state,"heat"),float(final_state["fragments"])],16,"#a0b8c3")
        var initial_state: Dictionary = ScrapRecovery.evaluate(recovery_boss,[])["state"]
        var stage_log: Array = result["log"]
        # One vertical column: top-to-bottom is the actual execution order.
        var lane := _recovery_grid(process,1)
        var lane_width: float = minf(420.0,get_viewport().get_visible_rect().size.x * 0.72)
        lane.custom_minimum_size.x = lane_width
        lane.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
        lane.add_theme_constant_override("v_separation",3)
        for i in range(ScrapRecovery.MAX_STEPS):
            if i >= recovery_plan.size():
                var empty := _recovery_piece(lane,"empty","%d  空き枠" % (i+1),Callable(),true,false,52.0,true)
                recovery_drop_slots.append(empty)
                continue
            var id: String = str(recovery_plan[i])
            var stage_reward: int = _recovery_preview(recovery_plan.slice(0,i+1))-base
            var stage_before: Dictionary = initial_state if i==0 else stage_log[i-1]["state"]
            var stage_after: Dictionary = stage_log[i]["state"]
            var effect: String = _recovery_step_effect(id,stage_before,stage_after)
            var tile := _recovery_piece(lane,id,"%d %s  +%d\n%s" % [i+1,ScrapRecovery.STEPS[id]["name"],stage_reward,effect],_recovery_inspect.bind(i),false,recovery_inspect_stage==i,52.0,true)
            tile.tooltip_text = _recovery_step_reason(id,stage_before,stage_after)
            recovery_drop_slots.append(tile)
            _recovery_drag_register(tile,id,i)
        var selected_stage: bool = recovery_inspect_stage>=0 and recovery_inspect_stage<recovery_plan.size()
        if selected_stage:
            var before: Dictionary = initial_state if recovery_inspect_stage==0 else stage_log[recovery_inspect_stage-1]["state"]
            var after: Dictionary = stage_log[recovery_inspect_stage]["state"]
            _recovery_text(process,_recovery_step_reason(str(recovery_plan[recovery_inspect_stage]),before,after),16,"#90e0db")
        var tray := _recovery_button(process,"選択を外す / ここへ戻す" if selected_stage else "ここへ戻すと取り外し",_recovery_remove_selected,false,38.0)
        recovery_drop_tray = tray
        tray.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
        tray.custom_minimum_size.x = lane_width
        tray.add_theme_font_size_override("font_size",16)
        var palette := _recovery_panel(modal_actions,"#55798a",7)
        _recovery_text(palette,"03  工程を追加   /   タップ・ドラッグ",19,"#90b9c8")
        # Three columns give the drag source more finger room than four.
        var viewport_width: float = get_viewport().get_visible_rect().size.x
        recovery_palette_columns = 3 if viewport_width >= 680.0 else 2
        var pieces := _recovery_grid(palette,recovery_palette_columns)
        pieces.add_theme_constant_override("h_separation",4)
        pieces.add_theme_constant_override("v_separation",4)
        for step in ScrapRecovery.STEPS:
            var id: String = str(step)
            var spec: Dictionary = ScrapRecovery.STEPS[id]
            var used: bool = recovery_plan.has(id)
            var available: bool = not used and recovery_plan.size()<ScrapRecovery.MAX_STEPS and ScrapRecovery.cost(recovery_plan)+int(spec["cost"])<=ScrapRecovery.BUDGET
            var detail_text: String = "配置済" if used else ("配置不可" if not available else "")
            var caption: String = "%s C%d" % [spec["name"],spec["cost"]]
            var reason: String = str(spec["hint"])
            if available:
                var candidate: Array = recovery_plan.duplicate()
                candidate.append(id)
                var next: Dictionary = ScrapRecovery.evaluate(recovery_boss,candidate)
                var next_bonus: int = _recovery_preview(candidate)-base
                detail_text = _recovery_step_effect(id,final_state,next["state"])
                caption += " +%d" % next_bonus
                reason = _recovery_step_reason(id,final_state,next["state"])
            # Effect is permanent, not a tooltip or a replacement for the
            # live numerical preview. Disabled cards keep their explanation.
            var effect: String = str(RECOVERY_SHORT_HINTS[id])
            var tile := _recovery_piece(pieces,id,"%s\n%s\n%s" % [caption,effect,detail_text],Callable(),not available,false,76.0,true)
            tile.add_theme_constant_override("icon_max_width",24)
            tile.add_theme_font_size_override("font_size",17 if viewport_width >= 680.0 else 16)
            tile.add_theme_color_override("font_disabled_color",Color("#a0b8c3"))
            tile.tooltip_text = reason
            recovery_palette_tiles.append(tile)
            if available:
                _recovery_drag_register(tile,id,-1)
        _recovery_text(palette,"C：作業量 / +：追加報酬 / pt：廃材回収量",15,"#a0b8c3")
    _sync_section_tabs()
    terminal_code.text = "RCV / 01"
    module_caption.text = "SCRAP RECOVERY"
    module_status.text = "RECOVERY V2" if live else "SIMULATION"
    call_deferred("_recovery_finish_layout",scroll_before)

func _claim_trial_materials(return_to_catalog: bool = false) -> void:
    var granted: bool = SeraSave.claim_trial_materials()
    if return_to_catalog:
        _show_prototype_catalog()
    else:
        open_facility("LABO")
    modal_body.text += ("\n全12種類の試作素材を各6個受け取りました。"
        if granted else "\n受け取り済み、またはセーブデータがありません。")


func _create_trial_profile() -> void:
    # Never overwrite existing saves, including an inactive legacy slot.
    if SeraSave.active_slot > 0:
        return
    for slot in range(1, SeraSave.SLOT_COUNT + 1):
        if SeraSave.get_slot(slot).is_empty():
            if SeraSave.create_data(slot):
                prototype_notice = "セーブスロット%dを作成しました。" % slot
                _show_prototype_catalog()
            else:
                prototype_notice = "保存に失敗しました。"
                _show_prototype_catalog()
            return
    prototype_notice = "セーブスロットが満杯です。NEXUSから既存データを読み込んでください。"
    _show_prototype_catalog()


func _apply_card_skin(card: Button) -> void:
    if not is_instance_valid(card) or card.is_queued_for_deletion() or (
            not card.is_inside_tree()):
        return
    if diagnostic_button.visible:
        _diag_step("skin " + card.name + " normal")
    card.add_theme_stylebox_override("normal", LaboSkin.card_style("normal"))
    card.add_theme_stylebox_override("hover", LaboSkin.card_style("hover"))
    card.add_theme_stylebox_override("pressed", LaboSkin.card_style("pressed"))
    card.add_theme_stylebox_override("disabled", LaboSkin.card_style("disabled"))
    if diagnostic_button.visible:
        _diag_step("skin " + card.name + " ready")


func _queue_card_icon(card: Button, item_id: String, equipment: bool = false) -> void:
    # Cards and their hit areas exist before any import-dependent icon load.
    # A failed editor texture import cannot abort the entire 7/12-card loop.
    if bool(get_parent().get_meta("sera_base_boot_complete", false)) and not IconAtlas.card_icon_cached(item_id, equipment):
        SeraRuntimePerf.enqueue_ui_job(card, Callable(self,"_apply_card_icon").bind(card,item_id,equipment))
    else:
        call_deferred("_apply_card_icon", card, item_id, equipment)


func _apply_card_icon(card: Button, item_id: String, equipment: bool = false) -> void:
    if not is_instance_valid(card) or card.is_queued_for_deletion() or (
            not card.is_inside_tree()):
        return
    if diagnostic_button.visible:
        _diag_step("icon " + item_id + " loading")
    var texture: Texture2D = (IconAtlas.equipment_icon(item_id, "craft")
        if equipment else IconAtlas.material_icon(item_id))
    # Native root Button receives input and background, not the bitmap.
    # The independent, clipped TextureRect is guaranteed to fit the card.
    var art: TextureRect = card.find_child("ItemArt", true, false) as TextureRect
    if art != null:
        art.texture = texture
        art.texture_filter = (CanvasItem.TEXTURE_FILTER_LINEAR if equipment
            else CanvasItem.TEXTURE_FILTER_NEAREST)
    if texture != null:
        diag_icon_count += 1
        if diagnostic_button.visible:
            _diag_step("icon " + item_id + " ready")
    elif diagnostic_button.visible:
        _diag_step("icon " + item_id + " unavailable (card retained)")


func _new_grid(grid_name: String, columns: int = 3) -> VBoxContainer:
    # HBoxContainer + native Button is the same renderer path as the tabs
    # verified visible on the user's Android screen. Avoid the previous custom
    # PanelContainer and GridContainer combination that rendered as a blank area.
    var grid := VBoxContainer.new()
    grid.name = grid_name
    grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    grid.add_theme_constant_override("separation", 9)
    grid.set_meta("card_columns", columns)
    grid.set_meta("card_count", 0)
    if grid_name in ["PrototypeGrid", "MaterialFamilyGrid"]:
        var scroll := LaboTouchScroll.new()
        scroll.name = grid_name + "Scroll"
        scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
        scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
        scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
        scroll.mouse_filter = Control.MOUSE_FILTER_STOP
        item_layer.add_child(scroll)
        scroll.add_child(grid)
    else:
        item_layer.add_child(grid)
    if diagnostic_button.visible:
        _diag_step("grid " + grid_name + " ready")
    return grid


func _finish_grid(grid: VBoxContainer) -> void:
    # Only an incomplete last row needs spacers. No temporary allocation or
    # remove_child/queue_free is required during native Button construction.
    var count: int = int(grid.get_meta("card_count", 0))
    var columns: int = int(grid.get_meta("card_columns", 3))
    if grid.name == "MaterialFamilyGrid":
        # A single deferred resize callback keeps every title identical.
        grid.resized.connect(_fit_material_titles.bind(grid), CONNECT_DEFERRED)
        call_deferred("_fit_material_titles", grid)
    if count == 0 or count % columns == 0:
        return
    var last_row: HBoxContainer = grid.get_child(grid.get_child_count() - 1) as HBoxContainer
    for col in range(count % columns, columns):
        var spacer := Control.new()
        spacer.name = "CardSpacer_%d" % col
        spacer.custom_minimum_size.x = 108.0
        spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
        last_row.add_child(spacer)


func _new_slot(parent: Control, key: String, icon: Texture2D,
        title: String, info: String, action: Callable = Callable(),
        action_name: String = "") -> Control:
    if diagnostic_button.visible:
        _diag_step("slot " + key + " start")
    var columns: int = int(parent.get_meta("card_columns", 3))
    var index: int = int(parent.get_meta("card_count", 0))
    var col: int = index % columns
    var row: HBoxContainer
    if col == 0:
        row = HBoxContainer.new()
        row.name = "CardRow_%d" % int(index / columns)
        row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        row.add_theme_constant_override("separation", 7)
        parent.add_child(row)
    else:
        row = parent.get_child(parent.get_child_count() - 1) as HBoxContainer
    var material_choice: bool = (parent.name == "MaterialFamilyGrid")
    # Both reusable scenes have a standard Button as their root, because
    # custom PanelContainer hit testing previously failed in Android Editor.
    var card: Button
    if material_choice:
        card = LaboMaterialCardScene.instantiate() as Button
    else:
        card = LaboEquipmentCardScene.instantiate() as Button
    card.name = key
    card.clip_contents = true
    card.icon = null
    card.text = title + "\n" + info  # semantic/accessibility metadata
    card.tooltip_text = title + " / " + info
    card.custom_minimum_size = Vector2(108,
        MATERIAL_CARD_HEIGHT if material_choice else LABO_CRAFT_CARD_HEIGHT)
    card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    card.mouse_filter = Control.MOUSE_FILTER_STOP
    card.alignment = HORIZONTAL_ALIGNMENT_LEFT
    # The Button no longer draws textual content itself. The child labels
    # have independent width, wrapping, contrast and padding.
    card.add_theme_font_size_override("font_size", 1)
    for state in ["font_color", "font_hover_color", "font_pressed_color",
            "font_disabled_color", "font_focus_color"]:
        card.add_theme_color_override(state, Color.TRANSPARENT)
    var art: TextureRect = card.get_node("CardContent/Row/ItemArt") as TextureRect
    art.texture = icon
    art.clip_contents = true
    art.texture_filter = (CanvasItem.TEXTURE_FILTER_NEAREST if material_choice
        else CanvasItem.TEXTURE_FILTER_LINEAR)
    var title_label: Label = card.get_node(
        "CardContent/Row/TextStack/ItemTitle") as Label
    var info_label: Label = card.get_node(
        "CardContent/Row/TextStack/ItemInfo") as Label
    title_label.text = title
    # Japanese names share one cohesive face; Latin-only locked slots are
    # intentionally condensed while Japanese stats never use a mono fallback.
    title_label.add_theme_font_override("font", (
        LaboSkin.ui_font() if material_choice else
        LaboSkin.tracked_display_font() if key.begins_with("LockedCraftSlot_") else
        LaboSkin.equipment_font()))
    info_label.add_theme_font_override("font", (
        LaboSkin.tracked_data_font() if key.begins_with("LockedCraftSlot_") else
        LaboSkin.stats_font()))
    if material_choice:
        # Slight left/down shift, without stretching or clipping pixel art.
        # This wrapper is only allocated for the twelve refinery tiles.
        var material_row: HBoxContainer = art.get_parent() as HBoxContainer
        var material_padding: MarginContainer = material_row.get_parent() as MarginContainer
        # The icon is inset 12px from the left, and its gap to text is
        # also 12px (the tier rail is outside this content area).
        material_padding.add_theme_constant_override("margin_left", 12)
        material_padding.add_theme_constant_override("margin_right", 5)
        material_row.add_theme_constant_override("separation", 12)
        var art_dock := MarginContainer.new()
        art_dock.name = "MaterialArtOffset"
        art_dock.mouse_filter = Control.MOUSE_FILTER_IGNORE
        art_dock.add_theme_constant_override("margin_top", 7)
        material_row.add_child(art_dock)
        material_row.move_child(art_dock, 0)
        art.reparent(art_dock, false)
        art.custom_minimum_size = Vector2(_material_icon_side(), _material_icon_side())
        art.size_flags_vertical = Control.SIZE_SHRINK_CENTER
        title_label.autowrap_mode = TextServer.AUTOWRAP_OFF
        title_label.max_lines_visible = 2
        title_label.add_theme_constant_override("line_spacing", 0)
        title_label.clip_text = true
        title_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
        title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        title_label.add_theme_font_size_override(
            "font_size", _material_card_font_size())
        info_label.add_theme_font_size_override(
            "font_size", maxi(15, _material_card_font_size() - 4))
        title_label.add_theme_color_override("font_color", Color("#eaf3f5"))
        info_label.add_theme_color_override("font_color", Color("#9cdbe4"))
    else:
        title_label.add_theme_font_size_override("font_size",
            (24 if get_viewport().get_visible_rect().size.x >= 500.0 else 22)
            if key.begins_with("LockedCraftSlot_") else
            (28 if get_viewport().get_visible_rect().size.x >= 500.0 else 24))
        info_label.add_theme_font_size_override(
            "font_size", 17 if key.begins_with("LockedCraftSlot_") else 20)
        info_label.add_theme_constant_override("line_spacing", 3)
        title_label.add_theme_color_override("font_color",
            Color("#8da9b5") if key.begins_with("LockedCraftSlot_") else
            Color("#eaf4f5"))
        info_label.add_theme_color_override("font_color",
            Color("#587786") if key.begins_with("LockedCraftSlot_") else
            Color("#e0f4f6"))
        if key.begins_with("LockedCraftSlot_"):
            art.visible = false
            art.custom_minimum_size = Vector2.ZERO
    info_label.text = (info if material_choice else
        info.replace("基礎ステータス / ", ""))
    row.add_child(card)
    if not key.begins_with("LockedCraftSlot_"):
        LaboSkin.attach_name_underline(title_label)
    parent.set_meta("card_count", index + 1)
    diag_created += 1
    # Small overlay accents distinguish purpose and quality without using
    # per-frame shaders or stealing touches from the native card.
    if material_choice:
        var tier_rail := ColorRect.new()
        tier_rail.name = "TierRail"
        tier_rail.color = Color("#79b6c2")
        tier_rail.position = Vector2(3.0, 18.0)
        tier_rail.size = Vector2(3.0, MATERIAL_CARD_HEIGHT - 36.0)
        tier_rail.mouse_filter = Control.MOUSE_FILTER_IGNORE
        card.add_child(tier_rail)
        var grade_tag := Label.new()
        grade_tag.name = "MaterialGradeTag"
        grade_tag.text = ("R1" if key.ends_with("_low") else
            "R2" if key.ends_with("_mid") else "R3")
        grade_tag.anchor_left = 1.0
        grade_tag.anchor_right = 1.0
        grade_tag.offset_left = -42.0
        grade_tag.offset_right = -9.0
        grade_tag.offset_top = 1.0
        grade_tag.offset_bottom = 17.0
        grade_tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
        grade_tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
        grade_tag.add_theme_font_override("font", LaboSkin.tracked_data_font())
        grade_tag.add_theme_font_size_override("font_size", 12)
        grade_tag.add_theme_color_override("font_color", Color("#90cbd3"))
        card.add_child(grade_tag)
    else:
        var serial := Label.new()
        serial.name = "UnitSerial"
        serial.text = ("SLOT / " + key.trim_prefix("LockedCraftSlot_")
            if key.begins_with("LockedCraftSlot_") else
            "UNIT / " + key.trim_prefix("PrototypeIcon_"))
        serial.anchor_left = 1.0
        serial.anchor_right = 1.0
        serial.offset_left = -128.0
        serial.offset_right = -10.0
        serial.offset_top = 3.0
        serial.offset_bottom = 19.0
        serial.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
        serial.mouse_filter = Control.MOUSE_FILTER_IGNORE
        serial.add_theme_font_override("font", LaboSkin.tracked_data_font())
        serial.add_theme_font_size_override("font_size", 12)
        serial.add_theme_color_override("font_color", Color("#a5c8d3"))
        card.add_child(serial)
        var locked: bool = key.begins_with("LockedCraftSlot_")
        var edge := ColorRect.new()
        edge.name = "CardSignalRail"
        edge.color = Color("#3b5a66") if locked else Color("#90eeea")
        edge.position = Vector2(3.0, 23.0)
        edge.size = Vector2(4.0, LABO_CRAFT_CARD_HEIGHT - 46.0)
        edge.mouse_filter = Control.MOUSE_FILTER_IGNORE
        card.add_child(edge)
        var footer := Label.new()
        footer.name = "CardSystemState"
        footer.text = "ACCESS / LOCKED" if locked else "SCHEMATIC / AVAILABLE"
        footer.anchor_left = 1.0
        footer.anchor_right = 1.0
        footer.anchor_top = 1.0
        footer.anchor_bottom = 1.0
        footer.offset_left = -251.0
        footer.offset_right = -15.0
        footer.offset_top = -27.0
        footer.offset_bottom = -8.0
        footer.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
        footer.mouse_filter = Control.MOUSE_FILTER_IGNORE
        footer.add_theme_font_override("font", LaboSkin.tracked_data_font())
        footer.add_theme_font_size_override("font_size", 12)
        footer.add_theme_color_override("font_color",
            Color("#5a7c89") if locked else Color("#80d9db"))
        card.add_child(footer)
    # Styles and artwork are deferred until all native Buttons exist.
    call_deferred("_apply_card_skin", card)
    card.disabled = not action.is_valid()
    if action.is_valid():
        card.pressed.connect(_invoke_scroll_action.bind(
            action, parent.get_parent() as ScrollContainer))
        card.set_meta("action_id", action_name)
    if diagnostic_button.visible:
        _diag_step("slot " + key + " complete")
    return card


func _add_item_tile(icon: Texture2D, title: String,
        key: String, parent: VBoxContainer = null) -> void:
    if parent == null:
        parent = modal_actions
    var row := HBoxContainer.new()
    row.name = key
    row.custom_minimum_size.y = 80.0
    parent.add_child(row)
    var art := TextureRect.new()
    art.name = "Icon"
    art.clip_contents = true
    art.texture = icon
    # 512px H02 portrait assets must never impose their source dimensions
    # on a narrow Android warehouse-detail row.
    art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    art.custom_minimum_size = Vector2(66, 66)
    art.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
    art.size_flags_vertical = Control.SIZE_SHRINK_CENTER
    art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
    row.add_child(art)
    var caption := Label.new()
    caption.name = "Caption"
    caption.text = title
    caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    caption.add_theme_font_size_override("font_size", 21)
    caption.add_theme_font_override("font", LaboSkin.control_font())
    row.add_child(caption)


func _show_inventory(section: String = "equipment") -> void:
    warehouse_section = section
    page = "inventory"
    _clear_actions()
    _diag_begin("warehouse " + section, 12 if section == "materials" else 2)
    modal_title.text = "倉庫"
    modal_body.text = ("MATERIAL ARCHIVE   /   12種類の素材" if section == "materials"
        else "EQUIPMENT ARCHIVE   /   装備と追加特性")
    if SeraSave.validation_mode and section == "materials":
        modal_body.text = "MATERIAL ARCHIVE / 基本12種・固有3種（アイコンは仮）"
    var switcher := HBoxContainer.new()
    switcher.name = "WarehouseCategoryTabs"
    modal_actions.add_child(switcher)
    var warehouse_group := ButtonGroup.new()
    for choice in [
        {"key": "equipment", "name": "WarehouseEquipmentTab", "caption": "装備 / GEAR"},
        {"key": "materials", "name": "WarehouseMaterialsTab", "caption": "素材 / MATERIAL"}
    ]:
        var button: Button = LaboSectionTabScene.instantiate() as Button
        button.name = str(choice["name"])
        button.text = str(choice["caption"])
        button.toggle_mode = true
        button.button_group = warehouse_group
        button.button_pressed = section == str(choice["key"])
        button.custom_minimum_size.y = 59.0
        button.add_theme_font_size_override("font_size", 19)
        button.add_theme_font_override("font", LaboSkin.control_font())
        button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        _style_terminal_segment(button)
        button.pressed.connect(_invoke_scroll_action.bind(
            _show_inventory.bind(str(choice["key"])), actions_scroll))
        switcher.add_child(button)
    var grid := _resident_warehouse_grid(section)
    if section == "materials":
        var stock: Dictionary = SeraSave.get_material_inventory()
        var entries: Array = []
        # Four families, each with low/mid/high in a single row.
        for family in BaseMaterials.FAMILY_IDS:
            for tier in BaseMaterials.TIERS:
                var id: String = str(family) + "_" + str(tier)
                entries.append({"id": id, "name": BaseMaterials.display_name(id),
                    "count": int(stock[id])})
        if SeraSave.validation_mode:
            var special: Dictionary = SeraSave.get_validation_special_inventory()
            for id in ["bittaran_core","bittaran_optic","bittaran_actuator"]:
                var names: Dictionary = {"bittaran_core":"BT・中枢機構","bittaran_optic":"BT・複眼素子","bittaran_actuator":"BT・関節駆動体"}
                entries.append({"id":id,"name":names[id],"count":int(special.get(id,0)),"special":true})
        grid.name = "WarehouseMaterials"
        grid.call("configure", entries, 2, "materials")
    else:
        # Seven fixed tabs. The entire hanger stays visible without a
        # horizontal ScrollContainer, even when Android has a narrow viewport.
        var hanger := HBoxContainer.new()
        hanger.name = "WarehouseHangerTabs"
        hanger.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        hanger.custom_minimum_size.y = LABO_SLOT_HEIGHT
        hanger.add_theme_constant_override("separation", 2)
        modal_actions.add_child(hanger)
        var hanger_group := ButtonGroup.new()
        for slot_index in range(SeraSave.EQUIPMENT_SLOTS.size()):
            var slot: String = str(SeraSave.EQUIPMENT_SLOTS[slot_index])
            var tab: Button = LaboSectionTabScene.instantiate() as Button
            tab.name = "HangerSlot_" + slot
            # Native Button text creates a minimum width and can force the
            # seventh tab outside narrow Android viewports. Render the same
            # caption as a passive child; the Button remains the tap target.
            tab.text = ""
            tab.tooltip_text = _warehouse_slot_name(slot)
            tab.clip_contents = true
            tab.custom_minimum_size = Vector2(0, LABO_SLOT_HEIGHT)
            tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
            tab.toggle_mode = true
            tab.button_group = hanger_group
            tab.button_pressed = warehouse_slot == slot
            _style_terminal_segment(tab)
            var caption := Label.new()
            caption.name = "HangerCaption"
            caption.text = _slot_tab_caption(slot)
            caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
            caption.clip_text = true
            caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
            caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
            caption.add_theme_font_override("font", LaboSkin.control_font())
            caption.add_theme_font_size_override("font_size",
                _slot_font_size() + 1 if tab.button_pressed else maxi(18, _slot_font_size() - 1))
            caption.add_theme_color_override("font_color",
                Color("#e8f4f6") if tab.button_pressed else Color("#aec4d0"))
            tab.add_child(caption)
            caption.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
            tab.pressed.connect(_invoke_scroll_action.bind(
                _select_warehouse_slot.bind(slot_index), actions_scroll))
            hanger.add_child(tab)
        var bulk_bar := HBoxContainer.new()
        bulk_bar.name = "WarehouseDiscardBar"
        item_layer.add_child(bulk_bar)
        warehouse_bulk_button = Button.new()
        warehouse_bulk_button.name = "BulkDeleteJunk"
        warehouse_bulk_button.custom_minimum_size.y = 56
        warehouse_bulk_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        warehouse_bulk_button.add_theme_font_size_override("font_size", 20)
        _style_terminal_segment(warehouse_bulk_button)
        warehouse_bulk_button.add_theme_stylebox_override(
            "normal", LaboSkin.terminal_segment_style("destructive"))
        _add_labo_mark_icon(warehouse_bulk_button, "junk")
        warehouse_bulk_button.pressed.connect(_confirm_bulk_junk_deletion)
        bulk_bar.add_child(warehouse_bulk_button)
        warehouse_bulk_cancel = Button.new()
        warehouse_bulk_cancel.name = "CancelBulkSelection"
        warehouse_bulk_cancel.text = "選択解除"
        warehouse_bulk_cancel.custom_minimum_size.y = 56
        warehouse_bulk_cancel.add_theme_font_size_override("font_size", 17)
        _style_terminal_segment(warehouse_bulk_cancel)
        warehouse_bulk_cancel.pressed.connect(_cancel_warehouse_bulk_selection)
        bulk_bar.add_child(warehouse_bulk_cancel)
        item_layer.move_child(grid, item_layer.get_child_count() - 1)
        # WarehouseGrid._ready sets its default node name. Assign the stable
        # search identity only AFTER entering the tree, as in the old layout.
        grid.name = "WarehouseEquipment"
        _show_warehouse_equipment(grid)
    _configure_page_scroll(80 if section == "materials" else 140)
    actions_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
    _sync_section_tabs()

func _resident_warehouse_grid(section: String) -> Control:
    var grid := resident_warehouse_grids.get(section) as Control
    if not is_instance_valid(grid):
        grid = WarehouseGrid.new()
        grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
        grid.set_meta("resident_card_page", "warehouse_" + section)
        item_layer.add_child(grid)
        if section == "equipment":
            grid.connect("entry_pressed", _on_warehouse_entry_pressed)
            grid.connect("entry_held", _on_warehouse_entry_held)
        resident_warehouse_grids[section] = grid
    elif grid.get_parent() != item_layer:
        grid.reparent(item_layer, false)
    grid.show()
    grid.call("reset_touch_state")
    return grid

func _slot_tab_caption(slot: String) -> String:
    # Two Japanese glyphs on tablets; single glyph on narrow phones.
    var tight: bool = get_viewport().get_visible_rect().size.x < 520.0
    match slot:
        "head": return "頭" if tight else "頭部"
        "torso": return "胴" if tight else "胴部"
        "arms": return "腕" if tight else "腕部"
        "legs": return "脚" if tight else "脚部"
        "booster": return "推" if tight else "推進"
        "weapon_r": return "右" if tight else "右手"
        "weapon_l": return "左" if tight else "左手"
    return slot


func _warehouse_slot_name(slot: String) -> String:
    match slot:
        "head": return "頭部"
        "torso": return "胴部"
        "arms": return "腕部"
        "legs": return "脚部"
        "booster": return "ブースター"
        "weapon_r": return "右手武器"
        "weapon_l": return "左手武器"
    return slot

func _select_warehouse_slot(index: int) -> void:
    if index < 0 or index >= SeraSave.EQUIPMENT_SLOTS.size():
        return
    warehouse_slot = str(SeraSave.EQUIPMENT_SLOTS[index])
    _show_inventory("equipment")

func _show_warehouse_equipment(grid: Control = null) -> void:
    if grid == null:
        grid = item_layer.find_child("WarehouseEquipment", false, false)
    if grid == null:
        return
    var entries: Array = []
    var owned: Array = SeraSave.get_visible_owned_prototypes(warehouse_slot)
    for item in owned:
        var blueprint: String = str(item.get("blueprint", ""))
        var spec: Dictionary = PrototypeCatalog.spec(blueprint)
        if spec.is_empty():
            continue
        entries.append({"uid": str(item.get("uid", "")),
            "blueprint": blueprint, "name": str(spec["name"]),
            "affixes": item.get("affixes", []),
            "favorite": bool(item.get("favorite", false)),
            "junk": bool(item.get("junk", false))})
    warehouse_visible_count = owned.size()
    grid.call("configure", entries, 2, "equipment")
    _sync_warehouse_bulk_controls()

func _sync_warehouse_bulk_controls() -> void:
    if not is_instance_valid(warehouse_bulk_button):
        return
    var grid := item_layer.find_child("WarehouseEquipment", false, false)
    if grid != null:
        grid.call("show_discard_selection", warehouse_bulk_selection)
    var count: int = (warehouse_bulk_selection.size() if warehouse_bulk_selecting else
        SeraSave.count_junk_prototypes(warehouse_slot))
    warehouse_bulk_button.text = ("選択分を一括廃棄 (%d)" if warehouse_bulk_selecting else
        "不用品を一括廃棄 (%d)") % count
    warehouse_bulk_button.disabled = count == 0
    warehouse_bulk_cancel.visible = warehouse_bulk_selecting
    modal_body.text = "%s ハンガー  %d / 999" % [
        _warehouse_slot_name(warehouse_slot), warehouse_visible_count]
    modal_body.text += ("\nタップで選択・解除" if warehouse_bulk_selecting else
        "\nパーツ長押しで複数選択")
    if not warehouse_notice.is_empty():
        modal_body.text += "\n" + warehouse_notice

func _cancel_warehouse_bulk_selection() -> void:
    warehouse_bulk_selecting = false
    warehouse_bulk_selection.clear()
    warehouse_notice = ""
    _sync_warehouse_bulk_controls()

func _toggle_warehouse_discard(entry: Dictionary) -> void:
    var uid: String = str(entry.get("uid", ""))
    if warehouse_bulk_selection.has(uid):
        warehouse_bulk_selection.erase(uid)
        warehouse_notice = ""
    elif SeraSave.warehouse_discard_candidates(warehouse_slot).has(uid):
        warehouse_bulk_selecting = true
        warehouse_bulk_selection[uid] = true
        warehouse_notice = ""
    else:
        warehouse_notice = "お気に入りと装備中の個体は選択できません。"
    _sync_warehouse_bulk_controls()

func _on_warehouse_entry_held(item: Dictionary) -> void:
    if page == "inventory" and warehouse_section == "equipment":
        _toggle_warehouse_discard(item)

func _on_warehouse_entry_pressed(item: Dictionary) -> void:
    if page != "inventory" or warehouse_section != "equipment":
        return
    if warehouse_bulk_selecting:
        _toggle_warehouse_discard(item)
    else:
        _show_warehouse_item_detail(str(item.get("uid", "")))

func _show_warehouse_item_detail(uid: String) -> void:
    # Window overlays STORAGE without replacing its fast virtual list.
    # Stats are calculated once for this actual UID by WarehouseDetailPopup.
    var owned: Array = SeraSave.get_visible_owned_prototypes(warehouse_slot)
    for record in owned:
        var entry: Dictionary = record
        if str(entry.get("uid", "")) != uid:
            continue
        var blueprint: String = str(entry.get("blueprint", ""))
        if PrototypeCatalog.spec(blueprint).is_empty():
            return
        page = "warehouse_item"
        _set_labo_scroll_input_enabled(false)
        warehouse_detail_popup.open_item(entry)
        return


func _on_warehouse_detail_closed() -> void:
    # Close returns to the exact hanger position; no list reconstruction.
    if page == "warehouse_item":
        page = "inventory"
        _set_labo_scroll_input_enabled(true)
        _sync_warehouse_bulk_controls()

func _mark_warehouse_item(uid: String, mark: String, enabled: bool) -> void:
    # Success is already represented instantly by the heading icon and
    # action-label state. Only report failure, not a redundant SYSTEM toast.
    var saved: bool = SeraSave.set_prototype_mark(uid, mark, enabled)
    warehouse_notice = "" if saved else "分類を保存できませんでした。"
    _show_warehouse_item_detail(uid)

func _confirm_bulk_junk_deletion() -> void:
    var slot: String = warehouse_slot
    var junk_only: bool = not warehouse_bulk_selecting
    var eligible: Dictionary = SeraSave.warehouse_discard_candidates(slot, junk_only)
    var confirmed: Dictionary = {}
    if junk_only:
        confirmed = eligible
    else:
        # Freeze the exact UIDs displayed at confirmation, not mutable card indices.
        for uid in warehouse_bulk_selection.keys():
            if eligible.has(uid):
                confirmed[uid] = true
            else:
                warehouse_bulk_selection.erase(uid)
        _sync_warehouse_bulk_controls()
    if confirmed.is_empty():
        return
    _request_confirmation("不用品の廃棄確認",
        "%sの%s %d 件を削除します。\nお気に入りと装備中の個体は削除しません。\nこの操作は取り消せません。" % [
            _warehouse_slot_name(slot), "不用品" if junk_only else "選択分", confirmed.size()],
        _delete_warehouse_junk.bind(slot, confirmed, SeraSave.active_slot, junk_only))

func _delete_warehouse_junk(slot: String, confirmed: Dictionary,
        expected_save_slot: int, junk_only: bool) -> void:
    var count: int = SeraSave.delete_warehouse_prototypes(
        slot, confirmed, expected_save_slot, junk_only)
    if count > 0:
        warehouse_notice = "%d 件を削除しました。" % count
        _show_inventory("equipment")
    else:
        warehouse_notice = "削除対象なし、または保存に失敗しました。"
        _sync_warehouse_bulk_controls()

func _show_prototype_catalog() -> void:
    page = "prototypes"
    _clear_actions()
    _diag_begin("craft", CRAFT_CATALOG_SLOTS)
    modal_title.text = "装備製作"
    modal_body.text = "部位と装備を選択してください。完成品は倉庫に登録されます。"
    if SeraSave.active_slot == 0:
        modal_body.text += "\n製作するにはセーブデータが必要です。"
        var available_slot: int = 0
        for slot in range(1, SeraSave.SLOT_COUNT + 1):
            if SeraSave.get_slot(slot).is_empty():
                available_slot = slot
                break
        if available_slot > 0:
            var start := Button.new()
            start.name = "CreateTrialProfile"
            start.text = "セーブを新規作成して製作を始める"
            start.custom_minimum_size.y = 78.0
            start.add_theme_font_size_override("font_size", 20)
            start.pressed.connect(_invoke_scroll_action.bind(
                _create_trial_profile, actions_scroll))
            modal_actions.add_child(start)
        else:
            modal_body.text += "\nセーブの空きがありません。NEXUSで既存データを読み込んでください。"
            _add_terminal_notice("セーブの空きがありません。NEXUSでデータを読み込んでください。")
    if not prototype_notice.is_empty():
        modal_body.text += "\n" + prototype_notice
        _add_terminal_notice(prototype_notice)
    # Identical fixed-width seven-tab layout for craft and warehouse.
    # Short localized labels preserve tap targets without sideways scrolling.
    var slot_tabs := HBoxContainer.new()
    slot_tabs.name = "CraftSlotTabs"
    slot_tabs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    slot_tabs.custom_minimum_size.y = LABO_SLOT_HEIGHT
    slot_tabs.add_theme_constant_override("separation", 2)
    modal_actions.add_child(slot_tabs)
    var group := ButtonGroup.new()
    for slot in SeraSave.EQUIPMENT_SLOTS:
        var b: Button = LaboSectionTabScene.instantiate() as Button
        b.name = "CraftSlot_" + str(slot)
        b.text = _slot_tab_caption(str(slot))
        b.tooltip_text = _warehouse_slot_name(str(slot))
        b.toggle_mode = true
        b.button_group = group
        b.button_pressed = craft_slot == str(slot)
        _style_terminal_segment(b)
        b.custom_minimum_size = Vector2(0, LABO_SLOT_HEIGHT)
        b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        b.add_theme_font_size_override("font_size",
            _slot_font_size() + 1 if b.button_pressed else maxi(18, _slot_font_size() - 1))
        b.add_theme_font_override("font", LaboSkin.control_font())
        b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
        b.pressed.connect(_invoke_scroll_action.bind(
            _select_craft_slot.bind(str(slot)), actions_scroll))
        slot_tabs.add_child(b)
    _show_resident_craft_grid(craft_slot)
    _configure_page_scroll(158 if modal_actions.get_child_count() > 1 else 82)
    _sync_section_tabs()

func _select_craft_slot(slot: String) -> void:
    if not SeraSave.EQUIPMENT_SLOTS.has(slot):
        return
    craft_slot = slot
    _show_prototype_catalog()

func _select_prototype(blueprint: String) -> void:
    if not PrototypeCatalog.valid(blueprint) or PrototypeCatalog.is_retired(blueprint) or (
            not SeraSave.validation_mode and PrototypeCatalog.is_validation_exclusive(blueprint)):
        return
    selected_prototype = blueprint
    _confirm_selected_prototype()

func _confirm_selected_prototype() -> void:
    var spec: Dictionary = PrototypeCatalog.spec(selected_prototype)
    if spec.is_empty():
        return
    if SeraSave.validation_mode:
        _request_confirmation("検証モード / 製作", SeraSave.validation_craft_text(selected_prototype),
            _craft_selected_prototype)
    else:
        _request_confirmation("", "",
            _craft_selected_prototype, selected_prototype)

func _craft_selected_prototype() -> void:
    var uid: String = SeraSave.craft_prototype(selected_prototype)
    if uid.is_empty():
        prototype_notice = ("製作できません。素材・EP・ハンガー容量を確認してください。" if SeraSave.validation_mode else "製作できません。セーブデータとハンガー容量（上限999）を確認してください。")
    else:
        prototype_notice = "保管庫に登録：%s" % PrototypeCatalog.display_instance(uid)
    _show_prototype_catalog()

func _render_prototype_detail() -> void:
    _clear_actions()
    var spec: Dictionary = PrototypeCatalog.spec(selected_prototype)
    if spec.is_empty():
        navigate_back()
        return
    modal_title.text = str(spec["name"])
    modal_body.text = "%s\n対象スロット：%s\n試作のため素材消費なし。" % [
        spec["description"], spec["slot"]]
    if SeraSave.validation_mode:
        modal_body.text = "%s\n%s" % [spec["description"],SeraSave.validation_craft_text(selected_prototype)]
    # Every field in the real authored PartStats profile is shown here;
    # zero-valued stats are deliberately hidden.
    modal_body.text += "\n" + LaboStats.complete_profile_text(selected_prototype)
    if not prototype_notice.is_empty():
        modal_body.text += "\n" + prototype_notice
    # The craft action is above the icon so it cannot be hidden below the fold.
    var make := Button.new()
    make.name = "CraftPrototype"
    make.text = "製作して倉庫に登録"
    make.custom_minimum_size.y = 88.0
    make.add_theme_font_size_override("font_size", 21)
    make.disabled = SeraSave.active_slot == 0 or (SeraSave.validation_mode and not SeraSave.can_validation_craft(selected_prototype))
    _style_terminal_segment(make)
    make.pressed.connect(_invoke_scroll_action.bind(
        _confirm_selected_prototype, actions_scroll))
    modal_actions.add_child(make)
    _add_item_tile(IconAtlas.equipment_icon(selected_prototype, "craft"),
        str(spec["name"]),
        "PrototypePreview_" + selected_prototype)
    _configure_page_scroll(0, true)

func _show_conversion(direction: int) -> void:
    conversion_mode = direction
    conversion_notice = ""
    conversion_batches = 1
    page = "families"
    _render_family_page()

func _render_family_page() -> void:
    _clear_actions()
    _diag_begin("materials", BaseMaterials.all_ids().size())
    modal_title.text = (
        "精製する素材" if conversion_mode == 1
        else "分解する素材")
    modal_body.text = (
        "素材を精製し、より高品質な資材へ変換します。"
        if conversion_mode == 1 else "素材を分解し、低ランクの資材へ戻します。")
    modal_body.visible = conversion_mode == 1
    if diagnostic_button.visible:
        _diag_step("materials inventory load")
    var inventory: Dictionary = SeraSave.get_material_inventory()
    _show_resident_material_grid(inventory)

func _card_width_key() -> String:
    return str(int(get_viewport().get_visible_rect().size.x))

func _park_card_page(page_node: Control) -> void:
    if not is_instance_valid(page_node):
        return
    if card_cache_root == null:
        card_cache_root = Control.new()
        card_cache_root.name = "ResidentCardPages"
        card_cache_root.hide()
        card_cache_root.process_mode = Node.PROCESS_MODE_DISABLED
        modal.add_child(card_cache_root)
    page_node.hide()
    if page_node.get_parent() != card_cache_root:
        page_node.reparent(card_cache_root, false)

func _restore_card_page(key: String) -> Control:
    var cached := resident_card_pages.get(key) as Control
    if not is_instance_valid(cached):
        return null
    if cached.get_parent() != item_layer:
        cached.reparent(item_layer, false)
    cached.show()
    if cached is ScrollContainer:
        cached.scroll_vertical = 0
    if cached.has_method("reset_touch_state"):
        cached.call("reset_touch_state")
    return cached

func _register_card_page(key: String, grid: VBoxContainer) -> Control:
    var scroll := grid.get_parent() as Control
    scroll.set_meta("resident_card_page", key)
    # One width variant per logical page. Dispose only obsolete hidden variants.
    var logical: String = key.get_slice("|", 0)
    for old_key in resident_card_pages.keys():
        if old_key != key and str(old_key).get_slice("|", 0) == logical:
            var old := resident_card_pages[old_key] as Control
            if is_instance_valid(old):
                old.queue_free()
            resident_card_pages.erase(old_key)
    resident_card_pages[key] = scroll
    return scroll

func _show_resident_craft_grid(slot_id: String) -> Control:
    var cache_key: String = "craft_" + slot_id + "|" + _card_width_key()
    var cached := _restore_card_page(cache_key)
    if cached != null:
        return cached
    var grid := _new_grid("PrototypeGrid", 1)
    for bp in PrototypeCatalog.selectable_order(SeraSave.validation_mode):
        if PrototypeCatalog.FIELD_ISSUE_D02.has(bp):
            continue
        var id: String = str(bp)
        var entry: Dictionary = PrototypeCatalog.spec(id)
        if str(entry.get("slot", "")) != slot_id:
            continue
        var card: Button = _new_slot(grid, "PrototypeIcon_" + id,
            null, str(entry["name"]),
            LaboStats.baseline(id).replace("\n", " / "),
            _select_prototype.bind(id), "Choose_" + id) as Button
        _queue_card_icon(card, id, true)
    # Each part has twenty positions; unknown blueprints remain locked.
    for slot_number in range(int(grid.get_meta("card_count", 0)) + 1,
            CRAFT_CATALOG_SLOTS + 1):
        _new_slot(grid, "LockedCraftSlot_%02d" % slot_number,
            null, "—  LOCKED SLOT  —",
            "POSITION %02d  /  UNAVAILABLE" % slot_number)
    _finish_grid(grid)

    return _register_card_page(cache_key, grid)

func _show_resident_material_grid(inventory: Dictionary) -> Control:
    var cache_key: String = "materials|" + _card_width_key()
    var cached := _restore_card_page(cache_key)
    if cached != null:
        # Amounts are dynamic; preserve native card controls and update labels.
        for family in BaseMaterials.FAMILY_IDS:
            for tier in BaseMaterials.TIERS:
                var id: String = str(family) + "_" + str(tier)
                var card := cached.find_child("MaterialIcon_" + id, true, false) as Button
                if card == null:
                    continue
                var count: int = int(inventory.get(id, 0))
                var info: String = "所持 %d" % count
                card.text = BaseMaterials.display_lines(id) + "\n" + info
                card.tooltip_text = "%s / 所持 %d" % [BaseMaterials.display_name(id), count]
                card.set_meta("out_of_stock", count == 0)
                card.modulate = Color(0.56,0.56,0.56,1.0) if count == 0 else Color.WHITE
                var label := card.find_child("ItemInfo", true, false) as Label
                if label != null:
                    label.text = info
        return cached
    var grid := _new_grid("MaterialFamilyGrid")
    for family in BaseMaterials.FAMILY_IDS:
        for tier in BaseMaterials.TIERS:
            var id: String = str(family) + "_" + str(tier)
            var button_name: String = "Open_" + str(family) if str(tier) == "low" else "Open_" + id
            if diagnostic_button.visible:
                _diag_step("materials " + id + " icon")
            if diagnostic_button.visible:
                _diag_step("materials " + id + " slot")
            var count: int = int(inventory[id])
            var card: Control = _new_slot(grid, "MaterialIcon_" + id,
                null, BaseMaterials.display_lines(id),
                "所持 %d" % count,
                _select_conversion_family.bind(str(family)), button_name)
            card.tooltip_text = "%s / 所持 %d" % [
                BaseMaterials.display_name(id), count]
            card.set_meta("out_of_stock", count == 0)
            # Keep navigation enabled even for missing materials: the recipe
            # remains inspectable, but the conversion action is unavailable.
            if count == 0:
                card.modulate = Color(0.56, 0.56, 0.56, 1.0)
            _queue_card_icon(card as Button, id)
    _finish_grid(grid)

    return _register_card_page(cache_key, grid)

func _prewarm_card_pages(budget: Variant) -> void:
    # Hidden BASE boot only. No page selection, save writes or craft actions.
    var atlas_enabled: bool = preload("res://scripts/sera_graphics_settings.gd").get_enabled("compact_ui_atlas")
    await IconAtlas.prewarm_card_icons(PrototypeCatalog.selectable_order(SeraSave.validation_mode), budget, atlas_enabled)
    for slot in SeraSave.EQUIPMENT_SLOTS:
        _park_card_page(_show_resident_craft_grid(str(slot)))
        await budget.checkpoint("craft UI " + str(slot))
    _park_card_page(_show_resident_material_grid(SeraSave.get_material_inventory()))
    await budget.checkpoint("refine UI")
    for section in ["materials", "equipment"]:
        var grid := _resident_warehouse_grid(section)
        grid.call("prewarm", section, 16)
        _park_card_page(grid)
        await budget.checkpoint("warehouse UI " + section)

func _select_conversion_family(family: String) -> void:
    if not BaseMaterials.FAMILY_IDS.has(family) or page != "families":
        return
    conversion_family = family
    conversion_batches = 1
    conversion_notice = ""
    page = "conversion"
    _render_conversion()

func _conversion_batches_changed(delta: int) -> void:
    conversion_batches = clampi(conversion_batches + delta, 1, BaseMaterials.MAX_BATCHES)
    conversion_notice = ""
    _render_conversion()

func _perform_conversion(from_rank: int) -> void:
    if not SeraSave.convert_material(
            conversion_family, from_rank, conversion_mode,
            conversion_batches):
        conversion_notice = "素材不足、レシピ不一致、または保存不可のため中止しました。"
    else:
        conversion_notice = "変換完了：所持素材とセーブデータを更新しました。"
    _render_conversion()

func _conversion_batches_set(value: float) -> void:
    conversion_batches = clampi(int(value), 1, BaseMaterials.MAX_BATCHES)
    conversion_notice = ""
    _render_conversion()

func _confirm_conversion(from_rank: int) -> void:
    var plan: Dictionary = BaseMaterials.recipe(
        conversion_family, from_rank, conversion_mode, conversion_batches)
    if plan.is_empty() or not SeraSave.can_convert_material(
            conversion_family, from_rank, conversion_mode, conversion_batches):
        return
    _request_confirmation("精製の確認" if conversion_mode == 1 else "分解の確認",
        "%s ×%d → %s ×%d\n変換回数：%d" % [
            BaseMaterials.display_name(str(plan["input_id"])),
            int(plan["input_count"]),
            BaseMaterials.display_name(str(plan["output_id"])),
            int(plan["output_count"]), conversion_batches],
        _perform_conversion.bind(from_rank))

func _render_conversion() -> void:
    _clear_actions()
    page = "conversion"
    modal_title.text = ("精製 " if conversion_mode == 1
        else "分解 ") + str(BaseMaterials.FAMILY_NAMES[conversion_family])
    var stock: Dictionary = SeraSave.get_material_inventory()
    var lines: PackedStringArray = [
        "変換数を指定し、横長のバーをタップすると確認画面が開きます。",
        "精製：低2→中1→高 / 分解：高1→中2→低（暫定）"
    ]
    if SeraSave.active_slot == 0:
        lines.append("製作にはセーブデータが必要です。")
    if not conversion_notice.is_empty():
        lines.append(conversion_notice)
        _add_terminal_notice(conversion_notice)
    elif SeraSave.active_slot == 0:
        _add_terminal_notice("セーブデータを選択してください。")
    modal_body.text = ("素材を精製してより高品質な資材へ変換します。"
        if conversion_mode == 1 else "\n".join(lines))
    modal_body.visible = conversion_mode == 1
    var ranks: Array = [0, 1] if conversion_mode == 1 else [2, 1]
    for rank in ranks:
        var plan: Dictionary = BaseMaterials.recipe(
            conversion_family, rank, conversion_mode, conversion_batches)
        if plan.is_empty():
            continue
        var source_id: String = str(plan["input_id"])
        var target_id: String = str(plan["output_id"])
        var row := HBoxContainer.new()
        row.name = "ConversionRow_" + str(rank)
        row.custom_minimum_size.y = LABO_CONVERSION_HEIGHT + 8.0
        row.add_theme_constant_override("separation", 7)
        modal_actions.add_child(row)
        # Same native Button-root card as the material list; art is two
        # independent clipped TextureRects rather than Button.icon.
        var bar: Button = LaboMaterialCardScene.instantiate() as Button
        bar.name = "ConvertRank_" + str(rank)
        var conversion_rail := ColorRect.new()
        conversion_rail.name = "ConversionFlowRail"
        conversion_rail.color = Color("#73b8c4")
        conversion_rail.position = Vector2(3.0, 13.0)
        conversion_rail.size = Vector2(3.0, LABO_CONVERSION_HEIGHT - 26.0)
        conversion_rail.mouse_filter = Control.MOUSE_FILTER_IGNORE
        bar.add_child(conversion_rail)
        bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        bar.custom_minimum_size.y = LABO_CONVERSION_HEIGHT
        bar.clip_contents = true
        bar.mouse_filter = Control.MOUSE_FILTER_STOP
        bar.text = "%s ×%d  »  %s ×%d" % [
            BaseMaterials.display_name(source_id), int(plan["input_count"]),
            BaseMaterials.display_name(target_id), int(plan["output_count"])]
        bar.add_theme_font_size_override("font_size", 1)
        for text_state in ["font_color", "font_hover_color",
                "font_pressed_color", "font_disabled_color"]:
            bar.add_theme_color_override(text_state, Color.TRANSPARENT)
        var source_icon: TextureRect = bar.get_node(
            "CardContent/Row/ItemArt") as TextureRect
        source_icon.name = "ConvertInputIcon_" + str(rank)
        source_icon.texture = IconAtlas.material_icon_sized(source_id, 48)
        source_icon.custom_minimum_size = Vector2(54, 54)
        var recipe_title: Label = bar.get_node(
            "CardContent/Row/TextStack/ItemTitle") as Label
        # Match all twelve catalog names: one Japanese medium face and size.
        recipe_title.add_theme_font_override("font", LaboSkin.ui_font())
        recipe_title.add_theme_font_size_override(
            "font_size", _uniform_material_name_size)
        recipe_title.autowrap_mode = TextServer.AUTOWRAP_OFF
        recipe_title.max_lines_visible = 1
        recipe_title.text = "%s ×%d" % [
            BaseMaterials.display_name(source_id), int(plan["input_count"])]
        LaboSkin.attach_name_underline(recipe_title)
        var recipe_info: Label = bar.get_node(
            "CardContent/Row/TextStack/ItemInfo") as Label
        recipe_info.add_theme_font_size_override(
            "font_size", _uniform_material_name_size)
        recipe_info.add_theme_font_override("font", LaboSkin.ui_font())
        recipe_info.autowrap_mode = TextServer.AUTOWRAP_OFF
        recipe_info.max_lines_visible = 1
        recipe_info.text = "≫ %s ×%d" % [
            BaseMaterials.display_name(target_id), int(plan["output_count"])]
        LaboSkin.attach_name_underline(recipe_info)
        recipe_info.add_theme_color_override("font_color", Color("#81f0f5"))
        var output_icon := TextureRect.new()
        output_icon.name = "ConvertOutputIcon_" + str(rank)
        output_icon.texture = IconAtlas.material_icon_sized(target_id, 44)
        output_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
        output_icon.clip_contents = true
        output_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
        output_icon.custom_minimum_size = Vector2(50, 50)
        output_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
        output_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
        output_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
        (bar.get_node("CardContent/Row") as HBoxContainer).add_child(output_icon)
        bar.disabled = not SeraSave.can_convert_material(
            conversion_family, rank, conversion_mode, conversion_batches)
        var none_owned: bool = int(stock.get(source_id, 0)) == 0
        bar.set_meta("out_of_stock", none_owned)
        if none_owned or bar.disabled:
            bar.modulate = Color(0.56, 0.56, 0.56, 1.0)
        bar.pressed.connect(_invoke_scroll_action.bind(
            _confirm_conversion.bind(rank), actions_scroll))
        row.add_child(bar)
        call_deferred("_apply_card_skin", bar)
        # Compact three-cell selector: minus | perfectly centered count | plus.
        # Both refinement and dismantling use the same 1..99 batch contract.
        var stepper := HBoxContainer.new()
        stepper.name = "ConversionStepper_" + str(rank)
        stepper.custom_minimum_size = Vector2(142, 66)
        stepper.add_theme_constant_override("separation", 3)
        stepper.size_flags_vertical = Control.SIZE_SHRINK_CENTER
        row.add_child(stepper)
        var decrement := Button.new()
        decrement.name = "ConversionMinus_" + str(rank)
        decrement.text = "-"
        decrement.custom_minimum_size = Vector2(40, 66)
        decrement.add_theme_font_override("font", LaboSkin.data_font())
        decrement.add_theme_font_size_override("font_size", 28)
        decrement.disabled = conversion_batches <= 1
        _style_terminal_segment(decrement)
        decrement.pressed.connect(_conversion_batches_changed.bind(-1))
        stepper.add_child(decrement)
        var amount_frame := PanelContainer.new()
        amount_frame.name = "ConversionCountFrame_" + str(rank)
        amount_frame.custom_minimum_size = Vector2(52, 66)
        amount_frame.add_theme_stylebox_override(
            "panel", LaboSkin.terminal_segment_style("selected"))
        stepper.add_child(amount_frame)
        var amount_text := Label.new()
        amount_text.name = "ConversionCount_" + str(rank)
        amount_text.text = "%02d" % conversion_batches
        amount_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
        amount_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
        amount_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        amount_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
        amount_text.add_theme_font_override("font", LaboSkin.data_font())
        amount_text.add_theme_font_size_override("font_size", 24)
        amount_text.add_theme_color_override("font_color", Color("#ebf9fb"))
        amount_frame.add_child(amount_text)
        var increment := Button.new()
        increment.name = "ConversionPlus_" + str(rank)
        increment.text = "+"
        increment.custom_minimum_size = Vector2(40, 66)
        increment.add_theme_font_override("font", LaboSkin.data_font())
        increment.add_theme_font_size_override("font_size", 27)
        increment.disabled = conversion_batches >= BaseMaterials.MAX_BATCHES
        _style_terminal_segment(increment)
        increment.pressed.connect(_conversion_batches_changed.bind(1))
        stepper.add_child(increment)
    _configure_page_scroll(0, true)

func _show_detail(detail: String) -> void:
    if modal_body == null or active_key.is_empty():
        return
    page = "detail"
    modal_title.text = str(_spec_for(active_key)["name"]) + "の説明"
    _clear_actions()
    modal_body.text = detail

func navigate_back() -> void:
    if not is_menu_open():
        return
    if is_instance_valid(texture_editor):
        texture_editor.call("request_close")
        return
    if is_instance_valid(model_editor) and bool(model_editor.get("active")):
        _close_hero_models()
        return
    if angle_active:
        _close_hero_angle()
        return
    if confirmation_overlay != null and confirmation_overlay.visible:
        _dismiss_confirmation()
        return
    if warehouse_detail_popup != null and warehouse_detail_popup.is_open():
        warehouse_detail_popup.close_item()
        return
    match page:
        "conversion":
            page = "families"
            conversion_notice = ""
            _render_family_page()
        "detail":
            open_facility(active_key)
        "prototype_detail":
            prototype_notice = ""
            _show_prototype_catalog()
        "prototypes":
            close_menu()
        "warehouse_item":
            _show_inventory("equipment")
        _:
            close_menu()

func close_menu() -> void:
    _recovery_drag_reset()
    if is_instance_valid(actions_scroll):
        actions_scroll.set("pointer_route", Callable())
    if warehouse_detail_popup != null:
        warehouse_detail_popup.close_item()
    _dismiss_confirmation()
    _set_labo_hero(false)
    if modal != null:
        modal.visible = false
    active_key = ""
    page = ""

func _input(event: InputEvent) -> void:
    if not is_menu_open():
        return
    if is_instance_valid(texture_editor):
        if event.is_action_pressed("ui_cancel") or (
                event is InputEventKey and event.pressed and not event.echo
                and event.keycode in [KEY_BACK, KEY_ESCAPE]):
            texture_editor.call("request_close")
            get_viewport().set_input_as_handled()
        return
    if is_instance_valid(texture_entry) and texture_entry.is_visible_in_tree() and _hero_angle_available() and (
            (event is InputEventScreenTouch and event.pressed) or
            (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT)):
        if texture_entry.get_global_rect().has_point(event.position):
            _open_texture_studio()
            get_viewport().set_input_as_handled()
            return
    if _route_hero_model_input(event) or _route_hero_angle_input(event) or _route_hero_camera_input(event):
        get_viewport().set_input_as_handled()
        return
    if (font_diag_overlay != null and font_diag_overlay.visible and (
            event.is_action_pressed("ui_cancel") or (
            event is InputEventKey and event.pressed and not event.echo
            and event.keycode in [KEY_BACK, KEY_ESCAPE]))):
        _font_diag_close()
        get_viewport().set_input_as_handled()
        return
    if event.is_action_pressed("ui_cancel") or (
            event is InputEventKey and event.pressed and not event.echo
            and event.keycode in [KEY_BACK, KEY_ESCAPE]):
        if confirmation_overlay != null and confirmation_overlay.visible:
            _dismiss_confirmation()
        elif warehouse_detail_popup != null and warehouse_detail_popup.is_open():
            warehouse_detail_popup.close_item()
        else:
            navigate_back()
        get_viewport().set_input_as_handled()

func _on_shade_input(event: InputEvent) -> void:
    if event is InputEventScreenTouch and event.pressed:
        navigate_back()
        get_viewport().set_input_as_handled()
    elif event is InputEventMouseButton and event.pressed             and event.button_index == MOUSE_BUTTON_LEFT:
        navigate_back()
        get_viewport().set_input_as_handled()

func _invalidate_labo_preview_pixel_surface(instance_id: int) -> void:
    # A Control resize restores the engine's logical backing size before
    # size_changed. Invalidate even for a resize that round-trips this frame.
    _labo_preview_pixel_surfaces.erase(instance_id)


func _sync_labo_preview_pixels(viewport: SubViewport, host: SubViewportContainer) -> void:
    if not is_instance_valid(viewport) or not is_instance_valid(host):
        return
    var id := viewport.get_instance_id()
    var logical := viewport.size
    var canvas := viewport.global_canvas_transform
    if active_key != "LABO" or not host.is_visible_in_tree():
        if _labo_preview_pixel_surfaces.erase(id):
            RenderingServer.viewport_set_size(viewport.get_viewport_rid(), logical.x, logical.y)
            RenderingServer.viewport_set_global_canvas_transform(viewport.get_viewport_rid(), canvas)
        if viewport.scaling_3d_scale != 1.0:
            viewport.scaling_3d_scale = 1.0
        return
    if logical.x < 2 or logical.y < 2:
        return
    # The preview is only part of the screen. The nested screen transform
    # includes the final display scale, without changing its logical controls.
    var screen_scale := viewport.get_screen_transform().get_scale().abs()
    if not screen_scale.is_finite() or minf(screen_scale.x, screen_scale.y) <= 0.0:
        return
    var pixels := Vector2i((Vector2(logical) * screen_scale).round())
    if pixels.x < 2 or pixels.y < 2:
        return
    var previous: Dictionary = _labo_preview_pixel_surfaces.get(id, {})
    if previous.get("logical") != logical or previous.get("pixels") != pixels \
            or previous.get("canvas") != canvas:
        var rid := viewport.get_viewport_rid()
        RenderingServer.viewport_set_size(rid, pixels.x, pixels.y)
        var ratio := Vector2(pixels) / Vector2(logical)
        RenderingServer.viewport_set_global_canvas_transform(rid,
            Transform2D(0.0, ratio, 0.0, Vector2.ZERO) * canvas)
        _labo_preview_pixel_surfaces[id] = {"logical": logical, "pixels": pixels, "canvas": canvas}
    var selected := float(SeraRuntimePerf.resolution_percent) / 100.0
    if not is_equal_approx(viewport.scaling_3d_scale, selected):
        viewport.scaling_3d_scale = selected


func _process(delta: float) -> void:
    _sync_labo_preview_pixels(hero_viewport, hero_host)
    _sync_labo_preview_pixels(confirmation_preview_viewport, confirmation_preview_host)
    _recovery_drag_tick(delta)
    if diagnostic_readout != null and diagnostic_readout.visible:
        diag_update_timer += delta
        if diag_update_timer >= 0.35:
            diag_update_timer = 0.0
            _diag_update()
    if generator_rotor != null:
        generator_rotor.rotate_y(delta * 0.95)
