# BREAK CIRCUIT 演出用分離素材の追加（版番号変更なし）

- 指示：演出に使いたいから音を分離したデータもリポジトリに入れて案内をどこかに書いておいて欲しい。
- 既存10曲のゲーム用ループOGGをドラム、ベース、シンセ、アンビエントの4成分へ推定分離。分離音源40本とループ設定、索引、案内を `BGM/break_circuit/stems/` に保管。
- 48 kHzステレオ、全4音源のデコードサンプル数は元曲と同一、再構成ピーク・相関等を索引に保存。元ステレオからの推定分離のため音の回り込みあり。完全分離・聴感の保証なし。
- 既存の曲・割り当て・再生コード・版番号は変更せず、演出素材候補として追加。APKへの配信は今回の対象外。CI・ゲーム実行・実機テストは実施しない。
- 参照：既存 [BREAK CIRCUIT曲一覧](../../../BGM/break_circuit/README_ja.md) 、[演出用素材案内](../../../BGM/break_circuit/stems/README_ja.md) 、[Godot同期API公式資料](https://docs.godotengine.org/en/stable/classes/class_audiostreamsynchronized.html)。
