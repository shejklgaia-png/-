extends RefCounted
## 機体の読み込み。GLB の部品名をそのまま節の名前に使う。
const GlbFile = preload("res://boss_motion/glb_file.gd")
static var plates: Texture2DArray
## 塗りの版。同じ mega.gdshader から、使う場所で要らない計算を外した物を作る(OUT=外 / ROOM=内部 / GUARD=ガーディアン)。画面の1点ごとの計算が減り、スマホで軽い
static var shaders := {}
static func shade(kind := "OUT") -> Shader:
    if not shaders.has(kind):
        var s := Shader.new()
        var defines := "#define %s\n" % kind
        s.code = defines + (load("res://mega/mega.gdshader") as Shader).code
        s.set_meta(&"mega_full", kind.ends_with(FULL))
        shaders[kind] = s
    return shaders[kind]
## 文字で書いた塗り。同じ中身なら1つを使い回す。毎回作ると、初めて画面に出た時に組み立て直しで引っかかる
static var codes := {}
static func paint(code: String) -> Shader:
    if not codes.has(code): var s := Shader.new(); s.code = code; codes[code] = s
    return codes[code]
## 使う物が画面から全部消えると、組み立てた塗りも捨てられるので、ファイルの塗りもここで持ち続ける
static var held := []
## 塗りは初めて描く時に組み立てられ、スマホではその間1コマ止まる。読み込みの間に、見えないほど小さい三角を全部の塗りで描いて済ませておく
## 同じ塗りでも、まとめ描き(MultiMesh)は別に組み立てられるので、両方を描く。real=床の一撃など、使う材質そのもの [材質, まとめ描きか]。頂点の作りや色の有無が違うまとめ描きは、[材質, true, その形] で実物の形を渡す。dark=影の絵のカメラ
static func warm(cam: Camera3D, more: Array, real := [], dark: Camera3D = null) -> void:
    for k in ["OUT", "ROOM", "CORE", "GUARD", "OUT" + FULL, "ROOM" + FULL, "GUARD" + FULL]: shade(k)
    for c in more: paint(c)
    var m := ArrayMesh.new(); var a := []; a.resize(Mesh.ARRAY_MAX); a[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3.ZERO, Vector3(0, 1e-5, 0), Vector3(1e-5, 0, 0)]); a[Mesh.ARRAY_NORMAL] = PackedVector3Array([Vector3.BACK, Vector3.BACK, Vector3.BACK]); a[Mesh.ARRAY_TEX_UV] = PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO]); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
    if held.is_empty(): held = ["beam", "heart", "headlight", "halo", "eye", "breach"].map(func(k): return load("res://mega/%s.gdshader" % k))
    var hold := Node3D.new(); cam.add_child(hold); hold.position = Vector3(0, 0, -3.0)
    for s in shaders.values() + codes.values() + held:
        var q := ShaderMaterial.new(); q.shader = s; var n := MeshInstance3D.new(); n.mesh = m; n.material_override = q; n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; n.set_meta("sera_no_view_edges", true); hold.add_child(n)
    # 機体の塗りは、実物と同じ頂点の作り(縮めた頂点 / クレーターなどの、縮めずに CUSTOM0 を持つ頂点 / 破れた壁などの、縮めない頂点)でも描く。機種によっては、頂点の作りごとに塗りが組み立て直される
    var big: Array = [ArrayMesh.new(), ArrayMesh.new(), ArrayMesh.new()]; var up := PackedVector3Array([Vector3.BACK, Vector3.BACK, Vector3.BACK]); var tg := PackedFloat32Array([1, 0, 0, 1, 1, 0, 0, 1, 1, 0, 0, 1])
    for i in 3:
        var f := []; f.resize(Mesh.ARRAY_MAX); f[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3.ZERO, Vector3(0, 1e-3, 0), Vector3(1e-3, 0, 0)]); f[Mesh.ARRAY_NORMAL] = up; f[Mesh.ARRAY_TANGENT] = tg; f[Mesh.ARRAY_COLOR] = PackedColorArray([Color.WHITE, Color.WHITE, Color.WHITE]); f[Mesh.ARRAY_TEX_UV] = PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO]); f[Mesh.ARRAY_TEX_UV2] = f[Mesh.ARRAY_TEX_UV]; f[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2])
        if i == 1: f[Mesh.ARRAY_CUSTOM0] = PackedFloat32Array([0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0])
        (big[i] as ArrayMesh).add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, f, [], {}, Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES if i == 0 else (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT if i == 1 else 0))
    for s in shaders.values():
        var q := material(); q.shader = s; if dark != null: q.set_shader_parameter("mega_sun_tex", dark.get_viewport().get_texture())      # 絵も実物と同じ物を渡す
        for i in 5:
            var n: GeometryInstance3D
            if i < 3: n = MeshInstance3D.new(); n.mesh = big[i]
            else: var u := MultiMesh.new(); u.transform_format = MultiMesh.TRANSFORM_3D; u.use_colors = i == 4; u.mesh = big[0]; u.instance_count = 1; u.set_instance_transform(0, Transform3D.IDENTITY); n = MultiMeshInstance3D.new(); n.multimesh = u
            n.scale = Vector3.ONE * 0.01; n.material_override = q; n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; n.set_meta("sera_no_view_edges", true); hold.add_child(n)
    var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = true; mm.use_custom_data = true; mm.mesh = m; mm.instance_count = 1; mm.set_instance_transform(0, Transform3D.IDENTITY)
    for s in shaders.values() + codes.values(): var q := ShaderMaterial.new(); q.shader = s; real.append([q, true])
    for r in real:
        var n: GeometryInstance3D
        if r.size() > 2: var own := MultiMesh.new(); own.transform_format = MultiMesh.TRANSFORM_3D; own.mesh = r[2]; own.instance_count = 1; own.set_instance_transform(0, Transform3D(Basis.from_scale(Vector3.ONE * 1e-5), Vector3.ZERO)); n = MultiMeshInstance3D.new(); n.multimesh = own
        elif r[1]: n = MultiMeshInstance3D.new(); n.multimesh = mm
        else: n = MeshInstance3D.new(); n.mesh = m
        n.material_override = r[0]; n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; n.set_meta("sera_no_view_edges", true); hold.add_child(n)
    var low: MultiMeshInstance3D = null
    if dark != null: low = MultiMeshInstance3D.new(); low.multimesh = mm; low.material_override = dark.get_parent().get_parent().ink; low.layers = dark.cull_mask; low.position = Vector3(0, 0, -3.0); low.set_meta("sera_no_view_edges", true); dark.add_child(low)
    for i in 4: await RenderingServer.frame_post_draw
    if is_instance_valid(hold): hold.queue_free()
    if is_instance_valid(low): low.queue_free()
