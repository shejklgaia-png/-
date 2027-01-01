extends Node3D
## Impact Tuner B. The blade traverses 90% of 0.8 source frames in four
## 3 ms releases. The balance of the last source frame is free motion.
const HOLDS := [0.016, 0.018, 0.020, 0.028, 0.045]
const GAP := 0.003
const ORDER = preload("res://scripts/render_order_policy.gd")
const END_FX := 0.55
const POOL := 3
var duration := 0.0
var _normal_hold := 0.0
var _hold_scale := 1.0
var _starts := PackedFloat64Array()
var _pose_age := END_FX
var _physics_age := END_FX
var _ages := PackedFloat64Array()
var _instances: Array[MeshInstance3D] = []
var _paints: Array[ShaderMaterial] = []
var _next := 0


func _init() -> void:
    for hold: float in HOLDS:
        _normal_hold += hold
    _set_timing(1.0)


## Change only the five holds. The four 3 ms releases still advance motion.
func _set_timing(hold_scale: float) -> void:
    _hold_scale = hold_scale
    _starts.clear()
    duration = 0.0
    for hold: float in HOLDS:
        if not _starts.is_empty():
            duration += GAP
        _starts.append(duration)
        duration += hold * _hold_scale


## Integrate the fraction inside every window, even at 30 Hz or on a long frame.
## The render and fixed clocks must never consume each other's delta.
func _free_seconds(at: float, dt: float) -> float:
    if at >= duration:
        return dt
    var unheld := dt
    for i in HOLDS.size():
        var start := _starts[i]
        unheld -= maxf(0.0, minf(at + dt, start + float(HOLDS[i]) * _hold_scale) - maxf(at, start))
    return clampf(unheld, 0.0, dt) if unheld > 0.0000001 else 0.0


func pose_delta(dt: float) -> float:
    return _free_seconds(_pose_age, dt)


func physics_delta(dt: float) -> float:
    var unheld := _free_seconds(_physics_age, dt)
    _physics_age = minf(duration, _physics_age + dt)
    return unheld


func cancel_stop() -> void:
    _pose_age = duration
    _physics_age = duration


func remaining() -> float:
    return maxf(0.0, duration - _pose_age)


func begin(at: Vector3, sweep: Vector3, camera: Camera3D, hold_seconds: float = 0.0) -> void:
    # Timed hits are distinct physics events even if the render clock lags.
    # Ordinary simultaneous contacts still share a single pause.
    if hold_seconds > 0.0 or _pose_age >= duration:
        var factor := hold_seconds / _normal_hold if hold_seconds > 0.0 else 1.0
        if factor != _hold_scale:
            _set_timing(factor)
        _pose_age = 0.0
        _physics_age = 0.0
    if camera == null or _instances.is_empty():
        return
    var k := _next
    _next = (_next + 1) % POOL
    var toward := camera.global_basis.z.normalized()
    var tangent := sweep.slide(toward)
    if tangent.length_squared() < 0.00001:
        tangent = camera.global_basis.x * 0.48 - camera.global_basis.y
    var x := tangent.normalized()
    var piece := _instances[k]
    piece.global_transform = Transform3D(Basis(x, toward.cross(x), toward), at + toward * 0.045)
    var gravity := Vector2(x.y, piece.global_basis.y.y) * -6.0
    _paints[k].set_shader_parameter("fall", gravity)
    _paints[k].set_shader_parameter("travel", clampf(tangent.length() * 0.72, 0.04, 0.44))
    _paints[k].set_shader_parameter("age", 0.0)
    _ages[k] = 0.0
    piece.visible = true


func advance(dt: float) -> void:
    _pose_age = minf(duration, _pose_age + dt)
    for i in _instances.size():
        if _ages[i] >= END_FX:
            continue
        _ages[i] += dt
        if _ages[i] >= END_FX:
            _instances[i].visible = false
        else:
            _paints[i].set_shader_parameter("age", _ages[i])


