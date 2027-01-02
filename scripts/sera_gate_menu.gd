extends Control
## 出撃ゲートの選択画面。まず地域を選び、次にその地域のボスを選ぶ。
## 下の LEVELS にあるボスだけは、続けてノーマルかハードを選ぶ。
## どの地域のどのボスも、最初から選べる(進み具合で隠したり閉じたりしない)。
## 地域の分け方は sera_battle_areas.gd、ボスの一覧は command_nexus.gd の BOSS_ENTRIES が決める。
## 絵は assets/ui/areas/地域.webp と assets/ui/bosses/場面名.webp。無い物は、絵を出さずに名前だけ出す。
## 押した場所の判定は、NEXUSのほかの画面と同じく command_nexus.gd から tap() で受け取る。
signal page_changed

const Edition = preload("res://scripts/sera_edition.gd")
const Areas = preload("res://scripts/sera_battle_areas.gd")
const LaboSkin = preload("res://scripts/sera_labo_round_skin.gd")
## 同じ戦闘の通常版 → ハイ版。別の技や構成を持つ派生戦はまとめない。
const HIGH_SCENES := {
    "res://scenes/bittaran_battle.tscn": "res://works_gate/works_slim_bittaran_battle.tscn",
    "res://kite_gate/kite_battle.tscn": "res://kite_gate/kite_fine_battle.tscn",
}

## 難しさを選べるボス。場面と、選んだ難しさを覚えて戦闘に渡す台本(picked と pick を持つ)
const LEVELS := {"res://scenes/bittaran_battle.tscn": preload("res://scripts/bittaran_tuning.gd"),
    "res://works_gate/works_slim_bittaran_battle.tscn": preload("res://scripts/bittaran_tuning.gd"),
    "res://downburst_gate/downburst_battle.tscn": preload("res://downburst_gate/downburst_tuning.gd"),
    "res://gheli_gate/gheli_battle.tscn": preload("res://gheli_gate/gheli_tuning.gd"),
    "res://quadtwin_gate/quadtwin_battle.tscn": preload("res://quadtwin_gate/quadtwin_tuning.gd"),
    "res://kite_gate/kite_battle.tscn": preload("res://kite_gate/kite_tuning.gd"),
    "res://kite_gate/kite_fine_battle.tscn": preload("res://kite_gate/kite_tuning.gd"),
    "res://renso_gate/renso_battle.tscn": preload("res://renso_gate/renso_tuning.gd"),
    "res://quad_gate/quad_battle.tscn": preload("res://quad_gate/quad_duel_tuning.gd"),
    "res://quad_gate/quad_type2_battle.tscn": preload("res://quad_gate/quad_duel_tuning.gd")}
const LEVEL_CARDS := [["normal", "ノーマル", "NORMAL", "標準の強さ"], ["hard", "ハード", "HARD", "一撃が重い。体力も少ない"]]
const EDGE := 16.0         ## 枠の左右の余白
const GAP := 10.0          ## カードの間
const HEAD := 46.0         ## 「エリア選択」の行
const BANNER := 116.0      ## ボス一覧の上の、地域の見出し
const AREA_CARD := Vector2(112.0, 176.0)  ## カードの高さの下限と上限
const BOSS_CARD := Vector2(112.0, 172.0)
const NAME_SIZE := 28
const CODE_SIZE := 16
const NOTE_SIZE := 17
const TAP_GUARD_MS := 260  ## 地域を押した指で、続けてボスまで押さないための間
const INK := Color("#0b1722")

var chosen := ""           ## 開いている地域。空なら地域の一覧
var _bosses := false       ## ボスの一覧を出しているか
var _group: Dictionary = {}   ## 開いている地域の中身
var _boss: Dictionary = {}    ## 難しさを選んでいるボス。空なら、地域かボスの一覧
var _groups: Array[Dictionary] = []
var _cards: Array[Dictionary] = []
var _pictures: Dictionary = {}
var _heading: Label
var _banner: Dictionary = {}
var _back: Panel
var _switched_at := -TAP_GUARD_MS
var _tween: Tween


