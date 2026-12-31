# 仮想プレイヤーの試行と、戦闘の撮影・測定

ボス戦を画面なしで何十戦も回し、勝率、時間、技ごとの被弾を数える道具。どのボスにも同じ4人を使う(`players.gd`)。**合格させるために4人の腕前を変えない。**

| 物 | すること |
|---|---|
| `run.py` | 試行。`python3 run.py --game 写し --godot 実行ファイル --level hard --n 20 --who novice,middle,expert,masher`。`--habit right,left,front,back` 立ち回りの癖、`--trick 盾` 裏技、`--gear PLA` 右手の武器、`--live ファイル` 1戦ごとの途中経過、`--save 結果.json` |
| `players.gd` `pilot.gd` | 4人の腕前と、指1本の操作への変換 |
| `kite_view.gd` `kite_answers.json` | ボスごとに要る物。今出ている技と当たる秒を読む窓と、技ごとの正しい避け方(`probe.py` で測って書く) |
| `tricks.gd` `stall.gd` | 裏をかく動きと、戦いが止まる所を探す道具 |
| `probe.py` | 技×距離×避け方の当たり表 |
| `film.py` `reel.py` `fight_film.py` | 写真の一覧、技ごとの番号つき動画、同じ種の戦闘をロー・ハイで並べた動画 |
| `weigh.py` `pace.gd` `seen.py` `samepic.py` | 描く回数と三角形、描く以外の計算の時間、部品ごとの見える大きさ、前後の絵の差 |

- 新しいボスに使う時は、`〇〇_view.gd` と `〇〇_answers.json` を作り、`--scene` `--view` `--tuning` で渡す。
- 試行は本物の戦闘の場面をそのまま動かす。描くだけの係は止める。1戦(約2分)に、1コアで約40秒かかる。4つ並べて走る。
- 動画と写真は `xvfb-run` が要る。
- 時間の測定は、ほかの計算が動いていない時だけ信じる。PCの数字は前後の比べにだけ使い、スマホの速さとは書かない。
