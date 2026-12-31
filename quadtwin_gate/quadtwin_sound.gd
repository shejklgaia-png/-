extends "res://works_gate/works_slim_sound.gd"
## クアッド・アウトリガー。車輪・脚・砲塔の負荷は技の名前ではなく実際の動きから取る。
const LOOPS := ["idle", "roll", "skid", "pump", "turret"]
const HITS := [
	"cannon", "gun", "rocket", "blast", "stomp", "step", "pile", "pull", "latch", "load",
	"case", "servo", "rev", "squeal", "whistle", "steam", "crash", "rush", "fold", "spread",
	"armor", "break", "spark", "chase", "crush", "lob", "ricochet", "tear", "death", "off"
]
const LEVEL := {
	"cannon": -6, "gun": -17, "rocket": -12, "blast": -9, "stomp": -11, "step": -15,
	"pile": -11, "pull": -13, "latch": -15, "load": -12, "case": -16, "servo": -18,
	"rev": -12, "squeal": -15, "whistle": -17, "steam": -14, "crash": -9, "rush": -11,
	"fold": -11, "spread": -11, "armor": -16, "break": -8, "spark": -17, "chase": -10,
	"crush": -10, "lob": -12, "ricochet": -19, "tear": -9, "death": -5, "off": -12
}
## 火花や機銃の着弾音で、主砲と撃破の余韻を埋めない。杭4本とロケット6発は各発を残す。
const SPACING := {"stomp": 0.03, "latch": 0.03, "spark": 0.12, "ricochet": 0.11, "step": 0.045, "armor": 0.05, "steam": 0.32}
const LOCAL := ["whistle", "blast", "lob", "ricochet", "crush", "chase"]
var _last := {}
var _seconds := 0.0
var _range_db := 0.0
var _barrel := Vector3.ZERO

func _ready() -> void:
	_prepare_bank("res://quadtwin_gate/se/", LOOPS, HITS)

func listen(dt: float, distance: float) -> void:
	_seconds += dt
	_range_db = -clampf((distance - 6.0) * 0.40, 0.0, 11.0)

func cue(key: String, shift: float, pitch: float) -> void:
	if not active:
		return
	if SPACING.has(key):
		if _seconds - float(_last.get(key, -1.0)) < float(SPACING[key]):
			return
		_last[key] = _seconds
	var db := float(LEVEL[key]) + shift + (0.0 if key in LOCAL else _range_db)
	one(key, db, pitch)

func machinery(dt: float, powered: bool, furious: bool, rolling: float, slip: float, pumping: bool, barrel: Vector3) -> void:
	var slew := minf(1.0, _barrel.distance_to(barrel) / maxf(0.001, 90.0 * dt))
	_barrel = barrel
	var load_rate := maxf(rolling, slip)
	looping("idle", powered, -23.0 + _range_db, (1.05 if furious else 0.91) + 0.22 * load_rate, dt)
	looping("roll", rolling > 0.04, -23.0 + _range_db + 9.0 * rolling, 0.72 + 0.62 * rolling, dt)
	looping("skid", slip > 0.06, -24.0 + _range_db + 9.0 * slip, 0.74 + 0.48 * slip, dt)
	looping("pump", powered and pumping, -20.0 + _range_db, 1.06 if furious else 0.93, dt)
	looping("turret", powered and slew > 0.06, -25.0 + _range_db + 6.0 * slew, 0.76 + 0.52 * slew, dt)
