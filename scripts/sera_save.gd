extends Node
## v171: local, per-device SERA profiles. Stored separately from the GitSync source.
const SLOT_COUNT: int = 3
const ARCHIVE_DIR: String = "user://sera_archive"
const INDEX_PATH: String = ARCHIVE_DIR + "/index.json"
const VALIDATION_ARCHIVE_DIR: String = "user://sera_archive_validation_v8"
const ValidationEconomy = preload("res://scripts/sera_validation_economy.gd")
## 「ハイモデル版」の装備。通常と同じセーブの中の、この項目にだけ書く。通常の装備（equipment、equipped_crafted）は触らない。
## 1つのファイルを丸ごと入れ替えるので、途中で落ちても装備だけ食い違わない。この項目を知らない古い版も、消さずに残す。
const HIGH_GEAR := "high_model_gear"
var validation_mode: bool = false
var high_model_mode: bool = false
var _archive_dir: String = ARCHIVE_DIR
const EQUIPMENT_SLOTS = ["head", "torso", "legs", "arms", "booster", "weapon_r", "weapon_l"]
const SCHEMA_VERSION: int = 2
const EquipmentPaint = preload("res://scripts/sera_equipment_paint.gd")
const HANGER_LIMIT: int = 999
const BaseMaterials = preload("res://scripts/sera_base_materials.gd")
const ScrapRecovery = preload("res://scripts/sera_scrap_recovery.gd")
const HandRules = preload("res://scripts/sera_hand_equipment_rules.gd")
const PrototypeCatalog = preload("res://scripts/sera_prototype_catalog.gd")
const Affixes = preload("res://scripts/sera_craft_affixes.gd")

var active_slot: int = 0
var active_data: Dictionary = {}
var working_equipment: Dictionary = {}
var unsaved_equipment_paint: Dictionary = {}
var unsaved_combo_slots: Dictionary = {}
var _manual_save_thread: Thread
var _manual_save_busy: bool = false
# Transient route request; never written to profile JSON.
var requested_nexus_target: String = ""

func _ready() -> void:
    _restore_archive()

func select_startup_mode(validation: bool, high_model := false) -> bool:
    if _manual_save_busy:
        return false
    validation_mode = validation
    high_model_mode = high_model and not validation
    PrototypeCatalog.high_models_only = high_model_mode
    _archive_dir = VALIDATION_ARCHIVE_DIR if validation else ARCHIVE_DIR
    active_slot = 0
    active_data = {}
    working_equipment = {}
    unsaved_equipment_paint.clear()
    unsaved_combo_slots.clear()
    requested_nexus_target = ""
    if not _restore_archive():
        return false
    if high_model_mode and active_slot == 0:
        working_equipment = _fit_high_models(_unsaved_gear(PrototypeCatalog.UNSAVED_HIGH_GEAR))
    if validation_mode and active_slot == 0:
        for slot in range(1,SLOT_COUNT + 1):
            if not _read_slot(slot).is_empty():
                return load_data(slot)
        for slot in range(1,SLOT_COUNT + 1):
            if not FileAccess.file_exists(_slot_path(slot)):
                return create_data(slot)
        return false
    return true

# 今のモードの装備 {"equipment", "equipped_crafted"}。ハイモデル版でまだ保存していない間は、通常の装備から作る。
func _gear_of(data: Dictionary) -> Dictionary:
    if not high_model_mode:
        return {"equipment": data.get("equipment", {}), "equipped_crafted": data.get("equipped_crafted", {})}
    var kept: Variant = data.get(HIGH_GEAR)
    if not (kept is Dictionary and kept.get("equipment") is Dictionary):
        kept = data
    var worn: Dictionary = _sanitize_crafted_selection(kept.get("equipped_crafted", {}), data.get("crafted_items", []))
    for slot: String in worn.keys():
        if PrototypeCatalog.is_hidden(str(worn[slot]).get_slice("-", 0)):
            worn.erase(slot)
    return {"equipment": _fit_high_models(_sanitize_equipment(kept.get("equipment", {}))), "equipped_crafted": worn}

func _put_gear(data: Dictionary, gear: Dictionary) -> void:
    if high_model_mode:
        data[HIGH_GEAR] = gear
    else:
        data.merge(gear, true)

func _fit_high_models(gear: Dictionary) -> Dictionary:
    var fitted := PrototypeCatalog.with_high_models(gear)
    # 腕の長刃は、その腕を替えたら持てない
    if fitted["weapon_r"] in HandRules.LONG_BLADE_ARMS.values() and fitted["weapon_r"] != HandRules.arm_blade_choice(fitted):
        fitted["weapon_r"] = PrototypeCatalog.default_rig_set("weapon_r")
    return fitted

# セーブを1つも作っていない間の装備。書くのは sera_equipment.gd。
func _unsaved_gear(path: String) -> Dictionary:
    var file := ConfigFile.new()
    var gear: Dictionary = {}
    if file.load(path) == OK and int(file.get_value("equipment", "schema_version", 1)) >= 2:
        for part: String in EQUIPMENT_SLOTS:
            gear[part] = str(file.get_value("equipment", part, PrototypeCatalog.default_rig_set(part)))
    return _sanitize_equipment(gear)

func _restore_archive() -> bool:
    var err: Error = DirAccess.make_dir_recursive_absolute(
        ProjectSettings.globalize_path(_archive_dir))
    if err != OK:
        push_error("SERA: cannot create save directory (%d)" % err)
        return false
    var index: Dictionary = _read_json(_archive_dir + "/index.json")
    var requested_slot: int = int(index.get("active_slot", 0))
    if _valid_slot(requested_slot):
        var restored: Dictionary = _read_slot(requested_slot)
        if not restored.is_empty():
            active_slot = requested_slot
            active_data = restored
            working_equipment = _gear_of(restored)["equipment"].duplicate(true)
    _share_combos()
    return true

func _valid_slot(slot: int) -> bool:
    return slot >= 1 and slot <= SLOT_COUNT

func _slot_path(slot: int) -> String:
    return "%s/slot_%02d.json" % [_archive_dir, slot]

func _read_json(path: String) -> Dictionary:
    if not FileAccess.file_exists(path):
        return {}
    var file := FileAccess.open(path, FileAccess.READ)
    if file == null:
        return {}
    var parsed: Variant = JSON.parse_string(file.get_as_text())
    return parsed if parsed is Dictionary else {}

