extends Node3D
## 超巨大重機の可動。状態は s に置き、tw() で時間変化させ、apply() で部品へ写す。
const Kit = preload("res://mega/mega_kit.gd")
const Pile = preload("res://mega/pile.gd")
const Arms = preload("res://mega/arms.gd")
const Rig = preload("res://mega/neck_rig.gd")
var rig := Rig.new(self)      # 首と頭の重さ
var arms: RefCounted
var sup := {}; var belt_was := INF; var pile_was := []; var pile: RefCounted; var extra: MultiMesh
var parts := {}; var rest := {}; var shared: ShaderMaterial; var model: Node3D; var fx: Node3D; var snd: Callable
const VALVE := Vector3(0, 14.6, 2.0)      # 大部屋の天井から下がる動脈の弁。大部屋の明かりの元
const DOCK := Vector3(0, 36.78, -0.6)      # 収まった首。(向き, 前への距離, 高さ)
var gaze = null; var fq := Quaternion.IDENTITY      # 首を伸ばした時に見る点(null ならセラ)
var T := 0.0; var hy := 0.0; var hp := 0.0      # 目で追う向き(頭の左右・上下)
var drive := 0.0; var advance_z := 0.0
var ground_travel := 0.0  # 戦闘中は機体基準で地面を送る。演出の機体移動とは分ける
var jar := 0.0      # いまの揺れの大きさ。s.shake を3コマほどで追いかけ、最初の1コマで画面と機体が跳ばないようにする
var s := {"tilt": 0.0, "shake": 0.0, "jib": -23.6, "swing": 0.0, "bed": 0.0, "bar": 0.0, "belt": 1.0, "hook": Vector3(23, 20, 28), "hookyaw": 90.0, "hooktop": 31.0, "hookspin": 0.0, "roll": 0.0, "hooktip": Vector3(14.5, 38.0, 9.6), "tipw": 0.0, "bite": 0.0, "wild": 0.0,
    "neck": DOCK, "pitch": 0.0, "nyaw": 0.0, "jaw": 8.0, "cowl": 0.0, "watch": 1.0, "sway": 1.0, "free": 0.0, "gunyaw": 0.0, "gunpitch": -8.0, "t1yaw": 14.0, "t1pitch": -6.0, "t1roll": 0.0, "t0yaw": 60.0, "t0pitch": -4.0, "radar": 0.0, "snap": 0.0, "brk": 0.0, "jawroll": 0.0, "jawdrop": 0.0, "nroll": 0.0, "slump": 0.0, "sink": 0.0, "lamp": 44.0, "sag": 0.0, "gate": 0.0, "gem": 1.0, "gem_spin": 1.0}
var tweens: Array = []
var gem_yaw := 0.0; var gem_t := 0.0      # 核の回り。斬られると止まる
const INNER := ["in_shaft", "in_keel", "in_core", "kcore", "in_heart", "in_gateL", "in_gateR"]; const CRANE := ["in_arm0", "in_arm1", "in_claw", "in_talon", "in_hook", "in_link", "in_perch"]; const LIT := ["in_cap", "in_shaft", "in_keel", "in_gear", "in_core", "in_heart", "in_gateL", "in_gateR", "in_lung", "in_rods", "in_rotor"]; var gears: Array = []; var organs := {}; var mill_a := 0.0; var mill_t := 0.0
var belts := {}; var mats := {}; var links: Array = []; var cleats: MultiMesh; var conv := {}
var aim_at := Vector3.ZERO; var small_live := []; var hand := {}      # hand: いま撃つために狙いを決めている砲
var dead := {}; var burning: Array = []; var flashes := {}
var hidden_side := false
var shown := []; var fall := {}; var within := false      # 倒れていく物 / 機体の内部にいる
## 叩き壊された物を、根元を軸に倒す。off を入れると、外れて落ちていく
## 跳ね飛ばされた物。重心を中心に回りながら、機体の外へ落ちていく
var flung := {}
func fling(k: String, v: Vector3, w: Vector3, char_ := 0.7) -> void:
    var box: AABB = parts[k].mesh.get_aabb(); var z := box.size; var ax := Vector3.RIGHT if z.x >= z.y and z.x >= z.z else (Vector3.UP if z.y >= z.z else Vector3.BACK); var r: float = 0.5 * (z.x + z.y + z.z - z.dot(ax) - maxf(z.x, maxf(z.y, z.z)) * 0.0) * 0.42; parts[k].top_level = false; if parts[k].get_parent() != model: parts[k].reparent(model)
    flung[k] = {"ax": ax * maxf(0.1, z.dot(ax) * 0.5 - r), "r": r, "v": v, "w": w, "c": box.get_center(), "p": parts[k].transform * box.get_center(), "b": parts[k].transform.basis, "t": 0.0}; burn(k, char_)
## 背の高い物は、押された側の根元の縁を軸に倒れ、何かに当たるか倒れきった所で砕ける
var toppled := {}
func topple(k: String, v: Vector3, w: float) -> void:
    var box: AABB = parts[k].mesh.get_aabb(); var o: Vector3 = rest[k].origin; var d := Vector3(v.x, 0, v.z).normalized(); var c := o + box.get_center(); var ext := absf(d.x) * box.size.x * 0.5 + absf(d.z) * box.size.z * 0.5
    toppled[k] = {"ax": Vector3.UP.cross(d).normalized(), "piv": Vector3(c.x, 27.25, c.z) + d * ext * 0.92, "a": 0.0, "w": w, "t": 0.0, "c": box.get_center() - Vector3(0, box.size.y * 0.25, 0), "e": box.get_center() + Vector3(0, box.size.y * 0.42, 0), "r": minf(box.size.x, box.size.z) * 0.36}; burn(k, 0.7)
func smash(k: String, rot: Vector3, sec := 0.7, off := Vector3.ZERO, char_ := 0.7) -> void:
    fall[k] = {"t": 0.0, "d": sec, "rot": rot, "off": off}; burn(k, char_)
## 頭が大きく損壊した形へ差し替える
var hq_now := Quaternion.IDENTITY; var hq_was := Quaternion.IDENTITY; var hq_lim := INF; var hq_on := false
var wrecked := false; var sup_x := {}
## 先に壊した関節の側が欠ける(face)。あごは、いちばん新しく支えを失った側へ垂れる(droop=あごの傾きの符号。-x側へ垂れるなら+)。もとの形は -x 側が欠けた形で、+x の時は左右を返して使う
var face := -1.0; var droop := 1.0
## 離れた時の粗い面: [[粗さ, 並び]…]。形を作り直す時に落とすと、遠くの小さな姿まで、いちばん細かい面で描いてしまう
static func coarse(m: Mesh) -> Array:
    var o := []; var q: Dictionary = RenderingServer.mesh_get_surface(m.get_rid(), 0); var wide: bool = q.vertex_count > 65536
    for l in q.get("lods", []):
        var b: PackedByteArray = l.index_data; var x := PackedInt32Array()
        if wide: x = b.to_int32_array()
        else:
            x.resize(b.size() / 2)
            for i in x.size(): x[i] = b.decode_u16(i * 2)
        o.append([l.edge_length, x])
    return o
static func same_kind(m: Mesh) -> int: return m.surface_get_format(0) & (7 << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT | Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)
static func mirror(m: Mesh) -> ArrayMesh:
    var a: Array = m.surface_get_arrays(0); var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
    for i in v.size(): v[i].x = -v[i].x
    a[Mesh.ARRAY_VERTEX] = v
    if a[Mesh.ARRAY_NORMAL] != null:
        var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
        for i in n.size(): n[i].x = -n[i].x
        a[Mesh.ARRAY_NORMAL] = n
    if a[Mesh.ARRAY_TANGENT] != null: var t: PackedFloat32Array = a[Mesh.ARRAY_TANGENT]; for i in range(0, t.size(), 4): t[i] = -t[i]; t[i + 3] = -t[i + 3]
    var flip := func(ix: PackedInt32Array) -> PackedInt32Array:
        for i in range(0, ix.size(), 3): var k := ix[i + 1]; ix[i + 1] = ix[i + 2]; ix[i + 2] = k
        return ix
    a[Mesh.ARRAY_INDEX] = flip.call(a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(v.size()))); var far := {}
    for l in coarse(m): far[l[0]] = flip.call(l[1])
    var o := ArrayMesh.new(); o.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], far, same_kind(m))
    if m.has_meta("cells"):
        var c: PackedFloat32Array = m.get_meta("cells").duplicate()
        for i in range(0, c.size(), 6): var x := c[i]; c[i] = -c[i + 3]; c[i + 3] = -x
        o.set_meta("cells", c)
    for k in ["hit", "shade"]: if m.has_meta(k) and (m.get_meta(k) as Mesh).get_surface_count() > 0: o.set_meta(k, mirror(m.get_meta(k)))
    return o
func turn_face(side: float) -> void:
    if side == face: return
    face = side
    for k in ["head_x", "eye_x", "horn_x", "jaw_x"]: parts[k].mesh = mirror(parts[k].mesh)
    for k in sup_x.keys():
        var q := PackedVector3Array()
        for e in sup_x[k]: q.append(Vector3(-e.x, e.y, e.z))
        sup_x[k] = q
## 右の油圧は頭の側の受けがもげて、あごからぶら下がる
func dangle(sx := -1.0) -> Vector3: return at("jaw", Vector3(3.62 * sx, -0.62, 3.85)) + Vector3(0.35 * sx + 0.10 * sin(mill_a * 0.9), -1.95, 0.25 * sin(mill_a * 0.6))
func wreck_head() -> void:
    wrecked = true; sup.merge(sup_x, true)
    for q in [["head", "head_x"], ["eye", "eye_x"], ["horn", "horn_x"]]: parts[q[0]].mesh = parts[q[1]].mesh
    for i in ([2, 3] if face < 0.0 else [0, 1]): lamp_n[i].visible = false      # 欠けた側の目はもげた。残る目は割れて、ちらつく
    lamp_m[0 if face < 0.0 else 2].set_shader_parameter("crack", 1.0); parts.crown.visible = false; parts.horn.visible = true; burn("head", 0.22); burn("jaw", 0.35); burn("horn", 0.5); s.jawroll = 16.0 * droop; s.jawdrop = 0.5
    burning.append(["head", 0.0, Vector3(1.9 * face, 1.8, 2.0), 0.42])
## あごの関節と骨格。関節のふたは頭の形から切り分けて持ち、壊れたら飛ばして、下の折れた軸を見せる。
## 両方の関節が壊れると、あごの外板が裂けて骨格(bone.bin)が出る。形は model2/face.py の bone・bone_side・sock
var jaw_n := 0; var jb := {-1.0: false, 1.0: false}; var jx := 1.0      # 何段階まで壊れたか、壊れた関節、残っている骨格の梁
static func cut(m: Mesh, cond: Callable) -> Array:      # 条件に合う三角だけを別の形へ分ける。粗い面と、影だけに使う形も同じ所で分ける
    var a: Array = m.surface_get_arrays(0); var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]; var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(v.size()))
    var in_ := PackedByteArray(); in_.resize(v.size())
    for i in v.size(): in_[i] = 1 if cond.call(v[i]) else 0
    var part := func(x: PackedInt32Array, k: int) -> PackedInt32Array:
        var r := PackedInt32Array()
        for i in range(0, x.size(), 3): if (in_[x[i]] & in_[x[i + 1]] & in_[x[i + 2]]) == k: r.append(x[i]); r.append(x[i + 1]); r.append(x[i + 2])
        return r
    var far := coarse(m); var o := []
    for side in 2:
        var set_ := [part.call(ix, side)]; for l in far: set_.append(part.call(l[1], side))
        var b := []; b.resize(Mesh.ARRAY_MAX); var at_ := PackedInt32Array(); at_.resize(v.size()); at_.fill(-1); var from := PackedInt32Array()
        for q: PackedInt32Array in set_: for i in q: if at_[i] < 0: at_[i] = from.size(); from.append(i)
        for z in set_.size():
            var q: PackedInt32Array = set_[z]
            for i in q.size(): q[i] = at_[q[i]]
            set_[z] = q
        for k in Mesh.ARRAY_MAX:
            if a[k] == null or k == Mesh.ARRAY_INDEX: continue
            var w: int = a[k].size() / v.size(); var c = a[k].duplicate(); c.resize(from.size() * w); var src = a[k]
            for j in from.size(): for e in w: c[j * w + e] = src[from[j] * w + e]
            b[k] = c
        b[Mesh.ARRAY_INDEX] = set_[0]; var lod := {}; var am := ArrayMesh.new()
        for z in far.size(): if set_[z + 1].size() > 0: lod[far[z][0]] = set_[z + 1]
        if set_[0].size() > 0: am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, b, [], lod, same_kind(m))
        o.append(am)
    if m.has_meta("cells"): for q in o: q.set_meta("cells", m.get_meta("cells"))
    for k in ["hit", "shade"]: if m.has_meta(k) and (m.get_meta(k) as Mesh).get_surface_count() > 0: var c := cut(m.get_meta(k), cond); for i in 2: if c[i].get_surface_count() > 0: o[i].set_meta(k, c[i])
    return o
