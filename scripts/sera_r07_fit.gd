extends RefCounted
## R07 Fit's measured exception layer for the standard bone-local outfit.
## All three source meshes remain immutable and the corrections never affect
## the movement controller, hit volumes or saved equipment IDs.
const MaterialShading = preload("res://scripts/sera_fullbody_material_preview.gd")
const SET := "R07"
const SOURCE_VARIANTS := "res://models/modular/r07_fit_split_variants.glb"
const SOURCE_ADAPTER := "res://models/modular/r07_adapter_05.glb"
const WHITE_HEAD_LIFT := 0.090
# Eighteen percent of the approved modular shoulder socket height-independent width.
const NEXUS_INSET := 0.26434014 * 0.18
const MOVING_INSET := 0.020
# Standard shoulder sits farther in than the R07 socket; D02 keeps its
# existing right-side shoulder and chest-mounted left remnant.
const SHOULDER_OUTSET := {"A": 0.060, "B": 0.060, "C": 0.060, "VSP": 0.135}
const WHT_NECK_SPAN := 0.0997
const WHT_NECK_ORIGIN := 0.0356

var _chest: Node3D
var _adapter_roots: Dictionary = {}
static var _mesh_variants: Dictionary = {}
static var _adapter_parts: Dictionary = {}
var _original_meshes: Dictionary = {}
var _neck_geometry: Dictionary = {}
var _last_visual_fit: String = ""


func setup(rig: Node3D, load_model: Callable) -> void:
    _chest = rig.get_node_or_null("Waist/Torso/Chest") as Node3D
    if _chest == null:
        return
    if _mesh_variants.is_empty():
        var variants := load_model.call(SOURCE_VARIANTS) as Node3D
        if variants != null:
            for raw in variants.find_children("*", "MeshInstance3D", true, false):
                var piece := raw as MeshInstance3D
                if piece.mesh != null:
                    _mesh_variants[str(piece.name)] = piece.mesh
            variants.free()
    if _adapter_parts.is_empty():
        _read_adapter(load_model)


static func _read_adapter(load_model: Callable) -> void:
    var model := load_model.call(SOURCE_ADAPTER) as Node3D
    if model == null:
        return
    var parts := {"L":[], "R":[]}
    for raw in model.find_children("*", "MeshInstance3D", true, false):
        var source := raw as MeshInstance3D
        var side := str(source.name).get_slice("_",0)
        if not parts.has(side) or source.mesh == null or source.mesh.get_surface_count() != 1:
            continue
        if source.get_parent() != model or not source.transform.is_equal_approx(Transform3D.IDENTITY):
            continue
        parts[side].append({"name":str(source.name),"mesh":source.mesh})
    if parts["L"].size() == 14 and parts["R"].size() == 14:
        _adapter_parts = parts
    model.free()


# Compact load-bearing stack shared by both the authentic R07 arm adapter
# and F1's narrower-chest fit. Reuse the imported Mesh resources instead of
# regenerating similar shapes or duplicating the model in the Android pack.
static func make_compact_shoulder_parts(side: String) -> Dictionary:
    var result := {}
    for source: Dictionary in _adapter_parts.get(side, []):
        var key: String = str(source["name"]).get_slice("_", 1)
        if key in ["Pad", "Hub", "HubRing", "HubCap"]:
            var piece := _new_adapter_piece(source)
            piece.name = key
            result[key] = piece
    return result


static func _new_adapter_piece(source: Dictionary) -> MeshInstance3D:
    var piece := MeshInstance3D.new()
    piece.name = source["name"]
    piece.mesh = source["mesh"]
    piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    piece.set_meta("sera_graphics_outline_category", "part")
    return piece


static func shade_adapter_piece(piece: MeshInstance3D) -> void:
    MaterialShading.apply_imported_character_surfaces(piece)


