extends Node3D
## 四脚の機体クアッド(2つの型で共用)。関節ごとの剛体メッシュで、動作はGLBの中の23種。+Z が正面、床は Y=0。
## 基本の関節18個はどちらの型にもある。防盾・中筒・砲架・小物・羽根・シリンダーは、タイプ2だけにある。
## 動作から読むのは、車体・砲塔・砲・4つの車輪の位置と、ひざの向き。脚はいつも車輪へ届くように解き直すので、
## 動作のつなぎ目でも、加速で車体が傾いても、床に着いた車輪は床から離れない。
const Travel = preload("res://boss_motion/travel.gd")
const GlbFile = preload("res://boss_motion/glb_file.gd")
const CLIPS := ["WeightShift_360", "Back", "MainCannon_Fire", "Vulcan_Fire", "Vulcan_Sweep_L", "Vulcan_Sweep_R", "DoubleSpin_L", "DoubleSpin_R",
    "Stomp_L", "Stomp_R", "LegSweep_L", "LegSweep_R", "Charge_L", "Charge_R", "Pounce", "BackKick",
    "Hit", "Down_FL", "Down_FR", "Down_RL", "Down_RR", "Defeat", "Intro"]
const IDLE := "WeightShift_360"
const LEGS := ["F_L", "F_R", "R_L", "R_R"]
const GUNS := ["Main_Recoil", "Rotary_L", "Rotary_R"]
## 砲塔に対して砲を振れる幅(左右、上、下。ラジアン)
const REACH := [Vector3(0.16, 0.16, 0.42), Vector3(0.45, 0.30, 0.66), Vector3(0.45, 0.30, 0.66)]
const WHEEL := 0.577
## 砲塔の上で自分で動く小物。観測器と、4枚の放熱ふた
const TRIM := ["Sensor", "Vent1_L", "Vent1_R", "Vent2_L", "Vent2_R"]
## 撃破の時、目と動力炉の灯が消えていく時刻と明るさ。床へ落ちた時に一度落ち、またたいて消える
const BLACKOUT := [[2.94, 1.0], [3.00, 0.3], [3.16, 0.85], [3.30, 0.35], [3.8, 0.04]]
## 車体が傾く時の中心
const MIDDLE := Vector3(0.0, 1.5, 0.0)

## 動作の1コマ。向きと位置は、すべて機体の足元を原点にした値
class Stance:
    var hull := Transform3D.IDENTITY
    var turret := 0.0
    ## 砲塔が台座からせり上がった高さ
    var lift := 0.0
    var guns: Array[Vector2] = [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO]
    var slide := 0.0
    var spin := Vector2.ZERO
    ## 動力炉の羽根の角度
    var fan := 0.0
    var trim: Array[Quaternion] = []
    var hubs := PackedVector3Array()
    ## 車体から見た、ひざが張り出す向き
    var bends := PackedVector3Array()

var model: Node3D
var joints := {}
var meshes: Array[MeshInstance3D] = []
## 砲塔が相手を追って回った角度。車体の正面が0
var aim := 0.0
## 砲ごとの狙う所、狙いの強さ(0〜1)、動作の中で構えている時の砲の下げ角
var goal: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]
var hold := PackedFloat32Array([0.0, 0.0, 0.0])
var level := PackedFloat32Array([0.0, 0.0, 0.0])
## 0より大きい時、バルカンは砲塔の向いた先のこの距離、この高さを狙う
var fan := 0.0
var fan_height := 0.95
## 砲塔の向いた方へ、車体ごと伏せる角度
var stoop := 0.0
## 宙から床へ落ちている間。つなぎを、だんだん速くなる落ち方にする
var dropping := false
## 後ろの車輪が、その場で空回りする速さ(毎秒メートル)
var burn := 0.0
## 砲口(砲の関節から見た位置)。バルカンは、いちばん上の砲身から撃つ。前後の長さは型ごとに違う
var muzzles: Array[Vector3] = [Vector3(0.0, 0.0, 2.2725), Vector3(0.0, 0.108, 0.578), Vector3(0.0, 0.108, 0.578)]
## 車輪が床をつかんで転がる割合
var grip := 1.0
## 式で作る動き(quad_poser.gd)。名前が @ で始まる動作を受け持つ。無ければGLBの動作だけを使う
var poser: RefCounted

