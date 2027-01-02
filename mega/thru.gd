extends RefCounted
## カメラとセラの間に入った部品だけを、網目で抜ける塗りに替える見張り。
## 点を捨てる命令(discard)のある塗りは、スマホでは裏に隠れた面まで全部塗る。ふだんは命令の無い版(FULL)で描き、mega.gdshader の fragment の始めと同じ範囲に入った部品だけ、元の版の写しに替える。
## 範囲の形: 画面の高さ0.3mより上で、 カメラから3.4m / カメラとセラを結ぶ線(0.88まで)のまわり 1.5×(1+0.75t) / カメラと顔を結ぶ線(0.92まで)のまわり 1.3×(1.6+2.8u)。箱で見るので、広めに替わる
const Kit = preload("res://mega/mega_kit.gd")
const KEEP := ["mt_L1", "shutter"]      # 吹き付けの文字がある部品。文字の外を捨てるので、いつも元の版
const SAME := ["haze_color", "haze_range", "haze_max", "burn", "heat", "flash", "wear", "power", "solid", "lamp", "dim", "beat", "alert", "baked", "dust", "neutral", "core", "relief"]
const SLACK := 0.35      # 部品は3コマに分けて見て回るので、その間に動く分
var list: Array = []; var twin := {}; var turn := 0; var next := 0; var on := {}; var belts: Array = []      # belts: 上に乗るベルト。乗っている間と越えた後は抜かない(抜くと、板の裏と戻りの板が黒く見える)。下をくぐる間だけ抜く
var watched_roots := []
var pending := false

## 火花・UI・輪郭用の写しの増減では集め直さない。材質が後で付く部品も拾う。
func _added(node: Node) -> void:
    if pending or not (node is MeshInstance3D or node is MultiMeshInstance3D) or String(node.name).begins_with("sd_"):
        return
    for root in watched_roots:
        if is_instance_valid(root) and root.is_ancestor_of(node):
            pending = true
            return

## 見張る部品を集め直す。まとめ描き(MultiMesh)と同じ材質を使う物は、まとめ描きの方を、いつも抜ける写しにする
func gather(roots: Array) -> void:
    list.clear(); belts.clear(); var many := []
    var watched := {}
    for r in roots:
        if r == null or not is_instance_valid(r): continue
        for q in r.find_children("*", "GeometryInstance3D", true, false):
            if String(q.name).begins_with("sd_") or not Kit.mine(q.material_override): continue
            var m: ShaderMaterial = Kit.real(q.material_override)
            if q is MultiMeshInstance3D: many.append(q); continue
            if q is MeshInstance3D and q.mesh != null and not String(q.name) in KEEP:
                if not watched.has(m):
                    watched[m] = full(m)
                if watched[m]:
                    list.append(q)
    for q in many:
        var m: ShaderMaterial = Kit.real(q.material_override)
        if watched.get(m, false) and not q.has_meta("over"):
            var masked := other(m)
            if q.material_override != masked: q.material_override = masked
            on[q] = true
        if q.has_meta("over"): belts.append(q)
## 抜かない版に替える。替えられない材質(核、作業ロボ、傷跡)は false
static func full(m: ShaderMaterial) -> bool:
    for k in ["OUT", "ROOM", "GUARD"]:
        if m.shader == Kit.shade(k + Kit.FULL): return true
        if m.shader == Kit.shade(k):
            if float(m.get_shader_parameter("solid") if m.get_shader_parameter("solid") != null else 0.0) > 1.5: return false
            m.shader = Kit.shade(k + Kit.FULL); return true
    return false
func other(m: ShaderMaterial) -> ShaderMaterial:
    if not twin.has(m): var q := Kit.copy(m); q.set_meta("real", weakref(m)); twin[m] = q
    return twin[m]
## カメラ更新後に隙が終わっても、同じコマで両方を消灯。まだない写しは作成時に引き継ぐ。
func counter_light(m: ShaderMaterial, value: float) -> void:
    m.set_shader_parameter("counter_light", value)
    if twin.has(m):
        twin[m].set_shader_parameter("counter_light", value)