func _read_slot(slot: int) -> Dictionary:
    if not _valid_slot(slot):
        return {}
    var data: Dictionary = _read_json(_slot_path(slot))
    var stored_version: int = int(data.get("schema_version", -1))
    if data.is_empty() or stored_version not in [1, SCHEMA_VERSION]:
        return {}
    if int(data.get("slot", -1)) != slot or not (data.get("equipment") is Dictionary):
        return {}
    if not (data.get("training_seconds") is float or data.get("training_seconds") is int):
        return {}
    data["training_seconds"] = maxf(0.0, float(data["training_seconds"]))
    data["equipment"] = _sanitize_equipment(data["equipment"], stored_version == 1)
    data["schema_version"] = SCHEMA_VERSION
    data["equipment_paint"] = EquipmentPaint.sanitize(data.get("equipment_paint", {}))
    data["combo_slots"] = HandRules.clean_combos(data.get("combo_slots", {}))
    # v171 profile compatibility: absent statistics are introduced as zeroes.
    data["play_seconds"] = maxf(float(data["training_seconds"]),
        float(data.get("play_seconds", 0.0)))
    data["training_visited"] = bool(data.get("training_visited",
        float(data["training_seconds"]) > 0.0))
    data["stats"] = _sanitize_stats(data.get("stats", {}))
    # v508 adds an optional inventory without invalidating old profile files.
    data["materials"] = BaseMaterials.sanitize_inventory(
        data.get("materials", {}))
    data["trial_materials_claimed"] = bool(data.get("trial_materials_claimed", false))
    data["scrap_recovery_plans"] = ScrapRecovery.sanitize_plans(data.get("scrap_recovery_plans", {}))
    if validation_mode:
        data["scrap_recovery_targets"] = _sanitize_recovery_targets(data.get("scrap_recovery_targets",{}))
    # Optional v511 crafted inventory: preserve legacy schema v2 and gear.
    data["crafted_items"] = _sanitize_crafted_items(
        data.get("crafted_items", []))
    data["craft_serials"] = _sanitize_craft_serials(
        data.get("craft_serials", {}), data["crafted_items"])
    _hand_over_crafted(data)
    _issue_field_inventory(data)
    data["equipped_crafted"] = _sanitize_crafted_selection(
        data.get("equipped_crafted", {}), data["crafted_items"])
    return data

# 消した機体の製作済みの個体を、役目を継いだ機体の同じ部位の個体にする。追加性能、お気に入り、装備中の印はそのまま。
# 番号は継いだ先の続きを使う。元の型式の番号は craft_serials に残り、二度と使わない。
func _hand_over_crafted(data: Dictionary) -> void:
    var renamed: Dictionary = {}
    for item: Dictionary in data["crafted_items"]:
        var heir := str(PrototypeCatalog.SUCCESSORS.get(item["blueprint"], ""))
        if heir.is_empty():
            continue
        data["craft_serials"][heir] = int(data["craft_serials"].get(heir, 0)) + 1
        var uid := PrototypeCatalog.uid_for(heir, data["craft_serials"][heir])
        renamed[item["uid"]] = uid
        item["uid"] = uid
        item["blueprint"] = heir
    if not renamed.is_empty() and data.get("equipped_crafted") is Dictionary:
        for slot in data["equipped_crafted"]:
            var worn := str(data["equipped_crafted"][slot])
            data["equipped_crafted"][slot] = renamed.get(worn, worn)

func _sanitize_equipment(candidate: Variant, legacy: bool = false) -> Dictionary:
    var clean: Dictionary = {}
    for part in EQUIPMENT_SLOTS:
        var fallback: String = PrototypeCatalog.default_rig_set(part)
        var set_id: String = fallback
        if candidate is Dictionary:
            set_id = str(candidate.get(part, fallback)).strip_edges().to_upper()
        if set_id.length() > 4:
            set_id = fallback
        clean[part] = PrototypeCatalog.live_rig_set(part, set_id)
    # v1 (v191/v192): D=bird; C/FEET C=standard legs.
    # v2 (v193+): C=bird, D=standard legs. Never remap v2 values.
    if legacy and candidate is Dictionary:
        var old_legs: String = str(candidate.get("legs", "A")).strip_edges().to_upper()
        var old_feet: String = str(candidate.get("feet", "A")).strip_edges().to_upper()
        if old_legs == "D":
            clean["legs"] = "C"
        elif old_legs == "C" or old_feet == "C":
            clean["legs"] = "D"
        # Both historical leg sets are retired as well.
        clean["legs"] = PrototypeCatalog.live_rig_set("legs", clean["legs"])
    return clean

func _sanitize_crafted_items(raw: Variant) -> Array:
    var clean: Array = []
    var found: Dictionary = {}
    if not (raw is Array):
        return clean
    for item in raw:
        if not (item is Dictionary):
            continue
        var blueprint: String = str(item.get("blueprint", ""))
        var uid: String = str(item.get("uid", ""))
        if (not validation_mode and PrototypeCatalog.is_validation_exclusive(blueprint)) or not PrototypeCatalog.valid_uid(uid, blueprint) or found.has(uid):
            continue
        found[uid] = true
        var cleaned: Dictionary = {"uid": uid, "blueprint": blueprint,
            "slot": str(PrototypeCatalog.spec(blueprint)["slot"])}
        # Preserve validated new affixes; never randomly change older saves.
        # Legacy items without affixes keep an empty array and their original UID.
        cleaned["affixes"] = Affixes.sanitize(item.get("affixes", []))
        cleaned["favorite"] = bool(item.get("favorite", false))
        cleaned["junk"] = bool(item.get("junk", false)) and not cleaned["favorite"]
        clean.append(cleaned)
    return clean

func _sanitize_craft_serials(raw: Variant, items: Array) -> Dictionary:
    var serials: Dictionary = {}
    for blueprint in PrototypeCatalog.order_for_mode(validation_mode):
        serials[blueprint] = maxi(0, int(raw.get(blueprint, 0))) \
            if raw is Dictionary else 0
    for item in items:
        var bp: String = str(item["blueprint"])
        var uid: String = str(item["uid"])
        serials[bp] = maxi(int(serials[bp]),
            int(uid.substr(bp.length() + 1)))
    return serials

