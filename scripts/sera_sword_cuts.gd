extends Node3D
## 剣の軌跡。片手剣(sword_trail.gd)と同じ三日月の絵・ふくらんだ立体・細かい粒を、同じ順番で出して同じ速さで消す。
## 武器ごとに変えるのは、形・大きさ・色だけ。形は FORMS、刃が通る道は assets/sword_fx/paths.gd（tools/sword_fx/ で作る）。
## 1つの動きに何度も振る武器は、振りごとに1枚の弧を出す。前の弧は、その場で消えていく。
const Trail = preload("res://scripts/sword_trail.gd")
const Paths = preload("res://assets/sword_fx/paths.gd")
const SHADER = preload("res://assets/sword_fx/cut.gdshader")
const HandRules = preload("res://scripts/sera_hand_equipment_rules.gd")
const RENDER_ORDER = preload("res://scripts/render_order_policy.gd")
## 武器ごとの形。wide=帯の幅(絵の1に当たるm。片手剣は約4.0) lens=ふくらみ tail・tip=両端の太さ peak=いちばん太い所(0=振り始め 1=振り終わり)
## color=縁の色。芯は白 face=突きの筋だけ。帯をカメラへ向ける割合
const FORMS := {
    "GREAT": {"wide": 8.6, "lens": 2.2, "tail": 0.80, "tip": 1.0, "peak": 0.62, "color": Color(0.42, 0.74, 1.0)},
    "LONG": {"wide": 6.4, "lens": 1.5, "tail": 0.70, "tip": 0.9, "peak": 0.60, "color": Color(0.42, 0.74, 1.0)},
    "KATANA": {"wide": 4.2, "lens": 0.8, "tail": 0.55, "tip": 0.8, "peak": 0.72, "color": Color(0.82, 0.80, 1.0)},
    "SHEATH": {"wide": 2.6, "lens": 0.9, "tail": 0.8, "tip": 1.0, "peak": 0.55, "color": Color(0.80, 0.76, 1.0)},
    "TWIN": {"wide": 4.0, "lens": 1.0, "tail": 0.6, "tip": 0.8, "peak": 0.55, "color": Color(0.62, 0.95, 1.0)},
    "BLADE": {"wide": 4.6, "lens": 1.2, "tail": 0.55, "tip": 0.85, "peak": 0.6, "color": Color(0.42, 0.74, 1.0)},
    "SABRE": {"wide": 7.0, "lens": 1.7, "tail": 0.6, "tip": 0.85, "peak": 0.6, "color": Color(0.42, 0.74, 1.0)},
    "RAPIER": {"wide": 3.4, "lens": 0.7, "tail": 0.45, "tip": 0.7, "peak": 0.7, "color": Color(0.66, 0.87, 1.0)},
    "THRUST": {"wide": 3.0, "lens": 0.9, "tail": 0.45, "tip": 0.8, "peak": 0.7, "face": 0.8, "color": Color(0.66, 0.87, 1.0)}}
## 片手剣で1〜5枚目へ替わる時刻。5枚目で弧がつながり、この後は片手剣と同じ速さで消える。
const HEAD: Array = Trail.HEAD_TIMES
const LAST := 0.375 # 最後の絵へ替わる時刻
const FINISH := Trail.END_TIME
const CUT_SHORT := 0.12 # 振りの途中で動きが替わった弧を消す時間(秒)
const POINTS := 13
const SLOTS := 8
const TERMS := 8 # 弧を表す式の項の数。cut.gdshader と同じ
const SAMPLES := 25 # 式を合わせる時に、弧から取る点の数
const MAX_SPARKS := 48
## 弧は、刃が本当に通った道の上に出す。道は動かさず、カメラへも向けない。
## 体を回り込む長い振りは、正面を通る所を中心に、この角度の分だけを使う。全部出すと、真後ろのカメラから体を囲む輪に見える。
const MAX_SWEEP := deg_to_rad(150.0)
## 大剣と長剣は、表の道を、実際の刃へ毎コマ寄せる。体の大きい機体や、肩を引き出す機体でも、弧が刃から離れない。
const FOLLOWS := ["GREAT", "LONG"]
const CORE := 0.86 # 刃の根元から先のどこを、弧の芯が通るか(make_paths.py の FORM と同じ)
const FOLLOW_STEP := 0.004 # これより小さいずれ(m)では、弧を組み直さない
const HEAD_AT: Array[float] = [0.02, 0.30, 0.52, 0.78, 0.98] # 1〜5枚目の先が、道のどこまで届くか(make_paths.py の HEAD と同じ)
## 帯を真横から見ると線になって消えるので、弧の中ほどで、面と視線の角度がこれより小さい時だけ、足りない分を道を軸に傾ける。中心線は動かない。
const MIN_VIEW := deg_to_rad(26.0)
static var _worn := {} # 使う分だけに切った弧。動きの名前ごと

