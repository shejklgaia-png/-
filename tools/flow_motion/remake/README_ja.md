# 大剣の攻撃の作り直し（作りかけ）

2026-12-28 からの、大剣・長剣の攻撃の作り直しの一式。**この枝 `claude/great-sword-remake` は `main` へ入れる前の物。** 残りの技がそろい、了承をもらってから `main` へ入れる。

## 先に読む
- 決まり：`docs/agent/RULES_MOTION_ja.md` の「大きい剣の振り方の決まり」
- 意図・時間割・値・出た問題と直し方：`docs/agent/MOTION_FIX_LOG_ja.md`（12が、袈裟斬りの間の動き）
- 絵：`docs/agent/img/great_sword_basic_swing.jpg`、`great_sword_basic_swing_motion.jpg`

## 今の状態
| 物 | 状態 |
|---|---|
| 袈裟斬り `FLOW_1` | 了承済み。この枝の `assets/arms/poses.gd` に入れてある（変わったのは、この技の153行と `strike`・`low` だけ） |
| 剣の弧の道 | 袈裟斬りの分を作り直した（`assets/sword_fx/paths.gd`） |
| 肩幅の広い腕の合わせ方 | `scripts/sera_arms.gd` の `_swing_in`。大剣・長剣のコンボセットの全部の技に効く |
| フロウの残りの決めポーズ | **了承済み**（本人「よいです」）。鍵は `data/kf/ktab.pkl`（元は `data/kf/keys.pkl`）。変える時は絵を見せて聞く |
| フロウの間の動き（前の技が袈裟斬り） | 切り上げ `FLOW_U_K`・右2連 `FLOW_SR_K`・左2連 `FLOW_SL_K`・溜め `FLOW_V_K`・`FLOW_H`・溜め斬り `FLOW_A`・`FLOW_M` を `author/nf.py` で作った。**動きも了承済み**（本人「はいOKです進めて」）。結果は `data/w_*.pkl.xz` |
| フロウの間の動き（ほかの前の技） | できた。了承待ち。`author/nf.py` の `derive`・`der.sh` |
| ヘヴィ | できた。了承待ち。`author/nh.py`（`author/heavy.py` は前の試作） |
| ノーマル3段 | できた。了承待ち。`author/normal2.py`（`author/normal.py`・`put5.py`・`normal3/` は前の試作） |
| ゲームへ入れる物 | `trial/`（スクリプトは `.gd.txt`、表は `trial/data/*.xz`）。`assets/arms/poses.gd`・`assets/wr05/poses.gd`・`fingers.gd`・`assets/sword_fx/paths.gd`・`scripts/sera_{arms,wr05,wr05_timing,rig,hammer}.gd` に当たる |

`trial/` はその時の `main` から作った写し。入れる時は、最新の `main` との差だけを当てる。

## 始め方
1. `bash tools/flow_motion/remake/setup.sh Godot4.7.2の実行ファイル`（Pythonは numpy・scipy・numba・Pillow が要る。画面を撮るには xvfb と ffmpeg）
2. `cd /home/user/flowwork/author && bash b1.sh t1 && python3 same.py t1 r2`。「同じ」と出れば、了承済みの袈裟斬りを作り直せている。

道具は `/home/user/flowwork` にある前提で書いてある。