# One field-issued copy per profile (legacy and new). Respect a full
# category without deleting gear; the pending piece is issued on a later load.
# Flag issuance per blueprint, so salvaging an issued item never remints it.
func _issue_field_inventory(data: Dictionary) -> void:
    _issue_inventory(data, PrototypeCatalog.FIELD_ISSUE_D02, "d02_inventory_issued")
    _issue_inventory(data, PrototypeCatalog.FIELD_ISSUE_VESPA, "vespa_inventory_issued")


func _issue_inventory(data: Dictionary, blueprints: Array, key: String) -> void:
    var issued: Dictionary = {}
    var saved: Variant = data.get(key, {})
    var items: Array = data.get("crafted_items", [])
    var serials: Dictionary = _sanitize_craft_serials(
        data.get("craft_serials", {}), items)
    for raw_id in blueprints:
        var id: String = str(raw_id)
        if PrototypeCatalog.is_retired(id):
            continue
        if saved is Dictionary and bool(saved.get(id, false)):
            issued[id] = true
            continue
        if int(serials.get(id, 0)) > 0:
            issued[id] = true
            continue
        var slot: String = str(PrototypeCatalog.spec(id)["slot"])
        var owned_in_slot: int = 0
        for item in items:
            if str(item["slot"]) == slot and not PrototypeCatalog.is_retired(str(item["blueprint"])):
                owned_in_slot += 1
        if owned_in_slot >= HANGER_LIMIT:
            continue
        items.append({"uid": PrototypeCatalog.uid_for(id, 1),
            "blueprint": id, "slot": slot, "affixes": [],
            "favorite": false, "junk": false})
        serials[id] = 1
        issued[id] = true
    data["crafted_items"] = items
    data["craft_serials"] = serials
    data[key] = issued


func _sanitize_crafted_selection(raw: Variant, items: Array) -> Dictionary:
    var selected: Dictionary = {}
    if not (raw is Dictionary):
        return selected
    for slot in EQUIPMENT_SLOTS:
        var uid: String = str(raw.get(slot, ""))
        for item in items:
            if str(item["uid"]) == uid and str(item["slot"]) == slot:
                selected[slot] = uid
                break
    return selected

func _default_stats() -> Dictionary:
    return {
        "target_destroys": 0, "melee_hits": 0, "bash_hits": 0,
        "damage_dealt": 0, "guarded_hits": 0, "received_hits": 0
    }

func _sanitize_stats(raw: Variant) -> Dictionary:
    var stats: Dictionary = _default_stats()
    if raw is Dictionary:
        for key in stats.keys():
            stats[key] = maxi(0, int(raw.get(key, 0)))
    return stats

func _write_json(path: String, data: Dictionary) -> bool:
    var temp: String = path + ".tmp"
    var file := FileAccess.open(temp, FileAccess.WRITE)
    if file == null:
        push_warning("SERA: save write failed: " + path)
        return false
    # Compact JSON preserves the same schema and atomic replacement, with
    # less formatting allocation and write volume for large hangars.
    file.store_string(JSON.stringify(data) + "\n")
    file.flush()
    var write_error: Error = file.get_error()
    file.close()
    if write_error != OK:
        push_warning("SERA: incomplete save write (%d): %s" % [write_error,path])
        return false
    var result: Error = DirAccess.rename_absolute(
        ProjectSettings.globalize_path(temp), ProjectSettings.globalize_path(path))
    if result != OK:
        push_warning("SERA: save replace failed (%d): %s" % [result, path])
        return false
    return true

func _write_index(slot: int) -> bool:
    return _write_json(_archive_dir + "/index.json", {"active_slot": slot})

func _timestamp() -> String:
    return Time.get_datetime_string_from_system(false, true)

func _new_document(slot: int) -> Dictionary:
    var now: String = _timestamp()
    var gear: Dictionary = {}
    for part in EQUIPMENT_SLOTS:
        gear[part] = PrototypeCatalog.default_rig_set(part)
    var document: Dictionary = {
        "schema_version": SCHEMA_VERSION, "slot": slot,
        "created_at": now, "updated_at": now, "training_seconds": 0.0,
        "last_location": "NEXUS", "tutorial_completed": false,
        "training_visited": false, "play_seconds": 0.0,
        "stats": _default_stats(), "equipment": gear,
        "materials": BaseMaterials.starter_inventory(),
        "trial_materials_claimed": false,
        "crafted_items": [], "craft_serials": {},
        "equipped_crafted": {}, "equipment_paint": {}, "combo_slots": {}
    }
    _issue_field_inventory(document)
    if validation_mode:
        document["validation"] = ValidationEconomy.initial_state()
        document["scrap_recovery_targets"] = {"bittaran":{"family":"scrap","gear":""}}
    return document

func get_slot(slot: int) -> Dictionary:
    return _read_slot(slot).duplicate(true)

func get_active_data() -> Dictionary:
    return active_data.duplicate(true)

func get_equipment_paint() -> Dictionary:
    return EquipmentPaint.sanitize(unsaved_equipment_paint if active_slot == 0 else active_data.get("equipment_paint", {}))

func set_equipment_paint(key: String, edit: Dictionary) -> bool:
    return set_equipment_paints({key: edit})

## まとめて変える {キー: 設定}。空の設定は消す。1つでも入れられなければ、何も変えない。
func set_equipment_paints(edits: Dictionary) -> bool:
    if _manual_save_busy:
        return false
    var current: Dictionary = get_equipment_paint()
    var clean: Dictionary = EquipmentPaint.sanitize(edits)
    for key: String in edits:
        if edits[key].is_empty():
            current.erase(key)
        elif not clean.has(key) or (not current.has(key) and current.size() >= 4096):
            return false
        else:
            current[key] = clean[key]
    if active_slot == 0:
        unsaved_equipment_paint = current
    else:
        active_data["equipment_paint"] = current
    return true

## 武器種ごとに選んだコンボセット。塗装と同じく、画面の「セーブ」で書き込む。
func get_combo_slots() -> Dictionary:
    return HandRules.clean_combos(unsaved_combo_slots if active_slot == 0 else active_data.get("combo_slots", {}))

