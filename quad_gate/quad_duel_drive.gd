extends "res://quad_gate/quad_drive.gd"
## 技の合間の足。好きな間合いと回り込む速さを、機体ごとに変える。
var ideal := 7.8
var around := 2.65
var rush := 4.2
var back := 2.2


func maneuver(at: Vector2, fighter: Vector2, delta: float) -> Vector2:
	var away := at - fighter
	space(away)
	if away.length_squared() < 0.00001:
		away = Vector2.UP
	var out := away.normalized()
	var side := Vector2(-out.y, out.x) * flank
	var off := ideal - away.length()
	return move(at, fighter, side * around * (1.0 - 0.5 * smoothstep(2.0, 7.0, absf(off))) + out * clampf(off * 0.9, -rush, back), RUN_ACCEL, delta)
