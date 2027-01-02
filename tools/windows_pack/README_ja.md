# SERA Windows 64 ビット版

通常のゲーム一式がある作業ツリーで実行します。Windows 向けに用意した一時コピーにだけ自動読み込み、横画面、入力と配布設定を加えます。元のプロジェクト、Android 用の書き出し設定と配信先を変更しません。

## 準備

- Godot 4.7.2 stable のエディターと、同じ版の公式 Windows x86_64 リリーステンプレート
- Python 3.10 以上、fonttools、zstandard、pillow
- Godot 4.7.2 stable の LICENSE.txt と COPYRIGHT.txt を置いたフォルダー
- 作業コピーと出力ファイル用の空き容量

## 書き出し

```sh
python3 tools/windows_pack/build.py --godot /opt/godot --notices /opt/godot-notices --out /tmp/sera-windows
python3 tools/windows_pack/build.py --godot /opt/godot --notices /opt/godot-notices --out /tmp/sera-windows --standard
```

最初のコマンドは体験版、次のコマンドは通常版を作ります。既存の同名 ZIP は上書きしません。
ZIP 内に EXE、同名の PCK、Readme.txt、ライセンスを入れます。EXE は未署名です。
ダウンロード先への自動公開は行いません。

## 実装範囲

- 両方に sera_pc と sera_public、体験版だけに sera_demo を指定します。収録範囲を決めるのは既存の sera_edition.gd です。体験版の制限はゲーム内の選択範囲です。通常版と共用するリソースも PCK に含まれます。
- 起動画面、ネクサス、ベースは元の縦長の座標系を中央に置き、左右に操作を表示します。戦闘では横幅を使い、HUD と入力を同じ座標で扱います。
- pc_input.gd が接続、入力の切替、一時停止を扱います。pc_menu.gd は既存のゲートや装備画面に入力を渡し、pc_combat.gd は戦闘側の要求処理を呼びます。pc_desk.gd が操作案内と一時停止画面を描きます。
- pc_battle_hud.gd は通常と軽量の各戦闘で元のゲージの更新を維持し、値をウィンドウ側で描きます。操作ガイドと拡大表示は Windows 専用の user://pc_hud.cfg へ保存します。
- Android のアプリ内更新、端末の戻るボタン処理は Windows で起動しません。
- 既存のシーン構造や設定のキーを変更する場合は build.py のコピー先変更箇所と pc_menu.gd の参照先を合わせます。