func set_combo_slot(group: String, chosen: String) -> bool:
    if _manual_save_busy or chosen not in HandRules.COMBO_SETS.get(group, []):
        return false
    var current := get_combo_slots()
    current[group] = chosen
    if active_slot == 0:
        unsaved_combo_slots = current
    else:
        active_data["combo_slots"] = current
    _share_combos()
    return true

# 戦闘と展示が読む値へ写す
func _share_combos() -> void:
    HandRules.combo_slots = get_combo_slots()

func get_working_equipment() -> Dictionary:
    return working_equipment.duplicate(true)

func get_material_inventory() -> Dictionary:
    # A missing legacy field is treated as an empty bag, never free supplies.
    return BaseMaterials.sanitize_inventory(active_data.get("materials", {}))


func claim_trial_materials() -> bool:
    if validation_mode or _manual_save_busy:
        return false
    # Optional, explicit one-time test stock for exercising refinement UI.
    # Separate from real boss drops, and never repeated within this profile.
    if not _valid_slot(active_slot) or active_data.is_empty() or (
            bool(active_data.get("trial_materials_claimed", false))):
        return false
    var stock: Dictionary = get_material_inventory()
    for material_id in BaseMaterials.all_ids():
        if int(stock[material_id]) > 2147483641:
            return false
        stock[material_id] = int(stock[material_id]) + 6
    var updated: Dictionary = active_data.duplicate(true)
    updated["materials"] = stock
    updated["trial_materials_claimed"] = true
    updated["updated_at"] = _timestamp()
    if not _write_json(_slot_path(active_slot), updated):
        return false
    active_data = updated
    return true

func can_convert_material(family: String, rank: int,
        direction: int, batches: int = 1) -> bool:
    if active_slot <= 0:
        return false
    var conversion: Dictionary = BaseMaterials.convert(
        get_material_inventory(), family, rank, direction, batches)
    return bool(conversion.get("ok", false))

func convert_material(family: String, rank: int,
        direction: int, batches: int = 1) -> bool:
    if _manual_save_busy:
        return false
    # Atomic transaction: reject an empty slot, invalid recipe, shortage or
    # failed file write without mutating in-memory resources. Save first.
    if not _valid_slot(active_slot) or active_data.is_empty():
        return false
    var conversion: Dictionary = BaseMaterials.convert(
        get_material_inventory(), family, rank, direction, batches)
    if not bool(conversion.get("ok", false)):
        return false
    var updated: Dictionary = active_data.duplicate(true)
    updated["materials"] = conversion["inventory"]
    updated["updated_at"] = _timestamp()
    if not _write_json(_slot_path(active_slot), updated):
        return false
    active_data = updated
    return true

func get_scrap_recovery_plan(boss: String) -> Array:
    var plans: Dictionary = ScrapRecovery.sanitize_plans(active_data.get("scrap_recovery_plans", {}))
    return plans.get(boss, []).duplicate()

func set_scrap_recovery_plan(boss: String, plan: Array, goal: String = "", gear: String = "") -> bool:
    if _manual_save_busy or not _valid_slot(active_slot) or active_data.is_empty():
        return false
    if not ScrapRecovery.BOSSES.has(boss) or ScrapRecovery.sanitize_plan(plan) != plan:
        return false
    var updated: Dictionary = active_data.duplicate(true)
    var plans: Dictionary = ScrapRecovery.sanitize_plans(updated.get("scrap_recovery_plans", {}))
    plans[boss] = plan.duplicate()
    updated["scrap_recovery_plans"] = plans
    if validation_mode and ScrapRecovery.GOALS.has(goal):
        var targets: Dictionary = _sanitize_recovery_targets(updated.get("scrap_recovery_targets",{}))
        targets[boss] = {"family":goal,"gear":gear if ValidationEconomy.GEAR.has(gear) and not PrototypeCatalog.is_retired(gear) else ""}
        updated["scrap_recovery_targets"] = targets
    updated["updated_at"] = _timestamp()
    if not _write_json(_slot_path(active_slot), updated):
        return false
    active_data = updated
    return true

func _sanitize_recovery_targets(raw: Variant) -> Dictionary:
    var targets: Dictionary = {}
    if raw is Dictionary:
        for boss in ScrapRecovery.BOSSES:
            var entry: Variant = raw.get(boss,{})
            if entry is Dictionary and ScrapRecovery.GOALS.has(entry.get("family","")):
                var gear: String = str(entry.get("gear",""))
                targets[boss] = {"family":entry["family"],"gear":gear if ValidationEconomy.GEAR.has(gear) and not PrototypeCatalog.is_retired(gear) else ""}
    return targets

func get_scrap_recovery_target(boss: String) -> Dictionary:
    if not validation_mode:
        return {}
    return _sanitize_recovery_targets(active_data.get("scrap_recovery_targets",{})).get(boss,{})

func preview_saved_recovery(boss: String) -> Dictionary:
    var target: Dictionary = get_scrap_recovery_target(boss)
    if target.is_empty():
        return {"family":"scrap","count":preview_boss_scrap(int(ValidationEconomy.BASE_REWARD[0]),boss)-int(ValidationEconomy.BASE_REWARD[0]),"version":1}
    return ScrapRecovery.targeted_preview(boss,str(target["family"]),get_scrap_recovery_plan(boss))

func preview_boss_scrap(base_amount: int, boss: String) -> int:
    return ScrapRecovery.preview_scrap(base_amount, boss, get_scrap_recovery_plan(boss))

func award_materials(rewards: Dictionary) -> bool:
    if _manual_save_busy:
        return false
    # Explicit future boss-reward integration point; does not mint rewards
    # on a timer, at boot or from tapping equipment. Quality IDs are fixed.
    if not _valid_slot(active_slot) or active_data.is_empty() or rewards.is_empty():
        return false
    var inventory: Dictionary = get_material_inventory()
    for raw_id in rewards.keys():
        var material_id: String = str(raw_id)
        var amount: Variant = rewards[raw_id]
        if not BaseMaterials.MATERIAL_NAMES.has(material_id) or (
                not (amount is int)) or amount <= 0:
            return false
        if int(inventory[material_id]) > 2147483647 - int(amount):
            return false
        inventory[material_id] = int(inventory[material_id]) + int(amount)
    var updated: Dictionary = active_data.duplicate(true)
    updated["materials"] = inventory
    updated["updated_at"] = _timestamp()
    if not _write_json(_slot_path(active_slot), updated):
        return false
    active_data = updated
    return true

