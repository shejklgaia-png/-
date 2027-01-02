extends Node3D
## ガトリングヘリの機体。動作はGLBに焼いたものを時刻で引く。+Zが正面、床はY=0。
## 回り続けるローターと銃身だけは動作から切り離し、ここで回す。動作が替わっても回転が途切れない。
const MODEL := "res://gheli_gate/GATLING_HELI.glb"
const Travel = preload("res://boss_motion/travel.gd")
const GlbFile = preload("res://boss_motion/glb_file.gd")
const CLIPS := ["Hover", "Gatling_Sweep", "Arrive", "Gear_Up", "Gear_Down", "Hit", "Down"]
const ROTORS := ["MainRotor", "TailRotor"]
const BARRELS := {"Barrel_L": 1.0, "Barrel_R": -1.0}
## 胴の中心の高さ(床から)。飛ぶ向きへの傾きは、ここを軸にする。
const PIVOT := 3.0
var model: Node3D
var joints := {}
var meshes: Array[MeshInstance3D] = []
var rotor_speed := 1.0
## GLB の外端 (m)。回転軸からの距離と、軸に沿った高さ。
const TIP_RADIUS := 2.608754
const TIP_Y := 0.208
const TAIL_RADIUS := 0.622
const CRUISE_RADIUS := 2.88
var main_form: MeshInstance3D
var tail_form: MeshInstance3D
var blade_speed := 1.0
var _extra_turn := 0.0
var _radius := CRUISE_RADIUS
var _parts: Array[Node3D] = []
var _source: Array[Transform3D] = []
var _player: AnimationPlayer
var _names := {}
var _rotor_track := {}
var _barrel_rest := {}
## 動作に書かれていない部品は、前の動作の姿勢を残さず元の位置へ戻す
var _rest: Array[Transform3D] = []
var _rotor_time := 0.0
var _barrel_angle := 0.0
var _anchor := 0.0
var _paths := {}
var _disc := Basis.IDENTITY
var _current := ""
var _blended := 0.0
## 左右を入れ替えて見せる(掃射の逆向き)
var mirrored := false
## 技が決める姿勢(bend() の値)。空なら、動作のまま
var pose := {}
var _steady := Transform3D.IDENTITY
var _steady_on := false
var _hover_rest := Vector3.ZERO
var _gear: Array = []              # [関節, 位置の列, 向きの列]
var _hoses := {}
var _glow: Array[StandardMaterial3D] = []
## 壊れた砲。銃身は止まったまま撃つ。回さず、揺らさない
var wrecked := {"L": false, "R": false}
var _stopped := {"L": 0.0, "R": 0.0}   # 壊れた時の銃身の角度
const SIDES := {"L": 1.0, "R": -1.0}