func _bones() -> void:
    var m := Kit.load_model("res://mega/bone.glb"); var lid := func(sx: float): return func(p: Vector3): return p.x * sx > 3.465 and Vector2(p.y + 1.6, p.z - 2.6).length() < 0.915
    for q in [["R", -1.0], ["L", 1.0]]:
        var c := cut(parts.head.mesh, lid.call(q[1])); parts.head.mesh = c[0]; parts.head_x.mesh = cut(parts.head_x.mesh, lid.call(q[1]))[0]
        for w in [["jcap_", c[1], Transform3D.IDENTITY], ["jsock_", m.parts.jsock.mesh, Transform3D(Basis(Vector3.UP, 0.0 if q[1] > 0.0 else PI), Vector3(3.31 * q[1], -1.6, 2.6))]]:
            var mi := MeshInstance3D.new(); mi.mesh = w[1]; mi.transform = w[2]; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; mi.visible = w[0] == "jcap_"; parts.head.add_child(mi); parts[w[0] + q[0]] = mi
    for k in ["jaw_x", "jaw_xl", "jaw_xr"]: var mi := MeshInstance3D.new(); mi.mesh = m.parts[k].mesh; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; mi.visible = false; parts.jaw.add_child(mi); parts[k] = mi
    m.root.free()
## 荷台の細部(late.bin)。床・割れる板・壁の子に付けて、一緒に動かす。描くのは荷台に上がってからだけ
var trim := []
func _trim() -> void:
    var m := Kit.load_model("res://mega/late.glb")
    for k in m.parts:
        if not k.begins_with("x_") or not parts.has(k.substr(2)): continue
        var mi := MeshInstance3D.new(); mi.name = ("xw_" if k.begins_with("x_bw_") else "xf_") + k.substr(5 if k.begins_with("x_bw_") else 2); mi.mesh = m.parts[k].mesh; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; mi.visible = false; mi.material_override = shared; parts[k.substr(2)].add_child(mi); trim.append(mi)
    m.root.free()
## side=壊す側(-1 か 1)。n=1: 片方の関節が壊れる。2: もう片方も壊れ、side の側の頭とあごが裂けて骨格が出る。3: 骨格の片側の梁が焼き切れる。4: 残った梁が折れて落ち、あごが垂れる
func break_jaw(n: int, now := false, side := 0.0) -> void:
    for i in range(jaw_n + 1, n + 1):
        jaw_n = i
        if i < 3:
            var sx: float = (side if side != 0.0 else Engine.get_meta("mega_side", -1.0)) if i == 1 else (1.0 if jb[-1.0] else -1.0); var sd := "L" if sx > 0.0 else "R"; jb[sx] = true; parts["jsock_" + sd].visible = true
            if now: parts["jcap_" + sd].visible = false
            else: fling("jcap_" + sd, parts.head.global_basis.x.normalized() * sx * 11.0 + Vector3(0, 9, 0), Vector3(3, 6 * sx, 2), 0.35)
            if i == 1: droop = -sx; Engine.set_meta("mega_side", sx)
            else: var f: float = side if side != 0.0 else Engine.get_meta("mega_half", sx); Engine.set_meta("mega_half", f); turn_face(f); droop = -f      # 頭の半分が砕けるのは、壊した時に斬っていた側
            tw("jawroll", (6.0 if i == 1 else 11.0) * droop, 0.25, "out"); burning.append(["head", 0.0, Vector3(3.6 * sx, -1.6, 2.6), 0.40])
        if i == 2:
            wreck_head(); parts.jaw.mesh = parts.jaw_x.mesh; parts.jaw_xl.visible = true; parts.jaw_xr.visible = true; burn("jaw", 0.12); burn("jaw_xl", 0.12); burn("jaw_xr", 0.12); s.jawroll = 9.0 * droop; s.jawdrop = 0.35
        if i == 3: jx = -side if side != 0.0 else Engine.get_meta("mega_beam", -1.0); Engine.set_meta("mega_beam", jx); droop = jx; var k := "jaw_xl" if jx < 0.0 else "jaw_xr"; burn(k, 0.8); mats[k].set_shader_parameter("power", 0.05); tw("jawroll", 14.0 * droop, 0.3, "bounce")
        if i == 4:
            var k := "jaw_xr" if jx < 0.0 else "jaw_xl"
            if now: parts[k].visible = false
            else: fling(k, parts.head.global_basis.x.normalized() * 6.0 * jx + Vector3(0, 5, 0), Vector3(2, 3, 4), 0.7)
            mats.jaw.set_shader_parameter("power", 0.12); burn("jaw", 0.5); tw("jawroll", 24.0 * droop, 0.5, "bounce"); tw("jawdrop", 0.9, 0.5, "bounce")
## 背中の床が突き破られて、内部への道が開く。割れて沈む床・ちぎれて垂れる板・下へ落ちる板が、少しずつずれて動く
var torn := []; var torn_t := 0.0
## 割れる床は24枚とその細部に分かれている。割れるまでは動かないので、1枚の形にまとめて描く(描く回数が約45から2になる)。当たりの計算は元の部品のまま
var whole: MeshInstance3D = null
func glue() -> void:
    var a := []; var b := []; var home: Transform3D = xf(String(parts.slab_0.get_parent().name)).affine_inverse()      # 落ちる板だけ、付いている親が違う
    for h in conv.hole:
        var n: MeshInstance3D = parts[h.k]; var at_: Transform3D = home * xf(h.k); a.append([n, at_])
        for e in n.get_children(): if e is MeshInstance3D and String(e.name).begins_with("xf_"): b.append([e, at_ * e.transform])
    # まとめた装甲も元の slab と同じ機体扱い。floor を含む名前は共通輪郭で背景になる。
    whole = _one(a); whole.name = "slab_whole"; whole.set_meta("no_sun", true); whole.material_override = parts.slab_0.material_override; parts.slab_0.get_parent().add_child(whole)
    var f := _one(b); f.name = "xf_slab_whole"; f.material_override = shared; f.visible = false; whole.add_child(f); trim.append(f)
    for q in a + b: q[0].visibility_range_end = 0.01      # 見えている印(visible)は当たりの計算が使うので触らず、描く距離だけを0にする
static func _one(l: Array) -> MeshInstance3D:
    var o := []; o.resize(Mesh.ARRAY_MAX); var n0 := 0
    for q in l:
        var a: Array = q[0].mesh.surface_get_arrays(0); var t: Transform3D = q[1]; var v: PackedVector3Array = t * (a[Mesh.ARRAY_VERTEX] as PackedVector3Array); var m: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
        for i in m.size(): m[i] = (t.basis * m[i]).normalized()
        var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(v.size())); for i in ix.size(): ix[i] += n0
        n0 += v.size(); a[Mesh.ARRAY_VERTEX] = v; a[Mesh.ARRAY_NORMAL] = m; a[Mesh.ARRAY_INDEX] = ix; a[Mesh.ARRAY_TANGENT] = null
        for k in Mesh.ARRAY_MAX:
            if a[k] == null: continue
            if o[k] == null: o[k] = a[k]
            else: o[k].append_array(a[k])
    var w := ArrayMesh.new(); w.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, o, [], {}, same_kind(l[0][0].mesh)); var n := MeshInstance3D.new(); n.mesh = w; n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; return n
func unglue() -> void:
    if whole == null: return
    for h in conv.hole:
        for e in [parts[h.k]] + parts[h.k].get_children(): if e is GeometryInstance3D: e.visibility_range_end = 0.0
    trim.erase(whole.get_node("xf_slab_whole")); whole.queue_free(); whole = null
    if sun != null: sun.loosen()
var sun: Node = null
## まとめた床を、元の部品と同じ時に出し入れする
func _whole_seen() -> void:
    if whole != null: var on: bool = conv.hole.any(func(h): return parts[h.k].layers != 0); whole.layers = 1 if on else 0
func open_hole(done := false) -> void:
    if not torn.is_empty(): return
    unglue(); mats["hole"] = Kit.material(); burn("hole", 0.16); parts.in_shaft.visible = true; parts.hole_rim.visible = done; torn_t = 0.0; var i := 0
    for h in conv.hole:
        var n: Node3D = parts[h.k]; i += 1
        if h.kind == "gone": n.visible = false; continue
        n.material_override = mats.hole; for e in trim: if e.get_parent() == n: e.material_override = mats.hole
        var q := {"n": n, "k": h.kind, "r": rest[h.k], "t": 9.0 if done else 0.0}
        if h.kind == "drop": q["p"] = Vector3(h.p[0], h.p[1], h.p[2]); q["b"] = Quaternion(h.q[0], h.q[1], h.q[2], h.q[3]).normalized(); q["wait"] = [0.0, 0.05, 0.03, 0.09][i % 4]; q["d"] = sqrt(2.0 * (q.r.origin.y - q.p.y) / 24.0)
        else: q["ax"] = Vector3(h.ax[0], h.ax[1], h.ax[2]); q["a"] = deg_to_rad(h.deg); q["w"] = 0.0; q["wait"] = 0.02 * (i % 3) if h.kind == "slab" else [0.16, 0.42, 0.22, 0.60, 0.30, 0.24][i % 6]
        torn.append(q)
func _torn(dt: float) -> void:
    if not torn.is_empty(): torn_t += dt; parts.hole_rim.visible = parts.hole_rim.visible or torn_t > 0.12      # 散ったかけらは、土ぼこりの中で出す
    for q in torn:
        if q.t > 4.0 and q.has("end"): continue
        q.t += dt; var t: float = maxf(0.0, q.t - q.wait); var r: Transform3D = q.r; var n: Node3D = q.n
        if q.k == "drop":
            var f: float = minf(t / q.d, 1.0); var u := smoothstep(0.42, 1.0, f); n.transform = Transform3D(Basis(r.basis.get_rotation_quaternion().slerp(q.b, u)), Vector3(lerpf(r.origin.x, q.p.x, u), maxf(q.p.y, r.origin.y - 12.0 * t * t) if f < 1.0 else q.p.y, lerpf(r.origin.z, q.p.z, u)))
            if f >= 1.0 and not q.has("end"):
                q["end"] = true
                if q.t < 4.0: fx.dust(to_global(parts.bed.transform * q.p), 1.6, 6); s.shake = maxf(s.shake, 0.35)
        else:      # ぶら下がる板は、行き過ぎずに2度ほど揺れ戻って落ち着く。床はがくんと沈む
            var f := 1.0 - exp(-t * (3.2 if q.k == "flap" else 6.0)) * absf(cos(t * (4.4 if q.k == "flap" else 13.0))) if t > 0.0 else 0.0; n.transform = Transform3D(Basis(q.ax, q.a * f) * r.basis, r.origin)
            if q.t > 4.0: q["end"] = true
