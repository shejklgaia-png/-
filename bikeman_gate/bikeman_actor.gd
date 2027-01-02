extends Node3D
## バイシクルスターの機体。待機の動作の上に、技が決めた関節の角度を重ねる。+Z が正面、床は Y=0。
## 角度は度。左が +X。腕は「下ろした形から、横へ a 度上げ、前へ f 度回す」で決める。
const Travel = preload("res://boss_motion/travel.gd")
const GlbFile = preload("res://boss_motion/glb_file.gd")
const Ink = preload("res://bikeman_gate/bikeman_ink.gd")
const Glass = preload("res://bikeman_gate/bikeman_glass.gd")
const MODEL := "res://bikeman_gate/BIKEMAN.glb"
const IDLE := "Idle"
const SIDES := {"L": 1.0, "R": -1.0}
const LEG_LONG := 4.05             # 主脚の付け根から先まで
const TIP := Vector3(0.0, LEG_LONG, -0.06)
const SIDE_TIP := Vector3(0.0, 1.60, 0.0)
const HEIGHT := 4.74               # 待機の時の、車体の中心の高さ
const FINGERS := ["index", "middle", "ring", "pinky", "thumb"]
## 何もしていない時の値。y 車体の高さの差、tip 脚の先の高さ(tw を1にすると、車体の高さを脚の先から決める)
## dig 主翼の先を床へ刺してよい割合。0の間は、先が床より下へ行く分だけ体を持ち上げる
## pitch 機首下げ、yaw 左回り、roll 右へ傾く / lp 主脚を前へ、lr 主脚を左へ、lw 主脚を待機から離す割合 / ls 小脚を開く、lf 小脚を前へ
## sp 上体を前へ、sy 左へひねる、sr 右へ曲げる / hp hy 頭 / w 腕を縁から離す割合、a 横へ上げる、f 前へ回す、e ひじ、k ひじの向き(0前 90上)、h 手首、t 手のひらの向き、g 指を開く
## lt 主翼を長い軸のまわりにひねる。0で縁(線)が前、90で平たい側(面)が前
## lu 小脚をたたむ(+ 左、- 右)。横倒しで床の側になる方に使う / fl 1で、車体の一番低い所を床に載せる
## turn 体の長い軸のまわりの転がり。aw を1にすると、肩の真ん中を、手をついた所 pivot から (ax, ay, az) の点に置く。iL iR 手を床の点に留める割合
const REST := {"x": 0.0, "y": 0.0, "z": 0.0, "tip": 0.5, "tw": 0.0, "dig": 0.0, "pitch": 0.0, "yaw": 0.0, "roll": 0.0,
    "lp": -20.0, "lr": 0.0, "lt": 0.0, "lw": 0.0, "ls": 0.0, "lf": 0.0, "lu": 0.0, "fl": 0.0, "sp": 0.0, "sy": 0.0, "sr": 0.0, "hp": 0.0, "hy": 0.0, "look": 1.0,
    "wL": 0.0, "aL": 40.0, "fL": 0.0, "eL": 30.0, "kL": 0.0, "hL": 0.0, "tL": 0.0, "gL": 0.0,
    "turn": 0.0, "aw": 0.0, "ax": 0.0, "ay": 1.9, "az": 0.0, "iL": 0.0, "iR": 0.0,
    "wR": 0.0, "aR": 40.0, "fR": 0.0, "eR": 30.0, "kR": 0.0, "hR": 0.0, "tR": 0.0, "gR": 0.0}
