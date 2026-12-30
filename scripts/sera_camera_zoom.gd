extends RefCounted
## 離れるほど画角を狭めて、相手を大きく見せる。近い時は、これまでの広さのまま。全部の戦闘が main.gd から使う。
## ボスごとの値は、戦闘の _camera_zoom() が返す(返さない戦闘は PLAIN)。
##   near  寄せ始める間合い(m。自機と的の中心の間)
##   far   寄せ切る間合い(m)
##   most  寄せる上限(倍)。1.0 は寄せない
##   room  今どこまで寄せてよいか(0〜1)。速い技の前や、広く見せたい場面では 0 を返して早めに戻す
##   calm  これより遠く(m)へ引かないと収まらない時は、引く代わりに見上げて、下に空いている所まで使う。0 は使わない
##   lift  0〜1。見上げてよい割合
##   side  相手の端と、画面の左右の端の間に空ける幅(画面の幅に対する割合)
##   hurry 新しい収め方へ移る速さの倍率。急に離れて、引きすぎる前に移りたい時だけ 1 より大きくする
##   toward 左右の映す中心を、相手(0)と自機(1)のどちらへ寄せるか。書かなければ TOWARD
##   top   相手の頭の上に空ける高さ(画面の高さに対する割合。体力の表示の分)
const PLAIN := {"near": 4.0, "far": 9.0, "most": 1.5, "room": 1.0, "calm": 24.0, "lift": 1.0, "side": 0.045, "top": 0.195}
const OFF := {"most": 1.0}  # 寄せない戦闘
const IN_SPEED := 0.6  # 寄る速さ。1秒に変わる倍率
const OUT_SPEED := 2.5  # 戻る速さ
const SOFT := 7.0  # 動き出しと止まり際のなめらかさ
const SHOULDER := 0.5  # 離れた時、肩越しの角度をこの割合まで減らす。左右に離れすぎず、自機が画面の端へ寄らない
const APPROACH := 0.6  # 離れている間の、引いた後に戻る速さ(これまでに対する割合)
const TOWARD := 0.60  # 左右の真ん中を、相手(0)と自機(1)のどちらへ寄せて映すか。自機を画面の中ほどへ寄せる
const BLEND := 2.0  # near からこの長さ(m)をかけて、これまでの収め方から新しい収め方へ移る
const SHIFT_IN := 1.6  # 新しい収め方へ移る速さ(1秒に進む割合)
const SHIFT_OUT := 3.0  # これまでの収め方へ戻る速さ
const FEET := 0.575  # 寄せ切った時に、自機の足元を置く高さ(画面の上から)。操作の円(初めの位置は高さの60〜74%)と、親指の上に出す
static var allowed := true  # 確認用。false にすると、全部の戦闘がこれまでのカメラに戻る
var weight := 0.0  # 0 はこれまでの収め方、1 は新しい収め方。間合いが急に変わっても、絵は急に変えない
var _shift := 0.0
var fits := false  # 今のコマは、新しい収め方で画面を決めている
var toward := TOWARD  # 今の、映す中心の寄せ方。値が変わっても急に動かさない
var amount := 1.0
var lift := 0.0  # 見る点を上げる高さ(m)。寄せた分だけ、下に空いている所まで絵を下げて使う
var _wish := 0.0  # 形をきれいに収めるのに要る距離(m。1つ前のコマ)
var _soft := 0.0  # それを、急に増えないようにならした物
var _speed := 0.0
var _base := 0.0  # 寄せていない時の画角
var _set := 0.0  # 最後に自分が入れた画角

static func on(values: Dictionary) -> bool:
    return allowed and float(values.get("most", 1.0)) > 1.0

## 0 はこれまでのカメラのまま、1 は新しい収め方
static func blend(values: Dictionary, separation: float) -> float:
    var near := float(values.get("near", PLAIN.near))
    return smoothstep(near, near + BLEND, separation) if on(values) else 0.0

static func goal(values: Dictionary, separation: float) -> float:
    var far := smoothstep(float(values.get("near", PLAIN.near)), float(values.get("far", PLAIN.far)), separation)
    return lerpf(1.0, float(values.get("most", PLAIN.most)), far * clampf(float(values.get("room", 1.0)), 0.0, 1.0))

