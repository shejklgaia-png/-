extends "res://scripts/touch_overlay.gd"
## 照準と操作の輪。形、色、動きは touch_overlay.gd のまま、少ない命令で描く(works_hud_sheet.gd)。
## 照準は敵を追って毎コマ動き、操作の輪は自機の向きに合わせて回る。どちらも形は同じなので、置き場所と向きだけを変える。
const Sheet := preload("res://works_gate/works_hud_sheet.gd")
const ACCENT := Color(0.21, 0.85, 0.93, 0.87)
const LOW := Color(0.21, 0.85, 0.93, 0.30)

var _reticle := Sheet.new(self, 0, true)
var _ripple := Sheet.new(self, 0)
var _base := Sheet.new(self, 1)           # 輪の下敷き
var _sectors := Sheet.new(self, 2)        # はじく向きの4つの扇
var _rims := Sheet.new(self, 3)           # 輪の縁、中心、剣の印、RUNの札
var _icons := Sheet.new(self, 4)          # はじく技の印
var _heading := Sheet.new(self, 5)        # 走る向き
var _label := Sheet.new(self, 6)          # RUNの文字


func _draw() -> void:
    _draw_reticle()
    _ripple.show(attack_ripple_active)
    if attack_ripple_active:
        _draw_attack_ripple()
    if flick_wake_active:
        _draw_flick_wake()
    var shown := dragging or combo_visible
    var strength := analog_direction.length()
    for sheet: Sheet in [_base, _sectors, _rims, _label]:
        sheet.show(shown)
    _icons.show(shown and combo_visible and combo_flick_ready)
    _heading.show(shown and strength > 0.00001)
    if shown:
        _draw_ring(strength)


func _draw_reticle() -> void:
    _reticle.show(target_marker_visible)
    if not target_marker_visible:
        return
    var tint := Color(1.0, 0.22, 0.26, 0.98) if melee_in_range else ACCENT
    if target_marker_offscreen:
        tint = Color(1.0, 0.65, 0.25, 0.95)
    var width := LOCK_RING_WIDTH_MELEE if melee_in_range else LOCK_RING_WIDTH_NORMAL
    _reticle.place(Transform2D(0.0, target_marker_position))
    if _reticle.changed([lock_rotation, lock_radius, tint, width]):
        for segment in 4:
            var middle := segment * PI * 0.5 + lock_rotation
            _reticle.arc(Vector2.ZERO, lock_radius, middle - LOCK_ARC_SWEEP * 0.5, middle + LOCK_ARC_SWEEP * 0.5, 25, tint, width)
        for way: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
            _reticle.bar(way * 13.0, way * 4.0, tint, 2.0)
        _reticle.done()


## 波の広がり方と薄れ方は、元の _draw_attack_ripple と同じ
func _draw_attack_ripple() -> void:
    if not _ripple.changed([attack_ripple_elapsed, attack_ripple_position]):
        return
    var rings := []
    for i in ATTACK_RIPPLE_RING_COUNT:
        var delay := i * ATTACK_RIPPLE_RING_DELAY
        var age := attack_ripple_elapsed - delay
        if age >= 0.0:
            var progress := clampf(age / maxf(0.01, ATTACK_RIPPLE_DURATION - delay), 0.0, 1.0)
            var spread := lerpf(ATTACK_RIPPLE_START_RADIUS, ATTACK_RIPPLE_END_RADIUS, 1.0 - pow(1.0 - progress, 2.0))
            rings.append([spread, lerpf(3.2, 1.0, progress), Color(0.21, 0.85, 0.93, pow(1.0 - progress, 2.0) * (0.78 - 0.14 * i))])
    _ripple.ripple(attack_ripple_position, rings)
    _ripple.done()


func _draw_ring(strength: float) -> void:
    var facing := Transform2D(flick_sector_forward.angle(), anchor_point)
    if _base.changed([anchor_point, radius]):
        _base.disc(anchor_point, radius, Color(0.15, 0.60, 0.68, 0.08))
        _base.done()
        _label.changed([anchor_point, radius])
        var font := LaboTypography.tracked_display_font()
        if font != null:
            var card := _card()
            font.draw_string(_label.item, Vector2(card.position.x, card.position.y + 22.5), "RUN", HORIZONTAL_ALIGNMENT_CENTER, card.size.x, 17, ACCENT)
    _sectors.place(facing)
    var glow := _glow()
    if _sectors.changed([glow, radius]):
        _draw_sectors(glow)
    var sword := combo_visible and combo_normal_ready
    if _rims.changed([anchor_point, radius, sword]):
        _draw_rims(sword)
    _icons.place(facing)
    if _icons._shown:
        var ink := COMBO_ICON_COLOR
        if not dragging and combo_tap_flash_remaining <= 0.0:
            ink.a *= 0.88
        if _icons.changed([ink, radius]):
            _draw_icons(ink)
    if strength > 0.00001:
        _heading.place(Transform2D(analog_direction.angle(), anchor_point))
        RenderingServer.canvas_item_set_modulate(_heading.item, Color(1.0, 1.0, 1.0, lerpf(0.38, 0.98, strength)))
        if _heading.changed(radius):
            var tint := Color(0.21, 0.85, 0.93)
            _heading.arc(Vector2.ZERO, radius * 0.88, -0.26, 0.26, 20, tint, 6.5625)
            _heading.fill(PackedVector2Array([Vector2(radius * 0.69, 0.0), Vector2(radius * 0.39, 8.4375), Vector2(radius * 0.39, -8.4375)]), tint)
            _heading.done()