var trail: Node3D # 絵・立体・粒の出る所の持ち主
var actor: Node3D
var rig: Node3D
## 絵ごとの形。頂点は、弧の上の場所ではなく [中心線に沿った長さ0〜1, 中心線からの距離, ふくらみ]。弧の上へ置くのは cut.gdshader
var _flat: Array[ArrayMesh] = []
var _lens: Array[ArrayMesh] = []
static var _fit: Array[PackedFloat32Array] = [] # 中心線の点から、式の係数を出す表
var _slots: Array[Dictionary] = []
var _sparks: Array[Dictionary] = []
var _dust := MeshInstance3D.new()
var _key := ""
var _next := 0
var _was := Vector3.ZERO # 前のコマの胸の場所
var _rng := RandomNumberGenerator.new()


func setup(owner_trail: Node3D, wearer: Node3D, body: Node3D) -> void:
    trail = owner_trail
    actor = wearer
    rig = body
    top_level = true
    global_transform = Transform3D.IDENTITY
    set_meta("sera_no_view_edges", true)
    _rng.randomize()
    for i in Trail.WHITE_FRAMES.size():
        _flat.append(_picture(trail.flat_shapes, i))
        _lens.append(_picture(trail.lens_shapes, i))
    var hollow := Shader.new()
    hollow.code = SHADER.code.replace("cull_disabled", "cull_front")
    for i in SLOTS:
        var root := Node3D.new()
        add_child(root)
        var slot := {"root": root, "live": false}
        for part: Array in [["flat", SHADER, RENDER_ORDER.SLASH_SURFACE], ["lens", hollow, RENDER_ORDER.SLASH_VOLUME]]:
            var piece := MeshInstance3D.new()
            var ink := ShaderMaterial.new()
            ink.shader = part[1]
            ink.render_priority = part[2]
            piece.material_override = ink
            piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
            piece.custom_aabb = AABB(Vector3.ONE * -5.0, Vector3.ONE * 10.0)
            root.add_child(piece)
            slot[part[0]] = piece
        root.visible = false
        _slots.append(slot)
    _dust.material_override = trail._make_material(RENDER_ORDER.SLASH_PARTICLES, BaseMaterial3D.CULL_DISABLED, 1.0)
    _dust.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    add_child(_dust)


## 絵を、三日月の中心線に沿った長さと、外向きの距離へ開いた形。読み込みの時に1回だけ作る。
func _picture(shapes: Array[Array], frame: int) -> ArrayMesh:
    var mesh := ArrayMesh.new()
    if frame >= shapes.size() or (shapes[frame][2] as PackedInt32Array).is_empty():
        return mesh
    var spots := PackedVector3Array()
    for p: Vector3 in shapes[frame][3]:
        var at := _open(Vector2(p.x, p.z) / Trail.SIDE_LENGTH + Vector2(0.5, 0.5), 1.0)
        spots.append(Vector3(clampf(at.x, 0.0, 1.0), at.y, p.y))
    var points := PackedVector3Array()
    for n: int in shapes[frame][4]:
        points.append(spots[n])
    var arrays: Array = []
    arrays.resize(Mesh.ARRAY_MAX)
    arrays[Mesh.ARRAY_VERTEX] = points
    arrays[Mesh.ARRAY_TEX_UV] = shapes[frame][1]
    arrays[Mesh.ARRAY_INDEX] = shapes[frame][2]
    mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
    return mesh