## まだ画面に出ていない実物を、見えないほど小さくして1度だけ描いておく。塗りの組み立てだけでなく、形をGPUへ送る処理も、出る瞬間でなく今済む。l=[形か、まとめ描きの部品]。dark=影の絵のカメラ
static func peek(cam: Camera3D, l: Array, dark: Camera3D = null) -> void:
    var hold := Node3D.new(); hold.position = Vector3(0, 0, -3.0); cam.add_child(hold); var low := Node3D.new(); low.position = Vector3(0, 0, -3.0); if dark != null: dark.add_child(low)
    var kin := {}
    for q in l:
        if not is_instance_valid(q) or not (q is MeshInstance3D or q is MultiMeshInstance3D): continue
        var m: Mesh = q.mesh if q is MeshInstance3D else (q.multimesh.mesh if q.multimesh != null else null)
        if m == null or m.get_surface_count() == 0: continue
        var shadow: bool = String(q.name).begins_with("sd_"); if shadow and dark == null: continue
        var k: float = 2e-4 / maxf(m.get_aabb().size.length(), 0.01); var t := Transform3D(Basis.from_scale(Vector3.ONE * k), -m.get_aabb().get_center() * k); var n: GeometryInstance3D
        if q is MultiMeshInstance3D: var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = q.multimesh.use_colors; mm.use_custom_data = q.multimesh.use_custom_data; mm.mesh = m; mm.instance_count = 1; mm.set_instance_transform(0, t); n = MultiMeshInstance3D.new(); n.multimesh = mm
        else: n = MeshInstance3D.new(); n.mesh = m; n.transform = t
        n.material_override = q.material_override; n.layers = dark.cull_mask if shadow else 1; n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; n.set_meta("sera_no_view_edges", true); (low if shadow else hold).add_child(n)
        # 機体の塗りは、カメラに近い部品だけ、奥を透かす版に替わる(thru.gd)。替わった瞬間に止まらないよう、頂点の作りごとに両方の版で描いておく
        if shadow or not mine(q.material_override) or not m is ArrayMesh: continue
        var id := "%s|%d|%d" % [q.get_class(), q.material_override.shader.get_instance_id(), m.surface_get_format(0)]; if kin.has(id): continue
        kin[id] = true; var k0 := ""; for x: String in shaders: if shaders[x] == q.material_override.shader: k0 = x
        var alt: String = k0.trim_suffix(FULL) if k0.ends_with(FULL) else k0 + FULL; if not shaders.has(alt): continue
        var o: ShaderMaterial = q.material_override.duplicate(); o.shader = shaders[alt]; var n2: GeometryInstance3D = n.duplicate(); n2.material_override = o; hold.add_child(n2)
    for i in 5: await (Engine.get_main_loop() as SceneTree).process_frame
    for h in [hold, low]: if is_instance_valid(h): h.queue_free()