func load_model(anchor_height: float) -> bool:
    # PCKの更新ではGLBのまま（縮めてあることもある）届く。取り込み済みの時だけ場面として読む。
    if FileAccess.file_exists(MODEL):
        var parser := GLTFDocument.new()
        var state := GLTFState.new()
        if parser.append_from_buffer(GlbFile.bytes(MODEL), MODEL.get_base_dir(), state) == OK:
            model = parser.generate_scene(state, Travel.FPS) as Node3D
            _paths = Travel.read(state)
    if model == null and ResourceLoader.exists(MODEL, "PackedScene"):
        var scene := ResourceLoader.load(MODEL, "PackedScene") as PackedScene
        if scene != null:
            model = scene.instantiate() as Node3D
    if model == null:
        return false
    name = "HeliAttitude"
    add_child(model)
    preload("res://gheli_gate/gheli_look.gd").attach(model)
    _anchor = anchor_height
    model.position.y = -anchor_height
    for node in model.find_children("*", "", true, false):
        if node is AnimationPlayer:
            _player = node
        elif node is MeshInstance3D:
            meshes.append(node)
        elif node is Node3D:
            joints[String(node.name)] = node
    if _player == null or meshes.is_empty():
        return false
    for part in ROTORS + BARRELS.keys() + ["Body", "Muzzle_L", "Muzzle_R"]:
        if not joints.has(part):
            push_error("GATLING HELI rig lacks " + part)
            return false
    for clip in _player.get_animation_list():
        for wanted: String in CLIPS:
            if String(clip).trim_suffix("-loop") == wanted:
                _names[wanted] = clip
    if _names.size() != CLIPS.size():
        push_error("GATLING HELI lacks a motion")
        return false
    for part: String in BARRELS:
        _barrel_rest[part] = (joints[part] as Node3D).transform
    var free_spin: Array = ROTORS + BARRELS.keys()
    for wanted: String in CLIPS:
        var animation := _player.get_animation(_names[wanted])
        for i in animation.get_track_count():
            var leaf := String(animation.track_get_path(i)).get_file().get_slice(":", 0)
            if leaf in free_spin and animation.track_get_type(i) == Animation.TYPE_ROTATION_3D:
                if wanted == "Hover" and leaf in ROTORS:
                    _rotor_track[leaf] = i
                animation.track_set_enabled(i, false)
    for part: String in joints:
        if not part in free_spin:
            _parts.append(joints[part])
            _rest.append((joints[part] as Node3D).transform)
    _player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
    main_form = joints.MainRotor.get_node_or_null("MainRotor_form") as MeshInstance3D
    tail_form = joints.TailRotor.get_node_or_null("TailRotor_form") as MeshInstance3D
    if main_form == null or tail_form == null:
        push_error("GATLING HELI lacks rotor meshes")
        return false
    main_form.scale = Vector3(CRUISE_RADIUS / TIP_RADIUS, 1.0, CRUISE_RADIUS / TIP_RADIUS)
    _learn_rig()
    apply_pose("Arrive", 0.0, 1.0)
    spin(0.0, 0.0)
    return _rotor_track.size() == ROTORS.size()


func clip_length(clip: String) -> float:
    return _player.get_animation(_names[clip]).length


## 動作に付いている移動。x:左 y:左回り(ラジアン) z:前
func travel(clip: String, time: float) -> Vector3:
    return Travel.at(_paths[clip], time) if _paths.has(clip) else Vector3.ZERO


func apply_pose(clip: String, time: float, link: float) -> void:
    if _current != clip:
        _player.play(_names[clip], 0.0)
        _current = clip
    for i in _parts.size():
        _parts[i].transform = _rest[i]
    for part: String in BARRELS:
        (joints[part] as Node3D).position = (_barrel_rest[part] as Transform3D).origin
    _player.seek(clampf(time, 0.0, clip_length(clip) - 0.0001), true, true)
    if mirrored:
        _swap_sides()
    if not pose.is_empty():
        _bend()
    elif clip == "Gatling_Sweep":
        # 撃ち始めと撃ち終わりの反動を、1コマで跳ばさず、数コマに分ける
        var body := joints["Body"] as Node3D
        if _steady_on:
            body.transform = _steady.interpolate_with(body.transform, 0.30)
        _steady = body.transform
    _steady_on = clip == "Gatling_Sweep"
    if _source.is_empty():
        return
    if link >= 1.0:
        _source.clear()
        return
    var share := clampf((link - _blended) / maxf(0.0001, 1.0 - _blended), 0.0, 1.0)
    _blended = maxf(_blended, link)
    for i in _parts.size():
        _source[i] = _source[i].interpolate_with(_parts[i].transform, share)
        _parts[i].transform = _source[i]


## 今見えている姿勢を覚える。次の apply_pose() はここから寄せていく。
func capture_link() -> void:
    _blended = 0.0
    _source.resize(_parts.size())
    for i in _parts.size():
        _source[i] = _parts[i].transform


## barrel は銃身の速さ(1で毎秒4回転)
func spin(delta: float, barrel: float) -> void:
    var base := _player.get_animation(_names["Hover"])
    _rotor_time = fposmod(_rotor_time + delta * rotor_speed, base.length)
    for part: String in _rotor_track:
        (joints[part] as Node3D).quaternion = base.rotation_track_interpolate(_rotor_track[part], _rotor_time)
    var mast := joints["MainRotor"] as Node3D
    mast.basis = _disc * mast.basis
    _barrel_angle = fposmod(_barrel_angle + delta * barrel * TAU * 4.0, TAU)
    for part: String in BARRELS:
        (joints[part] as Node3D).basis = (_barrel_rest[part] as Transform3D).basis * Basis(Vector3.BACK, _stopped[part.right(1)] if wrecked[part.right(1)] else _barrel_angle * float(BARRELS[part]))