## コンボセットの動きのうち、剣で出すもの。溜めや、柄で打つ動きは、弧の表に無いので何も出ない。
static func owns(style: String, key: String) -> bool:
    return style in ["TWIN", "GREAT", "KATANA"] or Paths.CUTS.has(key)


## 今の動き key の f コマ目。lines は get_claw_tip_lines() と同じ、左右の[根元, 先端]の並び。止まっている間は呼ばない。
func track(key: String, f: float, lines: Dictionary) -> void:
    if key != _key:
        release()
        _key = key
        _next = 0
    var cuts := _cuts(key)
    while _next < cuts.size() and f >= float(cuts[_next].head[0]):
        if f < float(cuts[_next].head[4]) + 2.0:
            _launch(cuts[_next], lines)
        _next += 1
    for slot in _slots:
        if slot.live and not slot.loose:
            var head: Array = slot.cut.head
            var step := 0
            while step < 3 and f >= float(head[step + 1]):
                step += 1
            slot.time = lerpf(HEAD[step], HEAD[step + 1], inverse_lerp(head[step], head[step + 1], f)) \
                if f < float(head[4]) else float(HEAD[4]) + (f - float(head[4])) / 60.0
            _place(slot)
            if f < float(head[4]) and _follow(slot, remap(f, head[step], head[step + 1], HEAD_AT[step], HEAD_AT[step + 1]), lines):
                _ink(slot, _lay(slot, slot.eye, slot.over))


## 弧がまだ見えているか。
func busy() -> bool:
    return _slots.any(func(slot: Dictionary) -> bool: return slot.live)


## 動きが替わった。つながった弧はそのまま、途中の弧は短く消える。
func release() -> void:
    _key = ""
    for slot in _slots:
        slot.loose = true


func clear() -> void:
    _key = ""
    _sparks.clear()
    _dust.mesh = null
    for slot in _slots:
        slot.live = false
        slot.root.visible = false


func _launch(cut: Dictionary, lines: Dictionary) -> void:
    var slot: Dictionary = _slots[0]
    for other in _slots:
        if not other.live:
            slot = other
            break
        if other.time > slot.time:
            slot = other
    var form: Dictionary = FORMS[cut.form]
    if cut.form == "GREAT" and str(rig.call("get_equipment_selection", "weapon_r")) in HandRules.LONGSWORDS:
        form = FORMS.LONG # 長剣のノーマルは、両手剣と同じ動き
    slot.form = form
    var size := 1.0
    var points: PackedVector3Array = lines.get(cut.side, PackedVector3Array())
    var tip := int(cut.get("line", 0)) * 2 + 1
    if points.size() > tip:
        size = clampf(points[tip].distance_to(_chest()) / float(cut.reach), 0.7, 1.6)
    slot.merge({"live": true, "loose": false, "cut": cut, "size": size, "time": HEAD[0], "shown": -1, "rest": 0.0, "fade": 1.0}, true)
    var path: PackedVector3Array = cut.spots
    var edge: PackedVector3Array = cut.edges
    _place(slot)
    var camera := get_viewport().get_camera_3d()
    var eye := (slot.root as Node3D).to_local(camera.global_position) if camera != null else Vector3(0.0, 1.0, 6.0)
    var over := 1.0
    if form.has("face"):
        # 突きの筋はまっすぐなので、そのまま置く。カメラが面のどちら側にあるかだけ決める
        var normal := (path[POINTS - 1] - path[0]).cross(edge[POINTS / 2])
        if normal.dot(eye - path[POINTS / 2]) < 0.0:
            over = -1.0
    else:
        edge = _roll(path, edge, eye)
    slot.merge({"path": path.duplicate(), "drawn": path, "edge": edge, "eye": eye, "over": over, "off": Vector3.ZERO}, true)
    _follow(slot, 0.0, lines)
    var bend := _lay(slot, eye, over)
    bend.merge({"tint": form.color, "form": Vector4(form.wide, form.tail, form.tip, form.peak)})
    _ink(slot, bend)


