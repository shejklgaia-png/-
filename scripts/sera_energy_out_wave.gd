extends RefCounted
## ENが切れた時に、機体の体の形に沿って上から下へ通る、黄色とグレーの尖った波。
## 今見えている機体のパーツと武器へ material_overlay で重ね、終わったら外す。見た目だけで、ENや動きには触れない。

const RENDER_ORDER = preload("res://scripts/render_order_policy.gd")
const SHADER = preload("res://shaders/sera_energy_out_wave.gdshader")
const BODY_SLOTS: Array[String] = ["head", "torso", "arms", "legs", "booster"]
const HELD_SLOTS: Array[String] = ["weapon_r", "weapon_l"]
const SECONDS := 0.80        # 頭の先から入って、足元へ抜けるまで
const LAYER := 0.28          # 黄色とグレーの層1枚の高さ(m)。シェーダーの初期値と同じ
const LAYERS := 4            # 層の枚数(黄、グレー、黄、グレー)
const SPIKE := 0.28          # 尖った歯の高さ(m)
const SLIP := 0.6            # 通る間に、歯が横へずれる量(歯1つ=1)
const FALLBACK_HEIGHT := 1.9

var elapsed := -1.0          # 0以上の間だけ出ている
var _height := FALLBACK_HEIGHT
var _pieces: Array[MeshInstance3D] = []
var _paint: ShaderMaterial


func active() -> bool:
    return elapsed >= 0.0


func start(rig: Node3D) -> void:
    stop(rig)
    if _paint == null:
        _paint = ShaderMaterial.new()
        _paint.shader = SHADER
        _paint.render_priority = RENDER_ORDER.ENERGY_OUT_WAVE
    var foot: float = rig.global_position.y
    _height = 0.0
    for slot in BODY_SLOTS + HELD_SLOTS:
        for piece: MeshInstance3D in rig.call("get_equipment_visible_meshes", slot):
            _pieces.append(piece)
            # 中に子の部品を持つ機体(ネオンの内壁など)も、同じ波にする
            for inner: MeshInstance3D in piece.find_children("*", "MeshInstance3D", true, false):
                _pieces.append(inner)
            if slot in BODY_SLOTS and piece.mesh != null:
                _height = maxf(_height, (piece.global_transform * piece.get_aabb()).end.y - foot)
    if _height < 0.5:
        _height = FALLBACK_HEIGHT
    elapsed = 0.0
    _place(rig)
    for piece in _pieces:
        piece.material_overlay = _paint
    rig.call("sync_shoulder_relay_overlay")


func advance(rig: Node3D, delta: float) -> void:
    if elapsed < 0.0:
        return
    elapsed += maxf(delta, 0.0)
    if elapsed >= SECONDS:
        stop(rig)
    else:
        _place(rig)


func stop(rig: Node3D) -> void:
    if elapsed < 0.0:
        return
    elapsed = -1.0
    for piece in _pieces:
        if is_instance_valid(piece) and piece.material_overlay == _paint:
            piece.material_overlay = null
    _pieces.clear()
    rig.call("sync_shoulder_relay_overlay")


## 頭の先から、最後の層が足元を抜けるまで、同じ速さで下ろす。
func _place(rig: Node3D) -> void:
    var way := clampf(elapsed / SECONDS, 0.0, 1.0)
    _paint.set_shader_parameter("origin", rig.global_position)
    _paint.set_shader_parameter("front", lerpf(_height - SPIKE * 0.5, -LAYER * LAYERS - SPIKE, way))
    _paint.set_shader_parameter("slip", way * SLIP)