func get_owned_prototypes(slot: String = "") -> Array:
    # Documents are sanitized when loaded and on every transaction; each
    # item returned to a caller is still a defensive deep copy.
    var all_items: Array = active_data.get("crafted_items", [])
    if slot.is_empty():
        return all_items.duplicate(true)
    var result: Array = []
    for item in all_items:
        if str(item["slot"]) == slot:
            result.append(item.duplicate(true))
    return result

func get_visible_owned_prototypes(slot: String = "") -> Array:
    return get_owned_prototypes(slot).filter(func(item: Dictionary) -> bool:
        var blueprint := str(item.get("blueprint", ""))
        return not PrototypeCatalog.is_retired(blueprint) and not PrototypeCatalog.is_hidden(blueprint))

func set_prototype_mark(uid: String, mark: String, enabled: bool) -> bool:
    if _manual_save_busy:
        return false
    # Per-instance, per-save marks. Favorite and junk are mutually exclusive;
    # a failed disk commit must never alter the in-memory inventory.
    if not _valid_slot(active_slot) or active_data.is_empty() or (
            mark not in ["favorite", "junk"]):
        return false
    var items: Array = get_owned_prototypes()
    var found: bool = false
    for item in items:
        if str(item["uid"]) != uid:
            continue
        item[mark] = enabled
        if enabled:
            item["junk" if mark == "favorite" else "favorite"] = false
        found = true
        break
    if not found:
        return false
    var updated: Dictionary = active_data.duplicate(true)
    updated["crafted_items"] = items
    updated["updated_at"] = _timestamp()
    if not _write_json(_slot_path(active_slot), updated):
        return false
    active_data = updated
    return true

func warehouse_discard_candidates(slot: String, junk_only: bool = false) -> Dictionary:
    if not _valid_slot(active_slot) or active_data.is_empty() or (
            not slot.is_empty() and not EQUIPMENT_SLOTS.has(slot)):
        return {}
    # 通常とハイモデル版の、どちらかで装備中の個体は捨てさせない
    var equipped_ids: Array = active_data.get("equipped_crafted", {}).values()
    var high_gear: Variant = active_data.get(HIGH_GEAR)
    if high_gear is Dictionary and high_gear.get("equipped_crafted") is Dictionary:
        equipped_ids.append_array(high_gear["equipped_crafted"].values())
    var candidates: Dictionary = {}
    for item in active_data.get("crafted_items", []):
        var uid: String = str(item.get("uid", ""))
        if not uid.is_empty() and not PrototypeCatalog.is_retired(str(item.get("blueprint", ""))) and (
                not PrototypeCatalog.is_hidden(str(item.get("blueprint", "")))) and (
                slot.is_empty() or str(item.get("slot", "")) == slot) and (
                not junk_only or bool(item.get("junk", false))) and (
                not bool(item.get("favorite", false)) and not equipped_ids.has(uid)):
            candidates[uid] = true
    return candidates

func count_junk_prototypes(slot: String = "") -> int:
    return warehouse_discard_candidates(slot, true).size()

func delete_junk_prototypes(slot: String = "") -> int:
    return delete_warehouse_prototypes(slot,
        warehouse_discard_candidates(slot, true), active_slot, true)

func delete_warehouse_prototypes(slot: String, confirmed: Dictionary,
        expected_save_slot: int, junk_only: bool = false) -> int:
    if _manual_save_busy or active_slot != expected_save_slot or confirmed.is_empty():
        return 0
    var eligible := warehouse_discard_candidates(slot, junk_only)
    var items: Array = get_owned_prototypes()
    var kept: Array = []
    var deleted: int = 0
    for item in items:
        var uid: String = str(item["uid"])
        if confirmed.has(uid) and eligible.has(uid):
            deleted += 1
        else:
            kept.append(item)
    if deleted == 0:
        return 0
    var updated: Dictionary = active_data.duplicate(true)
    updated["crafted_items"] = kept
    updated["updated_at"] = _timestamp()
    # craft_serials must NOT reset: deleted identities cannot be minted again.
    if not _write_json(_slot_path(active_slot), updated):
        return 0
    active_data = updated
    return deleted

func get_equipped_prototype(slot: String) -> String:
    if not EQUIPMENT_SLOTS.has(slot):
        return ""
    var chosen: Dictionary = _sanitize_crafted_selection(
        _gear_of(active_data)["equipped_crafted"], get_owned_prototypes())
    var uid: String = str(chosen.get(slot, ""))
    # Keep retired UID links and their affixes in the archived document, but
    # never expose them as the equipped item on the replacement rig model.
    if uid.is_empty() or PrototypeCatalog.is_retired(uid.get_slice("-", 0)):
        return ""
    var set_id: String = str(PrototypeCatalog.spec(uid.get_slice("-", 0)).get("rig_set", ""))
    return uid if HandRules.can_equip(working_equipment, slot, set_id) else ""

func craft_prototype(blueprint: String) -> String:
    if _manual_save_busy:
        return ""
    # v511 is a testing-only, clearly marked no-material-cost craft. This
    # never grants materials or invents permanent economic recipes.
    if not _valid_slot(active_slot) or active_data.is_empty() or (
            not PrototypeCatalog.valid(blueprint) or PrototypeCatalog.is_retired(blueprint)):
        return ""
    if PrototypeCatalog.FIELD_ISSUE_D02.has(blueprint) or (
            PrototypeCatalog.OWNED_ONLY.has(blueprint)):
        return ""
    if not validation_mode and PrototypeCatalog.is_validation_exclusive(blueprint):
        return ""
    var paid_stock: Dictionary = {}
    var paid_state: Dictionary = {}
    if validation_mode:
        var recipe: Dictionary = ValidationEconomy.gear_recipe(blueprint)
        if recipe.is_empty() or not can_validation_craft(blueprint):
            return ""
        paid_stock = get_material_inventory()
        for material_id in recipe["materials"]:
            paid_stock[material_id] -= int(recipe["materials"][material_id])
        paid_state = get_validation_state()
        paid_state["ep"] = float(paid_state["ep"]) - float(recipe["ep"])
        var special: Dictionary = ValidationEconomy.special_inventory(paid_state.get("special",{}))
        for id in recipe["special"]:
            special[id] -= int(recipe["special"][id])
        paid_state["special"] = special
    var items: Array = get_owned_prototypes()
    var slot_name: String = str(PrototypeCatalog.spec(blueprint)["slot"])
    var hanger_count: int = 0
    for item in items:
        if str(item.get("slot", "")) == slot_name and not PrototypeCatalog.is_retired(str(item["blueprint"])):
            hanger_count += 1
    if hanger_count >= HANGER_LIMIT:
        return ""  # No UID / affixes minted when the category is full.
    var serials: Dictionary = _sanitize_craft_serials(
        active_data.get("craft_serials", {}), items)
    var number: int = int(serials.get(blueprint, 0)) + 1
    var uid: String = PrototypeCatalog.uid_for(blueprint, number)
    if uid.is_empty():
        return ""
    for item in items:
        if str(item["uid"]) == uid:
            return ""
    var rolled_affixes: Array = Affixes.roll_five()
    if not Affixes.valid(rolled_affixes):
        return ""
    items.append({"uid": uid, "blueprint": blueprint,
        "slot": slot_name, "affixes": rolled_affixes})
    serials[blueprint] = number
    var updated: Dictionary = active_data.duplicate(true)
    updated["crafted_items"] = items
    updated["craft_serials"] = serials
    if validation_mode:
        updated["materials"] = paid_stock
        updated["validation"] = paid_state
    updated["updated_at"] = _timestamp()
    if not _write_json(_slot_path(active_slot), updated):
        return ""
    active_data = updated
    return uid

