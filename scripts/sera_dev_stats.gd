extends CanvasLayer
## 開発用の数字。設定(システム → 描画)の「開発用の数字」で出し入れする。初めは切。切の間は、この節そのものが無い。
## fps と、1コマの時間、計算(CPU)と描く時間(GPU)、描く回数、三角形の数を、半秒ごとに画面の左下へ出す。
## GPU の時間は、測る仕組みが無い機種では 0 になるので「測れません」と出す。
const Typography = preload("res://scripts/sera_labo_round_skin.gd")
const EVERY := 0.5
var label := Label.new()
var views: Array[Viewport] = []
var gaps := PackedFloat32Array()
var last := 0
var left := 0.0
var turn := 0
var worst: Array[Dictionary] = []      # いちばん遅かった半秒を3つ。画面が替わっても残す
var age := 0.0
var heavy := [0.0, 0.0, 0.0, 0.0, 0]      # 計算、物理、描く命令、GPU の合計と、コマの数


func _ready() -> void:
    name = "SeraDevStats"
    layer = 118
    process_mode = Node.PROCESS_MODE_ALWAYS
    process_priority = 9500
    label.mouse_filter = Control.MOUSE_FILTER_IGNORE
    label.add_theme_font_override("font", Typography.equipment_font())
    label.add_theme_font_size_override("font_size", 15)
    label.add_theme_color_override("font_color", Color("#d8f6ff"))
    label.add_theme_color_override("font_outline_color", Color("#0b141b"))
    label.add_theme_constant_override("outline_size", 6)
    label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
    add_child(label)
    label.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
    label.grow_vertical = Control.GROW_DIRECTION_BEGIN
    label.offset_left = 14.0
    label.offset_bottom = -26.0


func _exit_tree() -> void:
    for v in views:
        if is_instance_valid(v):
            RenderingServer.viewport_set_measure_render_time(v.get_viewport_rid(), false)


## アプリを裏に回していた間は、描いていないので数えない。戻った後は、次のコマから測り直す。
## ゲームが本当に止まっていた時間は、前と同じく「最も長い」と「遅い所」に出る。
func _notification(what: int) -> void:
    if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_RESUMED:
        last = 0
        gaps.clear()
        heavy = [0.0, 0.0, 0.0, 0.0, 0]


func _find() -> void:
    var now: Array[Viewport] = [get_tree().root]
    for v in get_tree().root.find_children("*", "SubViewport", true, false):
        now.append(v as Viewport)
    for v in now:
        RenderingServer.viewport_set_measure_render_time(v.get_viewport_rid(), true)
    views = now


func _process(delta: float) -> void:
    var now := Time.get_ticks_usec()
    if last > 0:
        gaps.append((now - last) / 1000.0)
    last = now
    heavy[0] += Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
    heavy[1] += Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0
    for v: Variant in views:
        if not is_instance_valid(v):      # 場面が替わって消えた画面
            continue
        var r: RID = v.get_viewport_rid()
        heavy[2] += RenderingServer.viewport_get_measured_render_time_cpu(r)
        heavy[3] += RenderingServer.viewport_get_measured_render_time_gpu(r)
    heavy[4] += 1
    left -= delta
    if left > 0.0 or gaps.is_empty():
        return
    left = EVERY
    if turn % 4 == 0:
        _find()
    turn += 1
    var sorted := gaps.duplicate()
    sorted.sort()
    var sum := 0.0
    for g in gaps:
        sum += g
    var mean := sum / gaps.size()
    var n := float(heavy[4])
    var gpu: float = heavy[3] / n
    var size: Vector2i = SeraRuntimePerf.get_physical_3d_size()
    age += EVERY
    _remember(mean, sorted[-1], heavy[0] / n, heavy[1] / n, heavy[2] / n, gpu)
    label.text = "%.0f fps | 1コマ %.1f ms | 最も長い %.1f ms\n計算 %.1f | 物理 %.1f | 描く命令 %.1f | GPU %s\n描く回数 %d | 三角形 %d | 画面 %d×%d %d%%" % [
        1000.0 / maxf(mean, 0.01), mean, sorted[-1], heavy[0] / n, heavy[1] / n, heavy[2] / n,
        "%.1f ms" % gpu if gpu > 0.01 else "測れません",
        RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
        RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME),
        size.x, size.y, SeraRuntimePerf.resolution_percent]
    for w in worst:
        label.text += "\n遅い所 %s %.0f fps | 最長 %.0f | 計算 %.0f 物理 %.0f 命令 %.0f GPU %.0f" % [
            w.place, 1000.0 / w.mean, w.long, w.cpu, w.physics, w.draw, w.gpu]
    gaps.clear()
    heavy = [0.0, 0.0, 0.0, 0.0, 0]


## 場面が始まった直後(読み込み)は数えない。場所の名前は、戦闘が Engine の "sera_place" に書いていればそれを、無ければ場面の名前を使う
func _remember(mean: float, longest: float, cpu: float, physics: float, draw: float, gpu: float) -> void:
    var scene: Node = get_tree().current_scene
    var where: String = str(scene.name) if scene != null else "-"
    if where != _scene:
        _scene = where
        age = 0.0
    if age < 6.0 or mean < 18.0:
        return
    var place: String = str(Engine.get_meta("sera_place", "拠点" if where == "CommandNexus" else where))
    for w in worst:
        if w.place == place:      # 同じ所は、いちばん遅い1つだけ残す
            if mean <= w.mean:
                return
            worst.erase(w)
            break
    worst.append({"place": place, "mean": mean, "long": longest, "cpu": cpu, "physics": physics, "draw": draw, "gpu": gpu})
    worst.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return x.mean > y.mean)
    worst.resize(mini(worst.size(), 3))


var _scene := ""
