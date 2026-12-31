extends Node
## m/crate.lod(simp.py) → CrateLods.res  [点の数, 元の番号の数, {誤差の2倍: 番号}, 寄りの番号]
func _ready() -> void:
    var f := FileAccess.open(OS.get_environment("LIGHT") + "/m/crate.lod", FileAccess.READ); var rows := []; var E := [.0005, .0015, .004, .01]
    for i in 2:
        var h: Array = JSON.parse_string(f.get_line()); var o := []
        for n in h[3]: o.append(f.get_buffer(int(n) * 4).to_int32_array())
        var lods := {}; for q in [1, 2, 3]: lods[E[q] * 2.] = o[q]
        rows.append([int(h[1]), int(h[2]), lods, o[0]]); print("# ", h)
    var out := Resource.new(); out.set_meta("rows", rows); print("# ", ResourceSaver.save(out, "res://opening/cinema/clips/CrateLods.res", ResourceSaver.FLAG_COMPRESS)); get_tree().quit()
