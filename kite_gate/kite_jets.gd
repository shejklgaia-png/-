extends Node3D
## 噴射口から出る炎。足裏は、構えの終わりに細く灯り、出る瞬間に開く。背中の口は、体力が半分を切って点火した後だけ燃え続け、動いた向きの後ろへなびく。
## 強さは戦闘の物理コマで決め、置く場所は描くたびに、画面に見えている足から取る
const DemoLight = preload("res://scripts/sera_demo_light.gd")
const Shots = preload("res://quartet_gate/quartet_shots.gd")
const CORE := Color(0.90, 0.98, 1.0)
const HOT := Color(0.28, 0.70, 1.0, 0.55)
## 足から見た噴射口。炎は足裏の向き(-Y)へ伸びる
const MOUTH := Vector3(0.0, -0.235, 0.058)
const WIDE := 0.088
const LONG := 1.55
var power := 0.0
var _feet: Array[Node3D] = []
var _flames: Array[Node3D] = []
var _flicker := 1.0
var _mouth := MOUTH
var _free := false            # true = 部品の向きによらず、上と後ろへなびく
var _lean := Vector3.UP
var _last := Vector3.ZERO
var _wide := WIDE
var _long := LONG


func _init(feet: Array[Node3D], mouth := MOUTH, free := false, wide := WIDE, long := LONG) -> void:
    name = "KiteJets"
    _mouth = mouth
    _free = free
    _wide = wide
    _long = long
    top_level = true
    _feet = feet
    for foot in feet:
        var flame := Node3D.new()
        flame.add_child(_cone(CORE, 0.60, 0.52))
        flame.add_child(_cone(HOT, 1.0, 1.0))
        flame.hide()
        add_child(flame)
        _flames.append(flame)


static func _cone(tint: Color, wide: float, long: float) -> MeshInstance3D:
    var glow := Shots.light(tint, tint == CORE)
    var cone := CylinderMesh.new()
    cone.top_radius = wide
    cone.bottom_radius = 0.0
    cone.height = long
    cone.radial_segments = 8
    cone.rings = 1
    cone.cap_top = false
    cone.material = glow
    var node := MeshInstance3D.new()
    node.mesh = cone
    node.position.y = -long * 0.5
    node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    return node


func advance(want: float, dt: float) -> void:
    power = lerpf(power, want, 1.0 - exp(-dt * (30.0 if want > power else 8.0)))
    _flicker = randf_range(0.86, 1.14)
    if _free:
        var at := _feet[0].global_position
        var drift := ((at - _last).slide(Vector3.UP) / maxf(dt, 0.001)).limit_length(20.0)
        _last = at
        _lean = _lean.lerp((Vector3.UP - _feet[0].global_basis.z.slide(Vector3.UP).normalized() * 0.55 - drift * 0.35).normalized(), 1.0 - exp(-dt * 14.0))
    for i in _flames.size():
        _flames[i].visible = power > 0.02 and _feet[i].is_visible_in_tree()


func _process(_dt: float) -> void:
    if power <= 0.02:
        return
    var wide := _wide * (0.70 + 0.30 * power)
    var size := Vector3(wide, _long * power * _flicker, wide)
    for i in _flames.size():
        var at := _feet[i].get_global_transform_interpolated()
        var way := at.basis.orthonormalized()
        if _free:
            way = Basis(Quaternion(Vector3.DOWN, _lean.normalized())) if _lean.y > -0.99 else Basis.IDENTITY
        _flames[i].global_transform = Transform3D(way.scaled_local(size), at * _mouth)


## 絵と同じ補間済みの噴射口。切り離した部品や消えた炎は照らさない。
func reflect_jets(bounce: DemoLight) -> void:
    if power <= 0.02 or not is_visible_in_tree():
        return
    for i in _feet.size():
        if _flames[i].visible and _feet[i].is_visible_in_tree():
            var socket := _feet[i].get_global_transform_interpolated() * _mouth
            bounce.source(socket, -minf(0.85, power * (0.55 if _free else 0.84)))


func quiet() -> void:
    power = 0.0
    for flame in _flames:
        flame.hide()