## 内部にいる間は、外側をまるごと描かない
func inside(v: bool) -> void:
    if v == within: return
    unseen("")
    within = v
    if v:
        shown = []
        for k in parts:      # 荷台の床は、縦穴にいる間だけ残す(見上げると、破れた穴から空が見える)
            if k.begins_with("bw_") and parts[k].visible: shown.append(parts[k]); parts[k].visible = false
        shown.append(parts.bed)
        for n in model.get_children() + parts.in_core.get_parent().get_children():
            if n != parts.bed and n is Node3D and n.visible and n != parts.in_core.get_parent(): shown.append(n); n.visible = false
        _tidy()
    else:
        for n in shown: n.visible = true
        for i in 3: apply(0.0)      # 中にいる間は解いていなかった首と頭を、映る前に合わせておく
        _smoulder()
    for k in INNER: parts[k].visible = v
    parts.in_cap.visible = false
    for g in gears: g.visible = v
    for k in organs: for g in organs[k]: g.visible = v

## 外の地面に散った履帯の残骸も、中にいる間は描かない(置き方が決まり直すと見える印が付くので、そのたびに隠す)
func _tidy() -> void: for k in ["loose", "left_wheel_x", "left_beam_x", "left_shoe_h", "left_dirt_x"]: if parts[k].visible: shown.append(parts[k]); parts[k].visible = false
## 核の部屋にいる間は、外で燃えている所の煙を出さない。外へ戻った時に、出し続けていたのと同じ量と高さの煙を置いておく
var dry := false
func _smoulder() -> void:
    for b in burning if dry else []:
        for i in 11: fx.smoke(wat(b[0], b[2]), b[3]); var q: Array = fx.trace.wisps[-1]; var t := 0.16 * i + fmod(T + b[1], 0.16); q[7] = t; q[0] += q[1] * (1.0 - exp(-2.4 * t)) / 2.4; q[1] *= exp(-2.4 * t)
## 見えない部屋は描かない。核の部屋からは縦穴と歯車、縦穴の上からは核の部屋と通路。カメラが切り替わった最初の1コマから効くよう、描く直前に決める
func rooms() -> void:
    var cam := get_viewport().get_camera_3d() if within and is_inside_tree() else null
    if cam == null: return
    var v := to_local(cam.global_position); var deep := v.z > -12.0; var high := v.z < -29.0 and v.y > 13.5
    parts.in_shaft.visible = not deep; parts.in_cap.visible = deep
    for q in gears: q.visible = not deep and not high
    var in_ := v.z > 13.4      # 奥の部屋へ入ったら、手前の大部屋は消す
    parts.in_core.visible = not high and v.z < 20.0; parts.in_keel.visible = not high and v.z < 4.0; var heart_: bool = not high and (in_ or s.gate > 0.004); parts.in_heart.visible = heart_; parts.kcore.visible = heart_ and s.gem > 0.0
    for k in ["in_gateL", "in_gateR"]: parts[k].visible = not high
    for k in organs: for q in organs[k]: q.visible = not high and not in_
## 形のずれが画面の3画素を超えない範囲で、粗い形へ替える(初めの設定は1画素)。絵はほぼ同じで、描く三角が3割から4割減る。この戦いの間だけ
const ROUGH := 3.0; var view: Viewport; var rough_was := 1.0
func _enter_tree() -> void: view = get_viewport(); rough_was = view.mesh_lod_threshold; view.mesh_lod_threshold = ROUGH
# 一時的な付け替えでは保持し、重機が破棄される時に専用の射線用物理空間も解放する。
func _notification(what: int) -> void:
    if what == NOTIFICATION_PREDELETE and arms != null:
        arms.drop_all()

func _exit_tree() -> void:
    if view != null: view.mesh_lod_threshold = rough_was; view = null
    if RenderingServer.frame_pre_draw.is_connected(rooms): RenderingServer.frame_pre_draw.disconnect(rooms)
func setup(rooms_before_ink := false) -> void:
    if not rooms_before_ink and not RenderingServer.frame_pre_draw.is_connected(rooms): RenderingServer.frame_pre_draw.connect(rooms)
    if not Engine.has_meta("mega_me"): Engine.set_meta("mega_me", true); RenderingServer.global_shader_parameter_add("mega_room", RenderingServer.GLOBAL_VAR_TYPE_MAT4, Projection()); RenderingServer.global_shader_parameter_add("mega_me", RenderingServer.GLOBAL_VAR_TYPE_VEC4, Vector4.ZERO); RenderingServer.global_shader_parameter_add("mega_face", RenderingServer.GLOBAL_VAR_TYPE_VEC4, Vector4.ZERO)
    var m := Kit.load_model(); model = m.root; shared = m.shared; parts = m.parts; add_child(model); _bones(); _trim()
    for k: String in parts: if k.begins_with("in_"): for q in [parts[k]] + parts[k].find_children("*", "GeometryInstance3D", true, false): q.lod_bias = 0.5      # 内部の壁は暗く、手前の物に隠れる。6画素まで粗くてよい
    # 外装のうち奥の履帯・側板・甲板は、既存の遠距離用の面へ早めに切り替える。
    # 目・顎と登り口には、奥の外板よりも細かい段階を残す。輪郭も同じ段階を選ぶ。
    for k: String in parts:
        var deck := (k.begins_with("deck1_") and k.contains("__")) or k.begins_with("deck2__") or k.begins_with("deck3__")
        if deck or k.begins_with("hull_") or k in ["track_L1", "track_L2"]:
            if parts[k] is MeshInstance3D: parts[k].lod_bias = 0.42
        elif parts[k] is MeshInstance3D and not k.begins_with("in_"):
            parts[k].lod_bias = 0.72 if k in ["head", "horn", "jaw", "eye", "track_L0"] else 0.55
    for detail in trim: detail.lod_bias = 0.45
    conv = JSON.parse_string(FileAccess.get_file_as_string("res://mega/conv.json"))
    for k in INNER + CRANE + ["in_cap", "in_gear", "in_lung", "in_rods", "in_rotor", "head_x", "eye_x", "horn_x"]: parts[k].position.z -= 490.0 if k in CRANE or k in ["in_gear", "in_lung", "in_rods", "in_rotor"] else 400.0; parts[k].visible = false
    for k in parts: rest[k] = parts[k].transform
    var shoe: MeshInstance3D = parts.shoe
    # 破断する左前だけが独自の形・色を持つ。ほかの5本は親の位置だけが違う。
    var intact := MultiMesh.new()
    intact.transform_format = MultiMesh.TRANSFORM_3D
    intact.mesh = shoe.mesh
    intact.instance_count = 46
    for sd in ["L", "R"]:
        for i in 3:
            var mm := intact
            if sd == "L" and i == 0:
                mm = MultiMesh.new()
                mm.transform_format = MultiMesh.TRANSFORM_3D
                mm.use_colors = true
                mm.mesh = parts.shoe_d.mesh
                mm.instance_count = 46
                for q in 46: mm.set_instance_color(q, Color(1, 1, 1, 1))
            var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.material_override = shared; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
            var k := "%s%d" % [sd, i]
            # 破断時の飛散範囲を常に指定すると、顔のアップでも全ての板が映る判定になる。
            # 色・輪郭・影ともに、その時点の MultiMesh の実際の範囲を使う。
            mi.lod_bias = 0.65 if k == "L0" else 0.42
            parts["track_" + k].add_child(mi); belts[k] = mm; parts["belt_" + k] = mi
    pile = Pile.new(); extra = MultiMesh.new(); extra.transform_format = MultiMesh.TRANSFORM_3D; extra.use_colors = true; extra.mesh = parts.shoe_d.mesh; extra.instance_count = pile.loose.size()
    for i in pile.loose.size(): extra.set_instance_color(i, pile.loose_tone[i])
    var xi := MultiMeshInstance3D.new(); xi.multimesh = extra; xi.material_override = shared; xi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; xi.lod_bias = 0.55; add_child(xi); parts["loose"] = xi; rest["loose"] = Transform3D.IDENTITY; xi.visible = false
    bent = MultiMesh.new(); bent.transform_format = MultiMesh.TRANSFORM_3D; bent.use_colors = true; bent.mesh = parts.shoe_e.mesh; bent.instance_count = Pile.BENT.size(); var bi := MultiMeshInstance3D.new(); bi.multimesh = bent; bi.material_override = shared; bi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; bi.lod_bias = 0.65; parts.track_L0.add_child(bi); parts["bent"] = bi; bi.visible = false
    for k in ["wheel_x", "beam_x", "shoe_h", "dirt_x"]:
        var mine: Array = Pile.LEFT.filter(func(q): return q[0] == k); var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = parts[k].mesh; mm.instance_count = mine.size()
        var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.material_override = shared; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; mi.lod_bias = 0.55; add_child(mi); parts["left_" + k] = mi; rest["left_" + k] = Transform3D.IDENTITY; litter[k] = [mm, mine]; mi.visible = k == "wheel_x"
    for k in ["wheel_x", "beam_x", "shoe_h", "dirt_x", "shoe_e"]: parts[k].visible = false
    _litter(0.0)
    _belt_make(model)
    for i in 15: small_live.append(i != 1)      # 1番(第2甲板)は無い
    parts.shoe_d.visible = false; parts.hole_rim.visible = false; parts.deck1_torn.visible = false
    for k in ["cowl_L", "cowl_R", "mt_L1", "mt_L1_b", "horn", "crown", "mill", "strut", "gate", "pod_L0", "shutter", "head", "eye", "jaw", "mt_L0", "mt_L0_b", "track_L0", "crane_hook", "crane_tray", "crane_jib", "deck1_break", "arm", "boom", "gun", "gun_b", "stack", "bridge", "bw_F", "in_shaft", "in_keel", "in_cap", "in_gear", "in_core", "kcore", "in_heart", "in_gateL", "in_gateR", "in_lung", "in_rods", "in_rotor", "jcap_L", "jcap_R", "jsock_L", "jsock_R", "jaw_xl", "jaw_xr"]: own(k)
    for k in CRANE: own(k)
    for i in 15: if i != 1: own("sg_%d" % i)
    for k in ["head", "jaw", "horn", "crown", "mill", "jcap_L", "jcap_R", "jsock_L", "jsock_R", "jaw_xl", "jaw_xr"]: mats[k].set_shader_parameter("wear", 0.5)      # 顔は表情が読めるよう、傷みを控えめに
    for k in parts: if k.begins_with("bw_"): own(k)
    # 履帯を回す大歯車。隣どうしがかみ合う
    for i in 6: var g := MeshInstance3D.new(); g.mesh = parts.in_gear.mesh; g.lod_bias = parts.in_gear.lod_bias; g.material_override = mats.in_gear; g.visible = false; g.set_meta("no_sun", true); parts.in_gear.get_parent().add_child(g); gears.append(g)
    # 核の部屋で動く臓器: 息をする肺、脈打つ筋肉、回る羽根
    for k in conv.organ:
        organs[k] = []
        for p in conv.organ[k]:
            var g := MeshInstance3D.new(); g.mesh = parts[k].mesh; g.lod_bias = parts[k].lod_bias; g.material_override = mats[k]; g.visible = false; g.set_meta("no_sun", true); parts.in_core.get_parent().add_child(g); g.position = Vector3(p[0], p[1], p[2]); organs[k].append(g)
    for k in ["in_shaft", "in_keel", "in_core", "in_heart", "in_gear"]: mats[k].set_shader_parameter("baked", 1.0)
    for k in ["in_shaft", "in_keel", "in_core", "in_heart"]: mats[k].render_priority = 1      # 壁と床は画面いっぱいで塗りも重い。必ずいちばん後に描いて、手前の相手とセラに隠れる所を塗らずに済ませる
    for k in LIT + CRANE:
        for q in [["haze_color", Color("#171e23")], ["haze_range", Vector2(9, 46)], ["haze_max", 0.55], ["dim", 0.66]]: mats[k].set_shader_parameter(q[0], q[1])
    for k in ["head", "jaw", "eye", "horn", "crown", "mill", "arm", "boom", "jcap_L", "jcap_R", "jsock_L", "jsock_R", "jaw_xl", "jaw_xr"]: mats[k].set_shader_parameter("solid", 1.0)
    lamps()
    mats.kcore.set_shader_parameter("core", 1.0); parts.kcore.set_meta("sera_outline_occluder_only", true)
    for k in mats: if not k in LIT + CRANE: mats[k].set_shader_parameter("dust", 1.0)
    shared.set_shader_parameter("dust", 1.0)
    # 油圧とつり綱
    for x in [-2.0, 2.0]:
        link("u_sleeve", func(): return at("slew", Vector3(x, 2.0, 3.6)), func(): return at("boom", Vector3(x * 0.95, -1.2, 9.0)), 0.55, 0.62)
        link("u_rod", func(): return at("slew", Vector3(x, 2.0, 3.6)), func(): return at("boom", Vector3(x * 0.95, -1.2, 9.0)), 0.34, 1.0)
        link("u_sleeve", func(): return at("boom", Vector3(x * 0.6, 2.2, 9.5)), func(): return at("arm", Vector3(x * 0.6, 1.9, 3.4)), 0.42, 0.6)
        link("u_rod", func(): return at("boom", Vector3(x * 0.6, 2.2, 9.5)), func(): return at("arm", Vector3(x * 0.6, 1.9, 3.4)), 0.26, 1.0)
        link("u_sleeve", func(): return Vector3(x * 2.6, 24.5, -14.0), func(): return at("bed", Vector3(x * 2.6, 0.2, 21.0)), 0.6, 0.7)
        link("u_rod", func(): return Vector3(x * 2.6, 24.5, -14.0), func(): return at("bed", Vector3(x * 2.6, 0.2, 21.0)), 0.38, 1.0)
    for x in [-3.52, 3.52]:      # あごを動かす油圧。頬とあごの横をつなぎ、開け閉めに合わせて伸び縮みする
        link("u_sleeve", func(): return at("head", Vector3(x, 0.62, 5.45)) if not jb[signf(x)] else dangle(signf(x)), func(): return at("jaw", Vector3(x, -0.62, 3.85)), 0.33, 0.62)
        link("u_rod", func(): return at("head", Vector3(x, 0.62, 5.45)) if not jb[signf(x)] else dangle(signf(x)), func(): return at("jaw", Vector3(x, -0.62, 3.85)), 0.20, 1.0)
    link("u_cable", func(): return at("crane_jib", Vector3(0, -0.5, -9.0)), func(): return at("crane_hook", Vector3(0, 5.0, 0)), 0.09, 1.0)
    link("u_cable", func(): return at("crane_jib", Vector3(0, -0.5, 9.0)), func(): return at("crane_tray", Vector3(0, 5.55, 0)), 0.09, 1.0)
    link("u_cable", func(): return at("hc_in", Vector3(0, -0.8, 0.5)), func(): return at("hc_hook", Vector3(-0.6, 1.6, 0)), 0.13, 1.0)
    for k in ["shelf", "crane_tray"]: pass
    for q in [["head", 40], ["jaw", 72], ["horn", 8], ["arm", 20]]: sup[q[0]] = _support(parts[q[0]].mesh, q[1])
    for k in ["head", "horn"]: sup_x[k] = _support(parts[k + "_x"].mesh, 24)
    arms = Arms.new(); arms.setup(self); apply(0.0); glue()
    # 第1甲板の頭戦でだけ遠景になる部分。足場・砲台と顔の細かさは切り替えない。
    for k: String in parts:
        if (k.begins_with("hull_") or k.begins_with("track_") or k.begins_with("belt_")
                or k.begins_with("deck3__") or k in ["arm", "boom", "bed", "conv_belt", "loose", "bent"]):
            var part := parts[k] as GeometryInstance3D
            if part != null: _deck_background[part] = part.lod_bias

