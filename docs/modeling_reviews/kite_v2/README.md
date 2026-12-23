# KITE — 現行モデルの編集原本（2026-12-24）

ゲームで使うのは `kite_gate/KITE.glb` と、そこから書き出した `kite_gate/kite_motion_bank.res`。このフォルダはゲームへ取り込まない。

- `KITE.blend`：編集原本。`report.json`：部品別の面数（合計16,082三角形）。
- `generator/`：モデルと動作の生成スクリプト（Blender/bpy）。`generator/` の中で `python3 build.py`。出力は `out/KITE_v2.glb`。
- 全高3.6m、上+Y、前+Z、66メッシュ。`KITE.glb` に入っている動作は基本の10種（Idle、Walk、Claw、Hit、Down、Transform、Transform_Back、Flight_Idle、Flight_Bank、Flight_Charge）。
- `KITE_motions.glb`：動作の原本。基本の10種、浮遊待機、14の技と「天鉤・空振り」。**モーションスタジオの `machines/kite/model.glb` と同じファイル**で、ゲームの動作バンクはここから書き出す。
- 技の作り方：`generator/moves.py` に、技ごとの設計の意図と、時刻ごとの姿勢を書く。`acts.py` が関節に直し、`python3 mk.py 元.glb 出力.glb` で組み込む（床への沈み、足の届き、始めと終わりの一致も表示）。スタジオへの登録は `python3 register_studio.py 今のmodel.glb 出力.glb kite_moves.gdの場所`。
- 当たる時間、移動、合図、狙いは `kite_gate/kite_moves.gd` の表。動作の秒数を変えたら、ここも合わせる。
- モデルか動作を変えたら `tools/kite/build_motion_bank.gd` でバンクを作り直す。

2026-12-24のボスの規則（上限なしの原本を合格させてから20,000三角形以内へ削減）より前に、一つのモデルとして作った。面数は上限内だが、上限なしの原本はない。
