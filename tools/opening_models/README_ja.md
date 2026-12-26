# オープニングの重機・置き場・簡易屋根の作り方

どれもPythonで形を作り、Godotの場面ファイルへ詰める。ゲームはこのフォルダーを読まない（書き出しにも入らない）。
要る物：Python 3 と `numpy scipy numba bpy`、Godot 4.7.2。リポジトリの一番上で実行する。`OUT` は空のフォルダー。

| 作る物 | 手順 |
| --- | --- |
| 重機 `assets/opening/reclaimer_r02.bin` | `python tools/opening_models/reclaimer/reclaimer_r02.py assets/opening/reclaimer_r01.bin OUT/reclaimer_r02.bin`。関節の位置と名前は前の重機（r01）から読む |
| 積み込み場 `opening/environment/yard_road.scn` | `python tools/opening_models/yard/road_yard.py OUT`、`godot --headless -s tools/opening_models/yard/pack_yard.gd -- OUT res://opening/environment/yard_road.scn loading_yard` |
| 廃材置き場 `opening/environment/yard_shell.scn` | コミット 8f970a6 の `yard_shell.scn` を `dump_yard.gd` で `yard/raw/` へ書き出してから、`python tools/opening_models/yard/heaps.py OUT`、`pack_yard.gd -- OUT res://opening/environment/yard_shell.scn heaps` |
| 簡易屋根 `opening/environment/weighbridge_roof.scn` | `python tools/opening_models/weighbridge/crash.py OUT/crash.npz 6.3`（崩れ方の計算。約20秒）、`python tools/opening_models/weighbridge/build.py OUT/crash.npz OUT/raw`、`godot --headless -s tools/opening_models/weighbridge/pack_roof.gd -- OUT/raw res://opening/environment/weighbridge_roof.scn` |

- 同じ入力なら、毎回同じ結果になる。
- `weighbridge/machine.json.gz` は、屋根に突っ込む時の重機の形と姿勢（`dump_machine.gd` で取り出した物）。重機の形か、07Cの重機の動きを変えたら、取り直して計算し直す。
- 屋根の崩れは、重機の位置だけで決まる（`opening/cinema/shelter_fall.gd`）。重機の速さ（`crash.py` の `SPEED`）を変えたら、計算し直す。
