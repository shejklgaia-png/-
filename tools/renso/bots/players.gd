extends RefCounted
## 仮想プレイヤー。どのボスにも同じ腕前で使う。合格させるために、ここの数字を変えない(決めた日: 2026-12-30)。
##  react  構えを見てから、何の技か分かって指が動くまでの秒(標準のばらつき±15%)
##  read   正しい避け方を選べる割合。外した時は、遅れる、向きを間違える、何もしない、のどれかになる
##  jitter 避ける瞬間のずれ(秒、標準偏差)
##  greed  次の攻撃が迫っていても、もう一振りする割合
##  patience 隙でない時(相手が構えていない間)にも斬りに行く割合
##  guard  避ける代わりに盾で受ける割合
##  keep   様子を見る時の間合い(m、的の表面から)
##  tap    指が続けて叩く間隔(秒)
const LIST := {
    "novice": {"name": "初心者", "react": 0.46, "read": 0.50, "jitter": 0.13, "greed": 0.55, "patience": 0.75, "guard": 0.25, "keep": 3.0, "tap": 0.26},
    "middle": {"name": "中級", "react": 0.34, "read": 0.76, "jitter": 0.075, "greed": 0.28, "patience": 0.65, "guard": 0.18, "keep": 2.6, "tap": 0.20},
    "expert": {"name": "上級", "react": 0.25, "read": 0.94, "jitter": 0.035, "greed": 0.08, "patience": 0.80, "guard": 0.10, "keep": 2.2, "tap": 0.16},
    "masher": {"name": "連打だけ", "react": 9.0, "read": 0.0, "jitter": 0.0, "greed": 1.0, "patience": 1.0, "guard": 0.0, "keep": 1.0, "tap": 0.14},
}
## 立ち回りの癖。腕前と組み合わせる
##  circle 1 右回り / -1 左回り / 0 気分で変える   side 0 どこでも / 1 正面に居たがる / -1 背後を取りたがる
const HABITS := {
    "free": {"name": "癖なし", "circle": 0, "side": 0},
    "right": {"name": "右回り", "circle": 1, "side": 0},
    "left": {"name": "左回り", "circle": -1, "side": 0},
    "front": {"name": "正面", "circle": 0, "side": 1},
    "back": {"name": "背後", "circle": 0, "side": -1},
}
