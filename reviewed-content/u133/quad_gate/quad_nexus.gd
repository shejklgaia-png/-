extends "res://scripts/command_nexus.gd"
const TUSKER_SCENE := "res://tusker_gate/tusker_battle.tscn"
const ORBLANCE_SCENE := "res://orblance_gate/orblance_battle.tscn"
const GHELI_SCENE := "res://gheli_gate/gheli_battle.tscn"
const BIKEMAN_SCENE := "res://bikeman_gate/bikeman_battle.tscn"
const KITE_SCENE := "res://kite_gate/kite_battle.tscn"
const QUARTET := {
    "ボスH 浮遊砲  /  BOSS H": "res://quartet_gate/boss_h_battle.tscn",
    "ボスB 双刃  /  BOSS B": "res://quartet_gate/boss_b_battle.tscn",
    "ボスG 双砲  /  BOSS G": "res://quartet_gate/boss_g_battle.tscn",
    "ボスI 送風  /  BOSS I": "res://quartet_gate/boss_i_battle.tscn",
    "ダンスーズ  /  DANSEUSE": "res://danseuse_gate/danseuse_battle.tscn",
    "パラディン  /  PALADIN": "res://paladin_gate/paladin_battle.tscn",
    "グラインダー  /  GRINDER": "res://grinder_gate/grinder_battle.tscn",
}
const QuadContract = preload("res://quad_gate/quad_contract.gd")
# CUSTOMIZE: parts list, search and bottom control bar, shared with the main game.
const CustomizeSheet = preload("res://scripts/sera_customize_sheet.gd")
var _parts_sheet: CustomizeSheet
var _quad_row: Panel
var _quad_cache: PackedScene

func _create_deployment_controls() -> void:
    super._create_deployment_controls()
    _register_quad()
    _register_kite()
    _register_bikeman()
    _register_gheli()
    _register_tusker()
    _register_orblance()
    _register_quartet()

func _register_quad() -> void:
    if deployment_rows.is_empty() or QuadContract.binding().is_empty() or not ResourceLoader.exists(QuadContract.ENCOUNTER, "PackedScene"):
        return
    var original: Panel = deployment_rows[0]["row"]
    var label_path := original.get_path_to(deployment_rows[0]["label"])
    _quad_row = original.duplicate(0) as Panel
    _quad_row.name = "QuadDeploymentEntry"
    var title := _quad_row.get_node(label_path) as Label
    title.text = QuadContract.PUBLIC_NAME
    focus_panel.add_child(_quad_row)
    deployment_rows.append({"row":_quad_row, "label":title, "scene":QuadContract.ENCOUNTER})

# Validate at first Gate reveal, not on every NEXUS visit or each frame.
# Check availability again on tap; the encounter separately checks its own import.
func _quad_import_ok() -> bool:
    if not is_instance_valid(_quad_row): return false
    if _quad_cache != null: return true
    var b := QuadContract.binding()
    if b.is_empty(): return false
    var packed := ResourceLoader.load(QuadContract.MODEL, "PackedScene") as PackedScene
    if packed == null: return false
    var instance := packed.instantiate()
    var model := instance as Node3D
    var ok := model != null and QuadContract.animation_player(model, b) != null
    if instance != null: instance.free()
    if ok: _quad_cache = packed
    return ok

func _unregister_quad() -> void:
    for i in range(deployment_rows.size() - 1, -1, -1):
        if deployment_rows[i].scene == QuadContract.ENCOUNTER: deployment_rows.remove_at(i)
    if is_instance_valid(_quad_row):
        _quad_row.hide()
        _quad_row.queue_free()
    _quad_row = null
    _quad_cache = null

func _set_deployment_visible(show: bool) -> void:
    if show and is_instance_valid(_quad_row) and not _quad_import_ok(): _unregister_quad()
    super._set_deployment_visible(show)
    if not show: _quad_cache = null

func _start_boss_scene(scene_path: String) -> void:
    if scene_path != QuadContract.ENCOUNTER:
        super._start_boss_scene(scene_path)
        return
    if in_transition or focused_target != "DEPLOYMENT" or _mission_departing(): return
    if not _quad_import_ok() or not ResourceLoader.exists(QuadContract.ENCOUNTER, "PackedScene"):
        _unregister_quad()
        deployment_heading.text = "QUADのデータを読み込めません。タイトルで更新してください。"
        return
    super._start_boss_scene(scene_path)


func _register_kite() -> void:
    if deployment_rows.is_empty() or not ResourceLoader.exists(KITE_SCENE, "PackedScene"):
        return
    for entry in deployment_rows:
        if entry.scene == KITE_SCENE:
            return
    var original: Panel = deployment_rows[0].row
    var label_path := original.get_path_to(deployment_rows[0].label)
    var kite_row := original.duplicate(0) as Panel
    kite_row.name = "KiteDeploymentEntry"
    var title := kite_row.get_node(label_path) as Label
    title.text = "カイト  /  KITE"
    focus_panel.add_child(kite_row)
    deployment_rows.append({"row": kite_row, "label": title, "scene": KITE_SCENE})


