# コンボセット「フロウ」の動きを作る道具

**今ゲームに入っている大剣の動きは、ここの後に [`remake/`](remake/README_ja.md) で作り直した物（2026-12-28）。** ほかの武器へ使う時は `docs/agent/MOTION_REUSE_GUIDE_ja.md`、記録の判定は `swing.py`、撮影と記録は `film.tscn`。下は、最初の版（v754・v756）を作った時の手順。

`assets/arms/poses.gd` の `FLOW_*`（v754、v756で作り直し）を作った計算。表を手で直さず、ここの鍵（腰・胸・握り・刃先の向き）を直して作り直す。守る決まりは `docs/agent/RULES_MOTION_ja.md` の「大きい剣の振り方の決まり」。

## 置き方
作業用フォルダに、このフォルダを `author/`、本編の写しを `game/`、結果用に `out/` を並べる。`out/poses_before.gd` に、フロウを足す前の表を置く：
`git show dd4eb4b~1:assets/arms/poses.gd > out/poses_before.gd`
要る物は Python 3（numpy、scipy）と Godot 4.7.2。

## 作る
1. `bash author/build.sh`（全部で約4分）。`ONLY=FLOW_1,FLOW_M bash author/build.sh` なら、その技だけ。最後に `game/assets/arms/poses.gd` のフロウの行だけを差し替える（`put.py`。ほかの動きの行は変えない）。
2. 剣の弧の道：`tools/sword_fx/record.tscn -- only=FLOW` と `make_paths.py <記録のフォルダ> add`。コンボ画面の見本の絵：`preview.tscn -- only=FLOW`。

| ファイル | 役目 |
|---|---|
| `flow.py` | 技ごとの鍵。`PLN(角度, 面の傾き)` は、斬る線を1枚の面に乗せる |
| `make.py` | 鍵から全身の関節を解く。腕の届く長さ、ひじの向き、体への刺さり、床、頭の水平、肩の付いて回り、時間方向のならし |
| `share.py` | 振り抜きを共通にする、出だしをゆっくり加速させる（`easein`）、つなぎ目を前の技の最後の姿勢に合わせる（`joins`） |
| `shape.json`・`shape.py`・`hull.py` | 刺さりを測るための、標準機と両手剣の実際の形 |

## 測る（直すたびに見る）
- `straight.py ../out/r24s.pkl FLOW_1 FLOW_M`：斬る線が1枚の面からどれだけずれるか。`line.py`：当たる瞬間の、肩・手首・剣先の折れ。
- `jit.py ../out/r24s.pkl`：剣・手・ひじ・頭の、速さの山と急な変化。山が2つある時は、振りが途中で止まっている。
- `join.py ../out/r24s.pkl`：前の技の最後と、次の技の最初の姿勢の差。
- `om.py ../out/r24s.pkl 技の名前`：刺さりや床を避けるために、計算が剣の向きを決めた形からどれだけ傾けたか。**15度を超える所は、鍵に無理がある。計算に任せず、鍵の方を直す**（がちゃつきの一番の原因だった）。
- 実際のゲームで：`film.tscn`（連続写真。`seq=K,SR,V2 cam=back`）、`check.tscn`（足・剣先の高さ、折れ、溜めの出方、追いかける距離）、`pierce.tscn` と `hull.py`（実際の形での刺さり）。
