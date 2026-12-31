extends SceneTree
## KITE の動作を kite_motion_bank.res へ書き出す(制作専用)。モデルか動作を作り直したら実行する。
## 動作の元は docs/modeling_reviews/kite_v3/KITE_motions.glb(台本は tools/kite/clips の kite2_clips.py と、下半身が無い時の kite3_clips.py)。
## godot --headless --path <プロジェクト> -s tools/kite/build_motion_bank.gd [-- 別の動作GLB]
## 既定のインポートは変化しないトラックを捨て、動作を切り替えると前の姿勢が残るため、全トラックを保存する。
const MODEL := "res://kite_gate/KITE.glb"
const SOURCE := "res://docs/modeling_reviews/kite_v3/KITE_motions.glb"
const BANK := "res://kite_gate/kite_motion_bank.res"
const Moves := preload("res://kite_gate/kite_moves.gd")
const HZ := 60.0
# ゲームで使わない動作(折り畳んだ姿の目印を測るためだけに読む)
const SKIP := ["Transform"]
# 技の当たりを測る点: 節と、その節の中の位置(メッシュの先端を測った値)。技の表が使う点だけを書き出す
const POINTS := {"body": ["Shell", Vector3.ZERO], "nose": ["Nose", Vector3(0, -0.262063, 1.152235)], "hood": ["Hood", Vector3(0, -0.12, 0.60)],
	"wing_l": ["Wing_L", Vector3(1.446549, 0.136438, -1.305969)], "wing_r": ["Wing_R", Vector3(-1.446549, 0.136438, -1.305969)],
	"root_l": ["Wing_L", Vector3.ZERO], "root_r": ["Wing_R", Vector3.ZERO], "hip": ["Pelvis", Vector3.ZERO],
	"foot_l": ["ToeC_L", Vector3(0.094808, -0.193719, 0.516384)], "foot_r": ["ToeC_R", Vector3(-0.094808, -0.193719, 0.516384)],
	"knee_l": ["Shin_L", Vector3.ZERO], "knee_r": ["Shin_R", Vector3.ZERO], "elbow_l": ["Forearm_L", Vector3.ZERO], "elbow_r": ["Forearm_R", Vector3.ZERO],
	"hand_l": ["Finger2B_L", Vector3.ZERO], "hand_r": ["Finger2B_R", Vector3.ZERO], "palm_r": ["Hand_R", Vector3.ZERO]}
# 飛行姿勢で外側に来る頂点。カメラの収まりと軌跡の目印にする
const TIPS := {"Nose": Vector3(0, 0, 1), "Wing_L": Vector3(1, 0, 0), "Wing_R": Vector3(-1, 0, 0), "Hand_L": Vector3(0, -1, 0), "Hand_R": Vector3(0, -1, 0),
	"ToeC_L": Vector3(0, -1, 1), "ToeC_R": Vector3(0, -1, 1), "Heel_L": Vector3(0, -1, -1), "Heel_R": Vector3(0, -1, -1), "Hood": Vector3(0, 1, 0), "Flap_L": Vector3(0, 0, -1), "Flap_R": Vector3(0, 0, -1)}
# 変形でだけ滑る節。畳み具合を、手足の振りに左右されずに読むための見本
const FOLDING := ["Waist_A", "Waist_B", "Shoulder_L", "Drum_L", "Hood", "Nose", "WingLight_L"]


func _initialize() -> void:
	_run.call_deferred()