func setup(entries: Array) -> void:
    name = "GateMenu"
    mouse_filter = MOUSE_FILTER_IGNORE
    visible = false
    var others: Dictionary = {"id": "", "name": "その他", "code": "OTHERS", "bosses": []}
    for area in Areas.AREAS:
        _groups.append({"id": area["id"], "name": area["name"], "code": area["code"], "bosses": []})
        _want(_area_path(area["id"]))
    if Edition.demo():
        entries = entries.filter(func(entry: Dictionary) -> bool: return entry["scene"] in Edition.DEMO_BATTLES)
    # 収録されている両版が揃った時だけ、起動モードと違う方を外す。
    var hidden_scenes: Dictionary = {}
    if not SeraSave.validation_mode:
        var available: Dictionary = {}
        for entry in entries:
            available[entry["scene"]] = true
        for low: String in HIGH_SCENES:
            var high: String = HIGH_SCENES[low]
            if available.has(low) and available.has(high):
                hidden_scenes[low if SeraSave.high_model_mode else high] = true
    for entry in entries:
        if hidden_scenes.has(entry["scene"]):
            continue
        var home := others
        for group in _groups:
            if group["id"] == Areas.BOSSES.get(entry["scene"], ""):
                home = group
        var words: PackedStringArray = str(entry["name"]).split("/")
        home["bosses"].append({"name": words[0].strip_edges(), "code": words[words.size() - 1].strip_edges(),
            "scene": entry["scene"]})
        _want(_boss_path(entry["scene"]))
    if not others["bosses"].is_empty():
        _groups.append(others)


func open() -> void:
    visible = true
    _show_areas()


func close() -> void:
    visible = false


## 今の画面を並べるのに要る高さ。room は使える高さ。
func wanted_height(header: float, room: float) -> float:
    var top := header + (BANNER + 24.0 if _bosses else HEAD)
    var limit := BOSS_CARD if _bosses else AREA_CARD
    var count := maxf(1.0, float(_cards.size()))
    var tall := clampf((room - top - EDGE + GAP) / count - GAP, limit.x, limit.y)
    return top + (tall + GAP) * count - GAP + EDGE


func arrange(header: float, frame: Vector2) -> void:
    position = Vector2.ZERO
    size = frame
    var width := frame.x - EDGE * 2.0
    var top := header + HEAD
    if _heading != null:
        _heading.position = Vector2(EDGE, header)
        _heading.size = Vector2(width, HEAD)
    if _bosses:
        top = header + BANNER + 24.0
        _place(_banner, Rect2(EDGE, header + 12.0, width, BANNER))
        _back.position = Vector2(width - 184.0, (BANNER - 58.0) * 0.5)
        _back.size = Vector2(172.0, 58.0)
    var count := maxf(1.0, float(_cards.size()))
    var tall := (frame.y - top - EDGE + GAP) / count - GAP
    for i in _cards.size():
        _place(_cards[i], Rect2(EDGE, top + (tall + GAP) * float(i), width, tall))


## 押した所を調べる。ボスを選んだ時だけ、その戦闘の場面を返す。
func tap(local: Vector2) -> String:
    if Time.get_ticks_msec() - _switched_at < TAP_GUARD_MS:
        return ""
    if _bosses:
        var panel: Panel = _banner["panel"]
        if Rect2(panel.position + _back.position, _back.size).grow(8.0).has_point(local):
            step_back()
            return ""
    for card in _cards:
        var panel: Panel = card["panel"]
        if Rect2(panel.position, panel.size).has_point(local):
            if card.has("level"):
                LEVELS[card["scene"]].pick(card["level"])
                return str(card["scene"])
            if card.has("boss"):
                if not LEVELS.has(card["scene"]):
                    return str(card["scene"])
                if Edition.demo():
                    _group = card["group"]
                _show_levels(card["boss"])
                return ""
            _show_bosses(card["group"])
            return ""
    return ""


## 難しさからボスの一覧へ、ボスの一覧から地域の一覧へ戻る。戻る先が無ければ false。
func step_back() -> bool:
    if not visible or not _bosses:
        return false
    if not _boss.is_empty():
        if Edition.demo():
            _show_areas()
        else:
            _show_bosses(_group)
        return true
    _show_areas()
    return true


func _show_areas() -> void:
    _clear()
    var heading := "体験版  /  ボス選択" if Edition.demo() else "エリア選択  /  SELECT AREA"
    _heading = _text(self, heading, LaboSkin.title_font(), NOTE_SIZE, Color("#b7cbd6"))
    _heading.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    if Edition.demo():
        # 各地域の背景と難易度の選択を残し、体験版は収録順に直接並べる。
        for scene: String in Edition.DEMO_BATTLES:
            for area in _groups:
                for entry in area["bosses"]:
                    if entry["scene"] != scene:
                        continue
                    var row := _card(_picture(_area_path(area["id"])), entry["name"], entry["code"],
                        "難易度選択  >" if LEVELS.has(scene) else "出撃  >")
                    row["group"] = area
                    row["scene"] = scene
                    row["boss"] = entry
                    _stand(row, scene)
                    _cards.append(row)
        _turned()
        return
    for group in _groups:
        var card := _card(_picture(_area_path(group["id"])), str(group["name"]), str(group["code"]),
            "ボス  %d体" % group["bosses"].size())
        card["group"] = group
        for boss in group["bosses"]:
            _stand(card, str(boss["scene"]))
        _cards.append(card)
    _turned()


