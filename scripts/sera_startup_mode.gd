extends Control
const OPENING_SCREENING := "res://scenes/opening/opening_screening.tscn"
const OPENING_HOST := "res://scripts/opening/sera_opening_screening.gd"
const SCRAP_PLACEMENT := "res://scrap_yard/world/scrapyard_placement.tscn"
## 更新の確認とセーブの書き出しは、スマホのAPKの中だけにある部品を使う。無い環境ではボタンを出さない。
const UPDATE_TITLE := "res://scripts/sera_update_title.gd"
const SAVE_TRANSFER := "res://scripts/sera_save_transfer.gd"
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
    subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    subtitle.add_theme_font_size_override("font_size",24)
    box.add_child(subtitle)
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
    if updater != null and ResourceLoader.exists(UPDATE_TITLE):
        var updates: Node = load(UPDATE_TITLE).new()
        box.add_child(updates)
        updates.call("setup", status, updater)
        get_tree().create_timer(2.0).timeout.connect(Callable(updater, "mark_title_loaded"))
        _add_parts_button(box)
    if ResourceLoader.exists(SAVE_TRANSFER):
        _save_transfer = load(SAVE_TRANSFER)
        _add_backup_buttons(box)

## 一時的なボタン。受け取った後に scripts/sera_app_parts.gd と一緒に外す
func _add_parts_button(box: VBoxContainer) -> void:
    var action := Button.new()
    action.text = "アプリの部品を書き出す"
    action.custom_minimum_size.y = 58
    action.add_theme_font_size_override("font_size", 18)
    action.pressed.connect(_choose_parts)
    box.add_child(action)

func _choose_parts() -> void:
    if busy:
        return
    busy = true
    status.text = "部品を集めています…"
    await get_tree().process_frame
    await get_tree().process_frame
    var bytes: PackedByteArray = preload("res://scripts/sera_app_parts.gd").make([
        get_node("/root/SeraInAppUpdate").get_script(), load(UPDATE_TITLE), _save_transfer])
    if bytes.is_empty():
        status.text = "部品を書き出せませんでした"
        busy = false
        return
    status.text = "保存する場所を選んでください"
    var dialog := FileDialog.new()
    dialog.title = "アプリの部品を書き出す"
    add_child(dialog)
    dialog.access = FileDialog.ACCESS_FILESYSTEM
    dialog.use_native_dialog = true
    dialog.file_mode = FileDialog.FILE_MODE_SAVE_FILE
    dialog.filters = PackedStringArray(["*.zip ; SERA アプリの部品 ; application/zip"])
    dialog.current_file = "SERA-app-parts.zip"
    dialog.canceled.connect(func() -> void:
        status.text = ""
        busy = false
        dialog.queue_free()
    )
    dialog.file_selected.connect(func(path: String) -> void:
        _write_parts(path, bytes)
        busy = false
        dialog.queue_free()
    )
    dialog.popup_centered_ratio(0.85)

func _write_parts(path: String, bytes: PackedByteArray) -> void:
    var file := FileAccess.open(path, FileAccess.WRITE)
    if file == null:
        status.text = "部品を書き出せませんでした"
        return
    file.store_buffer(bytes)
    file.flush()
    status.text = "部品を保存しました（%d KB）" % ceili(bytes.size() / 1024.0) if file.get_error() == OK else "部品を書き出せませんでした"
    file.close()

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
