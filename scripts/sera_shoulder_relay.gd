extends RefCounted
## 中継ぎ：小さな胴に大きな肩を組んだ時、肩を外へ(下へ)出し、間を胴と同じ材質の部品で埋める。
## 要る組だけに付く。形と長さは assets/shoulder_relay/relay.bin(Create_Tool の tools/shoulder_relay で作る)。
## 点は重みを持つ。0 は胴に残り、1 は肩と一緒に動く。
const DATA := "res://assets/shoulder_relay/relay.bin"
const DRAWN := 0.08 # 形を描いた時の、肩を外へ出した長さ(m)

const BodyShape = preload("res://scripts/sera_body_shape.gd") # 体つきを変えた胴では、胴に残る点を胴と一緒に動かす

## ハイモデル版だけ形の違う胴。中継ぎの形は同じまま、部品ごとの色を新しい絵の升から取る。[材質, 升の左上, 升の幅]
const HIGH := {
    "WHT": [["Ceramic_and_Frame", Vector2(0.4584, 0.0039), 0.0], ["Ceramic_and_Frame", Vector2(0.4584, 0.0039), 0.0], ["Ceramic_and_Frame", Vector2(0.4584, 0.0195), 0.0],
        ["Amber_Core", Vector2(0.4584, 0.0430), 0.0], ["Ceramic_and_Frame", Vector2(0.4584, 0.1055), 0.0]],
    "D02": [["Ceramic_and_Frame", Vector2(0.4077, 0.1460), 0.0273], ["Ceramic_and_Frame", Vector2(0.4077, 0.1460), 0.0273], ["Ceramic_and_Frame", Vector2(0.6577, 0.1460), 0.0273],
        ["Ceramic_and_Frame", Vector2(0.2832, 0.2100), 0.0273], ["Ceramic_and_Frame", Vector2(0.4082, 0.2100), 0.0273], ["Ceramic_and_Frame", Vector2(0.0332, 0.2100), 0.0273]],
}

static var _book: Dictionary = {}
static var _bytes: PackedByteArray
static var _start := 0
static var _meshes: Dictionary = {} # "胴/伸び" -> [[部品名, ArrayMesh]]

var plates: Array[MeshInstance3D] = []
var _donors: Array[MeshInstance3D] = []
var _shown := ""


static func _open() -> void:
    if not _book.is_empty() or not FileAccess.file_exists(DATA):
        return
    _bytes = FileAccess.get_file_as_bytes(DATA)
    _start = 4 + _bytes.decode_u32(0)
    _book = JSON.parse_string(_bytes.slice(4, _start).get_string_from_utf8())


## 肩を動かす量(右肩から見た値)。要らない組は 0。
static func shift(torso: String, arms: String) -> Vector3:
    _open()
    var row: Array = _book.get(torso, {}).get("arms", {}).get(arms, [])
    return Vector3.ZERO if row.is_empty() else Vector3(float(row[1]), -float(row[2]), 0.0)


## 着けている組に合わせて部品を作り直す。donors は胴の部品。
func fit(chest: Node3D, torso: String, arms: String, donors: Array) -> void:
    var move := shift(torso, arms)
    var key := "" if move.is_zero_approx() else torso + "/" + arms
    if key == _shown and plates.all(func(plate: MeshInstance3D) -> bool: return is_instance_valid(plate)):
        return
    _shown = key
    for plate in plates:
        if is_instance_valid(plate):
            plate.queue_free()
    plates.clear()
    _donors.clear()
    if key.is_empty() or chest == null:
        return
    var room: Dictionary = _book[torso]
    var side := clampf(float(room.arms[arms][0]) + move.x - 0.004 - float(room.face), float(room.least), float(room.most))
    var high: bool = donors.any(func(piece: MeshInstance3D) -> bool: return piece.has_meta("sera_high_model"))
    for group: Array in _shape(torso, Vector3(side, move.y, 0.0), high):
        var donor: MeshInstance3D = null
        for piece: MeshInstance3D in donors:
            if String(piece.name).ends_with("_torso__Chest__" + str(group[0])) or String(piece.name) == str(group[0]):
                donor = piece
        if donor == null:
            push_warning("SERA relay: %s has no %s" % [torso, group[0]])
            continue
        var plate := MeshInstance3D.new()
        plate.name = "RELAY_%s__%s" % [torso, group[0]]
        plate.mesh = group[1]
        for meta in donor.get_meta_list():
            if not String(meta).begins_with("sera_paint"):
                plate.set_meta(meta, donor.get_meta(meta))
        plate.cast_shadow = donor.cast_shadow
        plate.layers = donor.layers
        plate.visible = false
        chest.add_child(plate)
        plates.append(plate)
        _donors.append(donor)