func step(eye: Vector3, me: Vector3, face: Vector3, live: bool, roots: Array) -> void:
    if watched_roots.is_empty():
        var tree: SceneTree = Engine.get_main_loop()
        tree.node_added.connect(_added)
    # ガーディアンの出入りはその場で、同じ機体への追加は従来通り30刻みにまとめる。
    if roots != watched_roots or (pending and turn >= next):
        watched_roots = roots
        pending = false
        next = turn + 30
        gather(roots)
    turn += 1; var r := AABB(eye - Vector3.ONE * 3.9, Vector3.ONE * 7.8).merge(AABB(me - Vector3.ONE * 3.2, Vector3.ONE * 6.4)); if face != Vector3.INF: r = r.merge(AABB(eye.lerp(face, 0.92) - Vector3.ONE * 6.3, Vector3.ONE * 12.6))
    for i in range(turn % 3, list.size(), 3):
        if not is_instance_valid(list[i]):
            pending = true
            continue
        var q: MeshInstance3D = list[i]
        if not q.is_visible_in_tree() or q.mesh == null: continue
        # 破壊前に一枚にまとめた床。分離時は再び元の板で判定する。
        if q.visibility_range_end > 0.0 and q.visibility_range_end <= 0.01: continue
        var hit := false
        if live:
            var box := q.global_transform * q.mesh.get_aabb()
            hit = box.end.y >= 0.3 and box.intersects(r)
        if not hit and not on.has(q): continue
        var m: ShaderMaterial = Kit.real(q.material_override)
        if hit:
            var solid: Variant = m.get_shader_parameter("solid")
            hit = inside(q, eye, me, face if solid == null or float(solid) < 0.5 else Vector3.INF)
        if hit:
            var masked := other(m)
            if q.material_override != masked: q.material_override = masked
            on[q] = true
        elif on.has(q):
            if q.material_override != m: q.material_override = m
            on.erase(q)
    for q in belts:
        if not is_instance_valid(q): continue
        var o: Array = q.get_meta("over"); var v: Vector3 = q.global_transform.affine_inverse() * me - (o[0] as Vector3); var m: ShaderMaterial = Kit.real(q.material_override)
        var under: bool = v.dot(o[2]) < -0.6 and v.dot(o[1]) > -2.0 and v.dot(o[1]) < float(o[3]) + 1.5
        var wanted := other(m) if under else m
        if q.material_override != wanted: q.material_override = wanted
        if under: on[q] = true
        else: on.erase(q)
    var done := {}
    for q in on.keys():
        if not is_instance_valid(q): on.erase(q); continue
        var m: ShaderMaterial = Kit.real(q.material_override)
        if q.material_override == m: if q is MeshInstance3D: on.erase(q)
        elif not done.has(m):
            done[m] = 1; var t: ShaderMaterial = twin[m]
            for k in SAME: var v: Variant = m.get_shader_parameter(k); if v != null and v != t.get_shader_parameter(k): t.set_shader_parameter(k, v)
# カメラ1点とセラ・頭への各9点。部品ごとに最大19個の配列を作らず、判定中だけ同じ領域を使う。
var _centers := PackedVector3Array()
var _radius_sq := PackedFloat64Array()
var _axes := PackedVector3Array()
var _ends := PackedFloat64Array()

func _init() -> void:
    _centers.resize(19)
    _radius_sq.resize(19)
    _axes.resize(19)
    _ends.resize(19)
    _axes[0] = Vector3.ZERO
    _ends[0] = 1.0

func inside(q: MeshInstance3D, eye: Vector3, me: Vector3, face: Vector3) -> bool:
    var gt := q.global_transform
    var iv := gt.affine_inverse()
    var e := iv * eye
    var s := iv.basis.get_scale().x
    var near_radius := (3.4 + SLACK) * s
    _centers[0] = e
    _radius_sq[0] = near_radius * near_radius
    var A := e - Vector3.ONE * near_radius
    var B := e + Vector3.ONE * near_radius
    var count := 1
    for line in 2:
        var target := me if line == 0 else face
        if target == Vector3.INF: continue
        var reach := 0.88 if line == 0 else 0.92
        var start := 1.45 if line == 0 else 2.05
        var growth := 1.0875 if line == 0 else 3.59
        var axis := iv * target - e
        var length := axis.length()
        var half := length / s * reach / 16.0
        var last := reach * axis.length_squared() + SLACK * s * length
        for i in 9:
            var t := i / 8.0 * reach
            var r := start + growth * t
            var radius := (sqrt(r * r + half * half) + SLACK) * s
            var center := e + axis * t
            _centers[count] = center
            _radius_sq[count] = radius * radius
            _axes[count] = axis
            _ends[count] = last
            A = A.min(center - Vector3.ONE * radius)
            B = B.max(center + Vector3.ONE * radius)
            count += 1
    # 足元(画面の高さ0.3m)より下は、塗りの側でも抜かない。傾いた部品でも、箱の中のいちばん高い所で見る
    var rx := gt.basis.x.y; var ry := gt.basis.y.y; var rz := gt.basis.z.y; var oy := 0.3 - gt.origin.y
    var c: PackedFloat32Array = q.mesh.get_meta("cells") if q.mesh.has_meta("cells") else PackedFloat32Array()
    if c.is_empty(): var b: AABB = q.mesh.get_aabb(); c = PackedFloat32Array([b.position.x, b.position.y, b.position.z, b.end.x, b.end.y, b.end.z])
    for i in range(0, c.size(), 6):
        if c[i] > B.x or c[i + 3] < A.x or c[i + 1] > B.y or c[i + 4] < A.y or c[i + 2] > B.z or c[i + 5] < A.z: continue
        var side := maxf(rx * c[i], rx * c[i + 3]) + maxf(rz * c[i + 2], rz * c[i + 5]); if side + maxf(ry * c[i + 1], ry * c[i + 4]) < oy: continue
        var lo := Vector3(c[i], c[i + 1], c[i + 2]); var hi := Vector3(c[i + 3], c[i + 4], c[i + 5]); if ry > 0.9 * s: lo.y = clampf((oy - side) / ry, lo.y, hi.y)
        for k in count:
            var p := _centers[k]
            if p.distance_squared_to(p.clamp(lo, hi)) >= _radius_sq[k]: continue
            var a := _axes[k]
            if minf(a.x * (lo.x - e.x), a.x * (hi.x - e.x)) + minf(a.y * (lo.y - e.y), a.y * (hi.y - e.y)) + minf(a.z * (lo.z - e.z), a.z * (hi.z - e.z)) < _ends[k]: return true      # 線の終わりより奥の箱は、丸くはみ出した分に入っても数えない
    return false
