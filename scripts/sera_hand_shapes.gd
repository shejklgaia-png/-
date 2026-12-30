extends RefCounted
## 指の形を、素手・片手剣・大剣・盾などで替える。
## 指の節の置き場所と、形ごとの曲げ角は assets/hand_shapes.gd の表にある。
## 形の途中は STEPS 個だけ先に計算して残し、切り替わる時に差し替えるだけ。毎コマの計算はしない。
const Data = preload("res://assets/hand_shapes.gd")
const HandRules = preload("res://scripts/sera_hand_equipment_rules.gd")
const ModularArmor = preload("res://scripts/sera_modular_armor.gd")
const STEPS := 5
const SECONDS := 0.14
const PALM := Vector3(0.131, -0.052, 0.0) # 手首から見た、握った物の中心
# 表にまだ無い手で、片手剣の柄が手のひらから離れる分を寄せる(m)。手を作り直して表へ載せたら読まれない
const OLD_SEATS := {
    "CRW": 0.006, "D02": 0.024, "FLR": 0.021, "KRG": 0.022, "RIN": 0.008, "SWF": 0.005, "TIN": 0.005, "VAL": 0.013,
    "WHT": 0.019,
}
# 柄をまだ細くしていない斧。指を開き気味に回す形 thick を使う
const THICK := ["AXA", "AXB", "AXC", "AXD", "AXE", "AXF", "AXG", "AXI", "AXJ"]
const REACH := 0.075 # 左手が武器の柄を持っていると見なす距離(m)

static var _maps: Dictionary = {} # 元の形 → 頂点ごとの [節, 混ぜる割合]
static var _built: Dictionary = {}
var _hands: Dictionary = {} # 腕 → {側: [{node, base}]}
var _state: Dictionary = {}
var _clock := 0

## 片手剣の柄を、手のひらへ触れて指が回る所へ寄せる量（右手の座標、m）
static func seat(arms: String, weapon: String) -> Vector3:
    if weapon in THICK:
        return (Data.HANDS.get(arms, {}) as Dictionary).get("thick_seat", Vector3.ZERO)
    return (Data.HANDS.get(arms, {}) as Dictionary).get("seat", Vector3(0, OLD_SEATS.get(arms, 0.0), 0))

func update(rig: Node3D, arms: String, pieces: Array, weapon_r: String, weapon_l: String, drawn: bool, empty_hands: bool) -> void:
    if not Data.HANDS.has(arms) or bool(rig.get_meta("sera_screening_only", false)):
        return
    if not _hands.has(arms):
        _hands[arms] = _find(arms, pieces)
    var now := Time.get_ticks_msec()
    var gap := now-_clock
    # 展示や一覧のように1回だけ呼ばれる時は、途中の形を見せずに決める
    var step := 1.0 if empty_hands or gap > 250 else minf(0.05, gap*0.001)/SECONDS
    _clock = now
    for side: String in ["R", "L"]:
        var goal := _goal(rig, side, weapon_r, weapon_l, drawn, empty_hands)
        var s: Dictionary = _state.get_or_add(arms+side, {"from": goal, "to": goal, "mix": 1.0})
        if goal != s.to:
            # 途中で変わったら、近い方の形から始め直す
            s.from = s.to if s.mix > 0.5 else s.from
            s.to = goal
            s.mix = 0.0 if s.from != goal else 1.0
        s.mix = minf(1.0, s.mix+step)
        var k := roundi(s.mix*STEPS)
        var from: String = s.to if k == STEPS else s.from
        for hand: Dictionary in _hands[arms].get(side, []):
            if is_instance_valid(hand.node):
                var mesh := _shape(arms, side, hand.base, from, s.to, k)
                if hand.node.mesh != mesh:
                    hand.node.mesh = mesh

func _find(arms: String, pieces: Array) -> Dictionary:
    var out := {}
    for m: MeshInstance3D in pieces:
        if m.mesh == null: continue
        for side: String in ["R", "L"]:
            if ("__Hand_%s__" % side) in String(m.name) and Data.HANDS[arms].points.has(String(m.name).get_slice("__", 2)):
                out.get_or_add(side, []).append({"node": m, "base": m.mesh})
    return out

func _goal(rig: Node3D, side: String, weapon_r: String, weapon_l: String, drawn: bool, empty_hands: bool) -> String:
    if empty_hands:
        return "bare"
    var great := HandRules.swings_greatsword(weapon_r)
    if side == "R":
        if weapon_r in ["NONE", HandRules.UNAVAILABLE] or (HandRules.is_katana(weapon_r) and not drawn): return "bare"
        if great: return "great"
        if weapon_r in THICK:
            return "thick"
        return "sword" if weapon_r in ModularArmor.AMBER_SOCKET else "fist"
    if great:
        return "great" if _left_on_hilt(rig) else "bare"
    return "bare" if weapon_l == "NONE" else "fist"