var model: Node3D
var skeleton: Skeleton3D
var player: AnimationPlayer
var meshes: Array[MeshInstance3D] = []
var _bone := {}
var _home := Basis.IDENTITY           # 車体の元の向き
var _rest := {}                    # 胸(腕)や車体(脚)から見た、元の向き
var _arm := {}
## 手をついた所の中心と、両手の置き場。どれも世界の点。手は置いた後に動かさない
var pivot := Vector3.ZERO
var plants := {"L": [Vector3.ZERO, Vector3.BACK], "R": [Vector3.ZERO, Vector3.BACK]}
var wingless := false              # 主翼が外れた。ここからは、車体が床より下へ行かないように持ち上げる
var _low := []                     # 車体と小脚の、一番外の点 [骨, 骨から見た位置]
var _lift := 0.0
var _twist := 0.0
var _i_was := {"L": 0.0, "R": 0.0}
var _letting := {"L": false, "R": false} # 床から手を離している途中
var _rim_at := {}
var _last_arm := {}                      # 前のコマの、上腕と前腕と手の関節の向き
var _let_share := {"L": 0.0, "R": 0.0}   # 離している途中で、このコマに腕だけの形へ寄せる割合
var pulled := 0.0                        # 手が届く所まで体を動かした量
const ARM_A := 0.834               # 肩からひじ
const ARM_B := 1.073               # ひじから手首
const ARM_MOST := 1.875            # 伸ばし切る少し手前
const FLAT := [6.0, 10.0, 8.0]      # 床に広げる時に、指の節を伸ばす度
const WRIST := 0.10                # 手のひらを床に付けた時の手首の高さ
const PALM := 0.16                 # 手首から手のひらの真ん中まで
var leg_mesh: MeshInstance3D


func load_model(anchor_height: float) -> bool:
    # PCKの更新ではGLBのまま（縮めてあることもある）届く。取り込み済みの時だけ場面として読む。
    if FileAccess.file_exists(MODEL):
        var parser := GLTFDocument.new()
        var state := GLTFState.new()
        if parser.append_from_buffer(GlbFile.bytes(MODEL), MODEL.get_base_dir(), state) == OK:
            model = parser.generate_scene(state, Travel.FPS) as Node3D
    if model == null and ResourceLoader.exists(MODEL, "PackedScene"):
        var scene := ResourceLoader.load(MODEL, "PackedScene") as PackedScene
        if scene != null:
            model = scene.instantiate() as Node3D
    if model == null:
        return false
    name = "BikemanActor"
    add_child(model)
    model.position.y = -anchor_height
    for node in model.find_children("*", "", true, false):
        if node is Skeleton3D:
            skeleton = node
        elif node is AnimationPlayer:
            player = node
        elif node is MeshInstance3D:
            # 枠線の複製も同じ骨で動かす。付けないと枠線だけ基準姿勢のまま残る。
            node.set_meta(&"sera_outline_share_skin", true)
            Glass.dress(node)
            # 大きく動いても消えないよう、見える範囲を機体の動く大きさまで広げる
            node.custom_aabb = AABB(Vector3(-7, -4, -7), Vector3(14, 20, 14))
            meshes.append(node)
            if String(node.name).begins_with("Sera_Leg_Main"):
                leg_mesh = node
    if skeleton == null or player == null or meshes.is_empty():
        return false
    Ink.attach(meshes)
    _learn()
    _find_low()
    for clip in player.get_animation_list():
        if String(clip).begins_with(IDLE):
            player.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
            player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
            player.play(clip)
            player.advance(0.0)
            return true
    return false


func _learn() -> void:
    for i in skeleton.get_bone_count():
        _bone[skeleton.get_bone_name(i)] = i
    var hull := skeleton.get_bone_global_rest(_bone.body)
    _home = hull.basis.orthonormalized()
    var chest := skeleton.get_bone_global_rest(_bone.chest)
    _rest.leg = (hull.affine_inverse() * skeleton.get_bone_global_rest(_bone.leg_main)).basis
    for s: String in SIDES:
        for n: String in ["upperarm_", "forearm_", "hand_"]:
            _rest[n + s] = (chest.affine_inverse() * skeleton.get_bone_global_rest(_bone[n + s])).basis.orthonormalized()
        # 元の腕の向きを、上の a と f で表した時の枠
        var along: Vector3 = (_rest["upperarm_" + s] as Basis).y
        _arm[s] = _frame(s, rad_to_deg(atan2(Vector2(along.x, along.z).length(), -along.y)), rad_to_deg(atan2(along.z, along.x * float(SIDES[s])))).inverse()


## 腕の枠。Y が下ろした腕の向き(-Y)の逆、Z がひじを曲げて前腕が向かう側
func _frame(s: String, a: float, f: float) -> Basis:
    var side: float = SIDES[s]
    return Basis(Vector3.UP, -side * deg_to_rad(f)) * Basis(Vector3.BACK, side * deg_to_rad(a))


func advance_idle(delta: float) -> void:
    player.advance(delta)


