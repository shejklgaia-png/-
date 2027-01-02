extends Control
## One 16:9 design space. The room retains its authored centre 720 px,
## the two side panels disappear when a full-width battle starts.
const LaboSkin = preload("res://scripts/sera_labo_round_skin.gd")
const Edition = preload("res://scripts/sera_edition.gd")
const WIDTH := 2276.0
const EDGE := 778.0
const HEIGHT := 1280.0
const LIGHT := Color("#edf5fa")
const SOFT := Color("#9db4c3")
const LINE := Color("#304855")
const INK := Color("#07131e")
const SURFACE := Color("#112431")
const CYAN := Color("#74eae1")
const AMBER := Color("#ffc874")
const NAV := ["DEPLOYMENT", "CUSTOMIZE", "SYSTEM"]
const JP := ["出撃ゲート", "カスタマイズ", "システム"]
const BACKDROP = preload("res://assets/ui/areas/skyway.webp")
const LOGO = preload("res://assets/title/sera_logo.png")
var host: Node
var _last: Array = []
var _area := ""
var _font: Font
var _title: Font
var _digits: Font
var _pad: Dictionary
var pause_hint := Rect2()
var _prompt := false
var _normal := false
var _branch := false

func bind(layer_node: Node) -> void:
    host = layer_node
    mouse_filter = MOUSE_FILTER_IGNORE
    set_anchors_and_offsets_preset(PRESET_FULL_RECT)
    _font = LaboSkin.ui_font()
    _title = LaboSkin.title_font()
    _digits = LaboSkin.tracked_data_font()
    refresh()

func refresh() -> void:
    _last = []
    queue_redraw()

func sync() -> void:
    var menu: RefCounted = host.menu
    var now := [host.in_battle, host.paused_here, host.pause_row, host.using_pad, host.playstation]
    if host.in_battle:
        var live: bool = host.guide_mode != 2 and not host.paused_here and host.combat.live()
        _prompt = live and (host.guide_mode == 1 or host.guide_time > 0.0)
        _normal = false
        _branch = false
        if live:
            var touch: Control = host.combat.world.touch_ui
            _normal = touch.combo_visible and touch.combo_normal_ready
            _branch = touch.combo_visible and touch.combo_flick_ready
        now.append_array([_prompt, _normal, _branch, host.guide_mode, host.large_hud])
    else:
        _area = menu.state()
        now.append_array([_area, menu.hover, menu.point, menu.down, menu.pointer, menu.row, menu.page_id])
    if now != _last:
        _last = now
        queue_redraw()

func _line(x: float, y: float, w: float, tone: Color = LINE) -> void:
    draw_rect(Rect2(x, y, w, 2), tone)