## Hover の姿勢・判定用の軸はそのまま。実メッシュと同じ変換で輪郭も回す。
## 主翼は毎秒4回転、尾翼は6回転なので、元の時計との差だけを加算する。
func drive_blades(dt: float, speed: float, reach: float, cutting: bool) -> Vector3:
    if _current == "Down":
        blade_speed = rotor_speed
    else:
        blade_speed = lerpf(blade_speed, speed, 1.0 - exp(-dt * (9.0 if speed > blade_speed else 4.5)))
    _extra_turn = fposmod(_extra_turn + (blade_speed - rotor_speed) * dt * TAU, TAU)
    tail_form.basis = Basis(Vector3.RIGHT, _extra_turn * 6.0)
    _radius = move_toward(_radius, reach, 3.6 * dt)
    # 長い羽根が尾翼を横切らないよう、尾翼の上縁まで必要な分だけ後縁を上げる。
    # 回転軸の関節・胴・攻撃面は動かさず、描画用の子メッシュだけに適用する。
    var mast := joints.MainRotor as Node3D
    var rear := mast.to_local(tail_form.global_position)
    var span := maxf(rear.length(), TAIL_RADIUS)
    var lift := maxf(0.0, asin(clampf(rear.y / span, -1.0, 1.0)) + asin((TAIL_RADIUS + 0.12 - TIP_Y) / span))
    var crown := Basis(Vector3.UP, _extra_turn * 4.0)
    if lift > 0.0:
        crown = Basis(rear.cross(Vector3.UP).normalized(), lift) * crown
    var extent := _radius
    var edge := Vector3.INF
    if cutting:
        var axis := (mast.global_basis * crown.y).normalized()
        var centre := mast.global_position + axis * TIP_Y
        var low := Vector3.DOWN.slide(axis)
        var slope := low.length()
        if slope > 0.1:
            # 左右の傾きや浮遊の揺れが変わっても、床へ食い込むのは先端の数cmまで。
            extent = minf(extent, (centre.y + 0.065) / slope)
            edge = centre + low * (extent / slope)
    var size := extent / TIP_RADIUS
    main_form.basis = crown * Basis.from_scale(Vector3(size, 1.0, size))
    return edge


## 飛ぶ向きへの傾きと、よろけの揺れ。x:機首下げ z:横の傾き(ラジアン)
func lean(pitch: float, roll: float, drop: float) -> void:
    var tilt := Basis.from_euler(Vector3(pitch, 0.0, roll))
    var pivot := Vector3.UP * (float(pose.get("y", PIVOT)) - _anchor)
    transform = Transform3D(tilt, pivot - tilt * pivot + Vector3.DOWN * drop)


## 胴に対する回転翼の面の傾き(ラジアン)
func disc(pitch: float, roll: float) -> void:
    _disc = Basis.from_euler(Vector3(clampf(pitch, -0.14, 0.14), 0.0, clampf(roll, -0.14, 0.14)))


func muzzle(side: String) -> Transform3D:
    return (joints["Muzzle_" + side] as Node3D).global_transform


func wreck(side: String) -> void:
    _stopped[side] = fposmod(_barrel_angle * float(BARRELS["Barrel_" + side]), TAU)
    wrecked[side] = true


func gun_point(side: String) -> Vector3:
    return (joints["Barrel_" + side] as Node3D).global_position


## 回転翼の面。[中心, 面の向き]
func rotor_disc() -> Array:
    var mast := joints["MainRotor"] as Node3D
    return [mast.global_position, mast.global_basis.y.normalized()]


func gun_meshes(side: String) -> Array[MeshInstance3D]:
    var out: Array[MeshInstance3D] = []
    for mesh in (joints["Gun_" + side] as Node3D).find_children("*", "MeshInstance3D", true, false):
        if mesh in meshes:
            out.append(mesh)
    return out


func body_point() -> Vector3:
    return (joints["Body"] as Node3D).global_position