func bone_point(bone: String) -> Vector3:
    return skeleton.global_transform * skeleton.get_bone_global_pose(_bone[bone]).origin


## 主翼の、世界での向き。Y が根元から先、Z が縁、X が平たい側。plain なら、ひねる前の向き
func wing_basis(plain := false) -> Basis:
    var b := (skeleton.global_transform.basis * skeleton.get_bone_global_pose(_bone.leg_main).basis).orthonormalized()
    return b * Basis(Vector3.UP, -deg_to_rad(_twist)) if plain else b


func tip_point() -> Vector3:
    return skeleton.global_transform * (skeleton.get_bone_global_pose(_bone.leg_main) * TIP)


func hip_point() -> Vector3:
    return bone_point("leg_main")


func hand_point(s: String) -> Vector3:
    return skeleton.global_transform * (skeleton.get_bone_global_pose(_bone["hand_" + s]) * Vector3(0.0, 0.5, 0.0))


## 手のひらの真ん中
func palm_point(s: String) -> Vector3:
    return skeleton.global_transform * (skeleton.get_bone_global_pose(_bone["hand_" + s]) * Vector3(0.0, PALM, 0.0))


func side_tip(s: String) -> Vector3:
    return skeleton.global_transform * (skeleton.get_bone_global_pose(_bone["leg_side_" + s]) * SIDE_TIP)


func _turn(bone: String, by: Basis) -> void:
    var i: int = _bone[bone]
    skeleton.set_bone_pose_rotation(i, skeleton.get_bone_pose_rotation(i) * by.get_rotation_quaternion())


func shoulder_mid() -> Vector3:
    return (bone_point("upperarm_L") + bone_point("upperarm_R")) * 0.5


## 車体の底(主翼の付け根の側)と、腰の付け根
func keel_point() -> Vector3:
    return skeleton.global_transform * (skeleton.get_bone_global_pose(_bone.body) * Vector3(0.0, -0.95, 0.1))


func hull_point() -> Vector3:
    return skeleton.global_transform * (skeleton.get_bone_global_pose(_bone.body) * Vector3(0.0, -0.1, 0.15))


## 待機の形で、車体が正面から左へどれだけ向いているか(度)
func _skew(hull: Basis) -> float:
    var turn := hull.orthonormalized() * _home.inverse()
    return rad_to_deg(atan2(turn.z.x, turn.z.z))


## 度で、機首下げ(前へ曲げる)、左回り、右へ傾ける
static func _euler(pitch: float, yaw: float, roll: float) -> Basis:
    return Basis(Vector3.UP, deg_to_rad(yaw)) * Basis(Vector3.RIGHT, deg_to_rad(pitch)) * Basis(Vector3.BACK, deg_to_rad(roll))


