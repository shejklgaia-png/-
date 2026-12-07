# CPU制作参照連鎖 V9
GPUなし。既存V8 sidecarとは別の明示入力型CPU制作入口。Create_Tool側の固定アダプターblobを照合、固定上流checkout・CPU環境・作者の入力を指定。新規出力、入力SHA、各アダプターreceipt、候補SHAを照合し、chain_receipt.jsonへ記録。既存原本・承認・ゲームCI変更なし。
```sh
python tools/oss_cpu_chain.py job.json new-output
```
共通: format=SERA_CPU_REFERENCE_JOB_V9, device=cpu, kind。パスは絶対パス。model/paint/motionはcreate_tool（レビュー済みCreate_Tool checkout）、python（隔離CPU実行ファイル）、upstream（固定上流checkout）が必要。SERA_OSS_PYTHONはV8診断環境を指定。各kindの入力:
- model: image（準備済RGB）、weights（公式固定モデル）、dino_config、blender、resolution（64/96/128）。TripoSR CPU→libigl/V8診断→モデスタの非選択三角参照BLEND。四角面正本を生成したとは扱わない。手動造形・分割・接続・設計図・承認は既存経路。
- paint: albedo、paint_plan（Open Painter V1の作者マスク/レイヤー、albedo SHA一致）。CPU塗装→5マップSHA→テクスタ診断。既存テクスチャに書き戻さない。
- motion: points、manifest（FreeMoCap mm参考点群）、hinge_mapping。mapping format=SERA_MOTION_HINGE_REFERENCE_V1, coordinate_system（manifestと同一）, hinges=[{id,proximal,joint,distal,axis:[0,1,0],range_deg:[-90,90],max_out_of_plane_deg:5}]。符号付き曲げ角、軸外、角度範囲、追跡異常を記録。人体点を機械リグへ直接適用しない。接地/固定リンク/膝ヒンジ/腿ねじり審査は別。
- pbr: blend、blender、object、occluders（任意）。既存UV Cycles CPU AO/PBR。
- parts_uv: handoff（V4）、V8診断→候補SHA。既存パーファク手動V4ゲートを迂回しない。
実制作の候補/参考入口であり、正式な全制作UI操作や本編採用ではない。CPU-only依存準備は既存制作専用環境を使用し、GPU・自動取得・原本上書き・画像生成なし。公開は実Godotネイティブ表示とポータル規約に従う。失敗はblocked、原本変化はquarantined。別ジョブへ候補を渡す際は作者の明示指定とSHA照合が必要。
