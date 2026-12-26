extends Node3D
## 後ろの噴射口から出る炎。突進の前に伸びて止まり、走る間いっぱいに開く。
const Shots = preload("res://quartet_gate/quartet_shots.gd")
const CORE := Shots.CORE
const HOT := Color(1.0, 0.62, 0.22, 0.50)
const LONG := 2.3
## [部品, 部品から見た噴射口, 部品から見た噴く向き, 口の半径]
var _ports: Array = []
var _flames: Array[Node3D] = []
var _power := 0.0


func _init(ports: Array) -> void:
    name = "QuartetJets"
    _ports = ports
    for port in ports:
        var flame := Node3D.new()
        flame.add_child(_drop(CORE, 0.62, 0.50))
        flame.add_child(_drop(HOT, 1.0, 1.0))
        flame.hide()
        add_child(flame)
        _flames.append(flame)


## 口から -Z へ伸びる、しずく形の炎。長さ1で作る。
static func _drop(tint: Color, wide: float, long: float) -> MeshInstance3D:
    var glow := Shots.light(tint, tint == CORE)
    var ball := SphereMesh.new()
    ball.radius = 1.0
    ball.height = 2.0
    ball.radial_segments = 12
    ball.rings = 7
    ball.material = glow
    var node := MeshInstance3D.new()
    node.mesh = ball
    node.scale = Vector3(wide, wide, long * 0.62)
    node.position.z = -long * 0.42
    node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    return node


func advance(actor: Node3D, power: float, dt: float) -> void:
    _power = lerpf(_power, power, 1.0 - exp(-dt * (26.0 if power > _power else 9.0)))
    var lit := _power > 0.02
    for i in _flames.size():
        _flames[i].visible = lit
        if lit:
            var port: Array = _ports[i]
            var at: Transform3D = actor.whole(port[0])
            var way := (at.basis * (port[2] as Vector3)).normalized()
            var long := _power * randf_range(0.88, 1.12)
            _flames[i].global_transform = Transform3D(Basis.looking_at(way, Vector3.UP).scaled_local(
                Vector3(port[3] * (0.75 + 0.25 * _power), port[3] * (0.75 + 0.25 * _power), LONG * long)), at * (port[1] as Vector3))