## 待機の姿勢を1コマ進め、その上に技の角度を重ねる。pin は脚の先を留める床の点(世界)、hold は留める割合
func pose(delta: float, v: Dictionary, pin: Vector3, hold: float) -> void:
    player.advance(delta)
    var hull_i: int = _bone.body
    # 待機の形で縁に置いた手を、車体から見た場所で覚えておく。上体をひねっても、手は縁に残る
    for s: String in SIDES:
        _rim_at[s] = skeleton.get_bone_global_pose(hull_i).affine_inverse() * skeleton.get_bone_global_pose(_bone["hand_" + s])
    var leg_i: int = _bone.leg_main
    var hull := skeleton.get_bone_global_pose(hull_i)
    var leg := hull.affine_inverse() * skeleton.get_bone_global_pose(leg_i)
    # 主脚。車体から見て、真下から前へ lp、左へ lr
    if float(v.lw) > 0.001:
        var down := Basis(Vector3.BACK, deg_to_rad(v.lr)) * Basis(Vector3.RIGHT, -deg_to_rad(v.lp))
        var bind := rad_to_deg(atan2((_rest.leg as Basis).y.z, -(_rest.leg as Basis).y.y))
        var goal := down * Basis(Vector3.RIGHT, deg_to_rad(bind)) * (_rest.leg as Basis)
        leg.basis = Basis(leg.basis.get_rotation_quaternion().slerp(goal.get_rotation_quaternion(), v.lw))
    # 動いた勢いで遅れて振れる分
    leg.basis = Basis(Vector3.BACK, deg_to_rad(v.get("lag_r", 0.0))) * Basis(Vector3.RIGHT, -deg_to_rad(v.get("lag_p", 0.0))) * leg.basis.orthonormalized() * Basis(Vector3.UP, deg_to_rad(v.lt))
    _twist = float(v.lt)
    skeleton.set_bone_pose_rotation(leg_i, leg.basis.get_rotation_quaternion())
    # 車体。中心(待機の高さ)を軸に傾ける
    var skew := _skew(hull.basis) * float(v.get("square", 0.0))
    v.sy += skew
    var bow := Transform3D(_euler(v.pitch, v.yaw - skew, v.roll) * Basis(Vector3.UP, deg_to_rad(v.turn)), Vector3.ZERO)
    var center := Vector3(0.0, HEIGHT, 0.0)
    var move := Basis(Vector3.UP, deg_to_rad(v.yaw)) * Vector3(v.x, 0.0, v.z) + Vector3.UP * float(v.y)
    var put := Transform3D(Basis.IDENTITY, center + move) * bow * Transform3D(Basis.IDENTITY, -center) * hull
    var tip := put * (leg * TIP)
    put.origin.y += (float(v.tip) - tip.y) * float(v.tw)
    if not wingless:
        tip = put * (leg * TIP)
        put.origin.y += maxf(0.0, 0.02 - tip.y) * (1.0 - clampf(float(v.dig), 0.0, 1.0)) * (1.0 - hold)
    if hold > 0.0:
        tip = put * (leg * TIP)
        put.origin += (skeleton.global_transform.affine_inverse() * pin - tip) * hold
    var root := skeleton.get_bone_global_pose(_bone.root)
    var local := root.affine_inverse() * put
    skeleton.set_bone_pose_position(hull_i, local.origin)
    skeleton.set_bone_pose_rotation(hull_i, local.basis.get_rotation_quaternion())
    # 上体は3つの背骨に分けて曲げる
    for part: Array in [["spine1", 0.30], ["spine2", 0.30], ["chest", 0.40]]:
        _turn(part[0], _euler(float(v.sp) * part[1], float(v.sy) * part[1], float(v.sr) * part[1]))
    pulled = 0.0
    for s: String in SIDES:
        var now := float(v["i" + s])
        if now < float(_i_was[s]) - 0.0001 and not _letting[s]:
            _letting[s] = true
        elif now > float(_i_was[s]) + 0.0001 or now <= 0.0:
            _letting[s] = false
        _let_share[s] = 1.0 - clampf(now / maxf(0.001, float(_i_was[s])), 0.0, 1.0)
        _i_was[s] = now
    if float(v.aw) + float(v.iL) + float(v.iR) > 0.001:
        _hang(v)
    for s: String in SIDES:
        var fold := clampf(float(v.lu) * float(SIDES[s]), 0.0, 1.0)
        if absf(float(v.ls)) + absf(float(v.lf)) + fold > 0.01:
            var i: int = _bone["leg_side_" + s]
            var was := skeleton.get_bone_pose_rotation(i)
            var out := lerpf(v.ls, -16.0, fold)
            skeleton.set_bone_pose_rotation(i, Basis(Vector3.RIGHT, -deg_to_rad(lerpf(v.lf, -92.0, fold))).get_rotation_quaternion() * Basis(Vector3.BACK, float(SIDES[s]) * deg_to_rad(out)).get_rotation_quaternion() * was)
    if wingless:
        _keep_off(v, delta)
        _hold_near(v)
    _turn("neck", _euler(float(v.hp) * 0.4, float(v.hy) * 0.45, 0.0))
    _turn("head", _euler(float(v.hp) * 0.6, float(v.hy) * 0.55, 0.0))
    for s: String in SIDES:
        if float(v["w" + s]) < 0.999:
            _grip_rim(s)
        if float(v["w" + s]) > 0.001:
            _pose_arm(s, v)
        if _letting[s]:
            # 離した形から、腕だけの形へ。前のコマの向きから少しずつ寄せるので、途中で裏返らない
            for k in 3:
                var i: int = _bone[["upperarm_", "forearm_", "hand_"][k] + s]
                skeleton.set_bone_pose_rotation(i, (_last_arm[["upperarm_", "forearm_", "hand_"][k] + s] as Quaternion).slerp(skeleton.get_bone_pose_rotation(i), _let_share[s]))
        elif float(v["i" + s]) > 0.001:
            _plant_arm(s, v["i" + s])
        for n: String in ["upperarm_", "forearm_", "hand_"]:
            _last_arm[n + s] = skeleton.get_bone_pose_rotation(_bone[n + s])


