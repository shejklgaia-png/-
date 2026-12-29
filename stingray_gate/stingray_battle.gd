extends "res://walker_gate/walker_battle.gd"
## エイ型の飛行機「スティングレイ」の出撃先(高架空路)。進行は walker_gate と同じ物を使い、機体、技、床を打った時の縦揺れだけをここで変える。
const StingrayActor = preload("res://stingray_gate/stingray_actor.gd")
const StingrayMoves = preload("res://stingray_gate/stingray_moves.gd")
const StingrayKinds = preload("res://stingray_gate/stingray_kinds.gd")
## 縦揺れ。大きさと止まり方は scripts/bittaran_battle.gd の STOMP_JOLT_ と同じ
const JOLT_SCREEN := 0.036
const JOLT_FAR := 0.5
const JOLT_BOUNCES := 7.5
const JOLT_DECAY := 9.0
var _jolt := 0.0
var _jolt_time := 0.0


func _init() -> void:
    # 親が用意した空の機体と技は使わない
    _actor.free()
    _moves._impact.free()
    _moves._slash.free()
    _actor = StingrayActor.new()
    _moves = StingrayMoves.new()
    (_moves as StingrayMoves).shook.connect(_start_jolt)


func _find_spec() -> Dictionary:
    return StingrayKinds.KINDS.get(kind, {})


func _build_target() -> void:
    super._build_target()
    (_actor as StingrayActor).open_eyes()


func _advance_target_motion(delta: float) -> void:
    (_moves as StingrayMoves).hurried = target_hp * 2 <= _target_health_cap()
    super._advance_target_motion(delta)


## 当たりを共通の被弾処理へ渡す。重い一撃だけは、相手を吹っ飛ばす。
func _update_enemy_fire_eligibility() -> void:
    var hits := _pending.duplicate()
    for hit in hits:
        _pending.assign([hit])
        incoming_blow = hit.get("blow", false)
        super._update_enemy_fire_eligibility()
    incoming_blow = false
    _pending.clear()


func _start_jolt(point: Vector3) -> void:
    var away := Vector2(player.global_position.x - point.x, player.global_position.z - point.z).length()
    _jolt = JOLT_SCREEN * lerpf(1.0, JOLT_FAR, smoothstep(2.0, 12.0, away))
    _jolt_time = 0.0


func _process(delta: float) -> void:
    super._process(delta)
    if _jolt <= 0.0 or camera == null:
        return
    var fading := _jolt * exp(-JOLT_DECAY * _jolt_time)
    if fading <= 0.0004:
        _jolt = 0.0
        camera.v_offset = 0.0
        return
    var screen := 2.0 * camera.global_position.distance_to(player.global_position) * tan(deg_to_rad(camera.fov) * 0.5)
    camera.v_offset = screen * fading * cos(TAU * JOLT_BOUNCES * _jolt_time)
    _jolt_time += delta
