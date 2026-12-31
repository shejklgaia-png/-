extends MultiMeshInstance3D
## 壊れた所から、戦いが終わるまで出続ける黒い煙。全部の出口をまとめて1回で描く。
## 止まっている間は、細い筋が立ちのぼる。飛んでいる間は、通った道にすき間なく粒を置き、1本の流れにする。
const ORDER := preload("res://scripts/render_order_policy.gd")
const PAINT := preload("res://kite_gate/kite_smoke.gdshader")
const SHAPES := preload("res://assets/bittaran_fx/dust.png")
const PUFFS := 420
const SPAN := 16.0
const RATE := 26.0           # 止まっている間の、1つの出口の1秒の粒
const SLOW := 3.0            # この速さ(m/秒)までは立ちのぼる煙
const FAST := 10.0           # ここからは流れる煙
const GAP := 0.14            # 流れる煙の粒の間(m)
const JUMP := 2.5            # 1コマでこれより動いたら、飛んだのでなく置き直し

class Vent:
    var joint: Node3D
    var at: Vector3
    var bulk := 1.0         # 粒の大きさ。脚は体の前に重なりやすいので小さい
    var last := Vector3.INF
    var due := 0.0

var _vents: Array[Vent] = []
var _paint := ShaderMaterial.new()
var _dice := RandomNumberGenerator.new()
var _next := 0
var _now := 0.0
var _dt := 0.0
var _tick := -1
var _till := 0.4             # 始めに一度だけ描いて、壊れた瞬間に絵の準備で止まらないようにする


func _init() -> void:
    name = "ViewSmoke"
    _dice.seed = 20270101
    _paint.shader = PAINT
    _paint.render_priority = ORDER.DEPTH_TESTED_EMISSIVE
    _paint.set_shader_parameter("shapes", SHAPES)
    var card := QuadMesh.new()
    card.size = Vector2(0.9, 0.9)
    card.material = _paint
    multimesh = MultiMesh.new()
    multimesh.transform_format = MultiMesh.TRANSFORM_3D
    multimesh.use_custom_data = true
    multimesh.mesh = card
    multimesh.instance_count = PUFFS
    for i in PUFFS:
        multimesh.set_instance_custom_data(i, Color(0.0, 0.01, 0.0, 0.0))
    cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
    custom_aabb = AABB(Vector3(-200, -5, -200), Vector3(400, 60, 400))


func open(joint: Node3D, at: Vector3, bulk: float) -> void:
    var vent := Vent.new()
    vent.joint = joint
    vent.at = at
    vent.bulk = bulk
    _vents.append(vent)


func advance(dt: float, on: bool) -> void:
    _dt = dt
    _tick = Engine.get_physics_frames()
    for vent in _vents:
        var here := vent.joint.global_transform * vent.at
        if on and vent.last.is_finite() and here.distance_to(vent.last) < JUMP:
            _trail(vent, here, dt)
        vent.last = here if on else Vector3.INF
    _now += dt


func _trail(vent: Vent, here: Vector3, dt: float) -> void:
    var way := here - vent.last
    var speed := way.length() / dt
    var flow := smoothstep(SLOW, FAST, speed)
    var gap := GAP + speed * 0.006
    var count := dt * RATE * (1.0 - flow) + way.length() / gap * flow
    var before := vent.due
    vent.due += count
    for i in range(1, floori(vent.due) + 1):
        var part := clampf((i - before) / count, 0.0, 1.0)
        _puff(vent.last + way * part, _now + dt * part, way / dt, flow, vent.bulk)
    vent.due -= floorf(vent.due)


func _puff(at: Vector3, born: float, speed: Vector3, flow: float, bulk: float) -> void:
    var stray := Vector3(_dice.randf_range(-1, 1), _dice.randf_range(-1, 1), _dice.randf_range(-1, 1))
    var up := _dice.randf_range(0.55, 0.95)
    var drift := (Vector3.UP * up + stray * Vector3(0.14, 0.0, 0.14) * up).lerp(speed * 0.05 + Vector3.UP * 0.45 + stray * 0.30, flow)
    var life := 1.15 * lerpf(_dice.randf_range(0.65, 1.0), _dice.randf_range(0.46, 0.56), flow)
    var size := bulk * lerpf(_dice.randf_range(0.46, 0.86), _dice.randf_range(0.52, 0.72), flow)
    var long := speed.normalized() * minf(speed.length() * 0.045, 1.3) * flow
    multimesh.set_instance_transform(_next, Transform3D(Basis(drift, long, Vector3(lerpf(0.18, 0.03, flow), lerpf(0.35, 0.60, flow), 0.6)), at))
    multimesh.set_instance_custom_data(_next, Color(fposmod(born, SPAN), life, size, _dice.randf()))
    _next = (_next + 1) % PUFFS
    _till = maxf(_till, born + life)


## 機体は前のコマと今のコマの間に描かれるので、煙も同じ所まで戻して、機体より先に出ないようにする
func _process(_delta: float) -> void:
    var lag := (1.0 - Engine.get_physics_interpolation_fraction()) * _dt if Engine.get_physics_frames() == _tick else 0.0
    visible = _till > _now - lag
    if visible:
        _paint.set_shader_parameter("clock", fposmod(_now - lag, SPAN))
