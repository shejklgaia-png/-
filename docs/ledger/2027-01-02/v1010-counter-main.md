## 2027-01-02 v1010 | 本編にも体験版7戦と共通の橙色カウンターを適用

- 「溜まってるアップデートを反映して配信」「カウンターは本編も」に合わせて、v1009の配信前に本編の制限を解除。カイト（ロー・ハイ共通）、クアッド・アウトリガー、ダウンバースト、ドレッドノート、キラービー、超巨大重機を本編でも有効化。ビットタランは両版とも既存の脚判定を引き継ぐ。
- 橙色の間の命中のみ本体ダメージ×2・部位破壊力×4を標準値として共有する。重機は頭部とガーディアンで対象耐久に該当する補正のみ。通常の照明とは独立。ほかの戦闘やセーブに変更なし。
- SERA_knowledge の sera-game-settings-current、v1008、v1009、現行の出撃先・両モデルの継承・調整値・命中処理を参照。差分を目視確認。ゲームCIと実機テストは実施せず。
- まとめ配信済み：2027-01-02 [v1010 cf7c77e7](https://github.com/shejklgaia-png/-/commit/cf7c77e7904cd133c5d426cc9139aaf536b94425)、[APK 更新352](https://github.com/shejklgaia-png/-/commit/96c32303366a9763d55b645c87e2b2b30f6bf6ca)・[体験版7戦](https://github.com/shejklgaia-png/-/releases/download/sera-demo-v1010/SERA-game-public-demo-1010.zip)。署名・公開ファイル照合済み。

### 2027-01-02 まとめ配信の記録

- [v1008の出撃ゲート](https://github.com/shejklgaia-png/-/commit/2eec0b00fd9a5635315e7fd99cdd65f613579052)、[v1009の重機の枠線と体験版のカウンター](https://github.com/shejklgaia-png/-/commit/afe90dccc8ebd9fa3a51e8d735c050406378e7ff)、[v1010の本編のカウンター](https://github.com/shejklgaia-png/-/commit/cf7c77e7904cd133c5d426cc9139aaf536b94425)を同時に配信。前回は v1007・更新351。v1009 単独では配信せず、本編と体験版に同じ v1010 を採用。
- APK は土台708の[更新352](https://github.com/shejklgaia-png/-/commit/96c32303366a9763d55b645c87e2b2b30f6bf6ca)。[署名・公開](https://github.com/shejklgaia-png/-/actions/runs/53247077615)後にアプリの取得先で更新一覧・署名と実物を照合。更新351からの復元と書き出しが一致。111件（追加・差替え38件）、10,396,256 B。SHA-256 a61c9204ce9213c22367174cd44efdf5bbf7b031379cdeef860dac5c20f8f6b7。
- 体験版は [v1010の署名ビルド](https://github.com/shejklgaia-png/-/actions/runs/53246703938)と[ZIP公開・再取得](https://github.com/shejklgaia-png/-/actions/runs/53248033211)が完了。app.seragame.sera.demo、versionCode 1010、既存の証明書でv2/v3署名。7戦・書体4点・重機の有効235行を確認。変更したスクリプト20本とシェーダー8本は更新352の同じファイルと一致。
- ログインなしで[体験版ZIP](https://github.com/shejklgaia-png/-/releases/download/sera-demo-v1010/SERA-game-public-demo-1010.zip)を再取得し、内包APKの一致を確認。ZIPのSHA-256 66d6c49bbd80adac249e72a882d4fc4d0d9bd032dea708fba9635ce6f64e91c8。APK 440,449,151 B、SHA-256 4722a0c8b31d616b04a997c19682e1b6862cce72de9e41056093dc9183ffb905。
- 確認範囲はソース差分、書き出し、署名、公開配布物。ゲームCIと動作テストは実施せず。実機での枠線・煙の重なりと負荷、カウンターの発光と受付時間は未確認。