func _left_on_hilt(rig: Node3D) -> bool:
    var r := (rig.bones_by_name.get("Hand_R") if "bones_by_name" in rig else rig.find_child("Hand_R", true, false)) as Node3D
    var l := rig.find_child("Hand_L", true, false) as Node3D
    if r == null or l == null: return false
    var x := r.global_transform.orthonormalized()
    var d := x.affine_inverse()*(l.global_transform.orthonormalized()*Vector3(-PALM.x, PALM.y, PALM.z))-PALM
    return Vector2(d.x, d.y).length() < REACH+absf(d.z)*0.25 # 柄は少し斜めに握る

func _shape(arms: String, side: String, base: Mesh, from: String, to: String, k: int) -> Mesh:
    var key := "%d/%s/%s/%d" % [base.get_instance_id(), from, to, k]
    if not _built.has(key):
        var poses: Dictionary = Data.HANDS[arms].poses
        var a: Array = poses[from]; var b: Array = poses[to]; var angles := PackedFloat32Array()
        var t := smoothstep(0.0, 1.0, float(k)/STEPS)
        for i in a.size():
            angles.append(lerpf(a[i], b[i], t))
        var mirror := -1.0 if side == "L" else 1.0
        var moves := _map(arms, base, mirror).any(func(who: PackedInt32Array) -> bool: return Array(who).max() >= 0)
        _built[key] = _bend(arms, base, angles, mirror) if moves else base
    return _built[key]

static func _bend(arms: String, base: Mesh, angles: PackedFloat32Array, mirror: float) -> Mesh:
    var hand: Dictionary = Data.HANDS[arms]
    var bones: Array[Transform3D] = []
    var size: float = ModularArmor.BodyShape.mesh_hand(base)
    var flip := Transform3D(Basis.from_scale(Vector3(mirror, 1.0, 1.0)))
    for d in 5:
        var x := Transform3D.IDENTITY
        for n in 3:
            var pin: Vector3 = hand.pins[d*3+n]*size
            var turn := Basis.IDENTITY
            if d < 4: turn = Basis(hand.axes[d], deg_to_rad(angles[d*3+n]))
            else: # 親指は3方向に回る
                var w := Vector3(angles[12+n*3], angles[13+n*3], angles[14+n*3])
                if w.length() > 0.0001: turn = Basis(w.normalized(), w.length())
            x = x*Transform3D(turn, pin-turn*pin)
            bones.append(flip*x*flip)
    var map := _map(arms, base, mirror)
    var out := ArrayMesh.new()
    for s in base.get_surface_count():
        var arr := base.surface_get_arrays(s)
        var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
        var n: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
        var g: PackedFloat32Array = arr[Mesh.ARRAY_TANGENT] if arr[Mesh.ARRAY_TANGENT] != null else PackedFloat32Array()
        var who: PackedInt32Array = map[s]
        for i in v.size():
            var w := who[i]
            if w < 0: continue
            var bone := w >> 8
            var mix := float(w & 255)/255.0
            var x: Transform3D = bones[bone]
            var at := x*v[i]
            if mix > 0.0:
                at = at.lerp(bones[bone+1]*v[i], mix)
                x = x.interpolate_with(bones[bone+1], mix)
            v[i] = at
            n[i] = (x.basis*n[i]).normalized()
            if not g.is_empty():
                var q := (x.basis*Vector3(g[i*4], g[i*4+1], g[i*4+2])).normalized()
                g[i*4] = q.x; g[i*4+1] = q.y; g[i*4+2] = q.z
        arr[Mesh.ARRAY_VERTEX] = v
        arr[Mesh.ARRAY_NORMAL] = n
        if not g.is_empty(): arr[Mesh.ARRAY_TANGENT] = g
        out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, (base as ArrayMesh).surface_get_format(s) & (Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES | (7 << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT) | (7 << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT)))
        out.surface_set_material(s, base.surface_get_material(s))
    return out

static func _map(arms: String, base: Mesh, mirror: float) -> Array:
    var id := base.get_instance_id()
    if _maps.has(id): return _maps[id]
    var hand: Dictionary = Data.HANDS[arms]
    var known := {}
    for blob: String in hand.points.values():
        var raw := Marshalls.base64_to_raw(blob)
        for i in range(0, raw.size(), 8):
            known[Vector3i(raw.decode_s16(i), raw.decode_s16(i+2), raw.decode_s16(i+4))] = raw[i+6] << 8 | raw[i+7]
    var out := []
    var size: float = 5000.0/ModularArmor.BodyShape.mesh_hand(base) # 0.2mmの升
    var lost := 0
    for s in base.get_surface_count():
        var v: PackedVector3Array = base.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]
        var who := PackedInt32Array(); who.resize(v.size())
        for i in v.size():
            var at := Vector3i((Vector3(v[i].x*mirror, v[i].y, v[i].z)*size).round())
            var w: int = known.get(at, -2)
            if w == -2:
                for q in 27:
                    w = known.get(at+Vector3i(q%3-1, (q/3)%3-1, q/9-1), -2)
                    if w != -2: break
            if w == -2: lost += 1
            who[i] = -1 if w == -2 or w >= 65280 else w
        out.append(who)
    if lost > 0: push_warning("指の表に無い頂点: %s %d" % [arms, lost])
    _maps[id] = out
    return out
