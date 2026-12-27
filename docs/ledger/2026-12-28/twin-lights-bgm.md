## 2026-12-28 | メインテーマ「ふたつの灯」通常版の素材登録

- 指示：通常版のみポータルへ追加、リポジトリへも追加。
- 新規素材：`BGM/sera_twin_lights_loop.ogg`（48 kHz ステレオ、Vorbis、171.428563秒、168 BPM）。
- 素材のハッシュ：SHA-256 `e9bc6407fd0ab5b8950282a02e662c26ded2d44e84f19dc70963601aebd56f71`。Git blob `3727bfe70bd9391e0bb7bd0bf1a90f775d9dce5b` は制作原本の Git blob と一致。
- ポータル：Create_Tool main [4ec77178](https://github.com/shejklgaia-png/Create_Tool/commit/4ec7717843724452e74d08716f655898fb82cb2c)。制作曲：メインテーマへ178秒の試聴用MP3を1曲登録。Git blob `24dc6beeb365e509b9ebcf218bcb5aea020968c6`。
- 最終決戦版・参考曲・既存の曲・再生割当・ゲームの版番号を変更しない。BGMの保管のみであり、再生割当とAPK配信は今回の対象外。利用時はAudioStreamOggVorbisのloopを有効にする。
- 参照：本体AGENTS.md、docs/SERA_ASSETS_FX_AUDIO.md、Create_Tool/PREVIEW_PORTAL.md、SERA_knowledgeのREADME/AGENTSおよびBGM検索（該当なし）。既存の音源配置・ポータルのカタログ形式に合わせた。
- 確認：曲の制作時にGodot 4.8の単体ループ再生を確認済み。今回の本編CI・テストは実行しない。ポータルはGitHub登録後にHTTPSで公開状況を確認する。
- 公開確認追記：後続のmain `7dee92ed5e5c81f49730f9852ca2d0932597e6eb` のPages配信が成功（[run 52167635694](https://github.com/shejklgaia-png/Create_Tool/actions/runs/52167635694)）。公開カタログで通常版1件、公開MP3のSHA-256 `88e23b5594ecd16bec70aca833c3d658bfab8ab17267c824c2573bb501d68f76` と保存原本の完全一致を確認。ブラウザの実再生操作は実行環境にChromium本体がなく未確認。