## animations[].extras.travel = [[秒, 左, 上, 前(m), 左回り(度)], …] を60コマ/秒の並びにする
func _travel(rows: Array, count: int) -> Dictionary:
	var ride := PackedVector3Array()
	var turn := PackedFloat32Array()
	var k := 0
	for i in count:
		var t := i / HZ
		while k < rows.size() - 2 and t > float(rows[k + 1][0]):
			k += 1
		var a: Array = rows[k]
		var b: Array = rows[mini(k + 1, rows.size() - 1)]
		var u := clampf((t - float(a[0])) / maxf(0.0001, float(b[0]) - float(a[0])), 0.0, 1.0)
		ride.append(Vector3(lerpf(a[1], b[1], u), lerpf(a[2], b[2], u), lerpf(a[3], b[3], u)))
		turn.append(deg_to_rad(lerpf(a[4], b[4], u)))
	return {"ride": ride, "turn": turn}


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	assert(doc.append_from_file(args[0] if not args.is_empty() else ProjectSettings.globalize_path(SOURCE), state) == OK)
	var paths := {}
	for entry: Dictionary in state.json.animations:
		paths[String(entry.name).trim_suffix("-loop")] = entry.get("extras", {}).get("travel", [])
	var model := doc.generate_scene(state, int(HZ), false, false) as Node3D
	root.add_child(model)
	await process_frame
	var player := model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	# 変形で部品を拡縮しない決まり。倍率のトラックが一つでもあれば止める
	for source in player.get_animation_list():
		var anim := player.get_animation(source)
		for i in anim.get_track_count():
			assert(anim.track_get_type(i) != Animation.TYPE_SCALE_3D, "scale track: %s %s" % [source, anim.track_get_path(i)])
	player.play(&"Transform")
	player.seek(player.get_animation(&"Transform").length, true)
	var markers := {}
	for name: String in TIPS:
		var m := model.find_child(name, true, false) as MeshInstance3D
		var best := -INF
		for s in m.mesh.get_surface_count():
			for v: Vector3 in m.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]:
				var d: float = (m.global_transform * v).dot(TIPS[name])
				if d > best:
					best = d
					markers[name] = v
	var slides := FOLDING.map(func(n: String) -> Node3D: return model.find_child(n, true, false))
	var spots := func() -> Array: return slides.map(func(n: Node3D) -> Vector3: return n.position)
	var gap := func(a: Array, b: Array) -> float:
		var d := 0.0
		for q in a.size():
			d += (a[q] as Vector3).distance_to(b[q])
		return d
	# 変形の途中で攻撃を止められた時に、どこから人型へ戻せばよいかの物差し
	var back := player.get_animation(&"Transform_Back").length
	var unfold: Array = []
	player.play(&"Transform_Back")
	for i in roundi(back * HZ) + 1:
		player.seek(minf(i / HZ, back - 0.0001), true)
		unfold.append(spots.call())
	var used := {}
	for move: Dictionary in Moves.MOVES.values():
		if not used.has(move.clip):      # 1つの動作を2つの技が使う事がある
			used[move.clip] = []
		if move.has("grab"):
			used[move.clip] = ["palm_r", "hand_r"]
		for key: String in [move.get("shock", ["", ""])[1], move.get("sweep", [0, 0, ""])[2]]:
			if key != "" and key != "hands" and not used[move.clip].has(key):
				used[move.clip].append(key)
		for key: String in move.get("marks", []):
			used[move.clip].append(key)
		for h: Array in move.hit:
			for edge: Array in h[2]:
				for key: String in edge:
					if not used[move.clip].has(key):
						used[move.clip].append(key)
	for move: Dictionary in Moves.MOVES.values():
		if move.has("sided"):
			used[move.clip + Moves.TURNED] = used[move.clip]
	used[Moves.WHIFF] = ["palm_r"]
	used[Moves.ENTRY] = []
	var bank := AnimationLibrary.new()
	var clips := {}
	for source in player.get_animation_list():
		var name := String(source).trim_suffix("-loop")
		if SKIP.has(name):
			continue
		var anim := player.get_animation(source).duplicate(true) as Animation
		anim.loop_mode = Animation.LOOP_LINEAR if String(source).ends_with("-loop") else Animation.LOOP_NONE
		# 1mm・0.06度より小さい違いのコマを省いて軽くする
		anim.optimize(0.001, 0.001, 4)
		bank.add_animation(name, anim)
		var info := {"length": anim.length}
		if not name.contains("半身"):
			# 胴の節の高さ。下半身が無い時に、脚で立つ動作をどれだけ低くするかを決める(kite_moves.gd の _drop_at)
			var high := PackedFloat32Array()
			player.play(source)
			for i in roundi(anim.length * HZ) + 1:
				player.seek(minf(i / HZ, anim.length - 0.0001), true)
				high.append((model.find_child("Body", true, false) as Node3D).global_position.y)
			info["high"] = high
		if used.has(name):
			var count := roundi(anim.length * HZ) + 1
			player.play(source)
			var fold := PackedFloat32Array()
			var points := {}
			for key: String in used[name]:
				points[key] = PackedVector3Array()
			for i in count:
				player.seek(minf(i / HZ, anim.length - 0.0001), true)
				for key: String in points:
					points[key].append((model.find_child(POINTS[key][0], true, false) as Node3D).global_transform * (POINTS[key][1] as Vector3))
				# 人型なら Transform_Back の終わり、飛行形態なら 0.0 になる
				var now: Array = spots.call()
				var at := back
				if gap.call(now, unfold[-1]) > 0.002:
					var best := INF
					for k in unfold.size():
						var d: float = gap.call(now, unfold[k])
						if d < best:
							best = d
							at = k / HZ
				fold.append(at)
			info.merge(points)
			info["fold"] = fold
			info.merge(_travel(paths[name], count))
		clips[name] = info
		var keys := 0
		for i in anim.get_track_count():
			keys += anim.track_get_key_count(i)
		print(name, " tracks ", anim.get_track_count(), " keys ", keys, " length ", anim.length, " points ", used.get(name, []))
	bank.set_meta("clips", clips)
	bank.set_meta("markers", markers)
	bank.set_meta("glb_sha", FileAccess.get_sha256(MODEL))
	print("saved ", ResourceSaver.save(bank, BANK, ResourceSaver.FLAG_COMPRESS), " markers ", markers)
	quit()
