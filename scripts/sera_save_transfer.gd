extends RefCounted
## セーブ(通常・検証のどちらか)を1つのJSONで書き出し、空の所へだけ戻す。アプリを替える時は sera_move.gd

const FORMAT := "sera-save-backup-v1"
const MAX_BYTES := 4 * 1024 * 1024
const FILES := ["index.json", "slot_01.json", "slot_02.json", "slot_03.json"]

static func make_backup(source: String, validation: bool) -> String:
    var documents := {}
    for name: String in FILES:
        var path := source.path_join(name)
        if not FileAccess.file_exists(path):
            continue
        var handle := FileAccess.open(path, FileAccess.READ)
        if handle == null or handle.get_length() > MAX_BYTES:
            return ""
        documents[name] = JSON.parse_string(handle.get_as_text())
    if not documents.has("index.json"):
        documents["index.json"] = { "active_slot": 0 }
    var payload := JSON.stringify({ "format": FORMAT, "validation": validation, "files": documents })
    return payload if not decode_backup(payload).is_empty() else ""

static func decode_backup(payload: String) -> Dictionary:
    if payload.is_empty() or payload.to_utf8_buffer().size() > MAX_BYTES:
        return {}
    var parsed: Variant = JSON.parse_string(payload)
    if not parsed is Dictionary or parsed.get("format") != FORMAT:
        return {}
    if not parsed.get("validation") is bool or not parsed.get("files") is Dictionary:
        return {}
    var files: Dictionary = parsed["files"]
    if files.size() < 2 or files.size() > FILES.size():
        return {}
    for name: Variant in files.keys():
        if name not in FILES or not files[name] is Dictionary:
            return {}
    if not files.has("index.json"):
        return {}
    var active: Variant = files["index.json"].get("active_slot")
    if not active is float and not active is int:
        return {}
    if active < 0 or active > 3 or active != int(active):
        return {}
    if int(active) != 0 and not files.has(FILES[int(active)]):
        return {}
    for i in range(1, FILES.size()):
        if not files.has(FILES[i]):
            continue
        var slot: Dictionary = files[FILES[i]]
        var version: Variant = slot.get("schema_version")
        if slot.get("slot") != i or (version != 1 and version != 2):
            return {}
        if not slot.get("equipment") is Dictionary:
            return {}
        var seconds: Variant = slot.get("training_seconds")
        if not seconds is float and not seconds is int:
            return {}
    return parsed

static func restore_new(backup: Dictionary, target: String) -> Error:
    var checked := decode_backup(JSON.stringify(backup))
    if checked.is_empty():
        return ERR_INVALID_DATA
    var target_abs := ProjectSettings.globalize_path(target)
    var old := DirAccess.open(target_abs)
    if old != null:
        old.include_hidden = true
        if not old.get_files().is_empty() or not old.get_directories().is_empty():
            return ERR_ALREADY_EXISTS
    var stage := target_abs + ".migration-" + Crypto.new().generate_random_bytes(8).hex_encode()
    var err := DirAccess.make_dir_absolute(stage)
    if err != OK:
        return err
    var files: Dictionary = checked["files"]
    for name: String in files:
        var f := FileAccess.open(stage.path_join(name), FileAccess.WRITE)
        if f == null:
            err = FileAccess.get_open_error()
            break
        f.store_string(JSON.stringify(files[name]))
        f.flush()
        err = f.get_error()
        f.close()
        if err != OK:
            break
    if err == OK and old != null:
        old = null
        err = DirAccess.remove_absolute(target_abs)
    if err == OK:
        err = DirAccess.rename_absolute(stage, target_abs)
    if err != OK:
        for name: String in files:
            var path := stage.path_join(name)
            if FileAccess.file_exists(path):
                DirAccess.remove_absolute(path)
        DirAccess.remove_absolute(stage)
    return err
