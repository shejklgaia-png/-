## 2026-12-28 | まだ使っていない候補の曲を、アプリの更新に入れない設定にした（版番号変更なし）

- 百舌機（v757）をアプリへ配る準備で見つけた。更新には、土台705から変わった物が全部入る。STEEL RIOT 10曲、BREAK CIRCUIT 10曲と分離音源40本、「ふたつの灯」は、どれもゲームのコードが読まない保管用の素材で、それぞれの記録に「APK配信は今回の対象外」とある。入れると約130MB増え、更新1ファイルの上限（104,857,600バイト）を超える。
- `tools/android_pack/export_filter.py` の外す一覧に、`BGM/steel_riot/*`、`BGM/break_circuit/*`、`BGM/sera_twin_lights_loop.ogg` を足し、`export_presets.cfg` を作り直した。曲のファイルはリポジトリに残っていて、変えていない。
- **この曲をゲームで使う時は、`export_filter.py` の一覧から外して `--write` で作り直す。** 忘れても、コードが曲の名前を挙げていれば、`export_filter.py` が「外している」と知らせる。
- 確認：`export_filter.py` で、ゲームが読む物を外していない。