func _show_bosses(group: Dictionary) -> void:
    _clear()
    _bosses = true
    _group = group
    chosen = str(group["id"])
    var view := _picture(_area_path(chosen))
    _head(view, str(group["name"]), str(group["code"]), "<  エリア選択")
    var index := 0
    for boss in group["bosses"]:
        var card := _card(_backing(view, index), str(boss["name"]), str(boss["code"]), "出撃  >")
        card["scene"] = boss["scene"]
        card["boss"] = boss
        _stand(card, str(boss["scene"]))
        _cards.append(card)
        index += 1
    _turned()


func _show_levels(boss: Dictionary) -> void:
    var group := _group
    _clear()
    _bosses = true
    _group = group
    _boss = boss
    chosen = str(group["id"])
    var view := _picture(_area_path(chosen))
    _head(view, str(boss["name"]), str(boss["code"]), "<  ボス選択")
    var last: String = LEVELS[boss["scene"]].picked()
    var index := 0
    for level in LEVEL_CARDS:
        var card := _card(_backing(view, index), level[1], level[2],
            "出撃  >" + ("      前回の選択" if level[0] == last else ""), level[3])
        card["scene"] = boss["scene"]
        card["level"] = level[0]
        _stand(card, str(boss["scene"]))
        _cards.append(card)
        index += 1
    _turned()


## 一覧の上の見出しと、その右の「戻る」
func _head(view: Texture2D, title: String, code: String, back: String) -> void:
    _banner = _card(view, title, code, "")
    _back = Panel.new()
    _back.mouse_filter = MOUSE_FILTER_IGNORE
    _back.add_theme_stylebox_override("panel", LaboSkin.style("normal"))
    (_banner["panel"] as Panel).add_child(_back)
    var words := _text(_back, back, LaboSkin.title_font(), NOTE_SIZE, Color("#d7e6ed"))
    words.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
    words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    words.vertical_alignment = VERTICAL_ALIGNMENT_CENTER


## 同じ景色でも、カードごとに見える所をずらす
func _backing(view: Texture2D, index: int) -> Texture2D:
    if view == null:
        return null
    var part := AtlasTexture.new()
    part.atlas = view
    var cut := Vector2(view.get_width() * 0.72, view.get_height() * 0.72)
    part.region = Rect2(Vector2((view.get_width() - cut.x) * fmod(0.62 * float(index), 1.0), view.get_height() - cut.y), cut)
    return part


func _clear() -> void:
    for child in get_children():
        remove_child(child)
        child.queue_free()
    _cards.clear()
    _banner = {}
    _heading = null
    _back = null
    _bosses = false
    _group = {}
    _boss = {}
    chosen = ""


func _turned() -> void:
    _switched_at = Time.get_ticks_msec()
    page_changed.emit()
    if _tween != null:
        _tween.kill()
    modulate.a = 0.25
    _tween = create_tween()
    _tween.tween_property(self, "modulate:a", 1.0, 0.14)


# ---- 部品 ----

func _card(view: Texture2D, title: String, code: String, note: String, about: String = "") -> Dictionary:
    var panel := Panel.new()
    panel.mouse_filter = MOUSE_FILTER_IGNORE
    panel.clip_contents = true
    panel.add_theme_stylebox_override("panel", LaboSkin.card_style("normal"))
    add_child(panel)
    var scenery := _image(panel, view, TextureRect.STRETCH_KEEP_ASPECT_COVERED)
    var shade := _image(panel, _shade(), TextureRect.STRETCH_SCALE)
    var line := Panel.new()
    line.mouse_filter = MOUSE_FILTER_IGNORE
    line.add_theme_stylebox_override("panel", _outline())
    line.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
    panel.add_child(line)
    var card := {"panel": panel, "scenery": scenery, "shade": shade, "stands": [],
        "title": _text(panel, title, LaboSkin.title_font(), NAME_SIZE, Color("#f2f8fa")),
        "code": _text(panel, code, LaboSkin.tracked_display_font(), CODE_SIZE, Color("#b9d0da")), "about": null, "note": null}
    if not about.is_empty():
        card["about"] = _text(panel, about, LaboSkin.title_font(), NOTE_SIZE, Color("#d7e6ed"))
    if not note.is_empty():
        card["note"] = _text(panel, note, LaboSkin.title_font(), NOTE_SIZE, Color("#8fe3e6"))
    return card