## 網目で抜かない版。スマホの描画は、点を捨てる命令が1つでもある塗りでは、裏に隠れた面まで全部塗る。抜く必要のある部品だけを、元の版に替える(thru.gd)
const FULL := "\n#define FULL"
## 替えの材質から、元の材質へ戻す
static func real(m: Material) -> Material: return m.get_meta("real").get_ref() if m != null and m.has_meta("real") else m
## 材質の写し。写した物は thru.gd の見張りに入らないので、必ず網目で抜ける版にする
static func copy(m: ShaderMaterial) -> ShaderMaterial:
    var q: ShaderMaterial = real(m).duplicate(); if q.has_meta("real"): q.remove_meta("real")
    for k: String in shaders: if shaders[k] == q.shader and k.ends_with(FULL): q.shader = shade(k.trim_suffix(FULL)); break
    return q
static func mine(m: Variant) -> bool:
    # shade() は透過・不透過の両方にこの印を付ける。部品ごとに values() を作らない。
    return m is ShaderMaterial and m.shader != null and m.shader.has_meta(&"mega_full")
static var haze := Color("#a89b90")
## 巨大重機の舞台の色。形は廃材平原のまま、地平は暖かい砂色、空の上は青灰色にして、黄色い機体と色を分ける
static func area() -> Dictionary:
    var a: Dictionary = (load("res://scripts/sera_battle_areas.gd").area("scrap") as Dictionary).duplicate(true)
    a.merge({"sky": haze, "top": Color("#525a66"), "cloud": Color("#8d8783"), "sun": Color("#ffe8c8"), "ambient": Color("#bcc6d8"), "ground": Color("#4b4745"), "line": Color("#2b2827"), "mark": Color("#575150")}, true); return a
## 顔の付け替え。空なら mega.glb に入っている顔。ここに "face_a" や "face_old" と書くと、同じ場所のファイルの顔(頭・あご・目・角など9部品)に替わる。動きや当たりは同じ
const FACE := ""

## 書き出した版でも読めるように、形と絵は .bin で持つ。縮めた物も同じ読み方で元に戻る
static func raw(path: String) -> PackedByteArray: return GlbFile.bytes(path.get_basename() + ".bin")
## 肌の絵。縮めたまま GPU へ渡す(1画素1バイト。作り方は SERA_knowledge の mega_machine_rebuild_20261230/tools/skin_tex.py と to_eac.gd)。縮めた絵を読めない機械では、Godot が開いて渡す
static func tex() -> Texture2DArray:
    if plates != null: return plates
    var b := raw("res://mega/mega_skin.png"); var w := b.decode_u32(4); var n := b.decode_u32(8); var one := (b.size() - 16) / n; var list: Array[Image] = []
    for i in n: list.append(Image.create_from_data(w, w, true, b.decode_u32(12) as Image.Format, b.slice(16 + one * i, 16 + one * (i + 1))))
    plates = Texture2DArray.new(); plates.create_from_images(list); return plates

static func material(kind := "OUT") -> ShaderMaterial:
    var m := ShaderMaterial.new()
    m.shader = shade(kind)
    m.set_shader_parameter("skin", tex())
    m.set_shader_parameter("haze_color", haze)
    return m

## 途中から出る機体の形を、戦いの読み込み中に開いておく。出る瞬間に開くと、その1コマが長く止まる。使わずに終わったら drop で捨てる
static var early := {}
static func fetch(path: String) -> void:
    if early.has(path): return
    var m := load_model(path); early[path] = m
    if m.has("parts"): for n in m.parts.values(): if n is MeshInstance3D: preload("res://mega/sun.gd").thin(n.mesh)
