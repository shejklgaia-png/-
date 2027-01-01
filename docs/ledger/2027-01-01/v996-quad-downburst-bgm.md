## 2027-01-01 v996 | クアッド・アウトリガーとダウンバーストに第2稿の専用曲を適用

- 指示「カイト以外は反映」。第2稿から2曲を採用。カイトは別途再制作中で、ゲーム側の曲は変更しない。
- クアッド・アウトリガーは Grid Siege（150 BPM、102.4秒）、ダウンバーストは Vortex Shift（160 BPM、96秒）。両曲とも48 kHzステレオのOgg Vorbis、4拍子64小節、先頭からループ。
- 本編と体験版で共用する2戦の MUSIC 参照だけを切り替え、ノーマル・ハードともに適用。共通曲、ほかの戦闘、効果音、音量設定、再戦処理は維持。
- SERA_knowledge の game_settings/current.md と 2026-12-30-18-references-manual-bittaran-se81 を参照。クアッド別機種への誤適用を避け、既存の Music で終わるノード名と −8 dB を保持。scripts/sera_edition.gd で対象2シーン、scripts/sera_audio_mix.gd でBGMの振り分けを確認した。
- 採用済み音源とインポート設定を第2稿の配布素材と照合。コードと差分を確認。ゲーム内の再生とAndroid実機の音量は未確認。
- 更新345でAPKに反映：クアッド・アウトリガー／ダウンバーストの専用BGM｜2曲とループ設定を含む。[六戦体験版 v998](https://github.com/shejklgaia-png/-/releases/download/sera-demo-v998/SERA-game-public-demo-998.zip) で2曲とも反映済み。署名と公開ファイルの照合結果は [v998の記録](v998-kite-storm-dive.md) を参照。
- APK配信済み。土台708、更新345、v997、対象5307abbff7e0826e907263317d10408e2aa3e046。署名 e1bc44ab、実行53134118249、公開86aa7139。base-708/latest.manifestとsera-345.pckの実物を照合。6,864,716バイト、SHA-256 00b41b579e4cd84c86be487b87762fee6be94bf3db40c9e31558e0f1c90047af、ビルドと一致、署名有効。708のAPK内容に更新を重ねPCで起動、代替フォントの警告あり。実機操作・音量未確認。