func _place(card: Dictionary, at: Rect2) -> void:
    var panel: Panel = card["panel"]
    panel.position = at.position
    panel.size = at.size
    for key in ["scenery", "shade"]:
        var image: TextureRect = card[key]
        image.position = Vector2(3.0, 3.0)
        image.size = at.size - Vector2(6.0, 6.0)
    # 左に名前、右に機体。名前の行は、カードの高さの中央にそろえる
    var rows := [[card["title"], 38.0], [card["code"], 26.0], [card["about"], 28.0], [card["note"], 30.0]]
    var total := 0.0
    for row in rows:
        total += row[1] if row[0] != null else 0.0
    var y := (at.size.y - total) * 0.5
    for row in rows:
        if row[0] == null:
            continue
        var label: Label = row[0]
        label.position = Vector2(20.0, y)
        label.size = Vector2(at.size.x - 40.0, row[1])
        label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
        y += row[1]
    var stands: Array = card["stands"]
    if stands.is_empty():
        return
    var left := maxf(236.0, at.size.x * 0.38)
    var slot := (at.size.x - left - 14.0) / float(stands.size())
    var foot := at.size.y - 12.0
    for i in stands.size():
        var image: TextureRect = stands[i]
        var real := image.texture.get_size()
        var fit := minf((slot - 4.0) / real.x, (at.size.y - 24.0) * (0.80 if stands.size() > 1 else 1.0) / real.y)
        image.size = real * fit
        image.position = Vector2(left + slot * (float(i) + 0.5) - image.size.x * 0.5, foot - image.size.y)


func _stand(card: Dictionary, scene: String) -> void:
    var picture := _picture(_boss_path(scene))
    if picture != null:
        card["stands"].append(_image(card["panel"], picture, TextureRect.STRETCH_SCALE))


func _image(parent: Control, picture: Texture2D, mode: TextureRect.StretchMode) -> TextureRect:
    var image := TextureRect.new()
    image.mouse_filter = MOUSE_FILTER_IGNORE
    image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    image.stretch_mode = mode
    image.texture = picture
    parent.add_child(image)
    return image


func _text(parent: Control, words: String, font: Font, size_px: int, color: Color) -> Label:
    var label := Label.new()
    label.mouse_filter = MOUSE_FILTER_IGNORE
    label.text = words
    label.add_theme_font_override("font", font)
    label.add_theme_font_size_override("font_size", size_px)
    label.add_theme_color_override("font_color", color)
    parent.add_child(label)
    return label


static var _shade_cache: GradientTexture2D
static var _outline_cache: StyleBoxTexture


## 名前の後ろだけを暗くする
static func _shade() -> GradientTexture2D:
    if _shade_cache == null:
        var ramp := Gradient.new()
        ramp.offsets = PackedFloat32Array([0.0, 0.30, 0.62, 1.0])
        ramp.colors = PackedColorArray([Color(INK, 0.90), Color(INK, 0.78), Color(INK, 0.16), Color(INK, 0.06)])
        _shade_cache = GradientTexture2D.new()
        _shade_cache.gradient = ramp
        _shade_cache.width = 128
        _shade_cache.height = 4
    return _shade_cache


static func _outline() -> StyleBoxTexture:
    if _outline_cache == null:
        _outline_cache = LaboSkin.card_style("hover").duplicate() as StyleBoxTexture
        _outline_cache.draw_center = false
        _outline_cache.set_texture_margin_all(8.0)
    return _outline_cache


static func _area_path(id: String) -> String:
    return "res://assets/ui/areas/%s.webp" % id


static func _boss_path(scene: String) -> String:
    return "res://assets/ui/bosses/%s.webp" % scene.get_file().trim_suffix(".tscn").trim_suffix("_battle")


## NEXUSを開く間に裏で読み始め、ゲートに着いた時に受け取る
func _want(path: String) -> void:
    if ResourceLoader.exists(path):
        ResourceLoader.load_threaded_request(path)
        _pictures[path] = null


func _picture(path: String) -> Texture2D:
    if not _pictures.has(path):
        return null
    if _pictures[path] == null:
        _pictures[path] = ResourceLoader.load_threaded_get(path) as Texture2D
    return _pictures[path]
