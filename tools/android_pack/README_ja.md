# APKへの届け方

ゲームの中身の正本は **`main` だけ**。スマホに入っているAPKへ、`main` の中身をそのまま、アプリ内の「更新を確認」で届ける（2026-12-26 ユーザー指示）。アプリを起動した時にも1回だけ自動で見に行き、新しい更新があればダウンロードするか聞く（2026-12-29 ユーザー指示）。
スマホ用に別の中身を作ったり、更新へ手でファイルを混ぜたりしない。APK本体を、ユーザーに確かめずに作り直して渡さない。

スマホのアプリは「SERA」（土台708、`org.shejklgaia.sera.game`、更新番号は342から）。同じアプリの前の土台707（更新は341まで）・706（更新は318まで）・705（更新は313まで）・704・703（更新は無し）・702（更新は255だけ）・701（更新は254まで）・700（名前「セラゲーム」）は、708を上書きして終わり。2026-12-26 までの別のアプリ（土台587、更新番号は199まで）にも、もう配らない。

更新は1ファイル（`sera-android-updates` の `base-708/sera-番号.pck`）で、GitHubに置ける上限は **104,857,600バイト**。入れる時に `diet.py` で縮める。**見た目・動き・当たり方は変わらない**（元の中身へ完全に戻ることを、道具が1つずつ確かめる）。

## 更新を作る手順

1. 変更を `main` へ入れる。
2. 更新を作る。2〜3分かかる。
   ```
   pip install zstandard pillow pyoxipng
   python3 tools/android_pack/make_update.py --godot Godot4.7.2の実行ファイル --out 空のフォルダー --message "short English message"
   ```
   `main` をGodotで書き出し、アプリの土台（`make_update.py` の `APPS` に書いたコミット）と違う物を全部入れる。前の更新から中身が変わらない物は、前と同じバイトのまま使う。もう使わない物は外れる。
3. 出力の `sera-番号.pck` を、土台のAPKに重ねた状態で動かして確かめる。
4. 出力の `signer/` を、`sera-android-signer` の**今の先頭に1コミットだけ**足して送る。`.gitignore` に当たるファイルがあるので、`git add -f` で足す。作った後に他の更新が先に出ていたら、送らずに2からやり直す。
5. 公開の実行が終わったら、公開URLの実物のSHA-256が、手順2の `sera-番号.pck` と同じことを確かめる。`DEVELOPMENT.md` に、対象コミット・版・更新番号・結果を書く。

- **手で組んだ更新に `.gd` を足さない。** 更新の中のスクリプトは書き出し済みの `.gdc` と `.gd.remap` で、`.gd` だけを足しても `.remap` が指す古い方が動き、変更が効かないまま配られる。
- 更新で届けられないのは、`project.godot` の設定と、新しい `class_name`・自動読み込みの登録。設定が土台と違う時は、道具が止まる。その時は、勝手に別のAPKを配らず、ユーザーに確かめる。
- スクリプトから他のスクリプトを呼ぶ時は、新しい `class_name` ではなく `preload` を使う。
- `scripts/sera_update_config.gd`（土台の番号と受け取り先）は、更新に決して入れない。`make_update.py` が必ず外す。Godotエディターで動かす時は、「更新を確認」は動かず、ボタンも出ない。

## APK本体を作り直す

ふだんは要らない。要るのは、更新が **90MB** に近づいた時と、`project.godot` の設定・Godotの版・「更新を確認」の仕組みを変える時。作り直しと配布は、必ずユーザーに確かめてから行う。
同じ鍵・同じ証明書・同じパッケージ名で作れば、今のアプリに上書きで入り、セーブも残る。

1. `scripts/sera_update_config.gd` の `BASE` と `FEED` を次の番号（709…）に、`BUNDLED_VERSION_FLOOR` を、その時の最後の更新番号に変えて、`main` へ入れる。
2. `python3 tools/android_pack/build_app.py --plan 空のフォルダー --ref 1のコミット` で手順書を作り、出力の中身を `sera-android-signer` の先頭に1コミットで足して送る。GitHubがアプリを作り、更新と同じ鍵で署名する。鍵はGitHubの外へ出ない。
3. できた `sera-app-番号-signed` を受け取り、`inspect_apk.py` で署名を確かめ、中身を手元の `build_app.py` の物と比べる。
4. 一緒にできた空の更新（`latest.manifest` と `sera-番号.pck`）を、`sera-android-updates` の `base-番号/` に置く。次の更新は、ここから差分になる。
5. `make_update.py` の `APPS` に「番号: 1のコミット」を足す。
6. ユーザーに渡して、入れてもらう。APKのファイルは公開リポジトリに置かない。

- **中身を小さくする（2026-12-27 ユーザーの依頼）**：`build_app.py` が、書き出す前の写しに `slim.py` を使う。`main` のファイルは変えない。
  - 大きな機体・武器の絵は、品質98のWebPにする（比較画像を見たユーザーの許可済み）。ロゴ、数値として読む絵（mask・ORM）、小さな絵は無劣化のまま。場面・部品・ボスの形は、中身の変わらない詰め直し。フォントは、使っていない記号の絵文字だけを外す。
  - アプリ内の更新で届く絵は、今までどおり無劣化。
