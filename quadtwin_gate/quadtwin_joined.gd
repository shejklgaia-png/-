extends "res://works_gate/works_ink.gd"
## クアッド・アウトリガーの見た目。146個の部品を、部品ごとでなく1枚の形で描く(quadtwin_body.res、作る道具は tools/quadtwin/make_body.gd)。
## 関節の置き場所を毎コマ1つの表にして、体の1枚と、輪郭線の番号の1枚へ渡す。
const BODY := preload("res://quadtwin_gate/quadtwin_body.gdshader")
const INK := preload("res://quadtwin_gate/quadtwin_ink.gdshader")
const BOOK := "res://quadtwin_gate/quadtwin_body.res"
var _skin := ShaderMaterial.new()
var _state := PackedVector4Array()
var _row := {}
var _fresh := true


static func book() -> Resource:
	return load(BOOK)


static func dress(under: Node3D, joints: Dictionary) -> Node:
	var pack := book()
	var look: MeshInstance3D = load("res://quadtwin_gate/quadtwin_joined.gd").new()
	look._wear(under, pack, joints)
	return look


func _wear(under: Node3D, pack: Resource, joints: Dictionary) -> void:
	name = "ViewInk"
	mesh = pack.ink
	layers = 0
	for key: String in pack.names:
		_row[key] = _parts.size()
		_parts.append(joints[key])
	_boxes = pack.boxes
	_rows.resize(288)
	_state.resize(96)
	_state.fill(Vector4(1.0, 0.0, 0.0, 0.0))
	_paint.shader = INK
	set_meta(&"sera_id_parts", int(pack.meta.count))
	set_meta(&"sera_id_paint", _paint)
	set_meta(&"sera_id_live_box", true)
	under.add_child(self)
	_skin.shader = BODY
	var whole := MeshInstance3D.new()
	whole.name = "ViewJoined_body"
	whole.mesh = pack.groups[0]
	whole.material_override = _skin
	whole.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	whole.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	whole.set_meta(&"sera_welded", true)
	under.add_child(whole)
	_groups.append(whole)
	_ends.append(_parts.size())


## 灯りの強さ。1 が元の明るさ
func lamps(level: float, eyes := -1.0) -> void:
	_mark("Body", 0, level)
	for key: String in ["Mast", "Sight"]:          # 目
		_mark(key, 0, level if eyes < 0.0 else eyes)


## 斬られた所だけを短く赤くする。空なら消す
func counter(keys: Array) -> void:
	var mask := PackedFloat32Array()
	mask.resize(96)
	for key: String in keys:
		if _row.has(key):
			mask[_row[key]] = 1.0
	_skin.set_shader_parameter("counter_mask", mask)


func flash(keys: Array) -> void:
	for key: String in _row:
		_mark(key, 1, 1.0 if key in keys else 0.0)


func _mark(key: String, axis: int, level: float) -> void:
	if not _row.has(key):
		return
	var i: int = _row[key]
	if absf(_state[i][axis] - level) > 0.004:
		_state[i][axis] = level
		_fresh = true


func _process(delta: float) -> void:
	super._process(delta)
	if _fresh:
		_fresh = false
		_skin.set_shader_parameter("state", _state)


func armor_material() -> ShaderMaterial:
	return _skin
