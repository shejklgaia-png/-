extends "res://scripts/sera_wr05.gd"
## 両手のクロー10種。大剣と同じ全身姿勢の経路に、クロー専用の動きの表を渡す。
## 手は付け替え式で、爪は指ごとの関節で開閉する。
const Poses = preload("res://assets/claw/poses.gd")
# 格闘腕（拳兎機の両腕）。爪は付けず、行の並びが同じ拳の動きの表で、自分の拳を当てる。
const FistPoses = preload("res://assets/fist/poses.gd")
# ツインブレード腕（スラッシャー）の待機。両腕の剣を下げて構える。行の並びは Poses と同じで、最初の行が構え
const BladeIdle = preload("res://assets/claw/blade_idle.gd")
const Rabbit = preload("res://scripts/sera_rabbit_sets.gd")
const SETS := HandRules.CLAWS
const STRIKES := ["Claw_01", "Claw_02", "Claw_03"]
const BACKS := ["Claw_Return_01", "Claw_Return_02", "Claw_Return_03"]
const FPS := 60.0
const SIZE := 0.92
# ツインブレード腕の攻撃の戻りで、専用の構えへ移る区間(戻りの始めからのコマ)。足が床に着く前に終える
const BLADE_JOIN := Vector2(0.0, 14.0)
# 前腕の先端に合わせた大きさと、腕に沿った差し込み(m)
const FIT := {
    "WHT": Vector2(1.0, 0.0), "R07": Vector2(1.16, 0.030), "S04": Vector2(1.06, 0.0), "S13": Vector2(1.08, 0.020),
    "NEON": Vector2(0.86, 0.0), "KRG": Vector2(0.88, 0.0), "GAI": Vector2(0.95, 0.0), "KAM": Vector2(0.95, 0.0), "BEN": Vector2(0.95, 0.0), "BAN": Vector2(0.95, 0.0), "MAK": Vector2(0.95, 0.0), "IVR": Vector2(0.88, 0.0), "DME": Vector2(1.0, 0.0), "SOH": Vector2(1.0, 0.0), "RNG": Vector2(0.88, 0.0), "MNO": Vector2(0.88, 0.0), "SPK": Vector2(0.88, 0.0), "TAL": Vector2(0.88, 0.0), "BLD": Vector2(0.88, 0.0), "WHL": Vector2(0.88, 0.0), "HWK": Vector2(1.16, 0.0), "DOM": Vector2(1.16, 0.0), "GRN": Vector2(1.16, 0.0), "RIN": Vector2(1.16, 0.0), "VAL": Vector2(0.86, 0.0), "OBS": Vector2(1.09, 0.0), "SND": Vector2(1.16, 0.0), "SWF": Vector2(0.86, 0.0), "RBA": Vector2(0.88, 0.0), "RBC": Vector2(0.88, 0.0), "RBG": Vector2(0.88, 0.0), "RBH": Vector2(0.88, 0.0), "LPS": Vector2(0.88, 0.0), "LNX": Vector2(0.88, 0.0), "SHR": Vector2(0.95, 0.0), "CRW": Vector2(0.95, 0.0), "FLR": Vector2(0.95, 0.0), "RAI": Vector2(0.88, 0.0), "TAR": Vector2(0.88, 0.0), "FUJ": Vector2(0.88, 0.0), "HKG": Vector2(0.88, 0.0), "SUI": Vector2(0.88, 0.0), "MAR": Vector2(0.92, 0.0), "TWN": Vector2(0.92, 0.0), "AST": Vector2(0.88, 0.0), "TIN": Vector2(0.92, 0.0)}
