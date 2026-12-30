extends RefCounted
## パイルバンカー（PBA）の仕掛け。爪・杭・後座体・輪胴・ばね・薬莢・握りを、技のコマに合わせて動かす。
## 部品の原点は杭の軸。+X=杭の先、+Y=腕の甲の外、-Z=上（親指側）。長さはm。
const WRIST := 0.06 # 杭の軸の原点から手首まで
const RAIL := 0.135 # 前腕の甲の面から杭の軸まで
# 前腕の横の張り出しが当て板に当たる腕で、足す高さ(m)
const LIFT := {"NEON": 0.012, "S01": 0.024, "LPS": 0.024, "LNX": 0.024, "SND": 0.033, "SHR": 0.053, "CRW": 0.053, "FLR": 0.053, "HKG": 0.010}
const STROKE := 0.44 # 杭が出る長さ
const RECOIL := 0.066 # 後座体が下がる長さ
const OPEN := deg_to_rad(52.0) # 爪が開く角度
const CHAMBER := deg_to_rad(60.0) # 輪胴の1発分
const EDGE := Vector2(0.30, 0.836) # 軌跡に使う杭の[根元, 先端]。杭を引いている時
const DRUM := Vector3(0.0, 0.0, -0.0682) # 輪胴の軸
const CLAW := Vector2(0.6336, 0.0946) # 爪の支点（先へ、軸から）
const ELBOW := Vector2(0.1254, -0.0044) # 爪の先の節。支点から
const SPRING := Vector2(0.29568, 0.10824) # ばねの固定した端と、自由な長さ
const BAR := Vector3(0.22792, -0.32208, 0.0) # 握り棒の中心
const ARM := Vector2(-0.11528, -0.22176) # 握りの腕の、根元の位置と長さ
# 当たりのコマからの、仕掛けの時間[始め, 終わり]
const CLAWS_OPEN := Vector2(-14.0, -4.0)
const FIRE := Vector2(-2.0, 0.0)
const KICK := Vector2(0.0, 2.0)
const KICK_BACK := Vector2(3.1, 10.0)
const PULL := Vector2(2.5, 8.1)
const TURN := Vector2(9.4, 14.4)
const CLAWS_SHUT := Vector2(7.5, 13.1)
const EJECT := 8.1
const FLY := 34.0 # 薬莢が見えているコマ数
const FLASH := Vector4(-2.0, 0.0, 1.0, 6.0) # 撃発の火。出始め・いっぱい・消え始め・消える
const VENT := Vector4(-1.0, 1.0, 4.0, 12.0) # 後ろへ抜ける排気
const GLOW := Vector4(-26.0, 0.0, 6.0, 44.0) # 窓の熱。溜めで上がり、撃った後に冷める
const HOT := Color(1.0, 0.42, 0.07)
const Exhaust = preload("res://scripts/back_thruster_fx.gd")
const TOSS := Vector3(-0.5, 2.2, -2.6) # 薬莢の飛ぶ速さ(m/秒)。杭の軸から見た向き

var parts := {}
var stroke := 0.0
var _case_from := Transform3D.IDENTITY
var _case_speed := Vector3.ZERO
var _case_live := false
var _window: StandardMaterial3D
var _cool := Color.BLACK
var _blast: Node3D
var _fires := [[], []] # [前の火, 後ろの排気] の {node, mats}

func bind(holder: Node3D) -> void:
    _blast = null
    _window = null
    for piece: MeshInstance3D in holder.find_children("*", "MeshInstance3D", false, false):
        parts[String(piece.name).trim_prefix("PBA_").trim_suffix("_R")] = piece

## 0から1へ上がり、いっぱいを保って0へ戻る
static func _swell(span: Vector4, t: float) -> float:
    return smoothstep(span.x, span.y, t) * (1.0 - smoothstep(span.z, span.w, t))

# 熱の窓は、この機体の分だけ材質を分けて明るさを変える
func _heat(level: float) -> void:
    if _window == null:
        if level <= 0.0:
            return
        var mass: MeshInstance3D = parts.Mass
        for i in mass.mesh.get_surface_count():
            var own := mass.mesh.surface_get_material(i)
            if own is StandardMaterial3D and own.resource_name == "heat":
                _window = own.duplicate()
                _cool = _window.emission
                mass.set_surface_override_material(i, _window)
        if _window == null:
            return
    _window.emission = _cool.lerp(HOT, level)
    _window.emission_energy_multiplier = 1.0 + 0.9 * level

# 爪の間から十字に出る火と、後座体の両わきから斜め後ろへ抜ける排気
func _build_blast() -> void:
    _blast = Node3D.new()
    _blast.name = "PileBlast"
    for label in ["sera_no_view_edges", "sera_skip_common_id_outline", "FX_NO_OUTLINE"]:
        _blast.set_meta(label, true)
    (parts.Mass as Node3D).get_parent().add_child(_blast)
    _fires = [[], []]
    for k in 4:
        var way := deg_to_rad(90.0 * k)
        var out := Vector3(0.0, sin(way), -cos(way))
        _fires[0].append(_fire(Vector3(0.69, 0.0, 0.0) + out * 0.045, (Vector3.RIGHT * 0.75 + out).normalized(), 0.052, 0.44))
    for side in [-1.0, 1.0]:
        _fires[1].append(_fire(Vector3(-0.09, 0.075, 0.075 * side), Vector3(-1.0, 0.55, 0.75 * side).normalized(), 0.046, 0.62))

