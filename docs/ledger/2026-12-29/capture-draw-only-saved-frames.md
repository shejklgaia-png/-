## 2026-12-29 撮影の道具 | 保存するコマだけ描くようにし、共通部品と決まりを追加

- ユーザー指示「入れつつ、残りの道具を最適化し、今後作成する道具も最適化できるようにしといて」による。高速化案5。ゲームの中身と版は変えていない。
- 変えた所：
  - `tools/capture_common/`（新規）：描画を止め、保存するコマだけ描く共通部品 `shot_clock.gd` と説明。
  - `tools/sword_fx/preview.gd`：コンボ画面の見本を撮る道具。上の部品を使う。
  - `AGENTS.md`：今後作る撮影の道具も同じ作りにする決まり。
- 測った結果（作業用PC、CPU 2個、GPUなし。起動から終了まで）：

| 撮ったコンボ | 前 | 後 |
| --- | --- | --- |
| 両手剣ノーマル（30枚） | 51.7・46.8・44.9秒 | 試作 16.6・17.0・16.9秒、入れた版 33.3・16.7・16.9秒（33.3は差し替え直後の1回目） |
| フロウ（63枚） | 75.7・75.7秒 | 試作 29.2・30.4秒、入れた版 29.6秒 |

- 絵：差が8（255段階）を超える画素は、ノーマルで0.20〜0.23%、フロウで0.27%。前の撮り方どうしの差（0.20%、0.27%）と同じくらい。
- 見つけた問題：ただ描画を止めると、背中の噴射の炎が違う形で写った（1枚で最大18.8%の画素）。シェーダーの `TIME` が、描いたコマの分しか進まないため。飛ばした分を足してから描く形で直した。
- ほかの未対応21本は、次の理由で変えていない：
  - 検査やCIから呼ばれる物（触らない決まり）：`base_*_visual_capture.gd` 4本、`*_runtime_check.gd` 5本、`icon_studio` の2本、`motion_lab/review.gd`（全コマ保存でもある）、`sera_armour_visible_ink_capture.gd`、`texture_studio/uv_runtime_bench.gd`。
  - 描いたコマをほぼ全部使う物、手で操作する物：`sera_game_render/capture.gd`、`equipment_intake/godot_preview.gd`、`paint_zones/zones.gd`。
  - 画面を撮らず、素材の絵を保存する物：`nexus_room/bake.gd`、`starter_yard/bake.gd`、`texture_studio/native_bbmodel_uv.gd`、`modeling_studio/bittaran_telescope_scene.gd`。
- 残る点：前から描画を止めている道具（`flow_motion`、`blowback`、`machine_cards`）は変えていない。炎の揺らぎが実際の時刻とずれて写ることがあり得る（未確認）。ゲームCI・既存テストは未実施。
- 参照した SERA_knowledge：「撮影 描画 速度 Godot」で検索し、使える記録はなかった。
- APKへの配信：作業用の道具と文書だけなので対象外。
