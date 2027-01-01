extends Control
## 開発版だけの「技デバッグ」。技を1つずつ出す、くり返す、遅くする、主翼が壊れる所へ飛ぶ、当たりの大きさを見る。
## 技ごとの「調整」は、出撃ゲート共通の調整画面を、その技の6項目だけで開く。
## タッチからマウスへの変換を切ってあるので、_input で指を直接読む。開いている間は戦闘を止める。
const Look = preload("res://scripts/sera_labo_round_skin.gd")
const Tuning = preload("res://bikeman_gate/bikeman_tuning.gd")
const Moves = preload("res://bikeman_gate/bikeman_moves.gd")
const Body = preload("res://bikeman_gate/bikeman_body.gd")
const BACK := Color(0.043, 0.082, 0.110, 0.97)
const INK := Color("#e6f3fa")
const SUB := Color("#9db8c6")
const CYAN := Color("#7fdcff")
const AMBER := Color("#ffb84d")
const LINE := Color("#223844")
const EDGE := 24.0
const HEAD := 112.0
const ROW := 92.0
const TALL := 68.0
const GROUP := 58.0
const SPEEDS := [1.0, 0.5, 0.25]
var battle: Node
var moves: RefCounted
var allow := true:
	set(to):
		allow = to
		queue_redraw()
var opened := false
var _scroll := 0.0
var _speed := 0.0
var _finger := -1
var _from := Vector2.ZERO
var _sliding := false
var _pace := 0
var _looping := false
var _volumes := false
var _last := 0
var _note := ""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _exit_tree() -> void:
	_leave()


## 止めた物と遅くした物を、必ず元へ戻す
func _leave() -> void:
	if opened:
		opened = false
		get_tree().paused = false
	if _pace != 0:
		_pace = 0
		Engine.time_scale = 1.0


## 右上の並びの、共通の「調整」の下。狙う場所の表示や左下の操作とは重ならない
func opener() -> Rect2:
	return Rect2(size.x - 146.0, 300.0, 132.0, 60.0)


func opened_by(event: InputEvent) -> bool:
	if opened or not allow or battle.tuning_open() or not is_visible_in_tree():
		return false
	var at := Vector2.INF
	if event is InputEventScreenTouch and event.pressed:
		at = event.position
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and not OS.has_feature("mobile"):
		at = event.position
	if not opener().grow(6.0).has_point(at):
		return false
	show_list()
	return true


func show_list() -> void:
	opened = true
	_note = ""
	_finger = -1
	_speed = 0.0
	get_tree().paused = true
	queue_redraw()


func hide_list() -> void:
	opened = false
	get_tree().paused = false
	queue_redraw()


# ---- 並び。[鍵, 枠, 文字, 選択中か]
func _items() -> Array:
	var out: Array = []
	var wide := size.x - EDGE * 2.0
	var y := HEAD + 10.0 - _scroll
	out.append(["#", Rect2(EDGE, y, wide, GROUP), "場面", false])
	y += GROUP
	var half := (wide - 12.0) * 0.5
	var spots := [["restart", "最初から"], ["near", "主翼が壊れる手前"], ["broken", "主翼を壊す"], ["end", "撃破の手前"]]
	for i in spots.size():
		out.append([spots[i][0], Rect2(EDGE + (half + 12.0) * (i % 2), y + ROW * (i / 2), half, TALL), spots[i][1], false])
	y += ROW * 2.0
	out.append(["#", Rect2(EDGE, y, wide, GROUP), "見方", false])
	y += GROUP
	var third := (wide - 24.0) / 3.0
	for i in 3:
		out.append(["pace%d" % i, Rect2(EDGE + (third + 12.0) * i, y, third, TALL), ["速さ 1倍", "1/2", "1/4"][i], _pace == i])
	y += ROW
	var turn: int = int(moves.side_wish)
	for i in 3:
		var side: int = [0, 1, -1][i]
		out.append(["side%d" % side, Rect2(EDGE + (third + 12.0) * i, y, third, TALL), ["向き 自動", "左回り", "右回り"][i], turn == side])
	y += ROW
	var marks := [["loop", "くり返す", _looping], ["freeze", "ボスを止める", moves.frozen], ["volume", "当たりを見る", _volumes]]
	for i in 3:
		out.append([marks[i][0], Rect2(EDGE + (third + 12.0) * i, y, third, TALL), marks[i][1], marks[i][2]])
	y += ROW
	for part in [["主翼がある間の技", Moves.WING], ["主翼が無くなった後の技", Moves.BASE]]:
		out.append(["#", Rect2(EDGE, y, wide, GROUP), part[0], false])
		y += GROUP
		for n: int in part[1]:
			out.append(["play%d" % n, Rect2(EDGE, y, wide - 162.0, TALL), "%d  %s" % [n, Moves.NAMES[n]], n == _last])
			out.append(["edit%d" % n, Rect2(size.x - EDGE - 150.0, y, 150.0, TALL), "調整", _touched(n)])
			y += ROW
	out.append([".", Rect2(0.0, y, 1.0, 1.0), "", false])
	return out


