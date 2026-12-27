# コンボセット「フロウ」の動きを作る道具

`assets/arms/poses.gd` の `FLOW_*`（v754）を作った計算。手で表を直さず、ここの鍵（腰・胸・握り・刃先の向き）を直して作り直す。

- `flow.py`：技ごとの鍵と、つなぎ・回転の決め方。`make.py`：鍵から全身の関節を解く計算。
- 要る物：Python 3（numpy、scipy）。
- 置き方：このフォルダを、作業用フォルダの `author/` へ写す。`../game/` に本編の写し、`../out/` に、`FLOW_*` を足す前の `poses.gd`（v753 の物）を `poses_before.gd` の名前で置く。`author/` の中で `python3 flow.py` を実行すると、`../game/assets/arms/poses.gd` を書く（約1分半）。
- 作り直したら、剣の弧の道も記録し直す：`tools/sword_fx/record.tscn -- only=FLOW` と `make_paths.py <記録のフォルダ> add`。見本の絵は `preview.tscn -- only=FLOW`。
- 見る所：ひじの向き、当たる瞬間の線、手の裏返り、足と刃先の床からの高さ（決まりは `AGENTS.md`）。標準機のほかに、腕の形が違う機体でも見る。
