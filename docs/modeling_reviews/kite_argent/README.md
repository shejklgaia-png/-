# KITE / Argent — 制作資産 (2026-12-21)

採用原画から新規制作したカイトの保存版です。既存の `kite_gate/KITE.glb`、戦闘スクリプト、モデル正本を変更していません。このフォルダは Godot のインポート対象外です。

## ファイル

- [KITE_Argent.glb](KITE_Argent.glb): 23部位、33可動メッシュ、18,544三角形。変形 `Transform` 2.8秒、発進・飛翔 `Launch` 8秒を収録。
- [KITE_Argent.blend](KITE_Argent.blend): Blender 4.3.2の編集原本。
- [KITE_Argent.html](KITE_Argent.html): オフライン3Dビューアー。ダウンロードしてブラウザで開く。
- [KITE_Argent.mp4](KITE_Argent.mp4): 1080×1080、30fps、8秒。噴射光・気流の演出は動画用。
- [KITE_Argent.jpg](KITE_Argent.jpg): 機体静止画。
- [KITE_Comparison.png](KITE_Comparison.png): 採用原画との比較。
- [制作・ナレッジ参照記録](production_notes.md)、[アニメーション外部調査](animation_research.md)、[飛翔演技の制作ノート](flight_notes.md)。
- [部位別計測](checks/measurements/KITE_Measurements.md)、[飛翔軌道](checks/measurements/KITE_Flight.md)、[接地](checks/measurements/KITE_Contact.md)、[Godot動作確認](checks/godot/Godot_QA.md)。

## 制作一式の完全復元

元の `KITE_Argent_Studio.zip` (19,855,942 bytes) は送信サイズ制限のため SERA 標準の `SERA_PF_BINARY_TRANSPORT_V1` で [studio_archive](studio_archive/) に分割格納しました。リポジトリルートから以下を実行すると、各断片と元のZIP全体のSHA-256を検証して完全復元できます。

```sh
python3 tools/parts_factory/artifact_transport.py join docs/modeling_reviews/kite_argent/studio_archive docs/modeling_reviews/kite_argent/KITE_Argent_Studio.zip
cd docs/modeling_reviews/kite_argent
sha256sum -c SHA256SUMS
```

ZIP内には元のREADME、原画、Blender編集原本、GLB、HTML、動画、再生成コード、全計測表、検査用画像を収録しています。ZIPおよび単独ファイルのSHA-256は [SHA256SUMS](SHA256SUMS) に記録しました。

## 今回の登録範囲

制作済みの成果物をそのまま登録。ゲーム組み込み、APK更新、正式な品質承認は行っていません。既知の形状差や内部接触、ルート移動二重適用の注意点は制作記録を参照してください。
