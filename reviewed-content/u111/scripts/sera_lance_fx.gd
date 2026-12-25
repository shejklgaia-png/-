extends Node3D
## 槍の突きの光（仮）。穂先が前へ走った跡に、先の尖った白い筋と、広がって消える輪を1つ出す。
## 斬撃の三日月（sword_trail.gd）の代わりで、時刻と停止はそちらから受け取る。
const RENDER_ORDER = preload("res://scripts/render_order_policy.gd")
const CLIPS := ["melee1", "Melee2", "Melee3"]
const SPEED_ON := 11.0
const FADE := 0.13
const RING_TIME := 0.17
const LONGEST := [1.15, 1.45, 1.9]
const WIDTH := [0.060, 0.070, 0.095]
const RING := [0.20, 0.24, 0.40]

var rig: Node3D
var _streak := MeshInstance3D.new()
var _ring := MeshInstance3D.new()
var _stage := 0
var _live := false
var _started := false
var _from := Vector3.ZERO
var _head := Vector3.ZERO
var _last := Vector3.ZERO
var _along := Vector3.FORWARD
var _center := Vector3.ZERO
var _has_last := false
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
    visible = false


func stop() -> void:
    _live = false
    visible = false


## 剣の表示と同じく、機体の姿勢が決まった後の槍の根元と穂先を渡す。
func sample(base: Vector3, tip: Vector3, delta: float) -> void:
    if not _live or delta <= 0.0:
        return
    var along := (tip - base).normalized()
    _stage = maxi(CLIPS.find(String(rig.get("current_clip"))), 0)
    if _has_last and (tip - _last).dot(along) / delta > SPEED_ON:
        if not _started:
            _started = true
            _from = _last
            _age = 0.0
        _hold = 0.0
        _along = along
        _head = tip + along * 0.16
        _center = tip - along * 0.42
    _last = tip
    _has_last = true


func advance(delta: float, paused: bool) -> void:
    if not _live or not _started:
        visible = false
        return
    if not paused:
        _hold += delta
        _age += delta
    var left := 1.0 - clampf((_hold - 0.03) / FADE, 0.0, 1.0)
    visible = left > 0.0 or _age < RING_TIME
    if not visible:
        return
    # 筋は穂先側に残り、根元から細く消えていく。
    var length := minf((_head - _from).dot(_along) + 0.25, LONGEST[_stage]) * lerpf(0.45, 1.0, left)
    var st := SurfaceTool.new()
    st.begin(Mesh.PRIMITIVE_TRIANGLES)
    if left > 0.0:
        _spindle(st, _head, _along, length, WIDTH[_stage] * lerpf(0.35, 1.0, left), Color(0.62, 0.86, 1.0, 0.34 * left))
        _spindle(st, _head, _along, length * 0.86, WIDTH[_stage] * 0.42 * left, Color(1.0, 1.0, 1.0, 0.92 * left))
    _streak.mesh = st.commit()
    var grown := clampf(_age / RING_TIME, 0.0, 1.0)
    st = SurfaceTool.new()
    st.begin(Mesh.PRIMITIVE_TRIANGLES)
    if grown < 1.0:
        var radius: float = RING[_stage] * lerpf(0.35, 1.0, sqrt(grown))
        _hoop(st, _center, _along, radius, radius * lerpf(0.72, 0.97, grown), Color(1.0, 1.0, 1.0, 0.75 * (1.0 - grown)))
    _ring.mesh = st.commit()


static func _sides(along: Vector3) -> Array[Vector3]:
    var side := along.cross(Vector3.UP)
    side = Vector3.RIGHT if side.length_squared() < 0.0001 else side.normalized()
    return [side, side.cross(along).normalized()]


static func _spindle(st: SurfaceTool, head: Vector3, along: Vector3, length: float, width: float, color: Color) -> void:
    var axes := _sides(along)
    var rows := [[0.0, 0.0], [0.16, 1.0], [0.45, 0.62], [1.0, 0.0]]
    for i in 6:
        var a := axes[0] * cos(TAU * i / 6.0) + axes[1] * sin(TAU * i / 6.0)
        var b := axes[0] * cos(TAU * (i + 1) / 6.0) + axes[1] * sin(TAU * (i + 1) / 6.0)
        for k in 3:
            var p := head - along * length * float(rows[k][0])
            var q := head - along * length * float(rows[k + 1][0])
            var near := width * float(rows[k][1])
            var far := width * float(rows[k + 1][1])
            var tail := color if k < 2 else Color(color, 0.0)
            var corners := [p + a * near, p + b * near, q + b * far, q + a * far]
            var tints := [color, color, tail, tail]
            for n: int in [0, 1, 2, 0, 2, 3]:
                st.set_color(tints[n])
                st.add_vertex(corners[n])


static func _hoop(st: SurfaceTool, center: Vector3, along: Vector3, outer: float, inner: float, color: Color) -> void:
    var axes := _sides(along)
    for i in 10:
        var a := axes[0] * cos(TAU * i / 10.0) + axes[1] * sin(TAU * i / 10.0)
        var b := axes[0] * cos(TAU * (i + 1) / 10.0) + axes[1] * sin(TAU * (i + 1) / 10.0)
        var corners := [center + a * outer, center + b * outer, center + b * inner, center + a * inner]
        for n: int in [0, 1, 2, 0, 2, 3]:
            st.set_color(color)
            st.add_vertex(corners[n])