## 扇の明るさ。決まりは _draw_flick_direction_sectors と同じ
func _glow() -> float:
    var glow := 0.44 if combo_visible and not combo_flick_ready and not dragging else 1.0
    if dragging:
        glow = 1.75
    if combo_tap_flash_remaining > 0.0:
        glow = maxf(glow, 1.0 + 0.9 * (combo_tap_flash_remaining / COMBO_TAP_FLASH_SECONDS))
    return glow


## 前を右(+X)に向けた形で作り、置く時に自機の向きへ回す
func _draw_sectors(glow: float) -> void:
    var inner := radius * FLICK_SECTOR_INNER_RADIUS_RATIO
    var outer := radius * FLICK_SECTOR_OUTER_RADIUS_RATIO
    var colors := [FLICK_SECTOR_FRONT_COLOR, FLICK_SECTOR_SIDE_COLOR, FLICK_SECTOR_BACK_COLOR, FLICK_SECTOR_SIDE_COLOR]
    for sector in FLICK_SECTOR_COUNT:
        var from := sector * PI * 0.5 - FLICK_SECTOR_HALF_ARC
        var to := sector * PI * 0.5 + FLICK_SECTOR_HALF_ARC
        var points := PackedVector2Array()
        for k in FLICK_SECTOR_SLICES + 1:
            points.append(Vector2.RIGHT.rotated(lerpf(from, to, float(k) / FLICK_SECTOR_SLICES)) * outer)
        for k in range(FLICK_SECTOR_SLICES, -1, -1):
            points.append(Vector2.RIGHT.rotated(lerpf(from, to, float(k) / FLICK_SECTOR_SLICES)) * inner)
        var tint: Color = colors[sector]
        tint.a = clampf(tint.a * glow, 0.0, 0.72)
        _sectors.fill(points, tint)
        _sectors.arc(Vector2.ZERO, outer, from + 0.018, to - 0.018, 25, Color(tint, minf(1.0, tint.a * 2.0)), 2.8)
        var edge := Vector2.RIGHT.rotated(from)
        _sectors.line(edge * inner, edge * outer, Color(0.52, 0.68, 0.77, 0.25), 1.3)
    _sectors.done()


func _draw_rims(sword: bool) -> void:
    _rims.arc(anchor_point, radius, 0.0, TAU, 96, LOW, 2.8125)
    _rims.disc(anchor_point, radius * CONTROLLER_HUB_RADIUS_RATIO, Color(0.13, 0.54, 0.61, 0.22))
    _rims.arc(anchor_point, radius * CONTROLLER_HUB_RADIUS_RATIO, 0.0, TAU, 48, LOW, 1.875)
    if sword:
        var start := anchor_point + Vector2(-9.0, 10.0)
        var tip := anchor_point + Vector2(11.0, -12.0)
        _rims.line(start, tip, COMBO_ICON_COLOR, 4.0)
        _rims.fill(PackedVector2Array([tip + Vector2(-4.0, 1.0), tip + Vector2(5.0, -7.0), tip + Vector2(2.0, 4.0)]), COMBO_ICON_COLOR)
        _rims.line(start + Vector2(-5.0, -5.0), start + Vector2(5.0, 5.0), COMBO_ICON_COLOR, 3.2)
        _rims.disc(start + Vector2(-3.0, 4.0), 2.8, COMBO_ICON_COLOR)
    var card := _card()
    var far := card.end
    var rim := PackedVector2Array([card.position, Vector2(far.x, card.position.y), far, Vector2(card.position.x, far.y), card.position])
    _rims.fill(rim.slice(0, 4), Color(0.13, 0.54, 0.61, 0.45))
    _rims.stroke(rim, LOW, 1.875)
    _rims.done()


## RUNの札
func _card() -> Rect2:
    return Rect2(anchor_point.x - 155.625 * 0.5, anchor_point.y - radius - 31.875 - 15.0, 155.625, 31.875)


## 前=拳、左右=蹴り、後ろ=宙返り。形は _draw_combo_direction_icon と同じ
func _draw_icons(ink: Color) -> void:
    var fist := Vector2(radius * 0.66, 0.0)
    _icons.disc(fist - Vector2(5.0, 0.0), 7.0, ink)
    _icons.line(fist + Vector2(2.0, -9.0), fist + Vector2(15.0, 0.0), ink, 2.7)
    _icons.line(fist + Vector2(2.0, 9.0), fist + Vector2(15.0, 0.0), ink, 2.7)
    var back := -fist
    _icons.arc(back, 11.0, 0.25 + PI, 4.9 + PI, 28, ink, 3.0)
    _icons.fill(PackedVector2Array([back + Vector2(-12.0, 0.0), back + Vector2(-3.0, -8.0), back + Vector2(-3.0, 8.0)]), ink)
    for turn: float in [PI * 0.5, PI * 1.5]:
        var way := Vector2.RIGHT.rotated(turn)
        var side := Vector2(-way.y, way.x)
        var boot := PackedVector2Array()
        for p: Vector2 in [Vector2(-12, -6), Vector2(2, -6), Vector2(12, -2), Vector2(12, 6), Vector2(-3, 6), Vector2(-3, 1), Vector2(-12, 1)]:
            boot.append(way * (fist.x + p.x) + side * p.y)
        _icons.fill(boot, ink)
    _icons.done()
