extends SceneTree
## 書き出し済みのスクリプト(.gdc)を、読める .gd へ戻す。コメントと、行の中の空白は戻らない。
##   Godot4.7.2 --headless --script tools/android_pack/gdc_to_gd.gd -- 入力フォルダー 出力フォルダー
## 対象は形式101(Godot 4.5以降)。もう一度書き出すと、同じ .gdc になる。
const WORDS := ["", "@", "", "", "<", "<=", ">", ">=", "==", "!=", "and", "or", "not", "&&", "||", "!", "&", "|", "~", "^", "<<", ">>",
    "+", "-", "*", "**", "/", "%", "=", "+=", "-=", "*=", "**=", "/=", "%=", "<<=", ">>=", "&=", "|=", "^=",
    "if", "elif", "else", "for", "while", "break", "continue", "pass", "return", "match", "when",
    "as", "assert", "await", "breakpoint", "class", "class_name", "const", "enum", "extends", "func", "in", "is", "namespace", "preload",
    "self", "signal", "static", "super", "trait", "var", "void", "yield", "[", "]", "{", "}", "(", ")", ",", ";", ".", "..", "...", ":", "$", "->", "_",
    "", "", "", "PI", "TAU", "INF", "NAN", "", "`", "?", "", ""]

func _initialize() -> void:
    var a := OS.get_cmdline_user_args(); var bad := 0; var done := 0
    for path in _files(a[0], ""):
        var text := decode(FileAccess.get_file_as_bytes(a[0].path_join(path)))
        if text.is_empty(): bad += 1; printerr("戻せない: ", path); continue
        var to := a[1].path_join(path.trim_suffix("c")); DirAccess.make_dir_recursive_absolute(to.get_base_dir())
        FileAccess.open(to, FileAccess.WRITE).store_string(text); done += 1
    print("戻した ", done, "、戻せない ", bad); quit(1 if bad else 0)

func _files(root: String, sub: String) -> Array[String]:
    var out: Array[String] = []; var d := DirAccess.open(root.path_join(sub)); d.include_hidden = true
    for f in d.get_files(): if f.ends_with(".gdc"): out.append(sub.path_join(f))
    for s in d.get_directories(): out.append_array(_files(root, sub.path_join(s)))
    return out

func decode(b: PackedByteArray) -> String:
    if b.slice(0, 4).get_string_from_ascii() != "GDSC" or b.decode_u32(4) != 101: return ""
    var size := b.decode_u32(8); b = b.slice(12)
    if size > 0: b = b.decompress(size, FileAccess.COMPRESSION_ZSTD)
    var names: Array[String] = []; var values: Array[String] = []; var at := 16
    var counts := [b.decode_u32(0), b.decode_u32(4), b.decode_u32(8), b.decode_u32(12)]
    for i in counts[0]:
        var word := ""; var n := b.decode_u32(at); at += 4
        for k in n: word += String.chr(b.decode_u32(at) ^ 0xb6b6b6b6); at += 4
        names.append(word)
    for i in counts[1]:
        var v: Variant = bytes_to_var(b.slice(at)); at += var_to_bytes(v).size(); values.append(_literal(v))
    var breaks := {}; var columns := {}
    for i in counts[2]: breaks[b.decode_u32(at)] = true; at += 8
    for i in counts[2]: columns[b.decode_u32(at)] = b.decode_u32(at + 4); at += 8
    var text := ""; var line := 1; var last := ""
    for i in counts[3]:
        var kind := b[at]; var index := 0
        if kind & 128: index = b.decode_u32(at) >> 8; kind &= 127; at += 4
        else: at += 1
        var to: int = b.decode_u32(at); at += 4
        if kind >= WORDS.size(): return ""
        # 表に無い語で行が変わる所は、\ で折り返した行
        if line < to and not breaks.has(i): text += " \\"
        var fresh: bool = line < to or i == 0
        while line < to: text += "\n"; line += 1
        if fresh: text += " ".repeat(columns[i] - 1 if columns.has(i) else 0 if i == 0 else 8)
        var word: String = ("@" if kind == 1 and not names[index].begins_with("@") else "") + names[index] if kind in [1, 2] else values[index] if kind == 3 else WORDS[kind]
        if word.is_empty(): continue
        var tight: bool = fresh or word in [")", "]", ",", ".", ":", ";"] or last in ["(", "[", ".", "$", "!", "~"] or (word in ["(", "["] and _callable(last))
        text += word if tight else " " + word
        last = "値" if kind in [1, 3] else word
    return text + "\n"

func _callable(word: String) -> bool:
    return word in [")", "]", "値", "preload", "assert", "super", "func", "self"] or (word.is_valid_ascii_identifier() and word not in WORDS)

func _literal(v: Variant) -> String:
    match typeof(v):
        TYPE_STRING: return "\"" + v.c_escape() + "\""
        TYPE_STRING_NAME: return "&\"" + str(v).c_escape() + "\""
        TYPE_NODE_PATH: return "^\"" + str(v).c_escape() + "\""
        TYPE_FLOAT:
            # 読み直して、ビットまで同じ値になる書き方を選ぶ
            var ways := [var_to_str(v), "-0.0", JSON.stringify(v, "", true, true), String.num_scientific(v)]
            for n in range(1, 25): ways.append("%.*f" % [n, v])
            for text: String in ways:
                if var_to_bytes(text.to_float()) == var_to_bytes(v): return text
    return var_to_str(v)