func equip_prototype(slot: String, uid: String) -> bool:
    if _manual_save_busy:
        return false
    if not _valid_slot(active_slot) or active_data.is_empty() or (
            not EQUIPMENT_SLOTS.has(slot)):
        return false
    var owned: Array = get_owned_prototypes(slot)
    if not owned.any(func(item: Dictionary) -> bool:
            return str(item["uid"]) == uid):
        return false
    var blueprint: String = uid.get_slice("-", 0)
    if PrototypeCatalog.is_retired(blueprint):
        return false
    var rig_set: String = str(PrototypeCatalog.spec(blueprint).get("rig_set", "A"))
    if not HandRules.can_equip(working_equipment, slot, rig_set):
        return false
    var updated: Dictionary = active_data.duplicate(true)
    var now: Dictionary = _gear_of(updated)
    var equipped: Dictionary = _sanitize_crafted_selection(
        now["equipped_crafted"], get_owned_prototypes())
    equipped[slot] = uid
    # Persist the rig set independently of the owned item's UID.
    var gear: Dictionary = _sanitize_equipment(now["equipment"])
    gear[slot] = rig_set
    _put_gear(updated, {"equipment": gear, "equipped_crafted": equipped})
    updated["updated_at"] = _timestamp()
    if not _write_json(_slot_path(active_slot), updated):
        return false
    active_data = updated
    working_equipment[slot] = rig_set
    return true

func clear_equipped_prototype(slot: String) -> bool:
    if _manual_save_busy:
        return false
    if not _valid_slot(active_slot) or active_data.is_empty() or (
            not EQUIPMENT_SLOTS.has(slot)):
        return false
    var updated: Dictionary = active_data.duplicate(true)
    var gear: Dictionary = _gear_of(updated)
    var equipped: Dictionary = _sanitize_crafted_selection(
        gear["equipped_crafted"], get_owned_prototypes())
    equipped.erase(slot)
    gear["equipped_crafted"] = equipped
    _put_gear(updated, gear)
    updated["updated_at"] = _timestamp()
    if not _write_json(_slot_path(active_slot), updated):
        return false
    active_data = updated
    return true

func get_active_stats() -> Dictionary:
    return _sanitize_stats(active_data.get("stats", {}))

func record_game_time(delta: float) -> void:
    if active_slot == 0 or delta <= 0.0:
        return
    active_data["play_seconds"] = float(active_data.get("play_seconds", 0.0)) + delta

func mark_location(location: String) -> void:
    if active_slot > 0 and location in ["BASE", "NEXUS", "TRAINING"]:
        active_data["last_location"] = location

func record_target_hit(kind: String, damage: int, destroyed: bool) -> void:
    if active_slot == 0 or not (kind == "melee" or kind == "bash"):
        return
    var stats: Dictionary = get_active_stats()
    if kind == "melee":
        stats["melee_hits"] += 1
    else:
        stats["bash_hits"] += 1
    stats["damage_dealt"] += maxi(0, damage)
    if destroyed:
        stats["target_destroys"] += 1
    active_data["stats"] = stats

func record_defensive_impact(guarded: bool) -> void:
    if active_slot == 0:
        return
    var stats: Dictionary = get_active_stats()
    if guarded:
        stats["guarded_hits"] += 1
    else:
        stats["received_hits"] += 1
    active_data["stats"] = stats

func update_working_equipment(part: String, set_id: String) -> void:
    if EQUIPMENT_SLOTS.has(part):
        working_equipment[part] = PrototypeCatalog.live_rig_set(part, set_id)

func record_training_time(delta: float) -> void:
    if active_slot == 0 or delta <= 0.0:
        return
    active_data["training_seconds"] = float(active_data.get("training_seconds", 0.0)) + delta
    active_data["last_location"] = "TRAINING"
    active_data["training_visited"] = true

func create_data(slot: int) -> bool:
    if _manual_save_busy:
        return false
    if not _valid_slot(slot):
        return false
    var fresh: Dictionary = _new_document(slot)
    if not _write_json(_slot_path(slot), fresh):
        return false
    if not _write_index(slot):
        return false
    active_slot = slot
    active_data = fresh
    unsaved_equipment_paint.clear()
    unsaved_combo_slots.clear()
    _share_combos()
    working_equipment = _gear_of(fresh)["equipment"].duplicate(true)
    return true