func _text(x: float, y: float, words: String, px: int, tone: Color = LIGHT,
        font: Font = null, width: float = -1.0, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> void:
    var face := font if font != null else _font
    draw_string(face, Vector2(x, y + face.get_ascent(px)), words, align, width, px, tone)

func _cap(x: float, y: float, words: String) -> void:
    draw_rect(Rect2(x, y + 3, 7, 24), CYAN)
    _text(x + 23, y, words, 24, CYAN, _digits)

func _binding(x: float, y: float, button: String, meaning: String) -> void:
    draw_rect(Rect2(x, y, 178, 58), Color("#1b3848"))
    _text(x, y + 9, button, 27, CYAN, _title, 178, HORIZONTAL_ALIGNMENT_CENTER)
    _text(x + 204, y + 9, meaning, 29, LIGHT, _font, 418)

func _combat_rows() -> Array:
    return [[_pad.stick, "移動"], [_pad.attack, "攻撃・連撃"], [_pad.dodge, "回避・段差越え"],
        [_pad.guard, "ガード（長押し）"], [_pad.bash, "盾を構えてバッシュ"],
        [_pad.branch, "方向派生・溜め"], [_pad.flick, "フリック派生"], [_pad.lock, "部位変更（手動時）"]]

func _nav_rect(i: int) -> Rect2:
    return Rect2(82, 455 + 132 * i, 616, 112)

func shortcut(at: Vector2) -> bool:
    if _area == "START" and not Edition.demo() and Rect2(82, 632, 612, 58).has_point(at):
        host.menu.start_game(true)
        return true
    if host.in_battle or _area != "NEXUS":
        return false
    for i in NAV.size():
        if _nav_rect(i).has_point(at):
            host.menu.enter(NAV[i])
            return true
    return false

func _navigation() -> void:
    var overview := _area == "NEXUS"
    var name := {"START":"起動", "NEXUS":"ネクサス", "CUSTOMIZE":"カスタマイズ",
        "DEPLOYMENT":"出撃ゲート", "SYSTEM":"システム", "BASE":"ベース",
        "TRAINING":"トレーニング", "DATA ARCHIVE":"アーカイブ"}
    _cap(82, 324, "NAVIGATION" if overview else "CURRENT AREA")
    if overview:
        for i in NAV.size():
            var at := _nav_rect(i)
            draw_rect(at, SURFACE)
            draw_rect(Rect2(at.position, Vector2(5, at.size.y)), CYAN if i == 0 else LINE)
            _text(110, at.position.y + 16, JP[i], 34, LIGHT, _title)
            _text(110, at.position.y + 64, NAV[i], 19, SOFT, _digits)
            _text(478, at.position.y + 34, [_pad.ok, _pad.x, _pad.y][i], 30, CYAN, _title, 176, HORIZONTAL_ALIGNMENT_RIGHT)
    else:
        _text(82, 380, str(name.get(_area, "準備中")), 53, LIGHT, _title)
        _line(82, 483, 612)
        if _area == "DEPLOYMENT":
            var cards: Array = host.menu._cards()
            var index: int = host.menu.row
            if index >= 0 and index < cards.size():
                var item: Dictionary = cards[index]
                _text(82, 535, "%02d    /    %02d" % [index + 1, cards.size()], 32, AMBER, _digits)
                _text(82, 600, str(item["title"].text), 36, LIGHT, _title, 610)
                _text(82, 664, str(item["code"].text), 21, SOFT, _digits, 610)
        elif _area == "START":
            _binding(82, 552, _pad.ok, "はじめる" if Edition.demo() else "ローポリ版で開始")
            if not Edition.demo():
                _binding(82, 632, _pad.x, "ハイポリ版で開始")
            _binding(82, 632 if Edition.demo() else 712, _pad.full, "全画面切替")
        elif _area != "":
            _binding(82, 552, _pad.ok, "決定・長押しでドラッグ")
            _binding(82, 632, _pad.back, "戻る")
            if _area == "CUSTOMIZE":
                _binding(82, 712, _pad.tabs, "タブ切替")
                _binding(82, 792, _pad.scroll, "一覧をスクロール")
    _line(82, 1052, 612)
    _text(82, 1090, "WINDOWS    /    " + ("TRIAL" if Edition.demo() else "STANDARD"), 24, CYAN, _digits)
    var build := str(ProjectSettings.get_setting("application/config/version", ""))
    _text(82, 1141, ("体験版     7戦 ・ 3機体" if Edition.demo() else "通常版") + "     " + build, 27, LIGHT)

func _side_panels() -> void:
    for start: float in [0.0, WIDTH - EDGE]:
        draw_rect(Rect2(start, 0, EDGE, HEIGHT), INK)
        for i in 19:
            var y := i * 72.0
            _line(start, y, EDGE, Color(0.6, 0.83, 0.91, 0.025))
        draw_texture_rect_region(BACKDROP, Rect2(start, 858, EDGE, 422),
            Rect2(0 if start == 0 else 518, 0, 442, 240), Color(0.55, 0.82, 0.91, 0.15))
    for x in [EDGE - 3.0, WIDTH - EDGE]:
        draw_rect(Rect2(x, 0, 3, HEIGHT), LINE)
        draw_rect(Rect2(x, 60, 3, 90), CYAN)
    var fit := minf(483.0 / LOGO.get_width(), 142.0 / LOGO.get_height())
    draw_texture_rect(LOGO, Rect2(Vector2(82, 91), LOGO.get_size() * fit), false)
    _navigation()
    _cap(1580, 92, "BATTLE CONTROLS")
    var rows := _combat_rows()
    for i in rows.size():
        _binding(1580, 180 + i * 88, rows[i][0], rows[i][1])
    _line(1580, 915, 614)
    _binding(1580, 964, _pad.pause, "戦闘中に一時停止")
    _text(1580, 1100, "INPUT", 22, AMBER, _digits)
    var device := str(host.device_name) if host.using_pad else "KEYBOARD  /  MOUSE"
    _text(1580, 1140, device.left(34), 27, LIGHT, _title, 615)
    if host.menu.pointer or host.menu.hover.has_area():
        var bounds: Rect2 = host.menu.hover
        bounds.position.x += EDGE
        if bounds.has_area():
            draw_rect(bounds.grow(1), CYAN, false, 5.0)
        if host.menu.pointer and _area not in ["", "START"]:
            var p: Vector2 = host.menu.point + Vector2(EDGE, 0)
            draw_circle(p, 17, Color("#081625"), false, 8, true)
            draw_circle(p, 17, AMBER if host.menu.down else CYAN, false, 4, true)
            draw_circle(p, 4, LIGHT, true, -1.0, true)

func _pause_box(row: int) -> Rect2:
    return Rect2(368, 456 + 117 * row, 648, 96)

func pause_hit(at: Vector2) -> int:
    for i in 4:
        if _pause_box(i).has_point(at):
            return i
    return -1

func _pause_panel() -> void:
    draw_rect(Rect2(0, 0, WIDTH, HEIGHT), Color(0.008, 0.023, 0.042, 0.69))
    draw_rect(Rect2(300, 218, 1676, 864), Color("#07131ff2"))
    _line(300, 218, 1676, CYAN)
    draw_rect(Rect2(1084, 294, 2, 710), LINE)
    _cap(368, 291, "SERA    /    PAUSE")
    _text(368, 348, "一時停止", 51, LIGHT, _title)
    var guide: String = ["自動", "常時", "なし"][host.guide_mode]
    var options := ["", guide, "大" if host.large_hud else "標準", ""]
    for i in 4:
        var selected: bool = host.pause_row == i
        var rect := _pause_box(i)
        var tone := INK if selected else LIGHT
        draw_rect(rect, CYAN if selected else SURFACE)
        _text(396, rect.position.y + 22, ["戦闘を再開", "操作ガイド", "ゲージと文字", "ネクサスへ帰還"][i], 34, tone, _title)
        if not options[i].is_empty():
            _text(762, rect.position.y + 24, "‹  " + options[i] + "  ›", 32, tone if selected else CYAN,
                _title, 230, HORIZONTAL_ALIGNMENT_RIGHT)
    _text(368, 944, _pad.ok + "  決定      " + _pad.back + "  戻る      ← →  変更", 28, SOFT, _title, 658)
    _text(1154, 288, "戦闘操作", 40, LIGHT, _title)
    var rows := _combat_rows()
    for i in rows.size():
        var y := 384 + i * 78
        _line(1154, y - 13, 750, LINE)
        _text(1154, y, rows[i][1], 30, LIGHT, _font, 414)
        _text(1576, y, rows[i][0], 30, CYAN, _title, 327, HORIZONTAL_ALIGNMENT_RIGHT)

func _key_width(key: String) -> float:
    return maxf(48, 22 + _title.get_string_size(key, HORIZONTAL_ALIGNMENT_LEFT, -1, 28).x)

func _legend(at: Vector2, items: Array, right: bool) -> void:
    if items.is_empty():
        return
    var w := 8.0
    for item in items:
        w += _key_width(item[0]) + _title.get_string_size(item[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 29).x + 39.0
    if not right:
        var factor := 1.16 if host.large_hud else 1.0
        pause_hint = Rect2(46, HEIGHT - 36 - 72 * factor, w * factor, 72 * factor)
    var x := at.x - (w if right else 0.0)
    var y := at.y
    draw_rect(Rect2(x,y,w,72), Color(0.012,0.041,0.073,0.84))
    x += 16
    for item in items:
        var key: String = item[0]
        var tone: Color = item[2]
        var key_w := _key_width(key)
        if host.using_pad and key.length() == 1:
            draw_circle(Vector2(x + key_w * 0.5, y + 36), 23, tone, true, -1, true)
        else:
            draw_rect(Rect2(x, y + 14, key_w, 44), tone)
        _text(x, y + 14, key, 28, INK, _title, key_w, HORIZONTAL_ALIGNMENT_CENTER)
        x += key_w + 12
        _text(x, y + 13, item[1], 29, tone, _title)
        x += _title.get_string_size(item[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 29).x + 27.0

func _battle() -> void:
    if host.paused_here:
        _pause_panel()
        return
    if not (_prompt or _normal or _branch):
        return
    var pad: bool = host.using_pad
    var ps: bool = pad and host.playstation
    var items := []
    if _prompt or _normal:
        items.append([_pad.x, "追撃" if _normal else "攻撃", CYAN if _normal else LIGHT])
    if _prompt:
        items.append([_pad.ok if pad else "Space", "回避", LIGHT])
        items.append([("L1" if ps else "LB") if pad else "Shift", "ガード", LIGHT])
    if _prompt or _branch:
        items.append([_pad.y, "派生可" if _branch else "派生", AMBER if _branch else LIGHT])
    var scale_hud := 1.16 if host.large_hud else 1.0
    draw_set_transform(Vector2(WIDTH - 46, HEIGHT - 36), 0, Vector2.ONE * scale_hud)
    _legend(Vector2(0, -72), items, true)
    if _prompt:
        draw_set_transform(Vector2(46, HEIGHT - 36), 0, Vector2.ONE * scale_hud)
        _legend(Vector2(0, -72), [[_pad.pause if pad else "Esc", "一時停止・操作", LIGHT]], false)
    draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)

func _draw() -> void:
    pause_hint = Rect2()
    if not is_instance_valid(host):
        return
    if host.using_pad:
        var ps: bool = host.playstation
        _pad = {"ok": "×" if ps else "A", "back": "○" if ps else "B", "x": "□" if ps else "X", "y": "△" if ps else "Y",
            "stick":"左スティック", "attack":"□ / R1" if ps else "X / RB", "dodge":"× / ○" if ps else "A / B",
            "guard":"L1 / L2" if ps else "LB / LT", "bash":"L1 + □" if ps else "LB + X",
            "branch":"方向 + △" if ps else "方向 + Y", "flick":"右スティック", "lock":"十字キー左右",
            "tabs":"L1 / R1" if ps else "LB / RB", "scroll":"右スティック", "full":"CREATE" if ps else "VIEW",
            "pause":"OPTIONS" if ps else "MENU"}
    else:
        _pad = {"ok":"Enter", "back":"Esc", "x":"K", "y":"Q", "stick":"W A S D", "attack":"K / Enter", "dodge":"Space",
            "guard":"Shift / G", "bash":"Shift + K", "branch":"移動 + Q", "flick":"マウス", "lock":"← / →",
            "tabs":"[   /   ]", "scroll":"ホイール", "full":"F11", "pause":"Esc / P"}
    if host.in_battle:
        _battle()
    else:
        _side_panels()