# 腕の長い機体は、同じ角度だと構えが腰まで下がる。待機と走りだけ、ひじを余分に曲げる(度)
const FOLD := {"C": 26.0}
# 指を閉じる角度と開く角度(度)
const CLOSE := 34.0
const OPEN := 20.0
# 向かい合う大爪は、閉じきった形で先が触れている。それ以上はほとんど閉じない
const PINCH := {"CLB": ["D1", "D2"], "CLJ": ["D1", "D5"]}
const PINCH_CLOSE := 0.12
static var banks := {}
var bank := PackedByteArray()
static var blade_bank := PackedByteArray()
var _blade_mix := 0.0 # ツインブレード腕の待機の姿勢になっている割合
var _blade_a := 0
var _blade_b := 0
var _blade_weight := 0.0
var _blade_size := 1.0
var _blade_legs := {} # 列 → 解いた角度
var leg_links: Callable # 付けている脚の、腰から足首までの寸法を返す
var _knuckles: Array = [] # 拳の前面の3点（左手の座標）。格闘腕の時だけ使う
var _fist_box: Array = [] # 拳の箱の角2つ（左手の座標）。床との間合いに使う
var _fist: MeshInstance3D # 拳は腕の部品なので、武器の代わりに形のない印を右手へ置く
static var scenes := {}
var worn := ""
var clock := 0.0
var striking := "R" # いま切っている側
var rest := 0.0 # 待機に入ってからの秒
var guard := 0.0 # 待機と走りの構えになっている割合
var fold := 0.0
var _digits := {}
var _tips := {}
var _roots := {}
var _hands: Array[Node3D] = []

static func is_claw(set_id: String) -> bool:
    return HandRules.is_claw(set_id)

func is_fist() -> bool:
    return HandRules.is_fist(worn)

static func load_claw(set_id: String) -> Node3D:
    if not scenes.has(set_id):
        var path := "res://models/modular/%s_Claw.glb" % set_id
        if ResourceLoader.exists(path, "PackedScene"):
            scenes[set_id] = ResourceLoader.load(path, "PackedScene")
    var scene := scenes.get(set_id) as PackedScene
    return scene.instantiate() as Node3D if scene != null else null

func install(bones: Dictionary, register: Callable) -> void:
    if banks.is_empty():
        banks = {false: Marshalls.base64_to_raw(Poses.FRAMES), true: Marshalls.base64_to_raw(FistPoses.FRAMES)}
    if blade_bank.is_empty():
        blade_bank = Marshalls.base64_to_raw(BladeIdle.FRAMES)
    bank = banks[false]
    for uid in bones:
        var bone: Node3D = bones[uid]
        var label := String(bone.name)
        var col := Poses.JOINTS.find(label.trim_prefix("Bird_"))
        if col < 0 or (joints.has(label) and not label.begins_with("Bird_")):
            continue
        columns[uid] = col * 8
        if label.begins_with("Bird_"):
            continue
        joints[label] = bone
        if label in LEG_JOINTS:
            _legs[col * 8] = true
        if label in ARM_NAMES:
            arm_columns[uid] = col * 8
    if not joints.has("Hand_R") or not joints.has("Hand_L"):
        return
    _fist = MeshInstance3D.new()
    _fist.name = "Fist_Mark"
    _fist.mesh = ArrayMesh.new()
    _fist.visible = false
    joints["Hand_R"].add_child(_fist)
    for set_id: String in SETS:
        var source := load_claw(set_id)
        # The installed meshes use the shared claw palette. Release the source images.
        scenes.erase(set_id)
        if source == null:
            push_warning("Missing claw: " + set_id)
            continue
        for side: String in ["R", "L"]:
            var claw := source.find_child("%s_Claw_%s" % [set_id, side], true, false) as Node3D
            if claw == null:
                continue
            claw.get_parent().remove_child(claw)
            claw.owner = null
            joints["Hand_" + side].add_child(claw)
            _roots[set_id + side] = claw
            var digits: Array = []
            for raw in claw.find_children("*", "MeshInstance3D", true, false):
                var piece := raw as MeshInstance3D
                piece.owner = null
                piece.mesh = EquipmentAtlas.mesh(piece.mesh)
                piece.visible = false
                piece.set_meta("sera_preserve_imported_mesh", true)
                piece.set_meta("sera_equipment_set", set_id)
                piece.set_meta("sera_equipment_slot", "weapon_r")
                piece.set_meta("sera_graphics_outline_category", "part")
                piece.set_meta("sera_paint_region_id", String(piece.name))
                piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
                register.call(set_id, "weapon_r", piece)
                if not String(piece.name).ends_with("_Body"):
                    digits.append([piece, piece.quaternion, piece.get_parent() is MeshInstance3D and piece.get_parent() != claw and String(piece.name).ends_with("b")])
            _digits[set_id + side] = digits
            _tips[set_id + side] = _find_tips(claw, digits)
        source.queue_free()
    sample(0.0)

