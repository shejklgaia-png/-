extends RefCounted
## 分割線の溝の帯（UV2.y が片側1、反対側2）を、読み込んだ時に、画面で見える幅へ広げる（2026-12-31 ユーザー指示「今後の線幅は見える太さで作成することをルール化」、機体は約3画素に決定）。
## 動かすのは帯の点だけで、帯の真ん中は動かない。板の形、点と三角形の数、描く回数、モデルのファイルは変わらない。
## 帯の幅がそろっていない機体も、ここで同じ幅になる。広げるのは、端から端までつながって板を分ける線だけ。途中で切れる線（sera_groove_ends.gd の表）は細いまま残し、模様に見える所では閉じて減らす。表に無い線は広げる。
const ENDS := preload("res://scripts/sera_groove_ends.gd")
## 帯の幅（m）。見える線は、この約7割。戦闘（縦長1096×2560、最大解像度、ズーム200%）で1画素が約4mmとして決めた。
const MAIN := 0.0205      # 板の境目の主な線。約3画素
const THIN := 0.011       # 細い線。約2画素
const SHORT_MAIN := 0.0115 # 途中で切れる主な線（作った時の幅のまま）
const SHORT_THIN := 0.007 # 途中で切れる細い線
const SPLIT := 0.0086     # これより広い帯が主な線
const SMALL := 0.0025     # これより細い帯は、溝でなく灯りなどの印。触らない
const LARGE := 0.035       # これより広い所は、線でなく角の継ぎ目。狭めない
const DONE := &"sera_groove_wide"


static func widen(set_id: String, parts: Array) -> void:
    for part: Dictionary in parts:
        # 手は、点の位置で指の曲げる所を見分けている（sera_hand_shapes.gd）
        if not String(part["joint"]).begins_with("Hand") and part["geometry"] is ArrayMesh:
            var key := set_id + "/" + String(part["label"])
            _widen(part["geometry"], PackedInt32Array(ENDS.SHORT.get(key, [])), PackedInt32Array(ENDS.GONE.get(key, [])))


static func _spot(p: Vector3) -> Vector3i:
    return Vector3i((p * 20000.0).round())


