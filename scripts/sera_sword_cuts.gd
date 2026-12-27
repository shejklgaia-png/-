extends Node3D
## 剣の軌跡。片手剣(sword_trail.gd)と同じ三日月の絵・ふくらんだ立体・細かい粒を、同じ順番で出して同じ速さで消す。
## 武器ごとに変えるのは、形・大きさ・色だけ。形は FORMS、弧の傾きと大きさの元になる刃の道は assets/sword_fx/paths.gd（tools/sword_fx/ で作る）。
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
const MAX_SPARKS := 48
## 振りの弧は、片手剣と同じ「1枚の平らな三日月」。刃が体を半周以上回っても、弧は当たりの前後のこの角度まで。
## 刃の道にそのまま巻き付けると、真後ろのカメラから輪やS字にねじれて、竜巻のように見える。
const MAX_SWEEP := deg_to_rad(140.0)
const MAX_LEAN := deg_to_rad(50.0) # 弧の面とカメラの向きの差の上限。超えた分だけ、面ごと傾ける

var trail: Node3D # 絵・立体・粒の出る所の持ち主
var actor: Node3D
var rig: Node3D
## 絵ごとの頂点。[中心線の何番目の区間か, その中の割合, 中心線からの距離, ふくらみ, 絵の中の場所, 面, 頂点→点]
var _flat: Array[Array] = []
var _lens: Array[Array] = []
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
    # 頂点は、片手剣と同じくスクリプトで置く。シェーダーの中で曲げると、スマホのGPUで形が崩れるおそれがある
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


## 絵の頂点を、三日月の中心線に沿った場所と、外向きの距離へ開いておく。読み込みの時に1回だけ。
func _picture(shapes: Array[Array], frame: int) -> Array:
    if frame >= shapes.size() or (shapes[frame][2] as PackedInt32Array).is_empty():
        return []
    var points: PackedVector3Array = shapes[frame][3]
    var spans := PackedInt32Array()
    var shares := PackedFloat32Array()
    var offs := PackedFloat32Array()
    var swells := PackedFloat32Array()
    for p in points:
        var at := _open(Vector2(p.x, p.z) / Trail.SIDE_LENGTH + Vector2(0.5, 0.5), 1.0)
        var x := clampf(at.x, 0.0, 1.0) * (Paths.MID.size() - 1)
        var i := mini(int(x), Paths.MID.size() - 2)
        spans.append(i)
        shares.append(x - i)
        offs.append(at.y)
        swells.append(p.y)
    return [spans, shares, offs, swells, shapes[frame][1], shapes[frame][2], shapes[frame][4]]


## 開いた絵を、弧の上へ置いた形。絵が替わる時だけ作る。
func _bend(picture: Array, slot: Dictionary) -> ArrayMesh:
    var mesh := ArrayMesh.new()
    if picture.is_empty():
        return mesh
    var line: PackedVector3Array = slot.line
    var out: PackedVector3Array = slot.out
    var up: PackedVector3Array = slot.up
    var spans: PackedInt32Array = picture[0]
    var shares: PackedFloat32Array = picture[1]
    var offs: PackedFloat32Array = picture[2]
    var swells: PackedFloat32Array = picture[3]
    var spots := PackedVector3Array()
    spots.resize(spans.size())
    for n in spans.size():
        var i := spans[n]
        var k := shares[n]
        spots[n] = line[i].lerp(line[i + 1], k) + out[i].lerp(out[i + 1], k) * offs[n] + up[i].lerp(up[i + 1], k) * swells[n]
    # 標的に重なる所を薄くする(片手剣と同じ)
    var shades := PackedColorArray()
    shades.resize(spots.size())
    shades.fill(Color.WHITE)
    var box: Node3D = trail._fade_box()
    if box != null:
        var eye: Vector3 = box.to_local(trail.view_camera.global_position)
        var ends: PackedVector3Array = (box.global_transform.affine_inverse() * (slot.root as Node3D).global_transform) * spots
        for n in ends.size():
            shades[n] = Color(1, 1, 1, trail._ray_visibility(eye, ends[n]))
    var owner: PackedInt32Array = picture[6]
    var points := PackedVector3Array()
    var colors := PackedColorArray()
    points.resize(owner.size())
    colors.resize(owner.size())
    for n in owner.size():
        points[n] = spots[owner[n]]
        colors[n] = shades[owner[n]]
    var arrays: Array = []
    arrays.resize(Mesh.ARRAY_MAX)
    arrays[Mesh.ARRAY_VERTEX] = points
    arrays[Mesh.ARRAY_COLOR] = colors
    arrays[Mesh.ARRAY_TEX_UV] = picture[4]
    arrays[Mesh.ARRAY_INDEX] = picture[5]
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
    var cuts: Array = Paths.CUTS.get(key, [])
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
    var path := PackedVector3Array()
    var edge := PackedVector3Array()
    for i in POINTS:
        path.append(Vector3(cut.path[i * 6], cut.path[i * 6 + 1], cut.path[i * 6 + 2]))
        edge.append(Vector3(cut.path[i * 6 + 3], cut.path[i * 6 + 4], cut.path[i * 6 + 5]))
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
        _flatten(path, edge, eye)
    slot.path = path
    slot.edge = edge
    _lay(slot, eye, over)
    for piece: MeshInstance3D in [slot.flat, slot.lens]:
        (piece.material_override as ShaderMaterial).set_shader_parameter("tint", form.color)


