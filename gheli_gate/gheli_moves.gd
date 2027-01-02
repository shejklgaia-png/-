extends RefCounted
## キラービー戦の時計と技。共通の戦闘の物理コマからだけ進める。
## 個性: 撃つほど銃身が焼け、銃の技を Tuning.heat_full 回出すと焼き切れて座り込む。
##       弾の線は、逃げると浴び続け、迎えて横切れば当たらない(Tuning.soak 秒浴びたら当たり。回避の無敵は無い)。
##       懐には、回転翼、尾、銃身の突き、脚が来る。
const Actor = preload("res://gheli_gate/gheli_actor.gd")
const Fire = preload("res://gheli_gate/gheli_fire.gd")
const Tuning = preload("res://gheli_gate/gheli_tuning.gd")
const Body = preload("res://gheli_gate/gheli_body.gd")
const NAMES := {1: "掃射", 2: "挟み撃ち", 3: "航過掃射", 4: "回転翼斬り", 5: "尾の薙ぎ", 6: "脚落とし", 7: "銃身突き", 8: "大掃射", 9: "傾き斬り", 10: "弧の掃射", 11: "焼き切れ"}
const COUNT := 10
const BURN := 11
const GUNS := [1, 2, 3, 8, 10]
const SIDES := {"L": 1.0, "R": -1.0}
const LINK := 0.36
const SERA := 0.29
const REACH := 14.0                # 弾の届く所(銃口から)
const KEEP := Vector2(4.6, 7.4)    # 待つ間の間合い(機体の中心から)
## 角度は度。gheli_actor.gd の _bend()
const REST := {"x": 0.0, "y": 3.04, "z": 0.0, "pitch": 0.0, "yaw": 0.0, "roll": 0.0, "gear": 0.0, "aim": 0.0,
    "aL": 0.0, "aR": 0.0, "eL": 0.0, "eR": 0.0, "hL": 0.0, "hR": 0.0, "gL": 14.0, "gR": 14.0, "wL": 2.0, "wR": 2.0}
const SIT := 1.28                  # 車輪が床に着く胴の高さ
const DIVE_CUT := 42.0             # 傾き斬りで機首を突っ込む角度
const DIVE_ARC := 30.0             # 弧の掃射で機首を突っ込む角度
const DIVE_IN := 6.0               # 下がる道から突っ込みへ渡す速さ
const DIVE_OUT := 5.0              # 抜け終わりに残す速さ
const CRASH_AT := 1.62
const DROP_AT := 3.37

var id := 0
var attack_serial := 0
var phase := "stopped"             # stopped / entry / idle / attack / hurt / fall / leave
var clip := "待機"                  # 技の名前
var clip_time := 0.0
var health := 1.0
var furious := false
var automatic := true
var heat := 0                      # 焼けの段
var slack := 0.0                   # 隙の残り秒
var solid := true
var alerts: Array[Dictionary] = []
var hits: Array[Dictionary] = []
var jolts: Array[Array] = []
var leaps := 0
var chart := {}
var fire: Fire
var barrel := 0.0

var _root: Node3D
var _actor: Actor
var _rng := RandomNumberGenerator.new()
var _val := REST.duplicate()
var _tween := {}
var _rate := {}                    # 値ごとの、今の変わる速さ。次の動きへ勢いを引き継ぐ
var _val_was := {}
var _yaw_rate := 0.0               # 向きの変わる速さ(度/秒)。急に変えない
var _yaw_was := 0.0
var _carried := false
var _speed := Vector3.ZERO         # 機体の速さ
var _film := "Arrive"              # 下に敷く動作
var _film_time := 0.0
var _link := 1.0
var _bent := false
var _events: Array = []
var _strikes: Array[Dictionary] = []
var _next_event := 0
var _length := 0.0
var _hook := {}                    # 下がって折り返す道
var _share := 1.0                  # 進む向きの変わり方による傾きを、どれだけ混ぜるか
var _curl := 0.0                   # 抜けた後に流れて曲がる速さ
var _hold := 0.0
var _hold_at := -1.0
var _track := {}
var _slide := {}
var _stream := {}                  # 弾の線の様子 [幅, 当たりの回数]
var _blade := {}                   # 回転翼、尾、銃身の当たり
var _soak := 0.0
var _spin_goal := 0.0
var _rotor := 1.0
var _velocity := Vector3.ZERO
var _last_at := Vector3.ZERO
var _push := Vector3.ZERO
var _tilt := Vector2.ZERO
var _want := Vector3.ZERO
var _turn := 0.0
var _orbit := 1.0
var _orbit_swap := 0.0
var _wait := 0.0
var _hug := 0.0
var _astern := 0.0
var _far := 0.0
var _recent: Array[int] = []
var _forced := 0
var _player := Vector3.ZERO
var _player_last := Vector3.INF
var _run := Vector3.ZERO
var _spot := Vector3.ZERO
var _side := 1.0
var _seq := 0
var _glow := 0.0
var _landed := 0
var _burnt := false
var side_wish := 0.0                # 撮影と技デバッグで、左右を決める。0なら毎回選ぶ
var _path := {}                    # 弧を描いて飛ぶ道
var _over := false                 # 決着した(試行の道具が見る)


func setup(world: Node3D, target: Node3D, actor: Actor) -> void:
    _root = target
    _actor = actor
    fire = Fire.new()
    fire.name = "HeliGunfire"
    world.add_child(fire)
    _rng.randomize()


func seed_with(n: int) -> void:
    _rng.seed = n
    fire.seed_with(n)


static func name_of(n: int) -> String:
    return NAMES.get(n, "")


func title() -> String:
    return clip if phase == "attack" else ("進入" if phase == "entry" else "")


func arriving() -> bool:
    return phase == "entry" or phase == "stopped"


## 奥の空から機首を起こして入り、脚をしまってから戦い始める
func begin() -> void:
    if phase == "stopped":
        fire.start_rotor()
        _root.position += _turned(_actor.travel("Arrive", 0.0))
        _last_at = _root.global_position
        phase = "entry"
        _roll("Arrive")


func stop() -> void:
    phase = "stopped"
    if fire != null:
        fire.quiet()


# --- 場所 ---------------------------------------------------------------

static func _flat(p: Vector3) -> Vector3:
    return Vector3(p.x, 0.0, p.z)


func _turned(step: Vector3) -> Vector3:
    return Basis(Vector3.UP, _root.rotation.y) * Vector3(step.x, 0.0, step.z)


func ground() -> Transform3D:
    return Transform3D(Basis(Vector3.UP, _root.rotation.y), _flat(_root.global_position))


func hub() -> Vector3:
    return ground() * Vector3(0.0, 0.0, Body.AHEAD)


func _gap(p: Vector3) -> float:
    return maxf(0.0, _flat(p - hub()).length() - Body.REACH)


## 機体の前から見た相手の角度(度)。左が+
func _bearing(p: Vector3) -> float:
    var off := ground().affine_inverse() * _flat(p)
    return rad_to_deg(atan2(off.x, off.z))


func height() -> float:
    return float(_val.y) if _bent else 3.0


# --- 値と列 -------------------------------------------------------------

func _to(key: String, goal: float, dur: float, ease := "io") -> void:
    _tween[key] = [_val[key], goal, 0.0, maxf(dur, 0.001), ease, float(_rate.get(key, 0.0))]


func _pair(key: String, goal: float, dur: float, ease := "io") -> void:
    for s: String in SIDES:
        _to(key + s, goal, dur, ease)


## どれも、速さ0から始まり0で終わる(fall だけは、床に当たって止まる)
static func _curve(u: float, ease: String) -> float:
    match ease:
        "in": return u * u * u * (4.0 - 3.0 * u)          # 後ろ寄りに速い
        "out": return 1.0 - pow(1.0 - u, 3.0) * (1.0 + 3.0 * u)   # 前寄りに速い
        "fall": return pow(u, 2.4)
        "back":
            var v := u * u * (2.0 - u) - 1.0
            return 1.0 + v * v * (2.4 * v + 1.4)
        "lin":                                            # 両端の16%だけ緩めた等速
            var e := 0.16
            if u < e: return u * u / (2.0 * e * (1.0 - e))
            if u > 1.0 - e: return 1.0 - (1.0 - u) * (1.0 - u) / (2.0 * e * (1.0 - e))
            return (u - e * 0.5) / (1.0 - e)
    return u * u * (3.0 - 2.0 * u)


