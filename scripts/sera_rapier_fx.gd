extends Node3D
## レイピアの光。突き（一段目・三段目）は剣先の跡に残る細い筋と小さな輪、払い（二段目）は
## 剣先が実際に通った跡に沿う細い三日月。時刻と停止は sword_trail.gd から受け取る。
const LanceFx = preload("res://scripts/sera_lance_fx.gd")
const RENDER_ORDER = preload("res://scripts/render_order_policy.gd")
const CLIPS := ["melee1", "Melee2", "Melee3"]
const SPEED_ON := 9.0
const FADE := [0.14, 0.17, 0.24]
const LONGEST := [1.7, 0.0, 2.7]
const WIDTH := [0.042, 0.0, 0.062]
## 筋の先が剣先より前へ抜ける長さ。
const AHEAD := [0.42, 0.0, 0.75]
## 突きが伸びる前の時間は光らせない（構え直しの動きに反応させない）。
const READY := [0.10, 0.0, 0.29]
const RING := [0.16, 0.0, 0.31]
const RING_TIME := 0.15
## 三日月の深さ。刃の先側だけを光らせる。
const DEPTH := 0.62
const STEPS := 6
const CUT := Color(0.66, 0.87, 1.0)

var rig: Node3D
var _streak := MeshInstance3D.new()
var _ring := MeshInstance3D.new()
var _rows: Array = []
var _stage := 0
var _live := false
var _started := false
var _from := Vector3.ZERO
var _head := Vector3.ZERO
var _last := Vector3.ZERO
var _along := Vector3.FORWARD
var _has_last := false
var _reach := 0.0
var _hold := 0.0
var _age := 0.0


func setup(target: Node3D) -> void:
    rig = target
    top_level = true
    set_meta("sera_no_view_edges", true)
    for piece: MeshInstance3D in [_streak, _ring]:
        var mat := StandardMaterial3D.new()
        mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
        mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
        mat.cull_mode = BaseMaterial3D.CULL_DISABLED
        mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
        mat.vertex_color_use_as_albedo = true
        mat.render_priority = RENDER_ORDER.SLASH_SURFACE
        piece.material_override = mat
        piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        add_child(piece)
    visible = false


func begin() -> void:
    _live = true
    _started = false
    _has_last = false
    _age = 0.0
    _hold = 0.0
    _reach = 0.0
    _rows.clear()
    visible = false


func stop() -> void:
    _live = false
    _rows.clear()
    visible = false


func sample(base: Vector3, tip: Vector3, delta: float) -> void:
    if not _live or delta <= 0.0:
        return
    var along := (tip - base).normalized()
    _stage = maxi(CLIPS.find(String(rig.get("current_clip"))), 0)
    if _has_last:
        var pace := (tip - _last) / delta
        var fast := pace.length() > SPEED_ON if _stage == 1 else pace.dot(along) > SPEED_ON
        # 払いは、剣先が体の前を右へ抜ける間だけを描く。左へ構える間は光らせない。
        if fast and _stage == 1:
            fast = pace.dot(rig.global_basis.x) > 0.0 or _started
        fast = fast and float(rig.get("clip_time")) >= float(READY[_stage])
        if fast:
            if not _started:
                _started = true
                _from = _last
                _age = 0.0
            _hold = 0.0
            if _stage == 1:
                _rows.append([tip, along])
        # 突きの筋は、消えるまで刃に重ねておく。
        if _started and _stage != 1:
            _reach = clampf((tip - _from).length() / 0.8, _reach, 1.0)
            _along = along
            _head = tip + along * float(AHEAD[_stage]) * _reach
    _last = tip
    _has_last = true


func advance(delta: float, paused: bool) -> void:
    if not _live or not _started:
        visible = false
        return
    if not paused:
        _hold += delta
        _age += delta
    var left := 1.0 - clampf((_hold - 0.02) / float(FADE[_stage]), 0.0, 1.0)
    visible = left > 0.0 or _age < RING_TIME
    if not visible:
        return
    var st := SurfaceTool.new()
    st.begin(Mesh.PRIMITIVE_TRIANGLES)
    if left > 0.0:
        if _stage == 1:
            _crescent(st, left)
        else:
            var length := minf((_head - _from).dot(_along) + 0.45, float(LONGEST[_stage])) * lerpf(0.5, 1.0, left) * _reach
            var width := float(WIDTH[_stage])
            LanceFx._spindle(st, _head, _along, length, width * lerpf(0.4, 1.0, left) * _reach, Color(CUT, 0.42 * left))
            LanceFx._spindle(st, _head, _along, length * 0.9, width * 0.42 * left, Color(1.0, 1.0, 1.0, 0.95 * left))
    _streak.mesh = st.commit()
    var grown := clampf(_age / RING_TIME, 0.0, 1.0)
    st = SurfaceTool.new()
    st.begin(Mesh.PRIMITIVE_TRIANGLES)
    if grown < 1.0 and float(RING[_stage]) > 0.0:
        var radius := float(RING[_stage]) * lerpf(0.35, 1.0, sqrt(grown))
        LanceFx._hoop(st, _head - _along * (float(AHEAD[_stage]) * _reach + 0.06), _along, radius, radius * lerpf(0.80, 0.97, grown), Color(1.0, 1.0, 1.0, 0.6 * (1.0 - grown)))
    _ring.mesh = st.commit()


## 剣先の跡を滑らかにつなぎ、先頭へ向けて厚く、根元側へ薄くする。
func _crescent(st: SurfaceTool, left: float) -> void:
    if _rows.size() < 2:
        return
    var path: Array = []
    for i in _rows.size() - 1:
        for k in STEPS:
            path.append(_between(i, float(k) / STEPS))
    path.append(_rows.back())
    var last := path.size() - 1
    # 消える時は、振り始めの側から細くなる。
    var skip := (1.0 - left) * 0.55
    for i in last:
        var a := float(i) / last
        var b := float(i + 1) / last
        if b <= skip:
            continue
        a = maxf(a, skip)
        var p: Array = path[i]
        var q: Array = path[i + 1]
        var near := _depth(a, skip) * left
        var far := _depth(b, skip) * left
        for layer: Array in [[1.0, Color(CUT, 0.40 * left)], [0.30, Color(1.0, 1.0, 1.0, 0.95 * left)]]:
            var clear := Color(layer[1], 0.0)
            var corners := [p[0], q[0], q[0] - q[1] * far * layer[0], p[0] - p[1] * near * layer[0]]
            var tints := [layer[1], layer[1], clear, clear]
            for n: int in [0, 1, 2, 0, 2, 3]:
                st.set_color(tints[n])
                st.add_vertex(corners[n])


func _between(i: int, u: float) -> Array:
    var r := [_rows[maxi(i - 1, 0)], _rows[i], _rows[i + 1], _rows[mini(i + 2, _rows.size() - 1)]]
    return [(r[1][0] as Vector3).cubic_interpolate(r[2][0], r[0][0], r[3][0], u), (r[1][1] as Vector3).slerp(r[2][1], u)]


static func _depth(u: float, skip: float) -> float:
    var v := clampf((u - skip) / maxf(1.0 - skip, 0.001), 0.0, 1.0)
    return DEPTH * pow(v, 0.7) * smoothstep(1.0, 0.86, v)