# 指ごとに、根元と先端(その関節から見た位置)を1組ずつ
func _find_tips(claw: Node3D, digits: Array) -> Array:
    var result: Array = []
    for digit in digits:
        var piece: MeshInstance3D = digit[0]
        if piece.get_children().any(func(n: Node) -> bool: return n is MeshInstance3D):
            continue
        var box := piece.mesh.get_aabb()
        var far := Vector3(0.0, box.position.y, 0.0)
        var best := INF
        for surface in piece.mesh.get_surface_count():
            for v: Vector3 in piece.mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]:
                if v.y < best:
                    best = v.y
                    far = v
        if box.size.y > 0.12:
            result.append([piece, far * 0.45, far])
    return result

func wear(set_id: String) -> void:
    if worn == set_id:
        return
    worn = set_id
    bank = banks[is_fist()]
    if is_fist():
        sword = _fist
        return
    sword = null
    if HandRules.is_arm_blade(worn):
        _wear_arm_blades()
        return
    var claw: Node3D = _roots.get(set_id + "R")
    if claw != null:
        sword = claw.find_child("*_Body", false, false) as MeshInstance3D

# 腕に作り付けの剣。形は前腕の部品なので付け外しはせず、刃先の位置だけを使う。位置は手首から見た値で持つ
func _wear_arm_blades() -> void:
    for side: String in ["R", "L"]:
        var hand: Node3D = joints["Hand_" + side]
        for raw in (joints["Forearm_" + side] as Node3D).find_children("*", "MeshInstance3D", true, false):
            var piece := raw as MeshInstance3D
            if HandRules.BLADE_ARMS.get(String(piece.get_meta("sera_equipment_set", "")), "") != worn or not String(piece.name).ends_with("__Edge"):
                continue
            var far := Vector3.ZERO
            for surface in piece.mesh.get_surface_count():
                for v: Vector3 in piece.mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]:
                    if absf(v.x) > absf(far.x):
                        far = v
            _tips[worn + side] = [[hand, far * 0.62 - hand.position, far - hand.position]]
            if side == "R":
                sword = piece

func install_clips(clips: Dictionary) -> void:
    for i in STRIKES.size():
        var seconds := float(Poses.LENGTH[i]) / FPS
        clips[STRIKES[i]] = {"length": seconds, "last_key_time": seconds, "looped": false, "tracks": {}, "heavy_stage": i}
        seconds = float(Poses.TOTAL[i] - Poses.LENGTH[i]) / FPS
        clips[BACKS[i]] = {"length": seconds, "last_key_time": seconds, "looped": false, "tracks": {}, "heavy_return": i}

func _seek(row: float) -> void:
    var last := bank.size() / Poses.STRIDE - 1
    row = clampf(row, 0.0, float(last))
    a = floori(row) * Poses.STRIDE
    b = mini(ceili(row), last) * Poses.STRIDE
    weight = row - floorf(row)
    landing_mix = -1.0
    return_progress = -1.0
    _blade_mix = 0.0

# ツインブレード腕だけ、待機と構えを専用の行に替える。_seek の後に呼ぶ
func _seek_blade_idle(seconds: float, mix: float) -> void:
    if not HandRules.is_arm_blade(worn):
        return
    var row := fposmod(seconds * BladeIdle.FPS, float(BladeIdle.COUNT))
    var first := mini(floori(row), BladeIdle.COUNT - 1)
    _blade_a = first * Poses.STRIDE
    _blade_b = (first + 1) % BladeIdle.COUNT * Poses.STRIDE
    _blade_weight = row - float(first)
    _blade_mix = mix
    if mix > 0.0:
        _plant_blade_legs()