## 撃破で機体から外れた節 {名前: 世界での置き場所}。節の動きの代わりに、ここへ置く
var torn := {}
## 灯りの強さ(撃破で消していく)
var lamp := 1.0
var _names := {}
var _paths := {}
var _player: AnimationPlayer
var _hull: Node3D
var _turret: Node3D
var _turret_rest := Vector3.ZERO
## 砲と一緒に向きを変える、防盾・主砲の中筒・バルカンの本体。無い型では null か空
var _mantlet: Node3D
var _sleeve: Node3D
var _pods: Array[Node3D] = []
var _fan: Node3D
var _trim: Array[Node3D] = []
## ひざの裏の伸縮シリンダー。筒と棒は、いつも互いを向く
var _cylinder: Array[Node3D] = []
var _rod: Array[Node3D] = []
var _strut: Array[Vector3] = []
var _lamps: Array[BaseMaterial3D] = []
var _lit := 1.0
var _guns: Array[Node3D] = []
var _seat: Array[Vector3] = []
var _hip: Array[Node3D] = []
var _knee: Array[Node3D] = []
var _ball: Array[Node3D] = []
var _shin := PackedFloat32Array()
var _hip_rest: Array[Basis] = []
var _knee_rest: Array[Basis] = []
var _barrel: Array[Basis] = [Basis.IDENTITY, Basis.IDENTITY, Basis.IDENTITY]
var _shown := Stance.new()
var _current := ""
var _blending := false
var _blended := 0.0
var _spun := Vector2.ZERO
var _fanned := 0.0
var _sway := Vector3.ZERO
var _sway_speed := Vector3.ZERO
var _rolled: Array[Quaternion] = []
var _hub_was := PackedVector3Array()
var _hub_step := PackedVector3Array()


## kind は quad_contract.gd の TYPES の1つ。
func load_model(kind: Dictionary, anchor_height: float) -> bool:
    var path := str(kind.model)
    if not FileAccess.file_exists(path):
        return false
    var parser := GLTFDocument.new()
    var state := GLTFState.new()
    if parser.append_from_buffer(GlbFile.bytes(path), path.get_base_dir(), state) != OK:
        return false
    # 振りの速い所が角ばらないよう、毎秒60コマで焼く。動かない関節の位置も残す(省くと、砲塔の高さが0へ戻される)
    model = parser.generate_scene(state, Travel.FPS, false, false) as Node3D
    if model == null:
        return false
    _paths = Travel.read(state)
    muzzles[1].z = float(kind.rotary)
    muzzles[2].z = float(kind.rotary)
    name = "QuadActor"
    add_child(model)
    model.position.y = -anchor_height
    for node in model.find_children("*", "", true, false):
        if node is AnimationPlayer:
            _player = node
        elif node is MeshInstance3D:
            meshes.append(node)
            for i in node.mesh.get_surface_count():
                var paint := node.mesh.surface_get_material(i) as BaseMaterial3D
                if paint != null and paint.emission_enabled and not paint in _lamps:
                    _lamps.append(paint)
        elif node is Node3D:
            joints[String(node.name)] = node
            # 輪郭線は、物理で動く節ごとに位置を読む。関節にも指定しないと、速い振りで線だけがずれる
            node.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
    if _player == null or meshes.is_empty():
        return false
    for clip in _player.get_animation_list():
        _names[String(clip)] = clip
    for clip: String in CLIPS:
        if not _names.has(clip):
            push_error("%s: model lacks the clip %s" % [kind.title, clip])
            return false
    _player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
    _hull = joints["Chassis"]
    _turret = joints["Turret"]
    _turret_rest = _turret.position
    _mantlet = joints.get("Mantlet")
    _sleeve = joints.get("Main_Sleeve")
    _fan = joints.get("Fan")
    for id: String in ["Vulcan_L", "Vulcan_R"]:
        if joints.has(id):
            _pods.append(joints[id])
    for id: String in TRIM:
        if joints.has(id):
            _trim.append(joints[id])
    for id: String in GUNS:
        _guns.append(joints[id])
        _seat.append((joints[id] as Node3D).position)
    for id: String in LEGS:
        var hip: Node3D = joints["Hip_" + id]
        var knee: Node3D = joints["Knee_" + id]
        var ball: Node3D = joints["Sphere_" + id]
        _hip.append(hip)
        _knee.append(knee)
        _ball.append(ball)
        _shin.append(ball.position.length())
        var way := (knee.position + ball.position).normalized()
        var bend := (knee.position - way * knee.position.dot(way)).normalized()
        var side := way.cross(bend).normalized()
        _hip_rest.append(_frame(knee.position, side).inverse())
        _knee_rest.append(_frame(ball.position, side).inverse())
        _rolled.append(Quaternion.IDENTITY)
        if joints.has("Cyl_" + id):
            _cylinder.append(joints["Cyl_" + id])
            _rod.append(joints["Rod_" + id])
            _strut.append((knee.position + _rod[-1].position - _cylinder[-1].position).normalized())
    _hub_step.resize(4)
    return true


