extends Node
## 落ちる影。光源から見た奥行きを1枚だけ描き、重機とガーディアンの塗り(mega.gdshader)が自分で読む。
## 影を落とす物は表示の層20に入れる。写す範囲は、いま見ている所だけ。
const BIT := 1 << 19; const KEY := Vector3(-0.45, 0.65, 0.70)
var vp := SubViewport.new(); var out_ := SubViewport.new(); var cam := Camera3D.new(); var on := true
func _init(res := 1536) -> void:
    if not Engine.has_meta("mega_sun"):
        Engine.set_meta("mega_sun", true)
        RenderingServer.global_shader_parameter_add("mega_sun", RenderingServer.GLOBAL_VAR_TYPE_MAT4, Projection())
        RenderingServer.global_shader_parameter_add("mega_sun_d", RenderingServer.GLOBAL_VAR_TYPE_VEC3, KEY.normalized())
        RenderingServer.global_shader_parameter_add("mega_sun_k", RenderingServer.GLOBAL_VAR_TYPE_VEC4, Vector4.ZERO)      # 強さ, 1画素の幅(m), 1画素(UV), 奥行き(m)
    vp.size = Vector2i(res, res); vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS; vp.msaa_3d = Viewport.MSAA_DISABLED; vp.positional_shadow_atlas_size = 0
    cam.projection = Camera3D.PROJECTION_ORTHOGONAL; cam.cull_mask = BIT; cam.near = 0.5
    var e := Environment.new(); e.background_mode = Environment.BG_COLOR; e.background_color = Color.WHITE; cam.environment = e
    vp.add_child(cam); add_child(vp)
    # 塗りは、影の絵そのものでなく写しを読む。描いている最中の絵を同じ材質が読むと、ブラウザ(WebGL)では描かれない
    out_.size = vp.size; out_.disable_3d = true; out_.render_target_update_mode = SubViewport.UPDATE_ALWAYS; add_child(out_)
    var c := TextureRect.new(); c.texture = vp.get_texture(); c.size = Vector2(res, res); c.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST; out_.add_child(c)
func _ready() -> void: cam.make_current()
## n の下の物を、影を落とす物・影を受ける物にする。skip の名前は落とさない(受けるだけ)
func cast(n: Node, skip := ["kcore", "in_heart", "in_gateL", "in_gateR", "halo", "in_core", "in_keel", "in_shaft", "in_gear", "in_cap", "in_lung", "in_rods", "in_rotor"]) -> void:
    for q in ([n] + n.find_children("*", "GeometryInstance3D", true, false)):
        if not q is GeometryInstance3D: continue
        var m = q.material_override
        if not (m is ShaderMaterial and m.shader and m.shader.resource_path.ends_with("mega.gdshader")): continue
        m.set_shader_parameter("mega_sun_tex", out_.get_texture())
        if not String(q.name) in skip and not String(q.name).begins_with("xf_"): q.layers |= BIT      # 床に貼り付く細部(xf_)は、影を落とす意味が無い
## 見ている点 at のまわり w m四方を写す。d は光の来る向き
func look(at: Vector3, w: float, d := KEY, k := 1.0, deep := 160.0) -> void:
    vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS if on and k > 0.0 else SubViewport.UPDATE_DISABLED; out_.render_target_update_mode = vp.render_target_update_mode
    if not on or k <= 0.0: RenderingServer.global_shader_parameter_set("mega_sun_k", Vector4.ZERO); return
    var b := Basis.looking_at(-d.normalized(), Vector3.UP if absf(d.normalized().y) < 0.98 else Vector3.FORWARD); var px := w / vp.size.x
    var l := b.inverse() * at; l = Vector3(snappedf(l.x, px), snappedf(l.y, px), l.z)      # 画素の単位で動かし、影の縁がちらつかないようにする
    cam.size = w; cam.far = deep; cam.global_transform = Transform3D(b, b * l + b.z * deep * 0.5)
    var m := Projection(Transform3D(Basis.from_scale(Vector3(1.0 / w, -1.0 / w, -1.0 / deep)), Vector3(0.5, 0.5, 0.0))) * Projection(cam.global_transform.affine_inverse())
    RenderingServer.global_shader_parameter_set("mega_sun", m); RenderingServer.global_shader_parameter_set("mega_sun_d", d.normalized()); RenderingServer.global_shader_parameter_set("mega_sun_k", Vector4(k, px, 1.0 / vp.size.x, deep))