func _touched(n: int) -> bool:
	for item: Array in Tuning.MOVE_ITEMS:
		if not is_equal_approx(Tuning.move(item[0], n), 1.0):
			return true
	return false


func _closer() -> Rect2:
	return Rect2(size.x - EDGE - 190.0, 22.0, 190.0, 70.0)


func _limit() -> float:
	return maxf(0.0, (_items()[-1][1] as Rect2).position.y + _scroll + 40.0 - size.y)


# ---- 指
func _input(event: InputEvent) -> void:
	if not opened:
		return
	get_viewport().set_input_as_handled()
	if event is InputEventScreenTouch:
		if event.pressed and _finger < 0:
			_press(event.index, event.position)
		elif not event.pressed and event.index == _finger:
			_release(event.position)
	elif event is InputEventScreenDrag and event.index == _finger:
		_drag(event.position, event.relative.y)
	elif event is InputEventMouseButton and not OS.has_feature("mobile"):
		if event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed and _finger < 0:
				_press(100, event.position)
			elif not event.pressed and _finger == 100:
				_release(event.position)
	elif event is InputEventMouseMotion and _finger == 100:
		_drag(event.position, event.relative.y)


func _press(id: int, at: Vector2) -> void:
	_finger = id
	_from = at
	_sliding = false
	_speed = 0.0


func _drag(at: Vector2, down: float) -> void:
	if at.distance_to(_from) > 10.0:
		_sliding = true
	if _sliding and _from.y > HEAD:
		_scroll = clampf(_scroll - down, 0.0, _limit())
		_speed = lerpf(_speed, -down * 60.0, 0.5)
		queue_redraw()


func _release(at: Vector2) -> void:
	_finger = -1
	if _sliding:
		return
	if _closer().has_point(at):
		hide_list()
	elif at.y > HEAD:
		for item: Array in _items():
			if item[0] != "#" and (item[1] as Rect2).has_point(at):
				act(item[0])
				return


func act(key: String) -> void:
	_note = ""
	if key.begins_with("play"):
		_play(int(key.substr(4)))
	elif key.begins_with("edit"):
		_edit(int(key.substr(4)))
	elif key.begins_with("pace"):
		_pace = int(key.substr(4))
		Engine.time_scale = SPEEDS[_pace]
	elif key.begins_with("side"):
		moves.side_wish = float(key.substr(4))
	else:
		match key:
			"restart":
				_leave()
				battle.debug_restart()
				return
			"near":
				hide_list()
				battle.debug_wing(20.0)
				return
			"broken":
				hide_list()
				battle.debug_wing(0.0)
				return
			"end":
				hide_list()
				battle.debug_base(20.0)
				return
			"loop":
				_looping = not _looping
				moves.again = _last if _looping else 0
				_note = "次に選ぶ技を、くり返します。" if _looping and _last == 0 else ""
			"freeze":
				moves.frozen = not moves.frozen
			"volume":
				_volumes = not _volumes
	queue_redraw()


func _play(n: int) -> void:
	var base := n in Moves.BASE
	if base and not moves.low:
		battle.debug_wing(0.0)
	elif not base and moves.low:
		_note = "主翼が壊れた後は出せません。「最初から」を押すと出せます。"
		queue_redraw()
		return
	_last = n
	moves.frozen = false
	moves.again = n if _looping else 0
	moves.select_attack(n)
	hide_list()