func clip_length(clip: String) -> float:
    if poser != null and poser.has(clip):
        return poser.length(clip)
    return _player.get_animation(_names[clip]).length


## 動作がその時刻までに機体を進める量。x 左、y 左回り、z 前。
func travel(clip: String, time: float) -> Vector3:
    if poser != null and poser.has(clip):
        return Vector3.ZERO
    return Travel.at(_paths.get(clip, PackedFloat32Array()), time)


# --- reading the clip ---------------------------------------------------

static func _frame(way: Vector3, side: Vector3) -> Basis:
    var x := way.normalized()
    return Basis(x, side.cross(x), side)


static func _yaw(way: Vector3) -> float:
    return atan2(way.x, way.z)


static func _look(way: Vector3) -> Vector2:
    return Vector2(_yaw(way), atan2(-way.y, Vector2(way.x, way.z).length()))


static func _toward(look: Vector2) -> Vector3:
    return Vector3(sin(look.x) * cos(look.y), -sin(look.y), cos(look.x) * cos(look.y))


func _read() -> Stance:
    var s := Stance.new()
    s.hull = _hull.transform
    var q := _turret.quaternion
    s.turret = _yaw(s.hull.basis.z) + 2.0 * atan2(q.y, q.w)
    s.lift = _turret.position.y - _turret_rest.y
    var top := s.hull.basis * _turret.basis
    for i in 3:
        s.guns[i] = _look(top * _guns[i].basis.z)
    s.slide = (_guns[0].position - _seat[0]).dot(_guns[0].basis.z)
    var l := _guns[1].quaternion
    var r := _guns[2].quaternion
    s.spin = Vector2(2.0 * atan2(l.z, l.w), 2.0 * atan2(r.z, r.w))
    if _fan != null:
        var f := _fan.quaternion
        s.fan = 2.0 * atan2(f.z, f.w)
    for node in _trim:
        s.trim.append(node.quaternion)
    for i in 4:
        var ball := _hip[i].transform * (_knee[i].transform * _ball[i].position)
        s.hubs.append(s.hull * ball)
        var way := (ball - _hip[i].position).normalized()
        var knee := _hip[i].basis * _knee[i].position
        s.bends.append((knee - way * knee.dot(way)).normalized())
    return s


## 動作の、その時刻の姿勢を読む。つなぎの間は、見えていた姿勢から寄せていく。
func apply_pose(clip: String, time: float, link: float) -> void:
    var next: Stance
    if poser != null and poser.has(clip):
        next = poser.read(clip, time)
    else:
        if _current != clip:
            _player.play(_names[clip], 0.0)
            _current = clip
        _player.seek(clampf(time, 0.0, clip_length(clip) - 0.0001), true, true)
        next = _read()
    if clip == IDLE:
        # 待機の動作に入っている見回しは、相手をとらえている戦闘中には使わない
        for i in 3:
            next.guns[i].x -= next.turret
        next.turret = 0.0
    if _blending and link < 1.0:
        var eased := link * link if dropping else smoothstep(0.0, 1.0, link)
        var share := clampf((eased - _blended) / maxf(0.0001, 1.0 - _blended), 0.0, 1.0)
        _blended = maxf(_blended, eased)
        next.hull = _shown.hull.interpolate_with(next.hull, share)
        next.turret = lerp_angle(_shown.turret, next.turret, share)
        next.lift = lerpf(_shown.lift, next.lift, share)
        for i in _trim.size():
            next.trim[i] = _shown.trim[i].slerp(next.trim[i], share)
        next.slide = lerpf(_shown.slide, next.slide, share)
        for i in 3:
            next.guns[i] = Vector2(lerp_angle(_shown.guns[i].x, next.guns[i].x, share), lerpf(_shown.guns[i].y, next.guns[i].y, share))
        for i in 4:
            next.hubs[i] = _shown.hubs[i].lerp(next.hubs[i], share)
            next.bends[i] = _shown.bends[i].lerp(next.bends[i], share)
    else:
        _blending = false
    _shown = next
    var lit := 1.0
    if clip == "Defeat":
        var from: Array = [0.0, 1.0]
        for key: Array in BLACKOUT:
            lit = lerpf(from[1], key[1], clampf(inverse_lerp(from[0], key[0], time), 0.0, 1.0))
            if time < float(key[0]):
                break
            from = key
    lit *= lamp
    if not is_equal_approx(lit, _lit):
        _lit = lit
        for paint in _lamps:
            paint.emission_energy_multiplier = lit


