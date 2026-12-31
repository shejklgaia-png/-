extends Node
## 起動画面の、更新の操作。ボタンと確認の板は sera_startup_mode.gd が出す。
## アプリを起動した時は、押さなくても1回だけ最新版を見に行く。新しい更新がある時だけ、確認の板を出す。

const Fetch := preload("res://scripts/sera_update_fetch.gd")
const Config := preload("res://scripts/sera_update_config.gd")

static var _auto_checked := false   # ゲームから起動画面へ戻った時は、もう見に行かない

var menu: Control
var controller: Node
var _quiet := false   # 自動の確認中。圏外や「最新です」の知らせは出さない

func setup(owner_menu: Control, manager: Node) -> void:
    menu = owner_menu
    controller = manager
    manager.news.connect(_on_news)
    manager.offered.connect(_on_offered)
    # 落としている途中で起動画面へ戻って来た時は、続きの知らせを受け取る
    var going: Node = manager.get_node_or_null(Fetch.NAME)
    if going != null:
        going.news.connect(_say)

func check() -> void:
    _quiet = false
    if controller.has_node(Fetch.NAME):
        return                       # 落としている途中。進み具合は、もう出ている
    if controller.busy:
        _say("最新版を確認中…")   # 自動の確認の途中で押された時は、その結果を出す
        return
    controller.check()

## 更新データを無効にしている間は、元の版で遊ぶと選んだので、見に行かない
func check_on_launch() -> void:
    if _auto_checked or menu.busy or controller.busy or FileAccess.file_exists(controller.DISABLED):
        return
    _auto_checked = true
    _quiet = true
    controller.check()

func _on_news(value: String) -> void:
    if not _quiet:
        _say(value)

func _on_offered(ver: int) -> void:
    # もうモードを選んで、始まるところなら、邪魔をしない
    if _quiet and menu.busy:
        return
    _quiet = false
    _confirm_download(ver)

func _say(value: String) -> void:
    menu.say(value)

func _confirm_download(ver: int) -> void:
    menu.ask("新しい更新データ %d があります。\nダウンロードしますか？" % ver, "ダウンロード", "あとで", _download)

## 時間切れの無い、続きから始められる落とし方で落とす
func _download() -> void:
    if controller.has_node(Fetch.NAME):
        return
    var fetch := Fetch.new()
    fetch.name = Fetch.NAME
    controller.add_child(fetch)      # 途中で遊び始めても、裏で続ける
    fetch.news.connect(_say)
    fetch.screen = menu
    fetch.start(controller, Config.FEED)

func confirm_disable() -> void:
    menu.ask("ダウンロードした更新だけを無効にします。\nセーブは残ります。", "無効にする", "やめる", func() -> void:
        _say("次回起動から元の版を使います" if controller.disable_pack() else "変更できませんでした")
    , Callable(), true)

func choose_manifest() -> void:
    _quiet = false
    _pick("署名情報を選ぶ", "* ; SERA 更新署名", func(path: String) -> void:
        if controller.accept_local_manifest(path):
            call_deferred("_choose_pack")
        else:
            _say("この版向けの有効な新しい署名情報ではありません")
    )

func _choose_pack() -> void:
    _pick("署名に対応する更新データを選ぶ", "* ; SERA 更新データ", func(path: String) -> void:
        if not controller.import_local_pack(path):
            _say("一致しない更新データです")
    )

func _pick(title: String, filter: String, callback: Callable) -> void:
    var dialog := FileDialog.new()
    add_child(dialog)
    dialog.title = title
    dialog.access = FileDialog.ACCESS_FILESYSTEM
    dialog.use_native_dialog = true
    dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILE
    dialog.filters = PackedStringArray([filter])
    dialog.file_selected.connect(func(path: String) -> void:
        callback.call(path)
        dialog.queue_free()
    )
    dialog.canceled.connect(dialog.queue_free)
    dialog.popup_centered_ratio(0.85)