func _prepare_manual_save(slot: int, equipment: Dictionary) -> Dictionary:
    var current: Dictionary = active_data.duplicate(true)
    if current.is_empty():
        current = _new_document(slot)
        if high_model_mode:
            # ハイモデル版ではじめてセーブを作っても、通常モードで選んでいた装備を残す
            current["equipment"] = _unsaved_gear(PrototypeCatalog.UNSAVED_GEAR)
    var destination: Dictionary = _read_slot(slot)
    if not destination.is_empty():
        current["created_at"] = destination["created_at"]
    current["schema_version"] = SCHEMA_VERSION
    current["slot"] = slot
    current["updated_at"] = _timestamp()
    current["equipment_paint"] = get_equipment_paint()
    current["combo_slots"] = get_combo_slots()
    current["materials"] = BaseMaterials.sanitize_inventory(
        current.get("materials", {}))
    current["crafted_items"] = _sanitize_crafted_items(
        current.get("crafted_items", []))
    current["craft_serials"] = _sanitize_craft_serials(
        current.get("craft_serials", {}), current["crafted_items"])
    _issue_field_inventory(current)
    current["equipped_crafted"] = _sanitize_crafted_selection(
        current.get("equipped_crafted", {}), current["crafted_items"])
    var worn: Dictionary = _gear_of(current)["equipped_crafted"]
    var gear: Dictionary = _sanitize_equipment(equipment)
    _put_gear(current, {"equipment": _fit_high_models(gear) if high_model_mode else gear, "equipped_crafted": worn})
    return current

func _write_manual_save(slot: int, current: Dictionary) -> bool:
    # Only detached JSON data and FileAccess/DirAccess on the worker.
    return _write_json(_slot_path(slot),current) and _write_index(slot)

func _commit_manual_save(slot: int, current: Dictionary) -> void:
    active_slot = slot
    active_data = current
    unsaved_equipment_paint.clear()
    unsaved_combo_slots.clear()
    _share_combos()
    working_equipment = _gear_of(current)["equipment"].duplicate(true)

func save_data(slot: int, equipment: Dictionary) -> bool:
    if _manual_save_busy or not _valid_slot(slot):
        return false
    var current := _prepare_manual_save(slot,equipment)
    if not _write_manual_save(slot,current):
        return false
    _commit_manual_save(slot,current)
    return true

func save_data_async(slot: int, equipment: Dictionary) -> bool:
    if _manual_save_busy or not _valid_slot(slot):
        return false
    _manual_save_busy = true
    var current := _prepare_manual_save(slot,equipment)
    var start_play: float = float(active_data.get("play_seconds",0.0))
    _manual_save_thread = Thread.new()
    var error: Error = _manual_save_thread.start(_write_manual_save.bind(slot,current))
    var success: bool
    if error == OK:
        while _manual_save_thread.is_alive():
            await get_tree().process_frame
        success = bool(_manual_save_thread.wait_to_finish())
    else:
        success = _write_manual_save(slot,current)
    _manual_save_thread = null
    if success:
        # Preserve play time accumulated on the main thread while disk I/O
        # was running; the on-disk snapshot still represents the SAVE tap.
        current["play_seconds"] = float(current.get("play_seconds",0.0)) + maxf(0.0,float(active_data.get("play_seconds",0.0))-start_play)
        _commit_manual_save(slot,current)
    _manual_save_busy = false
    return success

func _exit_tree() -> void:
    if _manual_save_thread != null and _manual_save_thread.is_started():
        _manual_save_thread.wait_to_finish()
    _manual_save_thread = null

func load_data(slot: int) -> bool:
    if _manual_save_busy:
        return false
    var stored: Dictionary = _read_slot(slot)
    if stored.is_empty() or not _write_index(slot):
        return false
    active_slot = slot
    active_data = stored
    unsaved_equipment_paint.clear()
    unsaved_combo_slots.clear()
    _share_combos()
    working_equipment = _gear_of(stored)["equipment"].duplicate(true)
    return true

func delete_data(slot: int) -> bool:
    if _manual_save_busy:
        return false
    if not _valid_slot(slot) or _read_slot(slot).is_empty():
        return false
    var err: Error = DirAccess.remove_absolute(
        ProjectSettings.globalize_path(_slot_path(slot)))
    if err != OK:
        return false
    if slot == active_slot:
        active_slot = 0
        active_data = {}
        working_equipment = _fit_high_models(_unsaved_gear(PrototypeCatalog.UNSAVED_HIGH_GEAR)) if high_model_mode else {}
        unsaved_equipment_paint.clear()
        unsaved_combo_slots.clear()
        _share_combos()
        _write_index(0)
    return true

# Validation mode uses the same atomic JSON transaction as ordinary crafting.
func get_validation_state() -> Dictionary:
    if not validation_mode:
        return {}
    var state: Variant = active_data.get("validation", {})
    if state is Dictionary and int(state.get("version",0)) == 8:
        return state.duplicate(true)
    return ValidationEconomy.initial_state()

func can_validation_craft(blueprint: String) -> bool:
    if not validation_mode or not _valid_slot(active_slot) or active_data.is_empty() or (
            PrototypeCatalog.is_retired(blueprint)):
        return false
    var recipe: Dictionary = ValidationEconomy.gear_recipe(blueprint)
    if recipe.is_empty() or not BaseMaterials.meets_requirements(get_material_inventory(),recipe["materials"]) or float(get_validation_state().get("ep",0.0)) < float(recipe["ep"]):
        return false
    var special: Dictionary = get_validation_special_inventory()
    for id in recipe["special"]:
        if int(special.get(id,0)) < int(recipe["special"][id]):
            return false
    return true

func get_validation_special_inventory() -> Dictionary:
    return ValidationEconomy.special_inventory(get_validation_state().get("special",{})) if validation_mode else {}

func validation_special_text() -> String:
    if not validation_mode:
        return ""
    var inventory: Dictionary = get_validation_special_inventory()
    var lines: PackedStringArray = ["ボス固有素材"]
    for id in ValidationEconomy.SPECIAL_NAMES:
        lines.append("%s  ×%d" % [ValidationEconomy.SPECIAL_NAMES[id],int(inventory[id])])
    return "\n".join(lines)

func validation_craft_text(blueprint: String) -> String:
    var recipe: Dictionary = ValidationEconomy.gear_recipe(blueprint)
    if recipe.is_empty():
        return "レシピ未設定"
    var stock: Dictionary = get_material_inventory()
    var lines: PackedStringArray = ["検証モード V8 / 必要素材"]
    for material_id in recipe["materials"]:
        lines.append("%s  %d / %d" % [BaseMaterials.display_name(material_id),int(stock.get(material_id,0)),int(recipe["materials"][material_id])])
    var special: Dictionary = get_validation_special_inventory()
    for id in recipe["special"]:
        lines.append("%s  %d / %d" % [ValidationEconomy.SPECIAL_NAMES[id],int(special.get(id,0)),int(recipe["special"][id])])
    lines.append("EP  %.2f / %d" % [float(get_validation_state().get("ep",0.0)),int(recipe["ep"])])
    return "\n".join(lines)

