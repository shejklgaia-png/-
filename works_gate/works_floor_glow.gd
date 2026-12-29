extends Node
## 磨かれた床へ映る光。ボスの目は、カメラから見て床に映る場所へ、噴射と砲と斬撃は、その真下へ落とす。
## 値を床の材質へ書くだけで、三角も描く回数も増やさない。
const EYE := Color(0.20, 0.46, 0.95)
const JET := Color(0.22, 0.46, 0.62)
const SHOT := Color(0.42, 0.68, 0.95)
const CUT := Color(0.62, 0.60, 0.54)

var _floor: ShaderMaterial
var _battle: Node3D
var _eye: Node3D
var _jet: Node3D
var _gun: Node3D
var _splash: Node3D
var _look: RefCounted


static func run(battle: Node3D, floor_look: ShaderMaterial, look: RefCounted) -> void:
    var own: Node = new()
    own.name = "WorksFloorGlow"
    own._battle = battle
    own._floor = floor_look
    own._look = look
    own.process_priority = 100
    battle.add_child(own)


func _ready() -> void:
    _eye = (_battle.get("bittaran_visual_r5") as Node).find_child("EyePivot__Eye", true, false)
    for node: Node in (_battle.get("rig") as Node).find_children("*", "Node3D", true, false):
        if node.get("current_strength") != null and str(node.get_parent().get_parent().name).begins_with("WHT_Nozzle"):
            _jet = node
            break
    if _jet == null:
        push_warning("works: no jet for the floor glow")
    _gun = _battle.get("bittaran_railgun")
    _splash = _gun.find_child("BeamSplash", true, false) as Node3D


func _process(_delta: float) -> void:
    var at := PackedVector4Array([Vector4.ZERO, Vector4.ZERO, Vector4.ZERO])
    var tone := PackedVector4Array([Vector4.ZERO, Vector4.ZERO, Vector4.ZERO])
    var camera: Camera3D = _battle.get("camera")
    if camera == null:
        return
    var from := camera.get_global_transform_interpolated().origin
    if _eye != null and _eye.is_inside_tree():
        var power: float = _look.get("_power") if _look != null else 1.0
        var spot := _eye.get_global_transform_interpolated().origin
        if power > 0.0 and spot.y > 0.0:
            var flat := Vector2(spot.x - from.x, spot.z - from.z)
            var mirror := Vector2(from.x, from.z) + flat * (from.y / (from.y + spot.y))
            _put(at, tone, 0, mirror, flat.normalized(), 4.4, 0.75, EYE * minf(power, 1.3) * 0.26)
    if _jet != null and _jet.visible:
        var push := clampf(float(_jet.get("current_strength")), 0.0, 1.5)
        var spot := (_jet.get_parent() as Node3D).get_global_transform_interpolated().origin
        _put(at, tone, 1, Vector2(spot.x, spot.z), Vector2.RIGHT, 2.3, 2.3, JET * push * 0.40 * clampf(1.4 - spot.y * 0.25, 0.0, 1.0))
    var near_at := Vector3.ZERO
    var near := Vector3.ZERO
    var burst: Node3D = _battle.get("hit_burst")
    if burst != null:
        var age: float = burst.get("elapsed")
        if age < 0.12:
            var spot: Vector3 = burst.get("origin")
            _put(at, tone, 2, Vector2(spot.x, spot.z), Vector2.RIGHT, 3.2, 3.2, CUT * (1.0 - age / 0.12) * 0.40)
            near_at = spot + (from - spot).normalized() * 0.35
            near = Vector3(0.95, 0.90, 0.78) * (1.0 - age / 0.12)
    if _gun != null:
        var ball: MeshInstance3D = _gun.get("muzzle_flash")
        if ball.visible:
            var spot := ball.global_position
            _put(at, tone, 2, Vector2(spot.x, spot.z), Vector2.RIGHT, 5.5, 5.5, SHOT * clampf(ball.scale.x, 0.0, 1.2) * 0.34)
            near_at = spot
            near = Vector3(0.30, 0.62, 0.95) * clampf(ball.scale.x, 0.0, 1.2)
        if _splash != null and _splash.visible:
            _put(at, tone, 2, Vector2(_splash.global_position.x, _splash.global_position.z), Vector2.RIGHT, 8.0, 8.0, SHOT * 0.60)
    if _look != null:
        _look.call("set_near", near_at, near)
    _floor.set_shader_parameter("pool_at", at)
    _floor.set_shader_parameter("pool_tone", tone)


func _put(at: PackedVector4Array, tone: PackedVector4Array, i: int, spot: Vector2, way: Vector2, long: float, wide: float, glow: Color) -> void:
    at[i] = Vector4(spot.x, spot.y, way.x / long, way.y / long)
    tone[i] = Vector4(glow.r, glow.g, glow.b, 1.0 / wide)