func tail_point() -> Vector3:
    return (joints["TailRotor"] as Node3D).global_position


# --- 技の姿勢 -------------------------------------------------------------

func _learn_rig() -> void:
    _hover_rest = Vector3(0.0, 3.04, 0.0)
    var down := _player.get_animation(_names["Gear_Down"])
    for i in down.get_track_count():
        var leaf := String(down.track_get_path(i)).get_file().get_slice(":", 0)
        if (leaf.begins_with("Gear") or leaf.begins_with("Tail")) and not leaf in ROTORS and joints.has(leaf):
            _gear.append([joints[leaf], i, down.track_get_type(i)])
    for side: String in SIDES:
        var row: Array = []
        for k in 15:
            var hose := joints.get("Hose_%s_%02d" % [side, k]) as Node3D
            if hose != null:
                row.append(hose)
        _hoses[side] = row
    # 焼けた銃身。同じ形を少しだけふくらませて重ねる
    for part: String in BARRELS:
        for mesh in (joints[part] as Node3D).find_children("*", "MeshInstance3D", true, false):
            if String(mesh.name).ends_with("_ink") or (mesh as MeshInstance3D).mesh == null:
                continue
            var hot := StandardMaterial3D.new()
            hot.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
            hot.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
            hot.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
            hot.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
            hot.grow = true
            hot.grow_amount = 0.004
            hot.albedo_color = Color(0, 0, 0)
            var shell := MeshInstance3D.new()
            shell.name = "BarrelHeat"
            shell.mesh = (mesh as MeshInstance3D).mesh
            shell.material_override = hot
            shell.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
            shell.hide()
            mesh.add_child(shell)
            _glow.append(hot)
            shell.set_meta("heat", true)


## 銃身の赤み。0で消える
func heat(level: float) -> void:
    for part: String in BARRELS:
        for shell in (joints[part] as Node3D).find_children("BarrelHeat", "", true, false):
            (shell as Node3D).visible = level > 0.02
    for hot in _glow:
        hot.albedo_color = Color(0.95 * level, 0.20 * level + 0.25 * maxf(0.0, level - 0.7), 0.03 * level)


static func _flip(t: Transform3D) -> Transform3D:
    var b := t.basis
    return Transform3D(Basis(Vector3(b.x.x, -b.x.y, -b.x.z), Vector3(-b.y.x, b.y.y, b.y.z), Vector3(-b.z.x, b.z.y, b.z.z)),
        Vector3(-t.origin.x, t.origin.y, t.origin.z))


func _swap_sides() -> void:
    for part: String in joints:
        var node := joints[part] as Node3D
        if part.ends_with("_R") or "_R_" in part:
            continue
        var twin := part.replace("_L_", "_R_") if "_L_" in part else (part.trim_suffix("_L") + "_R" if part.ends_with("_L") else "")
        if twin != "" and joints.has(twin):
            var other := joints[twin] as Node3D
            var kept := _flip(node.transform)
            node.transform = _flip(other.transform)
            other.transform = kept
        elif part in ["Body", "ChinSensor", "TailGear"]:
            node.transform = _flip(node.transform)


