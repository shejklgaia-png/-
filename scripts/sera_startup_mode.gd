extends Control
const OPENING_SCREENING := "res://scenes/opening/opening_screening.tscn"
const OPENING_HOST := "res://scripts/opening/sera_opening_screening.gd"
const SCRAP_PLACEMENT := "res://scrap_yard/world/scrapyard_placement.tscn"
## 更新の確認。Godotエディターで動かす時はボタンを出さない。
const UPDATE_TITLE := "res://scripts/sera_update_title.gd"
const SAVE_TRANSFER := "res://scripts/sera_save_transfer.gd"
const Move := preload("res://scripts/sera_move.gd")
const OLD_APP := 587   # 引っ越し元のアプリの土台。これだけが書き出し、ほかは読み込む
const BootLogo := preload("res://scripts/sera_boot_logo.gd")
const Edition = preload("res://scripts/sera_edition.gd")
var _save_transfer: Variant
var busy: bool = false
var status: Label
var _previous_mouse_emulation: bool = false

func _ready() -> void:
    # Only the startup menu needs mouse emulation for Android GUI buttons.
    _previous_mouse_emulation = Input.emulate_mouse_from_touch
    Input.emulate_mouse_from_touch = true
    var background := ColorRect.new()
    background.color = Color("#10191f")
    background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    add_child(background)
    var center := CenterContainer.new()
    center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    add_child(center)
    var box := VBoxContainer.new()
    box.custom_minimum_size.x = 480
    box.add_theme_constant_override("separation",20)
    center.add_child(box)
    var title := Label.new()
    title.text = "SERA"
    title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    title.add_theme_font_size_override("font_size",56)
    box.add_child(title)
    var subtitle := Label.new()
    subtitle.text = "SELECT MODE / 起動モード"
    subtitle.visible = Edition.dev()
    subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    subtitle.add_theme_font_size_override("font_size",24)
    box.add_child(subtitle)
    if not Edition.dev():
        _add_public_start(box)
        BootLogo.open_over(self)
        return
    for mode in [false,true]:
        var button := Button.new()
        button.text = "検証モード V8" if mode else "通常モード"
        button.custom_minimum_size.y = 94
        button.add_theme_font_size_override("font_size",30)
        button.pressed.connect(_choose.bind(mode))
        box.add_child(button)
        var explanation := Label.new()
        explanation.text = "専用セーブ・素材報酬・製作費を適用\nGRIDは5段階の固定構成による経済検証" if mode else "従来のプレイ・セーブデータを維持"
        explanation.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
        explanation.add_theme_font_size_override("font_size",20)
        box.add_child(explanation)
    var screening := Button.new()
    screening.text = "オープニングテスト"
    screening.custom_minimum_size.y = 94
    screening.pressed.connect(_open_screening)
    var entry_pair := HBoxContainer.new()
    entry_pair.add_theme_constant_override("separation", 12)
    box.add_child(entry_pair)
    screening.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    screening.add_theme_font_size_override("font_size", 24)
    entry_pair.add_child(screening)
    var scrap_access := Button.new()
    scrap_access.name = "ScrapPlacementEntry"
    scrap_access.text = "スクラップ場・配置"
    scrap_access.custom_minimum_size.y = 62
    scrap_access.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    scrap_access.add_theme_font_size_override("font_size", 24)
    scrap_access.pressed.connect(_open_scrap_placement)
    entry_pair.add_child(scrap_access)
    var caption := Label.new()
    caption.text = "最新版のムービーを試写（セーブ変更なし）"
    caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    caption.add_theme_font_size_override("font_size", 20)
    box.add_child(caption)
    var training_button := Button.new()
    training_button.text = "トレーニング直通"
    training_button.custom_minimum_size.y = 94
    training_button.add_theme_font_size_override("font_size",30)
    training_button.pressed.connect(_choose.bind(false, true))
    box.add_child(training_button)
    var training_explanation := Label.new()
    training_explanation.text = "通常セーブの装備で直接トレーニングへ"
    training_explanation.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    training_explanation.add_theme_font_size_override("font_size",20)
    box.add_child(training_explanation)
    status = Label.new()
    status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    box.add_child(status)
    var updater := get_node_or_null("/root/SeraInAppUpdate")
    var in_app := updater != null and not OS.has_feature("editor")
    if in_app and ResourceLoader.exists(UPDATE_TITLE):
        var updates: Node = load(UPDATE_TITLE).new()
        box.add_child(updates)
        updates.call("setup", status, updater)
        get_tree().create_timer(2.0).timeout.connect(Callable(updater, "mark_title_loaded"))
    if ResourceLoader.exists(SAVE_TRANSFER):
        _save_transfer = load(SAVE_TRANSFER)
        _add_backup_buttons(box)
    if in_app:
        _add_move_button(box, updater)
    BootLogo.open_over(self)

