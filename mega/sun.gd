extends Node
## 落ちる影。光源から見た奥行きを1枚だけ描き、重機とガーディアンの塗り(mega.gdshader)が自分で読む。
## 影を落とす物は表示の層20に入れる。写す範囲は、いま見ている所だけ。
const BIT := 1 << 19; const KEY := Vector3(-0.45, 0.65, 0.70)
## 影の絵を描く時は、奥行きだけを書く軽い材質の写し(名前 sd_)を使う。塗りの材質で描くと、影のためだけに画面の何倍もの計算が走る
const DEPTH := "shader_type spatial;\nrender_mode unshaded, cull_back, depth_draw_opaque, shadows_disabled;\nglobal uniform mat4 mega_sun;\nvarying highp float z;\nvoid vertex() { z = (mega_sun * (MODEL_MATRIX * vec4(VERTEX, 1.0))).z; }\nvoid fragment() { float q = floor(clamp(z, 0.0, 1.0) * 32767.0); float a = floor(q / 1024.0); q -= a * 1024.0; float b = floor(q / 32.0); ALBEDO = (vec3(a, b, q - b * 32.0) * 5.0 + 89.0) / 255.0; }"
## 割れる前は床の一部で、影を落としても見える所が無い。割れた時に loosen() で落とし始める
const WHOLE := ["slab_", "flap_", "drop_", "crumb"]; var held := []
var vp: SubViewport
var cam: Camera3D
var ink: ShaderMaterial
var on := true
var pairs := []
func _init(res := 1024, lighting := true) -> void:
    if not Engine.has_meta("mega_sun"):
        Engine.set_meta("mega_sun", true)
        RenderingServer.global_shader_parameter_add("mega_sun", RenderingServer.GLOBAL_VAR_TYPE_MAT4, Projection())
        RenderingServer.global_shader_parameter_add("mega_sun_d", RenderingServer.GLOBAL_VAR_TYPE_VEC3, KEY.normalized())
        RenderingServer.global_shader_parameter_add("mega_sun_k", RenderingServer.GLOBAL_VAR_TYPE_VEC4, Vector4.ZERO)      # 強さ, 1画素の幅(m), 1画素(UV), 奥行き(m)
        RenderingServer.global_shader_parameter_add("mega_lighting", RenderingServer.GLOBAL_VAR_TYPE_BOOL, true)
    # 前回の内部戦で使った光の向き、強さ、影の参照範囲を持ち越さない。
    RenderingServer.global_shader_parameter_set("mega_lighting", lighting)
    RenderingServer.global_shader_parameter_set("mega_sun_d", KEY.normalized())
    RenderingServer.global_shader_parameter_set("mega_sun_k", Vector4.ZERO)
    on = lighting
    if not on:
        return
    vp = SubViewport.new()
    cam = Camera3D.new()
    ink = ShaderMaterial.new()
    vp.size = Vector2i(res, res); vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS; vp.msaa_3d = Viewport.MSAA_DISABLED; vp.positional_shadow_atlas_size = 0
    cam.projection = Camera3D.PROJECTION_ORTHOGONAL; cam.cull_mask = BIT; cam.near = 0.5
    var e := Environment.new(); e.background_mode = Environment.BG_COLOR; e.background_color = Color.WHITE; cam.environment = e
    vp.add_child(cam); add_child(vp)
    ink.shader = preload("res://mega/mega_kit.gd").paint(DEPTH)
func _ready() -> void:
    if vp == null:
        return
    cam.make_current()
    RenderingServer.frame_pre_draw.connect(_late)
## 速く動く大きな部品(頭、あご、首、ガーディアンの体)。影の絵を描いた時の場所から、影の画素で SLIP を超えて動いていたら、そのコマも影を描く。
## 描かないと、部品が自分の前の姿の影に入り、1コマおきに暗くなって点滅する(頭は1コマに30cm動く。影の1画素は4cm)
var movers := []; const SLIP := 1.5
func watch(l: Array) -> void:
    if vp == null:
        return
    for q in l:
        if q is MeshInstance3D and q.mesh != null:
            movers.append([q, Transform3D(), q.mesh.get_aabb()])
func _late() -> void:
    if not on or last < 0 or not is_inside_tree(): return
    var drawn := vp.render_target_update_mode != SubViewport.UPDATE_DISABLED; var lim := seen_w / vp.size.x * SLIP
    for i in range(movers.size() - 1, -1, -1):
        var e: Array = movers[i]; if not is_instance_valid(e[0]): movers.remove_at(i); continue
        var q: MeshInstance3D = e[0]; if q.layers == 0 or not q.is_visible_in_tree(): continue
        var t := q.global_transform
        if not drawn and t != e[1]:
            var b: AABB = e[2]; for c in [b.position, b.end, b.get_center()]: if (t * (c as Vector3)).distance_squared_to((e[1] as Transform3D) * (c as Vector3)) > lim * lim: vp.render_target_update_mode = SubViewport.UPDATE_ONCE; drawn = true; break
            if drawn: for w in movers: if is_instance_valid(w[0]): w[1] = (w[0] as Node3D).global_transform
        elif drawn: e[1] = t
    # 物理が複数回進んでも、影を描く直前の配置だけを送る。高速移動時の追い描きも共通。
    if drawn:
        same()
        _fill()