## 前の動きの勢いを、止めずに消していく分
static func _carry(speed: float, t: float, dur: float) -> float:
    var d := minf(dur, 0.35)
    return speed * t * pow(1.0 - t / d, 2.0) if t < d else 0.0


func _at(t: float, what: Callable) -> void:
    _events.append([t, what])


## 当たりの予定。仮想プレイヤーが、構えと一緒に読む
func _will(t: float, until: float, kind: String) -> void:
    _strikes.append({"t": t, "until": until, "kind": kind, "n": _strikes.size()})


func _roll(film: String) -> void:
    _actor.capture_link()
    _link = 0.0
    _film = film
    _film_time = 0.0
    _bent = false
    _actor.pose = {}
    _actor.mirrored = false


## 動作から、技の姿勢へ移る
func _take() -> void:
    if not _bent:
        _actor.capture_link()
        _link = 0.0
        _val = REST.duplicate()
        _tween.clear()
        _film = "Hover"
        _film_time = 0.0
        _bent = true
        _actor.mirrored = false
    _actor.pose = _val


func _clear_act() -> void:
    _events = []
    _strikes = []
    _next_event = 0
    _hold = 0.0
    _hold_at = -1.0
    _track = {}
    _slide = {}
    _path = {}
    _hook = {}
    _curl = 0.0
    _stream = {}
    _blade = {}
    _spin_goal = 0.0
    _soak = 0.0
    _want = Vector3.ZERO
    slack = 0.0
    solid = true
    _burnt = false
    fire.cease()


func _begin(n: int) -> void:
    _clear_act()
    id = n
    # 過熱停止は直前の射撃の後隙。同じ技の接触結果を引き継ぐ。
    if n != BURN:
        attack_serial += 1
    phase = "attack"
    clip = name_of(n)
    clip_time = 0.0
    _seq += 1
    chart[clip] = int(chart.get(clip, 0)) + 1
    _side = 1.0 if _bearing(_player) >= 0.0 else -1.0
    if n != 1:
        _take()
    call(["", "_m_sweep", "_m_pincer", "_m_pass", "_m_rotor", "_m_tail", "_m_drop", "_m_sting", "_m_great", "_m_cut", "_m_arc", "_m_burn"][n])
    _events.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])


func _finish() -> void:
    var was := id
    if was != BURN:
        _recent.push_front(was)
        if _recent.size() > 3:
            _recent.pop_back()
    if was in GUNS and (heat >= Tuning.heat_full or was == 8):
        _begin(BURN)
        return
    _rest_for(0.8)


func _rest_for(time: float) -> void:
    _clear_act()
    phase = "idle"
    clip = "待機"
    id = 0
    _turn = deg_to_rad(_yaw_rate)
    _carried = true
    _wait = time * Tuning.rest * (Tuning.fury_rest if furious else 1.0) * _rng.randf_range(0.85, 1.25)
    _take()
    for key: String in REST:
        if key == "yaw":                       # 回した体の向きは、機体の向きへ移してある
            _val.yaw = wrapf(_val.yaw, -180.0, 180.0)
        if absf(float(_val[key]) - float(REST[key])) > 0.001 or _tween.has(key):
            _to(key, REST[key], 0.7)


func _face(rate: float, until: float, lead := 0.0) -> void:
    _track = {"rate": rate, "until": until, "lead": lead}


func _open(time: float) -> void:
    slack = time


func _glide(to: Vector3, dur: float, ease := "io") -> void:
    _slide = {"from": _flat(_root.global_position), "to": _flat(to), "age": 0.0, "dur": maxf(dur, 0.01), "ease": ease, "speed": _speed}


func _ahead() -> Vector3:
    return Vector3.BACK.rotated(Vector3.UP, _root.rotation.y)


func _warm() -> void:
    heat = mini(heat + 1, Tuning.heat_full)


func _shoot(on: bool, limit := 4) -> void:
    if on:
        _stream = {"left": limit, "cool": 0.0}
    else:
        _stream = {}
        fire.cease()
        _spin_goal = 0.0


# --- 技 -----------------------------------------------------------------

## 1 掃射。今までの動きのまま。逆向きもある。何で: 2門の弾の線 / 伸び切り: 胸の高さで前へまっすぐ / 限界: 動作のまま
func _m_sweep() -> void:
    _roll("Gatling_Sweep")
    # 相手が走っている側から迎え撃つ時と、後ろから追う時がある
    _actor.mirrored = _rng.randf() < 0.5
    _bent = false
    _length = 5.0
    _face(90.0, 0.95)
    _back_off(3.6, 0.95)
    _hold_at = 1.0
    _at(0.15, func() -> void: _spin_goal = 1.0)
    _at(1.35, func() -> void: _shoot(true))
    _at(3.95, func() -> void:
        _shoot(false)
        _warm()
        _open(1.05))
    _will(1.35, 3.95, "sweep")


## 2 挟み撃ち。何で: 左右の弾の線を鋏のように閉じる / 伸び切り: 腕を真横へ開いた形から、2門が前でそろう / 限界: 付け根は外へ40度
func _m_pincer() -> void:
    _length = 3.75
    _face(100.0, 1.0)
    _back_off(4.2, 0.95)
    _pair("h", 40.0, 0.65, "out"); _pair("w", 16.0, 0.75, "out"); _pair("a", -14.0, 0.6); _pair("g", 16.0, 0.6)
    _to("y", 2.95, 0.6); _to("pitch", -9.0, 0.45, "out")
    _hold_at = 0.95
    _at(0.1, func() -> void: _spin_goal = 1.0)
    _at(0.7, func() -> void:
        _pair("h", 44.0, 0.5, "lin"); _to("pitch", 7.0, 0.4); _to("y", 2.6, 0.5); _pair("g", 3.0, 0.35))
    _at(1.15, func() -> void:
        _shoot(true)
        # 2本は、狙った相手の立っている所で交わる。機首のすぐ下には来ない
        var cross := rad_to_deg(atan2(1.45, clampf(_flat(_player - _root.global_position).length() - 1.6, 4.0, 9.0)))
        _pair("h", -4.0, 1.35, "io"); _pair("w", -(cross - 4.0), 1.35, "io"))
    _at(2.75, func() -> void:
        _shoot(false)
        _warm()
        _open(1.0)
        _pair("g", 38.0, 0.45, "back"); _pair("h", 6.0, 0.6); _to("pitch", 3.0, 0.5))
    _will(1.15, 2.75, "pincer")


## 3 航過掃射。何で: 前下へそろえた2門が、飛ぶ先の床を縫う / 伸び切り: 機首を下げ、銃口から着弾まで一直線 / 限界: 銃は下へ35度
func _m_pass() -> void:
    _length = 4.7
    _face(110.0, 1.05, 0.10)
    solid = true
    _to("y", 3.9, 0.9); _to("pitch", -15.0, 0.7, "out"); _pair("a", -10.0, 0.7); _pair("h", -7.0, 0.6); _pair("w", -9.0, 0.7); _pair("g", 17.0, 0.8)
    _glide(_root.global_position - _ahead() * maxf(2.0, 5.0 - _gap(_player)), 0.95, "out")
    _hold_at = 1.05
    _at(0.2, func() -> void: _spin_goal = 1.0)
    _at(1.0, func() -> void: _to("pitch", 20.0, 0.35))
    _at(1.25, func() -> void:
        solid = false
        _spot = _ahead()
        var far := clampf(_flat(_player - _root.global_position).length() + 7.5, 11.0, 18.0)
        _glide(_root.global_position + _spot * far, 1.9, "io")
        _shoot(true))
    _at(2.85, func() -> void:
        _shoot(false)
        _warm()
        _to("pitch", -20.0, 0.35, "out"); _to("y", 2.7, 0.8); _pair("g", 30.0, 0.4))
    # 通り過ぎた先で機首を起こし、尾を振って向き直る
    _at(3.15, func() -> void:
        solid = true
        _face(260.0, 4.0)
        _to("roll", -16.0 * _side, 0.35))
    _at(3.4, func() -> void: _open(1.3))
    _at(3.7, func() -> void:
        _to("pitch", 2.0, 0.6, "back"); _to("roll", 0.0, 0.5, "back"))
    _will(1.45, 2.75, "pass")