func _register_bikeman() -> void:
    if deployment_rows.is_empty() or not ResourceLoader.exists(BIKEMAN_SCENE, "PackedScene"):
        return
    for entry in deployment_rows:
        if entry.scene == BIKEMAN_SCENE:
            return
    var original: Panel = deployment_rows[0].row
    var label_path := original.get_path_to(deployment_rows[0].label)
    var row := original.duplicate(0) as Panel
    row.name = "BikemanDeploymentEntry"
    var title := row.get_node(label_path) as Label
    title.text = "バイクマン  /  BIKEMAN"
    focus_panel.add_child(row)
    deployment_rows.append({"row": row, "label": title, "scene": BIKEMAN_SCENE})


func _register_gheli() -> void:
    if deployment_rows.is_empty() or not ResourceLoader.exists(GHELI_SCENE, "PackedScene"):
        return
    for entry in deployment_rows:
        if entry.scene == GHELI_SCENE:
            return
    var original: Panel = deployment_rows[0].row
    var label_path := original.get_path_to(deployment_rows[0].label)
    var row := original.duplicate(0) as Panel
    row.name = "GatlingHeliDeploymentEntry"
    var title := row.get_node(label_path) as Label
    title.text = "ガトリングヘリ  /  GATLING HELI"
    focus_panel.add_child(row)
    deployment_rows.append({"row": row, "label": title, "scene": GHELI_SCENE})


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


func _register_tusker() -> void:
    if deployment_rows.is_empty() or not ResourceLoader.exists(TUSKER_SCENE, "PackedScene"):
        return
    for entry in deployment_rows:
        if entry.scene == TUSKER_SCENE:
            return
    var original: Panel = deployment_rows[0].row
    var label_path := original.get_path_to(deployment_rows[0].label)
    var tusker_row := original.duplicate(0) as Panel
    tusker_row.name = "TuskerDeploymentEntry"
    var title := tusker_row.get_node(label_path) as Label
    title.text = "六輪牙獣  /  TUSKER"
    focus_panel.add_child(tusker_row)
    deployment_rows.append({"row": tusker_row, "label": title, "scene": TUSKER_SCENE})


func _register_orblance() -> void:
    if deployment_rows.is_empty() or not ResourceLoader.exists(ORBLANCE_SCENE, "PackedScene"):
        return
    for entry in deployment_rows:
        if entry.scene == ORBLANCE_SCENE:
            return
    var original: Panel = deployment_rows[0].row
    var label_path := original.get_path_to(deployment_rows[0].label)
    var orblance_row := original.duplicate(0) as Panel
    orblance_row.name = "OrblanceDeploymentEntry"
    var title := orblance_row.get_node(label_path) as Label
    title.text = "オーブランス  /  ORBLANCE"
    focus_panel.add_child(orblance_row)
    deployment_rows.append({"row": orblance_row, "label": title, "scene": ORBLANCE_SCENE})


func _register_quartet() -> void:
    if deployment_rows.is_empty():
        return
    var original: Panel = deployment_rows[0].row
    var label_path := original.get_path_to(deployment_rows[0].label)
    for text: String in QUARTET:
        var scene: String = QUARTET[text]
        if not ResourceLoader.exists(scene, "PackedScene") or deployment_rows.any(func(e): return e.scene == scene):
            continue
        var row := original.duplicate(0) as Panel
        row.name = "QuartetDeploymentEntry"
        var title := row.get_node(label_path) as Label
        title.text = text
        focus_panel.add_child(row)
        deployment_rows.append({"row": row, "label": title, "scene": scene})


# WL04 uses the same authored axes as WL03 (+Y up, +Z across the inlay).
# WR06 and WR07 are authored on the WR04 socket.
# WL05-WL15 share the WL03 seat and axes.
# WR08-WR17 and WR28-WR40 use the WR04 axes, turned so the axe head, the lance point or the sword tip stands above the grip.
# WR15 is a two-handed axe on the WR05 axes, WR41-WR43 two-handed swords.
# WR18-WR27 are paired claws: both hands side by side, backs to the camera.
func _archive_view_face_item(id: String, slot: String) -> void:
    if HandRules.is_claw(str(PrototypeCatalog.spec(id).get("rig_set", ""))):
        (archive_view_equipment.get("claw_arms") as RefCounted).call("present_pair", archive_view_center.global_transform)
        return
    if id in ["WR08", "WR09", "WR10", "WR11", "WR12", "WR13", "WR14", "WR16", "WR17", "WR28", "WR29", "WR30", "WR31", "WR32", "WR33", "WR34", "WR35", "WR36", "WR37", "WR38", "WR39", "WR40"]:
        super._archive_view_face_item("WR04", slot)
        archive_view_center.basis = Basis(Vector3.BACK, PI) * archive_view_center.basis
        return
    if id in ["WL05", "WL06", "WL07", "WL08", "WL09", "WL10", "WL11", "WL12", "WL13", "WL14", "WL15"]:
        id = "WL03"
    super._archive_view_face_item({"WL04": "WL03", "WR06": "WR04", "WR07": "WR04", "WR15": "WR05", "WR41": "WR05", "WR42": "WR05", "WR43": "WR05"}.get(id, id), slot)


