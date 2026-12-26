# APKへの届け方

ゲームの中身の正本は **`main` だけ**。スマホに入っているAPKへ、`main` の中身をそのまま、アプリ内の「更新を確認」で届ける（2026-12-26 ユーザー指示）。
スマホ用に別の中身を作ったり、更新へ手でファイルを混ぜたりしない。`main` から別のAPKを作って渡さない。

更新は1ファイル（`sera-android-updates` の `base-587/sera-番号.pck`）で、GitHubに置ける上限は **104,857,600バイト**。入れる時に `diet.py` で縮める。**見た目・動き・当たり方は変わらない**（元の中身へ完全に戻ることを、道具が1つずつ確かめる）。

## 更新を作る手順

1. 変更を `main` へ入れる。
2. 更新を作る。2〜3分かかる。
   ```
   pip install zstandard pillow pyoxipng
   python3 tools/android_pack/make_update.py --godot Godot4.7.2の実行ファイル --out 空のフォルダー --message "short English message"
   ```
   `main` をGodotで書き出し、アプリの土台（v584のソース）と違う物を全部入れる。前の更新から中身が変わらない物は、前と同じバイトのまま使う。もう使わない物は外れる。
3. 出力の `sera-番号.pck` を、土台のAPKに重ねた状態で動かして確かめる。
4. 出力の `signer/` を、`sera-android-signer` の**今の先頭に1コミットだけ**足して送る。`.gitignore` に当たるファイルがあるので、`git add -f` で足す。作った後に他の更新が先に出ていたら、送らずに2からやり直す。
5. 公開の実行が終わったら、公開URLの実物のSHA-256が、手順2の `sera-番号.pck` と同じことを確かめる。`DEVELOPMENT.md` に、対象コミット・版・更新番号・結果を書く。

- **手で組んだ更新に `.gd` を足さない。** 更新の中のスクリプトは書き出し済みの `.gdc` と `.gd.remap` で、`.gd` だけを足しても `.remap` が指す古い方が動き、変更が効かないまま配られる。
- 更新で届けられないのは、`project.godot` の設定と、新しい `class_name`・自動読み込みの登録。設定が土台と違う時は、道具が止まる。その時は、勝手に別のAPKを配らず、ユーザーに確かめる。
- スクリプトから他のスクリプトを呼ぶ時は、新しい `class_name` ではなく `preload` を使う。
- 起動画面の「更新を確認」とセーブの引き継ぎの処理（`SeraInAppUpdate` など）は、アプリの中だけにある。`scripts/sera_startup_mode.gd` は、それが有る時だけ使う。

## APK本体を作り直す準備

ふだんは要らない。要るのは、更新が **90MB** に近づいた時と、`project.godot` の設定・Godotの版・「更新を確認」の仕組みを変える時。作り直しと配布は、必ずユーザーに確かめてから行う。

今そろっていない物は2つ。どちらも、スマホに入っているv587のアプリの中にある。APKのファイルはユーザーの手元に残っていない（2026-12-26 確認）ので、起動画面の一時的なボタン「アプリの部品を書き出す」（`scripts/sera_app_parts.gd`）で取り出す。受け取ったら、ボタンとこのファイルを外す。

- 「更新を確認」とセーブの引き継ぎの元のプログラム（`SeraInAppUpdate`・`sera_update_title.gd`・`sera_save_transfer.gd`）。GitHubのリポジトリにも、公開済みの更新138個の中にも見つからない（2026-12-26 確認）。
- APKの署名の鍵。更新の署名の鍵（GitHubの秘密の値 `SERA_CONTENT_SIGNING_KEY_585`、公開鍵の指紋 `a9c47d1d…`）と同じなら、今のアプリへ上書きできるAPKを作れる。違えば、元の鍵を探す。`Build SERA Game APK` で作るAPKの鍵は、これとは別の開発用。

`SERA-app-parts.zip`（またはAPK）が手に入ったら：

```
pip install cryptography
python3 tools/android_pack/inspect_apk.py SERA-app-parts.zip 空のフォルダー
空のGodotプロジェクトの中で：Godot --headless --script …/tools/android_pack/gdc_to_gd.gd -- 上のフォルダー/assets 戻した先
```

- `inspect_apk.py`：署名と版を読み、更新の鍵と同じかを出す。`main` に無いファイルと設定を取り出す。
- `gdc_to_gd.gd`：書き出し済みの `.gdc` を、読める `.gd` に戻す（コメントは戻らない）。v656のAPKの481本で、戻してからもう一度書き出すと、全部が元と1バイトも違わなかった。
- APKのファイルは公開リポジトリに置かない。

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

## 注意

- 新しいボスは、GLBを `FileAccess.get_file_as_bytes(MODEL)` ではなく `GlbFile.bytes(MODEL)`（`boss_motion/glb_file.gd`）で読む。使っていないボスのGLBは、道具が縮めない。
- 更新の中のGLBは `main` のファイルと一致しない。比べる時は `diet.py restore` で戻してから比べる。
- `main` のGLBは生のまま置く（ポータルやモーションスタジオの道具が読むため）。縮めるのは更新に入れる写しだけ。
