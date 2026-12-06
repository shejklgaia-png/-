# テクスタCPU材質マップ作成（2026-12-07）
Material Makerは別エンジン。1.8/1.6のCPU Vulkan描画クラッシュ時は明示した材質マスクからのデータマップ生成に限り本経路を利用する。ノードグラフの変換・再現とは扱わない。
```sh
python tools/texture_studio/material_maps.py plan.json approved-albedo.png new-output
```
plan.json:
```json
{"format":"SERA_TEXSTA_MATERIAL_MAPS_V1","default":{"occlusion":1,"roughness":0.75,"metallic":0},"regions":[{"name":"bare-metal","mask":"metal-mask.png","occlusion":1,"roughness":0.4,"metallic":0.9}]}
```
入力はRGB/RGBA 1024pxアルベドと、同じUVに整合する二値L 1024pxマスク（重複不可）。各値は0..1、明示的に作者が指定する。原本のアルベド画素は維持。AOは指定値であり実ジオメトリ焼き込みではない。出力はalbedo/occlusion/roughness/metallic/orm PNG、SHA照合・領域数と画素数。ORMはR=AO G=roughness B=metallic。データテクスチャとして扱い、ネイティブ描画で確認する。現行ゲーム・テクスタの通常塗装経路や承認済み資産は変更しない。既存制作時に追加材質マップが必要な場合の明示CLI。