## 刃がまだ通っていない点を、今の刃のずれの分だけ動かす。通った点は、その時の刃の場所に残す。動かした時に true。
func _follow(slot: Dictionary, at: float, lines: Dictionary) -> bool:
    var line := int(slot.cut.get("line", 0)) * 2
    var blade: PackedVector3Array = lines.get(slot.cut.side, PackedVector3Array())
    if slot.cut.form not in FOLLOWS or blade.size() <= line + 1:
        return false
    var core := (slot.root as Node3D).to_local(blade[line].lerp(blade[line + 1], CORE))
    var drawn: PackedVector3Array = slot.drawn
    var near := core - _curve(drawn, at)
    for k in range(-6, 7): # 表の時刻とのわずかなずれは、道の上で一番近い所と比べて除く
        var off := core - _curve(drawn, clampf(at + k * 0.02, 0.0, 1.0))
        if off.length_squared() < near.length_squared():
            near = off
    if near.distance_to(slot.off) < FOLLOW_STEP:
        return false
    slot.off = near
    var path: PackedVector3Array = slot.path
    for i in POINTS:
        if float(i + 1) / (POINTS - 1) >= at: # 刃のすぐ後ろの点も。無いと、刃の所が前の点へ引かれる
            path[i] = drawn[i] + near
    slot.path = path
    return true


func _ink(slot: Dictionary, values: Dictionary) -> void:
    for piece: MeshInstance3D in [slot.flat, slot.lens]:
        for key: String in values:
            (piece.material_override as ShaderMaterial).set_shader_parameter(key, values[key])


## 弧の中心線・外向き・厚みの向きを、それぞれ1本の式(8つの係数)にまとめる。シェーダーは、行列のかけ算だけで弧の上へ置ける。
func _lay(slot: Dictionary, eye: Vector3, over: float) -> Dictionary:
    var form: Dictionary = slot.form
    var table := _table()
    var lines: Array[PackedVector3Array] = [PackedVector3Array(), PackedVector3Array(), PackedVector3Array()]
    for row in lines:
        row.resize(TERMS)
    for n in SAMPLES:
        var s := float(n) / (SAMPLES - 1)
        var at := _curve(slot.path, s)
        var along := (_curve(slot.path, minf(s + 0.02, 1.0)) - _curve(slot.path, maxf(s - 0.02, 0.0))).normalized()
        var across := _curve(slot.edge, s)
        across = (across - along * across.dot(along)).normalized()
        if form.has("face"):
            across = across.lerp((eye - at).cross(along).normalized() * over, form.face).normalized()
        var up := along.cross(across) * float(form.lens)
        var row := table[n]
        for k in TERMS:
            lines[0][k] += at * row[k]
            lines[1][k] += across * row[k]
            lines[2][k] += up * row[k]
    var out := {}
    for i in 3:
        var c := lines[i].duplicate()
        for half in 2:
            var h := half * 4
            out[["line", "side", "rise"][i] + str(half)] = Projection(Vector4(c[h].x, c[h].y, c[h].z, 0.0), Vector4(c[h + 1].x, c[h + 1].y, c[h + 1].z, 0.0),
                Vector4(c[h + 2].x, c[h + 2].y, c[h + 2].z, 0.0), Vector4(c[h + 3].x, c[h + 3].y, c[h + 3].z, 0.0))
    return out


## 式の8つの項(チェビシェフ多項式)。シェーダーの terms と同じ。
static func _terms(s: float) -> PackedFloat64Array:
    var x := s * 2.0 - 1.0
    var t := PackedFloat64Array([1.0, x])
    for k in range(2, TERMS):
        t.append(2.0 * x * t[k - 1] - t[k - 2])
    return t


