extends Node
## アプリ内の更新。署名を確かめた更新パックを、起動の最初に重ねる。自動読み込みの先頭に置くこと。
## 新しい更新は、起動画面が出るまで仮の扱い。出る前に落ちたら、次の起動で前の版へ戻る。
signal news(text: String)
signal offered(version: int)
const Rule := preload("res://scripts/sera_update_manifest.gd")
const Config := preload("res://scripts/sera_update_config.gd")
const ROOT := "user://sera_signed_updates"
const ACTIVE := ROOT + "/active.manifest"
const PENDING := ROOT + "/pending.manifest"
const TRIAL := ROOT + "/trial"
const DISABLED := ROOT + "/disabled"
const TEMP := ROOT + "/incoming.part"

var current: int = Config.BUNDLED_VERSION_FLOOR
var pending_version: int = 0
var offered_raw: String = ""
var proposed: Dictionary = {}
var busy: bool = false
var restarting: bool = false

func _init() -> void:
    if Config.PUBLIC_KEY_PEM.is_empty() or OS.has_feature("editor"):
        return
    DirAccess.make_dir_recursive_absolute(ROOT)
    if FileAccess.file_exists(TRIAL):
        _remove(PENDING)
        _remove(TRIAL)
    if FileAccess.file_exists(DISABLED):
        return
    var old := _inspect(ACTIVE, Config.BUNDLED_VERSION_FLOOR)
    var next := _inspect(PENDING, int(old.get("version", Config.BUNDLED_VERSION_FLOOR)))
    if not next.is_empty() and _write(TRIAL, "1"):
        if _mount(next):
            pending_version = next.version
            current = next.version
            return
        _remove(PENDING)
        _remove(TRIAL)
    if not old.is_empty() and _mount(old):
        current = old.version

func mounted_update_revision() -> int:
    return current if current > Config.BUNDLED_VERSION_FLOOR else 0

func mark_title_loaded() -> void:
    if OS.has_feature("editor"):
        return
    _accept_pending()
    _remove_unused_packs()

func _accept_pending() -> void:
    if pending_version == 0:
        return
    var raw := _read(PENDING, Rule.MAX_MANIFEST)
    var accepted := Rule.parse(raw, Config.PUBLIC_KEY_PEM, Config.BASE, Config.BUNDLED_VERSION_FLOOR)
    var prior := _inspect(ACTIVE, Config.BUNDLED_VERSION_FLOOR)
    if accepted.get("version", 0) == pending_version and _write(ACTIVE, raw):
        _remove(PENDING)
        if not prior.is_empty() and prior.get("pack") != accepted.get("pack"):
            _remove(ROOT.path_join(prior.pack))
        _remove(TRIAL)
        pending_version = 0

## APKを上書きした後に残る、前の土台のパックなどを消す
func _remove_unused_packs() -> void:
    if busy or restarting or pending_version != 0 or FileAccess.file_exists(DISABLED):
        return
    var used := [str(_inspect(ACTIVE, Config.BUNDLED_VERSION_FLOOR).get("pack", "")), str(_inspect(PENDING, Config.BUNDLED_VERSION_FLOOR).get("pack", ""))]
    for file in DirAccess.get_files_at(ROOT):
        if file.begins_with("sera-") and file.ends_with(".pck") and file not in used:
            _remove(ROOT.path_join(file))

func disable_pack() -> bool:
    if busy or restarting:
        return false
    DirAccess.make_dir_recursive_absolute(ROOT)
    return _write(DISABLED, "1")

func enable_pack() -> void:
    _remove(DISABLED)

func check() -> void:
    if busy or restarting:
        return
    if Config.PUBLIC_KEY_PEM.is_empty() or not Config.FEED.begins_with("https://") or not Config.FEED.ends_with("/"):
        news.emit("更新の配布先・公開鍵が未設定です")
        return
    busy = true
    offered_raw = ""
    proposed = {}
    news.emit("最新版を確認中…")
    var net := _http(Rule.MAX_MANIFEST)
    net.request_completed.connect(_checked.bind(net))
    if net.request(Config.FEED + "latest.manifest") != OK:
        net.queue_free()
        busy = false
        news.emit("更新サーバーに接続できません")

func _checked(result: int, response: int, _headers: PackedStringArray, body: PackedByteArray, net: HTTPRequest) -> void:
    net.queue_free()
    busy = false
    if result != HTTPRequest.RESULT_SUCCESS or response != 200:
        news.emit("更新を確認できません。現在の版で遊べます")
        return
    var raw := body.get_string_from_utf8()
    var verified := Rule.parse(raw, Config.PUBLIC_KEY_PEM, Config.BASE, _version_floor())
    if verified.is_empty():
        var installed := Rule.parse(raw, Config.PUBLIC_KEY_PEM, Config.BASE, Config.BUNDLED_VERSION_FLOOR - 1)
        news.emit("現在の版が最新です" if not installed.is_empty() and installed.version <= current else "更新情報の署名または対応版を確認できません")
        return
    offered_raw = raw
    proposed = verified
    offered.emit(int(verified.version))