## 肩の真ん中を、手をついた所から決めた点へ運ぶ。腕の長さを超える時は、車体ごと手の方へ寄せる
func _hang(v: Dictionary) -> void:
    var to_model := skeleton.global_transform.affine_inverse()
    var mid := (skeleton.get_bone_global_pose(_bone.upperarm_L).origin + skeleton.get_bone_global_pose(_bone.upperarm_R).origin) * 0.5
    var goal := to_model * pivot + Basis(Vector3.UP, deg_to_rad(v.yaw)) * Vector3(v.ax, v.ay, v.az)
    var shift := (goal - mid) * float(v.aw)
    shift += _near(v, func(s: String, more: Vector3) -> Vector3:
        var reach := to_model * _wrist(s) - (skeleton.get_bone_global_pose(_bone["upperarm_" + s]).origin + shift + more)
        return reach.normalized() * maxf(0.0, reach.length() - ARM_MOST))
    var hull_i: int = _bone.body
    var root := skeleton.get_bone_global_pose(_bone.root)
    skeleton.set_bone_pose_position(hull_i, skeleton.get_bone_pose_position(hull_i) + root.basis.inverse() * shift)


## 床に置いた手が届く所まで、体を動かす量。置き終えた手は必ず守り、置いている途中の手は割合だけ
func _near(v: Dictionary, lack: Callable) -> Vector3:
    var sure := Vector3.ZERO
    var most := 0.0
    for s: String in SIDES:
        if not _letting[s]:
            most = maxf(most, float(v["i" + s]) if float(v["i" + s]) < 0.999 else 0.0)
    for i in 4:
        for s: String in SIDES:
            if not _letting[s] and float(v["i" + s]) >= 0.999:
                sure += lack.call(s, sure)
    pulled = maxf(pulled, sure.length())
    if most <= 0.0:
        return sure
    var all := sure
    for i in 4:
        for s: String in SIDES:
            if not _letting[s] and float(v["i" + s]) > 0.001:
                all += lack.call(s, all)
    return sure.lerp(all, most)


## 持ち上げた後で手が届かなくなったら、体を水平に手の方へ寄せる
func _hold_near(v: Dictionary) -> void:
    var space := skeleton.global_transform
    var shift := _near(v, func(s: String, more: Vector3) -> Vector3:
        var off := _wrist(s) - (space * skeleton.get_bone_global_pose(_bone["upperarm_" + s]).origin + more)
        var flat := Vector3(off.x, 0.0, off.z)
        return flat.normalized() * maxf(0.0, flat.length() - sqrt(maxf(0.04, ARM_MOST * ARM_MOST - off.y * off.y))))
    if shift.length() > 0.0005:
        var root := skeleton.get_bone_global_pose(_bone.root)
        skeleton.set_bone_pose_position(_bone.body, skeleton.get_bone_pose_position(_bone.body) + (space.basis * root.basis).inverse() * shift)


## 車体が床より下へ行く分だけ、体ごと持ち上げる。fl の分は、逆に床まで降ろす
func _keep_off(v: Dictionary, delta: float) -> void:
    if _low.is_empty():
        return
    var space := skeleton.global_transform
    var bottom := INF
    var poses := {}
    for row: Array in _low:
        if not poses.has(row[0]):
            poses[row[0]] = space * skeleton.get_bone_global_pose(row[0])
        bottom = minf(bottom, ((poses[row[0]] as Transform3D) * (row[1] as Vector3)).y)
    var goal := (0.02 - bottom) * clampf(float(v.fl), 0.0, 1.0)
    goal = maxf(goal, 0.02 - bottom)
    # 持ち上げ始めと終わりを、急に切り替えない
    _lift = lerpf(_lift, goal, 1.0 - exp(-delta * 40.0)) if goal < _lift else goal
    if absf(_lift) < 0.0005:
        return
    var hull_i: int = _bone.body
    var root := skeleton.get_bone_global_pose(_bone.root)
    skeleton.set_bone_pose_position(hull_i, skeleton.get_bone_pose_position(hull_i) + (space.basis * root.basis).inverse() * (Vector3.UP * _lift))