# 足首は床の決まった所に置いたまま、付けている脚の寸法で、腿・膝・足首の角度を解く。
# 腿とすねの長さの比は脚ごとに違うので、同じ角度の表では足が滑る。動きの大きさは脚の長さに合わせる
func _plant_blade_legs() -> void:
    var links: Dictionary = leg_links.call() if leg_links.is_valid() else {}
    if links.is_empty():
        return
    var size := ((links["LowerLeg_L"] as Vector3).length() + (links["Foot_L"] as Vector3).length()) / BladeIdle.LEG
    _blade_size = size * float(links.get("travel", 1.0))
    var at := _blade_delta(_blade_a + 152).lerp(_blade_delta(_blade_b + 152), _blade_weight)
    var turn := _blade_turn(Poses.JOINTS.find("Waist") * 8)
    for side: String in ["L", "R"]:
        var knee: Vector3 = links["LowerLeg_" + side]
        var ankle: Vector3 = links["Foot_" + side]
        var goal: Vector3 = turn.inverse() * ((BladeIdle.ANKLES[side] - at) * size) - (links["Thigh_" + side] as Vector3)
        # 膝は1軸。曲げるほど足首が近づくので、二分して距離を合わせる
        var near := 0.03
        var far := 2.2
        for i in 22:
            var middle := (near + far) * 0.5
            if (knee + Quaternion(Vector3.RIGHT, -middle) * ankle).length() > goal.length():
                near = middle
            else:
                far = middle
        var shin := Quaternion(Vector3.RIGHT, -near)
        var from := knee + shin * ankle
        # 腿は前後と左右の振りだけで、足首の向きへ合わせる
        var to := goal.normalized() * from.length()
        var reach := Vector2(from.y, from.z).length()
        var pitch := wrapf(PI - asin(clampf(to.z / reach, -1.0, 1.0)) - atan2(from.z, from.y), -PI, PI)
        var side_swing := wrapf(atan2(to.y, to.x) - atan2(reach * cos(pitch + atan2(from.z, from.y)), from.x), -PI, PI)
        var thigh := Quaternion(Vector3.BACK, side_swing) * Quaternion(Vector3.RIGHT, pitch)
        _blade_legs[Poses.JOINTS.find("Thigh_" + side) * 8] = thigh
        _blade_legs[Poses.JOINTS.find("LowerLeg_" + side) * 8] = shin
        _blade_legs[Poses.JOINTS.find("Foot_" + side) * 8] = (turn * thigh * shin).inverse() * (BladeIdle.BOOTS[side] as Quaternion)

func _blade_turn(column: int) -> Quaternion:
    return _blade_quat(_blade_a + column).slerp(_blade_quat(_blade_b + column), _blade_weight)

func blade_stance() -> float:
    return _blade_mix if HandRules.is_arm_blade(worn) else 0.0

func sample(f: float) -> void:
    frame = f
    guard = 1.0
    _seek(f)
    _seek_blade_idle(0.0, 1.0)

# 待機のゆれ。0秒は構えそのものなので、攻撃の戻りとつながる
func sample_idle() -> void:
    frame = 0.0
    guard = 1.0
    _seek(float(Poses.IDLE) + fposmod(rest * Poses.IDLE_FPS, float(Poses.IDLE_LENGTH)))
    _seek_blade_idle(rest, 1.0)

func sample_still(label: String) -> void:
    frame = 0.0
    rest = 0.0
    guard = 1.0 if label == "run" else 0.0
    _seek(float(Poses.STILLS[label]))

# 体当たり。格闘腕だけが専用の行を持つ。太い前腕が腿と頭に入らないように、腰から上と脚を合わせてある
func sample_bash(seconds: float) -> void:
    frame = 0.0
    rest = 0.0
    guard = 0.0
    _seek(float(FistPoses.BASH) + clampf(seconds * FPS, 0.0, float(FistPoses.COUNT - 1 - FistPoses.BASH)))

