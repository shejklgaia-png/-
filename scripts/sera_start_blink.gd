extends RefCounted
## 「Tap to Start」の点滅。タイトル画面とオープニングで同じ調子にする。
const PERIOD := 1.5
const LOW := 0.08

## seconds は、出し始めてからの秒。0から現れて、明るい・暗いをゆっくり繰り返す。
static func alpha(seconds: float) -> float:
    if seconds <= 0.0:
        return 0.0
    return lerpf(LOW, 1.0, 0.5 - 0.5 * cos(TAU * seconds / PERIOD)) * smoothstep(0.0, 0.2, seconds)
