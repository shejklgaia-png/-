extends "res://works_gate/works_slim_sound.gd"
## 左右の噴流で浮く機体。中央送風機・左右の首振り・床を叩く風・回転砲を別の軸で鳴らす。
## 既存の砲声・着弾・風も同じ発音枠へ入れ、戦闘終了時にまとめて止める。
const LOOPS := ["fan", "vector", "wash", "barrel"]
const HITS := [
	"arrival", "tilt", "clamp", "vent", "jet_pass", "whoosh", "recoil", "shell_fly",
	"whirl_end", "pursuit", "contact", "armor", "rupture", "collapse", "blade", "dying",
	"arc", "detonate", "wreck", "ring", "stall"
]
const ORIGINAL := "res://downburst_gate/sound/%s.ogg"
const SHOTS := {
	"cannon": -5.0, "gun": -15.0, "blast": -6.0, "stomp": -7.0, "burst": -5.0,
	"gust": -7.0, "latch": -12.0, "load": -10.0, "servo": -16.0, "spool": -12.0,
	"brake": -11.0, "ignite": -10.0, "whirl": -14.0, "crash": -8.0, "alarm": -14.0
}
const BEDS := ["hover", "intake", "scrap"]
var _nacelles := Vector2.ZERO
var _arm := 0.0
var _sight := 0.0
var _range_db := 0.0
var _turning := 0.0
var _whirl_cool := 0.0
var _ricochet_cool := 0.0


func _ready() -> void:
	_prepare_bank("res://downburst_gate/se/", LOOPS, HITS)
	for key: String in SHOTS.keys() + BEDS:
		var clip := load(ORIGINAL % key) as AudioStreamOggVorbis
		if clip == null:
			continue
		_bank[key] = clip
		if key in BEDS:
			clip.loop = true
			_motors[key] = channel(key, -80.0)
			_gain[key] = 0.0


func cue(key: String, db: float, pitch := 1.0) -> void:
	one(key, db + _range_db, pitch)


## 同時に落ちる渦や機銃の二連弾は、地面の衝突音が重なって飽和しないようにまとめる。
func scatter() -> void:
	if _whirl_cool <= 0.0:
		one("whirl_end", -13.0)
		_whirl_cool = 0.18


func ricochet() -> void:
	if _ricochet_cool <= 0.0:
		one("armor", -22.0, 1.42)
		_ricochet_cool = 0.12


func _bed(key: String, level: float, db: float, pitch: float, dt: float) -> void:
	looping(key, level > 0.02, db + _range_db + linear_to_db(clampf(level, 0.05, 1.35)), pitch, dt)


## 技の溜め・中断や難易度で時計が変わっても、描画コマ数に左右されず実際の角度・回転・推力に追従。
func drive(dt: float, q: Dictionary, power: Dictionary, broken: Dictionary, pull: float,
		columns: int, distance: float, falling: bool) -> void:
	if not active or dt <= 0.0:
		return
	_range_db = -5.0 * smoothstep(3.0, 18.0, distance)
	_whirl_cool -= dt
	_ricochet_cool -= dt
	var left := 0.0 if broken.L else float(power.jetL)
	var right := 0.0 if broken.R else float(power.jetR)
	var lift := 0.5 * (left + right)
	var rotor := absf(float(power.reel))
	var speed := clampf(rotor / 1500.0, 0.0, 1.15)
	var gun := clampf(float(power.barrel) / 1300.0, 0.0, 1.0) if not falling else 0.0
	# ナセルが壊れた側の首振り・噴流は消え、中央の羽根だけは倒れ込んでからも惰性で回る。
	var angle := Vector2(q.nL, q.nR)
	var turn := maxf(0.0 if broken.L else absf(angle.x - _nacelles.x), 0.0 if broken.R else absf(angle.y - _nacelles.y))
	turn = maxf(turn, maxf(30.0 * absf(float(q.arm) - _arm), 0.36 * absf(float(q.sight) - _sight)))
	_nacelles = angle
	_arm = q.arm
	_sight = q.sight
	var motion := smoothstep(6.0, 110.0, turn / dt) if not falling else 0.0
	_turning = move_toward(_turning, motion, dt * 9.0)
	var wash := maxf(lift * (1.0 - 0.75 * smoothstep(4.0, 9.0, float(q.y))), 0.0 if falling else float(power.jetC))
	_bed("hover", lift, -19.0, 0.8 + 0.35 * lift, dt)
	_bed("wash", wash, -18.0, 0.82 + 0.22 * wash, dt)
	_bed("fan", smoothstep(0.0, 260.0, rotor) * (0.45 + speed * 0.55), -16.0, 0.64 + speed * 0.67, dt)
	_bed("vector", _turning, -19.0, 0.78 + 0.45 * _turning, dt)
	_bed("barrel", gun, -16.0, 0.52 + gun * 0.62, dt)
	_bed("intake", maxf(pull, 0.7 * float(power.blow)) if not falling else 0.0, -12.0, 0.7 + rotor / 2200.0, dt)
	_bed("scrap", 0.0 if falling else minf(1.0, 0.7 * columns), -15.0, 1.0, dt)
