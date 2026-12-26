extends RefCounted
## GLBの中身を読む。生のGLBも、配信用に縮めたGLBも、同じパスのまま同じ結果になる。
## 縮めた物は、先頭4バイトが "SGZ1"、次の4バイトが元の大きさ、残りがZSTD(tools/android_pack/README_ja.md)。
const MAGIC := 0x315A4753 # "SGZ1"


static func bytes(path: String) -> PackedByteArray:
    var raw := FileAccess.get_file_as_bytes(path)
    if raw.size() < 9 or raw.decode_u32(0) != MAGIC:
        return raw
    return raw.slice(8).decompress(raw.decode_u32(4), FileAccess.COMPRESSION_ZSTD)
