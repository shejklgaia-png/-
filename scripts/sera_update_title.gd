extends Node
## 起動画面の、更新の操作。ボタンと確認の板は sera_startup_mode.gd が出す。

var menu: Control
var controller: Node

func setup(owner_menu: Control, manager: Node) -> void:
    menu = owner_menu
    controller = manager
    manager.news.connect(_say)
    manager.offered.connect(_confirm_download)

func check() -> void:
    controller.check()

func _say(value: String) -> void:
    menu.say(value)

func _confirm_download(ver: int) -> void:
    menu.ask("新しい更新データ %d があります。\nダウンロードしますか？" % ver, "ダウンロード", "あとで", func() -> void: controller.download())

func confirm_disable() -> void:
    menu.ask("ダウンロードした更新だけを無効にします。\nセーブは残ります。", "無効にする", "やめる", func() -> void:
        _say("次回起動から元の版を使います" if controller.disable_pack() else "変更できませんでした")
    , Callable(), true)

func choose_manifest() -> void:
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