## 4 回転翼斬り。何で: 前へ倒した回転翼の、いちばん前の刃で上から刻む / 伸び切り: 機首を52度下げ、翼の前の縁が一番遠く低い / 限界: 銃は体の横に垂らし、翼に当てない
func _m_rotor() -> void:
    _length = 2.75 if not furious else 3.7
    _face(150.0, 0.80)
    _to("y", 3.35, 0.55, "out"); _to("pitch", -24.0, 0.6, "out"); _pair("a", 24.0, 0.6); _pair("g", 30.0, 0.6); _pair("h", 14.0, 0.5)
    _glide(_root.global_position - _ahead() * 0.9, 0.6, "out")
    _hold_at = 0.85
    _at(0.05, func() -> void: _rotor = 1.5)
    _at(0.6, func() -> void: _to("pitch", -28.0, 0.35, "lin"))
    _at(0.95, func() -> void:
        fire.swish(0.9)
        _to("pitch", 52.0, 0.24, "in"); _to("y", 2.5, 0.26, "in"); _pair("a", -30.0, 0.26); _pair("g", 46.0, 0.2)
        _glide(_root.global_position + _ahead() * 2.3, 0.28, "in"))
    _at(1.13, func() -> void: _blade = {"kind": "rotor", "until": 1.34, "damage": 92.0})
    if furious:
        # 倒した翼のまま、体ごと横へ払う
        _at(1.5, func() -> void: _to("yaw", -34.0 * _side, 0.38); _to("pitch", 44.0, 0.3))
        _at(1.95, func() -> void:
            fire.swish(1.1)
            _to("yaw", 74.0 * _side, 0.30, "in"); _to("roll", -18.0 * _side, 0.3)
            _blade = {"kind": "rotor", "until": 2.30, "damage": 80.0})
        _will(2.1, 2.30, "rotor")
    var late := 2.3 if furious else 1.42
    _at(late + 0.02, func() -> void: _open(1.3))
    _at(late + 0.28, func() -> void:
        _rotor = 0.8
        _to("pitch", -8.0, 0.6, "back"); _to("y", 2.5, 0.6); _pair("a", 4.0, 0.6); _pair("g", 30.0, 0.6); _to("roll", 0.0, 0.5); _to("yaw", 0.0, 0.7))
    _will(1.16, 1.34, "rotor")


## 5 尾の薙ぎ。何で: 下げた尾の先の小さい回転翼で、体ごと回って横から払う / 伸び切り: 尾が機体から一番遠い所でそのまま当たる / 限界: 機首は24度まで起こす
func _m_tail() -> void:
    _length = 2.5
    _to("yaw", 38.0 * _side, 0.62, "out"); _to("roll", 14.0 * _side, 0.55); _to("y", 2.55, 0.6); _to("pitch", -10.0, 0.5); _pair("h", 10.0, 0.5)
    _hold_at = 0.62
    _at(0.6, func() -> void: _to("yaw", 46.0 * _side, 0.2, "lin"))
    _at(0.8, func() -> void:
        fire.swish(0.75)
        _to("yaw", -322.0 * _side, 0.66, "io"); _to("roll", -18.0 * _side, 0.4); _to("pitch", -25.0, 0.16); _to("y", 2.3, 0.2)
        _blade = {"kind": "tail", "until": 1.42, "damage": 74.0, "last": INF})
    _at(1.48, func() -> void:
        _open(0.95)
        # 回り切った向きを、機体の向きにする
        _to("pitch", 4.0, 0.5, "back"); _to("roll", 0.0, 0.6, "back"); _to("y", 2.7, 0.7); _pair("g", 30.0, 0.5)
        _to("yaw", -360.0 * _side, 0.3, "out"))
    _at(1.9, func() -> void:
        _val.yaw = 0.0
        _tween.erase("yaw")
        _face(120.0, 2.5))
    _will(0.98, 1.42, "tail")


## 6 脚落とし。何で: 出した3本の脚で、真上から踏みつける / 伸び切り: 脚を伸ばし切ったまま床へ / 限界: 脚は展開の動作のまま
func _m_drop() -> void:
    leaps += 1
    _length = 3.9
    _face(140.0, 1.4)
    _to("y", 2.5, 0.28, "out"); _to("pitch", 6.0, 0.25)
    _to("gear", 1.0, 0.85)
    _rotor = 1.5
    _at(0.3, func() -> void:
        solid = false
        _to("y", 5.3, 0.75, "out"); _to("pitch", -8.0, 0.6); _pair("h", 20.0, 0.6); _pair("g", 30.0, 0.6)
        _stream = {"chase": true, "until": 1.32})
    _hold_at = 1.35
    _at(1.36, func() -> void:
        _stream = {}
        _spot = _flat(_root.global_position) + _speed.limit_length(6.0) * 0.1
        _glide(_spot, 0.26)
        _slide.speed = _speed.limit_length(6.0) * 0.5
        _rotor = 0.5
        _to("pitch", 0.0, 0.2); _to("y", 5.6, 0.16, "out"))
    _at(1.56, func() -> void: _to("y", SIT - 0.1, 0.30, "fall"); _pair("a", 30.0, 0.3); _pair("e", -65.0, 0.3))
    _at(1.86, func() -> void:
        fire.stomp(Transform3D(Basis(Vector3.UP, _root.rotation.y), _spot))
        jolts.append([_spot, 1.0])
        var off := _flat(_player - _spot)
        if off.length() <= 2.3 + SERA:
            _hurt(96.0, off if off.length() > 0.1 else _ahead(), true)
        _rate["y"] = 0.0                       # 床で止まる
        _to("y", SIT, 0.5, "back"); _pair("g", 44.0, 0.4, "back"); _pair("h", 4.0, 0.5))
    _at(1.95, func() -> void: _open(1.55))
    _at(2.3, func() -> void: solid = true)
    _at(3.4, func() -> void:
        _rotor = 1.2
        _to("y", 2.9, 0.7); _to("gear", 0.0, 0.9); _pair("a", 0.0, 0.8); _pair("e", 0.0, 0.8); _pair("g", 20.0, 0.7))
    _will(1.86, 1.92, "drop")


## 7 銃身突き。何で: 前へそろえた2本の銃身の先で、体ごと突く / 伸び切り: 腕と銃身が前へ一直線 / 限界: 付け根は内へ8度、引きは銃口を上へ36度
func _m_sting() -> void:
    _length = 2.25 if not furious else 3.35
    _face(150.0, 0.62)
    _thrust(0.0, true)
    if furious:
        _at(1.25, func() -> void: _face(170.0, 1.68))
        _thrust(1.12, false)
    var late := 2.0 if furious else 0.95
    _at(late, func() -> void: _open(0.95))
    _at(late + 0.3, func() -> void:
        _pair("a", 0.0, 0.6); _pair("e", 0.0, 0.6); _pair("g", 30.0, 0.5); _pair("h", 2.0, 0.5); _to("pitch", 0.0, 0.6); _to("y", 2.9, 0.7))


func _thrust(t0: float, first: bool) -> void:
    _at(t0, func() -> void:
        _pair("a", 32.0, 0.45, "out"); _pair("e", 26.0, 0.5, "out"); _pair("g", -36.0, 0.5, "out"); _pair("h", 12.0, 0.4); _pair("w", -4.0, 0.4)
        _to("pitch", -14.0, 0.45, "out"); _to("y", 2.55, 0.5)
        _glide(_root.global_position - _ahead() * (1.0 if first else 1.6), 0.5, "out"))
    _at(t0 + 0.68, func() -> void:
        fire.swish(1.25)
        _pair("a", -50.0, 0.17, "in"); _pair("e", -26.0, 0.18, "in"); _pair("g", 6.0, 0.17, "in"); _pair("h", -4.0, 0.17); _to("pitch", 15.0, 0.18, "in"); _to("y", 2.1, 0.18)
        _glide(_root.global_position + _ahead() * clampf(_gap(_player) + 2.0, 2.6, 5.4), 0.24, "in"))
    _at(t0 + 0.80, func() -> void: _blade = {"kind": "sting", "until": t0 + 0.98, "damage": 78.0})
    _hold_at = t0 + 0.6 if first else _hold_at
    _will(t0 + 0.84, t0 + 0.98, "sting")