# Prepare one immutable economic result per victory. A retry never rolls or
# calculates a second reward after a successful commit.
func prepare_validation_victory(broken: Array) -> Dictionary:
    if not validation_mode or not _valid_slot(active_slot) or active_data.is_empty():
        return {}
    var state: Dictionary = get_validation_state()
    var result: Dictionary = ValidationEconomy.settle_starter(state,broken,preview_saved_recovery("bittaran"))
    if result.is_empty():
        return {}
    result["slot"] = active_slot
    result["previous_wins"] = int(state.get("wins",0))
    return result

func commit_validation_victory(result: Dictionary) -> bool:
    if not validation_mode or _manual_save_busy or not _valid_slot(active_slot) or active_data.is_empty() or result.is_empty():
        return false
    if int(result.get("slot",0)) != active_slot:
        return false
    var state: Dictionary = get_validation_state()
    if int(state.get("wins",0)) != int(result.get("previous_wins",-1)):
        return false
    var stock: Dictionary = get_material_inventory()
    for material_id in result["materials"]:
        var count: int = int(result["materials"][material_id])
        if count < 0 or int(stock.get(material_id,0)) > 2147483647 - count:
            return false
        stock[material_id] = int(stock.get(material_id,0)) + count
    var updated: Dictionary = active_data.duplicate(true)
    updated["materials"] = stock
    updated["validation"] = result["state"].duplicate(true)
    updated["updated_at"] = _timestamp()
    if not _write_json(_slot_path(active_slot),updated):
        return false
    active_data = updated
    return true

func record_validation_victory(broken: Array) -> bool:
    return commit_validation_victory(prepare_validation_victory(broken))

func _commit_validation(state: Dictionary, stock: Dictionary) -> bool:
    if not validation_mode or _manual_save_busy or not _valid_slot(active_slot) or active_data.is_empty():
        return false
    var updated: Dictionary = active_data.duplicate(true)
    updated["validation"] = state
    updated["materials"] = stock
    updated["updated_at"] = _timestamp()
    if not _write_json(_slot_path(active_slot),updated):
        return false
    active_data = updated
    return true

func _validation_can_pay(recipe: Dictionary, state: Dictionary, stock: Dictionary) -> bool:
    return not recipe.is_empty() and BaseMaterials.meets_requirements(stock,recipe["materials"]) and float(state.get("ep",0.0)) >= float(recipe["ep"])

func _validation_pay(recipe: Dictionary, state: Dictionary, stock: Dictionary) -> void:
    for id in recipe["materials"]:
        stock[id] = int(stock[id]) - int(recipe["materials"][id])
    state["ep"] = float(state["ep"]) - float(recipe["ep"])

func validation_expand() -> bool:
    var state: Dictionary = get_validation_state()
    var stock: Dictionary = get_material_inventory()
    var side: int = int(state.get("side",10)) + 2
    var recipe: Dictionary = ValidationEconomy.expansion_recipe(side)
    if not _validation_can_pay(recipe,state,stock):
        return false
    _validation_pay(recipe,state,stock)
    state["side"] = side
    return _commit_validation(state,stock)

func validation_activate_profile(side: int) -> bool:
    var state: Dictionary = get_validation_state()
    if not ValidationEconomy.LAYOUTS.has(side) or side > int(state.get("side",10)):
        return false
    var stock: Dictionary = get_material_inventory()
    var owned: Dictionary = state.get("owned",{}).duplicate(true)
    var recipe: Dictionary = ValidationEconomy.layout_missing_cost(side,owned)
    if not _validation_can_pay(recipe,state,stock):
        return false
    _validation_pay(recipe,state,stock)
    for code in recipe["counts"]:
        owned[code] = int(owned.get(code,0)) + int(recipe["counts"][code])
    state["owned"] = owned
    state["profile"] = side
    state["allocation"] = ValidationEconomy.LAYOUTS[side]["allocation"].duplicate()
    var selected: Array = []
    for code in state.get("support",[]):
        if ValidationEconomy.LAYOUTS[side]["support"].has(code):
            selected.append(code)
    state["support"] = selected
    if not bool(state.get("pending",false)):
        state["ep"] = minf(float(state["ep"]),ValidationEconomy.storage_capacity(state))
    return _commit_validation(state,stock)

func validation_set_allocation(quotas: Array) -> bool:
    var state: Dictionary = get_validation_state()
    if not ValidationEconomy.valid_allocation(state,quotas):
        return false
    state["allocation"] = quotas.duplicate()
    return _commit_validation(state,get_material_inventory())

func validation_set_support(selected: Array) -> bool:
    var state: Dictionary = get_validation_state()
    var allowed: Array = ValidationEconomy.active_profile(state)["support"]
    var unique: Array = []
    for code in selected:
        if not allowed.has(code) or unique.has(code):
            return false
        unique.append(code)
    if unique.size() > ValidationEconomy.SUPPORT_LIMIT:
        return false
    state["support"] = unique
    return _commit_validation(state,get_material_inventory())

func validation_finish_settlement() -> bool:
    var state: Dictionary = get_validation_state()
    if state.is_empty():
        return false
    state["ep"] = minf(float(state.get("ep",0.0)),ValidationEconomy.storage_capacity(state))
    state["pending"] = false
    return _commit_validation(state,get_material_inventory())

func validation_begin_sortie() -> Array:
    if not validation_mode:
        return []
    var state: Dictionary = get_validation_state()
    state["ep"] = minf(float(state.get("ep",0.0)),ValidationEconomy.storage_capacity(state))
    state["pending"] = false
    var support: Array = []
    var allowed: Array = ValidationEconomy.active_profile(state)["support"]
    for code in state.get("support",[]):
        if allowed.has(code) and not support.has(code) and support.size() < ValidationEconomy.SUPPORT_LIMIT:
            var cost: int = int(ValidationEconomy.SUPPORT_EP[code])
            if float(state["ep"]) >= cost:
                state["ep"] = float(state["ep"]) - cost
                support.append(code)
    if not _commit_validation(state,get_material_inventory()):
        return []
    return support