var _deck_background := {}
var _deck_focused := false
func deck_focus(enabled: bool) -> void:
    if _deck_focused == enabled: return
    _deck_focused = enabled
    for part: GeometryInstance3D in _deck_background:
        part.lod_bias = float(_deck_background[part]) * (0.42 if enabled else 1.0)

func own(k: String) -> void:
    if mats.has(k): return
    var m := Kit.material("CORE" if k == "kcore" else ("ROOM" if k in LIT + CRANE else "OUT")); mats[k] = m
    parts[k].material_override = m
    for c in parts[k].get_children(): if c.has_meta("cell"): c.material_override = m

func link(tpl: String, a: Callable, b: Callable, r: float, frac: float) -> void:
    var mi := MeshInstance3D.new(); mi.mesh = parts[tpl].mesh; mi.material_override = shared; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    model.add_child(mi); links.append([mi, a, b, r, frac])

## 部品の中の点を、機体の座標で返す
func at(k: String, p := Vector3.ZERO) -> Vector3:
    var n: Node3D = parts[k]; var x := Transform3D.IDENTITY
    while n != null and n != model:
        x = n.transform * x; n = n.get_parent() as Node3D
    return x * p
func xf(k: String) -> Transform3D:
    var n: Node3D = parts[k]; var x := Transform3D.IDENTITY
    while n != null and n != model: x = n.transform * x; n = n.get_parent() as Node3D
    return x
## 機体の座標を、場面の座標へ
func W(p: Vector3) -> Vector3: return transform * p
func wat(k: String, p := Vector3.ZERO) -> Vector3: return transform * at(k, p)

func tw(key: String, to, sec: float, ease_ := "io", delay := 0.0) -> void:
    tweens = tweens.filter(func(q): return q.k != key or delay > 0.0)
    tweens.append({"k": key, "a": null, "b": to, "t": -delay, "d": maxf(sec, 0.001), "e": ease_})

func flash(k: String) -> void: flashes[k] = 0.09
## 倒れて動かなくなった頭。目の明かりだけがついている
var limp := false
var lost := 0.0      # 目の明かりが消えた割合
func _dying() -> void:
    if lost <= 0.0: return
    _lamp("power", 1.0 - lost)
## 目のライト。ガーディアンの胸と同じ作りで、ガラスの奥を視線に合わせて計算する(eye.gdshader)。形は model/face.py の eyes() と同じ寸法
var lamp_m: Array = []; var lamp_n: Array = []; var lamp_dead := false
func lamps() -> void:
    var o := Vector3(0.74, 0.38, 8.10); var e := Vector3(3.22, 1.20, 6.16); var u := (e - o).normalized(); var n := u.cross(Vector3.UP).normalized(); if n.z < 0.0: n = -n
    n = (n + Vector3(0, -0.10, 0)).normalized(); u = (u - n * n.dot(u)).normalized(); var v := n.cross(u); var l := (e - o).length(); var ed := PackedVector3Array()
    var P := [Vector2(-0.05, 0.0), Vector2(l * 0.97, -0.06), Vector2(l * 1.03, 0.40), Vector2(l * 0.93, 0.80), Vector2(0.05, 0.56)]
    for i in 5: var a: Vector2 = P[i]; var d: Vector2 = P[(i + 1) % 5] - a; var m := Vector2(d.y, -d.x).normalized(); m *= signf(m.dot(a - Vector2(1.6, 0.35))); ed.append(Vector3(m.x, m.y, m.dot(a)))
    for sx in [1.0, -1.0]:
        var f := Vector3(sx, 1, 1); var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); var h := SurfaceTool.new(); h.begin(Mesh.PRIMITIVE_TRIANGLES)
        for i in range(1, 4):
            for j in [0, i, i + 1]: st.set_normal(n * f); st.set_tangent(Plane(u * f, sx)); st.set_uv(P[j]); st.add_vertex((o + u * P[j].x + v * P[j].y + n * 0.05) * f)
        for q in [Vector2(1.08, 0.25), Vector2(2.24, 0.27)]:
            for c in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]: h.set_normal(n * f); h.set_uv(c); h.add_vertex((o + u * q.x + v * q.y) * f)
        for q in [[st, "res://mega/eye.gdshader"], [h, "res://mega/halo.gdshader"]]:
            var mi := MeshInstance3D.new(); mi.mesh = (q[0] as SurfaceTool).commit(); var mt := ShaderMaterial.new(); mt.shader = load(q[1]); mi.material_override = mt; parts.eye.add_child(mi); mi.set_meta("sera_no_view_edges", true); lamp_m.append(mt); lamp_n.append(mi)
            if q[0] == st: mt.set_shader_parameter("edge", ed)
            else: mt.set_shader_parameter("size", 1.15); mt.set_shader_parameter("lift", 1.1); mt.render_priority = 5; mi.custom_aabb = AABB(Vector3(-5, -2, 4), Vector3(10, 5, 8))
func _lamp(q: String, v: float) -> void: for m in lamp_m: m.set_shader_parameter(q, v)
func burn(k: String, v := 1.0) -> void:
    if k == "eye": _lamp("burn", v)
    if mats.has(k): mats[k].set_shader_parameter("burn", v)
func heat(k: String, v: float) -> void:
    if k == "eye": _lamp("heat", v)
    if mats.has(k): mats[k].set_shader_parameter("heat", v)

func look_yaw_pitch(k: String, to: Vector3, up_off: float) -> Vector2:
    var o: Vector3 = rest[k].origin + Vector3.UP * up_off
    var d := to - o
    return Vector2(rad_to_deg(atan2(d.x, d.z)), -rad_to_deg(atan2(d.y, Vector2(d.x, d.z).length())))

