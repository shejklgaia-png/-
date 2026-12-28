extends RefCounted
## ノーマル3段の時計。行0は構え、1行目からが動きで、1行が60分の1秒。
## ここで決めるのは、どの行で段が終わるかだけ。姿勢は変えない。
const SOURCE_FPS := 60.0
const START := [1, 28, 67]
const END := [28, 67, 138]

static func default_duration(stage: int) -> float:
    return float(END[stage] - START[stage]) / SOURCE_FPS

static func duration(stage: int, fps: float) -> float:
    return default_duration(stage)*SOURCE_FPS/fps

static func frame_for_time(stage: int, seconds: float, fps: float) -> float:
    return clampf(float(START[stage]) + seconds*fps, float(START[stage]), float(END[stage]))

static func time_for_frame(stage: int, marker: float, fps: float) -> float:
    return clampf((marker - float(START[stage]))/fps, 0.0, duration(stage,fps))