static func _widen(mesh: ArrayMesh, short: PackedInt32Array, gone: PackedInt32Array) -> void:
    if mesh.has_meta(DONE):
        return
    mesh.set_meta(DONE, true)
    var data := mesh.surface_get_arrays(0)
    if data[Mesh.ARRAY_TEX_UV2] == null or data[Mesh.ARRAY_INDEX] == null:
        return
    # 帯の反対側（2）が無い部品は、UV2.y を別のこと（ネオンの焼いた影）に使っている
    if not Array(data[Mesh.ARRAY_TEX_UV2]).any(func(one: Vector2) -> bool: return one.y > 1.9):
        return
    var at: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
    var mark: PackedVector2Array = data[Mesh.ARRAY_TEX_UV2]
    var order: PackedInt32Array = data[Mesh.ARRAY_INDEX]
    var faces: Array = []  # [3つの点の場所, 横切る向き, 線の番号になる点]
    var up := {}           # 点の場所 → つながっている先（同じ線の点をまとめる）
    for i in range(0, order.size(), 3):
        var a := order[i]
        var b := order[i + 1]
        var c := order[i + 2]
        if mark[a].y < 0.9 or mark[b].y < 0.9 or mark[c].y < 0.9:
            continue
        # 帯の面の上で、印の値がいちばん速く変わる向き。長さの逆数が帯の幅
        var e := at[b] - at[a]
        var f := at[c] - at[a]
        var ee := e.dot(e)
        var ef := e.dot(f)
        var ff := f.dot(f)
        var area := ee * ff - ef * ef
        if area < 1e-16:
            continue
        var u := mark[b].y - mark[a].y
        var v := mark[c].y - mark[a].y
        var across := (e * (ff * u - ef * v) + f * (ee * v - ef * u)) / area
        if across.length() < 1.0 or across.length() > 1.0 / SMALL:
            continue
        var spots: Array[Vector3i] = [_spot(at[a]), _spot(at[b]), _spot(at[c])]
        faces.append([spots, across])
        for spot in spots:
            if not up.has(spot):
                up[spot] = spot
        var root := _root(up, spots[0])
        up[_root(up, spots[1])] = root
        up[_root(up, spots[2])] = root
    if faces.is_empty():
        return
    var cut := _lines(up, short)
    var off := _lines(up, gone)
    var pulls := {}        # 点の場所 → そこへ集まる帯の [横切る向き, 広げる割合]
    for face: Array in faces:
        var steep: float = face[1].length()
        var wide := MAIN if steep < 1.0 / SPLIT else THIN
        if cut.has(_root(up, face[0][0])):
            wide = SHORT_MAIN if steep < 1.0 / SPLIT else SHORT_THIN
        var grow := wide * steep - 1.0
        if absf(grow) > 0.02 and (grow > 0.0 or steep > 1.0 / LARGE):  # 太すぎる帯は、同じ幅まで狭める
            for spot: Vector3i in face[0]:
                if not pulls.has(spot):
                    pulls[spot] = []
                pulls[spot].append([face[1], grow])
    if pulls.is_empty() and off.is_empty():
        return
    for i in at.size():
        if mark[i].y > 0.9 and not off.is_empty() and up.has(_spot(at[i])):
            var root := _root(up, _spot(at[i]))
            if off.has(root):
                at[i] = Vector3(root) / 20000.0  # 減らす線は、全部の点を1つに集めて、描かれなくする
                continue
        if mark[i].y > 0.9 and not is_equal_approx(mark[i].y, 1.5):
            var near: Variant = pulls.get(_spot(at[i]))
            if near != null:
                at[i] += _push(near, mark[i].y - 1.5)
    if not mesh.surface_get_format(0) & Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES:
        mesh.surface_update_vertex_region(0, 0, at.to_byte_array())
        return
    # 詰めて持つ形: 1点8バイト。部品の箱の中の場所を、0〜65535の3つで書く
    var kept := RenderingServer.mesh_get_surface(mesh.get_rid(), 0)
    var bytes: PackedByteArray = kept["vertex_data"].slice(0, at.size() * 8)
    var box: AABB = kept["aabb"]
    for i in at.size():
        if mark[i].y > 0.9:
            var inside := (at[i] - box.position) / box.size
            for axis in 3:
                bytes.encode_u16(i * 8 + axis * 2, clampi(roundi(inside[axis] * 65535.0), 0, 65535))
    mesh.surface_update_vertex_region(0, 0, bytes)


static func _root(up: Dictionary, spot: Vector3i) -> Vector3i:
    while up[spot] != spot:
        up[spot] = up[up[spot]]
        spot = up[spot]
    return spot


## 表にある線の番号。表は、線の真ん中の場所（mm）を3つずつ並べた物
static func _lines(up: Dictionary, short: PackedInt32Array) -> Dictionary:
    var cut := {}
    if short.is_empty():
        return cut
    var sums := {}
    for spot: Vector3i in up:
        var root := _root(up, spot)
        var sum: Array = sums.get(root, [Vector3.ZERO, 0])
        sums[root] = [sum[0] + Vector3(spot), sum[1] + 1]
    for root: Vector3i in sums:
        var middle: Vector3 = sums[root][0] / (sums[root][1] * 20.0)
        for i in range(0, short.size(), 3):
            if middle.distance_squared_to(Vector3(short[i], short[i + 1], short[i + 2])) < 2.0:
                cut[root] = true
                break
    return cut


## 集まった帯のどれから見ても、同じ割合だけ外へ出る動き（曲がり角では、角の先へ伸びる）
static func _push(near: Array, side: float) -> Vector3:
    var x := Vector3.ZERO
    for turn in 12:
        var worst := 0.0
        for one: Array in near:
            var across: Vector3 = one[0]
            var miss: float = side * one[1] - across.dot(x)
            x += across * miss / across.length_squared()
            worst = maxf(worst, absf(miss))
        if worst < 0.02:
            break
    return x.limit_length(0.012)