## 色・塗装・重ねる材質と、見せるかどうかを、元の胴の部品にそろえる。
func sync(shown: bool) -> void:
    for i in plates.size():
        var plate := plates[i]
        var donor := _donors[i]
        if not is_instance_valid(plate) or not is_instance_valid(donor):
            continue
        plate.visible = shown and donor.visible
        plate.material_override = donor.material_override if donor.material_override != null else donor.get_active_material(0)
        plate.material_overlay = donor.material_overlay
        plate.transparency = donor.transparency
        for item in donor.get_property_list():
            if String(item.name).begins_with("instance_shader_parameters/"):
                plate.set(item.name, donor.get(item.name))


## 升の中の、三角ごとに決まる所へ置く
static func _high_uv(cell: Array, old: Vector2, face: int) -> Vector2:
    var wide: float = cell[2]
    var spread := Vector2(fposmod(face * 0.137 + old.x * 6.0, 1.0), fposmod(face * 0.219 + old.y * 6.0, 1.0)) * 0.6
    return cell[1] + spread * wide + Vector2(fposmod(old.x * 40.0, 1.0), fposmod(old.y * 40.0, 1.0)) * wide * 0.3


static func _shape(torso: String, step: Vector3, high := false) -> Array:
    var key := "%s/%.4f/%.4f/%d" % [torso, step.x, step.y, int(high)]
    if _meshes.has(key):
        return _meshes[key]
    var room: Dictionary = _book[torso]
    var from: int = _start + int(room.at)
    var raw := _bytes.slice(from, from + int(room.size)).decompress(int(room.raw), FileAccess.COMPRESSION_DEFLATE)
    var out := []
    var o := 0
    for group: Array in room.groups:
        var count := int(group[1])
        var at := PackedVector3Array()
        var up := PackedVector3Array()
        var uv := PackedVector2Array()
        at.resize(count * 2)
        up.resize(count * 2)
        uv.resize(count * 2)
        for i in range(0, count, 3): # 右側だけを描いてある。左は裏返す。表は時計回り
            var p: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]
            for k in 3:
                var w := raw.decode_s16(o + 6) / 1000.0
                p[k] = Vector3(raw.decode_s16(o), raw.decode_s16(o + 2), raw.decode_s16(o + 4)) / 10000.0
                p[k] += step * w + BodyShape.on_chest(torso, p[k]) * (1.0 - w)
                var t := Vector2(raw.decode_u16(o + 8), raw.decode_u16(o + 10)) / 65535.0
                at[i + 2 - k] = p[k]
                if high:
                    t = _high_uv(HIGH[torso][out.size()], t, i)
                uv[i + 2 - k] = t
                at[count + i + k] = Vector3(-p[k].x, p[k].y, p[k].z)
                uv[count + i + k] = t
                o += 12
            var n := (p[1] - p[0]).cross(p[2] - p[0]).normalized()
            var m := Vector3(-n.x, n.y, n.z)
            for k in 3:
                up[i + k] = n
                up[count + i + k] = m
        var made := []
        made.resize(Mesh.ARRAY_MAX)
        made[Mesh.ARRAY_VERTEX] = at
        made[Mesh.ARRAY_NORMAL] = up
        made[Mesh.ARRAY_TEX_UV] = uv
        var mesh := ArrayMesh.new()
        mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, made)
        out.append([HIGH[torso][out.size()][0] if high else group[0], mesh])
    if _meshes.size() > 12:
        _meshes.clear()
    _meshes[key] = out
    return out
