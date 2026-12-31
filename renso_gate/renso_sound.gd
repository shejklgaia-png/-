extends "res://works_gate/works_slim_sound.gd"
## ドレッドノート。車体の低い動力音、脚の油圧、砲座旋回、子機、接地した滑りは別の負荷で回す。
const LOOPS := ["diesel", "hydraulics", "traverse", "drones", "skid"]
const HITS := {
	"cannon": -5.0, "light": -8.0, "gun": -15.0, "mortar": -8.0, "blast": -8.0,
	"stomp": -8.0, "step": -13.0, "spade": -10.0, "sweep": -11.0, "latch": -14.0,
	"load": -11.0, "servo": -17.0, "launch": -14.0, "charge": -15.0, "ray": -11.0,
	"whistle": -13.0, "steam": -10.0, "crash": -7.0, "recoil": -11.0, "ram": -8.0,
	"jump": -10.0, "peel": -11.0, "tear": -7.0, "arc": -17.0, "crack": -13.0,
	"pursue": -9.0, "core": -5.0, "vent": -12.0, "strike": -12.0, "dock": -15.0,
	"pull": -12.0, "clatter": -13.0, "salvo": -6.0, "ricochet": -16.0
}
## 同時の斉射、対角脚、散った破片は束ねる。機銃の発射間隔(0.042秒)は刻みを残す。
const GAP := {"gun": 0.020, "charge": 0.12, "arc": 0.17, "ricochet": 0.095,
	"clatter": 0.065, "blast": 0.052, "servo": 0.08, "latch": 0.07, "dock": 0.045}
var _clock := 0.0
var _next_at := {}
var _range_db := 0.0
var _yaw := 0.0
var _guns := Vector2.ZERO
var _started := false
var _spin := 0.0
var _dice := RandomNumberGenerator.new()


func _ready() -> void:
	_dice.randomize()
	_prepare_bank("res://renso_gate/se/", LOOPS, HITS.keys())


func cue(key: String, shift: float, pitch: float) -> void:
	if not active or _clock < float(_next_at.get(key, -1.0)):
		return
	_next_at[key] = _clock + float(GAP.get(key, 0.034))
	# 着弾や子機の光、盾割れの合図には、敵本体までの距離による減衰を掛けない。
	var db := float(HITS[key]) + shift
	if key not in ["blast", "whistle", "ray", "crack", "pursue", "ricochet"]:
		db += _range_db
	one(key, db, pitch * _dice.randf_range(0.965, 1.035))


func tick(dt: float, distance: float, yaw: float, valves: Dictionary, pumping: bool,
		scraping: bool, bits: int, furious: bool, running: bool) -> void:
	if not active:
		return
	_clock += dt
	_range_db = -5.0 * smoothstep(4.0, 21.0, distance)
	var guns := Vector2(float(valves["L.el"]), float(valves["R.el"]))
	var speed := 0.0
	if _started:
		var degrees := absf(rad_to_deg(angle_difference(_yaw, yaw)))
		speed = maxf(degrees, guns.distance_to(_guns) * 0.65) / maxf(dt, 0.001)
	_yaw = yaw
	_guns = guns
	_started = true
	_spin = move_toward(_spin, clampf(speed / 90.0, 0.0, 1.0), 7.0 * dt)
	var load_factor := (0.12 if furious else 0.0) + (0.11 if pumping else 0.0)
	looping("diesel", running, -22.0 + _range_db, 0.91 + load_factor, dt)
	looping("hydraulics", running and pumping, -19.0 + _range_db, 0.85 + load_factor, dt)
	looping("traverse", running and _spin > 0.035, -23.0 + 5.0 * _spin + _range_db, 0.72 + 0.60 * _spin, dt)
	looping("drones", running and bits > 0, -23.0 + bits * 0.34, 0.94 + bits * 0.023, dt)
	looping("skid", running and scraping, -16.0 + _range_db, 0.90 + _spin * 0.24, dt)
