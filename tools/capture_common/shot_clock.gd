extends RefCounted
## 撮影の道具の共通部品。保存しないコマは描かず、保存するコマだけ描く。使い方と注意は README_ja.md。
## GPUの無い作業環境では、描画が待ち時間の大半を占める。動きや当たりの計算は、描かない間も同じように進む。
## --fixed-fps を必ず付けて動かす（描かないコマは短いので、付けないと実時間で数える待ちがずれる）。
var _step: float # 1コマの長さ（秒）
var _drawn := 0 # 最後に描いたコマ

func _init(fixed_fps := 60.0) -> void:
    _step = 1.0 / fixed_fps

## 描画を止める。準備が済んだ所で1回呼ぶ。
func pause() -> void:
    RenderingServer.render_loop_enabled = false
    _drawn = Engine.get_process_frames() - 1

## このコマを描く。_process の中で呼び、続けて RenderingServer.frame_post_draw を待ってから撮る。
func draw() -> void:
    # シェーダーの TIME（噴射の炎の揺らぎなど）は、描いたコマの分しか進まない。飛ばした分をここで足す
    var now := Engine.get_process_frames()
    var skipped := now - _drawn - 1
    if skipped > 0:
        RenderingServer.force_draw(false, skipped * _step)
    _drawn = now
    RenderingServer.render_loop_enabled = true

## 撮り終えたら、また止める。
func rest() -> void:
    RenderingServer.render_loop_enabled = false