- **署名の鍵は1本。** アプリ本体も更新も、GitHubの秘密の値 `SERA_CONTENT_SIGNING_KEY_585`（公開鍵のSHA-256 `a9c47d1d1d45a080471270e5f67650576d0bdad2a59b3a73c4747c6c8ca11753`）で署名する。消えると、上書きも更新もできなくなる。
- 証明書 `app-certificate.pem`（公開してよい物。SHA-256 `97b6a3e8a27907915444465cff96799135c652b75f829deb8297753133a8aab3`）は、700で作った物をずっと使う。作り直した証明書では、上書きで入らない。
- 前のアプリ（587）の本体の鍵（CN=SERA Xperia、公開鍵のSHA-256 `ab3ffdbeba985282af9530f4bbbda3f26054ca4700337bcc73aa9f540ec9e9e3`）は、どこにあるか分かっていない。だから上書きせず、別のアプリにした。
- アプリの名前とアイコンは `build_app.py` と `icon/`。セラホワイトの頭（H06）をゲームの中で撮った絵を、`icon/make_icon.py` で形にする。どちらも本体の中にあり、更新では替わらない。
- **配布用（人に渡すアプリ）**：手順2と3に `--public` を足す（`build_app.py --plan 空のフォルダー --public`）。できる物は `sera-app-public-版-signed` の `SERA-game-public-版.apk`。
  - 通常モードだけ。更新の受け取り先と鍵は、作る時に空にする（更新のパックも一覧も要らない。手順4と5はしない）。通信の権限も無い。
  - 番号はゲームの版（`SERA v677` なら677）。同じ署名と名札 `app.seragame.sera` なので、新しい物を上書きで入れられる。ふだんの「SERA」とは別のアプリとして並ぶ。
  - 開発用のボタンは `scripts/sera_edition.gd` の `dev()` で隠す。新しく足した時は、配布用の全画面を見て確かめる。
- **引っ越し**：`scripts/sera_move.gd`。起動画面の一番下のボタンで、587が1つのファイルに書き出し、新しいアプリが読み込む。セーブ（通常・検証）、設定、スクラップ場などの配置、テクスチャー編集の保存物が移る。`user://` の直下の `.cfg` と `.json` は全部移る。フォルダーを増やしたら `FOLDERS` にも足す。
- 587へ更新を出す時は `make_update.py --app 587`。実物はソースと一部だけ違うので、`DIFFERS` の分も必ず入る。
- APKの中身を調べる道具：
  ```
  pip install cryptography
  python3 tools/android_pack/inspect_apk.py アプリ.apk 空のフォルダー
  空のGodotプロジェクトの中で：Godot --headless --script …/tools/android_pack/gdc_to_gd.gd -- 上のフォルダー/assets 戻した先
  ```
  `inspect_apk.py` は署名と版を読み、更新の鍵と同じかを出して、`main` に無いファイルを取り出す。`gdc_to_gd.gd` は書き出し済みの `.gdc` を読める `.gd` に戻す（コメントは戻らない）。

## 残り物を探す（`leftovers.py`）

```
python3 tools/android_pack/leftovers.py sera-番号.pck
```

`main` にはもう無いのに、更新に残っている物を出す。`make_update.py` で作った更新では、何も出ないのが正しい。

## APKに入れる物（`export_filter.py`）

`export_presets.cfg` の `exclude_filter` は、`export_filter.py` が作る。作業用の道具と、もう使っていない旧素材を外す。**ファイルはリポジトリに残る。**

```
python3 tools/android_pack/export_filter.py          # ゲームが使う物を外していないか確かめる
python3 tools/android_pack/export_filter.py --write  # 作り直す
```

- `tools/` のファイルを新しくゲームから読むようにした時と、更新を作る前に、確かめる。
- モデルや絵を新しい物へ替えた時は、前の物を `export_filter.py` の `RETIRED` に足して、作り直す。
- **ボスのGLB（`*_gate/*.glb`）は、隣の `.import` を `importer="keep"` にして、元のまま入れる。** 変換して入れると、GLBに書いた移動量（`extras.travel`）が消え、ボスの位置が壊れる。抜けていると、この道具が知らせる。

## 何をしているか

| 種類 | 縮め方 | 読む側 |
| --- | --- | --- |
| ボスのGLB（`*_gate/*.glb`） | 先頭に `SGZ1` と元の大きさを付けて、ZSTDで圧縮 | `boss_motion/glb_file.gd` の `bytes()` が元に戻す。生のGLBもそのまま読める |
| `.scn`・`.res` | 4KBずつの圧縮を、1つにまとめて圧縮し直す | 変更不要 |
| `.ctex`（無劣化WebP）・`.png` | 同じ画素のまま詰め直す | 変更不要 |
| カイト・ドレッドノート・クアッド・アウトリガー・ダウンバーストの `se/*.snd` | 土台707の更新では戦闘ごとに `se/bank.sbz` にまとめ、元のOggをZstdで可逆圧縮 | `works_gate/works_slim_sound.gd` が入場時に展開。個別音源のままの構成も読める |

## 注意

- 上記4戦の音を替える時は従来の `.snd` を編集する。全音源を毎回まとめ直すので、書き出し設定から個別ファイルを外さない。`bank.sbz` は展開後の長さ（u32）と圧縮したデータで構成する。展開後は名前長（u8）、音源長（u32）、拡張子を除いたUTF-8の名前、Ogg本体の繰り返し。整数はリトルエンディアン。展開上限は戦闘ごとに16 MiB。

- 新しいボスは、GLBを `FileAccess.get_file_as_bytes(MODEL)` ではなく `GlbFile.bytes(MODEL)`（`boss_motion/glb_file.gd`）で読む。使っていないボスのGLBは、道具が縮めない。
- 更新の中のGLBは `main` のファイルと一致しない。比べる時は `diet.py restore` で戻してから比べる。
- `main` のGLBは生のまま置く（ポータルやモーションスタジオの道具が読むため）。縮めるのは更新に入れる写しだけ。