## 車体と小脚の外側の点を、いろいろな向きで1つずつ選んでおく
func _find_low() -> void:
    for mesh in meshes:
        var n := String(mesh.name)
        if mesh.skin == null or not (n.contains("Hull") or n.contains("Leg_Side")):
            continue
        var best := {}
        for s in mesh.mesh.get_surface_count():
            var rows := mesh.mesh.surface_get_arrays(s)
            var spots: PackedVector3Array = rows[Mesh.ARRAY_VERTEX]
            var bones: PackedInt32Array = rows[Mesh.ARRAY_BONES]
            var per := bones.size() / spots.size()
            for q in range(0, spots.size(), 7):
                var b := bones[q * per]
                if not best.has(b):
                    best[b] = []
                    best[b].resize(40)
                    best[b].fill([-INF, Vector3.ZERO])
                for k in 40:
                    var far := spots[q].dot(_way(k))
                    if far > float(best[b][k][0]):
                        best[b][k] = [far, spots[q]]
        for b: int in best:
            var named := mesh.skin.get_bind_name(b)
            var bone := skeleton.find_bone(named) if named != &"" else mesh.skin.get_bind_bone(b)
            var seen := {}
            for row: Array in best[b]:
                if not seen.has(row[1]):
                    seen[row[1]] = true
                    _low.append([bone, mesh.skin.get_bind_pose(b) * (row[1] as Vector3)])


static func _way(k: int) -> Vector3:
    var y := 1.0 - (k + 0.5) / 20.0
    var flat := sqrt(1.0 - y * y)
    return Vector3(sin(k * 2.4) * flat, y, cos(k * 2.4) * flat)


func _wrist(s: String) -> Vector3:
    return (plants[s][0] as Vector3) + Vector3.UP * WRIST - (plants[s][1] as Vector3) * PALM


## 手を車体の縁に置いたまま、肩からひじを逆算する
func _grip_rim(s: String) -> void:
    var goal: Transform3D = skeleton.get_bone_global_pose(_bone.body) * (_rim_at[s] as Transform3D)
    var at := skeleton.get_bone_global_pose(_bone["upperarm_" + s]).origin
    var elbow := skeleton.get_bone_global_pose(_bone["forearm_" + s]).origin
    _bend_arm(s, goal.origin - at, elbow - at, goal.basis.orthonormalized())


## 肩から見た手首の場所 reach へ腕を曲げる。pole はひじを逃がす向き
func _bend_arm(s: String, reach: Vector3, pole: Vector3, hand_b: Basis) -> void:
    var far := clampf(reach.length(), 0.35, ARM_A + ARM_B - 0.004)
    var line := reach.normalized()
    pole = pole - line * pole.dot(line)
    pole = pole.normalized() if pole.length() > 0.02 else line.cross(Vector3.UP).normalized()
    var open := acos(clampf((ARM_A * ARM_A + far * far - ARM_B * ARM_B) / (2.0 * ARM_A * far), -1.0, 1.0))
    var along := (line * cos(open) + pole * sin(open)).normalized()
    var fore := (line * far - along * ARM_A).normalized()
    var bend := fore - along * fore.dot(along)
    bend = bend.normalized() if bend.length() > 0.01 else -pole
    var upper: Basis = Basis((-along).cross(bend).normalized(), -along, bend) * (_arm[s] as Basis)
    var arm_b: Basis = upper * (_rest["upperarm_" + s] as Basis)
    var fore_b: Basis = Basis(along.cross(bend).normalized(), along.angle_to(fore)) * upper * (_rest["forearm_" + s] as Basis)
    _ease("upperarm_" + s, skeleton.get_bone_global_pose(_bone["clavicle_" + s]).basis.orthonormalized().inverse() * arm_b, 1.0)
    _ease("forearm_" + s, skeleton.get_bone_global_pose(_bone["upperarm_" + s]).basis.orthonormalized().inverse() * fore_b, 1.0)
    _ease("hand_" + s, skeleton.get_bone_global_pose(_bone["forearm_" + s]).basis.orthonormalized().inverse() * hand_b, 1.0)


