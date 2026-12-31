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
const NexusTransition := preload("res://scripts/sera_combat_return_transition.gd")
const NexusR6Interior := preload("res://scripts/nexus_r6_interior.gd")
const NEXUS_SCENE := "res://scenes/command_nexus.tscn"
const PREFETCH_WAIT := 0.4  # 起動ロゴが出てから、NEXUSを裏で読み始めるまで
const Edition = preload("res://scripts/sera_edition.gd")
const Parts = preload("res://scripts/sera_startup_parts.gd")
const LaboSkin = preload("res://scripts/sera_labo_round_skin.gd")
const HERO := "res://assets/machines/full/WHT.webp"
const EDGE := 20.0        # 画面の左右の余白
const FOOT := 36.0        # 画面の下の余白（端末の操作バーの分）
const GAP := 14.0
const WIDE := 680.0       # 横に広い画面でも、ボタンはここまで
const TAP_GUARD_MS := 260 # ページを替えた指で、続けて次のボタンまで押さないための間
var _save_transfer: Variant
var busy: bool = false
var status: Label
var _previous_mouse_emulation: bool = false

## 起動画面は2ページ。ふだん使う物は最初のページ、めったに使わない物は「セーブ・その他」。
## どちらも、親指が届く画面の下側へ、下から順に積む。
var version_line: Label
var _hero: TextureRect
var _shade: TextureRect
var _desk: ColorRect     # ボタンの後ろの地。機体の足を隠す
var _title: Label
var _notice: Panel
var _pages: Dictionary = {"main": [], "more": []}   # 行の並び。{height, nodes, gap}
var _page := "main"
var _switched_at := -TAP_GUARD_MS

func _ready() -> void:
    # Only the startup menu needs mouse emulation for Android GUI buttons.
    _previous_mouse_emulation = Input.emulate_mouse_from_touch
    Input.emulate_mouse_from_touch = true
    _build_scenery()
    if Edition.dev():
        _build_menu()
    else:
        # 配布用は、通常モードを始めるボタンだけ
        var start := _tile("体験版をはじめる" if Edition.demo() else "はじめる", 40, _choose.bind(false, false, Edition.demo()), "", "main")
        start.name = "PublicStart"
        _row("main", 156.0, [start])
        version_line.text = str(ProjectSettings.get_setting("application/config/name", "")).trim_prefix("SERA ")
    resized.connect(_lay)
    _show_page("main")
    BootLogo.open_over(self)
    _prefetch_nexus()

## ロゴとモード選択を見せている間に、NEXUSを裏で読んでおく。選んだ後の待ちを短くする。
func _prefetch_nexus() -> void:
    if DisplayServer.get_name() == "headless":
        return
    await get_tree().create_timer(PREFETCH_WAIT).timeout
    if not is_inside_tree() or busy:
        return
    NexusR6Interior.begin_prefetch()
    if ResourceLoader.load_threaded_get_status(NEXUS_SCENE) not in [
            ResourceLoader.THREAD_LOAD_IN_PROGRESS, ResourceLoader.THREAD_LOAD_LOADED]:
        ResourceLoader.load_threaded_request(NEXUS_SCENE, "PackedScene")

func _build_scenery() -> void:
    add_child(Parts.Backdrop.new())
    _hero = TextureRect.new()
    _hero.mouse_filter = Control.MOUSE_FILTER_IGNORE
    _hero.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    if ResourceLoader.exists(HERO):
        _hero.texture = load(HERO) as Texture2D
    add_child(_hero)
    var fade := Gradient.new()
    fade.set_color(0, Color(Parts.FLOOR, 0.0))
    fade.set_color(1, Parts.FLOOR)
    var ramp := GradientTexture2D.new()
    ramp.gradient = fade
    ramp.fill_to = Vector2(0.0, 1.0)
    ramp.width = 4
    ramp.height = 256
    _shade = TextureRect.new()
    _shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
    _shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    _shade.texture = ramp
    add_child(_shade)
    _desk = ColorRect.new()
    _desk.color = Parts.FLOOR
    _desk.mouse_filter = Control.MOUSE_FILTER_IGNORE
    add_child(_desk)
    _title = Parts.Kit.words(self, "SERA", LaboSkin.tracked_display_font(), 92, Color("#f2f8fa"))
    _title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    version_line = Parts.Kit.words(self, "", LaboSkin.tracked_data_font(), 20, Parts.SOFT)
    version_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    _notice = Panel.new()
    _notice.mouse_filter = Control.MOUSE_FILTER_IGNORE
    _notice.add_theme_stylebox_override("panel", LaboSkin.panel_style())
    _notice.hide()
    add_child(_notice)
    status = Parts.Kit.words(_notice, "", LaboSkin.ui_font(), 23, Parts.TEXT)
    status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    status.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
    status.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 10)

