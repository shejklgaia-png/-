# Android更新パックを小さく保つ

更新パック（`sera-android-updates` の `base-587/sera-番号.pck`）は、1ファイルでGitHubに置く。上限は **104,857,600バイト**。
更新のたびに中身が積み重なるので、足すファイルは `diet.py` で縮めてから入れる。**見た目・動き・当たり方は変わらない**（元の中身へ完全に戻ることを、道具が1つずつ確かめる）。

## 更新を作る時の手順

1. 変更したファイルを、いつもどおり `u番号/` に並べる（本編と同じパス）。
2. 縮めて、`u番号/` へ上書きする。小さくなった物だけが書き出される。
   ```
   pip install zstandard pillow pyoxipng
   python3 tools/android_pack/diet.py shrink u番号 u番号_small
   cp -r u番号_small/. u番号/
   ```
3. `u番号/` のSHA-256で `overlay` を作り、いつもどおりパックを組む。
4. `python3 tools/android_pack/diet.py report sera-番号.pck` で、残りの容量と、縮め忘れを見る。

## 何をしているか

| 種類 | 縮め方 | 読む側 |
| --- | --- | --- |
| ボスのGLB（`*_gate/*.glb`） | 先頭に `SGZ1` と元の大きさを付けて、ZSTDで圧縮 | `boss_motion/glb_file.gd` の `bytes()` が元に戻す。生のGLBもそのまま読める |
| `.scn`・`.res` | 4KBずつの圧縮を、1つにまとめて圧縮し直す | 変更不要 |
| `.ctex`（無劣化WebP）・`.png` | 同じ画素のまま詰め直す | 変更不要 |

## 注意

- 新しいボスは、GLBを `FileAccess.get_file_as_bytes(MODEL)` ではなく `GlbFile.bytes(MODEL)`（`boss_motion/glb_file.gd`）で読む。使っていないボスのGLBは、道具が縮めない。
- パックの中のGLBは本編のファイルと一致しない。比べる時は `diet.py restore` で戻してから比べる。
- **ボスの `*_actor.gd` を配信する時は、v655以降の本編のものを使う。** それより古い物で上書きすると、縮めたGLBを読めず、そのボスが出なくなる。
- 本編のGLBは生のまま置く（ポータルやモーションスタジオの道具が読むため）。縮めるのは配信用の写しだけ。