## n の下の物を、影を落とす物・影を受ける物にする。skip の名前は落とさない(受けるだけ)
func cast(n: Node, skip := ["kcore", "in_heart", "in_gateL", "in_gateR", "halo", "in_core", "in_keel", "in_shaft", "in_gear", "in_cap", "in_lung", "in_rods", "in_rotor"]) -> void:
    if vp == null:
        return
    for q in ([n] + n.find_children("*", "GeometryInstance3D", true, false)):
        if not q is GeometryInstance3D: continue
        var m = q.material_override
        if not load("res://mega/mega_kit.gd").mine(m): continue
        m.set_shader_parameter("mega_sun_tex", vp.get_texture())
        if not String(q.name) in skip and not String(q.name).begins_with("xf_") and not q.has_meta("no_sun"): _double(q)      # 床に貼り付く細部(xf_)は、影を落とす意味が無い
func _double(q: GeometryInstance3D) -> void:
    var d: GeometryInstance3D
    if q is MultiMeshInstance3D:
        d = MultiMeshInstance3D.new(); var m: MultiMesh = q.multimesh; d.multimesh = m; var lo := thin(m.mesh)
        if tris(lo) < tris(m.mesh) * 0.8:
            d.multimesh = m.duplicate()
            d.multimesh.mesh = lo
            many.append([m, d.multimesh, d, PackedFloat32Array(), null])
    elif q is MeshInstance3D: d = MeshInstance3D.new(); d.mesh = thin(q.mesh); pairs.append([q, d, q.mesh])
    else: return
    d.name = "sd_" + String(q.name); d.material_override = ink; d.layers = BIT; d.custom_aabb = q.custom_aabb; d.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; d.set_meta("sera_no_view_edges", true); q.add_child(d); stale = true
    if WHOLE.any(func(k): return String(q.name).begins_with(k)): d.visible = false; held.append(d)
func loosen() -> void:
    for d in held: if is_instance_valid(d): d.visible = true
    held.clear()
## 同じ形の影が3つ以上ある物(油圧の筒と棒、壁の裂けた鉄板など)は、まとめ描き1回にする。影の絵を描くコマだけ描く回数が増え、1コマおきに間に合わなくなるのを防ぐ
var stale := false; var packs := []
func _pack() -> void:
    stale = false; var by := {}
    for e in pairs: if is_instance_valid(e[0]) and is_instance_valid(e[1]) and not e[1].has_meta("packed") and not e[1] in held and e[1].mesh != null: by.get_or_add(e[1].mesh, []).append(e)
    for m: Mesh in by:
        if by[m].size() < 3: continue
        var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = m; mm.instance_count = by[m].size(); mm.visible_instance_count = 0
        var n := MultiMeshInstance3D.new(); n.multimesh = mm; n.material_override = ink; n.layers = BIT; n.custom_aabb = AABB(Vector3.ONE * -400, Vector3.ONE * 800); n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; n.set_meta("sera_no_view_edges", true); add_child(n)
        for e in by[m]: e[1].set_meta("packed", true); e[1].visible = false
        packs.append({"mm": mm, "n": n, "of": by[m], "m": m})
func _fill() -> void:
    if stale: _pack()
    for e in many:      # まとめ描きの物も、影には縮めた形を使う。並びだけを元から写す
        if not is_instance_valid(e[2]) or e[2].layers == 0 or not e[2].is_visible_in_tree():
            continue
        var m: MultiMesh = e[0]; var o: MultiMesh = e[1]
        if o.instance_count != m.instance_count:
            o.instance_count = m.instance_count
            e[3] = PackedFloat32Array()
            e[4] = null
        if o.visible_instance_count != m.visible_instance_count: o.visible_instance_count = m.visible_instance_count
        if m.visible_instance_count == 0 or m.instance_count == 0:
            continue
        # 走行中も破断後も、配置を書き換えた時だけ元のバッファを読む。
        if m.has_meta(&"mega_belt_revision"):
            var revision: int = m.get_meta(&"mega_belt_revision")
            if e[4] != null and e[4] == revision: continue
            e[4] = revision
        # 写しを書き替えるのはここだけ。比較のために写しのバッファまで読み戻さない。
        var b := m.buffer
        if e[3] != b:
            o.buffer = b
            e[3] = b
    for g in packs:
        var i := 0; var l: Array = g.of; var mm: MultiMesh = g.mm
        for j in range(l.size() - 1, -1, -1):
            var e: Array = l[j]
            if not is_instance_valid(e[0]) or not is_instance_valid(e[1]): l.remove_at(j); continue
            if e[1].mesh != g.m: e[1].remove_meta("packed"); e[1].visible = true; l.remove_at(j); continue      # 壊れて形が替わった物は、1つずつに戻す
            if e[1].layers != 0 and e[0].is_visible_in_tree(): mm.set_instance_transform(i, e[0].global_transform); i += 1
        if mm.visible_instance_count != i: mm.visible_instance_count = i
        g.n.visible = i > 0
