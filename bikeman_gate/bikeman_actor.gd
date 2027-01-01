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
## pitch 機首下げ、yaw 左回り、roll 右へ傾く / lp 主脚を前へ、lr 主脚を左へ、lw 主脚を待機から離す割合 / ls 小脚を開く、lf 小脚を前へ
## sp 上体を前へ、sy 左へひねる、sr 右へ曲げる / hp hy 頭 / w 腕を縁から離す割合、a 横へ上げる、f 前へ回す、e ひじ、k ひじの向き(0前 90上)、h 手首、t 手のひらの向き、g 指を開く
## turn 体の長い軸のまわりの転がり。aw を1にすると、肩の真ん中を、手をついた所 pivot から (ax, ay, az) の点に置く。iL iR 手を床の点に留める割合
const REST := {"x": 0.0, "y": 0.0, "z": 0.0, "tip": 0.5, "tw": 0.0, "pitch": 0.0, "yaw": 0.0, "roll": 0.0,
    "lp": -20.0, "lr": 0.0, "lw": 0.0, "ls": 0.0, "lf": 0.0, "sp": 0.0, "sy": 0.0, "sr": 0.0, "hp": 0.0, "hy": 0.0, "look": 1.0,
    "wL": 0.0, "aL": 40.0, "fL": 0.0, "eL": 30.0, "kL": 0.0, "hL": 0.0, "tL": 0.0, "gL": 0.0,
    "turn": 0.0, "aw": 0.0, "ax": 0.0, "ay": 1.9, "az": 0.0, "iL": 0.0, "iR": 0.0,
    "wR": 0.0, "aR": 40.0, "fR": 0.0, "eR": 30.0, "kR": 0.0, "hR": 0.0, "tR": 0.0, "gR": 0.0}
var model: Node3D
var skeleton: Skeleton3D
var player: AnimationPlayer
var meshes: Array[MeshInstance3D] = []
var _bone := {}
var _rest := {}                    # 胸(腕)や車体(脚)から見た、元の向き
var _arm := {}
## 手をついた所の中心と、両手の置き場。どれも世界の点。手は置いた後に動かさない
var pivot := Vector3.ZERO
var plants := {"L": [Vector3.ZERO, Vector3.BACK], "R": [Vector3.ZERO, Vector3.BACK]}
const ARM_A := 0.834               # 肩からひじ
const ARM_B := 1.073               # ひじから手首
const ARM_MOST := 1.875            # 伸ばし切る少し手前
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


func tip_point() -> Vector3:
    return skeleton.global_transform * (skeleton.get_bone_global_pose(_bone.leg_main) * TIP)


func hip_point() -> Vector3:
    return bone_point("leg_main")


func hand_point(s: String) -> Vector3:
    return skeleton.global_transform * (skeleton.get_bone_global_pose(_bone["hand_" + s]) * Vector3(0.0, 0.5, 0.0))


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


## 度で、機首下げ(前へ曲げる)、左回り、右へ傾ける
static func _euler(pitch: float, yaw: float, roll: float) -> Basis:
    return Basis(Vector3.UP, deg_to_rad(yaw)) * Basis(Vector3.RIGHT, deg_to_rad(pitch)) * Basis(Vector3.BACK, deg_to_rad(roll))


