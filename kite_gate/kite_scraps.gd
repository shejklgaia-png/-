extends MultiMeshInstance3D
## 錐揉みの間、床に散る鉄の欠片。カイトが上へ消えた後に降って来て、カタカタ鳴り、止み、来る側から風に押される。
## 全部まとめて1回で描く。出ていない時は隠す。時刻は戦闘の時間割(kite_moves.gd)だけが進める。
const PIECE := preload("res://kite_gate/wind_strips.tscn")
const COUNT := 64
const WIDE := 9.0            # この半径の中に散る。自機が走っても、足元に残るように
const DROP := 0.42
var _at := PackedVector3Array()
var _turn := PackedFloat32Array()
var _size := PackedFloat32Array()
var _late := PackedFloat32Array()
var _t := -1.0
var _rattle_from := INF
var _rattle_for := 1.0
var _gust_from := INF
var _gust_for := 1.0
var _way := Vector3.ZERO

func _init() -> void:
    name = "KiteFallenScraps"
    top_level = true
    cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
    var sample := PIECE.instantiate()
    var source := sample.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
    multimesh = MultiMesh.new()
    multimesh.transform_format = MultiMesh.TRANSFORM_3D
    multimesh.mesh = source.mesh
    multimesh.instance_count = COUNT
    custom_aabb = AABB(Vector3(-30, -1, -30), Vector3(60, 14, 60))
    sample.free()
    hide()

func clear() -> void:
    _t = -1.0
    hide()

## 自機の周りへ、上から降らせる
func rain(centre: Vector3, dice: RandomNumberGenerator) -> void:
    _at.resize(COUNT)
    _turn.resize(COUNT)
    _size.resize(COUNT)
    _late.resize(COUNT)
    var kin := RandomNumberGenerator.new()       # 見た目だけの乱数。技を選ぶ乱数を進めない
    kin.seed = hash(centre) ^ int(dice.state & 0xffff)
    for i in COUNT:
        var far := 0.9 + (WIDE - 0.9) * pow((i + 0.5) / COUNT, 0.72)
        _at[i] = centre + Vector3.BACK.rotated(Vector3.UP, i * 2.39996 + kin.randf_range(-0.25, 0.25)) * far
        _turn[i] = kin.randf() * TAU
        _size[i] = kin.randf_range(0.42, 0.92)
        _late[i] = kin.randf_range(0.0, 0.30)
    _t = 0.0
    _rattle_from = INF
    _gust_from = INF
    show()
    _draw_all()

func rattle(seconds: float) -> void:
    _rattle_from = _t
    _rattle_for = seconds

## way へ押し流す
func gust(way: Vector3, seconds: float) -> void:
    _gust_from = _t
    _gust_for = seconds
    _way = way

func advance(dt: float) -> void:
    if _t < 0.0:
        return
    _t += dt
    if _t > _gust_from + _gust_for + 0.9 or _t > 6.0:
        clear()
        return
    _draw_all()

func _draw_all() -> void:
    var shake := 0.0
    if _t >= _rattle_from and _t < _rattle_from + _rattle_for:
        var u := (_t - _rattle_from) / _rattle_for
        shake = smoothstep(0.0, 0.55, u) * (1.0 - smoothstep(0.94, 1.0, u))
    var push := 0.0
    var blown := 0.0
    if _t >= _gust_from:
        var g := (_t - _gust_from) / _gust_for
        push = 1.1 * g * g                                   # じわじわ、風下へずれる
        blown = maxf(0.0, _t - _gust_from - _gust_for)      # 通り過ぎた時に、まとめて吹き飛ぶ
    for i in COUNT:
        var drop := clampf((_t - _late[i]) / DROP, 0.0, 1.0)
        var p := _at[i]
        var up := 10.0 * (1.0 - drop * drop)
        var tip := (1.0 - drop) * 5.0
        if drop >= 1.0:
            var after := _t - _late[i] - DROP
            up = 0.22 * absf(sin(after * 13.0)) * exp(-after * 9.0)
            tip = 0.5 * sin(after * 13.0) * exp(-after * 8.0)
        if shake > 0.0:
            # 1枚ずつ違う速さで、縁を打って鳴る
            var beat := _t * (52.0 + 21.0 * fmod(i * 0.618, 1.0)) + i
            up += 0.075 * shake * absf(sin(beat))
            tip += 0.24 * shake * sin(beat)
        var scale_now := _size[i]
        if push > 0.0:
            p += _way * push * (0.6 + 0.7 * fmod(i * 0.381, 1.0))
            tip += 0.30 * minf(1.0, push)
            up += 0.05 * minf(1.0, push) * absf(sin(_t * 60.0 + i))
        if blown > 0.0:
            p += _way * blown * (7.0 + 5.0 * fmod(i * 0.27, 1.0))
            up += maxf(0.0, 3.4 * blown - 5.0 * blown * blown)
            tip += blown * 9.0
            scale_now *= 1.0 - smoothstep(0.35, 0.85, blown)
        var axis := _way.cross(Vector3.UP).normalized() * -1.0 if push > 0.0 else Vector3.RIGHT.rotated(Vector3.UP, _turn[i])
        var pose := Basis(axis, tip) * Basis(Vector3.UP, _turn[i])
        multimesh.set_instance_transform(i, Transform3D(pose.scaled(Vector3.ONE * maxf(0.001, scale_now)), p + Vector3.UP * maxf(0.0, up)))
