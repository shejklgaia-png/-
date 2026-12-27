extends RefCounted
## Runs one group of animation at its own rate inside a faster render loop.
## No time is lost: each due step returns all the real time since the last one.
var _period: float = 0.0
var _due: float = 0.0
var _pending: float = 0.0


func _init(rate: int = 0) -> void:
    _period = 1.0 / float(rate) if rate > 0 else 0.0


func reset() -> void:
    _due = 0.0
    _pending = 0.0


## Seconds to advance now, or 0.0 when this render frame should be skipped.
func step(delta: float) -> float:
    var elapsed: float = maxf(0.0, delta)
    _pending += elapsed
    _due += elapsed
    # Pick the render frame nearest to the deadline. A strict comparison would
    # drop every other 60 Hz frame whenever a delta lands just under 1/60 s.
    if _due + elapsed * 0.5 < _period:
        return 0.0
    _due = clampf(_due - _period, -_period * 0.5, _period * 0.5)
    var ready: float = _pending
    _pending = 0.0
    return ready
