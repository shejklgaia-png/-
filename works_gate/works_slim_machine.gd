extends RefCounted
## 攻撃の速さ・連係・中断に追従する。戦闘の時計や乱数は変更しない。
const Gun = preload("res://scripts/bittaran_railgun.gd")
const Timing = preload("res://scripts/bittaran_r5_timing.gd")
const Pose = preload("res://scripts/bittaran_r5_pose_controller.gd")
const Sound = preload("res://works_gate/works_slim_sound.gd")
const WINDUP := {"stomp": "raise", "kick": "fold", "sweep": "swing_load"}
const BLOW := {"stomp": "plunge", "kick": "flick", "sweep": "arc"}
var se: Sound
var _attack := ""
var _t := -1.0
var _returning := false
var _phase := ""
var _open := ""
var _down := -1.0
var _defeat := -1.0
var _gun := 0.0
var _head := Vector2.ZERO
var _extension := 0.0
var _feet := 0
var _moving := false
var _last_clip := ""


func _init(sound: Sound) -> void:
    se = sound


func attack(frame: Dictionary) -> void:
    if frame.is_empty():
        _attack = ""
        _phase = ""
        _t = -1.0
        return
    var leg := str(frame.get("id", ""))
    var kind := str(frame.get("kind", ""))
    var key := leg + kind
    var pose: Dictionary = frame.get("r5", {})
    var t := float(pose.get("t", frame.get("time", 0.0)))
    if key != _attack or t < _t:
        # 次の脚の構えが、前の脚の引き戻しと重なる場合。
        if _attack != "" and not _returning:
            se.one("return", -15.0)
        _attack = key
        _t = -1.0
        _returning = false
        _phase = ""
        se.one("brace", -13.0, 0.9 if leg.begins_with("leg_r") else 1.0)
    if not pose.is_empty():
        var pitch := 0.93 if leg.ends_with("l") else 1.04
        if _t < float(pose.lift) and t >= float(pose.lift):
            se.one(WINDUP[kind], -9.0, pitch)
        if _t < float(pose.lock) and t >= float(pose.lock):
            se.one("aim", -10.0, pitch)
        if _t < float(pose.blow) and t >= float(pose.blow):
            se.one(BLOW[kind], -8.0, pitch)
        if _t < float(pose.hit_end) and t >= float(pose.hit_end):
            se.one("brake_boss", -13.0, pitch)
        if _t < float(pose.release) and t >= float(pose.release):
            se.one("return", -11.0, pitch)
            _returning = true
        if _open == "" and _t < float(pose.home) and t >= float(pose.home):
            se.one("shut", -16.0, pitch)
    else:
        # 代替モデルでも、構えから振り戻しまで実際の段階を拾う。
        var phase := str(frame.get("phase", ""))
        if phase != _phase:
            match phase:
                "entry", "windup":
                    se.one(WINDUP[kind], -10.0)
                "strike":
                    se.one(BLOW[kind], -8.0)
                "hold":
                    se.one("brake_boss", -13.0)
                "recovery":
                    se.one("return", -11.0)
                    _returning = true
            _phase = phase
    _t = t


func railgun(t: float, delta: float) -> void:
    # 球・発射・ビーム本体は砲側の既存チャンネルで鳴る。ここは充填灯、砲座、絞り込み、排熱。
    if t < _gun:
        if t <= 0.0 and _gun >= Gun.FLASH_START - 0.32:
            se.one("discharge", -12.0)
            se.one("return", -15.0)
        _gun = 0.0
    var fill := clampf(t / Gun.WAIT_SECONDS, 0.0, 1.0)
    se.looping("fill", t > 0.0 and t < Gun.FLASH_START, -36.0 + 10.0 * fill, 0.66 + 0.44 * fill, delta)
    if _gun < Gun.FLASH_START - 0.32 and t >= Gun.FLASH_START - 0.32:
        se.one("mount", -9.0)
    if _gun < Gun.FLASH_SHRINK_START and t >= Gun.FLASH_SHRINK_START:
        se.one("pin", -10.0)
    if _gun < Gun.BEAM_END and t >= Gun.BEAM_END:
        se.one("discharge", -9.0)
    if _gun < Gun.BEAM_END + 0.30 and t >= Gun.BEAM_END + 0.30:
        se.one("return", -12.0, 1.14)
    _gun = t


