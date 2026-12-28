extends Node
## 全身図の画面の舞台。組み上がった本物のNEXUSをそのまま使い、カメラだけを機体の足元の前へ低く置く。
## 灯りを消した姿から起動させ、最後にカメラをNEXUSのいつもの位置へ動かして、操作をNEXUSへ渡す。
## 部屋も自機も作り直さない。変えた物（灯り、部屋の明るさ、武器の台、検査の輪）は、終わる時に全部戻す。
const Lamps = preload("res://scripts/sera_title_lamps.gd")
const DisplayProfile = preload("res://scripts/sera_display_profile.gd")
const AIM := Vector3(0.34, 0.0, 1.0)   # 機体から見たカメラの向き（少し右の前）
const LENS := 46.0                     # 720×1280 の時の縦の画角
const EYE_ABOVE_PAD := 0.16            # 台の面から、カメラまでの高さ
const TOP_LINE := 0.245                # 機体の頭を置く、画面の上からの割合（ロゴのすぐ下）
const FOOT_LINE := 0.955               # 足元
const SIDE_LINE := 1.06                # 横のはみ出しの許し。広い翼や砲は、少し切れてよい
const DARK := 0.42                     # 起動前の部屋の明るさ
const LIT := 0.80                      # 起動した後の部屋の明るさ
const RACK_DEPTH := 1.6                # 武器の台を、床の下へ沈めておく深さ（m）

var lamps := Lamps.new()
var _world: Node3D
var _cam: Camera3D
var _room_light := 1.0
var _base_eye := Vector3.ZERO
var _look := Vector3.ZERO
var _sway := 0.0
var _power := 0.0
var _travelling := false
var _from := Transform3D.IDENTITY
var _from_fov := 60.0
var _heart := Vector3.ZERO             # 機体の真ん中。カメラが動く間、画面の外へ逃がさない


## 機体が組み上がっていない時は false。その時は、いつものNEXUSをそのまま見せる。
func bind(world: Node3D) -> bool:
    var rig := world.get("sera_display_rig") as Node3D
    _cam = world.get("cam") as Camera3D
    if _cam == null or not is_instance_valid(rig) or not bool(rig.get("equipment_display_ready")):
        return false
    _world = world
    process_priority = 8990     # NEXUSのカメラと輪郭線（9000〜）より先に動かす
    _room_light = float(world.get("_ambience_value"))
    # 選択の枠を計算させず、操作も受けない。NEXUSの「移動中」と同じ状態にする
    world.set("in_transition", true)
    (world.get("hud") as Control).hide()
    world.call("_nexus_set_room_mark_visible", false)
    _sink_rack(1.0)
    var motion: Object = world.get("nexus_room_motion")
    if motion != null:
        motion.call("set_customize_scan_parked", true)   # 検査の輪は、機体の前を通るので上へ止める
    var racked: Array[MeshInstance3D] = []
    if world.get("_weapon_rack") != null:
        racked = world.get("_weapon_rack").mounted_pieces()
    lamps.bind(rig, world, racked)
    if not _frame_low():
        finish()
        return false
    set_power(0.0)
    world.get_viewport().size_changed.connect(_on_resized)
    return true


func _sink_rack(amount: float) -> void:
    var rack: Object = _world.get("_weapon_rack")
    if rack != null:
        rack.call("sink", RACK_DEPTH * amount)


## 機体の大きさに合わせて、足元の低い所から見上げる位置を決める。
func _frame_low() -> bool:
    var points := PackedVector3Array()
    for part: PackedVector3Array in (_world.get("target_parts") as Dictionary).get("CUSTOMIZE", []):
        for i in range(0, part.size(), maxi(1, part.size() / 60)):
            points.append(part[i])
    var view := _world.get_viewport().get_visible_rect().size
    if points.is_empty() or view.x <= 0.0:
        return false
    var pad: Vector3 = _world.SERA_STAGE_ORIGIN + Vector3.UP * _world.STAGE_PAD_TOP
    _cam.fov = DisplayProfile.vertical_fov(LENS, view)
    var way := AIM.normalized()
    var near := 2.0
    var far := 14.0
    for step in 18:
        var gap := (near + far) * 0.5
        if _fits(points, pad + way * gap + Vector3.UP * EYE_ABOVE_PAD, pad, view):
            far = gap
        else:
            near = gap
    _aim_at(points, pad + way * far + Vector3.UP * EYE_ABOVE_PAD, pad)
    var top := pad.y
    for p in points:
        top = maxf(top, p.y)
    _heart = Vector3(pad.x, (pad.y + top) * 0.5, pad.z)
    _base_eye = _cam.position
    lamps.face(_cam)
    return true