## 8 大掃射(体力が半分で必ず1回)。何で: 前へそろえた2門を、機体ごと大きく振って戻す / 伸び切り: 腕を前へ伸ばし切り、銃口が一番遠い / 限界: 2と同じ
func _m_great() -> void:
    _length = 8.6
    _face(90.0, 1.2)
    _to("y", 3.5, 0.9, "out"); _to("pitch", -10.0, 0.8, "out"); _pair("a", 30.0, 0.8, "out"); _pair("g", 10.0, 0.8); _pair("h", 8.0, 0.7)
    _rotor = 1.4
    _at(0.2, func() -> void: _spin_goal = 1.0)
    _at(1.1, func() -> void:
        _to("y", 2.5, 0.6); _to("pitch", 4.0, 0.5); _pair("a", -30.0, 0.5); _pair("g", 4.0, 0.5); _pair("h", -3.0, 0.5)
        _to("yaw", 58.0 * _side, 0.75); _to("roll", 10.0 * _side, 0.6))
    _hold_at = 1.8
    _at(1.95, func() -> void:
        _shoot(true, 5)
        _to("yaw", -92.0 * _side, 2.7, "lin"); _to("roll", -14.0 * _side, 0.6))
    _at(4.65, func() -> void:
        _shoot(false)
        _spin_goal = 1.0
        _to("yaw", -106.0 * _side, 0.45, "out"); _to("roll", 14.0 * _side, 0.7); _to("pitch", -4.0, 0.3))
    _at(5.3, func() -> void:
        _shoot(true, 5)
        _to("yaw", 44.0 * _side, 2.75, "lin"); _to("pitch", 4.0, 0.3))
    _at(8.05, func() -> void:
        _shoot(false)
        heat = Tuning.heat_full
        _to("yaw", 56.0 * _side, 0.4, "out"); _to("roll", 0.0, 0.5, "back"))
    _will(1.95, 4.65, "great")
    _will(5.3, 8.05, "great")


## 左右どちらへ傾くか。+1 は機体の左を下げて左へ曲がる
func _lean_side() -> float:
    return side_wish if side_wish != 0.0 else (1.0 if _rng.randf() < 0.5 else -1.0)


## 円の弧に沿って飛ぶ道を決める。q で相手の横を通る。相手は、曲がる内側なら beside が+、外側なら-
func _arc(from: Vector3, to: Vector3, beside: float, radius: float) -> Dictionary:
    var left := Vector3.UP.cross((to - from).normalized())
    var q := to
    var bend := 0.0
    var ahead := (to - from).normalized()
    for i in 6:                                # 通る点と、その時の向きを合わせる
        q = to - left * _side * beside
        var line := q - from
        bend = asin(clampf(line.length() / (2.0 * radius), 0.0, 0.9))
        ahead = line.normalized().rotated(Vector3.UP, _side * bend)
        left = Vector3.UP.cross(ahead)
    return {"q": q, "ahead": ahead, "radius": radius, "near": 2.0 * bend * radius, "first": ahead.rotated(Vector3.UP, -_side * 2.0 * bend)}


## 下がって折り返し、そのまま突っ込みへつなぐ道。下がる、横へ流れる、突っ込む、を止まらずに1本の線で飛ぶ
func _hook_back(back: float, drift: float, time: float, beside: float, radius: float, after: float, dur: float) -> void:
    var from := _flat(_root.global_position)
    var ahead := _flat(_player - from).normalized()
    var to := from - ahead * back - Vector3.UP.cross(ahead) * _side * drift
    _hook = {"from": from, "to": to, "speed": _speed, "start": _player, "aim": _flat(_player), "age": 0.0, "time": time, "beside": beside, "radius": radius, "after": after, "dur": dur}


## 相手の横を通るまでの残り時間
func _until_pass() -> float:
    if not _path.is_empty():
        return float(_path.pass) - float(_path.age)
    var arc := _arc(_hook.to, _hook.aim, _hook.beside, _hook.radius)
    return float(_hook.time) - float(_hook.age) + _pass_time(arc.near, float(arc.near) + float(_hook.after), _hook.dur)


static func _pass_time(near: float, long: float, dur: float) -> float:
    var low := 0.0
    var high := 1.0
    for i in 16:
        var mid := (low + high) * 0.5
        if _flow(mid, DIVE_IN * dur / long, DIVE_OUT * dur / long) < near / long:
            low = mid
        else:
            high = mid
    return low * dur


## 0から1へ。始まりと終わりの速さを残して、止まらずにつなぐ
static func _flow(u: float, first: float, last: float) -> float:
    return first * (u * u * u - 2.0 * u * u + u) + (3.0 - 2.0 * u) * u * u + last * (u * u * u - u * u)


func _advance_hook(dt: float) -> void:
    if _hook.is_empty() or dt <= 0.0:
        return
    _hook.age = float(_hook.age) + dt
    _hook.aim = (_hook.aim as Vector3).lerp(_flat(_player), 1.0 - exp(-dt * 10.0))
    var time := float(_hook.time)
    var u := minf(1.0, float(_hook.age) / time)
    var first: Vector3 = _arc(_hook.to, _hook.aim, _hook.beside, _hook.radius).first
    var at: Vector3 = (_hook.from as Vector3) + ((_hook.to as Vector3) - (_hook.from as Vector3)) * (3.0 - 2.0 * u) * u * u
    at += (_hook.speed as Vector3) * time * (u * u * u - 2.0 * u * u + u) + first * DIVE_IN * time * (u * u * u - u * u)
    if _hook.has("loop"):
        at = _round(first, time, u)
    _root.global_position.x = at.x
    _root.global_position.z = at.z
    if u >= 1.0:
        _launch(first, dt)


## 大きく回り込んで折り返す道。線の形と進む速さを分けて決めるので、折り返しでも速さが落ちない
func _round(first: Vector3, time: float, u: float) -> Vector3:
    var from: Vector3 = _hook.from
    var to: Vector3 = _hook.to
    var loop := float(_hook.loop)
    var away := -(_flat(_hook.start) - from).normalized()
    var curve := [from, from + away * (maxf(0.0, (to - from).dot(away)) + loop), to - first * loop * 0.5, to]
    var marks := PackedFloat32Array([0.0])
    var was := from
    for i in 24:
        var now := _bezier(curve, (i + 1) / 24.0)
        marks.append(marks[i] + was.distance_to(now))
        was = now
    var long := marks[24]
    var pace := maxf(0.0, (_hook.speed as Vector3).dot(away))
    var gone := long * (3.0 - 2.0 * u) * u * u + pace * time * (u * u * u - 2.0 * u * u + u) + DIVE_IN * time * (u * u * u - u * u)
    var i := 0
    while i < 23 and marks[i + 1] < gone:
        i += 1
    var at := _bezier(curve, (i + clampf((gone - marks[i]) / maxf(0.001, marks[i + 1] - marks[i]), 0.0, 1.0)) / 24.0)
    return at + ((_hook.speed as Vector3) - away * pace) * _carry(1.0, _hook.age, 0.35)


static func _bezier(p: Array, u: float) -> Vector3:
    return (p[0] as Vector3).bezier_interpolate(p[1], p[2], p[3], u)


## 下がる道から、相手の横を通る弧へ移る。速さはそのまま
func _launch(way: Vector3, dt: float) -> void:
    var arc := _arc(_flat(_root.global_position), _flat(_player), _hook.beside, _hook.radius)
    arc.long = float(arc.near) + float(_hook.after)
    arc.dur = _hook.dur
    arc.age = float(_hook.age) - float(_hook.time) - dt     # この後すぐ1コマ進む
    arc.yaw = _root.rotation.y
    arc.x = -float(arc.near)
    arc.slip = (way - (arc.first as Vector3)) * DIVE_IN      # 狙いが動いた分の速さの差は、少しずつ消す
    arc.pass = _pass_time(arc.near, arc.long, arc.dur)
    _path = arc
    _hook = {}


