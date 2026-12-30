extends MeshInstance3D
## 十字の光。遠くから来る技の始まりと、錐揉みが来る側を、短く光って知らせる。音を切っていても分かる合図。
const Shots = preload("res://quartet_gate/quartet_shots.gd")
const LIFE := 0.30
var _left := 0.0
var _wide := 1.0
var _follow: Node3D
var _flash := ImmediateMesh.new()

func _init() -> void:
    name = "KiteGlint"
    top_level = true
    cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
    set_meta(&"sera_skip_common_id_outline", true)
    var paint := Shots.light(Color.WHITE, true)
    paint.vertex_color_use_as_albedo = true
    paint.vertex_color_is_srgb = true
    paint.cull_mode = BaseMaterial3D.CULL_DISABLED
    paint.no_depth_test = true
    mesh = _flash
    for layer: Array in [[1.0, 0.085, Color(0.70, 0.86, 0.94, 0.55)], [0.72, 0.042, Color(1, 1, 1, 0.85)]]:
        _flash.surface_begin(Mesh.PRIMITIVE_TRIANGLES, paint)
        for k in 4:
            var way := Vector3.RIGHT.rotated(Vector3.BACK, k * PI * 0.5)
            var side := way.rotated(Vector3.BACK, PI * 0.5)
            var long: float = layer[0] * (1.0 if k % 2 == 0 else 0.62)
            for e: float in [-1.0, 1.0]:
                _flash.surface_set_color(layer[2])
                _flash.surface_add_vertex(Vector3.ZERO)
                _flash.surface_set_color(layer[2])
                _flash.surface_add_vertex((way + side * e) * float(layer[1]) * 1.6)
                _flash.surface_set_color(Color(layer[2], 0.0))
                _flash.surface_add_vertex(way * long)
        _flash.surface_end()
    hide()

func flash(at: Vector3, wide: float, follow: Node3D = null) -> void:
    _left = LIFE
    _wide = wide
    _follow = follow
    global_position = at
    show()

func advance(dt: float, camera: Camera3D) -> void:
    if _left <= 0.0:
        return
    _left -= dt
    if _left <= 0.0 or camera == null:
        hide()
        return
    if _follow != null and is_instance_valid(_follow):
        global_position = _follow.global_position
    var u := 1.0 - _left / LIFE
    var grow := smoothstep(0.0, 0.22, u) * (1.0 - smoothstep(0.45, 1.0, u))
    global_basis = camera.global_basis.orthonormalized() * Basis(Vector3.BACK, 0.25 - 0.5 * u) * Basis.from_scale(Vector3.ONE * maxf(0.001, _wide * grow))
