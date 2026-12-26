# アプリの中にだけあるプログラム（保管用）

スマホに入っているv587のアプリから、2026-12-26 に取り出した物。**ゲームはここを読まない。** APK本体を作り直す時の元にする。更新には入れない。

- `.gdc` から戻したので、コメントは無い。書き出し直すと、6本とも実物の `.gdc` と1バイトも違わない。
- `scripts/sera_in_app_update.gd`：更新の確認・受け取り・検証・適用。自動読み込み `SeraInAppUpdate`。
- `scripts/sera_update_config.gd`：土台の番号（587）、受け取り先のURL、更新の署名を確かめる公開鍵。
- `scripts/sera_update_manifest.gd`：一覧の読み方と検証。受け取れる大きさの上限は192MB（GitHubに置ける上限は約105MB）。
- `scripts/sera_update_title.gd`：起動画面のボタン。`scripts/sera_save_transfer.gd`：セーブの書き出しと読み込み。
- `opening/cinema/opening_scrap_prop.gd`：古い剣の形。`main` のオープニングは使わない。

## 実物のアプリの設定

- パッケージ名 `org.shejklgaia.sera.release`、Godot 4.7.2 stable、権限はインターネット。
- `project.godot` はv584と同じで、違うのは次だけ：名前 `SERA v583`、`application/config/version="587"`、自動読み込みの先頭に `SeraInAppUpdate="*res://scripts/sera_in_app_update.gd"`。

## 署名の鍵

| 使い道 | 名前 | 公開鍵のSHA-256 | 秘密の鍵のある所 |
|---|---|---|---|
| アプリ本体 | CN=SERA Xperia（RSA 3072、2026-12-18 10:30 日本時間に作成） | `ab3ffdbeba985282af9530f4bbbda3f26054ca4700337bcc73aa9f540ec9e9e3` | **見つかっていない** |
| 更新 | なし | `a9c47d1d1d45a080471270e5f67650576d0bdad2a59b3a73c4747c6c8ca11753` | GitHubの秘密の値 `SERA_CONTENT_SIGNING_KEY_585` |

- アプリ本体の証明書のSHA-256は `156545b6bea6e8718378fec5af95220c5785c95c1c2d18d3712900c26af99400`。
- **今のアプリへ上書きできるAPKは、アプリ本体の鍵でしか作れない。** 更新の鍵や、`Build SERA Game APK` の開発用の鍵では上書きできない。
- アプリ本体の鍵は、2026-12-18 11:03 の最初の更新（`base-583/sera-1.pck`）の署名にも使われている。その作業をした場所に残っている可能性がある。リポジトリの過去のビルド手順640件には、この鍵の手がかりは無い。
- 鍵が見つからない時は、別のアプリとして入れ、起動画面の「セーブを書き出す」「バックアップを読み込む」で引き継ぐ。
- 鍵そのものは、公開リポジトリにもチャットにも置かない。
