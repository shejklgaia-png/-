extends "res://walker_gate/walker_battle.gd"
## 重装二脚「ブルワーク」(高さ7m)の出撃先。進行は walker_gate と同じ物を使い、機体、技、床を打った時の縦揺れだけをここで変える。
const BulwarkActor = preload("res://bulwark_gate/bulwark_actor.gd")
const BulwarkMoves = preload("res://bulwark_gate/bulwark_moves.gd")
const BulwarkKinds = preload("res://bulwark_gate/bulwark_kinds.gd")
## 踏みつけの縦揺れ。大きさと止まり方は scripts/bittaran_battle.gd の STOMP_JOLT_ と同じ
const JOLT_SCREEN := 0.036
const JOLT_FAR := 0.5
const JOLT_BOUNCES := 7.5
const JOLT_DECAY := 9.0
## 撃破で横倒しになった体を画面に収めるための、体の端の部品と、その周りの余白
const ENDS := ["Head", "Pod_L", "Pod_R", "Hips", "Foot_L", "Foot_R"]
const ROOM := 1.3
var _jolt := 0.0
var _jolt_time := 0.0


func _init() -> void:
    # 親が用意した空の機体と技は使わない
    _actor.free()
    _moves._impact.free()
    _moves._slash.free()
    _actor = BulwarkActor.new()
    _moves = BulwarkMoves.new()
    (_moves as BulwarkMoves).shook.connect(_start_jolt)


func _find_spec() -> Dictionary:
    return BulwarkKinds.KINDS.get(kind, {})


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


## 撃破。右へ横倒しになって元の場所から離れるので、画面と足元の影を、倒れていく体に付いて行かせる。
func _sample() -> void:
    super._sample()
    if not _falling:
        return
    _corners.clear()
    for joint: String in ENDS:
        var at := _actor.point(joint) - target.global_position
        for x in [-ROOM, ROOM]:
            for y in [-ROOM, ROOM]:
                _corners.append(at + Vector3(x, y, 0.0))
    # 自機も一緒に収める
    var me := player.global_position - target.global_position
    for x in [-ROOM, ROOM]:
        for y in [0.0, 2.0]:
            _corners.append(Vector3(me.x + x, y - TARGET_BASE_HEIGHT, me.z))
    if target_floor_mark != null:
        var middle := _middle()
        var down := _toppled()
        var spot := target.position.lerp(target.position + Vector3(middle.x, 0.0, middle.y), down)
        target_floor_mark.position = Vector3(spot.x, -0.026, spot.z)
        target_floor_mark.scale = (_spec.mark as Vector3).lerp(Vector3(5.6, 1.0, 3.2), down)


## 倒れ終わるまでの進み(0〜1)。
func _toppled() -> float:
    return smoothstep(0.9, 1.95, _moves.clip_time)


## 倒れていく体の真ん中(機体の置き場所から見た x, z)。
func _middle() -> Vector2:
    var low := Vector2.INF
    var high := -Vector2.INF
    for joint: String in ENDS:
        var at := _actor.point(joint) - target.global_position
        low = low.min(Vector2(at.x, at.z))
        high = high.max(Vector2(at.x, at.z))
    return (low + high) * 0.5


func _desired_camera_follow_focus_xz() -> Vector2:
    var focus := super._desired_camera_follow_focus_xz()
    if not _falling:
        return focus
    var body := Vector2(target.global_position.x, target.global_position.z) + _middle()
    var me := Vector2(camera_player_render_position.x, camera_player_render_position.z)
    return focus.lerp((body + me) * 0.5, _toppled())
