extends "res://scripts/bittaran_ground_fx.gd"
## 床を打つ技の、白い衝撃と割れる床。ビットタラン戦の部品を、丸い範囲・好きな高さ・傾いた床でも使えるようにした物。
## 白い縁は、実際に当たる所の端(当たる半径+自機の体)で止まる。見せるだけで、当たりは持たない。
const BASE := 3.35
var tones: Array = STONES
var _cs := 1.0

func _init() -> void:
    sole = Vector2(BASE, BASE) * 0.46; reach = Vector2(BASE, BASE)

func _ready() -> void:
    super()
    # 四角い縁を、丸い縁へ
    var a: Array = _wave.mesh.surface_get_arrays(0); var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]; var c: PackedColorArray = a[Mesh.ARRAY_COLOR]; var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
    for i in v.size():
        var w := Vector2.from_angle(uv[i].x * TAU); v[i] = Vector3(w.x * reach.x, 0, w.y * reach.y); var s := w * sole.x / (reach.x * 1.5); c[i] = Color(s.x * 0.5 + 0.5, s.y * 0.5 + 0.5, 0.0)
    a[Mesh.ARRAY_VERTEX] = v; a[Mesh.ARRAY_COLOR] = c
    var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a); m.surface_set_material(0, _wave_paint); _wave.mesh = m
    set_meta("sera_no_view_edges", true)
    for q in get_children(): q.set_meta("sera_no_view_edges", true)

func paint(dust: Color, chips: Array) -> void:
    tones = chips; _dust_paint.set_shader_parameter("lit", dust.lightened(0.30)); _dust_paint.set_shader_parameter("mid", dust); _dust_paint.set_shader_parameter("dark", dust.darkened(0.28))
    _crack_paint.set_shader_parameter("lip", dust.darkened(0.30))

func busy() -> bool: return _crack.visible

## 床を打つ。at=打った所(床の上、上向きの面)、r=当たる半径、edge=白い縁を出すか(当たりの無い衝撃には出さない)
func slam(at: Transform3D, r: float, edge := true) -> void:
    var cam := get_viewport().get_camera_3d(); var near_ := (cam.global_position - at.origin) * Vector3(1, 0, 1) if cam != null else Vector3.ZERO; var hide_ := 1.0 - smoothstep(9.0, 20.0, near_.length()); near_ = near_.normalized()
    reset()
    _next = 0
    global_transform = at.orthonormalized(); var k := (r + 0.35) / BASE; var lo := maxf(0.62, k)
    _wave.transform = Transform3D(Basis.from_scale(Vector3(k, lo * 1.5, k)), Vector3.ZERO); _wave_paint.set_shader_parameter("drift", Vector2.ZERO); _crack.transform = Transform3D(Basis.from_scale(Vector3(k * 0.86, 1, k * 0.86)), Vector3.UP * 0.02)
    _wave_age = 0.0; _wave_paint.set_shader_parameter("age", 0.0); _crack_paint.set_shader_parameter("age", 0.0); _wave.visible = true; _crack.visible = true
    if not edge: _wave.transform = Transform3D(Basis.from_scale(Vector3.ONE * 0.0001), Vector3.DOWN)
    var rim := sole.x * k; var out := reach.x * k; var b := global_basis
    for i in 34:
        var w := Vector3.FORWARD.rotated(Vector3.UP, TAU * (i + _dice.randf() * 0.7) / 34.0)
        var f := smoothstep(0.0, 0.7, (b * w).dot(near_)) * hide_      # カメラの側へ流れる土けむりは、低く薄くして、セラを隠さない。白い縁はそのまま
        if f > 0.6 and i % 2 == 0: continue
        _puff(w * rim * _dice.randf_range(0.8, 1.15) + Vector3.UP * lerpf(0.14, 0.05, f), b * w * _dice.randf_range(2.6, 7.2) * lo * (1.0 - 0.3 * f), lerpf(0.2, 0.05, f), _dice.randf_range(0.42, 0.86) * lo * (1.0 - 0.58 * f), _dice.randf_range(0.42, 0.95) * (1.0 - 0.35 * f), _dice.randf_range(0.0, 0.04))
    # 一撃分は先頭から連続している。共通の128枠のうち空いている枠を送らない。
    _dust.multimesh.visible_instance_count = _live
    for i in 34:
        var w := Vector3.FORWARD.rotated(Vector3.UP, _dice.randf() * TAU)
        _bits.append({"at": w * rim + Vector3.UP * 0.1, "speed": w * _dice.randf_range(1.2, 5.2) * lo + Vector3.UP * _dice.randf_range(3.0, 7.6), "size": _dice.randf_range(0.14, 0.38) * lo, "age": 0.0, "turn": _dice.randf() * TAU,
            "axis": Vector3(_dice.randfn(), _dice.randfn(), _dice.randfn() + 0.01).normalized(), "tone": tones[_dice.randi() % tones.size()]})
    for i in 17:
        var w := Vector3.FORWARD.rotated(Vector3.UP, TAU * (i + _dice.randf() * 0.5) / 17.0)
        _slabs.append({"at": w * out * _dice.randf_range(0.70, 0.92), "out": w, "size": _dice.randf_range(0.44, 0.78) * lo, "lift": _dice.randf_range(0.45, 0.85), "age": 0.0, "tone": tones[_dice.randi() % tones.size()]})