## 見えている姿勢から、次の動作へつなぎ始める。
func capture_link() -> void:
    _blending = not _shown.hubs.is_empty()
    _blended = 0.0
    _spun += _shown.spin
    _fanned += _shown.fan
    if _blending:
        _shown.spin = Vector2.ZERO
        _shown.fan = 0.0


## 車体だけが回っている途中で動作を切り上げる時、機体の向きを、見えている車体の向きへ付け替える。返す値は回した角度。
## 砲塔と砲は aim の側で同じだけ戻すので、ここでは触らない。
func rebase() -> float:
    var turned := _yaw(_shown.hull.basis.z)
    if _shown.hubs.is_empty() or absf(turned) < 0.5:
        return 0.0
    var back := Transform3D(Basis(Vector3.UP, -turned), Vector3.ZERO)
    _shown.hull = back * _shown.hull
    for i in 4:
        _shown.hubs[i] = back * _shown.hubs[i]
    _sway = back * _sway
    _sway_speed = back * _sway_speed
    return turned


## 待機の動作の始まりの姿勢。式で作る動きは、ここからのずれで書く
func rest_stance() -> Stance:
    _player.play(_names[IDLE], 0.0)
    _current = IDLE
    _player.seek(0.0, true, true)
    var s := _read()
    for i in 3:
        s.guns[i].x -= s.turret
    s.turret = 0.0
    return s


func shown() -> Stance:
    return _shown


# --- showing it ---------------------------------------------------------

## 加速と減速の遅れ。車体は脚のばねに乗っていて、遅れて傾き、一度だけ戻り過ぎて収まる。push は加速度(機体から見た向き)。
func lean(push: Vector3, dt: float) -> void:
    var want := (-push * 0.02).limit_length(0.14)
    _sway_speed += ((want - _sway) * 34.0 - _sway_speed * 6.0) * dt
    _sway += _sway_speed * dt


func place(dt: float) -> void:
    var s := _shown
    var middle := s.hull * MIDDLE
    var axis := Vector3(_sway.z, 0.0, -_sway.x)
    var tilt := Basis(axis.normalized(), axis.length() * 0.62) if axis.length() > 0.0001 else Basis.IDENTITY
    var ahead := s.turret + aim
    tilt = Basis(Vector3(cos(ahead), 0.0, -sin(ahead)), stoop) * tilt
    var hull := Transform3D(tilt, middle + _sway - tilt * middle) * s.hull
    _hull.transform = hull
    _turret.basis = Basis(Vector3.UP, ahead - _yaw(hull.basis.z))
    _turret.position = _turret_rest + Vector3.UP * s.lift
    var top := hull * _turret.transform
    for i in 3:
        var look := s.guns[i] + Vector2(aim, 0.0)
        if hold[i] > 0.0:
            var spot := model.to_local(goal[i])
            if fan > 0.0:
                spot = Vector3(sin(ahead) * fan, fan_height, cos(ahead) * fan)
            var want := _look(spot - top * _seat[i])
            look = Vector2(lerp_angle(look.x, want.x, hold[i]), lerpf(look.y, want.y + s.guns[i].y - level[i], hold[i]))
        var turn := _look(top.basis.inverse() * _toward(look))
        var most: Vector3 = REACH[i]
        _barrel[i] = Basis(Quaternion(Vector3.BACK, _toward(Vector2(clampf(turn.x, -most.x, most.x), clampf(turn.y, -most.y, most.z)))))
        _guns[i].basis = _barrel[i] if i == 0 else _barrel[i] * Basis(Vector3.BACK, s.spin[i - 1] + _spun[i - 1])
        _guns[i].position = _seat[i] + (_barrel[i].z * s.slide if i == 0 else Vector3.ZERO)
    if _mantlet != null:
        _mantlet.basis = _barrel[0]
    if _sleeve != null:
        _sleeve.basis = _barrel[0]
        _sleeve.position = _seat[0] + _barrel[0].z * s.slide * 0.5
    for i in _pods.size():
        _pods[i].basis = _barrel[i + 1]
    if _fan != null:
        _fan.basis = Basis(Vector3.BACK, s.fan + _fanned)
    for i in _trim.size():
        _trim[i].quaternion = s.trim[i]
    for i in 4:
        _stand(i, s.hubs[i], hull, dt)
    for id: String in torn:
        (joints[id] as Node3D).global_transform = torn[id]


