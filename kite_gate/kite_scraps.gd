extends MultiMeshInstance3D
## 戦場の床に、始めから散らばっている鉄の欠片。錐揉みの前だけ、その場でカタカタ鳴り、止み、突っ込んで来る側から押し流されて、また床に落ち着く。
## 置き場所は戦場に固定。一辺 TILE の敷き詰めを繰り返すので、どこまで走っても足元にある。全部まとめて1回で描く。
## 時刻は戦闘の時間割(kite_moves.gd)だけが進める。
const PIECE := preload("res://kite_gate/wind_strips.tscn")
const COUNT := 100
const TILE := 24.0
const EDGE := 2.5            # 一番遠い所で、小さく消えて入れ替わる幅
const BLOWN := 0.75          # 押し流されてから落ち着くまで
var _at := PackedVector2Array()
var _turn := PackedFloat32Array()
var _size := PackedFloat32Array()
var _centre := Vector3.INF
var _floor_y := 0.0
var _t := 0.0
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
    sample.free()

## 戦場に入った時に1回。並びはいつも同じ
func lay(origin: Vector3) -> void:
    _floor_y = origin.y
    var kin := RandomNumberGenerator.new()       # 見た目だけの乱数。技を選ぶ乱数を進めない
    kin.seed = 20261230
    _at.resize(COUNT)
    _turn.resize(COUNT)
    _size.resize(COUNT)
    for i in COUNT:
        # 10×10の升に1枚ずつ。升の中でばらけさせ、固まりと空きを作る
        _at[i] = Vector2(i % 10 + kin.randf_range(-0.35, 1.35), i / 10 + kin.randf_range(-0.35, 1.35)) * TILE / 10.0
        _turn[i] = kin.randf() * TAU
        _size[i] = kin.randf_range(0.30, 0.52) if i % 3 != 0 else kin.randf_range(0.52, 0.80)
    quiet()
    _place(origin)

func quiet() -> void:
    _rattle_from = INF
    _gust_from = INF
    _t = 0.0

func rattle(seconds: float) -> void:
    _t = 0.0
    _rattle_from = 0.0
    _rattle_for = seconds

## way へ押し流す
func gust(way: Vector3, seconds: float) -> void:
    _gust_from = _t
    _gust_for = seconds
    _way = way

func advance(dt: float, centre: Vector3) -> void:
    var busy := _rattle_from < INF or _gust_from < INF
    if not busy and _centre.distance_squared_to(centre) < 0.04:
        return
    _t += dt
    if _gust_from < INF and _t > _gust_from + _gust_for + BLOWN:
        # 流れ着いた所が、新しい置き場所になる
        for i in COUNT:
            var slid := _way * _slide(i, 1.0)
            _at[i] += Vector2(slid.x, slid.z)
        quiet()
    elif _gust_from == INF and _rattle_from < INF and _t > _rattle_from + _rattle_for + 3.0:
        quiet()
    _place(centre)

func _slide(i: int, u: float) -> float:
    return 0.5 + (1.6 + 1.9 * fmod(i * 0.27, 1.0)) * (1.0 - pow(1.0 - u, 2.2))

func _place(centre: Vector3) -> void:
    _centre = centre
    custom_aabb = AABB(Vector3(centre.x - TILE, _floor_y - 1.0, centre.z - TILE), Vector3(TILE * 2.0, 6.0, TILE * 2.0))
    var shake := 0.0
    if _t >= _rattle_from and _t < _rattle_from + _rattle_for:
        var u := (_t - _rattle_from) / _rattle_for
        shake = smoothstep(0.0, 0.35, u) * (1.0 - smoothstep(0.94, 1.0, u))
    var push := 0.0
    var blown := 0.0
    if _t >= _gust_from:
        push = clampf((_t - _gust_from) / _gust_for, 0.0, 1.0)     # じわじわ、風下へずれる
        blown = clampf((_t - _gust_from - _gust_for) / BLOWN, 0.0, 1.0)
    for i in COUNT:
        var p := Vector3(_at[i].x, 0.0, _at[i].y)
        var up := 0.0
        var tip := 0.0
        if shake > 0.0:
            # 1枚ずつ違う速さで、縁を打って鳴る
            var beat := _t * (38.0 + 17.0 * fmod(i * 0.618, 1.0)) + i
            up = (0.16 + 0.16 * fmod(i * 0.381, 1.0)) * shake * absf(sin(beat))
            tip = 0.60 * shake * sin(beat)
        if push > 0.0:
            p += _way * (0.5 * push * push if blown <= 0.0 else _slide(i, blown))
            if blown <= 0.0:
                tip += 0.22 * push * sin(_t * 60.0 + i)
                up += 0.05 * push * absf(sin(_t * 60.0 + i))
            else:
                up += (0.25 + 0.45 * fmod(i * 0.381, 1.0)) * sin(PI * blown)
                tip += TAU * smoothstep(0.0, 0.95, blown)
        # 自機に一番近い繰り返しを出す
        var gap := Vector2(fposmod(p.x - centre.x + TILE * 0.5, TILE) - TILE * 0.5, fposmod(p.z - centre.z + TILE * 0.5, TILE) - TILE * 0.5)
        if push > 0.0 and blown <= 0.0:
            # 来る側の欠片だけが、先に跳ね続ける。反対側は動かないので、突っ込んで来る向きが分かる
            var toward := -(gap.x * _way.x + gap.y * _way.z)
            var part := smoothstep(0.2, 1.0, toward) * smoothstep(0.0, 0.10, push)
            var bounce := absf(sin((_t - _gust_from) * (15.0 + 6.0 * fmod(i * 0.618, 1.0)) + i * 0.7))
            up += (0.30 + 0.45 * fmod(i * 0.381, 1.0)) * bounce * part
            tip += 1.3 * part * sin((_t - _gust_from) * 13.0 + i)
        var seen := smoothstep(0.0, EDGE, TILE * 0.5 - maxf(absf(gap.x), absf(gap.y)))
        var axis := _way.cross(Vector3.UP).normalized() * -1.0 if push > 0.0 else Vector3.RIGHT.rotated(Vector3.UP, _turn[i])
        var pose := Basis(axis, tip) * Basis(Vector3.UP, _turn[i])
        multimesh.set_instance_transform(i, Transform3D(pose.scaled(Vector3.ONE * maxf(0.001, _size[i] * seen)),
            Vector3(centre.x + gap.x, _floor_y + up, centre.z + gap.y)))