func sample_stage(stage: int, seconds: float) -> void:
    rest = 0.0
    guard = 0.0
    striking = "L" if stage == 1 else "R"
    var f := clampf(seconds * FPS, 0.0, float(Poses.LENGTH[stage]))
    _seek(float(Poses.START[stage]) + f)
    frame = 1.0 + f

func sample_return(stage: int, seconds: float) -> void:
    rest = 0.0
    var f := clampf(float(Poses.LENGTH[stage]) + seconds * FPS, 0.0, float(Poses.TOTAL[stage]))
    guard = smoothstep(float(Poses.LENGTH[stage]), float(Poses.TOTAL[stage]), f)
    _seek(float(Poses.START[stage]) + f)
    _seek_blade_idle(0.0, smoothstep(float(Poses.LENGTH[stage]) + BLADE_JOIN.x, float(Poses.LENGTH[stage]) + BLADE_JOIN.y, f))
    frame = 1.0 + f

func rotation(column: int) -> Quaternion:
    var turn := super.rotation(column)
    if _blade_mix > 0.0:
        turn = turn.slerp(_blade_legs[column] if _blade_legs.has(column) else _blade_turn(column), _blade_mix)
    if fold * guard > 0.0:
        # ひじは右が+Y、左が-Yまわりに曲がる
        if column == Poses.JOINTS.find("Forearm_R") * 8:
            turn = turn * Quaternion(Vector3.UP, deg_to_rad(fold * guard))
        elif column == Poses.JOINTS.find("Forearm_L") * 8:
            turn = turn * Quaternion(Vector3.UP, deg_to_rad(-fold * guard))
    return turn

func _quat(k: int) -> Quaternion:
    return Quaternion(bank.decode_s16(k), bank.decode_s16(k + 2),
        bank.decode_s16(k + 4), bank.decode_s16(k + 6)).normalized()

func _blade_quat(k: int) -> Quaternion:
    return Quaternion(blade_bank.decode_s16(k), blade_bank.decode_s16(k + 2),
        blade_bank.decode_s16(k + 4), blade_bank.decode_s16(k + 6)).normalized()

func _blade_delta(k: int) -> Vector3:
    return Vector3(blade_bank.decode_s16(k), blade_bank.decode_s16(k + 2), blade_bank.decode_s16(k + 4)) / 32767.0

func _delta(k: int) -> Vector3:
    return Vector3(bank.decode_s16(k), bank.decode_s16(k + 2), bank.decode_s16(k + 4)) / 32767.0

func _scalar(offset: int) -> float:
    return lerpf(bank.decode_s16(a + offset), bank.decode_s16(b + offset), weight) * 0.001

func waist() -> Vector3:
    var at := _delta(a + 152).lerp(_delta(b + 152), weight)
    return at.lerp(_blade_delta(_blade_a + 152).lerp(_blade_delta(_blade_b + 152), _blade_weight) * _blade_size, _blade_mix) if _blade_mix > 0.0 else at

func shoulder_offset(_bone: Node3D) -> Vector3:
    return Vector3.ZERO

func clearance() -> float:
    return _scalar(158) * (1.0 - _blade_mix) # 専用の待機は、いつも足が床に着いている

# 空中では体の高さをゆっくり追わせ、床に近づくほど足の裏へ正確に合わせる。
# target は足の裏から決めた高さ、ground は靴底が床に触れる高さ
func ease_height(last: float, target: float, ground: float, delta: float) -> float:
    var gap := clearance()
    var pace := lerpf(40.0, 5.0, smoothstep(0.0, 0.16, gap))
    return maxf(lerpf(last, target, 1.0 - exp(-pace * delta)), ground + minf(gap, 0.12))

func planted_weight() -> float:
    return 1.0

func fit_grasp(_amount: float) -> void:
    pass

func offhand_grasp_weight() -> float:
    return 0.0