## One prebuilt surface per live contact. Birth, drag and gravity use real
## time even while the rig is stopped. No per-particle scene nodes.
const PAINT := """
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform float age = 0.0;
uniform float travel = 0.2;
uniform vec2 fall = vec2(0.0, -6.0);
varying float heat;
void vertex() {
    float t = clamp(age - CUSTOM0.z, 0.0, CUSTOM0.w);
    float life = max(0.0, 1.0 - t / CUSTOM0.w);
    float s = max(t - VERTEX.x * CUSTOM1.w, 0.0);
    vec2 ray = CUSTOM0.xy;
    vec2 side = vec2(-ray.y, ray.x);
    float reach = (1.0 - exp(-7.0 * s)) * CUSTOM1.x / 7.0;
    vec2 pos = vec2(CUSTOM1.z * travel, 0.0) + ray * reach + fall * s * s;
    pos += side * VERTEX.y * CUSTOM1.y * (0.18 + 0.82 * life);
    heat = step(CUSTOM0.z, age) * min(1.0, life * 4.5);
    VERTEX = vec3(pos, VERTEX.z);
}
void fragment() {
    ALBEDO = COLOR.rgb;
    ALPHA = COLOR.a * heat;
}
"""


func _ready() -> void:
    var shader := Shader.new()
    shader.code = PAINT
    var shape := _make_sparks()
    for i in POOL:
        var piece := MeshInstance3D.new()
        piece.name = "ContactSparks%d" % i
        piece.top_level = true
        piece.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
        piece.mesh = shape
        piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        piece.custom_aabb = AABB(Vector3(-4, -4, -0.2), Vector3(8, 8, 0.4))
        var paint := ShaderMaterial.new()
        paint.shader = shader
        paint.render_priority = ORDER.HIT_SPARKS
        piece.material_override = paint
        piece.visible = false
        add_child(piece)
        _instances.append(piece)
        _paints.append(paint)
        _ages.append(END_FX)


func _make_sparks() -> ArrayMesh:
    var kit := SurfaceTool.new()
    kit.begin(Mesh.PRIMITIVE_TRIANGLES)
    kit.set_custom_format(0, SurfaceTool.CUSTOM_RGBA_FLOAT)
    kit.set_custom_format(1, SurfaceTool.CUSTOM_RGBA_FLOAT)
    var dice := RandomNumberGenerator.new()
    dice.seed = 1620182845
    for i in HOLDS.size():
        var progress := float(i) * 0.225
        for j in 36:
            # Eight short rays punctuate each stop. Stagger all remaining
            # births across the hold instead of restarting earlier particles.
            var hot := j < 8
            var born := _starts[i] + (0.0 if hot else (j - 8) * float(HOLDS[i]) / 28.0)
            var life := dice.randf_range(0.036, 0.068) if hot else dice.randf_range(0.13, 0.36)
            var angle := dice.randf_range(-0.98, 0.98)
            if hot or j % 3 == 0:
                angle = dice.randf_range(-PI, PI)
            var speed := dice.randf_range(4.0, 8.0) if hot else dice.randf_range(5.0, 16.0)
            var width := dice.randf_range(0.023, 0.047) if hot else dice.randf_range(0.007, 0.021)
            var lag := life if hot else dice.randf_range(0.017, 0.046)
            kit.set_custom(0, Color(cos(angle), sin(angle), born, life))
            kit.set_custom(1, Color(speed, width, progress, lag))
            for v: Vector2 in [Vector2.ZERO, Vector2(0.22, 1), Vector2.RIGHT, Vector2.ZERO, Vector2.RIGHT, Vector2(0.22, -1)]:
                kit.set_color(Color(1.0, 0.98, 0.76, 1.0) if v.x == 0.0 else (
                    Color(1.0, 0.30, 0.025, 0.12) if v.x == 1.0 else Color(1.0, 0.71, 0.19, 0.95)))
                kit.add_vertex(Vector3(v.x, v.y, 0.0))
    return kit.commit()