func download() -> void:
    if busy or restarting or proposed.is_empty():
        return
    DirAccess.make_dir_recursive_absolute(ROOT)
    _remove(TEMP)
    busy = true
    news.emit("更新データをダウンロード中…")
    var net := _http(int(proposed.bytes))
    net.timeout = 210.0
    net.download_file = TEMP
    net.request_completed.connect(_downloaded.bind(net))
    if net.request(Config.FEED + str(proposed.pack)) != OK:
        net.queue_free()
        busy = false
        news.emit("ダウンロードを開始できません")

func _downloaded(result: int, response: int, _headers: PackedStringArray, _body: PackedByteArray, net: HTTPRequest) -> void:
    net.queue_free()
    busy = false
    if result != HTTPRequest.RESULT_SUCCESS or response != 200:
        _remove(TEMP)
        news.emit("ダウンロードに失敗しました。セーブは変更していません")
        return
    if _stage(offered_raw):
        _apply_staged_update()
    else:
        news.emit("検証に失敗しました。現在の版を維持します")

func accept_local_manifest(path: String) -> bool:
    if busy or restarting:
        return false
    offered_raw = _read(path, Rule.MAX_MANIFEST)
    proposed = Rule.parse(offered_raw, Config.PUBLIC_KEY_PEM, Config.BASE, _version_floor())
    return not proposed.is_empty()

func import_local_pack(path: String) -> bool:
    if busy or restarting or proposed.is_empty():
        return false
    var f := FileAccess.open(path, FileAccess.READ)
    if f == null or f.get_length() != int(proposed.bytes):
        return false
    DirAccess.make_dir_recursive_absolute(ROOT)
    _remove(TEMP)
    var out := FileAccess.open(TEMP, FileAccess.WRITE)
    if out == null:
        return false
    var left: int = f.get_length()
    while left > 0:
        var bytes := f.get_buffer(mini(left, 128 * 1024))
        if bytes.is_empty():
            out.close()
            f.close()
            _remove(TEMP)
            return false
        out.store_buffer(bytes)
        left -= bytes.size()
    out.flush()
    var ok := out.get_error() == OK
    out.close()
    f.close()
    if not ok:
        _remove(TEMP)
        return false
    if not _stage(offered_raw):
        return false
    _apply_staged_update()
    return true

func _apply_staged_update() -> void:
    if restarting:
        return
    restarting = true
    news.emit("更新を適用しています…")
    call_deferred("_relaunch_after_stage")

func _relaunch_after_stage() -> void:
    if not _restart_android():
        _manual_relaunch_hint()
        return
    get_tree().create_timer(6.0).timeout.connect(_manual_relaunch_hint, CONNECT_ONE_SHOT)

func _restart_android() -> bool:
    return OS.has_feature("android") and not OS.has_feature("editor") and OS.create_instance(PackedStringArray()) > 0

func _manual_relaunch_hint() -> void:
    restarting = false
    news.emit("更新を保存しました。適用するにはアプリを開き直してください")

func _stage(raw: String) -> bool:
    var m := Rule.parse(raw, Config.PUBLIC_KEY_PEM, Config.BASE, _version_floor())
    if not Rule.matches_file(TEMP, m):
        _remove(TEMP)
        return false
    var path := ROOT.path_join(m.pack)
    if DirAccess.rename_absolute(TEMP, path) != OK:
        _remove(TEMP)
        return false

    _remove(DISABLED)
    if _write(PENDING, raw):
        return true
    return false

func _version_floor() -> int:
    var staged := _inspect(PENDING, current)
    return maxi(current, int(staged.get("version", 0)))

func _mount(m: Dictionary) -> bool:
    var path := ROOT.path_join(m.pack)
    return Rule.matches_file(path, m) and ProjectSettings.load_resource_pack(path, true)

func _inspect(path: String, version: int) -> Dictionary:
    return Rule.parse(_read(path, Rule.MAX_MANIFEST), Config.PUBLIC_KEY_PEM, Config.BASE, version)

func _http(limit: int) -> HTTPRequest:
    var net := HTTPRequest.new()
    net.max_redirects = 0
    net.timeout = 20.0
    net.use_threads = true
    net.body_size_limit = limit
    add_child(net)
    return net

func _read(path: String, limit: int) -> String:
    var f := FileAccess.open(path, FileAccess.READ)
    return "" if f == null or f.get_length() > limit else f.get_as_text()

func _write(path: String, value: String) -> bool:
    var f := FileAccess.open(path + ".tmp", FileAccess.WRITE)
    if f == null:
        return false
    f.store_string(value)
    f.flush()
    var ok := f.get_error() == OK
    f.close()
    return ok and DirAccess.rename_absolute(path + ".tmp", path) == OK

func _remove(path: String) -> void:
    if FileAccess.file_exists(path):
        DirAccess.remove_absolute(path)