## 弧の上を進む。x は、相手の横を通る点からの道のり(手前が-)
func _advance_path(dt: float) -> void:
    _advance_hook(dt)
    if _path.is_empty():
        return
    var over := maxf(0.0, float(_path.age) + dt - float(_path.dur))      # 最後の1コマで余った時間も進める
    _path.age = minf(float(_path.age) + dt, _path.dur)
    var dur := float(_path.dur)
    var long := float(_path.long)
    var go := _flow(float(_path.age) / dur, DIVE_IN * dur / long, DIVE_OUT * dur / long)
    var x := long * go - float(_path.near)
    var turn := _side * x / float(_path.radius)
    var ahead: Vector3 = _path.ahead
    var center: Vector3 = (_path.q as Vector3) + Vector3.UP.cross(ahead) * _side * float(_path.radius)
    var at: Vector3 = center + ((_path.q as Vector3) - center).rotated(Vector3.UP, turn)
    at += (_path.slip as Vector3) * _carry(1.0, _path.age, 0.5) + ahead.rotated(Vector3.UP, turn) * DIVE_OUT * over
    _root.global_position.x = at.x
    _root.global_position.z = at.z
    var way := ahead.rotated(Vector3.UP, turn)
    _root.rotation.y = lerp_angle(_path.yaw, atan2(way.x, way.z), smoothstep(0.0, 0.75, float(_path.age)))
    _path.x = x
    if _path.age >= dur:
        # 抜けた後も、同じ向きに曲がりながら流れて緩む
        _velocity = way * DIVE_OUT
        _curl = _side * DIVE_OUT / float(_path.radius)
        _path = {}


## 溜めの長さの揺れ。止まって待つ代わりに、下がる時間が延びる
func _feint() -> float:
    return Tuning.feint * _rng.randf() if _rng.randf() < 0.6 else 0.0


## 9 傾き斬り。何で: 横へ倒した回転翼の、いちばん低い縁で、相手の横を飛び抜けながら切る / 伸び切り: 相手の真横で一番深く傾き、機首から突っ込んで一番低い / 限界: 横の傾きは76度、機首下げは42度、腕は胴に沿って後ろへ
func _m_cut() -> void:
    _side = _lean_side()
    var wait := _feint()
    var go := 0.95 + wait
    _length = 3.9 + wait
    _face(130.0, go - 0.1)
    # 機首を上げ、翼を見せながら下がる。下がり切る前に、もう突っ込みへ倒れ始める
    _hook_back(maxf(1.6, 4.4 - _gap(_player)), 3.0, go, 1.75, 9.0, 6.0, 1.35)
    _to("roll", 36.0 * _side, go * 0.56); _to("y", 3.6, go * 0.6); _to("pitch", -24.0, go * 0.56)
    _pair("g", 4.0, 0.5); _pair("h", -4.0, 0.5); _pair("a", -16.0, go * 0.56)
    _at(0.05, func() -> void: _rotor = 1.5)
    _at(go * 0.56, func() -> void:
        _dive(-76.0, DIVE_CUT, 2.5)
        # 腕は進む向きの後ろへ流し、銃身を胴とそろえて、機首から尾まで一本の線にする
        _pair("a", 78.0, 0.8); _pair("e", -52.0, 0.8); _pair("g", DIVE_CUT, 0.7); _pair("h", -14.0, 0.6); _pair("w", 0.0, 0.6))
    _at(go + 0.03, func() -> void:
        solid = false
        _spot = _path.q if not _path.is_empty() else _flat(_player)
        fire.swish(0.8)
        _dive(-76.0, DIVE_CUT, 2.5)
        _blade = {"kind": "cut", "until": 2.2 + wait, "damage": 88.0}
        var over := _until_pass()
        _at_late(over + 0.05, func() -> void: _pull_up(-26.0, 3.5))
        _at_late(over + 0.25, func() -> void:
            _pair("a", 0.0, 0.9); _pair("e", 0.0, 0.9); _pair("g", 10.0, 0.8); _pair("h", 0.0, 0.8)))
    _at(2.15 + wait, func() -> void: _blade = {})
    _at(2.4 + wait, func() -> void:
        solid = true
        _turn_back(3.8 + wait)
        _open(1.2))
    _will(1.42 + wait, 1.62 + wait, "cut")


## 相手の横を通る瞬間に向けて倒れ込む。機首が先に突っ込み、横の傾きと高さが後から追う
func _dive(roll: float, pitch: float, low: float) -> void:
    var left := _until_pass()
    _to("pitch", pitch, maxf(0.2, left - 0.14)); _to("roll", roll * _side, maxf(0.25, left)); _to("y", low, maxf(0.25, left + 0.02))


## 抜けたら、機首を起こしながら昇る
func _pull_up(roll: float, high: float) -> void:
    _to("pitch", -20.0, 0.85); _to("roll", roll * _side, 0.85); _to("y", high, 0.95)


## 10 弧の掃射。何で: 弧を描く機体の、進む向きの2門の弾の線が、床を斜めになぎながら寄って来る / 伸び切り: 機首から突っ込み、傾いたまま銃口だけは前を向く / 限界: 横の傾きは52度、機首下げは30度
func _m_arc() -> void:
    _side = _lean_side()
    var wait := _feint()
    var go := 1.0 + wait
    _length = 4.7 + wait
    _face(130.0, go - 0.1)
    _hook_back(maxf(2.6, 6.9 - _gap(_player)), 4.2, go, -3.7, 7.5, 6.0, 2.4)
    _hook["loop"] = 3.0
    _to("roll", 30.0 * _side, go * 0.56); _to("y", 3.4, go * 0.6); _to("pitch", -24.0, go * 0.56)
    _pair("a", -10.0, go * 0.56); _pair("g", 4.0, 0.6); _pair("h", 6.0, 0.5)
    _at(0.15, func() -> void: _spin_goal = 1.0)
    _at(go * 0.56, func() -> void:
        var low := "L" if _side > 0.0 else "R"
        var high := "R" if _side > 0.0 else "L"
        _to("roll", -52.0 * _side, 1.0); _to("y", 3.05, 1.0); _to("aim", 1.0, 0.6); _to("pitch", DIVE_ARC, 0.85)
        _pair("a", 30.0, 0.85); _pair("e", -10.0, 0.85); _pair("h", -4.0, 0.7); _to("g" + low, 2.0, 0.6); _to("g" + high, 17.0, 0.6))
    _at(go + 0.03, func() -> void:
        solid = false
        _spot = _path.q if not _path.is_empty() else _flat(_player))
    _at(1.42 + wait, func() -> void: _shoot(true))
    _at(2.7 + wait, func() -> void:
        _shoot(false)
        _warm()
        _pull_up(-30.0, 3.3)
        _to("aim", 0.0, 0.6); _pair("g", 10.0, 0.7); _pair("a", 0.0, 0.8); _pair("e", 0.0, 0.8); _pair("h", 0.0, 0.7))
    _at(3.4 + wait, func() -> void:
        solid = true
        _turn_back(4.5 + wait)
        _open(1.1))
    _will(1.42 + wait, 2.65 + wait, "arc")


## 飛び抜けた後、惰性を残しながら、ゆっくり回り始めて向き直る
func _turn_back(until: float) -> void:
    _face(210.0, until)
    _track["from"] = clip_time
    var way := 1.0 if _bearing(_player) >= 0.0 else -1.0
    _to("roll", -14.0 * way, 0.6)
    if _curl != 0.0:
        _curl = way * 1.1                      # 流れながら、向き直る側へ回り込む
    _at_late(0.75, func() -> void:
        _to("roll", 0.0, 0.6, "back"); _to("pitch", 2.0, 0.6, "back"); _to("y", 2.9, 0.7))


func _at_late(after: float, what: Callable) -> void:
    _events.append([clip_time + after, what])
    _events.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])


## 砲が壊れた。撃ち方は変わらず、弾の一部だけが逸れる
func wreck(side: String) -> void:
    _actor.wreck(side)
    fire.burst(_actor.gun_point(side))


