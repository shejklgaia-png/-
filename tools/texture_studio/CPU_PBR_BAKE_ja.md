# GPUなしのテクスタ制作
Material Maker/Material PainterのGUI・GPU依存の代替として、既存アルベド＋作者マスクのmaterial_maps.py、Open Painter CPU合成、Mat-Baker平面材質に加え、cpu_pbr_bake.pyで既存UVへの実ジオメトリAOとPrincipled材質roughness/metallicをCycles CPUでベイクする。AO固定値とは別の機能。
```sh
blender --background --disable-autoexec /private/reviewed.blend --python-exit-code 1 --python tools/texture_studio/cpu_pbr_bake.py -- --object ObjectName --occluder NeighborMesh --output /private/new-maps --size 1024
```
独立したレビュー済みBLENDコピー、静的single-userメッシュ、既存UV[0,1]、V4重複/面対応審査済みで使用。対象と明示遮蔽物だけを計算対象にし、元ファイル保存なし。アルベド、UV、形状は変更しない。出力occlusion/roughness/metallic/orm PNG（データマップ）、receipt。直接Principledのみ。複雑な混合shader、法線投影、任意グラフ変換は非対応。Cycles CPU、16samples、4threads、8px bake marginは暫定。素材/遮蔽・UV余白・mip・実描画の承認は別。
GPU環境は前提としない。既存ゲームCI、承認原本、ゲーム実行依存は変更しない。