var many := []
static func tris(m: Mesh) -> int: return (m as ArrayMesh).surface_get_array_index_len(0) if m is ArrayMesh and m.get_surface_count() > 0 else 0
## 影に要るのは位置だけ。塗り分けのために分かれている角を1つにまとめると、頂点は4分の1ほどになる
static var thins := {}
static func thin(m: Mesh) -> Mesh:
    if m == null or m.get_surface_count() == 0: return m
    if m.has_meta("shade"): return m.get_meta("shade")      # 影の絵の細かさに合わせて、先に縮めてある
    var id := m.get_instance_id()
    if thins.has(id) and thins[id][0].get_ref() == m: return thins[id][1]
    var a: Array = m.surface_get_arrays(0); var b := []; b.resize(Mesh.ARRAY_MAX); b[Mesh.ARRAY_VERTEX] = a[Mesh.ARRAY_VERTEX]; b[Mesh.ARRAY_INDEX] = a[Mesh.ARRAY_INDEX]
    var st := SurfaceTool.new(); st.create_from_arrays(b, Mesh.PRIMITIVE_TRIANGLES); st.deindex(); st.index(); var o := st.commit(); thins[id] = [weakref(m), o]; return o
## 壊れて形が替わった部品は、影の写しも同じ形にする
var turn := 0
func same() -> void:
    turn = (turn + 1) % 8      # 形が替わるのは壊れた時だけなので、8コマに分けて見て回る
    for i in range(pairs.size() - 1 - turn, -1, -8):
        var a: Variant = pairs[i][0]
        if not is_instance_valid(a) or not is_instance_valid(pairs[i][1]): pairs.remove_at(i)
        elif a.mesh != pairs[i][2]: pairs[i][1].mesh = thin(a.mesh); pairs[i][2] = a.mesh
## 見ている点 at のまわり w m四方を写す。d は光の来る向き
var last := -9; var seen_at := Vector3.ZERO; var seen_w := 0.0; var seen_d := Vector3.ZERO; var seen_k := 0.0
func look(at: Vector3, w: float, d := KEY, k := 1.0, deep := 160.0) -> void:
    if vp == null:
        return
    if not on or k <= 0.0: vp.render_target_update_mode = SubViewport.UPDATE_DISABLED; last = -9; RenderingServer.global_shader_parameter_set("mega_sun_k", Vector4.ZERO); return
    # 影の絵は1コマおきに描く。描かないコマは、前の絵と、その時の置き場所をそのまま使う。速く動く物が映っている時だけ、_late() がそのコマも描く。場面が切り替わった時は、待たずに描く
    var f := Engine.get_process_frames()
    if f == last + 1 and at.distance_to(seen_at) < 3.0 and absf(w - seen_w) < 0.1 and d.normalized().dot(seen_d) > 0.9995 and absf(k - seen_k) < 0.05: vp.render_target_update_mode = SubViewport.UPDATE_DISABLED; return
    last = f; seen_at = at; seen_w = w; seen_d = d.normalized(); seen_k = k; vp.render_target_update_mode = SubViewport.UPDATE_ONCE
    var c := get_viewport().get_camera_3d()
    if c != null and c.cull_mask & BIT: c.cull_mask &= ~BIT
    var b := Basis.looking_at(-seen_d, Vector3.UP if absf(seen_d.y) < 0.98 else Vector3.FORWARD); var px := w / vp.size.x
    var l := b.inverse() * at; l = Vector3(snappedf(l.x, px), snappedf(l.y, px), l.z)      # 画素の単位で動かし、影の縁がちらつかないようにする
    cam.size = w; cam.far = deep; cam.global_transform = Transform3D(b, b * l + b.z * deep * 0.5)
    var m := Projection(Transform3D(Basis.from_scale(Vector3(1.0 / w, -1.0 / w, -1.0 / deep)), Vector3(0.5, 0.5, 0.0))) * Projection(cam.global_transform.affine_inverse())
    RenderingServer.global_shader_parameter_set("mega_sun", m); RenderingServer.global_shader_parameter_set("mega_sun_d", d.normalized()); RenderingServer.global_shader_parameter_set("mega_sun_k", Vector4(k, px, 1.0 / vp.size.x, deep))