## 弧の中心線(MID と同じ数の点)と、そこでの外向き・厚みの向き。幅とふくらみも掛けておく。
func _lay(slot: Dictionary, eye: Vector3, over: float) -> void:
    var form: Dictionary = slot.form
    var line := PackedVector3Array()
    var out := PackedVector3Array()
    var up := PackedVector3Array()
    var last := Paths.MID.size() - 1
    for n in last + 1:
        var s := float(n) / last
        var at := _curve(slot.path, s)
        var along := (_curve(slot.path, minf(s + 0.02, 1.0)) - _curve(slot.path, maxf(s - 0.02, 0.0))).normalized()
        var across := _curve(slot.edge, s)
        across = (across - along * across.dot(along)).normalized()
        if form.has("face"):
            across = across.lerp((eye - at).cross(along).normalized() * over, form.face).normalized()
        var wide: float = form.wide * lerpf(form.tail, 1.0, smoothstep(0.0, form.peak, s)) * lerpf(1.0, form.tip, smoothstep(form.peak, 1.0, s))
        line.append(at)
        out.append(across * wide)
        up.append(along.cross(across) * float(form.lens))
    slot.merge({"line": line, "out": out, "up": up}, true)


func _curve(list: PackedVector3Array, s: float) -> Vector3:
    var x := clampf(s, 0.0, 1.0) * (POINTS - 1)
    var i := mini(int(x), POINTS - 2)
    return list[i].cubic_interpolate(list[i + 1], list[maxi(i - 1, 0)], list[mini(i + 2, POINTS - 1)], x - i)


## 刃の道を、同じ平面の上の円弧へ直す。面も帯の向きも1つなので、どこから見てもねじれない。
func _flatten(path: PackedVector3Array, edge: PackedVector3Array, eye: Vector3) -> void:
    var normal := Vector3.ZERO
    for i in range(1, POINTS):
        normal += (path[i - 1] - path[i]).cross(edge[i])
    normal = normal.normalized() # この向きのまわりに、刃が左回りに回る
    var hub := Vector3.ZERO # 胸を通る軸の上で、弧の面の高さ
    for p in path:
        hub += normal * p.dot(normal) / POINTS
    var middle := path[POINTS / 2] - hub
    var out := (middle - normal * middle.dot(normal)).normalized()
    var ahead := normal.cross(out)
    var turns := PackedFloat32Array([0.0]) # 振り始めからの角度
    var radius := 0.0
    for i in POINTS:
        var p := path[i] - hub
        radius += Vector2(p.dot(out), p.dot(ahead)).length() / POINTS
        if i > 0:
            var q := path[i - 1] - hub
            turns.append(turns[i - 1] + Vector2(q.dot(out), q.dot(ahead)).angle_to(Vector2(p.dot(out), p.dot(ahead))))
    var sweep := clampf(turns[POINTS - 1], deg_to_rad(60.0), MAX_SWEEP)
    # 振りの中で、刃が正面(標的の側)を通る所を弧の真ん中にする。縦斬りの弧が、頭の上に残らないように
    var front := Vector2(-out.z, -ahead.z).angle() if absf(normal.z) < 0.95 else 0.0
    var half := sweep * 0.5
    var center := clampf(front, minf(-turns[POINTS / 2] + half, 0.0), maxf(turns[POINTS - 1] - turns[POINTS / 2] - half, 0.0))
    var from := center - half
    var heart := out.rotated(normal, center)
    # 面が真横を向く時は、弧の中ほどを軸に、面ごとカメラへ起こす
    var pivot := hub + heart * radius * 0.6
    var sight := (eye - pivot).normalized()
    var face := normal if normal.dot(sight) >= 0.0 else -normal
    if absf(normal.y) > 0.5:
        face = normal * signf(normal.y) # 横薙ぎは、いつも上へ開く。上向きと下向きの弧が続くと、輪に見える
    var lean := face.angle_to(sight) - MAX_LEAN
    var tilt := Basis.IDENTITY
    if lean > 0.0:
        tilt = Basis(face.cross(sight).normalized(), lean)
    for i in POINTS:
        var way := out.rotated(normal, from + sweep * i / (POINTS - 1))
        path[i] = pivot + tilt * (hub + way * radius - pivot)
        edge[i] = tilt * way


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
        slot.root.visible = true
        var frame: int = trail._frame_index(slot.time)
        if frame != slot.shown:
            slot.shown = frame
            slot.flat.mesh = _bend(_flat[frame], slot)
            slot.lens.mesh = _bend(_lens[frame], slot)
            for piece: MeshInstance3D in [slot.flat, slot.lens]:
                (piece.material_override as ShaderMaterial).set_shader_parameter("ink", trail._texture(frame))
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