## 手のひらを床の点に置いたまま、肩からひじと手首を逆算する。ひじは外と後ろへ逃がす
func _plant_arm(s: String, w: float) -> void:
    var side: float = SIDES[s]
    var to_model := skeleton.global_transform.affine_inverse()
    var chest := skeleton.get_bone_global_pose(_bone.chest).basis.orthonormalized()
    # 離す途中は、手の行き先を、床の点から腕だけの形へ動かす(関節ごとに混ぜると、途中で腕が跳ねる)
    var free := skeleton.get_bone_global_pose(_bone["hand_" + s])
    var elbow := skeleton.get_bone_global_pose(_bone["forearm_" + s]).origin
    var at := skeleton.get_bone_global_pose(_bone["upperarm_" + s]).origin
    var reach := to_model * _wrist(s) - at
    if w < 1.0:
        # 肩のすぐ近くを通ると腕が裏返るので、肩のまわりを回して運ぶ
        var from := free.origin - at
        var goal := reach.normalized()
        var mid := (from.normalized() + goal + chest * Vector3(side * 0.7, 0.0, 0.4)).normalized()
        reach = from.normalized().lerp(mid, w).lerp(mid.lerp(goal, w), w).normalized() * lerpf(from.length(), reach.length(), w)
    var far := clampf(reach.length(), 0.35, ARM_A + ARM_B - 0.004)
    var line := reach.normalized()
    var pole := chest * Vector3(side * 0.9, 0.25, -0.55)
    pole = (pole - line * pole.dot(line)).normalized()
    var natural := elbow - at - line * (elbow - at).dot(line)
    if natural.length() > 0.02 and w < 1.0:
        pole = (natural.normalized().slerp(pole, w) if natural.normalized().dot(pole) > -0.98 else pole)
    var open := acos(clampf((ARM_A * ARM_A + far * far - ARM_B * ARM_B) / (2.0 * ARM_A * far), -1.0, 1.0))
    var along := (line * cos(open) + pole * sin(open)).normalized()
    var fore := (line * far - along * ARM_A).normalized()
    var bend := (fore - along * fore.dot(along))
    bend = bend.normalized() if bend.length() > 0.01 else -pole
    var frame := Basis((-along).cross(bend).normalized(), -along, bend)
    var upper: Basis = frame * (_arm[s] as Basis)
    var arm_b: Basis = upper * (_rest["upperarm_" + s] as Basis)
    var fore_b: Basis = Basis(along.cross(bend).normalized(), along.angle_to(fore)) * upper * (_rest["forearm_" + s] as Basis)
    var fingers := (to_model.basis.orthonormalized() * (plants[s][1] as Vector3)).normalized()
    var hand_b := Basis(fingers.cross(Vector3.DOWN).normalized(), fingers, Vector3.DOWN)
    var collar := skeleton.get_bone_global_pose(_bone["clavicle_" + s]).basis.orthonormalized()
    var whole := smoothstep(0.0, 0.3, w)
    _ease("upperarm_" + s, collar.inverse() * arm_b, whole)
    _ease("forearm_" + s, skeleton.get_bone_global_pose(_bone["upperarm_" + s]).basis.orthonormalized().inverse() * fore_b, whole)
    _ease("hand_" + s, skeleton.get_bone_global_pose(_bone["forearm_" + s]).basis.orthonormalized().inverse() * Basis(free.basis.get_rotation_quaternion().slerp(hand_b.get_rotation_quaternion(), w)), 1.0)
    # 縁を握っていた指を開いて、床に広げる
    for n: String in FINGERS:
        for j in 3:
            var i: int = _bone["%s%d_%s" % [n, j + 1, s]]
            var flat := skeleton.get_bone_rest(i).basis.get_rotation_quaternion() * Quaternion(Vector3.RIGHT, deg_to_rad(FLAT[j] * (0.4 if n == "thumb" else 1.0)))
            skeleton.set_bone_pose_rotation(i, skeleton.get_bone_pose_rotation(i).slerp(flat, w))


