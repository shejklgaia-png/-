# Sculta / Forma 固定版導入（Modesta補助）
公式 v0.4.6（配布物・CLI名は forma）をLinuxの制作環境に導入する。GPL-3.0-or-later。上流バイナリはリポジトリに同梱しない。公式配布元とライセンス: https://github.com/wrong-nebula/sculta/tree/v0.4.6 。専用制作workflowはゲームCIと無関係であり、秘密情報・モデル正本を渡さない。

```sh
python3 tools/modeling_studio/sculta/prepare.py --dest /tmp/sera-sculta-v046
/tmp/sera-sculta-v046/forma spec
/tmp/sera-sculta-v046/forma eval --strict --out candidate.glb --render candidate.png design.forma
/tmp/sera-sculta-v046/forma inspect candidate.glb
```

通信不能環境では公式ZIPを --archive に指定できる。SHA256不一致時は起動しない。runnerは一時環境なので毎回固定版を再取得する。専用workflowの成果物はサンプルGLB、実レンダー、CLI出力、receiptであり、実行完了・目視審査まで実証済みとはしない。

運用: 部品ごとの原本輪郭・対応断面を先に定義しScultaで造形候補を作る。GLBをModesta/Blenderで別候補として読み込み、四角面・境界・部位位置・多方向シルエットを審査する。Scultaの出力やボクセル四角化を正本に直接採用しない。既存UV/塗装/ボーン/BBMODELの完全な保持を保証しない。正式な四角面構築と可動・塗装審査は既存経路を維持。ゲーム実行時依存なし。MCP常設接続はこの変更の対象外。
