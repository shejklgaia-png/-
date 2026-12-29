# 撮影の道具の共通部品（保存するコマだけ描く）

作業環境にはGPUがなく、Godotの画面はCPUで描いている。保存しないコマまで描くと、待ち時間の大半がそこで消える。`shot_clock.gd` は、動きや当たりの計算を進めたまま、描画だけを止める。

## 使い方

```gdscript
var clock: RefCounted = preload("res://tools/capture_common/shot_clock.gd").new() # 60以外で動かす時は .new(240.0)

clock.pause()                                    # 場面を置き終えた所で1回
# …待つ、動かす（描かない）…
clock.draw()                                     # 保存するコマの _process の中で
await RenderingServer.frame_post_draw
var shot := get_viewport().get_texture().get_image()
clock.rest()
```

例は `tools/sword_fx/preview.gd`。

## 注意

- **`--fixed-fps` を必ず付ける。** 描かないコマはとても短いので、付けないと待ちがずれる。
- **描かないコマで `frame_post_draw` を待たない。** 描いた時しか来ないので、止まる。待つのは `process_frame` か `physics_frame`。
- **シェーダーの `TIME` は、描いたコマの分しか進まない。** ただ描画を止めると、背中の噴射の炎が違う形で写る。`draw()` は、飛ばした分を足してから描く。
- **数コマ遅れて追いつく物**（枠線の描き直し、画面を切り替えた直後など）がある撮影は、保存する前の数コマも続けて `draw()` を呼ぶ。
- GPUの粒子、TAAなど、前の描画を使う物が写る撮影では、結果が変わる。先に両方の撮り方で比べる。
- **全コマを保存する動画には要らない。** 描画が要らない測定は `--headless` で動かす。

## 新しく使う時の確かめ方

描画を止めない撮り方で2回、止める撮り方で1回撮り、絵を比べる。止めた時の差が、止めない2回どうしの差と同じくらいなら、同じ絵とみなせる。
