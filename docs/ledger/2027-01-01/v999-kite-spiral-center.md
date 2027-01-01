## 2027-01-01 v999 | カイト・錐揉みの横幅を先読みして中心を映す

- 指示「錐揉の螺旋状の上昇をカメラが追って横に揺れるので、螺旋状の動きの左右幅を元にカメラに収めつつ、横揺れを注視しないようにして」
- v985 は外形を保持したが、追従中心と距離が機体の座標で往復していた。向き確定後に一度、ride の0.80〜1.75秒を画面の左右・奥行きに投影。左右端に翼幅を加え、手前側で画角を確保。カメラ用の位置だけを軌道中心へ滑らかに移し、消失後は終点に戻す。
- 見上げは維持。入力表示とロック投影前に元の座標を復元。機体の動作、当たり判定、穿・連、共通カメラは変更なし。
- SERA_knowledge/game_settings/current.md 参照。錐揉みカメラの個別知見は検索該当なし。tools/kite/clips/kite2_clips.py の drill_up、kite_moves.gd の移動と非表示条件、scripts/main.gd の処理順を参照。コード・差分確認のみ、実機の画角は未確認。

### 配信結果

- まとめ配信済み。土台708のAPKへ更新347（v1000）を配信。対象 [69b6e328](https://github.com/shejklgaia-png/-/commit/69b6e328c465920f479b25dced8fcd162c7eaa91)、[署名・公開 53139890726](https://github.com/shejklgaia-png/-/actions/runs/53139890726)、公開コミット [690bcbc6](https://github.com/shejklgaia-png/-/commit/690bcbc6e81cf264e136abf0c8ad68aebacc919e)。カイト戦の錐揉みカメラ修正と「Storm Dive」第5稿を収録。
- 更新346との差分でカイト戦の書き出し済みスクリプトの差し替えを確認。署名とファイルの照合結果は [v1000の記録](v1000-kite-storm-dive-mix.md) を参照。実機での画角は未確認。
- [六戦体験版 v1000](https://github.com/shejklgaia-png/-/releases/download/sera-demo-v1000/SERA-game-public-demo-1000.zip) にも収録。カイトの戦闘スクリプトが更新347と一致。