# 腕ごとの大きさに合わせ、指の開閉を今の姿勢に合わせる
func mount(arms: String) -> void:
    if worn.is_empty():
        return
    if is_fist():
        fold = 0.0
        _knuckles = Rabbit.SETS[arms]["knuckles"] if Rabbit.SETS.get(arms, {}).has("knuckles") else []
        _fist_box = Rabbit.SETS[arms]["fist_box"] if Rabbit.SETS.get(arms, {}).has("fist_box") else []
        return
    var fit: Vector2 = FIT.get(arms, FIT.WHT)
    fold = FOLD.get(arms, 0.0)
    for side: String in ["R", "L"]:
        var claw: Node3D = _roots.get(worn + side)
        if claw == null:
            continue
        var way := 1.0 if side == "R" else -1.0
        claw.transform = Transform3D(Basis.from_scale(Vector3.ONE * SIZE * fit.x), Vector3(way * fit.y, 0.0, 0.0))
        curl(side, _scalar(160 if side == "R" else 162))

func curl(side: String, amount: float) -> void:
    var digits: Array = _digits.get(worn + side, [])
    var pinch: Array = PINCH.get(worn, [])
    for i in digits.size():
        var piece: MeshInstance3D = digits[i][0]
        # 構えでは指先がゆっくり動く
        var alive := 0.10 * sin(clock * TAU / 3.2 + i * 1.3 + (0.0 if side == "R" else 0.9))
        var turn := amount + alive * (1.0 - absf(amount))
        var degrees := turn * (CLOSE if turn > 0.0 else OPEN) * (0.7 if digits[i][2] else 1.0)
        if turn > 0.0 and String(piece.name).get_slice("_", 3) in pinch:
            degrees *= PINCH_CLOSE
        # 左右の爪は鏡写しなので、閉じる向きの符号は同じ
        piece.quaternion = digits[i][1] * Quaternion(Vector3.RIGHT, deg_to_rad(-degrees))

func exhibit(arms: String) -> void:
    sample_still("nexus")
    for label in ARM_NAMES:
        (joints[label] as Node3D).quaternion = rotation(Poses.JOINTS.find(label) * 8)
    mount(arms)

# 展示用の並べ方。指を上、手の甲を手前(+Z)、親指を内側にして、左右を隙間を空けて並べる。
const PAIR_GAP := 0.06

static func _pair_basis(side: String) -> Basis:
    return Basis(Vector3.UP, Vector3.BACK, Vector3.RIGHT) if side == "R" else Basis(Vector3.DOWN, Vector3.BACK, Vector3.LEFT)

static func _side_of(piece: Node) -> String:
    return "L" if "_Claw_L" in String(piece.name) else "R"

## 部品ごとの置き場所(展示の座標)を返す。部品は動かさない
static func pair_layout(pieces: Array, gap := PAIR_GAP) -> Dictionary:
    var result := {}
    for side: String in ["R", "L"]:
        var root: Node3D
        var box: AABB
        var first := true
        var own := pieces.filter(func(p: Node) -> bool: return _side_of(p) == side)
        for piece: MeshInstance3D in own:
            if root == null:
                root = piece
                while "_Claw_" in String(root.get_parent().name):
                    root = root.get_parent_node_3d()
            # 大きさは残し、向きと位置だけ展示の座標へ移す
            var local := Transform3D(_pair_basis(side), Vector3.ZERO) * root.global_transform.orthonormalized().affine_inverse() * piece.global_transform
            result[piece] = local
            var extent := local * piece.get_aabb()
            box = extent if first else box.merge(extent)
            first = false
        var shift := gap * 0.5 - box.position.x if side == "R" else -gap * 0.5 - box.end.x
        for piece: MeshInstance3D in own:
            result[piece] = Transform3D(Basis.IDENTITY, Vector3(shift, 0.0, 0.0)) * result[piece]
    return result