func _fire(at: Vector3, way: Vector3, wide: float, long: float) -> Dictionary:
    var nozzle := Node3D.new()
    nozzle.transform = Transform3D(Basis(Quaternion(Vector3.BACK, way)), at)
    _blast.add_child(nozzle)
    return {"node": nozzle, "mats": [Exhaust.attach_tube(nozzle, wide, long, Color("#ff6811cc"), 0.0, 8, 6),
        Exhaust.attach_tube(nozzle, wide * 0.5, long * 0.62, Color("#ffd27ae0"), 2.1, 6, 6)]}

func _burn(t: float) -> void:
    var levels := [_swell(FLASH, t), _swell(VENT, t)]
    if levels[0] + levels[1] <= 0.0:
        if _blast != null:
            _blast.hide()
        return
    if _blast == null:
        _build_blast()
    _blast.show()
    for i in 2:
        for fire: Dictionary in _fires[i]:
            fire.node.visible = levels[i] > 0.0
            fire.node.scale = Vector3(1.0, 1.0, 0.2 + 0.8 * levels[i])
            for mat: ShaderMaterial in fire.mats:
                mat.set_shader_parameter("strength", levels[i])

## 握り棒を、その腕の指の中へ合わせる。腕は根元から伸び縮みする
func fit(at: Vector3) -> void:
    var shift := at - BAR
    (parts.Grip as Node3D).transform = Transform3D(Basis.IDENTITY, shift)
    var longer := (ARM.y + shift.y) / ARM.y
    (parts.Stay as Node3D).transform = Transform3D(Basis.from_scale(Vector3(1.0, longer, 1.0)), Vector3(shift.x, ARM.x * (1.0 - longer), shift.z))

static func _step(span: Vector2, f: float) -> float:
    return smoothstep(span.x, span.y, f)

## f=技のコマ、hits=命中のコマ。技の外では hits を空にする
func present(f: float, hits: Array) -> void:
    var t := -1000.0
    for hit: float in hits:
        if t < CLAWS_OPEN.x or f >= hit + CLAWS_OPEN.x:
            t = f - hit
    var open := _step(CLAWS_OPEN, t) * (1.0 - _step(CLAWS_SHUT, t))
    stroke = STROKE * clampf(inverse_lerp(FIRE.x, FIRE.y, t), 0.0, 1.0) * (1.0 - _step(PULL, t))
    var kick := RECOIL * sin(clampf(inverse_lerp(KICK.x, KICK.y, t), 0.0, 1.0) * PI * 0.5) * (1.0 - _step(KICK_BACK, t))
    var back := Transform3D(Basis.IDENTITY, Vector3(-kick, 0.0, 0.0))
    (parts.Mass as Node3D).transform = back
    (parts.Pile as Node3D).transform = Transform3D(Basis.IDENTITY, Vector3(stroke, 0.0, 0.0))
    var turn := Basis(Vector3.RIGHT, CHAMBER * _step(TURN, t))
    (parts.Drum as Node3D).transform = back * Transform3D(turn, DRUM - turn * DRUM)
    var short := (SPRING.y - kick) / SPRING.y
    (parts.Spring as Node3D).transform = Transform3D(Basis.from_scale(Vector3(short, 1.0, 1.0)), Vector3(SPRING.x * (1.0 - short), 0.0, 0.0))
    var angle := OPEN * open
    var joint := ELBOW.rotated(angle) - ELBOW
    for k in 4:
        var way := deg_to_rad(45.0 + 90.0 * k)
        var out := Vector3(0.0, sin(way), -cos(way))
        var pivot := Vector3(CLAW.x, 0.0, 0.0) + out * CLAW.y
        var swing := Basis(Vector3(0.0, cos(way), sin(way)), angle)
        (parts["ClawBase%d" % k] as Node3D).transform = Transform3D(swing, pivot - swing * pivot)
        (parts["ClawTip%d" % k] as Node3D).transform = Transform3D(Basis.IDENTITY, Vector3(joint.x, 0.0, 0.0) + out * joint.y)
    _toss(t - EJECT, back)
    _burn(t)
    _heat(_swell(GLOW, t))

# 薬莢は、後座体から離れたら世界の中を落ちる
func _toss(t: float, back: Transform3D) -> void:
    var case: MeshInstance3D = parts.Case
    if t < 0.0 or t > FLY:
        _case_live = false
        case.transform = Transform3D(Basis.from_scale(Vector3.ONE * 0.001), back.origin)
        return
    var holder := case.get_parent_node_3d()
    if not _case_live:
        _case_live = true
        _case_from = holder.global_transform * back
        _case_speed = _case_from.basis * TOSS
    var s := t / 60.0
    var middle := Vector3(-0.165, 0.0, 0.0)
    var spin := Basis(Vector3(0.2, 0.9, 0.4).normalized(), 11.0 * s)
    var at := _case_from * middle + _case_speed * s + Vector3.DOWN * 4.9 * s * s
    var turned := _case_from.basis * spin * Basis.from_scale(Vector3.ONE * (1.0 - smoothstep(FLY - 8.0, FLY, t) * 0.999))
    case.global_transform = Transform3D(turned, at - turned * middle)

## 軌跡に使う杭の[根元, 先端]
func line() -> PackedVector3Array:
    return PackedVector3Array([Vector3(EDGE.x + stroke, 0.0, 0.0), Vector3(EDGE.y + stroke, 0.0, 0.0)])
