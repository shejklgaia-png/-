extends Node
## Presentation only. Keep the installed package, update revision and save identity separate.
func _ready() -> void:
    get_parent().ready.connect(_on_menu_ready, CONNECT_ONE_SHOT)

func _on_menu_ready() -> void:
    var menu := get_parent()
    var ui_version := format_version(_package_version_code(), _mounted_revision())
    for node in menu.find_children("*", "Label", true, false):
        var label := node as Label
        if label.text == "SELECT MODE / 起動モード":
            label.text += "\n" + ui_version
            label.name = "SeraStartupVersionSubtitle"
            break
    for node in menu.find_children("*", "Button", true, false):
        var button := node as Button
        if button.text == "検証モード V8":
            button.text = "検証モード"
            break

static func format_version(apk_code: int, revision: int) -> String:
    var phrase: String
    if apk_code > 0:
        phrase = "APK v%d" % apk_code
    elif OS.has_feature("android") and not OS.has_feature("editor"):
        phrase = "APK版（版数取得不可）"
    else:
        var version := str(ProjectSettings.get_setting("application/config/version", "")).strip_edges()
        phrase = "開発版" if version.is_empty() else "開発版 " + version
    if revision > 0:
        phrase += " ・ 更新データ %d" % revision
    return phrase

func _mounted_revision() -> int:
    var updater := get_node_or_null("/root/SeraInAppUpdate")
    if updater != null:
        var rev: Variant = updater.get("current")
        if rev is int:
            return maxi(0, rev)
    return 0

static func _package_version_code() -> int:
    # The Godot editor for Android is not the installed SERA game package.
    if not OS.has_feature("android") or OS.has_feature("editor") or not Engine.has_singleton("AndroidRuntime"):
        return 0
    var runtime = Engine.get_singleton("AndroidRuntime")
    var context = runtime.getApplicationContext()
    if context == null:
        return 0
    var manager = context.getPackageManager()
    if manager == null:
        return 0
    var info = manager.getPackageInfo(context.getPackageName(), 0)
    if info == null:
        return 0
    return int(info.getLongVersionCode())