func _edit(n: int) -> void:
	hide_list()
	if not battle.debug_edit(n):
		show_list()
		_note = "調整の画面を開けません。"


func _process(delta: float) -> void:
	if opened:
		if _finger < 0 and absf(_speed) > 12.0:
			_speed *= exp(-4.0 * delta)
			_scroll = clampf(_scroll + _speed * delta, 0.0, _limit())
			queue_redraw()
	elif allow or _volumes:
		queue_redraw()


# ---- 絵
func _button(rect: Rect2, words: String, picked: bool, px := 24) -> void:
	draw_style_box(Look.terminal_segment_style("selected" if picked else "normal"), rect)
	draw_string(Look.control_font(), Vector2(rect.position.x, rect.get_center().y + 9.0), words,
		HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, px, CYAN if picked else INK)


func _draw() -> void:
	if not opened:
		if allow and not battle.tuning_open():
			if _volumes:
				_draw_volumes()
			_button(opener(), "技デバッグ", moves.frozen or _looping or _pace != 0, 22)
		return
	draw_rect(Rect2(Vector2.ZERO, size), BACK)
	var font: Font = Look.control_font()
	for item: Array in _items():
		var rect: Rect2 = item[1]
		if rect.end.y < HEAD or rect.position.y > size.y or item[0] == ".":
			continue
		if item[0] == "#":
			draw_string(font, rect.position + Vector2(0.0, 40.0), item[2], HORIZONTAL_ALIGNMENT_LEFT, -1, 25, CYAN)
		else:
			var shut: bool = str(item[0]).begins_with("play") and int(str(item[0]).substr(4)) in Moves.WING and moves.low
			_button(rect, item[2], item[3])
			if shut:
				draw_rect(rect, Color(BACK, 0.6))
	draw_rect(Rect2(0.0, 0.0, size.x, HEAD), Color(BACK, 1.0))
	draw_rect(Rect2(0.0, HEAD - 1.0, size.x, 1.0), Color("#3a6272"))
	draw_string(font, Vector2(EDGE, 54.0), "バイシクルスター 技デバッグ", HORIZONTAL_ALIGNMENT_LEFT, size.x - 250.0, 28, INK)
	draw_string(Look.ui_font(), Vector2(EDGE, 90.0), _note if _note != "" else "技を押すと、その技が出ます。",
		HORIZONTAL_ALIGNMENT_LEFT, size.x - 250.0, 19, AMBER if _note != "" else SUB)
	_button(_closer(), "戻る", false)


## 今、狙う点と、剣が届く円と、次に当たる所。遊ぶ時には出ない、確かめるための絵
func _draw_volumes() -> void:
	var body: Node3D = battle.target_parts
	var aim: Vector3 = body.get_part_aim_world("")
	_ring(Vector3(aim.x, 0.03, aim.z), Body.REACH_LOW if moves.low else Body.REACH, CYAN)
	var view: Camera3D = battle.camera
	if not view.is_position_behind(aim):
		draw_circle(_screen(aim), 9.0, CYAN)
	for part: Array in moves.live_volume():
		_ring(part[0], part[1], AMBER)
	var words := "%s   %s %.2f   隙 %.2f" % [moves.clip, moves.phase, moves.clip_time, moves.slack]
	draw_string(Look.control_font(), Vector2(0.0, size.y * 0.60), words, HORIZONTAL_ALIGNMENT_CENTER, size.x, 22, AMBER if moves.slack > 0.0 else INK)


func _screen(at: Vector3) -> Vector2:
	var view: Camera3D = battle.camera
	return view.unproject_position(at) / view.get_viewport().get_visible_rect().size * size


func _ring(at: Vector3, radius: float, tone: Color) -> void:
	var view: Camera3D = battle.camera
	var line := PackedVector2Array()
	for i in 33:
		var p := at + Vector3.BACK.rotated(Vector3.UP, TAU * i / 32.0) * radius
		if view.is_position_behind(p):
			return
		line.append(_screen(p))
	draw_polyline(line, tone, 2.5)
