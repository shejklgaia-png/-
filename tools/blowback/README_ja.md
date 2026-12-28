# 吹っ飛びとノックダウンの動きを作る道具

決まりは `docs/agent/RULES_MOTION_ja.md` の「吹っ飛びとノックダウン」。制作用の計算、測定、撮影で、CIや既存テストではない。Godot 4.7.2、Python 3、numpy、scipy が要る。

| 名前 | 動き | コマ(1/60秒) |
|---|---|---|
| `Blowback` | 後ろへ縦に3/4回転して、頭を敵の側にうつ伏せで叩きつけられてから立つ | 100 |
| `Knockdown` | 仰け反って後ろへよろけ、片ひざをつき、少し止まって立つ | 136 |
| `Falldown` | 頭を画面の左にして、体の縦の軸で約0.9回転し、うつ伏せに叩きつけられて立つ | 115 |

## 表を作り直す
```bash
bash tools/blowback/motion/make.sh      # assets/sera_blowback_data.gd を書き直す
```
- `anim2.py`：体と腕の向き、足の着く位置を決めて、19関節を毎コマ解く。`knock()` がノックダウン。`blow()` は片ひざで着く前の吹っ飛びで、今は使っていない。
- `axis.py`：`axis(回る角度, 床に着く時に残す角度, 叩きつけのコマ, 距離, 逆ひねり)` が3つ目。270 は胸が先に上を向く向き、-450 はその逆。
- `flip.py`：`flip(叩きつけのコマ, 距離, 起き上がり始めのコマ, 起き上がりの長さの倍率, 床に着く時の体の角度)` が今の吹っ飛び。起き上がりは3回目の後半を0.8倍に縮める。
- 表は標準機の姿勢だけ。機体ごとの床合わせ、足止め、腕と剣のよけは `scripts/sera_blowback.gd`。

## 測る、撮る
Godotの窓が要るので、画面のない所では `xvfb-run` を付ける。
```bash
godot --path . --fixed-fps 60 --audio-driver Dummy res://tools/blowback/gauge.tscn -- sets=WHT,KAM weapons=AMB:AMB from=front,left clips=Falldown
godot --path . --fixed-fps 60 --audio-driver Dummy res://tools/blowback/again.tscn -- WHT
godot --path . --fixed-fps 60 --audio-driver Dummy res://tools/blowback/live.tscn -- level=hard hold=1 more=1 secs=45
godot --path . --fixed-fps 60 --audio-driver Dummy --resolution 540x960 res://tools/blowback/hit.tscn -- what=down cam=game out=/tmp/blowback
```
- `gauge`：床への入り、足の滑り、手首、1コマの跳ねを、機体と武器と向きごとに出す。`pads=1` で肩当ての1コマの変化。
- `again`：シールドが切れた後、間隔を変えて当て続け、受けた数と無敵の範囲を出す。引数は脚の部品。
- `live`：ビットタラン戦をそのまま流し、どの攻撃でどの動きが出たかと、無敵の間に体力が減っていないかを数える。最後の `H` の行は、吹っ飛びの途中で減った回数と、立ってから次に減るまでのコマ。`more=1` は、ノックダウンの途中に1回ずつ足して当てる。
- `fight`：ビットタランの本物の攻撃を、立つ場所を決めて受け、飛ぶ向きと「敵から見て外側」との差、頭の向き、動いた距離を出す。`want=sweep|kick|stomp a=敵から見た角度 r=距離`、`fall=1` で3回目、`fall=2` でノックダウン。`shoot=1` と、前もって出た `SHOT` の行の値で、真上から撮る。
- `others`：ほかのボスの戦いで攻撃を受け続け、飛ぶ向きと外側との差を技ごとに出す。引数は場面のファイルと秒数。
- `hit`：決まった間合いで当てて撮る。`what=kick|break|down|fall`、`cam=game|side|top`。