## 11 焼き切れ。銃身が焼けて撃てず、脚を出して座り込み、冷えるまで動けない
func _m_burn() -> void:
    _length = 5.2
    _rotor = 0.8
    _pair("g", 50.0, 0.7); _pair("a", 30.0, 0.7); _pair("h", 6.0, 0.6); _pair("w", 6.0, 0.6); _pair("e", -65.0, 0.7)
    _to("gear", 1.0, 0.7); _to("pitch", 9.0, 0.35); _to("roll", 7.0, 0.4)
    _at(0.1, func() -> void:
        _burnt = true
        _open(4.0))
    _at(0.35, func() -> void: _to("y", SIT - 0.14, 0.45, "in"); _to("pitch", 0.0, 0.45); _to("roll", 0.0, 0.5))
    _at(0.8, func() -> void:
        fire.thump(_flat(_root.global_position))
        jolts.append([_flat(_root.global_position), 0.45])
        _rotor = 0.45
        _to("y", SIT, 0.5, "back"))
    _at(3.6, func() -> void:
        heat = 0
        _rotor = 1.3)
    _at(4.1, func() -> void:
        _burnt = false
        _to("y", 3.04, 0.9); _pair("g", 14.0, 0.8); _pair("a", 0.0, 0.9); _pair("e", 0.0, 0.9))
    _at(4.4, func() -> void: _to("gear", 0.0, 0.8))


## 近い相手からは、構えながら離れる
func _back_off(room: float, dur: float) -> void:
    var gap := _gap(_player)
    if gap < room:
        _glide(_root.global_position - _flat(_player - _root.global_position).normalized() * (room - gap), dur, "io")


## 接触後に _blade が消えても、振り抜くまでは翼が回り、床を削る。
func _drive_rotors(dt: float) -> void:
    var attack := id if phase == "attack" else 0
    var speed := lerpf(0.48, 1.46, smoothstep(0.5, 13.0, _speed.length()))
    var reach := Actor.CRUISE_RADIUS
    var cutting := false
    var tail := false
    if phase == "fall":
        speed = _actor.rotor_speed
    elif attack == BURN or attack == 6:
        speed = _rotor
    elif attack > 0 and slack <= 0.0:
        speed = maxf(speed, 1.4 if attack == 8 else 1.2)
    match attack:
        4:
            var second := furious and clip_time >= 1.90
            cutting = (clip_time >= 0.95 and clip_time <= 1.42) or (second and clip_time <= 2.45)
            if clip_time > 0.55 and clip_time < 1.48:
                reach = 3.48
            elif furious and clip_time < 2.35 and clip_time >= 1.48:
                reach = 4.52
        9:
            cutting = not _path.is_empty() and not solid
        5:
            tail = clip_time >= 0.8 and clip_time <= 1.48
    if cutting or tail:
        speed = 1.70
    var edge := _actor.drive_blades(dt, speed, reach, cutting)
    fire.rotor_cut(dt, _actor.main_form, _actor.tail_form, _actor.blade_speed, cutting, tail, edge)


# --- 当たり -------------------------------------------------------------

func _hurt(damage: float, way: Vector3, blow: bool) -> void:
    hits.append({"damage": damage, "direction": _flat(way).normalized(), "blow": blow, "tag": clip})


func _touch(a: Vector3, b: Vector3, radius: float) -> bool:
    var ends := Geometry3D.get_closest_points_between_segments(a, b, _player + Vector3.UP * 0.29, _player + Vector3.UP * 1.71)
    return ends[0].distance_to(ends[1]) <= radius


## 弾の線。遠いほど散って太くなる。続けて Tuning.soak 秒浴びたら当たり
func _advance_stream(dt: float) -> void:
    if _stream.has("chase"):                   # 脚落としの、相手の真上へ寄る動き
        var off := _flat(_player + _run * 0.15 - _root.global_position)
        _stream["go"] = minf(float(_stream.get("go", 0.0)) + 24.0 * dt, 7.5)
        _root.global_position += (off * 7.0).limit_length(_stream.go) * dt
        return
    if _stream.is_empty():
        return
    var wet := false
    var thick := 0.0
    var way := Vector3.ZERO
    for side: String in SIDES:
        var at := _actor.muzzle(side)
        var axis := at.basis.z.normalized()
        var run := REACH
        if axis.y < -0.02:
            run = minf(run, maxf(0.5, (at.origin.y - 0.1) / -axis.y))
        var along := clampf(_flat(_player - at.origin).dot(_flat(axis).normalized()), 0.0, run)
        var hit := along > 0.0 and _touch(at.origin, at.origin + axis * run, SERA + 0.12 + 0.035 * along)
        fire.shoot(side, at, dt, run, along if hit else run, Tuning.stray if _actor.wrecked[side] else 0.0)
        if hit:
            wet = true
            # 壊れた砲は、逸れた分だけ弾が薄い
            thick = maxf(thick, 1.0 - Tuning.stray if _actor.wrecked[side] else 1.0)
            way += _flat(axis)
    _stream.cool = maxf(0.0, float(_stream.cool) - dt)
    _soak = _soak + dt * thick if wet else maxf(0.0, _soak - dt * 2.0)
    if wet and _soak >= Tuning.soak and float(_stream.cool) <= 0.0 and int(_stream.left) > 0:
        _stream.left = int(_stream.left) - 1
        _stream.cool = 0.20
        _hurt(30.0, way, false)


## 描画済みの主翼の回転面と、自機のカプセルの接触を判定する。
## 翼の拡縮、尾翼回避の傾き、床への食い込み制限も実メッシュから取得する。
func _touch_main_rotor() -> bool:
    var form: MeshInstance3D = _actor.main_form
    var centre := form.to_global(Vector3.UP * Actor.TIP_Y)
    var axis := form.global_basis.y.normalized()
    var radius := Actor.TIP_RADIUS * form.global_basis.x.length()
    for i in 13:
        var gap := _player + Vector3.UP * lerpf(0.29, 1.71, float(i) / 12.0) - centre
        var high := gap.dot(axis)
        var rim := maxf(0.0, (gap - axis * high).length() - radius)
        if high * high + rim * rim <= SERA * SERA:
            return true
    return false


func _advance_blade() -> void:
    if _blade.is_empty():
        return
    if clip_time > float(_blade.until):
        _blade = {}
        return
    var body := ground() * Vector3(_val.x, 0.0, _val.z)
    var yaw := _root.rotation.y + deg_to_rad(_val.yaw)
    var off := Basis(Vector3.UP, -yaw) * _flat(_player - body)
    var struck := false
    var way := _flat(_player - body)
    match str(_blade.kind):
        "rotor":                                # 実際に描画された主翼の回転面
            struck = _touch_main_rotor()
            way = way.normalized() + _ahead()
        "tail":                                 # 尾の先が相手の角度を通り過ぎた時
            var turn := wrapf(rad_to_deg(atan2(-off.x, -off.z)), -180.0, 180.0)
            var was: float = _blade.last
            var near := off.length() < 3.95 + SERA and off.length() > 1.6
            struck = near and (absf(turn) < 11.0 or was != INF and absf(was) < 90.0 and signf(was) != signf(turn) and absf(turn) < 90.0)
            _blade.last = turn
            way = way.normalized() + Basis(Vector3.UP, yaw) * Vector3(_side, 0.0, 0.0) * 0.8
        "sting":
            for side: String in SIDES:
                var tip := _actor.muzzle(side)
                struck = struck or _touch(tip.origin - tip.basis.z.normalized() * 1.6, tip.origin, SERA + 0.24)
            struck = struck or (absf(off.x) < 1.0 and off.z > 0.8 and off.z < 2.6)
            way = _ahead()
        "cut":                                  # 同じ主翼の回転面を使用
            struck = _touch_main_rotor()
            way = way.normalized() * 0.5 + _ahead()
    if struck:
        _hurt(_blade.damage, way, true)
        _blade = {}


# --- 選ぶ ---------------------------------------------------------------

func _choices() -> Array:
    var off := absf(_bearing(_player))
    var gap := _gap(_player)
    var out: Array = []
    if off < 100.0:
        # 銃の技は、近い相手からは下がりながら構える。どこに居ても銃は焼けていく
        var near := 0.75 if gap < 2.2 else 1.3
        if gap < 10.0:
            out.append([1, near])
        out.append([2, near])
        out.append([3, near * 0.8 + 0.6 * minf(_far, 3.0)])
        out.append([10, near * 0.9])
        if gap > 0.4 and off < 75.0:
            out.append([9, 1.1])
        if gap < 1.9 and off < 60.0:
            out.append([4, 1.2 + 0.4 * minf(_hug, 3.0)])
        if gap > 0.6 and gap < 4.2 and off < 60.0:
            out.append([7, 1.1])
    if off > 60.0 and gap < 2.4:
        out.append([5, 1.7])
    if _hug > 3.2 or _astern > 2.2:
        out.append([6, 0.9 + 0.5 * minf(maxf(_hug, _astern), 4.0)])
    if out.is_empty():
        out.append([3 if gap > 2.4 else 5, 1.0])
    return out