## 一覧と装備画面の単体表示。table の座標で左右を並べる。次に mount() を呼ぶと手へ戻る
func present_pair(table: Transform3D) -> void:
    var shown: Array = []
    for side: String in ["R", "L"]:
        var claw: Node3D = _roots.get(worn + side)
        if claw == null:
            return
        curl(side, -0.25)
        shown.append_array(claw.find_children("*", "MeshInstance3D", true, false))
    var places := pair_layout(shown)
    for side: String in ["R", "L"]:
        var claw: Node3D = _roots[worn + side]
        var piece := claw.get_child(0) as Node3D
        claw.global_transform = table * (places[piece] as Transform3D) * piece.transform.affine_inverse()

func present_jets(_stage: int) -> void:
    pass

func stop_jets() -> void:
    pass

# 当たり判定の線。切っている側の、手首から真ん中の爪先まで。
func segment() -> PackedVector3Array:
    var lines := tip_lines(striking)
    if lines.is_empty():
        return PackedVector3Array()
    var middle := floori(lines.size() / 4.0) * 2 + 1
    return PackedVector3Array([(joints["Hand_" + striking] as Node3D).global_position, lines[middle]])

# 指ごとの[途中, 先端](世界座標)
func tip_lines(side: String) -> PackedVector3Array:
    var points := PackedVector3Array()
    if is_fist():
        var way := Vector3.ONE if side == "L" else Vector3(-1.0, 1.0, 1.0)
        for knuckle: Vector3 in _knuckles:
            points.append((joints["Hand_" + side] as Node3D).to_global(Vector3(knuckle.x * 0.5, knuckle.y, knuckle.z) * way))
            points.append((joints["Hand_" + side] as Node3D).to_global(knuckle * way))
        return points
    for tip in _tips.get(worn + side, []):
        var piece: Node3D = tip[0]
        if piece.visible:
            points.append(piece.to_global(tip[1]))
            points.append(piece.to_global(tip[2]))
    return points

# 走りの歩調に合わせて、拳を前後へ振る。ベスパと同じ拍で、緩めた分だけ大きい。
# way は進む向き(胸から見て)、swing は左右それぞれの振れ(m)
func sway(way: Vector3, swing: Vector2) -> void:
    for side: String in ["L", "R"]:
        var amount := swing.x if side == "L" else swing.y
        var hand: Node3D = joints["Hand_" + side]
        var chest := (joints["Shoulder_" + side] as Node3D).get_parent_node_3d()
        var rise := Vector3.UP * absf(amount) * 0.25
        _reach(side, chest.to_local(hand.global_position) + way * amount + rise, 1.0)

# 床に近づく所。爪は先端、拳は箱の8つの角
func _low_points(side: String) -> PackedVector3Array:
    if not is_fist() or _fist_box.is_empty():
        return tip_lines(side)
    var points := PackedVector3Array()
    var way := Vector3.ONE if side == "L" else Vector3(-1.0, 1.0, 1.0)
    for i in 8:
        points.append((joints["Hand_" + side] as Node3D).to_global(way * Vector3(
            _fist_box[i & 1].x, _fist_box[(i >> 1) & 1].y, _fist_box[(i >> 2) & 1].z)))
    return points

# 剣は前腕と一体なので、手首では曲がらない。動きが決めた剣先の位置と刃の向きを、肩とひじで作り直す。
# 済むと手首がまっすぐになるので、続けて呼んでも姿勢は変わらない。
func align_blades() -> void:
    var chest := (joints.Shoulder_R as Node3D).get_parent_node_3d()
    for side: String in ["R", "L"]:
        var hand: Node3D = joints["Hand_" + side]
        if _tips.has(worn + side) and not hand.quaternion.is_equal_approx(Quaternion.IDENTITY):
            _point_blade(side, chest.to_local(hand.to_global(_tips[worn + side][0][2])))