static func drop() -> void:
    for m in early.values(): if m.has("root") and is_instance_valid(m.root): m.root.free()
    early.clear()
static func load_model(path := "res://mega/mega.glb") -> Dictionary:
    if early.has(path): var got: Dictionary = early[path]; early.erase(path); return got
    var doc := GLTFDocument.new()
    var st := GLTFState.new()
    var err := doc.append_from_buffer(raw(path), "", st)
    if err != OK:
        push_error("mega.glb " + str(err))
        return {}
    var root := doc.generate_scene(st) as Node3D
    var parts := {}
    var shared := material(); if path == "res://mega/mob.glb": shared.set_shader_parameter("relief", 0.45); shared.set_shader_parameter("wear", 0.22)
    if path == "res://mega/mega.glb" and (FileAccess.file_exists("res://mega/mega_in.glb") or FileAccess.file_exists("res://mega/mega_in.bin")):      # 機体の中は別のファイル。中に入るまで描かない
        var d2 := GLTFDocument.new(); var s2 := GLTFState.new()
        if d2.append_from_buffer(raw("res://mega/mega_in.glb"), "", s2) == OK:
            var r2 := d2.generate_scene(s2) as Node3D; var to: Node = root.find_child("root", true, false); var from: Node = r2.find_child("root", true, false)
            for n in from.get_children(): from.remove_child(n); n.owner = null; to.add_child(n)
            r2.free()
    for n in root.find_children("*", "", true, false):
        if n is Node3D:
            parts[String(n.name)] = n
        if n is MeshInstance3D:
            n.material_override = shared
            n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    swap(parts, path)
    if path == "res://mega/mega.glb": swap(parts, "res://mega/mega_in.glb")
    if FACE != "" and path == "res://mega/mega.glb": only_seen(parts, "res://mega/%s.glb" % FACE)
    return {"root": root, "parts": parts, "shared": shared}

## 作り直した形(名前_hi.bin)があれば、見た目だけを替える。当たりや支えの計算は、前の形(hit)のまま
static func swap(parts: Dictionary, path: String) -> void:
    var p := path.get_basename() + "_hi.bin"
    if not FileAccess.file_exists(p): return
    var late_ := path.get_basename() + "_fix.bin"      # 後から直した部品だけの小さい入れ物。大きい方を配り直さずに、その部品だけを替える
    var exterior := path == "res://mega/mega.glb"
    var made := meshes(GlbFile.bytes(late_), {}, exterior) if FileAccess.file_exists(late_) else {}
    made.merge(meshes(GlbFile.bytes(p), made, exterior))      # 小さい入れ物にある部品は、大きい方からは組み立てない(部屋は、切れの数が違っても部屋ごと替わる)
    for k: String in made:
        var m_: ArrayMesh = made[k]
        if parts.get(k) is MeshInstance3D: m_.set_meta("hit", parts[k].mesh); parts[k].mesh = m_
        elif k.contains("__p") and parts.get(k.get_slice("__p", 0)) is MeshInstance3D:      # 広い部屋の、分けた1切れ。見え方と材質は親に付いていく
            var b: MeshInstance3D = parts[k.get_slice("__p", 0)]; var i := k.get_slice("__p", 1)
            if i == "0": m_.set_meta("hit", b.mesh); b.mesh = m_
            else:
                var c := MeshInstance3D.new(); c.name = "xf_" + k; c.mesh = m_; c.set_meta("cell", true); c.material_override = b.material_override; c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; b.add_child(c)
        else:      # 作り直した時に増えた部品。親は機体の根元。置き場所と見せ方は boss_show が決める
            var root: Node = parts.get("root"); if root == null: print("INFO 前に無い部品 ", k); continue
            var c := MeshInstance3D.new(); c.name = k; c.mesh = m_; c.visible = false; c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; root.add_child(c); parts[k] = c