# The compiled base presents only WR05 in its two-handed stand pose.
func _apply_baked_nexus_pose(empty_hands: bool = false) -> void:
    super._apply_baked_nexus_pose(empty_hands)
    if not empty_hands and is_instance_valid(sera_display_rig):
        _present_held_weapon(sera_display_rig)


func _archive_view_fit_loadout(gear: Dictionary, single: String, current: bool) -> bool:
    if not super._archive_view_fit_loadout(gear, single, current):
        return false
    if current or single in HAND_SLOTS:
        _present_held_weapon(archive_view_equipment)
    return true


func _present_held_weapon(rig: Node3D) -> void:
    var handler: RefCounted = rig.get("equipment_handler")
    if handler == null:
        return
    var weapon := str(handler.call("current_for", "weapon_r"))
    if weapon != HandRules.GREATAXE and weapon not in HandRules.GREATBLADES and not HandRules.is_claw(weapon):
        return
    handler.call("restore_r24_pose_offsets")
    rig.call("present_heavy_exhibit")
    handler.call("refresh_r24_motion", false)
    _seat_nexus_neck(rig, handler)


# With this many bosses the panel reaches its height limit on shorter screens.
# Tighten the pitch there so that every row stays inside the panel.
func _layout_deployment_controls() -> void:
    super._layout_deployment_controls()
    if deployment_heading == null or deployment_rows.is_empty():
        return
    var top: float = focus_header.size.y + 72.0
    var pitch: float = (focus_panel.size.y - top) / float(deployment_rows.size())
    if pitch >= 89.99:
        return
    for i in range(deployment_rows.size()):
        var row: Panel = deployment_rows[i].row
        row.position.y = top + float(i) * pitch
        row.size.y = pitch * 0.8
        (deployment_rows[i].label as Label).size = row.size


# ---- CUSTOMIZE. The compiled base still carries the former full-screen parts
# picker. These overrides put the bottom sheet in its place; the base functions
# that only served the old picker are never reached.
func _create_customization_part_picker() -> void:
    _parts_sheet = CustomizeSheet.new()
    _parts_sheet.install(self)
    customize_part_picker = _parts_sheet # the base checks this one for "a list is open"


func _layout_customization_part_picker() -> void:
    pass


func _show_customization_part_picker(slot: String) -> void:
    _parts_sheet.open(slot)


func _close_customization_part_picker() -> void:
    if _parts_sheet != null:
        _parts_sheet.close()


func _tap_equipment_control(point: Vector2) -> void:
    _parts_sheet.tap_rows(point)


func _layout_customize_mode_tabs() -> void:
    if _parts_sheet != null:
        _parts_sheet.layout_dock()


func _layout_hud() -> void:
    super._layout_hud()
    if _parts_sheet != null and focused_target == "CUSTOMIZE":
        _parts_sheet.after_host_layout()
        _update_projected_silhouettes()


# The sheet owns every pointer while it is open, so the base never routes one
# to the old picker. This is the last hook before that code.
func _handle_outline_debug_input(event: InputEvent) -> bool:
    return super._handle_outline_debug_input(event) or (
        _parts_sheet != null and _parts_sheet.route_input(event))


func _navigate_back() -> void:
    if _parts_sheet != null and _parts_sheet.visible and (
            not system_save_pending and not customize_part_preview_fullscreen_active):
        _parts_sheet.step_back()
        return
    super._navigate_back()


# Painting works on the full-body view; its own tab stays lit meanwhile.
func _refresh_customize_mode_tabs() -> void:
    super._refresh_customize_mode_tabs()
    if not is_instance_valid(equipment_paint_ui) or not equipment_paint_ui.visible:
        return
    for i in range(customize_mode_tabs.size()):
        customize_mode_tabs[i].add_theme_stylebox_override("panel",
            LaboSkin.terminal_segment_style("selected" if i == 2 else "normal"))
        customize_mode_labels[i].add_theme_color_override("font_color",
            Color("#eafaff") if i == 2 else Color("#a2bac6"))


func _open_equipment_paint() -> void:
    super._open_equipment_paint()
    if not is_instance_valid(equipment_paint_ui):
        return
    if not equipment_paint_ui.visibility_changed.is_connected(_refresh_customize_mode_tabs):
        equipment_paint_ui.visibility_changed.connect(_refresh_customize_mode_tabs)
    _refresh_customize_mode_tabs()
