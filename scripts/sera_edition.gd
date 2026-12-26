extends RefCounted
## 配布用のアプリ(通常モードだけ)かどうか。配布用は tools/android_pack/build_app.py --public が作る。
## 開発用のボタンや表示は dev() の時だけ出す。中身は同じ main で、配布用だけの別の中身は作らない。
const PUBLIC := "sera_public"

static func dev() -> bool:
    return not OS.has_feature(PUBLIC)
