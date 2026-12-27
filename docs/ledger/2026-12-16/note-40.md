## 2026-12-16 Android試写の機体初期化エラーの詳細表示

- Androidの Godot 4.8-stable では「セラの機体を準備中」で停止。公式Linux版の同じエンジンでは映画専用の隔離制作環境で両方の選択から映像準備に到達し、端末の停止を再現できなかった。
- 機体スクリプト、初期化、装備の段階を区別し、失敗した場合だけ最初のGDScriptエラーと行番号を画面に表示する。ログの送信・保存、映像素材、戦闘仕様、セーブの変更はなし。参考: https://docs.godotengine.org/en/stable/classes/class_logger.html 。Android実機・戦闘・CI未実施。

