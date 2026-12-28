extends RefCounted
## 機体の読み込み。GLB の部品名をそのまま節の名前に使う。
const GlbFile = preload("res://boss_motion/glb_file.gd")
static var plates: Texture2DArray
static var shader: Shader = load("res://mega/mega.gdshader")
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

static func material() -> ShaderMaterial:
    var m := ShaderMaterial.new()
    m.shader = shader
    m.set_shader_parameter("plates", tex())
    m.set_shader_parameter("haze_color", haze)
    return m

static func load_model(path := "res://mega/mega.glb") -> Dictionary:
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
