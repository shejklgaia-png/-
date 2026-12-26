extends HBoxContainer
## 起動画面の、更新の3つのボタン

var label: Label
var controller: Node

func setup(message: Label, manager: Node) -> void:
    label = message
    controller = manager
    alignment = BoxContainer.ALIGNMENT_CENTER
    _button("更新を確認", manager.check)
    _button("更新ファイルを読込", _choose_manifest)
    _button("更新データを無効化", _confirm_disable)
    manager.news.connect(_message)
    manager.offered.connect(_confirm_download)

func _button(title: String, callback: Callable) -> void:
    var button := Button.new()
    button.text = title
    button.custom_minimum_size.y = 55
    button.add_theme_font_size_override("font_size", 18)
    button.pressed.connect(callback)
    add_child(button)

func _message(value: String) -> void:
    label.text = value

func _confirm_download(ver: int) -> void:
    _confirm("更新データ %d を取得しますか？" % ver, controller.download)

func _confirm_disable() -> void:
    _confirm("ダウンロードした更新だけを無効にします。セーブは残ります。", func() -> void:
        label.text = "次回起動から元の版を使います" if controller.disable_pack() else "変更できませんでした"
    )

func _confirm(title: String, callback: Callable) -> void:
    var prompt := ConfirmationDialog.new()
    prompt.dialog_text = title
    add_child(prompt)
    prompt.confirmed.connect(func() -> void:
        callback.call()
        prompt.queue_free()
    )
    prompt.canceled.connect(prompt.queue_free)
    prompt.popup_centered()

func _choose_manifest() -> void:
    _pick("署名情報を選ぶ", "* ; SERA 更新署名", func(path: String) -> void:
        if controller.accept_local_manifest(path):
            call_deferred("_choose_pack")
        else:
            label.text = "この版向けの有効な新しい署名情報ではありません"
    )

func _choose_pack() -> void:
    _pick("署名に対応する更新データを選ぶ", "* ; SERA 更新データ", func(path: String) -> void:
        if not controller.import_local_pack(path):
            label.text = "一致しない更新データです"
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
