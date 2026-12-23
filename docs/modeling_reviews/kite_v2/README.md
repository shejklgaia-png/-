# KITE — 現行モデルの編集原本（2026-12-24）

ゲームで使うのは `kite_gate/KITE.glb` と、そこから書き出した `kite_gate/kite_motion_bank.res`。このフォルダはゲームへ取り込まない。

- `KITE.blend`：編集原本。`report.json`：部品別の面数（合計16,082三角形）。
- `generator/`：モデルと動作の生成スクリプト（Blender/bpy）。`generator/` の中で `python3 build.py`。出力は `out/KITE_v2.glb`。
- 全高3.6m、上+Y、前+Z、66メッシュ。動作は10種（Idle、Walk、Claw、Hit、Down、Transform、Transform_Back、Flight_Idle、Flight_Bank、Flight_Charge）。
- モデルか動作を変えたら `tools/kite/build_motion_bank.gd` でバンクを作り直す。

2026-12-24のボスの規則（上限なしの原本を合格させてから20,000三角形以内へ削減）より前に、一つのモデルとして作った。面数は上限内だが、上限なしの原本はない。