## 待機の姿勢を1コマ進め、その上に技の角度を重ねる。pin は脚の先を留める床の点(世界)、hold は留める割合
func pose(delta: float, v: Dictionary, pin: Vector3, hold: float) -> void:
    player.advance(delta)
    var hull_i: int = _bone.body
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
    leg.basis = Basis(Vector3.BACK, deg_to_rad(v.get("lag_r", 0.0))) * Basis(Vector3.RIGHT, -deg_to_rad(v.get("lag_p", 0.0))) * leg.basis
    skeleton.set_bone_pose_rotation(leg_i, leg.basis.get_rotation_quaternion())
    # 車体。中心(待機の高さ)を軸に傾ける
    var bow := Transform3D(_euler(v.pitch, v.yaw, v.roll) * Basis(Vector3.UP, deg_to_rad(v.turn)), Vector3.ZERO)
    var center := Vector3(0.0, HEIGHT, 0.0)
    var move := Basis(Vector3.UP, deg_to_rad(v.yaw)) * Vector3(v.x, 0.0, v.z) + Vector3.UP * float(v.y)
    var put := Transform3D(Basis.IDENTITY, center + move) * bow * Transform3D(Basis.IDENTITY, -center) * hull
    var tip := put * (leg * TIP)
    put.origin.y += (float(v.tip) - tip.y) * float(v.tw)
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
    if float(v.aw) > 0.001:
        _hang(v)
    _turn("neck", _euler(float(v.hp) * 0.4, float(v.hy) * 0.45, 0.0))
    _turn("head", _euler(float(v.hp) * 0.6, float(v.hy) * 0.55, 0.0))
    for s: String in SIDES:
        var side: float = SIDES[s]
        if absf(float(v.ls)) + absf(float(v.lf)) > 0.01:
            var i: int = _bone["leg_side_" + s]
            var was := skeleton.get_bone_pose_rotation(i)
            skeleton.set_bone_pose_rotation(i, Basis(Vector3.RIGHT, -deg_to_rad(v.lf)).get_rotation_quaternion() * Basis(Vector3.BACK, side * deg_to_rad(v.ls)).get_rotation_quaternion() * was)
        if float(v["w" + s]) > 0.001:
            _pose_arm(s, v)
        if float(v["i" + s]) > 0.001:
            _plant_arm(s, v["i" + s])


## 肩の真ん中を、手をついた所から決めた点へ運ぶ。腕の長さを超える時は、車体ごと手の方へ寄せる
func _hang(v: Dictionary) -> void:
    var to_model := skeleton.global_transform.affine_inverse()
    var mid := (skeleton.get_bone_global_pose(_bone.upperarm_L).origin + skeleton.get_bone_global_pose(_bone.upperarm_R).origin) * 0.5
    var goal := to_model * pivot + Basis(Vector3.UP, deg_to_rad(v.yaw)) * Vector3(v.ax, v.ay, v.az)
    var shift := (goal - mid) * float(v.aw)
    for i in 3:
        for s: String in SIDES:
            var hold := float(v["i" + s])
            if hold <= 0.01:
                continue
            var reach := to_model * _wrist(s) - (skeleton.get_bone_global_pose(_bone["upperarm_" + s]).origin + shift)
            var over := reach.length() - ARM_MOST
            if over > 0.0:
                shift += reach.normalized() * over * hold * float(v.aw)
    var hull_i: int = _bone.body
    var root := skeleton.get_bone_global_pose(_bone.root)
    skeleton.set_bone_pose_position(hull_i, skeleton.get_bone_pose_position(hull_i) + root.basis.inverse() * shift)


func _wrist(s: String) -> Vector3:
    return (plants[s][0] as Vector3) + Vector3.UP * WRIST - (plants[s][1] as Vector3) * PALM


## 手のひらを床の点に置いたまま、肩からひじと手首を逆算する。ひじは外と後ろへ逃がす
func _plant_arm(s: String, w: float) -> void:
    var side: float = SIDES[s]
    var to_model := skeleton.global_transform.affine_inverse()
    var wrist := to_model * _wrist(s)
    var chest := skeleton.get_bone_global_pose(_bone.chest).basis.orthonormalized()
    var at := skeleton.get_bone_global_pose(_bone["upperarm_" + s]).origin
    var reach := wrist - at
    var far := clampf(reach.length(), 0.35, ARM_A + ARM_B - 0.004)
    var line := reach.normalized()
    var pole := chest * Vector3(side * 0.9, 0.25, -0.55)
    pole = (pole - line * pole.dot(line)).normalized()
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
    _ease("upperarm_" + s, collar.inverse() * arm_b, w)
    _ease("forearm_" + s, arm_b.inverse() * fore_b, w)
    _ease("hand_" + s, fore_b.inverse() * hand_b, w)
    for n: String in FINGERS:
        for j in 3:
            _turn("%s%d_%s" % [n, j + 1, s], Basis(Vector3.RIGHT, deg_to_rad(w * ([4.0, 12.0, 12.0][j]) * (0.5 if n == "thumb" else 1.0))))


## 主翼が外れた後は描かない
func lose_leg() -> void:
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
