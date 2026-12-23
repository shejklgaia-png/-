extends MeshInstance3D
## World-space floor ink. One reusable surface, rebuilt only on commitment.
## Ground top is -0.045 m, grid -0.0335 m. Opaque combatants hide these lines.
const ORDER = preload("res://scripts/render_order_policy.gd")
const INK := Color(1.0, 0.18, 0.05, 0.26)
const LINE := Color(1.0, 0.64, 0.24, 0.98)
const EDGE := 0.115
const GUIDE := Color(0.23, 0.86, 1.0, 0.90)
var _drawing := ImmediateMesh.new()
var _tint := StandardMaterial3D.new()

func _init() -> void:
    name = "KiteGroundCue"
    _tint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    _tint.cull_mode = BaseMaterial3D.CULL_DISABLED
    _tint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    _tint.vertex_color_use_as_albedo = true
    _tint.vertex_color_is_srgb = true
    _tint.render_priority = ORDER.DEPTH_TESTED_EMISSIVE
    cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    mesh = _drawing
    hide()

func intensity(charge: float) -> void:
    _tint.albedo_color = Color(1.0, 1.0, 1.0, lerpf(0.68, 1.0, charge))

func _start(at: Vector3, axis: Vector3) -> void:
    position = Vector3(at.x, -0.012, at.z)
    rotation.y = atan2(axis.x, axis.z)
    _drawing.clear_surfaces()
    _drawing.surface_begin(Mesh.PRIMITIVE_TRIANGLES, _tint)
    intensity(0.0)

func _finish() -> void:
    _drawing.surface_end()
    show()

func _tri(a: Vector2, b: Vector2, c: Vector2, color: Color) -> void:
    _drawing.surface_set_color(color)
    _drawing.surface_add_vertex(Vector3(a.x, 0.0, a.y))
    _drawing.surface_add_vertex(Vector3(b.x, 0.0, b.y))
    _drawing.surface_add_vertex(Vector3(c.x, 0.0, c.y))

func _strip(a: Vector2, b: Vector2, color: Color = LINE, width: float = EDGE) -> void:
    var n := (a - b).orthogonal().normalized() * (width * 0.5)
    _tri(a-n, a+n, b+n, color)
    _tri(b+n, b-n, a-n, color)

func _arrow(z: float, size: float, color: Color) -> void:
    var tip := Vector2(0.0, z)
    _strip(tip + Vector2(-size,-size), tip, color)
    _strip(tip + Vector2(size,-size), tip, color)

# Narrow, open, segmented guide. Never used on an active hit.
func launch(at: Vector3, axis: Vector3, length: float) -> void:
    _start(at, axis)
    var z := 0.3
    while z < length:
        _strip(Vector2(0.0,z), Vector2(0.0,minf(z+0.55,length)), GUIDE, 0.08)
        z += 0.98
    _arrow(length, 0.40, GUIDE)
    _finish()

# +X is KITE's anatomical left. The triangular cap matches the nose taper.
func lane(at: Vector3, axis: Vector3, length: float, left: float, right: float, nose: float) -> void:
    _start(at, axis)
    var a := Vector2(-right, 0.0)
    var b := Vector2(left, 0.0)
    var c := Vector2(left, length)
    var d := Vector2(-right, length)
    var tip := Vector2(0.0, length+nose)
    _tri(a,b,c,INK)
    _tri(a,c,d,INK)
    _strip(a,b)
    _strip(b,c)
    _strip(d,a)
    if nose > 0.0:
        _tri(c,tip,d,INK)
        _strip(c,tip)
        _strip(tip,d)
    else:
        _strip(c,d)
    var z := 0.88
    while z < length:
        _arrow(z, minf(0.46, minf(left,right)*0.56), LINE)
        z += 1.75
    _finish()

func arc(at: Vector3, axis: Vector3, radius: float, side: int, low: float, high: float) -> void:
    _start(at, axis)
    var full := high-low >= TAU-0.001
    var count := 48 if full else 26
    var initial := Vector2(sin(low)*side, cos(low))*radius
    var prev := initial
    for i in range(1, count+1):
        var theta := lerpf(low, high, float(i)/count)
        var point := Vector2(sin(theta)*side, cos(theta))*radius
        _tri(Vector2.ZERO, prev, point, INK)
        _strip(prev, point)
        if i % 4 == 0:
            _strip(point*0.83, point)
        prev = point
    if not full:
        _strip(Vector2.ZERO, initial)
        _strip(Vector2.ZERO, prev)
        # Hook points toward the end of the swing.
        var end := initial * 0.73
        var along := Vector2(cos(low)*side, -sin(low))
        var p := end + along*0.19
        _strip(p, p + along*0.36 + end.normalized()*0.24)
        _strip(p, p + along*0.36 - end.normalized()*0.24)
    _finish()

# Impact ripple: one thin ring that opens and fades. It marks what already
# happened, so it is never drawn in the warning colours.
const RIPPLE := Color(0.86, 0.95, 1.0, 0.85)
const RIPPLE_TIME := 0.34
var _ripple := 0.0

func shock(at: Vector3, radius: float) -> void:
    _start(at, Vector3.BACK)
    var prev := Vector2(0.0, radius)
    for i in range(1, 49):
        var theta := TAU * i / 48.0
        var point := Vector2(sin(theta), cos(theta)) * radius
        _strip(prev, point, RIPPLE, 0.10)
        prev = point
    _finish()
    _ripple = RIPPLE_TIME
    advance_shock(0.0)

func advance_shock(dt: float) -> void:
    if _ripple <= 0.0:
        return
    _ripple -= dt
    if _ripple <= 0.0:
        scale = Vector3.ONE
        hide()
        return
    var u := 1.0 - _ripple / RIPPLE_TIME
    var open := lerpf(0.35, 1.0, 1.0 - pow(1.0 - u, 3.0))
    scale = Vector3(open, 1.0, open)
    _tint.albedo_color = Color(1.0, 1.0, 1.0, 1.0 - u * u)
