extends Node3D
## 浮遊型の噴射口から出る炎。強さ1で口の約3倍の長さ。床に近い口は、炎が床で切れて土ぼこりが立つように短くする。
const Shots = preload("res://quartet_gate/quartet_shots.gd")
const Actor = preload("res://walker_gate/walker_actor.gd")
const OUTER := Color(0.28, 0.72, 1.0, 0.42)
const LONG := 2.2
## [部品, 部品から見た噴射口, 部品から見た噴く向き, 口の半径]
var _ports: Array = []
var _flames: Array[Node3D] = []
var _power := 0.0


func _init(ports: Array) -> void:
    name = "TaranJets"
    top_level = true
    _ports = ports
    for port in ports:
        var flame := Node3D.new()
        flame.add_child(_drop(Shots.CORE, 0.58, 0.55))
        flame.add_child(_drop(OUTER, 1.0, 1.0))
        flame.hide()
        add_child(flame)
        _flames.append(flame)


## 口から -Z へ伸びる、しずく形の炎。長さ1で作る。
static func _drop(tint: Color, wide: float, long: float) -> MeshInstance3D:
    var shape := CylinderMesh.new()
    shape.top_radius = 0.0
    shape.bottom_radius = 1.0
    shape.height = 1.0
    shape.radial_segments = 12
    shape.rings = 1
    shape.material = Shots.light(tint, tint == Shots.CORE)
    var node := MeshInstance3D.new()
    node.mesh = shape
    node.rotation.x = -PI * 0.5
    node.scale = Vector3(wide, long, wide)
    node.position.z = -long * 0.5
    node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    return node


func advance(actor: Actor, power: float, dt: float) -> void:
    _power = lerpf(_power, power, 1.0 - exp(-dt * (24.0 if power > _power else 11.0)))
    var lit := _power > 0.03
    for i in _flames.size():
        _flames[i].visible = lit
        if not lit:
            continue
        var port: Array = _ports[i]
        var at := actor.whole(port[0])
        var from := at * (port[1] as Vector3)
        var way := (at.basis * (port[2] as Vector3)).normalized()
        var long := LONG * _power * randf_range(0.88, 1.12)
        if way.y < -0.05:
            long = minf(long, maxf(0.05, from.y / -way.y))
        var wide := float(port[3]) * (0.72 + 0.28 * minf(1.6, _power))
        _flames[i].global_transform = Transform3D(Basis.looking_at(way, Vector3.RIGHT if absf(way.y) > 0.9 else Vector3.UP).scaled_local(Vector3(wide, wide, long)), from)
