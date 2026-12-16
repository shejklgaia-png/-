## Attach to an AudioStreamPlayer that survives the handoff.
extends AudioStreamPlayer
var op: AudioStreamOggVorbis = preload("res://opening/audio/phase_lock_r03/phase_op.ogg")
var fight: AudioStreamOggVorbis = preload("res://opening/audio/phase_lock_r03/phase_battle.ogg")
const INTRO := 6.0
const CYCLE := 60.0
var fighting := false
var _fade: Tween
var _level := 0.0
func _ready() -> void:
    _level = volume_db
    op.loop = false
    fight.loop = true
    fight.loop_offset = INTRO

func _cancel_fade() -> void:
    if _fade != null and _fade.is_valid():
        _fade.kill()
    _fade = null
    volume_db = _level

func start_opening(from_seconds := 0.0) -> void:
    _cancel_fade()
    fighting = false
    stream = op
    play(clampf(from_seconds, 0.0, op.get_length() - 0.01))

## Trigger on gameplay activation, even after an opening skip.
func enter_battle() -> void:
    if fighting and playing:
        return
    _cancel_fade()
    fighting = true
    stream = fight
    play(0.0)

func end_battle(seconds := 0.42) -> void:
    if _fade != null and _fade.is_valid():
        return
    fighting = false
    if not playing or seconds <= 0:
        stop()
        return
    _fade = create_tween()
    _fade.tween_property(self, "volume_db", -55.0, seconds).set_trans(Tween.TRANS_QUAD)
    _fade.tween_callback(stop)
