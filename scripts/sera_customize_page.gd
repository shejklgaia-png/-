extends Control
## カスタマイズ画面の1ページ。機体・パーツ・武装・コンボ・塗装が、これを土台にする。
## 枠（sera_customize_sheet.gd）が、開閉・タッチ・装着・元に戻す・カメラを受け持つ。
## 3Dを見せるページは stage() に枠を返す。そこだけ塗らずに、後ろのNEXUSの映像を見せる。
##
const Parts = preload("res://scripts/sera_customize_parts.gd")
const Tiles = preload("res://scripts/sera_customize_tiles.gd")
const IconAtlas = preload("res://scripts/sera_item_icons.gd")
const LaboSkin = preload("res://scripts/sera_labo_round_skin.gd")
const Pen = Tiles.Pen
const SIDE := 14.0
const GAP := 8.0
var sheet: Control
var reel: Tiles.Reel # 上下に流す一覧。無いページでは null
var search := "" # 検索している語
var room := Rect2() # ページが使える範囲。帯と下の列より上

var _art: Dictionary = {} # 絵の名前 → 絵。カスタマイズを離れる時に手放す
var _loading: Dictionary = {}


func install(owner: Control) -> void:
    set_process(false)
    sheet = owner
    mouse_filter = Control.MOUSE_FILTER_IGNORE
    hide()
    build()


# ---- ページごとに決めること

func build() -> void: pass
func enter() -> void: pass ## 開いた時
func leave() -> void: pass ## 離れた時
func lay() -> void: pass ## 大きさが決まった時。部品を room の中に置く
func sync() -> void: pass ## 装備・塗装・コンボが変わった時
func undone(_last: Dictionary) -> void: pass ## 1手戻した後
func tick(_delta: float) -> void: pass
func stage() -> Rect2: return Rect2() ## 3Dを見せる枠
func frame() -> Rect2: return stage() ## そのうち、機体を収める所
func focus() -> String: return "" ## 3Dで寄る部位。空は全身
func caption() -> String: return "カスタマイズ"
func hint() -> String: return ""
func can_search() -> bool: return false
func step_back() -> bool: return false ## 1段戻れたら true
func tap_stage(_point: Vector2) -> void: pass ## 3Dを軽く押した
func grab(_point: Vector2) -> bool: return false ## つまみを握った
func pull(_point: Vector2) -> void: pass
func let_go() -> void: pass


# ---- 共通の部品

func reel_on(make: Callable, bind: Callable) -> void:
    reel = Tiles.Reel.new()
    reel.make = make
    reel.bind = bind
    add_child(reel)


func command(icon: String, title: String, action: Callable) -> Tiles.Command:
    var button := Tiles.Command.new()
    button.icon = icon
    button.title = title
    button.action = action
    add_child(button)
    return button


static func fit(node: Control, area: Rect2) -> void:
    node.position = area.position
    if node.size != area.size:
        node.size = area.size
        node.queue_redraw()


## 同じ大きさの升目に並べ、使った高さを返す。左手用では並べ替えない（場所を覚えて使うため）。
static func tile(nodes: Array, area: Rect2, columns: int, height: float, gap := 6.0) -> float:
    var width := (area.size.x - gap * (columns - 1)) / columns
    for i in range(nodes.size()):
        fit(nodes[i], Rect2(area.position + Vector2(i % columns, floori(float(i) / columns))
            * Vector2(width + gap, height + gap), Vector2(width, height)))
    return ceilf(float(nodes.size()) / columns) * (height + gap) - gap


# ---- 絵。見えている分だけを、画面を止めずに読む

## まだ読めていなければ絵の無いまま描き、読めたら各タイルへ配る。
func show_art(node: Control, path: String) -> void:
    node.set_meta("art", path)
    node.set("art", _art.get(path))
    if not path.is_empty() and not _art.has(path) and not _loading.has(path) and (
            ResourceLoader.exists(path)) and ResourceLoader.load_threaded_request(path) == OK:
        _loading[path] = true
        set_process(true)


func show_icon(node: Control, id: String, large := false) -> void:
    show_art(node, IconAtlas.bare_icon_path(id, large))


## タブを離れた後も開始済みの要求は回収し、未表示の画像を保持しない。
func _process(_delta: float) -> void:
    var came := false
    for path: String in _loading.keys():
        var state := ResourceLoader.load_threaded_get_status(path)
        if state == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
            continue
        _loading.erase(path)
        if state == ResourceLoader.THREAD_LOAD_LOADED:
            var texture := ResourceLoader.load_threaded_get(path)
            if is_visible_in_tree():
                _art[path] = texture
                came = true
    if _loading.is_empty():
        set_process(false)
    if came:
        for node: Control in get_children() + (reel.canvas.get_children() if reel != null else []):
            if node.has_meta("art") and node.get("art") == null and _art.has(node.get_meta("art")):
                node.set("art", _art[node.get_meta("art")])
                node.queue_redraw()


func forget() -> void:
    _art.clear()
    for node: Control in get_children() + (reel.canvas.get_children() if reel != null else []):
        if node.has_meta("art"):
            node.set("art", null)


# ---- 一覧

## 何も並べられない時の案内。次に押す所を示す。
func notice(text: String, button: String, action: Callable) -> void:
    var words := Tiles.Note.new()
    words.say(text)
    var width := reel.size.x
    reel.fix(words, Rect2(24.0, reel.size.y * 0.3, width - 48.0, 84.0))
    if not button.is_empty():
        var go := Tiles.Command.new()
        go.title = button
        go.action = action
        reel.fix(go, Rect2((width - 400.0) * 0.5, reel.size.y * 0.3 + 100.0, 400.0, 76.0))
    reel.finish(maxf(reel.size.y, reel.size.y * 0.3 + 180.0))


func heading(title: String, y: float) -> float:
    var line := Tiles.Heading.new()
    line.title = title
    reel.fix(line, Rect2(0.0, y, reel.size.x, Tiles.Heading.HEIGHT))
    return y + Tiles.Heading.HEIGHT + 6.0


## 3Dを見せる枠だけを残して塗る。
func draw_floor() -> void:
    var hole := stage()
    var whole := Rect2(Vector2.ZERO, size)
    var pieces: Array[Rect2] = [whole]
    if hole.has_area():
        pieces = [Rect2(0.0, 0.0, size.x, hole.position.y),
            Rect2(0.0, hole.end.y, size.x, size.y - hole.end.y),
            Rect2(0.0, hole.position.y, hole.position.x, hole.size.y),
            Rect2(hole.end.x, hole.position.y, size.x - hole.end.x, hole.size.y)]
    for piece in pieces:
        if piece.has_area():
            draw_rect(piece, Tiles.FLOOR)


## 指の下にある部品。一覧の中は、見えている所だけ。
func tile_at(point: Vector2) -> Tiles.Tile:
    if reel != null and reel.visible and reel.get_global_rect().has_point(point):
        return pick(reel.canvas.get_children(), point)
    return pick(get_children(), point)


static func pick(nodes: Array, point: Vector2) -> Tiles.Tile:
    for i in range(nodes.size() - 1, -1, -1):
        var node: Node = nodes[i]
        if node is Tiles.Tile and node.is_visible_in_tree() and node.get_global_rect().has_point(point):
            return node
    return null