## 上下の中央がそろう向きへカメラを向ける。
func _aim_at(points: PackedVector3Array, eye: Vector3, pad: Vector3) -> Vector2:
    var flat := Vector3(pad.x - eye.x, 0.0, pad.z - eye.z).normalized()
    var top := -PI * 0.5
    var low := PI * 0.5
    for p in points:
        var away := p - eye
        var pitch := atan2(away.y, maxf(0.05, away.dot(flat)))
        top = maxf(top, pitch)
        low = minf(low, pitch)
    var half := tan(deg_to_rad(_cam.fov * 0.5))
    var aim_low := -PI * 0.25
    var aim_high := PI * 0.45
    for step in 24:
        var aim := (aim_low + aim_high) * 0.5
        # 頭と足の画面上の中央を、上下の線の中央へ
        var middle := (tan(top - aim) + tan(low - aim)) * 0.5 / half
        if middle > 1.0 - (TOP_LINE + FOOT_LINE):
            aim_low = aim
        else:
            aim_high = aim
    _cam.position = eye
    _look = eye + flat * cos(aim_low) + Vector3.UP * sin(aim_low)
    _cam.look_at(_look, Vector3.UP)
    return Vector2(tan(top - aim_low), tan(low - aim_low)) / half


func _fits(points: PackedVector3Array, eye: Vector3, pad: Vector3, view: Vector2) -> bool:
    var span := _aim_at(points, eye, pad)
    if (span.x - span.y) * 0.5 > FOOT_LINE - TOP_LINE:
        return false
    var half := tan(deg_to_rad(_cam.fov * 0.5)) * view.x / view.y
    var inside := _cam.global_transform.affine_inverse()
    for p in points:
        var q := inside * p
        if q.z > -0.3 or absf(q.x / q.z) > half * SIDE_LINE:
            return false
    return true


func _light_room(share: float) -> void:
    _world.set("_ambience_value", _room_light * share)
    _world.call("_apply_nexus_ambience")


## 部屋は暗い所から、灯りと一緒にいつもの明るさの少し手前まで戻す。
func set_power(value: float) -> void:
    _power = value
    lamps.set_power(value)
    _light_room(lerpf(DARK, LIT, smoothstep(0.1, 1.0, value)))


func start_travel() -> void:
    _travelling = true
    _from = _cam.transform
    _from_fov = _cam.fov


## 足元の低い所から、NEXUSのいつものカメラへ。progress は 0〜1。
func travel(progress: float) -> void:
    var ease_t := progress * progress * progress * (progress * (progress * 6.0 - 15.0) + 10.0)
    var goal: Transform3D = _world.get("overview_pose")
    # 機体が同じ割合で小さくなるように、離れる距離を進める
    var near := _from.origin.distance_to(_heart)
    var far := goal.origin.distance_to(_heart)
    var along := (near * pow(far / near, ease_t) - near) / (far - near) if far > near + 0.01 else ease_t
    var eye := _from.origin.lerp(goal.origin, along)
    # 向きは「機体の真ん中から、どれだけ外して見るか」で決める。機体は画面の中に残る
    var start := _aside(_from)
    var turn := _toward(eye) + start.lerp(_aside(goal), ease_t)
    _cam.transform = Transform3D(Basis.from_euler(Vector3(turn.x, turn.y, 0.0)), eye)
    _cam.fov = lerpf(_from_fov, float(_world.get("overview_fov")), ease_t)
    lamps.set_power(_power, smoothstep(0.0, 0.45, progress))
    _light_room(lerpf(lerpf(DARK, LIT, smoothstep(0.1, 1.0, _power)), 1.0, ease_t))
    _sink_rack(1.0 - smoothstep(0.40, 0.95, progress))


## eye から機体の真ん中を見る時の、上下と左右の向き。
func _toward(eye: Vector3) -> Vector2:
    var away := _heart - eye
    return Vector2(atan2(away.y, Vector2(away.x, away.z).length()), atan2(-away.x, -away.z))


func _aside(pose: Transform3D) -> Vector2:
    var turn := pose.basis.get_euler()
    return Vector2(turn.x, turn.y) - _toward(pose.origin)


## 変えた物を全部戻して、NEXUSの操作を始める。途中でやめる時も、ここを通る。
func finish() -> void:
    if not is_instance_valid(_world):
        return
    if _world.get_viewport().size_changed.is_connected(_on_resized):
        _world.get_viewport().size_changed.disconnect(_on_resized)
    lamps.release()
    _light_room(1.0)
    _sink_rack(0.0)
    var motion: Object = _world.get("nexus_room_motion")
    if motion != null:
        motion.call("set_customize_scan_parked", false)
    _cam.transform = _world.get("overview_pose")
    _cam.fov = float(_world.get("overview_fov"))
    _world.call("_overview_arrived")
    (_world.get("hud") as Control).show()
    _world = null


func _process(delta: float) -> void:
    if not is_instance_valid(_world):
        return
    # NEXUSの「移動が終わらない時の立て直し」が、この間に働かないようにする
    _world.set("nexus_transition_elapsed", 0.0)
    if _travelling:
        return
    # 手持ちではなく、据え置きの台がゆっくり動く程度
    _sway += delta
    var side := _cam.basis.x * sin(_sway * 0.35)
    _cam.position = _base_eye + side * 0.05
    _cam.look_at(_look + side * 0.012, Vector3.UP)


func _on_resized() -> void:
    if is_instance_valid(_world) and not _travelling:
        _frame_low()
