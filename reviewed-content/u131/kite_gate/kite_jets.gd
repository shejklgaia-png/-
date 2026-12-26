extends Node3D
## 足裏の噴射口から出る炎。構えの終わりに細く灯り、出る瞬間に開く。
## 強さは戦闘の物理コマで決め、置く場所は描くたびに、画面に見えている足から取る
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


func _init(feet: Array[Node3D]) -> void:
    name = "KiteJets"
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
    for flame in _flames:
        flame.visible = power > 0.02


func _process(_dt: float) -> void:
    if power <= 0.02:
        return
    var wide := WIDE * (0.70 + 0.30 * power)
    var size := Vector3(wide, LONG * power * _flicker, wide)
    for i in _flames.size():
        var at := _feet[i].get_global_transform_interpolated()
        _flames[i].global_transform = Transform3D(at.basis.orthonormalized().scaled_local(size), at * MOUTH)


func quiet() -> void:
    power = 0.0
    for flame in _flames:
        flame.hide()
