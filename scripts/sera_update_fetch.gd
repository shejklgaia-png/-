extends Node
## 更新データを、切れた所から続けて落とす。全体の時間では打ち切らず、進まない時間だけを見る。
## 更新の係(sera_in_app_update.gd)はAPK本体の中にあって、アプリ内の更新では替わらない。だから、落とす所だけを起動画面の側で行う。
## 確かめと適用は、更新の係の今までの処理(_stage と _apply_staged_update)に渡す。署名と中身を確かめる決まりは変えない。
signal news(text: String)
const CHUNK := 2 * 1024 * 1024      # 1回に取る大きさ。切れても、失うのはこの分まで
const STALL := 25.0                 # 1バイトも進まない時に、つなぎ直すまでの秒
const TRIES := 6                    # 続けて進まなかった回数。1つでも取れたら数え直す
const SPARE := 8 * 1024 * 1024      # 空き容量の余裕
const NAME := "SeraUpdateFetch"
var controller: Node
var screen: Control                 # 起動画面。落とし終えた時に、ここにいなければ再起動しない
var url := ""
var wait := 1.5                     # つなぎ直すまでの秒(回数を重ねるほど延ばす)
var _part := ""
var _need := 0
var _have := 0
var _fails := 0
var _why := ""

static func mb(bytes: int) -> String:
    return "%.1f" % (bytes / 1048576.0)

func start(manager: Node, feed: String) -> void:
    controller = manager
    if controller.busy or controller.restarting or controller.proposed.is_empty():
        queue_free()
        return
    var plan: Dictionary = controller.proposed
    url = feed + str(plan.pack)
    _need = int(plan.bytes)
    # 続きは、同じ中身の物だけ。名前に中身の印(SHA-256の頭)を入れる
    DirAccess.make_dir_recursive_absolute(controller.ROOT)
    _part = "%s/fetch-%s.part" % [controller.ROOT, str(plan.sha).left(16)]
    for file in DirAccess.get_files_at(controller.ROOT):
        if file.begins_with("fetch-") and file != _part.get_file():
            DirAccess.remove_absolute(str(controller.ROOT).path_join(file))
    _have = _size()
    if _have > _need:
        DirAccess.remove_absolute(_part)
        _have = 0
    if not _room():
        queue_free()
        return
    controller.busy = true
    _fails = 0
    _run()

func _size() -> int:
    var f := FileAccess.open(_part, FileAccess.READ)
    return 0 if f == null else f.get_length()

func _room() -> bool:
    var dir := DirAccess.open(controller.ROOT)
    var free := 0 if dir == null else dir.get_space_left()
    var short := _need - _have + SPARE - free
    if free > 0 and short > 0:
        news.emit("スマホの空き容量が足りません。あと %s MB空けて、もう一度押してください" % mb(short))
        return false
    return true

func _run() -> void:
    while _have < _need:
        news.emit("更新データをダウンロード中… %s / %s MB" % [mb(_have), mb(_need)])
        var got: int = await _piece()
        if not is_inside_tree():
            return
        if got > 0:
            _have += got
            _fails = 0
        elif got < 0:
            _stop(_why)
            return
        else:
            _fails += 1
            if _fails >= TRIES:
                _stop("%s。%s / %s MBまで保存しました。もう一度押すと、続きから始めます" % [_why, mb(_have), mb(_need)])
                return
            news.emit("つなぎ直しています… %s / %s MB" % [mb(_have), mb(_need)])
            await get_tree().create_timer(wait * _fails, true).timeout
    news.emit("更新データを確かめています…")
    await get_tree().process_frame
    controller.busy = false
    DirAccess.remove_absolute(controller.TEMP)
    if DirAccess.rename_absolute(_part, controller.TEMP) == OK and controller._stage(controller.offered_raw):
        if is_instance_valid(screen) and screen.is_inside_tree():
            controller._apply_staged_update()
        # 遊んでいる途中なら再起動しない。次にアプリを開いた時に入る
    else:
        news.emit("落とした更新データが壊れていました。もう一度押すと、最初から落とします")
    queue_free()

func _stop(text: String) -> void:
    controller.busy = false
    news.emit(text)
    queue_free()

## 1つ分を取って書き足す。取れた大きさ、進まなければ 0、続けられなければ -1
func _piece() -> int:
    var last := mini(_have + CHUNK, _need) - 1
    var net := HTTPRequest.new()
    net.max_redirects = 0
    net.use_threads = false          # 別の流れで動かすと、止まった通信を取り消す時に、画面ごと固まる
    net.download_chunk_size = 1048576
    net.timeout = 0.0
    net.body_size_limit = CHUNK
    add_child(net)
    var box := {}
    net.request_completed.connect(func(result: int, code: int, _h: PackedStringArray, body: PackedByteArray) -> void:
        box.merge({"result": result, "code": code, "body": body}))
    if net.request(url, PackedStringArray(["Range: bytes=%d-%d" % [_have, last]])) != OK:
        net.queue_free()
        _why = "更新サーバーにつながりません"
        return 0
    var still := 0.0
    var seen := 0
    var clock := Time.get_ticks_msec()
    while box.is_empty():
        await get_tree().process_frame
        var now := Time.get_ticks_msec()
        var bytes := net.get_downloaded_bytes()
        # 画面が消えていた間は、コマが止まる。その分は、進まなかった時間に数えない
        still = 0.0 if bytes > seen else still + minf((now - clock) / 1000.0, 0.5)
        clock = now
        if bytes > seen:
            seen = bytes
            news.emit("更新データをダウンロード中… %s / %s MB" % [mb(_have + seen), mb(_need)])
        if still > STALL:
            net.cancel_request()
            net.queue_free()
            _why = "通信が止まりました"
            return 0
    net.queue_free()
    if int(box.result) != HTTPRequest.RESULT_SUCCESS:
        _why = "通信が切れました" if seen > 0 else "更新サーバーにつながりません"
        return 0
    if int(box.code) != 206:
        _why = "更新サーバーが混み合っています(%d)" % int(box.code)
        return 0
    var body: PackedByteArray = box.body
    if body.size() != last - _have + 1:
        _why = "通信が切れました"
        return 0
    var f := FileAccess.open(_part, FileAccess.READ_WRITE if FileAccess.file_exists(_part) else FileAccess.WRITE)
    if f == null:
        _why = "スマホに保存できません。空き容量を確かめてください"
        return -1
    f.seek(_have)
    f.store_buffer(body)
    f.flush()
    var ok := f.get_error() == OK
    f.close()
    if not ok or _size() != last + 1:
        _why = "スマホに保存できません。空き容量を確かめてください"
        return -1
    return body.size()