func advance(dt: float) -> void:
    T += dt; rig.step(dt); _heel(dt)
    if rig.on: s.neck = polar(rig.p); if s.neck.x < -90.0: s.neck.x += 360.0
    if wrecked: var z := 1.0 if sin(T * 2.3) + sin(T * 5.9) + sin(T * 0.7) < 1.9 else (0.25 if fmod(T, 0.11) < 0.06 else 0.9); _lamp("power", z)
    advance_z += drive * dt
    for q in tweens:
        q.t += dt
        if q.t < 0.0: continue
        if q.a == null: q.a = s[q.k]
        var f := clampf(q.t / q.d, 0.0, 1.0)
        match q.e:
            "io": f = smoothstep(0.0, 1.0, f)
            "in": f = f * f
            "in3": f = f * f * f
            "out": f = 1.0 - (1.0 - f) * (1.0 - f)
            "bounce": f = 1.0 - absf(cos(f * PI * 1.5)) * (1.0 - f) if f > 0.33 else (f / 0.33) * (f / 0.33)
        s[q.k] = lerp(q.a, q.b, f)
    tweens = tweens.filter(func(q): return q.t < q.d)
    for k in flashes.keys():
        flashes[k] -= dt
        mats[k].set_shader_parameter("flash", (0.14 if k == "head" else 0.38) if flashes[k] > 0.0 else 0.0)
        if flashes[k] <= 0.0: flashes.erase(k)
    s.shake = maxf(0.0, s.shake - dt * 1.7); jar = minf(s.shake, jar + dt * 18.0)
    _torn(dt)
    for k in fall:
        var q: Dictionary = fall[k]
        # 落ち切った部品も破壊済みの印として残す。非表示中は最終姿勢を再設定しない。
        if q.t > q.d * 3.0 and q.off != Vector3.ZERO and not parts[k].visible: continue
        q.t += dt; var f := clampf(q.t / q.d, 0.0, 1.0); f = f * f * f if q.get("hard", false) else (1.0 - absf(cos(f * PI * 1.5)) * (1.0 - f) if f > 0.33 else (f / 0.33) * (f / 0.33))
        parts[k].transform = Transform3D(Basis.from_euler(q.rot * f) * rest[k].basis, rest[k].origin + q.off * minf(q.t / q.d, 3.0) * minf(q.t / q.d, 3.0))
        if q.off != Vector3.ZERO and q.t > q.d * 3.0: parts[k].visible = false
    for k in toppled.keys():
        var q: Dictionary = toppled[k]; q.t += dt; q.w += 3.4 * sin(q.a + 0.12) * dt; q.a += q.w * dt; var r := Basis(q.ax, q.a); parts[k].transform = Transform3D(r * rest[k].basis, q.piv + r * (rest[k].origin - q.piv))
        var foot: Vector3 = parts[k].transform * q.c; var tip: Vector3 = parts[k].transform * q.e
        if q.a > 1.30 or q.t > 0.12 and not arms.touch(foot, tip, q.r, [k, "deck_top", "hull_up", "slew", "boom", "arm", "head", "jaw", "eye", "horn", "radar"] + flung.keys()).is_empty():
            parts[k].visible = false; toppled.erase(k)
            for f in [0.15, 0.5, 0.85]: fx.explode(W(foot.lerp(tip, f)), 1.5); fx.shards(W(foot.lerp(tip, f)), 16, 0.9, 9.0)
            fx.dust(W(foot.lerp(tip, 0.6)), 3.4, 14); if snd.is_valid(): snd.call("slam", 0.8)
    for k in flung.keys():
        var q: Dictionary = flung[k]; q.t += dt; q.v.y -= 17.0 * dt; q.p += q.v * dt; q.b = Basis((q.w as Vector3).normalized(), q.w.length() * dt) * q.b; parts[k].transform = Transform3D(q.b, q.p - q.b * q.c)
        if q.t > 0.14 and parts[k].visible:      # 機体のどこかに落ちたら、そこで砕ける
            var e: Vector3 = q.b * q.ax; var on_: Array = arms.touch(q.p - e, q.p + e, q.r, [k, "slew", "boom", "arm"] + flung.keys()); var by: bool = on_.has("jaw") or on_.has("head")      # 頭に押し潰されたら、すぐ砕ける
            if q.get("push", 0.0) > 0.30 or by or q.t > 0.35 and not on_.is_empty(): parts[k].visible = false; fx.explode(W(q.p), 1.6); fx.dust(W(q.p), 2.6, 14); fx.shards(W(q.p), 30, 0.8, 9.0); if snd.is_valid(): snd.call("slam", 0.6)
        if xf(k).origin.y < -6.0 or q.t > 4.0: parts[k].visible = false; flung.erase(k)
    if room_was != global_transform: room_was = global_transform; RenderingServer.global_shader_parameter_set("mega_room", Projection(room_was.affine_inverse()))      # 画面の座標 → 重機の座標
    if within:
        var l: Vector3 = to_global(VALVE); var h: Vector3 = to_global(rest.kcore.origin); if lamp_was != [l, h, s.lamp]: lamp_was = [l, h, s.lamp]; _core_light(l, h)      # 同じ値でも入れ直すと、18の材質が毎コマ画像側へ送り直しになる
        gem_yaw += maxf(0.0, T - gem_t) * 0.5 * s.gem_spin; gem_t = T
        if s.gem < 1.5: parts.kcore.transform = rest.kcore * Transform3D(Basis(Vector3.UP, gem_yaw).scaled(Vector3.ONE * (1.0 + 0.03 * sin(T * 3.0))), Vector3(0, 0.10 * sin(T * 1.3), 0))
        for sd in [["in_gateL", 1.0], ["in_gateR", -1.0]]: parts[sd[0]].transform = rest[sd[0]] * Transform3D(Basis.IDENTITY, Vector3(sd[1] * 2.05 * s.gate, 0, 0))
        var bt := fmod(T, 1.6); var beat := maxf(exp(-bt * 5.0), 0.7 * exp(-absf(bt - 0.34) * 7.0)) * clampf(s.lamp / 40.0, 0.0, 1.0); for k in ["in_core", "in_heart"]: mats[k].set_shader_parameter("beat", beat)      # 鼓動は、どくん、どくんと2つ打ち
        for i in organs.in_lung.size(): var g: Node3D = organs.in_lung[i]; g.scale.y = 1.0 + 0.055 * sin(T * 1.15 + 0.5 * (i / 2)); g.position.y = conv.organ.in_lung[i][1]
        for i in organs.in_rods.size(): organs.in_rods[i].position.y = conv.organ.in_rods[i][1] - 0.42 + 0.42 * sin(T * 1.96 + PI * i)
        for i in organs.in_rotor.size(): organs.in_rotor[i].rotation.x = T * (2.2 if i % 2 == 0 else -2.2)
        for i in 6: var o := i % 3; gears[i].transform = Transform3D(Basis(Vector3.RIGHT, (T * 0.9 if o % 2 == 0 else -T * 0.9 + PI / 16.0)), Vector3(-4.75 if i < 3 else 4.75, 7.1, -27.68 + 5.78 * o)).scaled_local(Vector3.ONE * 0.89)
    dry = within and not parts.bed.visible      # 縦穴を抜けて荷台が隠れたら、外の煙はもう見えない
    for b in burning if not dry else []:
        if fmod(T + b[1], 0.16) < dt: fx.smoke(wat(b[0], b[2]), b[3])
    # 生きている小砲台は、向ける範囲でセラを追う(撃つ時は arms の側で狙いを決める)
    var me: Vector3 = transform.affine_inverse() * aim_at; rest_n = rest_n + 1 if within else 0
    for i in 15 if rest_n % 12 == 0 else 0:      # 中からは見えないので、狙いだけを時々直す
        if i == 1: continue
        var k := "sg_%d" % i
        if i == 10 and parts.crane_tray.position.y < 17.0 and dead.has("pod_L0"): arms.aim(k, Vector2(80, 6)); continue      # 皿が下りてくる所を空ける
        var far: float = rest[k].origin.distance_to(me)      # 懐へ入られたら、もう追えない
        if small_live[i] and not hand.has(k) and far < 34.0 and far > 4.6: arms.aim(k, arms.direct(k, me))
    arms.advance(dt)
    apply(dt); arms.sync()

## 首の重さで、巨体がわずかに傾く。大きく動いて止まると、サスペンションで揺り返す
var heel := Vector2.ZERO; var heel_v := Vector2.ZERO
func _heel(dt: float) -> void:
    if within: heel = Vector2.ZERO; heel_v = Vector2.ZERO; return
    var p := at("head"); var to := Vector2(clampf(p.x / 27.0, -1.0, 1.0) * 0.55, clampf((p.z - 37.0) / 60.0, -1.0, 0.2) * 0.26); var w := TAU * 0.52
    if rig.on: to += Vector2(clampf(rig.acc.x * -0.0035, -0.25, 0.25), clampf(rig.acc.z * -0.002, -0.14, 0.14))
    heel_v = (heel_v + (to - heel) * w * w * dt) / (1.0 + 2.0 * 0.30 * w * dt + w * w * dt * dt); heel += heel_v * dt
func apply(_dt: float) -> void:
    var t: float = s.tilt
    var j: float = jar * 0.25
    var bob := sin(T * 7.0) * 0.03 * minf(drive, 1.0)
    var here := Transform3D(Basis.from_euler(Vector3(deg_to_rad(1.25 * t + heel.y), 0, deg_to_rad(-1.35 * t - heel.x))), Vector3(0, bob + sin(T * 47.0) * j, advance_z + sin(T * 39.0) * j * 0.6))
    if transform != here: transform = here      # 同じ値でも入れ直すと、数百の部品の置き方が全部計算し直しになる
    var phase := advance_z + ground_travel
    if belt_was != phase:                 # 止まっている間は履帯を計算し直さない
        belt_was = phase
        var intact: MultiMesh = belts.R0
        Kit.roll_treads(phase, intact, belts.L0 if s.snap <= 0.0 else null)
        _belt_revision += 1
        intact.set_meta(&"mega_belt_revision", _belt_revision)
        if s.snap <= 0.0: belts.L0.set_meta(&"mega_belt_revision", _belt_revision)
    if s.snap > 0.0 and pile_was != [s.snap, s.tilt, advance_z]:
        pile_was = [s.snap, s.tilt, advance_z]; _fallen_belt()
        if within: _tidy()
    # 首: 旋回・距離・高さから2本の腕の角度を解く
    var nk: Vector3 = s.neck
    if s.sway > 0.0 and not rig.on:       # 収まっている間は、首の分だけ左右と上下に動いて目標を追う。首が自分で動く間は、受け取った時の場所にもう入っているので足さない
        nk.x += s.sway * (clampf(rad_to_deg(hy) * 0.05, -2.9, 2.9) + 0.35 * sin(T * 0.7)); nk.z += s.sway * (clampf(-rad_to_deg(hp) * 0.035, -1.5, 0.6) + 0.18 * sin(T * 1.3))
        nk.y = minf(nk.y, sqrt(maxf(36.86 * 36.86 - nk.z * nk.z, 1.0)))
    _neck(nk, _dt); if s.cowl > 0.5 and not within: _fit(nk)
    if within and _dt > 0.0:      # 内部にいる間は、覚えておく物(首・荷台・つり金具)だけを進める。砲塔・クレーン・油圧の置き方は、外へ戻る時に今の値から決まる
        if dead.has("pod_L0") and dead.pod_L0 is float: dead.pod_L0 = minf(float(dead.pod_L0) + _dt, 9.0); _pod_slide(dead.pod_L0)
        _hook(_dt); _press_bed(_dt); _bed(); return
    for sd in [["cowl_L", -1.0], ["cowl_R", 1.0]]: if not flung.has(sd[0]): parts[sd[0]].transform = Transform3D(Basis(Vector3.BACK, deg_to_rad(42.0) * s.cowl * sd[1]), rest[sd[0]].origin)
    _turret("gun", s.gunyaw, s.gunpitch, 0.0); _turret("mt_L1", s.t1yaw, s.t1pitch, s.t1roll); _turret("mt_L0", s.t0yaw, s.t0pitch, 0.0)
    if arms != null:
        for k in ["mt_L2", "mt_R0", "mt_R1", "mt_R2"]: _turret(k, arms.st[k].y, arms.st[k].p, 0.0)
        for i in 15: if i != 1: var k := "sg_%d" % i; var q: Dictionary = arms.st[k]; parts[k].transform.basis = Basis(Vector3.UP, deg_to_rad(q.y)) * Basis(Vector3.RIGHT, deg_to_rad(q.p))
    parts.radar.rotation.y = T * 1.1
    # てんびんクレーン
    var a := deg_to_rad(s.jib)
    parts.crane_jib.transform = Transform3D(Basis(Vector3.RIGHT, a), rest.crane_jib.origin)
    var o: Vector3 = rest.crane_jib.origin
    var sw: float = s.swing * sin(T * 1.75); parts.crane_hook.position = Vector3(o.x, o.y + 9.0 * sin(a) - 8.7, o.z - 9.0 * cos(a) - sw * 1.3); parts.crane_hook.rotation.x = -sw * 0.10
    parts.crane_tray.position = Vector3(o.x, o.y - 9.0 * sin(a) - 10.5, o.z + 9.0 * cos(a) + sw)
    if dead.has("pod_L0") and dead.pod_L0 is float: dead.pod_L0 = minf(float(dead.pod_L0) + _dt, 9.0); _pod_slide(dead.pod_L0)
    _hook(_dt)
    # 荷台・床板・コンベア・第2甲板の門
    _press_bed(_dt); _bed()
    var ba: float = -0.62 * s.brk; var bp := Vector3(14.2, 9.0, 19.4); parts.deck1_break.transform = Transform3D(Basis(Vector3.BACK, ba), bp + Vector3(1.4 * s.brk, -4.0 * s.brk * s.brk, 0) + Basis(Vector3.BACK, ba) * (rest.deck1_break.origin - bp))      # 外側から折れて落ち、履帯に当たって砕ける
    parts.deck1_break.visible = s.brk < 0.30; parts.deck1_torn.visible = s.brk >= 0.30
    parts.gate.transform = Transform3D(Basis(Vector3.UP, deg_to_rad(94.0) * s.bar), rest.gate.origin)      # 支柱の錠が外れると、奥へ開いて船体に寄る
    _belt_turn()
    for q in links:
        var pa: Vector3 = q[1].call(); var pb: Vector3 = q[2].call(); var z := pb - pa; var l := z.length() * float(q[4])
        if q[4] < 1.0:      # 筒の長さは変わらない。伸び縮みするのは棒だけ(棒が筒より長く出る所まで開いた時だけ、筒の段が繰り出す)
            if q.size() < 6: q.append(l)
            l = clampf(q[5], z.length() * 0.5, z.length() * 0.88)
        z = z.normalized()
        var x := z.cross(Vector3.UP if absf(z.y) < 0.98 else Vector3.RIGHT).normalized()
        q[0].transform = Transform3D(Basis(x * q[3], z.cross(x) * q[3], z * l), pa)