## 形の入れ物(SGM1): 部品の名前 → [ゲームがそのまま渡せる縮めた頂点と、離れた時の粗い面, 影だけに使う形]。組み立て直しが無いので、読み込みが速い
# 顔・荷台のように範囲の大きな部品は、カメラが範囲内に入ると最も細かい段階に張り付く。
# SGM1に格納済みの三角形の並びを選ぶ。頂点の属性、当たり用の形と影の形はそのまま。
static func _outside_lod(s: Dictionary, part: String) -> void:
    var levels: Array = s.get("lods", [])
    if levels.is_empty() or s.get("index_count", 0) < 3000: return
    var max_error := 0.021
    if part.begins_with("eye") or part.begins_with("horn"): max_error = 0.009
    var used := 0
    while used + 1 < levels.size() and levels[used] <= max_error:
        used += 2
    if used == 0: return
    var indices: PackedByteArray = levels[used - 1]
    var width := 4 if s.vertex_count > 65536 else 2
    if indices.is_empty() or indices.size() % (3 * width) != 0: return
    s.index_data = indices
    s.index_count = indices.size() / width
    if used == levels.size(): s.erase("lods")
    else: s.lods = levels.slice(used)

static func meshes(b: PackedByteArray, have := {}, exterior := false) -> Dictionary:
    var o := {}; var got := {}; for k: String in have: got[k.get_slice("__p", 0)] = true
    if b.size() < 9 or b.decode_u32(0) != 0x314D4753: return o
    var d: Dictionary = bytes_to_var(b.slice(8))
    for k: String in d:
        if got.has(k.get_slice("__p", 0)): continue
        if exterior:
            for surface in d[k][0]: _outside_lod(surface, k)
        var m := ArrayMesh.new(); m.set("_surfaces", d[k][0]); var h := ArrayMesh.new()
        if not d[k][1].is_empty(): h.set("_surfaces", d[k][1])
        m.set_meta("shade", h); if d[k].size() > 2: m.set_meta("cells", d[k][2])
        o[k] = m
    return o
static func hit(m: Mesh) -> Mesh: return m.get_meta("hit") if m != null and m.has_meta("hit") else m

## 一度も画面に映らない面を抜いた形へ差し替える(vis/seen_tris.py → vis/trim.py)。当たりの形は、先に元の形で作っておく
static func only_seen(parts: Dictionary, path: String) -> void:
    var m := load_model(path)
    for k in m.parts: if m.parts[k] is MeshInstance3D and parts.get(k) is MeshInstance3D: parts[k].mesh = m.parts[k].mesh
    m.root.free()

## 履帯の外周。u(0..1) → 位置(z,y) と向き。
const BELT := [Vector2(-8.4, 0.25), Vector2(8.4, 0.25), Vector2(11.9, 3.0), Vector2(11.9, 5.2), Vector2(8.4, 8.0), Vector2(-8.4, 8.0), Vector2(-11.9, 5.2), Vector2(-11.9, 3.0)]
# 履板46枚のために毎回外周を測り直さず、継ぎ目から順に8辺を一周だけたどる。
static var edge_len := PackedFloat64Array()
static var edge_dir := PackedVector2Array()
static var perimeter := 0.0
static func roll_treads(phase: float, intact: MultiMesh, front: MultiMesh) -> void:
    var n := BELT.size()
    if edge_len.is_empty():
        for k in n:
            var edge: Vector2 = BELT[(k + 1) % n] - BELT[k]
            edge_len.append(edge.length())
            edge_dir.append(edge.normalized())
            perimeter += edge_len[k]
    var count := intact.instance_count
    var pitch := perimeter / count
    var travel := fposmod(phase, perimeter)
    var start := ceili(travel / pitch)
    var k := 0
    var d := pitch * start - travel
    for j in count:
        while k < n - 1 and d > edge_len[k]:
            d -= edge_len[k]
            k += 1
        var p: Vector2 = BELT[k].lerp(BELT[(k + 1) % n], d / edge_len[k])
        var t := edge_dir[k]
        var left := edge_len[k] - d
        if left < 0.7: t = t.lerp(edge_dir[(k + 1) % n], 0.5 * (1.0 - left / 0.7)).normalized()
        elif d < 0.7: t = t.lerp(edge_dir[(k + n - 1) % n], 0.5 * (1.0 - d / 0.7)).normalized()
        var f := Vector3(0, t.y, t.x)
        var up := Vector3(0, -t.x, t.y)
        var pose := Transform3D(Basis(up.cross(f), up, f), Vector3(0, p.y, p.x))
        var id := (start + j) % count
        intact.set_instance_transform(id, pose)
        if front != null: front.set_instance_transform(id, pose)
        d += pitch
