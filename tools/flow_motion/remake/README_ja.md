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
| フロウの残り | 決めポーズの静止画まで作った（`data/kf/keys.pkl`。**まだ選んでもらっていない**）。間の動きはこれから。`flow.py` に残る前の試作の鍵は、新しい持ち方と止めに合っていない |
| ヘヴィ | これから。`author/heavy.py` は前の試作 |
| ノーマル3段 | これから。`author/normal.py`・`put5.py` と `normal3/normal3.patch`（`sera_rig.gd`・`sera_wr05.gd`・`sera_wr05_timing.gd`）は前の試作で、まだ当てていない |

袈裟斬りの止めの形が変わったので、フロウの次の技は、出だしが合っていない。この枝のまま配らない。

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

剣の弧の道は `tools/sword_fx/record.tscn` に `only=FLOW clips=FLOW_1` を付けて録り、`make_paths.py 出力 add` で足す。

`data/` は、了承済みの袈裟斬り（`r2`）と、前の試作の全部の技（`r24s`）。`data/kf/` は残りの技の決めポーズ（`setup.sh` が `out/kf/` へ置く）。