var room_was := Transform3D(Basis(), Vector3.INF); var lamp_was := []
func _core_light(l: Vector3, h: Vector3) -> void: for k in LIT + CRANE: var o: Vector3 = h if k == "in_heart" else l; mats[k].set_shader_parameter("lamp", Vector4(o.x, o.y, o.z, s.lamp))
func _bed() -> void: var pv := Vector3(0, 27.1, -40.2); var br := Basis(Vector3.RIGHT, deg_to_rad(-s.bed)); parts.bed.transform = Transform3D(br, pv + br * (rest.bed.origin - pv))
var rest_n := 0      # 内部にいるコマの数
## コンベアの桟が流れる速さと向き(機体の座標)。上に乗ったセラも、同じ速さで荷台の方へ運ばれる
const CONV_V := 3.0
## 廃品コンベア: 板 BELT_N 枚の輪。行きは S から E、上の軸を回って裏を戻り、下の軸を回って床から出てくる。
## 板はちょうつがいからちょうつがいへ渡すので、端の輪を回っても継ぎ目が切れない。上に乗る自機は battle_late.gd の drift が同じ CONV_V で運ぶ
const BELT_N := 82
var rolls: MultiMesh; var belt_box: Array = []; var belt_buf := PackedFloat32Array(); var belt_x := Vector3.RIGHT; var belt_set := false
func _belt_make(to: Node3D) -> void:
    var a := Vector3(conv.S[0], conv.S[1], conv.S[2]); var e := Vector3(conv.E[0], conv.E[1], conv.E[2]); var l := a.distance_to(e); var d := (e - a) / l
    belt_x = Vector3.UP.cross(d).normalized(); var p := 2.0 * l / (BELT_N - 8); belt_box = [a, d, d.cross(belt_x), l, p, 8.0 * p / TAU]
    cleats = MultiMesh.new(); cleats.transform_format = MultiMesh.TRANSFORM_3D; cleats.use_colors = true; cleats.mesh = parts.cleat.mesh; cleats.instance_count = BELT_N
    rolls = MultiMesh.new(); rolls.transform_format = MultiMesh.TRANSFORM_3D; rolls.mesh = parts.conv_roll.mesh; rolls.instance_count = 2
    # 板ごとに、すり減りの濃さを少し変える。9枚に1枚は、黄色く塗った目印の板。色は板に付いたまま一周する
    belt_buf.resize(BELT_N * 16)
    for i in BELT_N:
        var t := 0.90 + 0.16 * fposmod(sin(i * 12.9898) * 43758.5453, 1.0); var c := Color(t, t, t) if i % 9 != 4 else Color(1.75, 1.22, 0.36)
        belt_buf[i * 16 + 12] = c.r; belt_buf[i * 16 + 13] = c.g; belt_buf[i * 16 + 14] = c.b; belt_buf[i * 16 + 15] = 1.0
    for q in [["conv_belt", cleats], ["conv_rolls", rolls]]:
        var n := MultiMeshInstance3D.new(); n.multimesh = q[1]; n.material_override = shared; n.custom_aabb = AABB(a, Vector3.ZERO).expand(e).grow(2.6); n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; to.add_child(n); parts[q[0]] = n; rest[q[0]] = Transform3D.IDENTITY
    for q in ["conv_belt", "conv_rolls"]: parts[q].set_meta("over", belt_box)
    parts.conv_rolls.set_meta("no_sun", true); parts.conv_roll.visible = false; _belt_turn()
## 輪に沿って s だけ進んだ、ちょうつがいの場所(x=進む向き, y=板の外の向き)
func _belt_at(s: float, l: float, r: float) -> Vector2:
    var h := PI * r
    if s < l: return Vector2(s, 0)
    s -= l
    if s < h: return Vector2(l + r * sin(s / r), r * cos(s / r) - r)
    s -= h
    if s < l: return Vector2(l - s, -2.0 * r)
    s -= l; return Vector2(-r * sin(s / r), -r - r * cos(s / r))
func _belt_turn() -> void:
    var a: Vector3 = belt_box[0]; var d: Vector3 = belt_box[1]; var u: Vector3 = belt_box[2]; var l: float = belt_box[3]; var p: float = belt_box[4]; var r: float = belt_box[5]; var x := belt_x
    var cam := get_viewport().get_camera_3d() if belt_set and is_inside_tree() else null
    if cam != null:      # カメラの後ろにある間は、動かす計算をしない(回った量は時刻から決まるので、見えた時に合う)
        var e := cam.global_transform; if (global_transform * a - e.origin).dot(e.basis.z) > 3.0 and (global_transform * (a + d * l) - e.origin).dot(e.basis.z) > 3.0: return
    var go := fposmod(T * CONV_V, BELT_N * p); var ph := fposmod(go, p); var k := int(go / p); var m := (BELT_N - 8) / 2
    # i は輪の上の場所、板の番号は k だけずれる(板は自分の色を持って回る)。まっすぐな所の板は向きが変わらないので、場所だけを書く
    for i in BELT_N:
        var o := ((i - k + BELT_N) % BELT_N) * 16
        if belt_set and ((i > 0 and i < m - 2) or (i > m + 5 and i < BELT_N - 6)):
            var c := a + d * (ph + i * p) if i < m else a - u * (2.0 * r) + d * (2.0 * l + PI * r - ph - i * p)
            belt_buf[o + 3] = c.x; belt_buf[o + 7] = c.y; belt_buf[o + 11] = c.z
            continue
        var q := _belt_at(ph + i * p, l, r); var f := (_belt_at(fposmod(ph + (i + 1) * p, BELT_N * p), l, r) - q).normalized(); var z := d * f.x + u * f.y; var y := u * f.x - d * f.y; var c := a + d * q.x + u * q.y
        belt_buf[o] = x.x; belt_buf[o + 1] = y.x; belt_buf[o + 2] = z.x; belt_buf[o + 3] = c.x
        belt_buf[o + 4] = x.y; belt_buf[o + 5] = y.y; belt_buf[o + 6] = z.y; belt_buf[o + 7] = c.y
        belt_buf[o + 8] = x.z; belt_buf[o + 9] = y.z; belt_buf[o + 10] = z.z; belt_buf[o + 11] = c.z
    belt_set = true; cleats.buffer = belt_buf
    var b := Basis(x, u, d) * Basis(Vector3.RIGHT, go / r)
    rolls.set_instance_transform(0, Transform3D(b, a - u * r)); rolls.set_instance_transform(1, Transform3D(b, a + d * l - u * r))
func conv_dir() -> Vector3: return Vector3(conv.E[0] - conv.S[0], conv.E[1] - conv.S[1], conv.E[2] - conv.S[2]).normalized()
## 伸ばした首の腕は、荷台の前の壁より低くなる。傾いて上がってきた荷台は、腕に押さえつけられて、そこまで下がる(2026-12-29 に腕の仰角ごとに実際の形で測った、当たらない傾きの上限)
var bed_was := 0.0; var bed_said := 0.0
func _press_bed(dt: float) -> void:
    var z: Vector3 = (at("boom", Vector3.BACK) - at("boom")).normalized(); var cap := 99.0; bed_said = maxf(0.0, bed_said - dt)
    if z.z < -0.3 and s.free > 0.5: var d := rad_to_deg(asin(clampf(absf(z.y), 0.0, 1.0))) - 30.0; cap = maxf(0.0, 0.2 + 0.35 * d + 0.026 * d * d) if d > 0.0 else 0.0
    var v: float = s.bed if s.bed <= 0.0 else minf(minf(s.bed, cap), maxf(bed_was, 0.0) + 12.0 * dt)
    if cap < s.bed and bed_was - v > 0.10 and bed_said <= 0.0 and v > 0.0:
        bed_said = 1.2; s.shake = maxf(s.shake, 0.30); var q := at("boom", Vector3(0, -1.5, 14.0)); if snd.is_valid(): snd.call("slam", 0.6); snd.call("creak", 0.8)
        fx.spark(W(q), transform.basis * Vector3(0, 2.0, -3.0), 16, 9.0); fx.dust(W(q), 1.2, 5)
    s.bed = v; bed_was = v

## 首の頭とあごが、荷台の床・壁を突き抜けないように、当たる分だけ首の値を直す。s.bite は、わざと食い込ませてよい深さ
func _support(m: Mesh, n: int) -> PackedVector3Array:
    m = Kit.hit(m); var v: PackedVector3Array = m.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]; var o := PackedVector3Array()
    for i in n:
        var y := 1.0 - 2.0 * (i + 0.5) / n; var r := sqrt(1.0 - y * y); var d := Vector3(r * cos(i * 2.39996), y, r * sin(i * 2.39996)); var best := -INF; var p := Vector3.ZERO
        for q in v: var e := q.dot(d); if e > best: best = e; p = q
        if not p in o: o.append(p)
    return o
## soft の間は、床や壁に当たった時は3コマほどで受け止め、壁が飛んで支えが急に無くなった時は、押し戻していた分を少しずつ抜く(頭が1コマで止まったり跳んだりしない)
var bump := []      # soft の間に頭が当たった壁と、その場所
var soft := false; var fit_was := Vector3.ZERO; var fit_at := 0.0
func _fit(nk: Vector3) -> void:
    var n0 := nk; nk = _hold(nk)
    if not soft: return
    var d := nk - n0; var w := fit_was * exp(-(T - fit_at) * 6.0); fit_at = T; var more := false
    for i in 3:
        if absf(w[i]) > absf(d[i]) + 0.001 and d[i] * w[i] >= 0.0: d[i] = w[i]; more = true
        elif absf(d[i]) > absf(fit_was[i]) + 0.05: d[i] = lerpf(fit_was[i], d[i], 0.45); more = true
    if more: _neck(n0 + d, 0.0, true)
    fit_was = d
func _hold(nk: Vector3) -> Vector3:
    var bi: Transform3D = parts.bed.transform.affine_inverse()
    for it in 4:
        var lift := 0.0; var side := 0.0; var back := 0.0; var ra := maxf(nk.y + 7.0, 9.0)
        for k in sup:
            if not parts[k].visible: continue
            var x: Transform3D = bi * xf(k)
            for v in sup[k]:
                var p: Vector3 = x * v
                if p.z < -1.2 or p.z > 29.2 or absf(p.x) > 17.0 or p.y > 7.4: continue
                var wall := 12.35 + clampf((p.y - 1.6) / 4.6, 0.0, 1.0) * 1.7      # 壁は上ほど外へ開いている
                if s.wild < 0.5 and absf(p.x) > wall and absf(p.x) - wall < 3.2: var w := "bw_%s%d" % ["L" if p.x > 0.0 else "R", clampi(int((p.z + 1.8) / 10.6), 0, 2)]; if parts[w].visible and not flung.has(w) and not fall.has(w): bump = [w, parts.bed.transform * p]; side = maxf(side, absf(p.x) - wall) if p.x > 0.0 else minf(side, wall - absf(p.x))
                if absf(p.x) < 13.4: lift = maxf(lift, 1.6 - s.bite - p.y)
                if p.z > 28.8 and p.x < 8.2 and p.y < 5.6 and k != "arm": back = maxf(back, p.z - 28.8)
        if lift < 0.01 and absf(side) < 0.01 and back < 0.01: break
        nk.z += lift * 1.02; nk.x += rad_to_deg(side / ra); nk.y += back; _neck(nk, 0.0, true)
    return nk