## 車輪 hub へ脚を届かせ、車輪は床の上を進んだ分だけ転がす。
func _stand(i: int, hub: Vector3, hull: Transform3D, dt: float) -> void:
    var hip := hull * _hip[i].position
    var thigh := _knee[i].position.length()
    var shin := _shin[i]
    var far := clampf(hip.distance_to(hub), absf(thigh - shin) + 0.01, thigh + shin - 0.0005)
    var way := (hub - hip).normalized()
    var side := way.cross(hull.basis * _shown.bends[i]).normalized()
    var along := (thigh * thigh - shin * shin + far * far) / (2.0 * far)
    var knee := hip + way * along + side.cross(way) * sqrt(maxf(0.0, thigh * thigh - along * along))
    var upper := _frame(knee - hip, side) * _hip_rest[i]
    var lower := _frame(hip + way * far - knee, side) * _knee_rest[i]
    _hip[i].basis = hull.basis.inverse() * upper
    _knee[i].basis = upper.inverse() * lower
    if i < _cylinder.size():
        _brace(i)
    var base := model.global_transform
    var spot := base * hub
    if _hub_was.size() < 4:
        _hub_was.append(spot)
    var step := spot - _hub_was[i]
    step.y = 0.0
    _hub_was[i] = spot
    # 持ち上げた車輪は、床を転がらない
    var rolls := dt > 0.0 and hub.y < WHEEL + 0.04 and step.length() < 2.0
    _hub_step[i] = step if rolls else Vector3.ZERO
    if burn > 0.0 and i > 1:
        _rolled[i] = (Quaternion((base.basis * hull.basis).x.normalized(), burn * dt / WHEEL) * _rolled[i]).normalized()
    elif rolls and step.length() > 0.00001:
        _rolled[i] = (Quaternion(Vector3.UP.cross(step.normalized()), step.length() * grip / WHEEL) * _rolled[i]).normalized()
    _ball[i].basis = (base.basis * lower).inverse() * Basis(_rolled[i])


## ひざの裏の筒と棒を、互いへ向ける。
func _brace(i: int) -> void:
    var brace := (_knee[i].position + _knee[i].basis * _rod[i].position - _cylinder[i].position).normalized()
    _cylinder[i].basis = Basis(Quaternion(_strut[i], brace))
    _rod[i].basis = Basis(Quaternion(-_strut[i], _knee[i].basis.inverse() * -brace))


# --- asking -------------------------------------------------------------

func point(joint: String, local: Vector3 = Vector3.ZERO) -> Vector3:
    return (joints[joint] as Node3D).global_transform * local


## 脚の付け根。車体から見た位置
func hip_rest(i: int) -> Vector3:
    return _hip[i].position


## 車輪がこの1コマで床の上を動いた量。
func hub_step(i: int) -> Vector3:
    return _hub_step[i]


## 砲口の位置と、弾の出る向き。0 主砲、1 左、2 右
func muzzle(i: int) -> Transform3D:
    var top := _turret.global_transform
    return top * Transform3D(_barrel[i], _guns[i].position + _barrel[i] * muzzles[i])


## 砲の付け根。ここから見た向きに砲身が伸びる
func gun_seat(i: int) -> Vector3:
    return _turret.global_transform * _seat[i]
