extends SceneTree
## 超巨大重機の吹き付けの「04」(前の重りと格納扉)を消す。大きい mega_hi.bin は触らず、直した2部品だけを mega_fix.bin に足す
## godot --headless --path ゲーム -s mega_logo.gd -- 出力ファイル
const G = preload("res://mega/mega_kit.gd")
func cut(b: PackedByteArray, bad: PackedByteArray, wide: bool) -> int:
    var n := 0; var w := 4 if wide else 2
    for t in range(0, b.size(), w * 3):
        var i := [0, 1, 2].map(func(k): return b.decode_u32(t + k * w) if wide else b.decode_u16(t + k * w))
        if bad[i[0]] and bad[i[1]] and bad[i[2]] and not (i[0] == i[1] and i[1] == i[2]):
            n += 1
            for k in 3:
                if wide: b.encode_u32(t + k * w, i[0])
                else: b.encode_u16(t + k * w, i[0])
    return n
func _initialize() -> void:
    var out: String = OS.get_cmdline_user_args()[0]; var read := func(f): return bytes_to_var((G.GlbFile.bytes("res://mega/%s.bin" % f) as PackedByteArray).slice(8))
    var hi: Dictionary = read.call("mega_hi"); var fix: Dictionary = read.call("mega_fix")
    for k in ["mt_L1", "shutter"]:
        var e: Array = (fix[k] if fix.has(k) else hi[k]).duplicate(true)
        for si in e[0].size():
            var m := ArrayMesh.new(); m.set("_surfaces", [e[0][si]]); var a := m.surface_get_arrays(0); var bad := PackedByteArray(); bad.resize(a[Mesh.ARRAY_VERTEX].size())
            for i in bad.size(): bad[i] = int(a[Mesh.ARRAY_TEX_UV2][i].x * 8.0 >= 8.95)
            var s: Dictionary = e[0][si]; var wide: bool = s.vertex_count > 65536; var idx: PackedByteArray = s.index_data; var n := [cut(idx, bad, wide)]; s.index_data = idx
            var l: Array = s.get("lods", [])
            for q in range(1, l.size(), 2): var x: PackedByteArray = l[q]; n.append(cut(x, bad, wide)); l[q] = x
            print("OK ", k, " 文字の点 ", bad.count(1), " 消した三角形(近い形, 遠い形…) ", n, " cells ", str(e[2] if e.size() > 2 else null).left(150))
        fix[k] = e
    var body := var_to_bytes(fix); var h := PackedByteArray(); h.resize(8); h.encode_u32(0, 0x314D4753); h.encode_u32(4, body.size()); h.append_array(body)
    var z := PackedByteArray(); z.resize(8); z.encode_u32(0, 0x315A4753); z.encode_u32(4, h.size()); z.append_array(h.compress(FileAccess.COMPRESSION_ZSTD)); FileAccess.open(out, FileAccess.WRITE).store_buffer(z); print("OK 書いた ", z.size()); quit()