# 剣先を target(胸から見た位置)へ置く。ひじは今の側に残す。
const BLADE_TWIST := 0.6 # 刃の向きを変える時に、上腕のひねりへ分ける量(ラジアン)
const CHEST_PUSH := 0.28 # 胸をよける時に、剣先を外へ逃がす量の上限(m)。交差させた形は残す
var chest_front := 0.0 # 胸の中央が前へ突き出た体の、よける線の深さ(m)。0ならよけない
func _point_blade(side: String, target: Vector3) -> void:
    var shoulder: Node3D = joints["Shoulder_" + side]
    var upper: Node3D = joints["UpperArm_" + side]
    var fore: Node3D = joints["Forearm_" + side]
    var hand: Node3D = joints["Hand_" + side]
    var tip: Vector3 = hand.position + _tips[worn + side][0][2]
    var u := shoulder.transform * upper.transform
    var e := u * fore.transform
    var held := e.basis * hand.basis
    var from := e.origin - u.origin
    var bend := _blade_bend(from, target - u.origin, tip.length())
    if bend.is_empty():
        return
    var way := 1.0 if side == "R" else -1.0
    var push := 0.0
    for step in 4 if chest_front > 0.0 else 0:
        var inside := _chest_overlap(u.origin + bend[0], u.origin + bend[1], way)
        if inside <= 0.001 or push >= CHEST_PUSH:
            break
        push = minf(push + inside, CHEST_PUSH)
        bend = _blade_bend(from, target + Vector3(way, 0.0, -0.4) * push - u.origin, tip.length())
    var ub := Basis(Quaternion(from.normalized(), bend[0].normalized())) * u.basis
    var eb := Basis(Quaternion((held * tip).normalized(), (bend[1] - bend[0]).normalized())) * held
    var along := bend[0].normalized()
    var spin := ub.y.slide(along).signed_angle_to(eb.y.slide(along), along)
    ub = Basis(along, BLADE_TWIST * sin(spin)) * ub
    upper.quaternion = (shoulder.basis.inverse() * ub).get_rotation_quaternion()
    fore.quaternion = (ub.inverse() * eb).get_rotation_quaternion()
    hand.quaternion = Quaternion.IDENTITY

# 肩から見た[ひじ, 剣先]
func _blade_bend(from: Vector3, axis: Vector3, l2: float) -> PackedVector3Array:
    var l1 := from.length()
    var n := axis.normalized()
    var pole := from.slide(n)
    if pole.length_squared() < 0.0000001 or n.is_zero_approx():
        return PackedVector3Array()
    var d := clampf(axis.length(), absf(l1 - l2) + 0.001, l1 + l2 - 0.0002)
    var x := (d * d + l1 * l1 - l2 * l2) / (2.0 * d)
    return PackedVector3Array([n * x + pole.normalized() * sqrt(maxf(0.0, l1 * l1 - x * x)), n * d])

# 腕を体の前で交差させた時、前腕が胸の中央の線をどれだけ内側で横切るか(m)
func _chest_overlap(elbow: Vector3, tip: Vector3, way: float) -> float:
    var across := -way * tip.x
    if across <= 0.0 or way * elbow.x <= 0.0:
        return 0.0
    var cross := elbow.lerp(tip, elbow.x / (elbow.x - tip.x))
    return clampf(cross.z + chest_front, 0.0, 0.3) * smoothstep(0.0, 0.2, across) \
        * smoothstep(-0.25, -0.05, cross.y) * (1.0 - smoothstep(0.36, 0.5, cross.y))

# 脚の低い機体でも爪先を床へ入れない。手首の向きは変えず、ひじを曲げて持ち上げる。
func clear_floor(floor_y: float) -> void:
    if HandRules.is_arm_blade(worn):
        align_blades()
    var chest := (joints.Shoulder_R as Node3D).get_parent_node_3d()
    for side: String in ["R", "L"]:
        var low := INF
        for point in _low_points(side):
            low = minf(low, point.y)
        var depth := floor_y + 0.04 - low
        if depth > 0.0005 and is_finite(low):
            var hand: Node3D = joints["Hand_" + side]
            if HandRules.is_arm_blade(worn):
                _point_blade(side, chest.to_local(hand.to_global(_tips[worn + side][0][2]) + Vector3.UP * depth))
            else:
                _reach(side, chest.to_local(hand.global_position + Vector3.UP * depth), 1.0)