## 首: 旋回・距離・高さから、2本の腕と頭とあごの向きを解く
func _neck(nk: Vector3, _dt: float, fix := false) -> void:
    var d := clampf(Vector2(nk.y, nk.z).length(), 6.0, 36.9)
    var phi := atan2(nk.z, nk.y)
    var al := acos(clampf((400.0 + d * d - 289.0) / (40.0 * d), -1, 1))
    var be := acos(clampf((289.0 + d * d - 400.0) / (34.0 * d), -1, 1))
    var r0 := rig.ring(2.7, 4.2); var r1 := rig.ring(3.9, 5.0, 0.03)      # 止まった時の、根元と肘の揺れ
    parts.slew.transform = Transform3D(Basis(Vector3.UP, deg_to_rad(nk.x + 0.5 * r0)), rest.slew.origin)
    parts.boom.transform = Transform3D(Basis(Vector3.RIGHT, -(phi + al) + deg_to_rad(0.55 * r1)), rest.boom.origin)
    parts.arm.transform = Transform3D(Basis(Vector3.RIGHT, al + be - deg_to_rad(0.9 * r1)), rest.arm.origin)
    # 顔: 首の向きから、曲げられる範囲で目標を見る
    var yaw := deg_to_rad(s.nyaw); var pit := deg_to_rad(s.pitch) + (phi - be)
    if s.watch > 0.0:
        var g: Transform3D = parts.slew.transform * parts.boom.transform * parts.arm.transform; var v: Vector3 = g.basis.inverse() * (transform.affine_inverse() * aim_at - g * rest.head.origin); var w := Vector2(v.x, v.z).length()
        var ty := clampf(atan2(v.x, v.z), -1.15, 1.15); var tp := clampf(-atan2(v.y, w), -0.45, 1.05)
        if fix: pass
        elif _dt > 0.0: hy = lerpf(hy, ty, 1.0 - exp(-3.6 * _dt)); hp = lerpf(hp, tp, 1.0 - exp(-3.6 * _dt))
        else: hy = ty; hp = tp
        yaw = lerpf(yaw, hy + deg_to_rad(s.nyaw), s.watch); pit = lerpf(pit, hp + deg_to_rad(s.pitch), s.watch)
    parts.head.transform = Transform3D(Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pit) * Basis(Vector3.BACK, deg_to_rad(s.nroll)), rest.head.origin)
    if rig.on:      # 顔の向きは、首の通り道と関係なく、左右・上下の角度で決める
        var g: Transform3D = parts.slew.transform * parts.boom.transform * parts.arm.transform; parts.head.transform.basis = Basis(Quaternion(parts.head.transform.basis.orthonormalized()).slerp(Quaternion((g.basis.inverse() * Rig.face(rig.e + Vector3(0, 1.5 * rig.ring(4.4, 5.0, 0.05), 0.5 * rig.ring(3.4, 5.0, 0.05)))).orthonormalized()), clampf(s.free, 0, 1)))
    elif s.free > 0.0:                      # 首を伸ばしている間は、手首で大きく曲げて目標へ顔を向ける
        var g: Transform3D = parts.slew.transform * parts.boom.transform * parts.arm.transform; var z: Vector3 = (transform.affine_inverse() * (aim_at if gaze == null else gaze) - g * rest.head.origin).normalized(); var x := Vector3.UP.cross(z).normalized()
        var to := Quaternion((g.basis.inverse() * Basis(x, z.cross(x), z) * Basis(Vector3.BACK, deg_to_rad(s.roll)) * Basis(Vector3.RIGHT, deg_to_rad(s.pitch))).orthonormalized())
        if not fix: fq = fq.slerp(to, 1.0 - exp(-9.0 * _dt)) if _dt > 0.0 else to
        parts.head.transform.basis = Basis(Quaternion(parts.head.transform.basis.orthonormalized()).slerp(fq, clampf(s.free, 0, 1)))
    var bend: float = parts.head.transform.basis.z.angle_to(Vector3.BACK)      # 手首の曲がる限り
    if bend > 1.33 and not rig.on: parts.head.transform.basis = Basis(Quaternion.IDENTITY.slerp(Quaternion(parts.head.transform.basis.orthonormalized()), 1.33 / bend))
    # 目標が首の後ろへ回った時に、顔が1コマで反対側へ跳ばないよう、手首の回る速さに限りを付ける
    var hq := Quaternion(parts.head.transform.basis.orthonormalized())
    if not fix: hq_was = hq_now; hq_lim = 5.6 * _dt if _dt > 0.0 and hq_on and not rig.on else INF
    var turn := hq_was.angle_to(hq)
    if turn > hq_lim:
        var via := hq.slerp(Quaternion.IDENTITY, 0.6 * smoothstep(0.6, 1.3, turn))      # 大きく回る時は、首の正面の側を通って、腕に当たらずに反対側へ抜ける
        hq = hq_was.slerp(via, minf(1.0, hq_lim / maxf(hq_was.angle_to(via), 0.001))); parts.head.transform.basis = Basis(hq)
    hq_now = hq; hq_on = true
    mill_t += _dt; mill_a = fmod(mill_a + _dt * (1.2 + 0.16 * maxf(0.0, s.jaw - 8.0)) * ((0.15 if fmod(mill_t, 1.7) < 0.5 else 1.5) if wrecked else 1.0) * (0.0 if limp else 1.0), TAU * 60.0); parts.mill.transform = Transform3D(Basis(Vector3.BACK, -0.09 * face if wrecked else 0.0) * Basis(Vector3.RIGHT, mill_a), rest.mill.origin)      # 口の奥の破砕ローラー。口を開くほど速い
    parts.jaw.transform = Transform3D(Basis(Vector3.BACK, deg_to_rad(s.jawroll + 5.0 * s.slump * droop)) * Basis(Vector3.RIGHT, deg_to_rad(s.jaw + 4.5 * rig.ring(5.1, 5.5, 0.10))), rest.jaw.origin + Vector3(-0.3 * droop, -1.0, 0) * s.jawdrop + Vector3(0, -0.22, 0) * s.slump)
    parts.horn.transform = Transform3D(rest.horn.basis * Basis.from_euler(Vector3(deg_to_rad(-7.0 * s.slump), 0, deg_to_rad(-4.0 * face * s.slump + 1.3 * rig.ring(7.3, 6.0, 0.08)))), rest.horn.origin + Vector3(0, -0.16 * s.slump, 0))      # 裂けた装甲も、支えを失ってずり落ちる
    _dying()

## 手首(頭の付け根)を機体の座標 w へ置く首の値
static func polar(w: Vector3) -> Vector3: return Vector3(rad_to_deg(atan2(w.x, w.z - 1.5)), Vector2(w.x, w.z - 1.5).length(), w.y - 30.3)
func _turret(k: String, yaw: float, pitch: float, roll: float) -> void:
    parts[k].transform = Transform3D(Basis.from_euler(Vector3(deg_to_rad(roll * 0.5), deg_to_rad(yaw), deg_to_rad(roll))), rest[k].origin)
    parts[k + "_b"].transform = Transform3D(Basis(Vector3.RIGHT, deg_to_rad(pitch)), rest[k + "_b"].origin)

## 支柱を失った棚が傾き、箱が滑って、開いた側から皿へ入る。箱の下の面は、棚の先と皿の底に必ず触れている
func _pod_slide(t: float) -> void:
    var hinge: Vector3 = rest.shelf.origin; var a := deg_to_rad(24.0) * smoothstep(0.0, 0.26, t) if t < 0.26 else deg_to_rad(24.0); parts.shelf.transform = Transform3D(Basis(Vector3.BACK, -a), hinge)
    var r := Basis(Vector3.BACK, -a); var floor_y: float = parts.crane_tray.position.y + 0.03; var tip: Vector3 = hinge + r * Vector3(2.76, 0.02, 0); var ang := a; var low: Vector3      # low = 箱の下の面の、外側の縁
    var s0 := 1.85 + 1.92; var hit := (hinge.y - floor_y) / sin(deg_to_rad(24.0)); var run: float = s0 + 9.5 * maxf(0.0, t - 0.14) * maxf(0.0, t - 0.14)
    if t < 0.26 or run < hit: low = hinge + r * Vector3(minf(run, hit), 0.05, 0)
    else:
        var x0: float = hinge.x + hit * cos(deg_to_rad(24.0)); var x1: float = parts.crane_tray.position.x + 2.12; var t1 := 0.14 + sqrt(maxf(0.0, (hit - s0) / 9.5)); var f := clampf((t - t1) / 0.40, 0.0, 1.0)
        low = Vector3(lerpf(x0, x1, f), floor_y, lerpf(hinge.z, parts.crane_tray.position.z, f)); ang = atan2(tip.y - low.y, maxf(low.x - tip.x, 0.01)) if low.x - 4.12 * cos(a) < tip.x else 0.0
        var free_ := low.x - 4.12 * cos(ang) - tip.x      # 後ろの縁が棚から外れたら、落ちて平らになる
        if free_ > -0.05 or f >= 1.0: ang = maxf(0.0, asin(clampf((tip.y - floor_y) / 4.12, 0.0, 1.0)) * (1.0 - smoothstep(0.0, 0.5, free_ + 0.05)))
    var q := Basis(Vector3.BACK, -ang); parts.pod_L0.transform = Transform3D(q * Basis(Vector3.UP, PI * 0.5), low + q * Vector3(-1.92, 1.33, 0))

## 大鉤。綱の先の動き(s.hook)から、綱の傾きと、腕の向き・角度・長さを逆に求める。綱はいつも張っていて、腕の先は必ず鉤の真上寄りに来る
var hk_p := Vector3.INF; var hk_v := Vector3.ZERO; var hk_a := Vector3.ZERO
const HC := Vector3(13.6, 23.2, 22.0)
func _hook(dt: float) -> void:
    var e: Vector3 = s.hook
    if dt > 0.0 and hk_p != Vector3.INF:
        var v := (e - hk_p) / dt; hk_a = hk_a.lerp(((v - hk_v) / dt).limit_length(16.0), 1.0 - exp(-5.0 * dt)); hk_v = v
    hk_p = e; var n := (hk_a * Vector3(0.8, 0.3, 0.8) + Vector3.UP * 20.0).normalized()
    var sway := Vector3(sin(T * 1.7) * 0.035, 0, sin(T * 1.3) * 0.045); n = (n + sway).normalized()
    var bs := Basis(Quaternion(Vector3.UP, n)) * Basis(Vector3.UP, deg_to_rad(s.hookyaw)) * Basis(Vector3.BACK, s.hookspin); parts.hc_hook.transform = Transform3D(bs, e)
    var end := e + bs * Vector3(-0.6, 1.6, 0); var top: float = maxf(s.hooktop, end.y + 3.0); var tip := end
    if s.tipw > 0.0:      # 腕の先を決まった所に止めて振る(振り子)
        n = n.lerp((s.hooktip - end).normalized(), s.tipw).normalized(); bs = Basis(Quaternion(Vector3.UP, n)) * Basis(Vector3.UP, deg_to_rad(s.hookyaw)) * Basis(Vector3.BACK, s.hookspin); parts.hc_hook.transform = Transform3D(bs, e); end = e + bs * Vector3(-0.6, 1.6, 0); top = lerpf(top, s.hooktip.y, s.tipw)
    for i in 3:
        tip = end + n * ((top - end.y) / n.y); var d := Vector2(tip.x - HC.x, tip.z - HC.z).length()
        top = clampf(top, HC.y + (sqrt(maxf(0.0, 13.2 * 13.2 - d * d)) if d < 13.2 else -4.0), HC.y + sqrt(maxf(0.0, 22.0 * 22.0 - d * d)))
    var w := tip - HC; var dist := Vector2(w.x, w.z).length(); var l := clampf(w.length(), 13.1, 22.0)
    parts.hc.transform = Transform3D(Basis(Vector3.UP, atan2(w.x, w.z)), rest.hc.origin)
    parts.hc_jib.transform = Transform3D(Basis(Vector3.RIGHT, -atan2(w.y, dist)), rest.hc_jib.origin)
    parts.hc_in.transform = Transform3D(Basis.IDENTITY, Vector3(0, 0, l - 0.5))

