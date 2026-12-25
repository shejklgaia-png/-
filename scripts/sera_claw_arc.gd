extends MeshInstance3D
## 爪の指ごとに残る切り裂きの軌跡。大剣と同じ帯の材質を、細く平行に並べる。
## 実際に通った場所だけを世界座標で記録する。ヒットストップ中は止まる。
const Order = preload("res://scripts/render_order_policy.gd")
const Poses = preload("res://assets/claw/poses.gd")
const BANDS := "res://assets/wr05/radiance.png"
const SIDES := [["R"], ["L"], ["R", "L"]]
# 段ごとの、記録を始めるコマと消え終わるコマ
const BEGIN := [6.0, 6.0, 9.0]
const FINISH := [22.0, 22.0, 35.0]
const LIFE := 9.0
const WIDTH := [0.12, 0.12, 0.125]
const SMOOTH := 4
var geo := ImmediateMesh.new()
var material := ShaderMaterial.new()
var tracks := {}
var last := -1.0

func _ready() -> void:
    top_level = true
    global_transform = Transform3D.IDENTITY
    mesh = geo
    material.shader = preload("res://assets/wr05/trail.gdshader")
    material.render_priority = Order.SLASH_SURFACE
    var lut: Texture2D
    if ResourceLoader.exists(BANDS, "Texture2D"):
        lut = ResourceLoader.load(BANDS) as Texture2D
    if lut == null:
        var image := Image.new()
        if image.load_png_from_buffer(FileAccess.get_file_as_bytes(BANDS)) == OK:
            lut = ImageTexture.create_from_image(image)
    material.set_shader_parameter("bands", lut)
    cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    add_to_group("no_outline")
    set_meta("no_outline", true)
    visible = false

func clear_arc() -> void:
    visible = false
    geo.clear_surfaces()
    tracks.clear()
    last = -1.0

# lines = {"R":[途中,先端,途中,先端,…], "L":[…]}
func draw_claws(stage: int, f: float, lines: Dictionary) -> void:
    if f < BEGIN[stage] or f >= FINISH[stage]:
        if visible or not tracks.is_empty():
            clear_arc()
        return
    if f <= last + 0.0001:
        return
    last = f
    for side: String in SIDES[stage]:
        var points: PackedVector3Array = lines.get(side, PackedVector3Array())
        for i in range(0, points.size() - 1, 2):
            var key := side + str(i)
            if not tracks.has(key):
                tracks[key] = []
            var track: Array = tracks[key]
            track.append([points[i + 1], (points[i] - points[i + 1]).normalized(), f])
            while track.size() > 2 and track[1][2] < f - LIFE:
                track.pop_front()
    var fade := 1.0 - smoothstep(float(Poses.HIT[stage]) + 3.0, FINISH[stage], f)
    var drawn := false
    geo.clear_surfaces()
    for key in tracks:
        if tracks[key].size() < 2:
            continue
        if not drawn:
            geo.surface_begin(Mesh.PRIMITIVE_TRIANGLES, material)
            drawn = true
        _ribbon(tracks[key], f, WIDTH[stage] * (0.55 + 0.45 * fade), 0.95 * fade)
    if drawn:
        geo.surface_end()
    visible = drawn

func _ribbon(track: Array, f: float, width: float, power: float) -> void:
    var rows: Array = []
    for i in track.size() - 1:
        var p0: Array = track[maxi(i - 1, 0)]
        var p1: Array = track[i]
        var p2: Array = track[i + 1]
        var p3: Array = track[mini(i + 2, track.size() - 1)]
        for k in SMOOTH:
            var u := float(k) / SMOOTH
            rows.append([(p1[0] as Vector3).cubic_interpolate(p2[0], p0[0], p3[0], u),
                (p1[1] as Vector3).lerp(p2[1], u).normalized(), lerpf(p1[2], p2[2], u)])
    rows.append(track[-1])
    # 帯はいつもカメラへ向ける。真横から見ても爪あとが細く消えない。
    var camera := get_viewport().get_camera_3d()
    var eye := camera.global_position if camera != null else Vector3(0, 100, 0)
    var before: Array = []
    for i in rows.size():
        var row: Array = rows[i]
        var along: Vector3 = rows[mini(i + 1, rows.size() - 1)][0] - rows[maxi(i - 1, 0)][0]
        var across := along.cross(eye - row[0]).normalized()
        if across.is_zero_approx():
            across = row[1]
        elif across.dot(row[1]) < 0.0 and before.is_empty() or not before.is_empty() and across.dot(before[3]) < 0.0:
            across = -across
        var u := clampf(1.0 - (f - float(row[2])) / LIFE, 0.0, 1.0)
        var span := width * pow(u, 0.7)
        var edge: Vector3 = row[0] - across * 0.35 * span
        var base: Vector3 = row[0] + across * 0.65 * span
        if not before.is_empty():
            _put(before[0], before[2], 0.0, power)
            _put(before[1], before[2], 1.0, power)
            _put(edge, u, 0.0, power)
            _put(edge, u, 0.0, power)
            _put(before[1], before[2], 1.0, power)
            _put(base, u, 1.0, power)
        before = [edge, base, u, across]

func _put(p: Vector3, u: float, v: float, power: float) -> void:
    geo.surface_set_uv(Vector2(u, v))
    geo.surface_set_uv2(Vector2(power, 0.0))
    geo.surface_add_vertex(p)