func _choose() -> bool:
    var bag := _choices()
    var total := 0.0
    for c: Array in bag:
        var w := float(c[1])
        if not _recent.is_empty() and _recent[0] == c[0]:
            w = 0.0
        elif c[0] in _recent:
            w *= 0.4
        c[1] = w
        total += w
    if total <= 0.0:
        return false
    var roll := _rng.randf() * total
    for c: Array in bag:
        roll -= float(c[1])
        if roll <= 0.0 and float(c[1]) > 0.0:
            _begin(c[0])
            return true
    return false


func select_attack(n: int) -> void:
    automatic = false
    _forced = n
    if phase == "idle":
        _wait = 0.0


func set_automatic(on: bool) -> void:
    automatic = on


func menacing() -> bool:
    for a in alerts:
        if float(a.eta) < 1.4:
            return true
    return false


## 斬った時の倍率
func open_rate() -> float:
    if slack <= 0.0:
        return Tuning.shut
    return Tuning.bare * (Tuning.burnt if _burnt else 1.0)


func burnt() -> bool:
    return _burnt


## よろけた
func interrupt() -> void:
    if phase in ["stopped", "fall", "entry"] or _burnt:
        return                                  # 座り込んでいる間は、そのまま斬られ続ける
    _clear_act()
    phase = "hurt"
    clip = "よろけ"
    id = 0
    clip_time = 0.0
    _length = _actor.clip_length("Hit")
    _roll("Hit")


func fall() -> void:
    _over = true
    _clear_act()
    alerts.clear()
    phase = "fall"
    clip_time = 0.0
    _landed = 0
    _roll("Down")


## 自機が倒れた時。車輪を出して引き上げる
func stand_down() -> void:
    _over = true
    _clear_act()
    alerts.clear()
    automatic = false
    phase = "leave"
    clip_time = 0.0
    _roll("Gear_Down")


# --- 時計 ---------------------------------------------------------------

func advance(dt: float, player: Vector3, stunned: bool) -> void:
    if phase == "stopped" or dt <= 0.0:
        return
    if _player_last.is_finite():
        _run = _run.lerp((_flat(player - _player_last) / dt).limit_length(5.0), 1.0 - exp(-dt * 9.0))
    _player_last = player
    _player = player
    _link = minf(1.0, _link + dt / LINK)
    var gap := _gap(player)
    _hug = _hug + dt if gap < 1.5 else maxf(0.0, _hug - dt * 1.5)
    _astern = _astern + dt if absf(_bearing(player)) > 95.0 else maxf(0.0, _astern - dt * 3.0)
    _far = _far + dt if gap > 6.0 else maxf(0.0, _far - dt * 2.0)
    slack = maxf(0.0, slack - dt)
    var pace := Tuning.tempo * (Tuning.fury_tempo if furious else 1.0) if phase == "attack" and not _burnt else 1.0
    var step := dt * pace
    match phase:
        "entry":
            var was := _film_time
            _film_time += dt
            _root.position += _turned(_actor.travel(_film, _film_time) - _actor.travel(_film, was))
            if _film == "Arrive" and _film_time > 2.0:
                _swing(_bearing(player), 60.0, dt)
            if _film_time >= _actor.clip_length(_film):
                if _film == "Arrive":
                    _roll("Gear_Up")
                else:
                    _rest_for(0.5)
        "idle":
            _film_time = fmod(_film_time + dt, _actor.clip_length("Hover"))
            _think(dt, stunned)
        "attack":
            if not stunned or _burnt:
                _play(step)
            else:
                step = 0.0
        "hurt":
            clip_time += dt
            _film_time += dt
            if clip_time >= _length and not stunned:
                _rest_for(0.4)
        "fall":
            clip_time += dt
            _film_time = minf(_film_time + dt, _actor.clip_length("Down"))
            _crash(dt)
        "leave":
            _film_time = minf(_film_time + dt, _actor.clip_length("Gear_Down"))
    _advance_values(step)
    _steer(dt, step)
    barrel = move_toward(barrel, _spin_goal, dt / (0.95 if _spin_goal > barrel else 1.2))
    if phase != "fall":
        _actor.rotor_speed = lerpf(_actor.rotor_speed, _rotor if phase == "attack" else 1.0, 1.0 - exp(-dt * 5.0))
    _keep_pace(dt)
    _actor.apply_pose(_film, _film_time, smoothstep(0.0, 1.0, _link))
    _actor.spin(dt, barrel)
    _lean(dt)
    _drive_rotors(dt)
    _glow = move_toward(_glow, float(heat) / float(Tuning.heat_full), dt * 1.4)
    _actor.heat(_glow * (0.85 + 0.15 * sin(clip_time * 9.0)) if phase != "fall" else 0.0)
    if phase == "attack":
        if not _stream.is_empty() and not _stream.has("chase"):
            _actor.kick(0.05 * absf(sin(clip_time * 70.0)))
        _advance_stream(step)
        _advance_blade()
    if _glow > 0.3 and phase != "fall" and _stream.is_empty():
        var tips: Array[Vector3] = [_actor.muzzle("L").origin, _actor.muzzle("R").origin]
        fire.haze(tips, dt * (2.2 if _burnt else _glow))
    for side: String in SIDES:
        if _actor.wrecked[side] and phase != "fall":
            fire.leak(_actor.gun_point(side), dt)
    fire.advance(dt, barrel, _actor.blade_speed)
    _foresee()


func _play(dt: float) -> void:
    if _hold > 0.0:
        _hold -= dt
        return
    if _hold_at > 0.0 and clip_time >= _hold_at:
        _hold_at = -1.0
        _hold = Tuning.feint * _rng.randf() if _rng.randf() < 0.6 else 0.0
    clip_time += dt
    if id == 1:
        var was := _film_time
        _film_time = minf(clip_time, _actor.clip_length(_film))
        var go := _actor.travel(_film, _film_time) - _actor.travel(_film, was)
        _root.position += _turned(Vector3(-go.x if _actor.mirrored else go.x, 0.0, go.z))
    else:
        _film_time = fmod(_film_time + dt, _actor.clip_length("Hover"))
    while _next_event < _events.size() and clip_time >= float(_events[_next_event][0]):
        _next_event += 1
        (_events[_next_event - 1][1] as Callable).call()
    if clip_time >= _length:
        _finish()


## 値ごとの速さ、向きの速さ、機体の速さを覚える。次の動きが、この勢いから始まる
func _keep_pace(dt: float) -> void:
    for key: String in REST:
        var now := float(_val[key])
        _rate[key] = clampf((now - float(_val_was.get(key, now))) / dt, -900.0, 900.0) if _bent else 0.0
        _val_was[key] = now
    if not _path.is_empty():
        _yaw_rate = rad_to_deg(angle_difference(_yaw_was, _root.rotation.y)) / dt
    _yaw_was = _root.rotation.y


func _advance_values(dt: float) -> void:
    if not _bent:
        return
    for key: String in _tween.keys():
        var w: Array = _tween[key]
        w[2] = minf(float(w[2]) + dt, w[3])
        _val[key] = lerpf(w[0], w[1], _curve(float(w[2]) / float(w[3]), w[4])) + _carry(w[5], w[2], w[3])
        if w[2] >= w[3]:
            _tween.erase(key)
    # 8の後など、回したまま残った体の向きを、機体の向きへ移す
    if phase == "attack" and id == BURN and absf(float(_val.yaw)) > 0.01:
        # 浮きの揺れで胴は中心から少しずれている。向きを移しても、胴の場所は変えない
        var bob: Vector3 = (_actor.joints["Body"] as Node3D).position
        bob = Vector3(bob.x, 0.0, bob.z).rotated(Vector3.UP, _root.rotation.y)
        _root.global_position += bob - bob.rotated(Vector3.UP, deg_to_rad(_val.yaw))
        _root.rotation.y = wrapf(_root.rotation.y + deg_to_rad(_val.yaw), -PI, PI)
        _val.yaw = 0.0
        _tween.erase("yaw")