func _build_menu() -> void:
    var updater := get_node_or_null("/root/SeraInAppUpdate")
    var in_app := updater != null and not OS.has_feature("editor")
    var updates: Node = null
    if in_app and ResourceLoader.exists(UPDATE_TITLE):
        updates = load(UPDATE_TITLE).new()
        add_child(updates)
        updates.call("setup", self, updater)
        var settled := get_tree().create_timer(2.0).timeout
        settled.connect(Callable(updater, "mark_title_loaded"))
        # 更新した直後だけは、今の版が確定してから見に行く
        if updater.pending_version == 0:
            updates.call_deferred("check_on_launch")
        else:
            settled.connect(Callable(updates, "check_on_launch"))
    if ResourceLoader.exists(SAVE_TRANSFER):
        _save_transfer = load(SAVE_TRANSFER)

    # 今までのボタンは下から同じ位置のまま。ハイモデル版は、その上に間を空けて足す
    _row("main", 124.0, [_tile("ハイモデル版", 34, _choose.bind(false, false, true), "作り直した機体だけで組む")])
    _row("main", 148.0, [_tile("通常モード", 42, _choose.bind(false), "NEXUSから始める", "main")], 30.0)
    _row("main", 124.0, [
        _tile("トレーニング", 30, _choose.bind(false, true), "通常セーブの装備で直行"),
        _tile("検証モード", 30, _choose.bind(true), "専用のセーブで始める")])
    var more := _tile("セーブ・その他", 26, _show_page.bind("more"))
    _row("main", 108.0, [_tile("更新を確認", 26, updates.check), more] if updates != null else [more])

    var saves: Array = []
    if _save_transfer != null:
        saves.append(_tile("通常セーブを書き出す", 24, _choose_backup.bind(true, false)))
        saves.append(_tile("検証セーブを書き出す", 24, _choose_backup.bind(true, true)))
        saves.append(_tile("バックアップを読み込む", 24, _choose_backup.bind(false, false)))
    if in_app:
        saves.append(_move_tile(updater))
    _group("セーブ", saves)
    if updates != null:
        _group("更新", [_tile("更新ファイルを読み込む", 24, updates.choose_manifest),
            _tile("更新データを無効化", 24, updates.confirm_disable, "", "danger")])
    _group("テスト", [_tile("オープニングテスト", 24, _open_screening),
        _tile("スクラップ場・配置", 24, _open_scrap_placement)])
    _row("more", 108.0, [_tile("戻る", 28, _show_page.bind("main"))], 28.0)

func _tile(caption: String, px: int, action: Callable, small := "", kind := "normal") -> Button:
    var button := Parts.Tile.new(caption, px, small, kind)
    button.pressed.connect(func() -> void:
        if Time.get_ticks_msec() - _switched_at >= TAP_GUARD_MS:
            action.call()
    )
    add_child(button)
    return button

## gap は、上の行との間
func _row(page: String, height: float, nodes: Array, gap := GAP) -> void:
    _pages[page].append({"height": height, "nodes": nodes, "gap": gap})

func _group(caption: String, buttons: Array) -> void:
    if buttons.is_empty():
        return
    _row("more", 40.0, [Parts.Kit.words(self, caption, LaboSkin.title_font(), 22, Parts.ACCENT)], 22.0)
    for i in range(0, buttons.size(), 2):
        _row("more", 104.0, buttons.slice(i, i + 2), 6.0 if i == 0 else GAP)

