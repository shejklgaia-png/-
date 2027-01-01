## 2027-01-01 v998 | カイト戦の専用曲「Storm Dive」

- 指示「採用です　反映と配信」。第4稿の48 kHzステレオOggと設定を採用。176 BPM、4拍子、全88小節。冒頭8小節を開戦時だけ流し、第9小節（523,636サンプル）から80小節を反復する。
- カイトとカイト ハイが共用する戦闘で、出撃ごとに先頭から再生する。曲末の再開処理も同じループ位置に合わせる。クアッド・アウトリガーとダウンバーストはv996の専用曲を維持。体験版の六戦、機体、装備制限を変更しない。
- SERA_knowledge の game_settings/current.md と 2026-12-30-18-references-manual-bittaran-se81 を参照。既存の KiteBattleMusic と −8 dB を維持し、効果音や戦闘バランスは変えない。
- 採用素材、曲の参照先、体験版の対象シーンと差分を確認。実機での音量は未確認。

### 配信結果

- まとめ配信済み。APKは土台708の更新346。対象は main v998 の [43ce12ae](https://github.com/shejklgaia-png/-/commit/43ce12aec27f958bdf8678868bae15acc79634f7)。更新345からの差分はカイトの曲、インポート設定、戦闘スクリプトとその参照の4点。署名 e7b857e6、[配信処理 53135191857](https://github.com/shejklgaia-png/-/actions/runs/53135191857)、公開 [4c739f43](https://github.com/shejklgaia-png/-/commit/4c739f43e2daee6153348840f3aa0c2a7d6566aa)。
- 通常の受信先 base-708/latest.manifest と sera-346.pck を取得。署名は有効。9,333,472バイト、SHA-256 は 738050273ffd6a8d6e52c43af23191ad085e94ff21fe051d36108610def835c4。書き出した更新ファイルと全バイト一致。土台708のAPKと更新の収録物を突き合わせ、対象シーン、3戦の参照先、3曲の全音声パケット、カイトの反復開始位置を確認。
- [六戦体験版 v998](https://github.com/shejklgaia-png/-/releases/download/sera-demo-v998/SERA-game-public-demo-998.zip) を同じコミットから作成。[署名 53134752200](https://github.com/shejklgaia-png/-/actions/runs/53134752200)、[公開 53136088029](https://github.com/shejklgaia-png/-/actions/runs/53136088029)。app.seragame.sera.demo、署名v2・v3、従来の証明書、体験版の設定と6シーン、3曲と各戦闘スクリプトを照合。v993からは大剣・長剣フロウとカイトの動作変更も含む。
- 認証なしで再取得した体験版ZIPのSHA-256 は fec0faa7aa7800cbbe07435532dae27ff22eecfd80b21a799c476a0607cfef7f。中のAPKは 70fcfaf3f95d5936f4c8c9a65a8f452f54cd56674c4e8e55e0a9d7cbe5b8d90e。ゲームの実行とAndroid実機での再生・音量は未確認。
