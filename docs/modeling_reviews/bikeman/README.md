# バイクマン — ボス機体の編集原本（2026-12-24）

ゲームで使うのは `bikeman_gate/BIKEMAN.glb`。このフォルダはゲームへ取り込まない。

- `source/`：上限なしの原本（65,740三角形、`SeraBoss.glb`・`.blend`）。`generator_source/` がその生成スクリプト。
- `BIKEMAN.blend`：ゲーム用に削減したモデル。`generator_game/` がその生成スクリプト（`python3 build.py --bake`、Blender/bpy）。丸い部品の角数を下げ、面取りを省いた（`lod.py`）。
- ゲーム用の合計は19,298三角形：Torso 7,794、Hull 4,484、Arm_L/R 各2,156、Leg_Main 932、Leg_Side_L/R 各602、Head 572。発光部と隠れた部品も含む。
- 全高8m、上+Y、前+Z、8メッシュ、骨50本、スキン1。動作は待機（`Idle-loop`、10秒）だけ。関節の位置と待機の動きは原本と同じ。
- `comparison.png`：ゲームの描画での見比べ（各組の左が原本、右がゲーム用）。
- 専用リグの敵なので、プレイヤー機体のパーツとの混成換装は対象外。