func _show_page(page: String) -> void:
    _page = page
    _switched_at = Time.get_ticks_msec()
    for key: String in _pages:
        for row: Dictionary in _pages[key]:
            for node: Control in row["nodes"]:
                node.visible = key == page
    say("")
    _lay()

func _lay() -> void:
    if size.x <= 0.0:
        return
    var wide := minf(size.x - EDGE * 2.0, WIDE)
    var left := (size.x - wide) * 0.5
    var y := size.y - FOOT
    var rows: Array = _pages[_page]
    for i in range(rows.size() - 1, -1, -1):
        var row: Dictionary = rows[i]
        var nodes: Array = row["nodes"]
        y -= row["height"]
        var each := (wide - GAP * (nodes.size() - 1)) / nodes.size()
        for n in nodes.size():
            Parts.Kit.fit(nodes[n], Rect2(left + (each + GAP) * n, y, each, row["height"]))
        if i > 0:
            y -= row["gap"]
    Parts.Kit.fit(_notice, Rect2(left, y - 96.0, wide, 82.0))
    # 機体は、膝から下がボタンの後ろへ消える大きさ
    var tall := minf((y - 176.0) / 0.62, size.x / 0.6)
    var head := y - tall * 0.62
    var main := _page == "main"
    if main:
        Parts.Kit.fit(_hero, Rect2((size.x - tall * 0.6) * 0.5, head, tall * 0.6, tall))
        Parts.Kit.fit(_shade, Rect2(0.0, y - 210.0, size.x, 210.0))
        Parts.Kit.fit(_desk, Rect2(0.0, y, size.x, size.y - y))
    else:
        Parts.Kit.fit(_shade, Rect2(0.0, 0.0, size.x, size.y))
    _hero.visible = main
    _desk.visible = main
    var top := 40.0 + maxf(0.0, head - 176.0) * 0.45 if main else 40.0
    Parts.Kit.fit(_title, Rect2(0.0, top, size.x, 104.0))
    Parts.Kit.fit(version_line, Rect2(0.0, top + 104.0, size.x, 32.0))
    queue_redraw()

func _notification(what: int) -> void:
    if what == NOTIFICATION_WM_GO_BACK_REQUEST and is_node_ready():
        _step_back()

## 端末の「戻る」。確認の板、2ページ目の順に、1段ずつ閉じる。
func _step_back() -> void:
    for i in range(get_child_count() - 1, -1, -1):
        var child := get_child(i)
        if child is Parts.Prompt and not child.is_queued_for_deletion():
            child.answer(false)
            return
    if _page != "main":
        _show_page("main")

## 知らせ。空なら消す。
func say(text: String) -> void:
    status.text = text.replace("。", "。\n").strip_edges()
    _notice.visible = not text.is_empty()

func ask(message: String, yes: String, no: String, accepted: Callable, refused := Callable(), danger := false) -> void:
    var prompt := Parts.Prompt.new(message, yes, no, danger)
    prompt.answered.connect(func(agreed: bool) -> void:
        if agreed:
            accepted.call()
        elif refused.is_valid():
            refused.call()
    )
    add_child(prompt)

func _choose_backup(exporting: bool, validation: bool) -> void:
    if busy:
        return
    var archive: String = SeraSave.VALIDATION_ARCHIVE_DIR if validation else SeraSave.ARCHIVE_DIR
    var payload: String = _save_transfer.make_backup(archive, validation) if exporting else ""
    if exporting and payload.is_empty():
        say("書き出せるセーブがありません")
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
        say("書き出しに失敗しました")
        return
    file.store_string(payload)
    file.flush()
    say("セーブをコピーしました" if file.get_error() == OK else "書き出しに失敗しました")
    file.close()