func _ensure_adapters() -> void:
    if not _adapter_roots.is_empty() or _adapter_parts.size() != 2:
        return
    # Preserve the authored panel joins as individual mesh IDs. Don't add
    # the 28 nodes to a rig unless the current shoulder actually needs them.
    for side in ["L","R"]:
        var adapter := Node3D.new()
        adapter.name = "R07_Adapter05_" + side
        adapter.visible = false
        _chest.add_child(adapter)
        _adapter_roots[side] = adapter
        for source: Dictionary in _adapter_parts[side]:
            var piece := _new_adapter_piece(source)
            adapter.add_child(piece)
            shade_adapter_piece(piece)


func _restore_visuals() -> void:
    for piece in _original_meshes:
        if is_instance_valid(piece):
            piece.mesh = _original_meshes[piece]
    _original_meshes.clear()
    for piece in _neck_geometry:
        if is_instance_valid(piece):
            piece.transform = _neck_geometry[piece]
    _neck_geometry.clear()
    for root in _adapter_roots.values():
        if is_instance_valid(root):
            root.visible = false


func _swap(parts: Array, joint: String, variant: String) -> void:
    if not _mesh_variants.has(variant):
        return
    for raw in parts:
        var piece := raw as MeshInstance3D
        if is_instance_valid(piece) and str(piece.get_parent().name) == joint:
            _original_meshes[piece] = piece.mesh
            piece.mesh = _mesh_variants[variant]


func _update_visuals(available: Dictionary, torso: String, arms: String,
        head: String, booster: String) -> void:
    var key := torso + "/" + arms + "/" + head + "/" + booster
    if _last_visual_fit == key:
        return
    _last_visual_fit = key
    _restore_visuals()
    if torso == SET and head in ["WHT","ARIA"]:
        _swap(available.get(SET,{}).get("torso",[]), "Chest", "Chest_"+head)
        if booster == SET:
            _swap(available.get(SET,{}).get("booster",[]), "BOOSTER_R07", "Backpack_"+head)
        if head == "WHT":
            var neck := _chest.get_node_or_null("Neck") as Node3D
            for raw in available.get("WHT",{}).get("head",[]):
                var neck_piece := raw as MeshInstance3D
                if neck != null and is_instance_valid(neck_piece) and neck_piece.get_parent() == neck:
                    _neck_geometry[neck_piece] = neck_piece.transform
                    var ratio := WHITE_HEAD_LIFT / WHT_NECK_SPAN
                    neck_piece.scale.y *= 1.0 + ratio
                    neck_piece.position.y += WHT_NECK_ORIGIN * ratio
    if arms == SET and torso in ["WHT","ARIA"] and (
            _mesh_variants.has("Shoulder_L_05") and _mesh_variants.has("Shoulder_R_05")):
        _ensure_adapters()
        if _adapter_roots.size() != 2:
            return
        for side in ["L","R"]:
            var adapter: Node3D = _adapter_roots[side]
            var sign_x := 1.0 if side == "R" else -1.0
            adapter.position = Vector3(sign_x * 0.024, -0.015, 0.0) if torso == "ARIA" else Vector3(0.0, -0.020, 0.0)
            adapter.visible = true
            _swap(available.get(SET,{}).get("arms",[]), "Shoulder_"+side, "Shoulder_"+side+"_05")


func apply(rig: Node3D, available: Dictionary, torso: String, arms: String,
        head: String, booster: String, attachment_runtime: RefCounted) -> void:
    if not is_instance_valid(_chest):
        return
    _update_visuals(available, torso, arms, head, booster)
    if torso == SET and head == "WHT":
        var bone := _chest.get_node_or_null("Neck/Head") as Node3D
        if bone != null:
            attachment_runtime.call("translate_local", bone, Vector3.UP * WHITE_HEAD_LIFT)
    if torso == SET:
        var movement: float = SHOULDER_OUTSET.get(arms, 0.0)
        if arms in ["WHT","ARIA"]:
            var exhibit: bool = str(rig.get("current_clip")) in ["NEXUS_pose","NEXUSpose"]
            movement = -NEXUS_INSET if exhibit else -MOVING_INSET
        if not is_zero_approx(movement):
            for side in ["L","R"]:
                var shoulder := _chest.get_node_or_null("Shoulder_"+side) as Node3D
                if shoulder != null:
                    attachment_runtime.call("translate_local", shoulder, Vector3.RIGHT * movement * (1.0 if side == "R" else -1.0))