## 道具（`author/`）
| 道具 | すること |
|---|---|
| `flow.py`・`make.py`・`rig.py` | 鍵から全コマの姿勢を解く。袈裟斬りの鍵は `LRX`・`OUTA`・`HITA`・`MIDA`・`EKA`・`cutL`・`RETK` |
| `b1.sh 名前` | 袈裟斬りだけを解いて測る（約30秒） |
| `frames.py 名前 始 終 刻み` | 1コマずつ、体とのすき間、ひじ、手首、剣の傾け |
| `dbg.py 名前 始 終` | 鍵と結果の差。計算が無理をしている所が分かる |
| `jump.py 名前 始 終` | 1コマで大きく動く関節 |
| `meas.py`・`jit.py`・`elbow.py` | 溜め・振り・止めの長さと斬る面、速さの山、当たりの腕 |
| `kf.py`・`kf.sh`・`kfsheet.py` | 決めポーズの書き出し、撮影、一覧 |
| `kp.py`・`ks.py 名前 回数 種` | 残りの技の決めポーズ。斬る面の傾きを変えて基本の振りと同じ持ち方で解く。条件（右ひじ、胴体と頭のすき間、手首）を付けて探す |
| `km.py`・`km2.py` | 了承済みの当たりから、斬る面を少しずつ倒して追いかける（切り上げの当たりで使った。いきなり探すと、柄が顔に入る形しか出なかった） |
| `ka.py 絵`・`kw.py`・`kws.py` | 決めポーズをまとめる、`kf.sh` で撮るファイルにする、基本の振りと並べた一覧にする |
| `put1.py 名前` | 袈裟斬りを `game/` の表へ入れる。`strike` と `low` も入れ替える |
| `play.sh 名前`・`strip1.py` | ゲームで通して1コマずつ撮る。連続写真にする |
| `ingame.py 名前` | ゲームで再生した時の、剣の一番低い所と体の沈み |
| `arms1.sh 名前 腕…`・`rarm.py 記録.json…` | ほかの腕で撮り、右ひじと剣の一番低い所を測る |
| `nf.py 出力名 技…` | 残りの技の間の動きを解く（`DRAFT=1` が要る。`FAST=1` で速い確認） |
| `kt.py` | 選ばれた決めポーズを、鍵の形へ直す |
| `fr.py 名前 技 [始 終 刻み]`・`sh.py 名前 技 絵 カメラ コマ` | 1コマずつの測定と絵 |
| `floor.py 名前 技 始 終` | 2連の回転中に、ゲームが体を足すれすれまで沈めた時の剣先の高さの見積もり |
| `putn.py 表 結果…` | 技を試しの表へ入れ、前の技の最後とつなぐ。`strike`・`low` も入れ替える |
| `film.sh game\|gbase 名前 並び`・`ig.py 名前 [技]` | 実際のゲームで通して撮る、ゲーム内の右ひじ・剣の最低・速さを測る |
| `arms2.sh 並び 腕[:武器:グループ]…`・`hitnum.py 記録…` | ほかの腕・長剣で記録だけ取る、当たりの右ひじ・速さ・剣の最低を並べる |
| `cmpmov.py 出力 新:前:見出し:始-終…` | 今のゲームと並べた動画（ふつうの速さと1/4） |

剣の弧の道は `tools/sword_fx/record.tscn` に `only=FLOW clips=FLOW_1` を付けて録り、`make_paths.py 出力 add` で足す。

`data/` は、了承済みの袈裟斬り（`r2`）と、前の試作の全部の技（`r24s`）。`data/kf/` は残りの技の決めポーズ（`setup.sh` が `out/kf/` へ置く）。

## 間の動きで分かったこと（2026-12-28）
- **左の止めからのつなぎ**は、剣をその場に残し、体が下をくぐって頭上から背中側へ下ろす。左手だけで持つ間は、刃の向きを左手首が楽な向きで決める（右手首の都合で決めると、剣が最大98度傾いて落ちた）。
- **左2連の回転中**は、左手を柄の端に持ったまま滑らせない。つばの近くへ滑らせると、余った柄が左の前腕に14コマ重なり、手首も104度まで曲がった。端のままなら重なりは回転の大半で0になる。
- **右手へ渡して回す形は不採用**（剣の傾き38度、胸との重なり12cm）。
- **2連は、回転の間ずっとゲームが体を足すれすれまで沈める**（2撃目の高さへ合わせるため）。体を浮かせても、その分だけ余計に沈むので効かない。剣先を足の裏より高く保つ。`floor.py` で見る。
- **当たりの止めが短い技**は、沈んだ体が戻り切る前に剣が下を通る。当たりの後だけ剣の道を寝かせて体を浮かせる（`nf.py` の `lift`）。
- **回転中の刃先は、地面から見た向きで決める**（`world_d`）。体から見た向きで決めると、途中で剣が止まって見えた。