## 配布用は、通常モードを始めるボタンだけ
func _add_public_start(box: VBoxContainer) -> void:
    (box.get_child(0) as Label).add_theme_font_size_override("font_size", 110)
    box.add_theme_constant_override("separation", 48)
    var start := Button.new()
    start.name = "PublicStart"
    start.text = "はじめる"
    start.custom_minimum_size.y = 110
    start.add_theme_font_size_override("font_size", 36)
    for look: Array in [["normal", "#173442"], ["hover", "#173442"], ["pressed", "#31566b"], ["focus", "#173442"]]:
        var plate := StyleBoxFlat.new()
        plate.bg_color = Color(look[1])
        plate.border_color = Color("#5fc4d4")
        plate.set_border_width_all(2)
        plate.set_corner_radius_all(6)
        start.add_theme_stylebox_override(look[0], plate)
    start.pressed.connect(_choose.bind(false))
    box.add_child(start)
    status = Label.new()
    status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    box.add_child(status)
    var version := Label.new()
    version.text = str(ProjectSettings.get_setting("application/config/name", "")).trim_prefix("SERA ")
    version.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    version.modulate.a = 0.5
    version.add_theme_font_size_override("font_size", 18)
    box.add_child(version)

func _add_backup_buttons(box: VBoxContainer) -> void:
    var transfer := HBoxContainer.new()
    transfer.alignment = BoxContainer.ALIGNMENT_CENTER
    box.add_child(transfer)
    for option: Array in [["通常セーブを書き出す", true, false], ["検証セーブを書き出す", true, true], ["バックアップを読み込む", false, false]]:
        var action := Button.new()
        action.text = option[0]
        action.custom_minimum_size.y = 58
        action.add_theme_font_size_override("font_size", 18)
        action.pressed.connect(_choose_backup.bind(option[1], option[2]))
        transfer.add_child(action)

func _choose_backup(exporting: bool, validation: bool) -> void:
    if busy:
        return
    var archive: String = SeraSave.VALIDATION_ARCHIVE_DIR if validation else SeraSave.ARCHIVE_DIR
    var payload: String = _save_transfer.make_backup(archive, validation) if exporting else ""
    if exporting and payload.is_empty():
        status.text = "書き出せるセーブがありません"
        return
    busy = true
    var dialog := FileDialog.new()
    dialog.title = "セーブを書き出す" if exporting else "セーブを読み込む"
    add_child(dialog)
    dialog.access = FileDialog.ACCESS_FILESYSTEM
    dialog.use_native_dialog = true
    dialog.file_mode = FileDialog.FILE_MODE_SAVE_FILE if exporting else FileDialog.FILE_MODE_OPEN_FILE
    dialog.filters = PackedStringArray(["*.json ; SERA セーブバックアップ ; application/json"])
    if exporting:
        dialog.current_file = "SERA-validation-save.json" if validation else "SERA-normal-save.json"
    dialog.canceled.connect(func() -> void:
        busy = false
        dialog.queue_free()
    )
    dialog.file_selected.connect(func(path: String) -> void:
        if exporting:
            _write_backup(path, payload)
        else:
            _read_backup(path)
        busy = false
        dialog.queue_free()
    )
    dialog.popup_centered_ratio(0.85)

func _write_backup(path: String, payload: String) -> void:
    var file := FileAccess.open(path, FileAccess.WRITE)
    if file == null:
        status.text = "書き出しに失敗しました"
        return
    file.store_string(payload)
    file.flush()
    status.text = "セーブをコピーしました" if file.get_error() == OK else "書き出しに失敗しました"
    file.close()

func _read_backup(path: String) -> void:
    var file := FileAccess.open(path, FileAccess.READ)
    if file == null or file.get_length() > _save_transfer.MAX_BYTES:
        status.text = "読み込めないバックアップです"
        return
    var backup: Dictionary = _save_transfer.decode_backup(file.get_as_text())
    file.close()
    if backup.is_empty():
        status.text = "SERAのバックアップではありません"
        return
    var validation: bool = backup["validation"]
    var archive: String = SeraSave.VALIDATION_ARCHIVE_DIR if validation else SeraSave.ARCHIVE_DIR
    var err: Error = _save_transfer.restore_new(backup, archive)
    if err == ERR_ALREADY_EXISTS:
        status.text = "既存セーブがあるため上書きしませんでした"
    elif err != OK:
        status.text = "セーブを復元できませんでした"
    else:
        status.text = "検証セーブを復元しました" if validation else "通常セーブを復元しました"

func _add_move_button(box: VBoxContainer, updater: Node) -> void:
    var base: int = load("res://scripts/sera_update_config.gd").BASE
    var action := Button.new()
    action.name = "MoveApp"
    action.text = "新しいアプリへの引っ越しファイルを書き出す" if base == OLD_APP else "前のアプリの引っ越しファイルを読み込む"
    action.custom_minimum_size.y = 58
    action.add_theme_font_size_override("font_size", 18)
    action.pressed.connect(_export_move.bind(base) if base == OLD_APP else _import_move.bind(updater))
    box.add_child(action)