## 角度は度。pitch は機首下げが+、yaw は左回りが+、roll は左下げ(右上げ)が-。
## a 腕の付け根の前後(+で腕が後ろへ)、e ひじ、h 付け根の開き(外が+)、g 銃の下向き(床から見た角度)、w 銃の開き(外が+)
func _bend() -> void:
    var body := joints["Body"] as Node3D
    var sway := body.transform
    var turn := Basis.from_euler(Vector3(deg_to_rad(pose.pitch), deg_to_rad(pose.yaw), deg_to_rad(pose.roll)))
    body.transform = Transform3D(turn * sway.basis, Vector3(pose.x, pose.y, pose.z) + (sway.origin - _hover_rest))
    if float(pose.gear) > 0.001:
        var down := _player.get_animation(_names["Gear_Down"])
        for row: Array in _gear:
            var t := clampf(float(pose.gear), 0.0, 1.0) * (down.length - 0.01)
            if row[2] == Animation.TYPE_ROTATION_3D:
                (row[0] as Node3D).quaternion = down.rotation_track_interpolate(row[1], t)
            elif row[2] == Animation.TYPE_POSITION_3D:
                (row[0] as Node3D).position = down.position_track_interpolate(row[1], t)
    for side: String in SIDES:
        var s: float = SIDES[side]
        var a := deg_to_rad(pose["a" + side])
        var e := deg_to_rad(pose["e" + side])
        var h := deg_to_rad(pose["h" + side])
        (joints["Shoulder_" + side] as Node3D).basis = Basis(Vector3.UP, s * h)
        (joints["ShoulderPitch_" + side] as Node3D).basis = Basis(Vector3.RIGHT, a)
        var elbow := joints["Elbow_" + side] as Node3D
        elbow.basis = Basis(Vector3.RIGHT, e)
        var gun := joints["Gun_" + side] as Node3D
        var at := _parts.find(gun)
        var rest := _rest[at]
        # 銃口は床に入れない。低い時は、床に触れる手前で止める。機体の傾きも数える
        var wrist: Vector3 = (body.transform * (joints["Shoulder_" + side] as Node3D).transform * (joints["ShoulderPitch_" + side] as Node3D).transform * elbow.transform) * rest.origin
        var high: float = (transform * (wrist + model.position)).y + _anchor
        var dip := asin(clampf(-(transform.basis * Vector3.BACK).y, -1.0, 1.0))
        var droop := minf(deg_to_rad(pose["g" + side]), asin(clampf((high - 0.68) / 2.3, -0.5, 1.0)) - dip)
        var level := droop - deg_to_rad(pose.pitch) - a - e
        var swing: float = s * deg_to_rad(pose["w" + side])
        # 大きく傾いた時も、銃は床から見て決めた向きを狙う(aim が1の時)
        if float(pose.aim) > 0.001:
            var goal := Basis(Vector3.UP, deg_to_rad(pose.yaw) + swing) * Basis(Vector3.RIGHT, droop) * Vector3.BACK
            var arm := turn * (joints["Shoulder_" + side] as Node3D).basis * (joints["ShoulderPitch_" + side] as Node3D).basis * elbow.basis
            var look := arm.inverse() * goal
            level = lerpf(level, clampf(-asin(clampf(look.y, -1.0, 1.0)), -0.9, 0.9), pose.aim)
            swing = lerpf(swing, clampf(atan2(look.x, look.z), -0.75, 0.75), pose.aim)
        gun.transform = Transform3D(Basis(Vector3.UP, swing) * Basis(Vector3.RIGHT, level) * Basis(Vector3.BACK, s * 0.2), rest.origin)
        # 送弾のホースは、銃に近い節ほど銃に付いて動く
        var moved := gun.transform * rest.affine_inverse()
        var row: Array = _hoses[side]
        for k in row.size():
            var hose := row[k] as Node3D
            var home := _rest[_parts.find(hose)]
            hose.transform = home.interpolate_with(moved * home, smoothstep(0.0, 1.0, float(k) / maxf(1.0, row.size() - 1.0)))
        # 油圧の筒は、ひじを向き、伸びた分だけ中の棒が出る
        var base := (_rest[_parts.find(joints["Strut_A_" + side])] as Transform3D).origin
        var foot := (joints["Shoulder_" + side] as Node3D).transform * (joints["ShoulderPitch_" + side] as Node3D).transform * elbow.transform
        var span := foot.origin - base
        var was := (_rest[_parts.find(joints["Strut_C_" + side])] as Transform3D).origin - base
        var aim := Basis(Quaternion(was.normalized(), span.normalized()))
        (joints["Strut_A_" + side] as Node3D).transform = Transform3D(aim, base)
        (joints["Strut_B_" + side] as Node3D).transform = Transform3D(aim, base + span.normalized() * (span.length() - was.length()))
        (joints["Strut_C_" + side] as Node3D).transform = Transform3D(aim, foot.origin)


## 撃った反動で、銃身が一瞬下がる
func kick(amount: float) -> void:
    for part: String in BARRELS:
        if wrecked[part.right(1)]:
            continue
        var node := joints[part] as Node3D
        node.position = (_barrel_rest[part] as Transform3D).origin - Vector3.BACK * amount
