## 2026-12-02 AP V3.2 公開Godot参照パス修正
- AP V3.1公開成功 run 46736408935 の実成果物 SERA-Equipment-Publish (artifact 15535507367) を取得し、index.htmlの iframe data-src が `preview/preview.html?v=9bf58158f798` なのに、実ファイルは `preview/9bf58158f7981270090659c84fc3970b3c6386f5/preview.html` にあることを特定。WASM/PCKも同コミット別フォルダ。公開成功のみで動作完了と扱ってはならない。
- HTML生成時に完全なコミットSHAから公開先を指定する。短縮SHAは表示/JSキャッシュ識別のみに使用。起動前にHEADで公開ファイルのHTTP応答を取得し、欠落時は対象パスとエラーを明示する。旧PCKへの無断フォールバックを禁止。AP V3.2として識別。
- 公開後は生成済みZIP内のHTML参照と実際のパスを照合する。CI/テストは追加・実行しない。実ブラウザ/実機描画は別途未確認。

