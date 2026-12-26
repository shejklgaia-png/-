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

## 残り物を外す

モデルを新しい物へ替えると、前のモデルと絵がパックに残る。`leftovers.py` で探す。

```
python3 tools/android_pack/leftovers.py sera-番号.pck
```

- 出てくるのは候補。**クアッド（`quad_gate/` など）はスマホ版だけにあり、使っている。外さない。**
- 外す前に、パックとv584のソースの両方で、そのパスを読むコードや場面が無いことを確かめる。
- `overlay` の `removed` に `{"path", "before"}`（外す前のSHA-256）で並べる。`.import` と、それが指す `.godot/imported/` のファイルを一緒に外す。例は更新137。

## 本編のAPKに入れる物（`export_filter.py`）

`export_presets.cfg` の `exclude_filter` は、`export_filter.py` が作る。作業用の道具と、もう使っていない旧素材をAPKから外す。**ファイルはリポジトリに残る。**

```
python3 tools/android_pack/export_filter.py          # ゲームが使う物を外していないか確かめる
python3 tools/android_pack/export_filter.py --write  # 作り直す
```

- `tools/` のファイルを新しくゲームから読むようにした時と、APKを作る前に、確かめる。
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
- パックの中のGLBは本編のファイルと一致しない。比べる時は `diet.py restore` で戻してから比べる。
- **ボスの `*_actor.gd` を配信する時は、v655以降の本編のものを使う。** それより古い物で上書きすると、縮めたGLBを読めず、そのボスが出なくなる。
- 本編のGLBは生のまま置く（ポータルやモーションスタジオの道具が読むため）。縮めるのは配信用の写しだけ。
