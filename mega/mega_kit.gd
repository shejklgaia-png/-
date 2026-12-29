extends RefCounted
## 機体の読み込み。GLB の部品名をそのまま節の名前に使う。
const GlbFile = preload("res://boss_motion/glb_file.gd")
static var plates: Texture2DArray
## 塗りの版。同じ mega.gdshader から、使う場所で要らない計算を外した物を作る(OUT=外 / ROOM=内部 / GUARD=ガーディアン)。画面の1点ごとの計算が減り、スマホで軽い
static var shaders := {}
static func shade(kind := "OUT") -> Shader:
    if not shaders.has(kind): var s := Shader.new(); s.code = "#define %s\n" % kind + (load("res://mega/mega.gdshader") as Shader).code; shaders[kind] = s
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
    for k in ["OUT", "ROOM", "CORE", "GUARD"]: shade(k)
    for c in more: paint(c)
    var m := ArrayMesh.new(); var a := []; a.resize(Mesh.ARRAY_MAX); a[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3.ZERO, Vector3(0, 1e-5, 0), Vector3(1e-5, 0, 0)]); a[Mesh.ARRAY_NORMAL] = PackedVector3Array([Vector3.BACK, Vector3.BACK, Vector3.BACK]); a[Mesh.ARRAY_TEX_UV] = PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO]); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
    if held.is_empty(): held = ["beam", "heart", "headlight", "halo", "eye", "breach"].map(func(k): return load("res://mega/%s.gdshader" % k))
    var hold := Node3D.new(); cam.add_child(hold); hold.position = Vector3(0, 0, -3.0)
    for s in shaders.values() + codes.values() + held:
        var q := ShaderMaterial.new(); q.shader = s; var n := MeshInstance3D.new(); n.mesh = m; n.material_override = q; n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; n.set_meta("sera_no_view_edges", true); hold.add_child(n)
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
static func mine(m: Variant) -> bool: return m is ShaderMaterial and m.shader in shaders.values()
static var haze := Color("#a89b90")
## 巨大重機の舞台の色。形は廃材平原のまま、地平は暖かい砂色、空の上は青灰色にして、黄色い機体と色を分ける
static func area() -> Dictionary:
    var a: Dictionary = (load("res://scripts/sera_battle_areas.gd").area("scrap") as Dictionary).duplicate(true)
    a.merge({"sky": haze, "top": Color("#525a66"), "cloud": Color("#8d8783"), "sun": Color("#ffe8c8"), "ambient": Color("#bcc6d8"), "ground": Color("#4b4745"), "line": Color("#2b2827"), "mark": Color("#575150")}, true); return a
## 顔の付け替え。空なら mega.glb に入っている顔。ここに "face_a" や "face_old" と書くと、同じ場所のファイルの顔(頭・あご・目・角など9部品)に替わる。動きや当たりは同じ
const FACE := ""

## 書き出した版でも読めるように、形と絵は .bin で持つ。縮めた物も同じ読み方で元に戻る
static func raw(path: String) -> PackedByteArray: return GlbFile.bytes(path.get_basename() + ".bin")
static func tex() -> Texture2DArray:
    if plates == null:
        var im := Image.new(); im.load_png_from_buffer(raw("res://mega/mega_tex.png"))
        im.convert(Image.FORMAT_RGB8)
        var list: Array[Image] = []
        for i in im.get_height() / im.get_width():
            var one := im.get_region(Rect2i(0, im.get_width() * i, im.get_width(), im.get_width()))
            one.generate_mipmaps()
            list.append(one)
        plates = Texture2DArray.new()
        plates.create_from_images(list)
    return plates

static func material(kind := "OUT") -> ShaderMaterial:
    var m := ShaderMaterial.new()
    m.shader = shade(kind)
    m.set_shader_parameter("plates", tex())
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
    var shared := material()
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
    if FACE != "" and path == "res://mega/mega.glb": only_seen(parts, "res://mega/%s.glb" % FACE)
    return {"root": root, "parts": parts, "shared": shared}

## 一度も画面に映らない面を抜いた形へ差し替える(vis/seen_tris.py → vis/trim.py)。当たりの形は、先に元の形で作っておく
static func only_seen(parts: Dictionary, path: String) -> void:
    var m := load_model(path)
    for k in m.parts: if m.parts[k] is MeshInstance3D and parts.get(k) is MeshInstance3D: parts[k].mesh = m.parts[k].mesh
    m.root.free()

## 履帯の外周。u(0..1) → 位置(z,y) と向き。
const BELT := [Vector2(-8.4, 0.25), Vector2(8.4, 0.25), Vector2(11.9, 3.0), Vector2(11.9, 5.2), Vector2(8.4, 8.0), Vector2(-8.4, 8.0), Vector2(-11.9, 5.2), Vector2(-11.9, 3.0)]
static func belt_length() -> float:
    var l := 0.0
    for i in BELT.size(): l += BELT[i].distance_to(BELT[(i + 1) % BELT.size()])
    return l
static func belt_at(d: float) -> Transform3D:
    d = fposmod(d, belt_length())
    for i in BELT.size():
        var a: Vector2 = BELT[i]
        var b: Vector2 = BELT[(i + 1) % BELT.size()]
        var l := a.distance_to(b)
        if d <= l:
            var p := a.lerp(b, d / l)
            var t := (b - a) / l
            # 角で板が折れて見えないよう、前後の向きと混ぜる
            var c: Vector2 = BELT[(i + 2) % BELT.size()]
            var z: Vector2 = BELT[(i + BELT.size() - 1) % BELT.size()]
            var nx := (c - b).normalized(); var pv := (a - z).normalized()
            if l - d < 0.7: t = t.lerp(nx, 0.5 * (1.0 - (l - d) / 0.7)).normalized()
            if d < 0.7: t = t.lerp(pv, 0.5 * (1.0 - d / 0.7)).normalized()
            var f := Vector3(0, t.y, t.x)
            var up := Vector3(0, -t.x, t.y)
            return Transform3D(Basis(up.cross(f), up, f), Vector3(0, p.y, p.x))
        d -= l
    return Transform3D.IDENTITY