## 点ごとの、係数への効き方(最小二乗)。最初に1回だけ解く。
static func _table() -> Array[PackedFloat32Array]:
    if not _fit.is_empty():
        return _fit
    var rows: Array[PackedFloat64Array] = []
    for n in SAMPLES:
        rows.append(_terms(float(n) / (SAMPLES - 1)))
    var grid: Array[PackedFloat64Array] = [] # [項どうしの積 | 点ごとの項]
    for i in TERMS:
        var line := PackedFloat64Array()
        for j in TERMS:
            var sum := 0.0
            for row in rows:
                sum += row[i] * row[j]
            line.append(sum)
        for row in rows:
            line.append(row[i])
        grid.append(line)
    for i in TERMS:
        var lead := grid[i][i]
        for c in grid[i].size():
            grid[i][c] /= lead
        for j in TERMS:
            if j != i:
                var share := grid[j][i]
                for c in grid[j].size():
                    grid[j][c] -= grid[i][c] * share
    for n in SAMPLES:
        var row := PackedFloat32Array()
        for k in TERMS:
            row.append(grid[k][TERMS + n])
        _fit.append(row)
    return _fit


static func _curve(list: PackedVector3Array, s: float) -> Vector3:
    var x := clampf(s, 0.0, 1.0) * (POINTS - 1)
    var i := mini(int(x), POINTS - 2)
    return list[i].cubic_interpolate(list[i + 1], list[maxi(i - 1, 0)], list[mini(i + 2, POINTS - 1)], x - i)


## 真横から見る弧だけ、帯を道のまわりに少し傾ける。角度は弧の中で1つなので、ねじれない。
func _roll(path: PackedVector3Array, edge: PackedVector3Array, eye: Vector3) -> PackedVector3Array:
    var mid := POINTS / 2
    var normal := Vector3.ZERO
    for i in range(1, POINTS):
        normal += (path[i] - path[i - 1]).cross(edge[i])
    normal = normal.normalized()
    var view := asin(clampf(normal.dot((eye - path[mid]).normalized()), -1.0, 1.0))
    var side := signf(normal.y) if absf(normal.y) > 0.5 else signf(view) # 横薙ぎは、いつも外側を上げる
    var lack := MIN_VIEW - view * side
    if lack <= 0.0:
        return edge
    lack = minf(lack, MIN_VIEW) * side
    var out := PackedVector3Array()
    for i in POINTS:
        var along := (path[mini(i + 1, POINTS - 1)] - path[maxi(i - 1, 0)]).normalized()
        out.append(edge[i].rotated(along, lack))
    return out


## 動き key の弧。道は、使う分だけに切って13点に並べ直し、絵の時刻も、刃がそこを通る時刻に合わせる。
static func _cuts(key: String) -> Array:
    if not _worn.has(key):
        _worn[key] = Paths.CUTS.get(key, []).map(_trim)
    return _worn[key]


static func _trim(cut: Dictionary) -> Dictionary:
    var path := PackedVector3Array()
    var edge := PackedVector3Array()
    for i in POINTS:
        path.append(Vector3(cut.path[i * 6], cut.path[i * 6 + 1], cut.path[i * 6 + 2]))
        edge.append(Vector3(cut.path[i * 6 + 3], cut.path[i * 6 + 4], cut.path[i * 6 + 5]))
    var worn := cut.duplicate()
    worn.merge({"spots": path, "edges": edge}, true)
    if FORMS[cut.form].has("face"):
        return worn
    # 振り始めから、刃の向きが何度回ったか
    var turns := PackedFloat32Array([0.0])
    var front := 0
    for i in range(1, POINTS):
        turns.append(turns[i - 1] + edge[i - 1].angle_to(edge[i]))
        if edge[i].z < edge[front].z:
            front = i
    var whole := turns[POINTS - 1]
    if whole <= MAX_SWEEP:
        return worn
    var from := clampf(turns[front] - MAX_SWEEP * 0.5, 0.0, whole - MAX_SWEEP)
    var a := _share(turns, from)
    var b := _share(turns, from + MAX_SWEEP)
    var spots := PackedVector3Array()
    var edges := PackedVector3Array()
    for i in POINTS:
        var s := lerpf(a, b, float(i) / (POINTS - 1))
        spots.append(_curve(path, s))
        edges.append(_curve(edge, s).normalized())
    var head: Array = HEAD_AT.map(func(at: float) -> float: return _moment(cut.head, lerpf(a, b, at)))
    worn.merge({"spots": spots, "edges": edges, "head": head}, true)
    return worn


