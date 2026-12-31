extends RefCounted
## カイト戦の数値。出撃ゲートでノーマルかハードを選ぶ(sera_gate_menu.gd の LEVELS)。
## 値は、腕前を固定した仮想プレイヤー(tools/battle_bots)の勝率と時間の目標に合わせて決めた。1つだけ変えると釣り合いが崩れる。
## 自機の回避・EN・盾の手触りは、本人が良いと言ったビットタラン戦と同じ物(bittaran_tuning.gd)を借りる。
const SETTINGS := "user://kite_tuning.cfg"
const NORMAL := {"sera_hp": 800.0, "guard_cost": 1.2, "boss_hp": 2000.0, "power": 1.75, "rest": 1.0, "feint": 0.14, "tempo": 1.0, "chain": 0.35}
const HARD := {"sera_hp": 600.0, "guard_cost": 0.6, "boss_hp": 1880.0, "power": 3.4, "rest": 0.75, "feint": 0.26, "tempo": 1.06, "chain": 0.6}
static var level := "normal"
static var force := ""             # 試行の道具だけが使う。入っていれば、選んだ難しさより先に効く
static var sera_hp := 800.0        # 標準機(320)の体力。ほかの機体は比で変わる
static var guard_cost := 0.6
static var guard_back := 40.0      # 割れた盾が、また構えられるようになる残り
static var guard_regen := 0.0      # 構えている間の盾の回復
static var guard_most := 95.0      # 満タンの盾が、1回で減る上限
static var boss_hp := 1800.0
static var lower_hp := 500.0       # 下半身の耐久
static var lower_burst := 230.0    # 下半身がちぎれた時に本体へ入る損傷
static var wing_hp := 330.0        # 翼1枚の耐久。翼は、下半身を壊してから狙える
static var wing_burst := 290.0     # 翼が折れた時に本体へ入る損傷
static var floor_hp := 0.16        # 両翼が残っている間に、体力をこの割合より下へは減らさない
static var aside := 16.0           # 下半身が無くなった後、近い間に足す、肩越しのカメラの角度(度)
static var tear_stop := 0.15       # 部位が外れた瞬間に、全部が止まる秒
static var heavy_turn := 0.55      # 下半身が無く、翼だけで吊られている間の、向き直る速さ(倍)。両翼も折れると1に戻る
static var reel_rate := 1.0       # 攻撃の後によろけている間に斬られた時の倍率
static var reel_light := 1.35      # 両翼が折れて軽くなった後、よろけから立ち直る速さ(倍)
static var power := 1.3            # 攻撃の威力
static var bare_power := 1.3     # 両翼も折れて、身軽になった後の威力の倍率
static var rest := 1.0             # 技と技の間の長さ
static var feint := 0.14           # 溜めを伸ばす最大の秒数
static var chase_power := 1.3      # 盾が割れた所への追撃の威力の倍率(杭落としだけは元の威力)
static var mercy := 0.65           # 追撃が当たるのは、自機がまた動けるようになってから何秒後か
static var tempo := 1.0            # 技の速さ
static var fury_tempo := 1.10      # 点火した後に掛かる速さ
static var fury_rest := 0.75       # 点火した後に掛かる間
static var rise_first := 7.0        # 点火してから、最初の錐揉みまで
static var rise_again := 45.0       # 錐揉みの後、次に使えるまで
static var chain := 0.35           # 点火した後、続けて出す割合
## 重い武器(大剣、斧、ハンマー)への見返り。振るたびにENを使い、避ける分が減る代わりに、当てた時の実りを大きくする。片手の武器には効かない
static var heavy_wing := 1.0       # 翼を折る力に掛かる倍率
static var heavy_body := 1.0       # 大きな隙を斬った時の損傷に、さらに掛かる倍率
static var heavy_stun := 0.0       # 大きな隙に止めの一振りが入った時、よろける秒。0なら無し
static var heavy_rest := 6.0       # 次によろけるまでの間
static var _picked := "?"

static func picked() -> String:
    if _picked == "?":
        var file := ConfigFile.new()
        _picked = str(file.get_value("battle", "level", "")) if file.load(SETTINGS) == OK else ""
    return _picked

static func pick(to: String) -> void:
    _picked = to
    var file := ConfigFile.new()
    file.load(SETTINGS)
    file.set_value("battle", "level", to)
    file.save(SETTINGS)

## 戦闘の始めに一度呼ぶ
static func begin() -> void:
    level = force if force != "" else ("hard" if picked() == "hard" else "normal")
    var values := NORMAL.duplicate()
    if level == "hard":
        values.merge(HARD, true)
    var me: Object = load("res://kite_gate/kite_tuning.gd")
    for key: String in values:
        me.set(key, values[key])