## 主翼が外れた後は描かない
func lose_leg() -> void:
    wingless = true
    _lift = 0.0
    if leg_mesh != null:
        leg_mesh.visible = false


## 外れて落ちる主翼。付け根を原点、先を +Y にした形
func loose_leg() -> MeshInstance3D:
    if leg_mesh == null or leg_mesh.skin == null:
        return null
    var skin := leg_mesh.skin
    var bind := Transform3D.IDENTITY
    for i in skin.get_bind_count():
        if skin.get_bind_bone(i) == _bone.leg_main or skin.get_bind_name(i) == &"leg_main":
            bind = skin.get_bind_pose(i)
    var made := ArrayMesh.new()
    for i in leg_mesh.mesh.get_surface_count():
        var rows := leg_mesh.mesh.surface_get_arrays(i)
        var spots: PackedVector3Array = rows[Mesh.ARRAY_VERTEX]
        var ways: PackedVector3Array = rows[Mesh.ARRAY_NORMAL]
        for k in spots.size():
            spots[k] = bind * spots[k]
            ways[k] = (bind.basis * ways[k]).normalized()
        rows[Mesh.ARRAY_VERTEX] = spots
        rows[Mesh.ARRAY_NORMAL] = ways
        rows[Mesh.ARRAY_BONES] = null
        rows[Mesh.ARRAY_WEIGHTS] = null
        made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, rows)
    var piece := MeshInstance3D.new()
    piece.name = "LooseWing"
    piece.mesh = made
    for i in made.get_surface_count():
        piece.set_surface_override_material(i, leg_mesh.get_active_material(i))
    return piece


func leg_transform() -> Transform3D:
    return skeleton.global_transform * skeleton.get_bone_global_pose(_bone.leg_main)


func break_points() -> Transform3D:
    return skeleton.global_transform * skeleton.get_bone_global_pose(_bone.body)


func _pose_arm(s: String, v: Dictionary) -> void:
    var w := float(v["w" + s])
    var side: float = SIDES[s]
    var frame := _frame(s, v["a" + s], v["f" + s])
    var upper: Basis = frame * (_arm[s] as Basis)
    var along := frame * Vector3.DOWN
    # ひじを曲げる側。0 で前、90 で上(腕を横に上げた時)
    var k := deg_to_rad(v["k" + s])
    var bend := frame * Vector3(side * sin(k), 0.0, cos(k))
    var hinge := along.cross(bend).normalized()
    var twist := Basis(along, -side * k)            # ひじの関節も、曲げる側へ回す
    var arm_b: Basis = twist * upper * (_rest["upperarm_" + s] as Basis)
    var fore := Basis(hinge, deg_to_rad(v["e" + s]))
    var fore_way := fore * along
    var fore_b: Basis = Basis(fore_way, side * deg_to_rad(float(v["t" + s]) * 0.4)) * fore * twist * upper * (_rest["forearm_" + s] as Basis)
    var hand_b: Basis = Basis(hinge, deg_to_rad(v["h" + s])) * Basis(fore_way, side * deg_to_rad(float(v["t" + s]))) * fore * twist * upper * (_rest["hand_" + s] as Basis)
    var chest := skeleton.get_bone_global_pose(_bone.chest).basis.orthonormalized()
    var collar := skeleton.get_bone_global_pose(_bone["clavicle_" + s]).basis.orthonormalized()
    _ease("upperarm_" + s, collar.inverse() * chest * arm_b, w)
    _ease("forearm_" + s, arm_b.inverse() * fore_b, w)
    _ease("hand_" + s, fore_b.inverse() * hand_b, w)
    var open := float(v["g" + s]) * w
    if absf(open) > 0.01:
        for n: String in FINGERS:
            for j in 3:
                _turn("%s%d_%s" % [n, j + 1, s], Basis(Vector3.RIGHT, deg_to_rad(open * ([6.0, 16.0, 16.0][j] if open > 0.0 else 42.0) * (0.5 if n == "thumb" else 1.0))))


func _ease(bone: String, to: Basis, w: float) -> void:
    var i: int = _bone[bone]
    skeleton.set_bone_pose_rotation(i, skeleton.get_bone_pose_rotation(i).slerp(to.get_rotation_quaternion(), clampf(w, 0.0, 1.0)))
