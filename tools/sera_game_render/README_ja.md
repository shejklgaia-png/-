# セラ向けキャラクターのゲーム内描画

キャラクター制作中の確認を、ゲームと同じ陰影・枠線・背景で行うための道具です。ゲーム本体は変更しません。正式なプレビューは実Godotの出力です（`AGENTS.md`「本編同一描画の恒久必須規約」）。

|ファイル|役割|
|---|---|
|`capture.gd`|GLBをゲームの描画経路（`apply_imported_character_surfaces` と `sera_view_edges.gd`）で撮る。見た目の正解|
|`sera_game_render.js`|同じ描画をthree.jsへ移植した確認用。陰影と枠線を別々にON/OFFできる|
|`compare.py`|上の2つの画像を画素ごとに比べる|

## 撮り方
リポジトリの `project.godot`・`scripts`・`shaders`・この `capture.gd` を作業用フォルダへ写し、そこを `--path` にします。

`xvfb-run -a godot --path 作業フォルダ --audio-driver Dummy --rendering-driver opengl3 -s capture.gd -- /絶対パス/jobs.json`

`jobs.json` は配列です。`{"glb":"/a/M.glb","out":"/a/1.png","w":1000,"h":1000,"clip":"Idle","t":0,"dir":[0.7,0.15,1],"c":[0,1.8,0],"size":3.9}`。遠近は `size` の代わりに `fov` と `dist`、陰影OFFは `"cel":0`、枠線OFFは `"noink":true`。

## 移植側の使い方
`const game = makeSeraRender(THREE, renderer)` を作り、部品（ゲームのMeshInstance3Dに当たる単位）ごとに `game.dress(mesh)`、毎コマ `game.render(scene, camera)`。頂点属性は `position`・`normal`・`pigment`（材質色のsRGB値）・`emit`（発光色と、発光材なら1）。レンダラーは `antialias:false`、`game.outputPx` は 端末の画素比 ÷ 描画の画素比。

## 分かっていること（2026-12-24、正本 755f06d、KITE形状候補で照合）
- 8構図で差2以下が機体の画素の99.69〜99.80%。残りは輪郭の端の丸め。実機Androidでは未照合。
- 材質の色はsRGB値のまま陰影計算に入る。線形で計算すると明るくなりすぎる。枠線 `#17212f` は画面では (20,31,46) になる。
- 正本のシェーダー・枠線幅・背景が変わったら、`sera_game_render.js` を合わせ直して照合する。