func _read_backup(path: String) -> void:
    var file := FileAccess.open(path, FileAccess.READ)
    if file == null or file.get_length() > _save_transfer.MAX_BYTES:
        say("読み込めないバックアップです")
        return
    var backup: Dictionary = _save_transfer.decode_backup(file.get_as_text())
    file.close()
    if backup.is_empty():
        say("SERAのバックアップではありません")
        return
    var validation: bool = backup["validation"]
    var archive: String = SeraSave.VALIDATION_ARCHIVE_DIR if validation else SeraSave.ARCHIVE_DIR
    var err: Error = _save_transfer.restore_new(backup, archive)
    if err == ERR_ALREADY_EXISTS:
        say("既存セーブがあるため上書きしませんでした")
    elif err != OK:
        say("セーブを復元できませんでした")
    else:
        say("検証セーブを復元しました" if validation else "通常セーブを復元しました")

func _move_tile(updater: Node) -> Button:
    var base: int = load("res://scripts/sera_update_config.gd").BASE
    var action := _tile("引っ越しファイルを\n書き出す", 24, _export_move.bind(base)) if base == OLD_APP else _tile("引っ越しファイルを\n読み込む", 24, _import_move.bind(updater))
    action.name = "MoveApp"
    return action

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
        say("書き出せるセーブがありません" if not Move.has_save() else "引っ越しファイルを作れませんでした")
        return
    _move_dialog("引っ越しファイルを書き出す", FileDialog.FILE_MODE_SAVE_FILE, func(path: String) -> void:
        var file := FileAccess.open(path, FileAccess.WRITE)
        if file == null:
            say("引っ越しファイルを保存できませんでした")
            return
        file.store_buffer(bytes)
        file.flush()
        say("引っ越しファイルを保存しました。新しいアプリで読み込んでください" if file.get_error() == OK else "引っ越しファイルを保存できませんでした")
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
            say("引っ越しファイルとして読み込めませんでした")
        elif Move.has_save():
            _confirm_move(files, updater)
        else:
            _apply_move(files, updater)
    )

func _confirm_move(files: Dictionary, updater: Node) -> void:
    busy = true
    ask("このアプリには、もうセーブがあります。\n引っ越しファイルの内容に入れ替えますか？", "入れ替える", "やめる",
        _apply_move.bind(files, updater), func() -> void: busy = false, true)

func _apply_move(files: Dictionary, updater: Node) -> void:
    # 終わった後は、読み込み済みの古い設定で上書きしないように、操作を止めたまま開き直す
    busy = true
    if Move.apply(files) != OK:
        say("引っ越しできませんでした。前のセーブはそのままです")
        busy = false
        return
    say("引っ越しできました。アプリを開き直してください")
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
        say("オープニングテストの画面を読み込めませんでした")
        busy = false
        return
    var screening_scene := ResourceLoader.load(OPENING_SCREENING, "PackedScene") as PackedScene
    if screening_scene == null or get_tree().change_scene_to_packed(screening_scene) != OK:
        say("オープニングテストを開けませんでした")
        busy = false

func _choose(validation: bool, training_direct: bool = false, high_model: bool = false) -> void:
    if busy:
        return
    busy = true
    if not SeraSave.select_startup_mode(validation, high_model):
        say("セーブ領域を開けませんでした")
        busy = false
        return
    if training_direct:
        if get_tree().change_scene_to_file("res://scenes/main.tscn") != OK:
            say("トレーニングを開けませんでした")
            busy = false
        return
    # 選んだセーブの自機の全身図 → タップで起動 → カメラがNEXUSへ動く。組み立てが済むまでは黒い幕で隠す
    SeraSave.requested_nexus_target = ""
    var transition := NexusTransition.new()
    transition.name = "NexusEntryTransition"
    transition.opening = true
    transition.tree_exited.connect(_nexus_not_opened)
    get_tree().root.add_child(transition)
    transition.run(self, NEXUS_SCENE)

func _nexus_not_opened() -> void:
    # この画面が残っているのは、NEXUSへ移れなかった時だけ
    if is_inside_tree():
        say("NEXUSを開けませんでした")
        busy = false

func _open_scrap_placement() -> void:
    if busy:
        return
    busy = true
    if get_tree().change_scene_to_file(SCRAP_PLACEMENT) != OK:
        say("スクラップ場を開けませんでした")
        busy = false
