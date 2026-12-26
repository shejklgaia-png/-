extends "res://scripts/sera_wr05.gd"
## 両手のクロー10種。大剣と同じ全身姿勢の経路に、クロー専用の動きの表を渡す。
## 手は付け替え式で、爪は指ごとの関節で開閉する。
const Poses = preload("res://assets/claw/poses.gd")
# 格闘腕（拳兎機の両腕）。爪は付けず、行の並びが同じ拳の動きの表で、自分の拳を当てる。
const FistPoses = preload("res://assets/fist/poses.gd")
const Rabbit = preload("res://scripts/sera_rabbit_sets.gd")
const SETS := HandRules.CLAWS
const STRIKES := ["Claw_01", "Claw_02", "Claw_03"]
const BACKS := ["Claw_Return_01", "Claw_Return_02", "Claw_Return_03"]
const FPS := 60.0
const SIZE := 0.92
# 前腕の先端に合わせた大きさと、腕に沿った差し込み(m)
const FIT := {
    "WHT": Vector2(1.0, 0.0), "R07": Vector2(1.16, 0.030), "S04": Vector2(1.06, 0.0), "S13": Vector2(1.08, 0.020),
    "NEON": Vector2(0.86, 0.0), "KRG": Vector2(0.88, 0.0), "GAI": Vector2(0.95, 0.0), "KAM": Vector2(0.95, 0.0), "BEN": Vector2(0.95, 0.0), "BAN": Vector2(0.95, 0.0), "MAK": Vector2(0.95, 0.0), "IVR": Vector2(0.88, 0.0), "DME": Vector2(1.0, 0.0), "SOH": Vector2(1.0, 0.0), "RNG": Vector2(0.88, 0.0), "MNO": Vector2(0.88, 0.0), "SPK": Vector2(0.88, 0.0), "TAL": Vector2(0.88, 0.0), "BLD": Vector2(0.88, 0.0), "WHL": Vector2(0.88, 0.0), "HWK": Vector2(1.16, 0.0), "DOM": Vector2(1.16, 0.0), "RIN": Vector2(1.16, 0.0), "VAL": Vector2(0.86, 0.0), "OBS": Vector2(1.09, 0.0), "SND": Vector2(1.16, 0.0), "SWF": Vector2(0.86, 0.0), "RBA": Vector2(0.88, 0.0), "RBC": Vector2(0.88, 0.0), "RBG": Vector2(0.88, 0.0), "RBH": Vector2(0.88, 0.0), "HKG": Vector2(0.88, 0.0), "SUI": Vector2(0.88, 0.0), "MAR": Vector2(0.92, 0.0), "TWN": Vector2(0.92, 0.0), "AST": Vector2(0.88, 0.0), "TIN": Vector2(0.92, 0.0)}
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

# 腕に作り付けの剣。形は腕の部品なので付け外しはせず、刃先の位置だけを使う
func _wear_arm_blades() -> void:
    for side: String in ["R", "L"]:
        for raw in (joints["Hand_" + side] as Node3D).find_children("*", "MeshInstance3D", true, false):
            var piece := raw as MeshInstance3D
            if HandRules.BLADE_ARMS.get(String(piece.get_meta("sera_equipment_set", "")), "") != worn or not String(piece.name).ends_with("__Edge"):
                continue
            var far := Vector3.ZERO
            for surface in piece.mesh.get_surface_count():
                for v: Vector3 in piece.mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]:
                    if absf(v.x) > absf(far.x):
                        far = v
            _tips[worn + side] = [[piece, far * 0.45, far]]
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

func sample(f: float) -> void:
    frame = f
    guard = 1.0
    _seek(f)

# 待機のゆれ。0秒は構えそのものなので、攻撃の戻りとつながる
func sample_idle() -> void:
    frame = 0.0
    guard = 1.0
    _seek(float(Poses.IDLE) + fposmod(rest * Poses.IDLE_FPS, float(Poses.IDLE_LENGTH)))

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
    frame = 1.0 + f

func rotation(column: int) -> Quaternion:
    var turn := super.rotation(column)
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

func _delta(k: int) -> Vector3:
    return Vector3(bank.decode_s16(k), bank.decode_s16(k + 2), bank.decode_s16(k + 4)) / 32767.0

func _scalar(offset: int) -> float:
    return lerpf(bank.decode_s16(a + offset), bank.decode_s16(b + offset), weight) * 0.001

func waist() -> Vector3:
    return _delta(a + 152).lerp(_delta(b + 152), weight)

func shoulder_offset(_bone: Node3D) -> Vector3:
    return Vector3.ZERO

func clearance() -> float:
    return _scalar(158)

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
        var piece: MeshInstance3D = tip[0]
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

# 脚の低い機体でも爪先を床へ入れない。手首の向きは変えず、ひじを曲げて持ち上げる。
func clear_floor(floor_y: float) -> void:
    var chest := (joints.Shoulder_R as Node3D).get_parent_node_3d()
    for side: String in ["R", "L"]:
        var low := INF
        for point in _low_points(side):
            low = minf(low, point.y)
        var depth := floor_y + 0.04 - low
        if depth > 0.0005 and is_finite(low):
            var hand: Node3D = joints["Hand_" + side]
            _reach(side, chest.to_local(hand.global_position + Vector3.UP * depth), 1.0)