## 収めるのに要る距離を返す。wish はきれいに収まる距離、must は画面から出ない距離。急に増えた分は、少し待ってから引く
func ease_fit(wish: float, must: float) -> float:
    _wish = wish
    if _soft <= 0.0:
        _soft = wish
    return maxf(must, minf(wish, _soft))

## 肩越しの角度に掛ける割合
func shoulder() -> float:
    return lerpf(1.0, SHOULDER, weight)

## 引いた後に戻る速さに掛ける割合。画角も同時に寄るので、その分だけゆっくり戻し、急に大きくしない
func approach() -> float:
    return lerpf(1.0, APPROACH, weight)

## 近い間は、これまでの距離をそのまま使う。離れ始めた時に、そこから続ける
func keep(radius: float) -> float:
    _wish = radius
    _soft = radius
    return radius

func advance(camera: Camera3D, values: Dictionary, separation: float, feet: Array, delta: float) -> void:
    if not on(values) and amount <= 1.0 and lift <= 0.0 and _shift <= 0.0:
        return
    var to := blend(values, separation)
    _shift = move_toward(_shift, to, (SHIFT_IN * float(values.get("hurry", 1.0)) if to > _shift else SHIFT_OUT) * maxf(delta, 0.0))
    weight = smoothstep(0.0, 1.0, _shift)
    toward = lerpf(toward, float(values.get("toward", TOWARD)), 1.0 - exp(-8.0 * maxf(delta, 0.0)))
    _soft = _wish if _soft >= _wish else lerpf(_soft, _wish, 1.0 - exp(-lerpf(11.0, 4.0, smoothstep(2.5, 6.0, separation)) * maxf(delta, 0.0)))
    if _base <= 0.0 or not is_equal_approx(camera.fov, _set):
        _base = camera.fov   # 画面の大きさや設定が変わって、ほかの所が画角を入れ直した
    var want := ((goal(values, separation) if on(values) else 1.0) - amount) * SOFT
    want = clampf(want, -OUT_SPEED, IN_SPEED)
    _speed = lerpf(_speed, want, 1.0 - exp(-10.0 * maxf(delta, 0.0)))
    amount = clampf(amount + _speed * delta, 1.0, 3.0)
    camera.fov = rad_to_deg(2.0 * atan(tan(deg_to_rad(_base) * 0.5) / amount))
    _set = camera.fov
    var most := float(values.get("most", PLAIN.most))
    var share := clampf((amount - 1.0) / maxf(most - 1.0, 0.01), 0.0, 1.0)
    var calm := float(values.get("calm", 0.0))
    if calm > 0.0:
        # 見上げていなければ要った距離に戻して比べる
        var flat := _wish + lift / maxf(0.05, tan(deg_to_rad(camera.fov) * 0.5) * 0.59)
        share = maxf(share, smoothstep(calm, calm * 1.35, flat))
    share *= clampf(float(values.get("lift", 1.0)), 0.0, 1.0) * weight
    var up := camera.global_basis.y.normalized()
    var out := -camera.global_basis.z.normalized()
    # 足元は、自機と、相手の手前の足のうち、低い所に映る方で決める。通り過ぎて相手が手前に来た時に、相手の足が下へ切れない
    var room := 1000.0
    for foot: Vector3 in feet:
        var at := foot - camera.global_position
        var depth := at.dot(out)
        if calm > 0.0:
            depth = minf(depth, calm * 1.1)   # 大きく引いた時の絵に合わせて上げすぎると、戻る時に足元が切れて、戻れなくなる
        var half := maxf(depth, 1.0) * tan(deg_to_rad(camera.fov) * 0.5)
        # 今の絵での足元の低さ(見る点から下へ何mか)。上げた分は引いて、元の低さに戻してから比べる
        var low := -at.dot(up) - lift * up.y
        room = minf(room, maxf(0.0, (FEET - 0.5) * 2.0 * half - low) / maxf(up.y, 0.1))
    lift = lerpf(lift, room * share, 1.0 - exp(-9.0 * maxf(delta, 0.0)))
    if share <= 0.0 and lift < 0.002:
        lift = 0.0