## 刃が turn だけ回った所が、道の何割の所か。
static func _share(turns: PackedFloat32Array, turn: float) -> float:
    for i in range(1, POINTS):
        if turn <= turns[i]:
            return (i - 1 + inverse_lerp(turns[i - 1], turns[i], turn)) / (POINTS - 1)
    return 1.0


## 刃が、道の at 割の所を通るコマ。
static func _moment(head: Array, at: float) -> float:
    var i := 0
    while i < 3 and at > HEAD_AT[i + 1]:
        i += 1
    return remap(at, HEAD_AT[i], HEAD_AT[i + 1], head[i], head[i + 1])


func _chest() -> Vector3:
    return (rig.get_node("Waist/Torso/Chest") as Node3D).global_position


## 弧は機体と一緒に動く。胸の場所と、狙いに合わせた傾きへ重ねる。
func _place(slot: Dictionary) -> void:
    var turn: Vector2 = rig.equipment_handler.strike_aim.turn
    var way := actor.global_basis.orthonormalized() * Basis(Vector3.UP, turn.y) * Basis(Vector3.RIGHT, turn.x)
    (slot.root as Node3D).global_transform = Transform3D(way.scaled(Vector3.ONE * float(slot.size)), _chest())


func advance(delta: float, paused: bool) -> void:
    var live := _slots.filter(func(slot: Dictionary) -> bool: return slot.live).size()
    for slot in _slots:
        if not slot.live:
            continue
        if slot.loose and not paused:
            if slot.time < float(HEAD[4]):
                slot.fade -= delta / CUT_SHORT
            else:
                slot.time += delta
        if slot.time >= FINISH or slot.fade <= 0.0:
            slot.live = false
            slot.root.visible = false
            continue
        if paused and not slot.loose and slot.time < float(HEAD[4]):
            _place(slot) # 当たって止まっている間に体が押されても、弧は刃と一緒に動く
        slot.root.visible = true
        var frame: int = trail._frame_index(slot.time)
        if frame != slot.shown:
            slot.shown = frame
            slot.flat.mesh = _flat[frame]
            slot.lens.mesh = _lens[frame]
            var ink := {"ink": trail._texture(frame), "veil": 1.0}
            # 標的に重なる所を薄くする(片手剣と同じ)
            var box: Node3D = trail._fade_box()
            if box != null:
                ink.merge({"veil": trail.target_overlap_opacity, "eye": box.to_local(trail.view_camera.global_position),
                    "to_box": Projection(box.global_transform.affine_inverse() * (slot.root as Node3D).global_transform)}, true)
            _ink(slot, ink)
        for part: Array in [[slot.flat, trail.flat_layer_opacity], [slot.lens, trail.volume_opacity]]:
            var ink := (part[0] as MeshInstance3D).material_override as ShaderMaterial
            ink.set_shader_parameter("opacity", float(part[1]) * float(slot.fade))
        if not paused:
            slot.rest += float(trail.particle_rate) * delta / live # 弧が重なっても、粒の量は片手剣と同じ
            while slot.rest >= 1.0:
                slot.rest -= 1.0
                _spark(slot, frame)
    if _sparks.is_empty():
        _was = _chest()
        _dust.mesh = null
    else:
        _dust_step(0.0 if paused else delta)