## 向きを変える。回る速さは、少しずつ上げ、少しずつ落とす
func _swing(gap: float, rate: float, dt: float) -> void:
    _yaw_rate = move_toward(_yaw_rate, clampf(gap * 5.0, -rate, rate), 620.0 * dt)
    _root.rotation.y += deg_to_rad(_yaw_rate) * dt


func _steer(dt: float, step: float) -> void:
    if phase == "attack" and not _track.is_empty() and clip_time < float(_track.until):
        var rate := float(_track.rate)
        if _track.has("from"):
            rate *= smoothstep(0.0, 0.5, clip_time - float(_track.from))
        _swing(_bearing(_player + _run * float(_track.lead)), rate, step)
    elif phase != "idle" and phase != "entry" and _path.is_empty() and step > 0.0:
        _swing(0.0, 400.0, step)                   # 狙いを決めた後も、勢いを残して止まる
    var rode := not _hook.is_empty() or not _path.is_empty()
    _advance_path(step)
    if not _slide.is_empty() and step > 0.0:
        _slide.age = minf(float(_slide.age) + step, _slide.dur)
        var at: Vector3 = (_slide.from as Vector3).lerp(_slide.to, _curve(float(_slide.age) / float(_slide.dur), _slide.ease))
        at += (_slide.speed as Vector3) * _carry(1.0, _slide.age, _slide.dur)
        _root.global_position.x = at.x
        _root.global_position.z = at.z
        if _slide.age >= _slide.dur:
            _slide = {}
    if phase == "idle":
        if _carried:
            _velocity = _speed
            _carried = false
        _velocity = _velocity.lerp(_want, 1.0 - exp(-dt * 2.2))
        _root.global_position += _velocity * dt
        _root.rotation.y += _turn * dt
        _yaw_rate = rad_to_deg(_turn)
    else:
        _velocity = _velocity.rotated(Vector3.UP, _curl * dt) * exp(-dt * (3.0 if _curl == 0.0 else 1.7))
        if phase in ["hurt", "fall", "attack"] and _slide.is_empty() and not rode:
            _root.global_position += _velocity * dt


func _think(dt: float, stunned: bool) -> void:
    if stunned:
        _want = Vector3.ZERO
        _turn = 0.0
        return
    _wait -= dt
    var off := _flat(_player - _root.global_position)
    var far := off.length()
    var out := off.normalized()
    var turn := _bearing(_player)
    _orbit_swap -= dt
    if _orbit_swap <= 0.0:
        _orbit_swap = _rng.randf_range(1.6, 3.6)
        _orbit = 1.0 if _rng.randf() < 0.5 else -1.0
    _want = Vector3.UP.cross(out) * _orbit * 2.1
    if far > KEEP.y:
        _want += out * minf(6.0, (far - KEEP.y) * 1.6)
    elif far < KEEP.x:
        _want -= out * minf(3.0, (KEEP.x - far) * 1.9)
    _turn = move_toward(_turn, clampf(deg_to_rad(turn) * 2.4, -1.25, 1.25) if absf(turn) > 3.0 else 0.0, dt * 4.0)
    if _wait > 0.0:
        return
    if _forced != 0:
        var n := _forced
        _forced = 0
        _begin(n)
        return
    if not automatic or far > 15.0:
        return
    if not furious and health <= Tuning.fury:
        furious = true
        _begin(8)
        return
    if furious and heat >= 2 and not 8 in _recent and far > 3.6 and _rng.randf() < 0.35:
        _begin(8)
        return
    if not _choose():
        _wait = 0.2


## 進む向きの変わり方から、機体を傾ける。回転翼の面が先に倒れ、胴は遅れて従う
func _lean(dt: float) -> void:
    var now := _root.global_position
    var speed := _flat(now - _last_at) / dt
    _speed = speed.limit_length(16.0)
    _last_at = now
    var back := Basis(Vector3.UP, -_root.rotation.y)
    var was := _push
    _push = _push.lerp(speed.limit_length(14.0), 1.0 - exp(-dt * 7.0))
    var gain := back * ((_push - was) / dt).limit_length(26.0)
    var drift := back * _push
    var goal := Vector2(gain.z * 0.010 + drift.z * 0.012, -gain.x * 0.011 - drift.x * 0.018)
    if phase == "fall" or _burnt:
        goal = Vector2.ZERO
    # 道の上を飛ぶ間は、傾きは技が決めている。抜けた後に、少しずつ戻す
    _share = move_toward(_share, 1.0 if _path.is_empty() and _hook.is_empty() else 0.2, dt * 1.2)
    goal = goal.limit_length(0.30) * _share
    _actor.disc(goal.x - _tilt.x, goal.y - _tilt.y)
    _tilt = _tilt.lerp(goal, 1.0 - exp(-dt * 5.0))
    _actor.lean(_tilt.x, _tilt.y, 0.0)


func _crash(dt: float) -> void:
    _actor.rotor_speed = _keys([[0.0, 1.0], [0.4, 0.92], [1.5, 0.50], [1.8, 0.28], [2.9, 0.0]], clip_time)
    if clip_time >= CRASH_AT and _landed == 0:
        _landed = 1
        fire.crash(_flat(_root.global_position))
    elif clip_time >= DROP_AT and _landed == 1:
        _landed = 2
        fire.thump(_flat(_actor.muzzle("L").origin))
    fire.smoke(_actor.tail_point() if _landed == 0 else _actor.body_point(), dt)


func _foresee() -> void:
    alerts.clear()
    if phase != "attack":
        return
    var pace := Tuning.tempo * (Tuning.fury_tempo if furious else 1.0)
    for s in _strikes:
        if clip_time >= float(s.until):
            continue
        var eta := (float(s.t) - clip_time) / pace
        var key := "%s/%d/%d" % [clip, _seq, s.n]
        var at := _spot if s.kind == "drop" and clip_time > 1.4 or s.kind == "cut" and not _path.is_empty() else ground().origin
        if s.kind in ["sweep", "great", "pincer", "arc"]:
            # 弾の線が届くまでの秒。線の向きと動きから見る
            var lane := line_to(_player)
            if clip_time >= float(s.t):
                eta = lane.eta
                if s.kind != "pincer":
                    key += "/%s%d" % [lane.gun, int(lane.side)]
            alerts.append({"kind": s.kind, "eta": eta, "end": 1.0, "key": key, "at": at, "way": lane.way})
        else:
            alerts.append({"kind": s.kind, "eta": eta, "end": (float(s.until) - clip_time) / pace, "key": key, "at": at, "way": _ahead()})
    alerts.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.eta < b.eta)


var _line_was := {"L": INF, "R": INF}

## いちばん先に来る弾の線。eta 届くまでの秒、way 線が動いて来る向き、side どちらの側から来るか
func line_to(p: Vector3) -> Dictionary:
    var best := {"eta": 9.0, "way": Vector3.ZERO, "side": 0.0, "gun": ""}
    for side: String in SIDES:
        var at := _actor.muzzle(side)
        var axis := _flat(at.basis.z).normalized()
        var to := _flat(p - at.origin)
        var gap := angle_difference(atan2(axis.x, axis.z), atan2(to.x, to.z))
        var was: float = _line_was[side]
        _line_was[side] = gap
        if was == INF or _stream.is_empty():
            continue
        var rate := (was - gap) * 60.0         # + なら、線は左回りに近づく
        if absf(rate) < 0.05 or signf(rate) != signf(gap):
            continue
        var eta := maxf(0.0, (absf(gap) - asin(clampf(0.5 / maxf(0.6, to.length()), 0.0, 1.0))) / absf(rate))
        if eta < float(best.eta):
            best = {"eta": eta, "way": Vector3.UP.cross(to.normalized()) * signf(rate), "side": signf(rate), "gun": side}
    return best


static func _keys(keys: Array, t: float) -> float:
    if t <= float(keys[0][0]):
        return keys[0][1]
    for i in range(1, keys.size()):
        if t < float(keys[i][0]):
            return lerpf(keys[i - 1][1], keys[i][1], smoothstep(keys[i - 1][0], keys[i][0], t))
    return keys.back()[1]
