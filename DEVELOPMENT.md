# SERA開発台帳

記録は `docs/ledger/日付/` に、1つの作業につき1ファイルで置く。**このファイルには記録を足さない。** 同時に進む作業がぶつかるのを防ぐため（2026-12-28 ユーザー承認）。

**探す**

- 最近の記録：`python3 tools/ledger.py recent`（件数も指定できる）
- 言葉で探す：`python3 tools/ledger.py search ビットタラン 脚`
- v754 までの目次：[docs/ledger/INDEX_through_v754_ja.md](docs/ledger/INDEX_through_v754_ja.md)
- 道具を使えない時は、[docs/ledger](docs/ledger) の日付のフォルダーを開く。`v727` の記録は `v727.md`。

**記録して `main` へ送る**

1. `docs/ledger/日付/vNEXT-短い英語名.md` を作る。1行目は `## 日付 vNEXT | 題名`。ユーザー指示、変えた所、確認、残る点を書く。
2. 変更と記録を1つのコミットにする。コミット文も `vNEXT: 題名` とする。`project.godot` の版は変えない。
3. `python3 tools/ledger.py land` を実行する。最新の `main` に載せ、次の番号を付けて送る。先に別の作業が入った時は、番号を付け直して送り直す。
4. 中身がぶつかった時は、手元を元に戻して止まる。`git rebase origin/main` で直してから、もう一度実行する。

- ゲームの版を上げない変更は、ファイル名を `短い英語名.md` にして `land --no-version` を使う。
- APKへの配信の結果は、その作業の記録ファイルへ書き足す。何件かをまとめて配信した時は、1つのコミットにまとめる。
- 送る前にPRが要る作業では、`vNEXT` のままPRを作り、`main` へ入れる時に `land` を使う。
- 古い手順の作業がこのファイルへ直接書いた時は、`python3 tools/ledger.py absorb` で移す。
