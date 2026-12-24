extends MultiMeshInstance3D
## 送風の筋。ファンから前へ扇形に流れる細い光を、1つの描画でまとめて出す。
const COUNT := 64
const TINT := Color(0.86, 0.95, 1.0, 0.55)
const SPEED := 17.0
var _seed := PackedVector3Array()


func _init() -> void:
    name = "QuartetGale"
    var bar := BoxMesh.new()
    bar.size = Vector3(0.09, 0.09, 1.0)
    var glow := StandardMaterial3D.new()
    glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    glow.albedo_color = TINT
    bar.material = glow
    multimesh = MultiMesh.new()
    multimesh.transform_format = MultiMesh.TRANSFORM_3D
    multimesh.mesh = bar
    multimesh.instance_count = COUNT
    cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    top_level = true
    hide()
    var rng := RandomNumberGenerator.new()
    rng.seed = 7
    for i in COUNT:
        _seed.append(Vector3(rng.randf_range(-1.0, 1.0), rng.randf_range(0.0, 1.0), rng.randf()))


## 筋は左右のファンの口から出て、床の扇の端まで広がりながら流れる。
func blow(from: Array[Vector3], ground: Vector3, yaw: float, reach: float, half: float, power: float, time: float) -> void:
    visible = power > 0.01
    if not visible:
        return
    global_transform = Transform3D.IDENTITY
    custom_aabb = AABB(ground - Vector3(reach + 2.0, 1.0, reach + 2.0), Vector3(2.0 * reach + 4.0, 6.0, 2.0 * reach + 4.0))
    for i in COUNT:
        var s := _seed[i]
        var a := from[i % from.size()]
        var turn := yaw + s.x * half * 0.96
        var b := ground + Vector3(sin(turn), 0.0, cos(turn)) * reach + Vector3.UP * (0.15 + s.y * 2.4)
        var way := b - a
        var far := way.length()
        var u := fposmod(time * SPEED * (0.8 + 0.4 * s.z) / far + s.z, 1.0)
        # 口の近くと端では細く短くして、急に現れたり消えたりしないようにする
        var size := sin(PI * clampf(u, 0.02, 0.98)) * power
        multimesh.set_instance_transform(i, Transform3D(
            Basis.looking_at(-way / far).scaled_local(Vector3(size, size, maxf(0.05, 2.0 * size))), a + way * u))