func motion(pose: Pose, open_leg: String, down: float, defeat: float, frozen: bool, delta: float) -> void:
    var upright := down < 0.0 and defeat < 0.0 and not frozen
    var clip := pose.previous_clip
    var walking := upright and clip in Pose.GAITS
    var turning := walking and clip != "Approach"
    if walking and _last_clip != clip:
        se.one("brace", -14.0, 0.91 if turning else 1.08)
    elif not walking and _moving and upright:
        se.one("brake_boss", -14.0)
    _moving = walking
    _last_clip = clip
    # 足が地面を離れた時点。接地は親の足跡と同じイベント。
    var feet := 0
    var length_sum := 0.0
    for i in 4:
        var code: String = Pose.FOOT_ORDER[i]
        if walking and pose.landing.has(code):
            feet |= 1 << i
            if (_feet & (1 << i)) == 0:
                se.one("stride", -18.0, 0.92 + i * 0.05)
        length_sum += float(pose.stretched.get(code, 0.0))
    _feet = feet
    var extension_rate := absf(length_sum - _extension) / maxf(0.001, delta)
    _extension = length_sum
    var aim := Vector2(pose.head_yaw, pose.head_pitch)
    var speed := aim.distance_to(_head) / maxf(0.001, delta)
    _head = aim
    var tracking := upright and speed > 0.052 and pose.look_weight > 0.0
    var lifting := down >= Timing.DOWN_HOLD and down < Timing.DOWN_END
    var working := upright and (_attack != "" or extension_rate > 0.12)
    var turret := _gun >= Gun.FLASH_START and _gun < Gun.BEAM_END + Gun.RETURN_SECONDS
    se.looping("idle", defeat < 0.0 and not frozen, -26.0 if upright else -31.0, 1.08 if walking else (0.94 if upright else 0.7), delta)
    se.looping("drive", walking and not turning, -19.0, 1.02, delta)
    se.looping("turn", turning, -18.0, 0.92 if clip == "Turn" else 1.08, delta)
    se.looping("focus", tracking or turret, -24.0, 0.8 + minf(0.45, speed * 0.34), delta)
    se.looping("piston", working or lifting, -19.0 if lifting else -22.0, 0.86 + minf(0.42, extension_rate * 0.1), delta)
    if _open != open_leg:
        if _open != "" and upright:
            se.one("shut", -12.0)
        if open_leg != "":
            se.one("open", -10.0)
        _open = open_leg
    if down >= 0.0:
        if _down < 0.0 or down < _down - 0.01:
            se.one("sag", -11.0)
        if _down < Timing.DOWN_HOLD and down >= Timing.DOWN_HOLD:
            se.one("recover_boss", -8.0)
    elif _down >= 0.0 and upright:
        se.one("brace", -12.0)
    _down = down
    if defeat >= 0.0:
        # 横たわったままの撃破は途中の姿勢から始まる。胴の落下音は実接地側だけで扱う。
        if _defeat < 0.0:
            se.one("death", -5.0)
            _defeat = Timing.DEFEAT_LYING if defeat >= Timing.DEFEAT_LYING else 0.0
        if _defeat < 0.52 and defeat >= 0.52:
            se.one("spark", -11.0)
        if _defeat < 1.05 and defeat >= 1.05:
            se.one("sag", -9.0)
        if _defeat < 2.90 and defeat >= 2.90:
            se.one("dying", -10.0)
        if _defeat < 4.60 and defeat >= 4.60:
            se.one("off", -12.0)
    _defeat = defeat
