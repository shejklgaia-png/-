extends RefCounted
## アプリの引っ越し。セーブ・設定・配置を1つのzipにして、別のアプリへ移す。
## 古いアプリ(土台587)は署名の鍵が分からず、上書きで入れ替えられないために使う。
## 読み込みは、全部を検査してから入れ替える。前からあった物は消さずに KEPT へ移す。途中で失敗したら元へ戻す。
const FORMAT := "SERA-MOVE-1"
const ABOUT := "about.txt"
const SETTINGS := ["cfg", "json"]   # user:// の直下は、この種類を全部移す。設定が増えても直さなくてよい
const SAVES := ["sera_archive", "sera_archive_validation_v8", "sera_archive_high_model"]
const FOLDERS := ["sera_archive", "sera_archive_validation_v8", "sera_archive_high_model", ".sera-placement", "texture_studio"]
const SLOTS := ["slot_01.json", "slot_02.json", "slot_03.json"]
const MAX_BYTES := 200 * 1024 * 1024
const MAX_FILES := 5000
const OUT := "user://sera_move_out.zip"
const IN := "user://sera_move_in.zip"
const STAGE := "user://sera_move_stage"
const KEPT := "user://sera_before_move"

## 引っ越しファイルの中身。セーブが1つも無いか、作れなければ空
static func pack(app: String) -> PackedByteArray:
    var paths: Array[String] = []; var total := 0
    paths.assign(_settings("user://"))
    for folder: String in FOLDERS:
        for file in _files("user://" + folder): paths.append(folder.path_join(file))
    if not _has_save(paths) or paths.size() > MAX_FILES: return PackedByteArray()
    var zip := ZIPPacker.new()
    if zip.open(OUT) != OK: return PackedByteArray()
    var fine := true; var sums := ""
    for path in paths:
        var file := FileAccess.open("user://" + path, FileAccess.READ)
        if file == null: fine = false; break
        var bytes := file.get_buffer(file.get_length()); total += bytes.size(); sums += "%s %s\n" % [_sum(bytes), path]
        fine = file.get_error() == OK and bytes.size() == file.get_length() and total <= MAX_BYTES and _add(zip, path, bytes)
        if not fine: break
    fine = _add(zip, ABOUT, ("%s\napp=%s\n%s" % [FORMAT, app, sums]).to_utf8_buffer()) and fine
    fine = zip.close() == OK and fine
    var out := FileAccess.get_file_as_bytes(OUT) if fine else PackedByteArray()
    DirAccess.remove_absolute(OUT)
    return out

## 読み込める引っ越しファイルなら {パス: 中身}。違えば空
static func unpack(bytes: PackedByteArray) -> Dictionary:
    if bytes.is_empty() or bytes.size() > MAX_BYTES: return {}
    var temp := FileAccess.open(IN, FileAccess.WRITE)
    if temp == null: return {}
    temp.store_buffer(bytes); temp.close()
    var zip := ZIPReader.new(); var out := {}
    if zip.open(IN) == OK:
        out = _checked(zip); zip.close()
    DirAccess.remove_absolute(IN)
    return out

static func has_save() -> bool:
    for folder: String in SAVES:
        for file in _files("user://" + folder): if file in SLOTS: return true
    return false

## unpack() の結果へ入れ替える
static func apply(files: Dictionary) -> Error:
    if files.is_empty(): return ERR_INVALID_DATA
    _clear(STAGE)
    for path: String in files:
        var to := STAGE.path_join(path)
        if DirAccess.make_dir_recursive_absolute(to.get_base_dir()) != OK: return ERR_CANT_CREATE
        var file := FileAccess.open(to, FileAccess.WRITE)
        if file == null: return FileAccess.get_open_error()
        file.store_buffer(files[path]); file.close()
        if FileAccess.get_file_as_bytes(to) != files[path]: return ERR_FILE_CORRUPT
    var kept := KEPT.path_join(str(int(Time.get_unix_time_from_system() * 1000.0)))
    var err := DirAccess.make_dir_recursive_absolute(kept); var done: Array = []
    var names := _settings("user://"); names.append_array(FOLDERS)
    for name in _settings(STAGE): if name not in names: names.append(name)
    for name: String in names:
        if err != OK: break
        var here := "user://" + name; var next := STAGE.path_join(name)
        if _exists(here):
            err = DirAccess.rename_absolute(here, kept.path_join(name))
            if err == OK: done.append([here, kept.path_join(name)])
        if err == OK and _exists(next):
            err = DirAccess.rename_absolute(next, here)
            if err == OK: done.append([next, here])
    if err != OK:
        done.reverse()
        for pair: Array in done: DirAccess.rename_absolute(pair[1], pair[0])
    _clear(STAGE)
    return err

static func _checked(zip: ZIPReader) -> Dictionary:
    var out := {}; var total := 0
    # ZIPPacker は、フォルダーも1項目として書く
    var names := Array(zip.get_files()).filter(func(path: String) -> bool: return not path.ends_with("/"))
    if ABOUT not in names or names.size() > MAX_FILES + 1: return {}
    var about := zip.read_file(ABOUT).get_string_from_utf8().strip_edges().split("\n")
    if about[0] != FORMAT or about.size() != names.size() + 1: return {}
    for path: String in names:
        if path == ABOUT: continue
        if not _plain(path.get_file()) or not (path.get_base_dir() in FOLDERS or path == path.get_file() and path.get_extension() in SETTINGS): return {}
        var bytes := zip.read_file(path); total += bytes.size()
        if total > MAX_BYTES or "%s %s" % [_sum(bytes), path] not in about: return {}
        if path.get_base_dir() in SAVES and path.get_file() in SLOTS and not _is_slot(bytes, SLOTS.find(path.get_file()) + 1): return {}
        out[path] = bytes
    return out if _has_save(out.keys()) else {}

static func _is_slot(bytes: PackedByteArray, slot: int) -> bool:
    var data: Variant = JSON.parse_string(bytes.get_string_from_utf8())
    return data is Dictionary and int(data.get("slot", -1)) == slot and data.get("equipment") is Dictionary

static func _has_save(paths: Array) -> bool:
    for path: String in paths: if path.get_base_dir() in SAVES and path.get_file() in SLOTS: return true
    return false

static func _add(zip: ZIPPacker, path: String, bytes: PackedByteArray) -> bool:
    return zip.start_file(path) == OK and zip.write_file(bytes) == OK and zip.close_file() == OK

static func _sum(bytes: PackedByteArray) -> String:
    var hash := HashingContext.new(); hash.start(HashingContext.HASH_SHA256)
    if not bytes.is_empty(): hash.update(bytes)
    return hash.finish().hex_encode()

static func _plain(file: String) -> bool:
    return not file.is_empty() and file.is_valid_filename() and not file.begins_with("..")

static func _settings(folder: String) -> Array:
    return Array(_files(folder)).filter(func(file: String) -> bool: return file.get_extension() in SETTINGS)

static func _files(folder: String) -> PackedStringArray:
    var dir := DirAccess.open(folder)
    if dir == null: return PackedStringArray()
    dir.include_hidden = true
    return dir.get_files()

static func _exists(path: String) -> bool:
    return FileAccess.file_exists(path) or DirAccess.dir_exists_absolute(path)

static func _clear(folder: String) -> void:
    var dir := DirAccess.open(folder)
    if dir == null: return
    dir.include_hidden = true
    for file in dir.get_files(): DirAccess.remove_absolute(folder.path_join(file))
    for sub in dir.get_directories(): _clear(folder.path_join(sub))
    DirAccess.remove_absolute(folder)