func _spark(slot: Dictionary, frame: int) -> void:
    var pool: Array = trail.frame_emitters[frame]
    if pool.is_empty() or _sparks.size() >= MAX_SPARKS:
        return
    var uv: Array = pool[_rng.randi_range(0, pool.size() - 1)]
    var at := _open(Vector2(float(uv[0]), float(uv[1])))
    var x := clampf(at.x, 0.0, 1.0) * (POINTS - 1)
    var i := mini(int(x), POINTS - 2)
    var path: PackedVector3Array = slot.path
    var edge: PackedVector3Array = slot.edge
    var spot := path[i].lerp(path[i + 1], x - i) + edge[i].lerp(edge[i + 1], x - i).normalized() * at.y * float(slot.form.wide)
    spot += Vector3(_rng.randf_range(-0.018, 0.018), _rng.randf_range(-0.018, 0.018), _rng.randf_range(-0.018, 0.018))
    var way := Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-1, 1), _rng.randf_range(-1, 1)).normalized()
    var from := (slot.root as Node3D).global_transform
    _sparks.append({"at": from * spot, "way": way * _rng.randf_range(0.6, 2.3), "age": 0.0,
        "life": _rng.randf_range(0.17, 0.40), "size": _rng.randf_range(0.058, 0.124) * clampf(float(slot.form.wide) / 6.0, 0.6, 1.2), "color": slot.form.color})


## 絵の中の場所を、中心線に沿った長さと、外向きの距離へ開く。beyond は、両端の線を先へ延ばす区間の数。
func _open(p: Vector2, beyond := 0.0) -> Vector2:
    var best := INF
    var found := Vector2.ZERO
    var last := Paths.MID.size() - 1
    for i in last:
        var ab: Vector2 = Paths.MID[i + 1] - Paths.MID[i]
        var k := clampf((p - Paths.MID[i]).dot(ab) / ab.length_squared(), -beyond if i == 0 else 0.0, 1.0 + beyond if i == last - 1 else 1.0)
        var off: Vector2 = p - Paths.MID[i] - ab * k
        if off.length_squared() < best:
            best = off.length_squared()
            found = Vector2((i + k) / last, off.dot(Vector2(ab.y, -ab.x)) / ab.length())
    return found


## 粒も、弧と同じように機体と一緒に動く。
func _dust_step(delta: float) -> void:
    var moved := _chest() - _was
    _was += moved
    var alive: Array[Dictionary] = []
    for spark in _sparks:
        spark.age += delta
        if spark.age < spark.life:
            spark.at += moved + (spark.way as Vector3) * delta
            alive.append(spark)
    _sparks = alive
    if _sparks.is_empty():
        _dust.mesh = null
        return
    var tool := SurfaceTool.new()
    tool.begin(Mesh.PRIMITIVE_TRIANGLES)
    var camera := get_viewport().get_camera_3d()
    var side := camera.global_basis.x if camera != null else Vector3.RIGHT
    var up := camera.global_basis.y if camera != null else Vector3.UP
    for spark in _sparks:
        var ink := Color(spark.color, pow(1.0 - spark.age / spark.life, 1.3))
        var half: float = spark.size * 0.5
        var a: Vector3 = spark.at - side * half - up * half
        var b: Vector3 = spark.at + side * half - up * half
        var c: Vector3 = spark.at + side * half + up * half
        var d: Vector3 = spark.at - side * half + up * half
        var tail: Vector3 = spark.at - (spark.way as Vector3).normalized() * spark.size * 2.0
        for row: Array in [[a, ink], [b, ink], [c, ink], [a, ink], [c, ink], [d, ink],
                [a, Color(ink, ink.a * 0.25)], [d, Color(ink, ink.a * 0.25)], [tail, Color(ink, ink.a * 0.25)]]:
            tool.set_color(row[1])
            tool.add_vertex(row[0])
    _dust.mesh = tool.commit()
