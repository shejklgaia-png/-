## 2027-01-02 v1005 | 体験版の7戦目にキラービーを追加

- 指示「体験版、apkへ配信」「キラービーを7戦目に追加して配信」。v1004までの本編を使用。従来の6戦の順序を保ち、超巨大重機の次にキラービーを追加。機体・装備や開発メニューの制限はそのまま。
- v990、v1003、v1004、2026-12-31/demo-apk、SERA_knowledge の game_settings/current.md と 2027-01-01-battle-request-and-winrate-rules を参照。現行の BOSS_ENTRIES と DEMO_BATTLES、LEVELS、出撃時の許可リストを照合。両難易度とも本編と同じ場面・プロペラ・戦闘設定を使う。戦闘の強さは変更しない。
- 配信済み：APK 更新350（土台708）・[7戦体験版 v1005](https://github.com/shejklgaia-png/-/releases/download/sera-demo-v1005/SERA-game-public-demo-1005.zip)。

### 2027-01-02 配信記録

- 対象は [main v1005](https://github.com/shejklgaia-png/-/commit/69a37ac2c0bcea7eb7e35706628db5d9e3a77b6d)。APKは更新349（v1002）に対し、主翼の大型化・加減速・床削り、全戦闘の描画軽量化・戦闘ライティング設定、体験版の出撃先を反映。体験版はv1001以降のカイト錐揉み十二連の調整も含む。ビルド開始後のv1006は別の配信対象。
- APK 更新350（土台708）を [Godot 4.7.2で書き出し](https://github.com/shejklgaia-png/-/actions/runs/53235839421)。更新349から復元した結果と一致。78件のうち差し替え・追加44件、削除なし。コンパイル済み32本の参照を照合。[署名と公開](https://github.com/shejklgaia-png/-/actions/runs/53236301941)・[配信先](https://github.com/shejklgaia-png/-/commit/0b6c49905ab7346b7ad65f619b9fd39685c8fbac)。アプリの公開取得先から再取得し、署名、9,968,904バイト、SHA-256 f793aa92acb651ff6ae98359d81c2bfa668b4f2528da9a4309b5159ced87bb4b を確認。
- [体験版ビルド・署名](https://github.com/shejklgaia-png/-/actions/runs/53235795770)と[公開・両配信先の再取得](https://github.com/shejklgaia-png/-/actions/runs/53236709926)。app.seragame.sera.demo、versionCode 1005、従来の証明書でv2/v3署名。体験版のフラグ、7戦の場面とキラービーを含む共通スクリプト8本を確認。APKのSHA-256 5956bcb608aa01203c12a149d2278787e72dfc642340442bc85791822bbff223。認証なしで再取得したZIPのSHA-256 f51aa99497abbbfc94ea6fb5cf30f3f7797d7bd9c4e37fc089897951d6eb408a。体験版にアプリ内更新なし。Android実機のインストールとプレイは未確認。