func _move_dialog(title: String, mode: FileDialog.FileMode, picked: Callable) -> void:
    busy = true
    var dialog := FileDialog.new()
    dialog.title = title
    add_child(dialog)
    dialog.access = FileDialog.ACCESS_FILESYSTEM
    dialog.use_native_dialog = true
    dialog.file_mode = mode
    dialog.filters = PackedStringArray(["*.zip ; SERA 引っ越しファイル ; application/zip"])
    if mode == FileDialog.FILE_MODE_SAVE_FILE:
        dialog.current_file = "SERA-hikkoshi.zip"
    dialog.canceled.connect(func() -> void:
        busy = false
        dialog.queue_free()
    )
    dialog.file_selected.connect(func(path: String) -> void:
        busy = false
        dialog.queue_free()
        picked.call(path)
    )
    dialog.popup_centered_ratio(0.85)

func _export_move(base: int) -> void:
    if busy:
        return
    var bytes: PackedByteArray = Move.pack(str(base))
    if bytes.is_empty():
        status.text = "書き出せるセーブがありません" if not Move.has_save() else "引っ越しファイルを作れませんでした"
        return
    _move_dialog("引っ越しファイルを書き出す", FileDialog.FILE_MODE_SAVE_FILE, func(path: String) -> void:
        var file := FileAccess.open(path, FileAccess.WRITE)
        if file == null:
            status.text = "引っ越しファイルを保存できませんでした"
            return
        file.store_buffer(bytes)
        file.flush()
        status.text = "引っ越しファイルを保存しました。新しいアプリで読み込んでください" if file.get_error() == OK else "引っ越しファイルを保存できませんでした"
        file.close()
    )

func _import_move(updater: Node) -> void:
    if busy:
        return
    _move_dialog("引っ越しファイルを読み込む", FileDialog.FILE_MODE_OPEN_FILE, func(path: String) -> void:
        var file := FileAccess.open(path, FileAccess.READ)
        var bytes := file.get_buffer(file.get_length()) if file != null and file.get_length() <= Move.MAX_BYTES else PackedByteArray()
        var files: Dictionary = Move.unpack(bytes)
        if files.is_empty():
            status.text = "引っ越しファイルとして読み込めませんでした"
        elif Move.has_save():
            _confirm_move(files, updater)
        else:
            _apply_move(files, updater)
    )

func _confirm_move(files: Dictionary, updater: Node) -> void:
    busy = true
    var prompt := ConfirmationDialog.new()
    prompt.dialog_text = "このアプリには、もうセーブがあります。\n引っ越しファイルの内容に入れ替えますか？"
    prompt.ok_button_text = "入れ替える"
    prompt.cancel_button_text = "やめる"
    add_child(prompt)
    prompt.confirmed.connect(func() -> void:
        prompt.queue_free()
        _apply_move(files, updater)
    )
    prompt.canceled.connect(func() -> void:
        busy = false
        prompt.queue_free()
    )
    prompt.popup_centered()

func _apply_move(files: Dictionary, updater: Node) -> void:
    # 終わった後は、読み込み済みの古い設定で上書きしないように、操作を止めたまま開き直す
    busy = true
    if Move.apply(files) != OK:
        status.text = "引っ越しできませんでした。前のセーブはそのままです"
        busy = false
        return
    status.text = "引っ越しできました。アプリを開き直してください"
    updater.call_deferred("_restart_android")

func _exit_tree() -> void:
    Input.emulate_mouse_from_touch = _previous_mouse_emulation

func _open_screening() -> void:
    if busy:
        return
    busy = true
    # A PackedScene can contain a node whose script failed to compile. Do
    # not replace the working menu with that otherwise empty scene.
    var host := ResourceLoader.load(OPENING_HOST, "Script") as Script
    if host == null or not host.can_instantiate():
        status.text = "オープニングテストの画面を読み込めませんでした"
        busy = false
        return
    var screening_scene := ResourceLoader.load(OPENING_SCREENING, "PackedScene") as PackedScene
    if screening_scene == null or get_tree().change_scene_to_packed(screening_scene) != OK:
        status.text = "オープニングテストを開けませんでした"
        busy = false

func _choose(validation: bool, training_direct: bool = false) -> void:
    if busy:
        return
    busy = true
    if not SeraSave.select_startup_mode(validation):
        status.text = "セーブ領域を開けませんでした"
        busy = false
        return
    var scene_path: String = "res://scenes/main.tscn" if training_direct else "res://scenes/base_exploration.tscn"
    var err: Error = get_tree().change_scene_to_file(scene_path)
    if err != OK:
        status.text = "トレーニングを開けませんでした" if training_direct else "BASEを開けませんでした"
        busy = false

func _open_scrap_placement() -> void:
    if busy:
        return
    busy = true
    if get_tree().change_scene_to_file(SCRAP_PLACEMENT) != OK:
        status.text = "スクラップ場を開けませんでした"
        busy = false