## 切れた履帯。前の下で切れ、回り続ける車輪に送り出された分が、折れて、たるんで、下から順に積み重なる(動きは pile.gd の計算結果)
var bent: MultiMesh; var litter := {}; var snap_was := 0.0
var _belt_revision := 0
func _fallen_belt() -> void:
    var inv := transform.affine_inverse() * Transform3D(Basis.IDENTITY, Vector3(0, 0, advance_z)); var to_track: Transform3D = rest.track_L0.affine_inverse(); var t: float = s.snap * Pile.SEC; var fin := smoothstep(Pile.SEC - 0.7, Pile.SEC, t); var bk := 0
    for i in pile.shoes.size():
        var x: Transform3D = pile.pose(i, t) if fin < 1.0 else pile.shoes[i]; var r: float = pile.rel[i]
        if fin > 0.0 and fin < 1.0 and not pile.limp[i]: x = x.interpolate_with(pile.shoes[i], fin)
        var free_ := fin if r < 0.0 else smoothstep(r, r + 0.35, t)      # 車輪に載っている間は機体と一緒に傾き、離れたら地面の側に付く
        var m := to_track * x if free_ <= 0.0 else to_track * (inv * x) if free_ >= 1.0 else (to_track * x).interpolate_with(to_track * (inv * x), free_)
        var c: Color = Color(1, 1, 1, 1).lerp(pile.tone[i], smoothstep(0.2, 1.4, t - maxf(r, 0.0)))
        if i in Pile.BENT:
            var on_ := r >= 0.0 and t > r + 0.12; bent.set_instance_transform(bk, m if on_ else m.scaled_local(Vector3.ZERO)); bent.set_instance_color(bk, c); bk += 1
            if on_: m = m.scaled_local(Vector3.ZERO)
        belts.L0.set_instance_transform(i, m); belts.L0.set_instance_color(i, c)
    parts.bent.visible = true; _litter(t)
    # 破断後は積み上がった位置が変わる時だけ影用の配置を取り直す。
    _belt_revision += 1
    for mm: MultiMesh in [belts.L0, bent, extra]: mm.set_meta(&"mega_belt_revision", _belt_revision)
    for k in litter: litter[k][0].set_meta(&"mega_belt_revision", _belt_revision)
    if t > snap_was and t - snap_was < 0.3 and fx != null:      # ぶつかる音と土けむり、火花、揺れ
        for q in Pile.HITS:
            if q[0] > snap_was and q[0] <= t:
                var p: Vector3 = q[1] + Vector3(0, 0, advance_z); var k: float = q[2]; s.shake = maxf(s.shake, 0.75 * k); fx.shards(p + Vector3.UP * 0.4, int(4 + 7 * k), 0.24, 7.0 + 3.0 * k)
                if p.y < 3.0: fx.dust(p * Vector3(1, 0, 1) + Vector3.UP * 0.1, 1.6 + 2.2 * k, int(8 + 8 * k))
                for e in 3: fx.spark(p + Vector3(randf_range(-3.6, 3.6), 0.3, randf_range(-0.6, 0.6)), Vector3(randf_range(-0.6, 0.6), 0.8, 0.5), int(4 + 6 * k), 8.0 + 5.0 * k)
                if snd.is_valid(): snd.call("slam" if q[0] > 0.3 else "break", 0.35 + 0.6 * k)
    snap_was = t
func _toss(t: float, a: Vector3, b: Transform3D, t0: float, sec: float) -> Transform3D:      # 放物線で飛び、一度はねて止まる
    var u := (t - t0) / sec; var m := b
    if u >= 1.0:
        var h := clampf((t - t0 - sec) / (sec * 0.36), 0.0, 1.0); m.origin.y += 0.55 * sec * 4.0 * h * (1.0 - h) * 0.5; m.basis = Basis(Vector3(0.4, 0.2, 1).normalized(), 0.28 * sin(PI * h) * (1.0 - h)) * m.basis; return m
    u = clampf(u, 0.0, 1.0); m.origin = a.lerp(b.origin, u); m.origin.y += 4.9 * sec * sec * 1.15 * u * (1.0 - u); m.basis = Basis(Vector3(1, 0.4, 0.25).normalized(), -6.5 * sec * (1.0 - u)) * m.basis; return m
func _litter(t: float) -> void:
    var go := Transform3D(Basis.IDENTITY, Vector3(0, 0, advance_z)); parts.loose.visible = t > 0.02
    for i in pile.loose.size(): extra.set_instance_transform(i, go * _toss(t, Vector3(15.0 + 1.0 * (i % 6), 1.0 + 0.7 * (i % 4), 39.5 + 0.6 * (i % 3)), pile.loose[i], 0.04 + 0.22 * (i % 5), 0.75 + 0.09 * (i % 4)))
    for k in litter:
        parts["left_" + k].visible = t > 0.02 or k == "wheel_x"
        for i in litter[k][1].size():
            var q: Array = litter[k][1][i]; var e := Transform3D(Basis.from_euler(q[2] * PI / 180.0).scaled_local(Vector3.ONE * float(q[3])), q[1])
            if k == "dirt_x": var g := smoothstep(q[5], q[5] + q[6], t); e = e.scaled_local(Vector3(0.7 + 0.3 * g, maxf(0.001, g), 0.7 + 0.3 * g))
            elif t < q[5]: e = Transform3D(Basis.IDENTITY, q[4]) if k == "wheel_x" else e.scaled_local(Vector3.ZERO)
            else: e = _toss(t, q[4], e, q[5], q[6])
            litter[k][0].set_instance_transform(i, (transform * Transform3D(e.basis, e.origin) if k == "wheel_x" and t < q[5] else go * e))

## 荷台に上がってからは、カメラに映らない部品を描かない(実際に映る部品を数えて決めた)。1=荷台の上の構図 / 2=引きの絵。小さく映る物は残す / 0=全部描く。
## 当たりや首の動きの計算が見ている visible には触れず、描く層だけを外す
const OFF := ["belt_", "track_", "mt_", "hull_", "deck1_f", "deck1_m", "deck1_r__L", "deck1_break", "deck1_torn", "deck2__", "deck3__", "deck_top", "sg_", "sgb__", "pod_", "bent", "shelf", "strut", "gate", "scrap", "dock", "hc", "crane_", "slew", "loose", "left_", "gun", "u_sleeve", "u_rod", "u_cable"]
const WIDE := ["hull_low__L0", "hull_up__L1", "hull_up__R2", "loose", "gun", "sgb__L0", "sgb__R0", "mt_L0", "mt_L2_b", "mt_R0_b", "belt_L2", "crane_", "deck_top", "deck3__", "slew", "hc", "pod_L0", "pod_R1", "pod_arms", "sg_7", "sg_8", "left_wheel_x", "left_beam_x"]
var near_v := 0; var veil := []
## その面に立っている間、どこに立っても画面に1点も映らない部品(甲板の裏や、腹の下の物)。視点は決まっているので、面ごとに数百か所から撮って確かめた一覧。
## 動く部品、壊れて場所が変わる物は入れない。本画面で描かないだけで、影は落とす。形や面の場所を変えたら調べ直す
const NEVER := "cleat drop_0 drop_1 drop_2 drop_3 drop_4 drop_5 drop_6 drop_7 flap_0 flap_1 flap_2 flap_3 flap_4 flap_5 scrap0 scrap1 scrap2 shoe slab_0 slab_1 slab_6 slab_7 slab_8 stack "
const UNSEEN := {
    "conv": "conv_rolls",
    "ground": NEVER + "conv_rolls hull_up__C1 hull_up__C2 slab_2 slab_3 slab_4 slab_5",
    "deck1_f": NEVER + "conv_rolls bridge hull_low__C0 hull_low__C1 hull_up__C0 hull_up__C2 slab_2 slab_3 slab_4 slab_5 track_L0/1",
    "deck1_m": NEVER + "conv_rolls bridge hull_low__C0 hull_low__C1 hull_low__C2 hull_up__C0 hull_up__C1 hull_up__C2 pod_arms slab_2 slab_3 slab_4 slab_5",
    "deck2": NEVER + "conv_rolls bridge bw_F deck1_f__L0 deck2__L0 deck_top hull_low__C0 hull_low__C1 hull_low__C2 hull_low__L0 hull_up__C0 hull_up__C1 hull_up__L0 pod_L1 pod_L2 pod_arms slab_2 slab_3 slab_4 slab_5 track_L0 track_L0/0 track_L0/1 track_L1 track_L1/0 track_L2 head jaw horn arm boom slew cowl_L cowl_R mill radar eye crown gun gun_b",
    "deck3": NEVER + "hull_low__C0 hull_low__C1 hull_low__C2 hull_low__L2 pod_arms track_L2 track_L2/0"}
var gone := []; var gone_at := ""
func unseen(at_: String) -> void:      # at_ は立っている面。映像の間や跳んでいる間は "" を渡して、全部描く
    if at_ == gone_at: return
    gone_at = at_
    for q in gone: if is_instance_valid(q[0]): q[0].layers = q[1]
    gone.clear()
    _whole_seen()
    if not UNSEEN.has(at_) or near_v > 0 or within: return
    for w in (UNSEEN[at_] as String).split(" ", false):
        if w == "eye":
            for lamp in lamp_n:
                if lamp.layers != 0: gone.append([lamp, lamp.layers]); lamp.layers = 0
        var n: Node = parts.get(w.get_slice("/", 0))
        if n != null and w.contains("/"): var l := n.get_children().filter(func(e): return e is MultiMeshInstance3D and not String(e.name).begins_with("sd_")); n = l[int(w.get_slice("/", 1))] if l.size() > int(w.get_slice("/", 1)) else null
        if n is VisualInstance3D and n.layers != 0: gone.append([n, n.layers]); n.layers = 0
    _whole_seen()
func near(v: int) -> void:
    if v == near_v: return
    unseen("")
    near_v = v
    for n in trim: n.visible = v > 0; n.material_override = Kit.real(n.get_parent().material_override)      # 焼けや傾きの見え方は、付いている部品と同じにする
    for q in veil: if is_instance_valid(q[0]): q[0].layers = q[1]
    veil.clear(); _whole_seen()
    if v == 0: return
    for k in parts:
        if k == "gun_b" or not OFF.any(func(p): return k.begins_with(p)) or v == 2 and WIDE.any(func(p): return k.begins_with(p)): continue
        for n in [parts[k]] + parts[k].get_children():      # 子は、同じ部品に付いた小物だけ。別の部品は自分の名前で決まる
            if n is VisualInstance3D and (n == parts[k] or not n in parts.values()): 
                for e in [n] + n.get_children().filter(func(e): return String(e.name).begins_with("sd_")): veil.append([e, e.layers]); e.layers = 0      # sd_ は影の写し
## 反対側と、もう通り過ぎた区画を描かない
func zone(show: Dictionary) -> void:
    hidden_side = not show.get("R", true)
    for k in parts:
        var n: Node3D = parts[k]
        var side := ""
        if k.contains("__R") or k.begins_with("track_R") or k.begins_with("mt_R") or k.begins_with("pod_R") or k.begins_with("bw_R") or k == "deck1_break_R" or k == "cowl_R_": side = "R"
        elif k.begins_with("sg_") and rest[k].origin.x < -9.0: side = "R"
        elif k.contains("__L") or k.begins_with("track_L"): side = "L"
        if side == "R": n.visible = show.get("R", true)
